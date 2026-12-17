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
    var pending: Bool { ["connecting","waiting","streaming"].contains(state) }
    var object: Object { ["id":id, "question":question, "reply":reply, "reference":reference,
        "referenceID":referenceID ?? "", "state":state, "error":error ?? "", "created":created] }
}

struct Conversation: Codable {
    var id = UUID().uuidString
    var topicID: String?
    var topicName: String
    var selected: String?
    var draft = ""
    var draftReferenceID: String?
    var referenceID: String? { selected ?? draftReferenceID }
    var exchanges = [Exchange]()
    var updated = Date().timeIntervalSince1970
    var title: String { (exchanges.first?.question ?? (draft.isEmpty ? "新侧聊" : draft)).short(60) }
    var empty: Bool { exchanges.isEmpty && draft.isEmpty }
    var summary: Object { ["id":id,"title":title,"topic":topicName,"updated":updated,"count":exchanges.count,
        "snippet": (exchanges.last?.reply ?? draft).short(94)] }
    func prompt(_ question: String, _ context: [Object]) throws -> String {
        let past = exchanges.suffix(12).compactMap { turn -> Object? in
            guard turn.state == "done" else { return nil }
            return ["question":turn.question.limited(1200),"answer":turn.reply.limited(2600),"about":turn.reference]
        }
        let payload: Object = ["reference":context,"history":past,"question":question]
        return String(decoding:try JSONSerialization.data(withJSONObject:payload,options:[.sortedKeys]),as:UTF8.self)
    }
    var markdown: String {
        var s = "# \(title)\n\n\(topicName) · GPT-6.3 Astra\n"
        for m in exchanges {
            s += "\n## \(m.question)\n\n"
            if !m.reference.isEmpty { s += "> 关联问题　\(m.reference)\n\n" }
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
    var floating = true
    var fontSize = 15
    var enterSends = true
    var autoDock = true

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
        if let p { report["passage"] = p.summary }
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
    func send(_ text: String, id: String, seen: String) {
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
        guard let prompt = try? chat.prompt(text.trimmed,snapshot?.included(chat.referenceID) ?? []) else { toast("无法整理提问，请稍后再试。"); return }
        let record = Exchange(question:text.trimmed,referenceID:focus?.id,reference:focus?.label ?? "")
        chat.exchanges.append(record)
        chat.draft = ""
        chat.draftReferenceID = nil
        chat.updated = Date().timeIntervalSince1970
        let job = Astra(folder:archive.base.appendingPathComponent("Runtime"))
        active = job
        save()
        publish()
        job.start(prompt:prompt,effort:library.effort,owner:snapshot?.topic.userID ?? "") { [weak self,weak job] kind,value in
            guard let self, let job, self.active === job, self.chat.exchanges.last?.id == record.id else { return }
            let i = self.chat.exchanges.count - 1
            if kind == "delta" || kind == "waiting" {
                self.chat.exchanges[i].state = kind == "delta" ? "streaming" : "waiting"
                if kind == "delta" { self.chat.exchanges[i].reply = value }
                self.emit(["kind":"stream","message":self.chat.exchanges[i].object])
                if self.pendingSave == nil { self.saveSoon(0.65) }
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
    func passages() {
        emit(["kind":"passages","list":snapshot?.passages.map(\.summary) ?? []])
    }
    func preview(_ id: String) {
        guard let p = snapshot?.selection(id.isEmpty ? nil : id) else {toast("这条原文暂时不可用。");return}
        emit(["kind":"preview","content":p.preview,"id":p.id])
    }
    func choose(_ mode: String, id: String = "") {
        guard !busy else { toast("请先停止或等待当前回复完成。"); return }
        save()
        switch mode {
        case "follow":
            library.follow = true
            if let route = try? local.route(), let topic = try? local.topic(route) {
                switchTo(route,name:topic.title)
                chat.selected = nil
                chat.draftReferenceID = nil
            }
        case "pin":
            library.follow = false
        case "topic":
            guard let topic = try? local.topic(id) else { toast("找不到这条本地对话。");return }
            library.follow = false
            switchTo(id,name:topic.title)
        case "none":
            library.follow = false
            switchTo(nil,name:"独立侧聊")
        case "passage":
            guard id.isEmpty || snapshot?.selection(id) != nil else { return }
            chat.selected = id.isEmpty ? nil : id
            chat.draftReferenceID = nil
            if !id.isEmpty { library.follow = false }
        case "history":
            guard let c = library.chats.first(where: { $0.id == id }) else { return }
            chat = c
            library.follow = false
            snapshot = nil
        case "new":
            chat = Conversation(topicID:chat.topicID,topicName:chat.topicName,selected:chat.selected)
        default: return
        }
        save()
        refresh(force:true,switchAllowed:false)
    }
    func remove(_ id: String) {
        guard !busy else { toast("请先停止当前回复。");return }
        library.chats.removeAll { $0.id == id }
        if id == chat.id {
            chat = Conversation(topicID:chat.topicID,topicName:chat.topicName)
        }
        save()
        publish()
        history()
    }
}
