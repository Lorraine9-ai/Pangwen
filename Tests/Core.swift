import Foundation
import SQLite3

@main
struct Suite {
    static func main() throws {
        let base = URL(fileURLWithPath:CommandLine.arguments[1])
        let root = base.appendingPathComponent("codex")
        let source = LocalContext(root)
        let a = "10000000-0000-7000-a000-000000000001", b = "10000000-0000-7000-a000-000000000002"
        var count = 0
        func check(_ ok: Bool, _ label: String) {
            count += 1
            if !ok { print("FAIL",label);exit(1) }
        }
        func write(_ name: String, _ sql:String) {
            var db: OpaquePointer?
            let url = root.appendingPathComponent(name).path
            precondition(sqlite3_open_v2(url,&db,SQLITE_OPEN_READWRITE,nil) == SQLITE_OK)
            defer { sqlite3_close(db) }
            precondition(sqlite3_exec(db,sql,nil,nil,nil)==SQLITE_OK)
        }
        func go(_ route:String) {
            write(".codex-global-state.sqlite","UPDATE settings SET value='{\"route\":\"/local/\(route)\"}' WHERE key='desktop-last-route-v1'")
        }
        let topic = try source.topic(a)
        let snap = try source.snapshot(topic)
        check(try source.route() == a,"active, not newest")
        check(try source.recent(topic).count == 2,"archived excluded")
        check(snap.passages.count==2,"turns")
        check(snap.selection(nil)?.id=="t2","newest first")
        check(snap.selection("bad")==nil,"missing is not latest")
        check(snap.included("t1").count==1,"no future turns")
        check(snap.included(nil).count==2,"short background")
        let sample = try Conversation(topicName:"test").prompt("test",snap.included(nil))
        check(!sample.contains("SECRET") && !sample.contains("TASK_PROGRESS"),"text isolation")
        check(sample.contains("下过雨") && sample.contains("红桃"),"public text")
        check("中文🙂".limited(2).contains("中间部分"),"Unicode")
        var conv = Conversation(topicID:a,topicName:topic.title)
        for k in 0..<18 {conv.exchanges.append(Exchange(question:"Q-\(k)-",reference:"",reply:"A-\(k)-",state:"done"))}
        let bounded = try conv.prompt("test",[])
        check(!bounded.contains("Q-5-") && bounded.contains("Q-6-") && bounded.contains("Q-17-"),"12 turn bound")
        check(conv.markdown.contains("A-0-"),"full export")
        let archive = Archive(base)
        let desk = Desk(archive,local:source)
        check(desk.chat.topicID==a,"initial session")
        let first = desk.chat.id
        desk.edit("草稿模型",id:first)
        go(b)
        desk.refresh()
        check(desk.chat.topicID==a && desk.currentRoute==b,"draft sticks to original")
        desk.send("草稿模型",id:first,seen:"t2")
        check(!desk.busy && desk.chat.exchanges.isEmpty,"stale route blocked")
        desk.choose("follow")
        check(desk.chat.topicID==b && desk.chat.draft.isEmpty,"switch explicit")
        go(a)
        desk.refresh()
        check(desk.chat.id==first && desk.chat.draft=="草稿模型","per-thread recovery")
        write("thread_history_1.sqlite","""
            INSERT INTO thread_turns VALUES('\(a)','t3','inProgress');
            INSERT INTO thread_items VALUES('\(a)','t3',500,'userMessage','{"content":[{"type":"text","text":"另一个提问"}]}');
            INSERT INTO thread_items VALUES('\(a)','t3',501,'agentMessage','{"phase":"commentary","text":"正在思考一个例子"}');
        """)
        desk.refresh(force:true)
        let selected = desk.snapshot?.selection(desk.chat.referenceID)
        check(selected?.id=="t2","draft keeps previous turn")
        check(desk.snapshot?.selection(nil)?.text=="正在思考一个例子","progress available")
        desk.edit("",id:first)
        check(desk.snapshot?.selection(desk.chat.referenceID)?.id=="t3","clear draft releases")
        desk.send("stale",id:first,seen:"t2")
        check(desk.chat.exchanges.isEmpty && !desk.busy,"stale turn blocked")
        desk.edit("",id:first)
        desk.choose("passage",id:"t1")
        go(b)
        desk.refresh()
        check(!desk.library.follow && desk.chat.topicID==a && desk.chat.selected=="t1","pin")
        desk.chat.exchanges.append(Exchange(question:"Alpha",reference:"x",reply:"Beta",state:"done"))
        desk.save()
        desk.choose("new")
        check(desk.chat.id != first && desk.chat.exchanges.isEmpty,"new side chat")
        desk.choose("history",id:first)
        check(desk.chat.exchanges.first?.reply=="Beta","history")
        desk.choose("none")
        check(desk.chat.topicID==nil && desk.snapshot==nil && desk.chat.exchanges.isEmpty,"independent")
        desk.choose("history",id:first)
        desk.edit("中文草稿",id:first)
        desk.close()
        let restored = Desk(Archive(base),local:source)
        check(restored.chat.draft=="中文草稿" && restored.chat.exchanges.first?.question=="Alpha","relaunch")
        let mode = try FileManager.default.attributesOfItem(atPath:archive.file.path)[.posixPermissions] as? NSNumber
        check(mode?.intValue==0o600,"owner-only")
        restored.chat.exchanges.append(Exchange(question:"Q",reference:"",reply:"partial",state:"streaming"))
        restored.save()
        let interrupted = archive.load().chats.first?.exchanges.last
        check(interrupted?.state=="stopped" && interrupted?.reply=="partial","interrupted restart")
        restored.remove(first)
        check(!archive.load().chats.contains { $0.id==first },"side history deletion")
        go("not-a-valid-route")
        check(try source.route()==nil,"unknown route stays unbound")
        let tmp = base.appendingPathComponent("broken")
        try FileManager.default.createDirectory(at:tmp,withIntermediateDirectories:true)
        let broken = Archive(tmp)
        try Data("invalid".utf8).write(to:broken.file)
        let lib = broken.load()
        broken.save(lib)
        check(try String(contentsOf:broken.file,encoding:.utf8)=="invalid" && broken.issue != nil,"protect unreadable file")
        let mock = Astra(folder:tmp)
        do {
            _ = try mock.handle("model/rerouted",["toModel":"other"]);check(false,"silent fallback")
        } catch { check(true,"detect reroute") }
        do {
            _ = try mock.handle("mcpServer/startupStatus/updated",["status":"starting"]);check(false,"MCP")
        } catch { check(true,"MCP rejected") }
        do {
            _ = try mock.handle("item/started",["item":["type":"commandExecution"]]);check(false,"tool")
        } catch { check(true,"tools rejected") }
        check(Astra.friendly("HTTP 429").contains("用量"),"rate limits")
        check(Astra.friendly("login").contains("登录"),"auth")
        print("PASS \(count) checks")
    }
}
