import Foundation

// IDs stay local. The assistant only sees chronological numbers, quoted text and
// whether a particular turn is incomplete, shortened, or the user's current focus.
enum ContextScope: String, Codable, CaseIterable {
    case through, all, one
}

struct ReferencePlan {
    var items = [Object]()
    var links = [String:String]()
    var focus = 0
    var eligible = 0
    var shortened = false
    var summary: String {
        if items.isEmpty { return "独立侧聊" }
        return shortened ? "节选 \(items.count)/\(eligible) 轮" : "已带入 \(items.count) 轮"
    }
}

private struct Query {
    let words: [(String,Int)]
    let numbers: Set<Int>
    init(_ query: String) {
        let text = String(query.lowercased().prefix(800))
        var terms = [String:Int]()
        var ranks = Set<Int>()
        let turnPattern = try! NSRegularExpression(pattern:#"(?:第\s*|turn\s*|#)(\d{1,5})(?:\s*[轮条次个问])?"#)
        for hit in turnPattern.matches(in:text,range:NSRange(text.startIndex...,in:text)) {
            if let r = Range(hit.range(at:1),in:text), let i = Int(text[r]) { ranks.insert(i) }
        }
        let pattern = try! NSRegularExpression(pattern:#"[a-z0-9_+#.-]+(?:[ \t]+[a-z0-9_+#.-]+)*|[\p{Han}]{2,}"#)
        let ignored: Set = ["这个","什么","哪个","哪些","之前","前面","上面","一下","回答","问题","内容","怎么","这里","就是","解释","请问","说的","为什么","原文","帮我","画图","图解","可以","能否","那段","那一","the","and","that","this","what","how","which","for"]
        func add(_ s: String,_ weight: Int) {
            if s.count >= 2, !ignored.contains(s) { terms[s] = max(weight,terms[s] ?? 0) }
        }
        for hit in pattern.matches(in:text,range:NSRange(text.startIndex...,in:text)) {
            guard let r = Range(hit.range,in:text) else { continue }
            let part = String(text[r])
            add(String(part.prefix(72)),12)
            if part.first?.isASCII == true {
                for word in part.split(whereSeparator:\.isWhitespace) { add(String(word),5) }
            } else {
                let chars = Array(part)
                for n in [4,2] where chars.count > n {
                    for i in 0...(chars.count-n) {
                        add(String(chars[i..<(i+n)]), n == 4 ? 5 : 2)
                    }
                }
            }
        }
        numbers = ranks
        words = Array(terms.sorted { a,b in a.value == b.value ? a.key < b.key : a.value > b.value }.prefix(24))
    }
    func score(_ p: Passage, number: Int) -> Int {
        let q = p.question.lowercased(), a = p.text.lowercased()
        var result = numbers.contains(number) ? 1000 : 0
        for (word,weight) in words {
            if q.contains(word) { result += weight * 2 }
            if a.contains(word) { result += weight }
        }
        return result
    }
}

// Split only on valid UTF-8 boundaries. Look for relevant passages in the
// middle too, where long lecture notes and code samples often have the answer.
private extension String {
    func bounded(_ bytes: Int, needles: [String]) -> String {
        if utf8.count <= bytes { return self }
        guard bytes >= 120 else { return "" }
        let mark = "\n[…节选…]\n"
        let raw = Array(utf8)
        func chunk(_ start: Int,_ length: Int) -> String {
            var a = max(0,start), b = min(raw.count,a+length)
            while a < b && raw[a] & 0xc0 == 0x80 { a += 1 }
            while b > a && b < raw.count && raw[b] & 0xc0 == 0x80 { b -= 1 }
            return String(decoding:raw[a..<b],as:UTF8.self)
        }
        let usable = bytes - 2 * mark.utf8.count
        let head = usable / 5, tail = usable / 6
        let center = usable - head - tail
        for needle in needles where !needle.isEmpty {
            guard let r = range(of:needle,options:[.caseInsensitive,.diacriticInsensitive]) else { continue }
            let at = utf8.distance(from:startIndex,to:r.lowerBound)
            if at < head || at > raw.count-tail { continue }
            let pos = max(head,min(at-center/3,raw.count-tail-center))
            return chunk(0,head) + mark + chunk(pos,center) + mark + chunk(raw.count-tail,tail)
        }
        return chunk(0,usable*2/3) + mark + chunk(raw.count-usable/3,usable/3)
    }
}

extension Snapshot {
    func number(of id: String?) -> Int {
        guard !passages.isEmpty else {return 0}
        guard let id else {return passages.count}
        return passages.firstIndex(where:{ $0.id == id }).map { passages.count-$0 } ?? 0
    }
    func search(_ query: String) -> [Object] {
        let q = String(query.trimmed.prefix(200))
        let opts: String.CompareOptions = [.caseInsensitive,.diacriticInsensitive,.widthInsensitive]
        return passages.enumerated().compactMap { index,p in
            let n = passages.count-index
            var result = p.summary
            result["number"] = n
            guard !q.isEmpty else {return result}
            let text = p.text
            if let r = text.range(of:q,options:opts) {
                let start = text.index(r.lowerBound,offsetBy:-21,limitedBy:text.startIndex) ?? text.startIndex
                result["snippet"] = (start == text.startIndex ? "" : "…") + String(text[start...].prefix(152)).short(149)
            } else if let r = p.question.range(of:q,options:opts) {
                let start = p.question.index(r.lowerBound,offsetBy:-16,limitedBy:p.question.startIndex) ?? p.question.startIndex
                result["title"] = (start == p.question.startIndex ? "" : "…") + String(p.question[start...].prefix(100)).short(98)
            } else if !["第\(n)轮","第 \(n) 轮","#\(n)"].contains(q) { return nil }
            return result
        }
    }

    func plan(_ id: String?, query: String = "", quote: String? = nil,
              scope: ContextScope = .through, budget: Int = 180_000) -> ReferencePlan {
        let n = passages.count, at = number(of:id)
        guard at > 0, budget > 256 else {return ReferencePlan()}
        let all = Array(passages.reversed())
        let candidates = scope == .one ? [at] : Array(1...(scope == .all ? n : at))
        var plan = ReferencePlan(focus:at,eligible:candidates.count)
        var left = budget
        func cost(_ i: Int) -> Int { all[i-1].question.utf8.count + all[i-1].text.utf8.count + 128 }
        let fits = candidates.count <= 400 && candidates.reduce(0) { $0 + cost($1) } <= budget
        let keywords = Query(fits ? "" : query)
        var needles = keywords.words.map(\.0)
        if let quote, !quote.isEmpty { needles.insert(String(quote.prefix(120)),at:0) }
        var order = candidates
        if !fits {
            var scores = [Int:Int]()
            for i in candidates {
                scores[i] = keywords.score(all[i-1],number:i) + (i == 1 ? 3 : 0) + (abs(at-i) <= 2 ? 4 : 0)
            }
            order = [at] + candidates.filter { $0 != at }.sorted { a,b in
                scores[a] == scores[b] ? a > b : scores[a]! > scores[b]!
            }
        }
        var rows = [Int:Object]()
        for i in order.prefix(400) {
            guard left > 128 else {break}
            let p = all[i-1]
            let qSize = p.question.utf8.count, aSize = p.text.utf8.count
            let cap: Int
            if fits || candidates.count == 1 { cap = left }
            else if i == at { cap = min(left,budget*3/4) }
            else { cap = min(left,max(8000,budget/5)) }
            if cap < 640 && cost(i) > cap && i != at { break }
            let bytes = max(0,cap-128)
            let q = p.question.bounded(min(qSize,max(bytes/4,bytes-aSize)),needles:needles)
            let a = p.text.bounded(bytes-q.utf8.count,needles:needles)
            let trimmed = qSize > q.utf8.count || aSize > a.utf8.count
            if trimmed { plan.shortened = true }
            rows[i] = ["turn":i, "focus":i == at, "question":q, "answer":a, "partial":p.incomplete, "excerpt":trimmed]
            plan.links[String(i)] = p.id
            left -= q.utf8.count + a.utf8.count + 128
        }
        plan.items = rows.keys.sorted().compactMap { rows[$0] }
        plan.shortened = plan.shortened || rows.count != candidates.count
        return plan
    }
    func included(_ id: String?) -> [Object] { plan(id).items }
}
