import Foundation

struct Exchange: Codable {
    var id = UUID().uuidString
    var question: String
    var referenceID: String?
    var reference: String
    var reply = ""
    var error: String?
    var state = "connecting"
    var created = Date().timeIntervalSince1970
    var pending: Bool { ["connecting","waiting","streaming","drawing"].contains(state) }
    var number: Int?
    var links: [String:String]?
    var quote: String?
    var contextInfo: String?
    var visual: VisualMode?
    var picture: String?
    var attached: String?
    var mediaWarning: String?
    var object: Object {
        var result: Object = ["id":id, "question":question, "reply":reply, "reference":reference,
            "referenceID":referenceID ?? "", "state":state, "error":error ?? "", "created":created]
        result["number"] = number ?? 0
        result["links"] = links ?? [:]
        result["quote"] = quote ?? ""
        result["contextInfo"] = contextInfo ?? ""
        result["visual"] = visual?.rawValue ?? "auto"
        result["picture"] = picture ?? ""
        result["attached"] = attached ?? ""
        result["mediaWarning"] = mediaWarning ?? ""
        return result
    }
}

struct Conversation: Codable {
    var id = UUID().uuidString
    var topicID: String?
    var topicName: String
    var selected: String?
    var quote: String?
    var scope: ContextScope?
    var attached: String?
    var visual: VisualMode?
    var draft = ""
    var draftReferenceID: String?
    var referenceID: String? { selected ?? draftReferenceID }
    var exchanges = [Exchange]()
    var updated = Date().timeIntervalSince1970
    var title: String { (exchanges.first?.question ?? (draft.isEmpty ? "新侧聊" : draft)).short(60) }
    var empty: Bool { exchanges.isEmpty && draft.isEmpty && quote == nil && attached == nil }
    var summary: Object { ["id":id,"title":title,"topic":topicName,"updated":updated,"count":exchanges.count,
        "snippet": (exchanges.last?.reply ?? draft).short(94)] }
    func prompt(_ question: String, _ context: [Object], shortened: Bool = false) throws -> String {
        let past = exchanges.filter { $0.state == "done" }.suffix(12).map { turn -> Object in
            var item: Object = ["question":turn.question.limited(1400),"answer":turn.reply.limited(3600),"about":turn.reference]
            if let n = turn.number, n != 0 {item["referenceTurn"] = n}
            if let quote = turn.quote {item["quote"] = quote.limited(500)}
            return item
        }
        var payload: Object = ["reference":context,"history":past,"question":question,"abridged":shortened]
        if let quote {payload["quote"] = quote}
        if attached != nil {payload["image"] = "用户明确附上的本侧聊插图"}
        return String(decoding:try JSONSerialization.data(withJSONObject:payload,options:[.sortedKeys,.withoutEscapingSlashes]),as:UTF8.self)
    }
    var markdown: String {
        var s = "# \(title)\n\n\(topicName) · GPT-6.3 Astra\n"
        for m in exchanges {
            s += "\n## \(m.question)\n\n"
            if !m.reference.isEmpty { s += "> 关联问题　\(m.reference)\n\n" }
            if let q = m.quote {s += "> " + q.replacingOccurrences(of:"\n",with:"\n> ") + "\n\n"}
            s += m.reply + "\n"
            if let error = m.error { s += "\n_\(error)_\n" }
        }
        if !draft.isEmpty { s += "\n## 草稿\n\n\(draft)\n" }
        return s
    }
}

struct Library: Codable {
    var chats = [Conversation]()
    var lastID: String?
    var follow = true
    var effort = "low"
    var floating = false
    var fontSize = 15
    var enterSends = true
    var autoDock = true
    var schema: Int? = 2
    var darkness: Int?
    var tint: Int { min(100,max(48,darkness ?? 72)) }

    mutating func put(_ chat: Conversation) {
        lastID = chat.id
        chats.removeAll { $0.id == chat.id }
        if !chat.empty || chat.selected != nil || (!follow && chat.topicID != nil) { chats.insert(chat,at:0) }
    }
    mutating func recoverInterrupted() {
        for i in chats.indices {
            for j in chats[i].exchanges.indices where chats[i].exchanges[j].pending {
                chats[i].exchanges[j].state = "stopped"
                chats[i].exchanges[j].error = "上次生成已中断，已保留收到的内容。"
            }
        }
    }
}

final class Archive {
    let base: URL
    let file: URL
    private(set) var issue: String?
    private var protectOriginal = false
    init(_ base: URL) {
        self.base = base
        self.file = base.appendingPathComponent("conversations.json")
    }
    func load() -> Library {
        guard FileManager.default.fileExists(atPath:file.path) else { return Library() }
        do {
            var data = try JSONDecoder().decode(Library.self,from:Data(contentsOf:file))
            if data.schema == nil {
                // v1 sometimes turned off follow just by opening a previous answer.
                // Do not switch away from an intentional independent chat or a pending draft.
                if let current = data.chats.first(where:{$0.id == data.lastID}), current.topicID != nil {
                    data.follow = true
                }
                // The legacy build made every window floating by default.
                // Treat pinning as an explicit opt-in in the new window model.
                data.floating = false
                data.schema = 2
            }
            data.recoverInterrupted()
            return data
        } catch {
            issue = "历史文件暂时无法读取，已保护原文件。请检查磁盘权限后重启。"
            protectOriginal = true
            return Library()
        }
    }
    func save(_ library: Library) {
        guard !protectOriginal else { return }
        do {
            let fm = FileManager.default
            try fm.createDirectory(at:base,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            let data = try JSONEncoder().encode(library)
            try data.write(to:file,options:.atomic)
            try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:file.path)
            issue = nil
        } catch { issue = "侧聊暂时无法写入本机，请检查磁盘空间与权限。" }
    }
}

final class Desk {
    let archive: Archive
    let local: LocalContext
    var library: Library
    var chat: Conversation
    var snapshot: Snapshot?
    var currentRoute: String?
    var contextIssue: String?
    var active: Astra?
    var pendingSave: DispatchWorkItem?
    var emit: (Object)->Void = {_ in }
    var pictures: Pictures {Pictures(base:archive.base)}
    var busy: Bool { active != nil }
    var frozen: Bool { busy || !chat.draft.isEmpty }
    private var lastRevision = Date.distantPast
    private var version: String?

    init(_ archive: Archive, local: LocalContext = LocalContext()) {
        self.archive = archive
        self.local = local
        library = archive.load()
        let savedID = library.lastID
        chat = library.chats.first { $0.id == savedID } ?? Conversation(topicName:"独立侧聊")
        refresh(force:true)
    }
    func save() {
        pendingSave?.cancel()
        pendingSave = nil
        library.put(chat)
        let old = archive.issue
        archive.save(library)
        if old != archive.issue { publish() }
    }
    func saveSoon(_ seconds: Double = 0.22) {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline:.now()+seconds,execute:work)
    }
    func close() {
        active?.cancel()
        if busy, !chat.exchanges.isEmpty {
            chat.exchanges[chat.exchanges.count-1].state = "stopped"
            chat.exchanges[chat.exchanges.count-1].error = "退出时已停止生成。"
        }
        active = nil
        save()
    }
    func toast(_ message: String) { emit(["kind":"toast","text":message]) }
    func publish() {
        let p = snapshot?.selection(chat.referenceID)
        var report: Object = [
            "kind":"view", "id":chat.id, "title":chat.title, "topic":chat.topicName,
            "source":chat.topicID ?? "", "selected":chat.selected ?? "", "follow":library.follow,
            "route":currentRoute ?? "", "busy":busy, "draft":chat.draft, "effort":library.effort,
            "floating":library.floating, "autoDock":library.autoDock, "fontSize":library.fontSize,
            "enterSends":library.enterSends, "storageError":archive.issue ?? "",
            "error":contextIssue ?? "", "messages":chat.exchanges.map(\.object),
            "count":snapshot?.passages.count ?? 0, "cli":Astra.executable != nil
        ]
        report["draftPinned"] = chat.draftReferenceID != nil && chat.draftReferenceID != snapshot?.passages.first?.id
        report["darkness"] = library.tint
        report["scope"] = (chat.scope ?? .through).rawValue
        report["quote"] = chat.quote ?? ""
        report["attached"] = chat.attached ?? ""
        report["visual"] = chat.visual?.rawValue ?? "auto"
        if let p {
            var item = p.summary
            item["number"] = snapshot?.number(of:p.id) ?? 0
            report["passage"] = item
        }
        emit(report)
    }
    private func switchTo(_ id: String?, name: String) {
        if chat.topicID == id { return }
        save()
        chat = library.chats.first { $0.topicID == id } ?? Conversation(topicID:id,topicName:name)
        snapshot = nil
    }
    func refresh(force: Bool = false, switchAllowed: Bool = true) {
        let lastID = chat.id, oldRoute = currentRoute, oldIssue = contextIssue
        let oldName = chat.topicName
        let prior = snapshot?.selection(chat.referenceID)
        let count = snapshot?.passages.count
        let newest = snapshot?.passages.first?.id
        defer {
            if force || lastID != chat.id || oldRoute != currentRoute || contextIssue != oldIssue || oldName != chat.topicName ||
                prior != snapshot?.selection(chat.referenceID) || count != snapshot?.passages.count || newest != snapshot?.passages.first?.id { publish() }
        }
        currentRoute = try? local.route()
        do {
            if library.follow && switchAllowed && !frozen, let route = currentRoute, route != chat.topicID {
                let next = try local.topic(route)
                switchTo(route,name:next.title)
            }
            guard let id = chat.topicID else {
                snapshot = nil
                contextIssue = library.follow && currentRoute == nil ? "未识别本地对话，可手动选择或独立提问。" : nil
                return
            }
            let topic = try local.topic(id)
            let revision = local.revision(id)
            let needsReload = revision != version || snapshot?.topic.id != topic.id ||
                (revision == nil && (snapshot?.topic != topic || Date().timeIntervalSince(lastRevision) > 5))
            if force || needsReload {
                snapshot = try local.snapshot(topic)
                version = revision
                lastRevision = Date()
            }
            chat.topicName = topic.title
            contextIssue = nil
            if snapshot?.selection(chat.referenceID) == nil { contextIssue = "找不到这一轮原文，请重新选择回答。" }
            if let quote = chat.quote, snapshot?.selection(chat.referenceID)?.text.contains(quote) != true {
                contextIssue = "这段原文已变化，请清除引用或重新选择一段。"
            }
            if library.follow && currentRoute == nil {
                contextIssue = "没有识别到当前本地对话。请确认原文或切到独立侧聊。"
            }
        } catch {
            snapshot = nil
            contextIssue = error.localizedDescription
        }
    }
    func edit(_ text: String, id: String) {
        guard id == chat.id else { return }
        let oldReference = chat.referenceID
        if chat.draft.isEmpty && !text.isEmpty { chat.draftReferenceID = snapshot?.selection(chat.selected)?.id }
        if text.isEmpty { chat.draftReferenceID = nil }
        chat.draft = text
        if oldReference != chat.referenceID && oldReference != nil { publish() }
        chat.updated = Date().timeIntervalSince1970
        saveSoon()
    }
    func selectQuote(_ raw: String, passage: String, chatID: String) {
        guard chat.id == chatID, !busy, let p = snapshot?.selection(passage), !raw.trimmed.isEmpty,
              raw.count <= 8000, p.text.contains(raw.trimmed) else {
            toast("原文已变化或段落过长，请重新选择。");return
        }
        chat.selected = passage
        chat.draftReferenceID = nil
        chat.quote = raw.trimmed
        save()
        publish()
    }
    func attach(_ id: String, chatID: String) {
        guard chat.id == chatID, id.isEmpty || chat.exchanges.contains(where:{ $0.picture == id }) else {return}
        if busy && !id.isEmpty && chat.exchanges.last?.picture == id {finishPicture()}
        guard !busy else {toast("请等待当前回复完成。");return}
        chat.attached = id.isEmpty ? nil : id
        save()
        publish()
    }
    func loadPicture(_ id: String, chatID: String) {
        guard chat.id == chatID, chat.exchanges.contains(where:{$0.picture == id}) else {return}
        emit(["kind":"picture","id":id,"chat":chat.id,"url":pictures.dataURL(id) ?? ""])
    }
    func send(_ text: String, id: String, seen: String, seenQuote: String? = nil,
              seenImage: String? = nil, seenScope: String? = nil, visual: String? = nil) {
        guard !busy, id == chat.id, !text.trimmed.isEmpty else { return }
        guard text.count <= 14000 else { toast("单次提问请控制在 14,000 字以内。"); return }
        chat.draft = text
        refresh(force:true,switchAllowed:false)
        if library.follow && chat.topicID != currentRoute {
            toast("Codex 主对话已切换。请先确认要使用哪条原文。")
            return
        }
        if chat.topicID != nil && (contextIssue != nil || snapshot == nil) {
            toast("请重新选择对话，或选择独立侧聊。")
            return
        }
        let focus = snapshot?.selection(chat.referenceID)
        guard (focus?.id ?? "") == seen else { toast("原文已更新，请确认引用后再发送。"); return }
        if let seenQuote, seenQuote != (chat.quote ?? "") {toast("引用段落已变化，请确认再发。");return}
        if let seenImage, seenImage != (chat.attached ?? "") {toast("引用图片已变化，请确认再发。");return}
        let scope = chat.scope ?? .through
        if let seenScope, seenScope != scope.rawValue {toast("同步范围已变化，请确认再发。");return}
        let plan = snapshot?.plan(chat.referenceID,query:text,quote:chat.quote,scope:scope) ?? ReferencePlan()
        let media = chat.attached.flatMap {pictures.modelInput($0)}
        if chat.attached != nil && media == nil {toast("找不到插图，请移除后重试。");return}
        guard let prompt = try? chat.prompt(text.trimmed,plan.items,shortened:plan.shortened) else { toast("无法整理提问，请稍后再试。"); return }
        let mode = VisualMode.resolve(visual ?? chat.visual?.rawValue ?? "auto",question:text)
        let record = Exchange(question:text.trimmed,referenceID:focus?.id,reference:focus?.label ?? "",
            number:plan.focus,links:plan.links,quote:chat.quote,contextInfo:plan.summary,visual:mode,attached:chat.attached)
        chat.exchanges.append(record)
        chat.draft = ""
        chat.visual = nil
        chat.attached = nil
        chat.draftReferenceID = nil
        chat.updated = Date().timeIntervalSince1970
        let job = Astra(folder:archive.base.appendingPathComponent("Runtime"))
        active = job
        save()
        publish()
        job.start(prompt:prompt,effort:library.effort,owner:snapshot?.topic.userID ?? "",visual:mode,image:media) { [weak self,weak job] kind,value in
            guard let self, let job, self.active === job, self.chat.exchanges.last?.id == record.id else { return }
            let i = self.chat.exchanges.count - 1
            if ["delta","waiting","drawing","image","imageWarning"].contains(kind) {
                switch kind {
                case "image":
                    do {
                        self.chat.exchanges[i].picture = try self.pictures.save(value)
                        DispatchQueue.main.asyncAfter(deadline:.now()+24) { [weak self,weak job] in
                            guard let self, let job, self.active === job, self.chat.exchanges.last?.reply.isEmpty == true else {return}
                            self.finishPicture()
                        }
                    }
                    catch {self.chat.exchanges[i].mediaWarning = "插图未能保存到本机，请检查空间后重试。"}
                    self.chat.exchanges[i].state = "streaming"
                case "imageWarning": self.chat.exchanges[i].mediaWarning = value
                case "delta": self.chat.exchanges[i].state = "streaming"
                default: self.chat.exchanges[i].state = kind
                }
                if kind == "delta" { self.chat.exchanges[i].reply = value }
                self.emit(["kind":"stream","message":self.chat.exchanges[i].object])
                if kind == "image" {self.save()}
                else if self.pendingSave == nil { self.saveSoon(0.65) }
            } else {
                if kind == "done" {
                    self.chat.exchanges[i].state = "done"
                    self.chat.exchanges[i].reply = value
                } else {
                    self.chat.exchanges[i].state = "failed"
                    self.chat.exchanges[i].error = value
                }
                self.active = nil
                self.save()
                self.publish()
            }
        }
    }
    private func finishPicture() {
        guard let job=active, chat.exchanges.last?.picture != nil else {return}
        active=nil
        job.cancel()
        let i=chat.exchanges.count-1
        chat.exchanges[i].state="done"
        if chat.exchanges[i].reply.isEmpty {
            chat.exchanges[i].mediaWarning="插图已保存。可以点“追问这张图”继续了解。"
        }
        save()
        publish()
    }
    func stop() {
        guard let job = active, !chat.exchanges.isEmpty else {return}
        active = nil
        job.cancel()
        let i = chat.exchanges.count-1
        chat.exchanges[i].state = "stopped"
        chat.exchanges[i].error = "已停止生成"
        save()
        publish()
    }
    func history(_ query: String = "") {
        let list = library.chats.filter { c in
            !c.empty && (query.isEmpty || c.topicName.localizedCaseInsensitiveContains(query) ||
                c.draft.localizedCaseInsensitiveContains(query) ||
                c.exchanges.contains { $0.question.localizedCaseInsensitiveContains(query) || $0.reply.localizedCaseInsensitiveContains(query) })
        }.sorted { $0.updated > $1.updated }
        emit(["kind":"history","list":list.map(\.summary)])
    }
    func sources() {
        let topics = (try? local.recent(snapshot?.topic)) ?? []
        emit(["kind":"sources","list":topics.map(\.summary)])
    }
    func passages(_ query: String = "") {
        emit(["kind":"passages","list":snapshot?.search(query) ?? [],"query":query,"chat":chat.id])
    }
    func preview(_ id: String) {
        guard let p = snapshot?.selection(id.isEmpty ? nil : id) else {toast("这条原文暂时不可用。");return}
        var info = p.preview
        info["number"] = snapshot?.number(of:p.id) ?? 0
        emit(["kind":"preview","content":info,"id":p.id,"chat":chat.id])
    }
    func choose(_ mode: String, id: String = "") {
        guard !busy else { toast("请先停止或等待当前回复完成。"); return }
        save()
        switch mode {
        case "follow":
            guard let route = try? local.route(), let topic = try? local.topic(route) else {
                toast("尚未识别当前 Codex 对话，请先打开一条本机对话。");return
            }
            library.follow = true
            let same = chat.topicID == route
            switchTo(route,name:topic.title)
            if same || chat.draft.isEmpty {
                chat.selected = nil
                chat.quote = nil
                chat.draftReferenceID = nil
            }
        case "pin":
            library.follow = false
        case "topic":
            guard let topic = try? local.topic(id) else { toast("找不到这条本地对话。");return }
            library.follow = currentRoute == id
            switchTo(id,name:topic.title)
        case "none":
            library.follow = false
            switchTo(nil,name:"独立侧聊")
        case "passage":
            guard id.isEmpty || snapshot?.selection(id) != nil else { return }
            chat.selected = id.isEmpty ? nil : id
            chat.draftReferenceID = nil
            chat.quote = nil
        case "clearQuote": chat.quote = nil
        case "scope":
            guard let scope = ContextScope(rawValue:id) else {return}
            chat.scope = scope
        case "visual":
            guard let mode = VisualMode(rawValue:id) else {return}
            chat.visual = mode == .auto ? nil : mode
        case "history":
            guard let c = library.chats.first(where: { $0.id == id }) else { return }
            chat = c
            library.follow = c.topicID != nil && c.topicID == currentRoute
            snapshot = nil
        case "new":
            chat = Conversation(topicID:chat.topicID,topicName:chat.topicName,selected:chat.selected,quote:chat.quote,scope:chat.scope)
        default: return
        }
        save()
        refresh(force:true,switchAllowed:false)
    }
    func remove(_ id: String) {
        guard !busy else { toast("请先停止当前回复。");return }
        let deleted = library.chats.first(where:{$0.id == id})?.exchanges.compactMap(\.picture) ?? []
        library.chats.removeAll { $0.id == id }
        if id == chat.id {
            chat = Conversation(topicID:chat.topicID,topicName:chat.topicName)
        }
        save()
        if archive.issue == nil {
            let kept = Set(library.chats.flatMap { $0.exchanges.compactMap(\.picture) })
            for file in deleted where !kept.contains(file) {pictures.remove(file)}
        }
        publish()
        history()
    }
}
