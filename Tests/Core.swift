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
        write(".codex-global-state.sqlite","UPDATE settings SET value='\"/local/\(b)?tab=chat\"' WHERE key='desktop-last-route-v1'")
        check(try source.route()==b,"JSON string route")
        write(".codex-global-state.sqlite","UPDATE settings SET value='/local/\(a)#turn' WHERE key='desktop-last-route-v1'")
        check(try source.route()==a,"unquoted route")
        write(".codex-global-state.sqlite","UPDATE settings SET value='\"/cloud/\(b)\"' WHERE key='desktop-last-route-v1'")
        check(try source.route()==nil,"do not attach non-local route")
        go(a)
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
        let lesson = try source.snapshot(source.topic(b))
        check(lesson.passages.count == 9 && lesson.number(of:"b3") == 3,"stable chronological numbers")
        let search = lesson.search("selection sort")
        check(search.count == 1 && search.first?["id"] as? String == "b3","case insensitive full body search")
        check((search.first?["snippet"] as? String)?.contains("Selection Sort") == true,"match snippet centers on hit")
        check(lesson.search("#7").first?["id"] as? String == "b7","turn number lookup")
        let full = lesson.plan(nil,query:"selection sort 是哪一块")
        check(full.items.count == 9 && !full.shortened && full.links["3"] == "b3","full visible context")
        check(full.items.contains {($0["answer"] as? String)?.contains("萤火虫") == true},"old turn retained")
        check(lesson.plan("b3").items.count == 3 && lesson.plan("b3").links["4"] == nil,"selected turn includes past")
        check(lesson.plan("b3",scope:.all).items.count == 9 && lesson.plan("b3",scope:.all).focus == 3,"all including later corrections")
        check(lesson.plan("b3",scope:.one).items.count == 1 && lesson.plan("b3",scope:.one).links["3"] != nil,"this turn only")
        check(lesson.plan("invalid").items.isEmpty && lesson.plan("invalid").focus == 0,"no fallback for lost reference")
        var large = [Passage]()
        for k in 1...20 {
            let filler = String(repeating:"上文✨",count:1700)
            let hit = k == 6 ? "\n## 2.1 Selection sort\n唯一例子中间段\n" : ""
            large.append(Passage(id:"long\(k)",question:"复习例题 \(k)",answer:filler + hit + filler))
        }
        let extended = Snapshot(topic:topic,passages:Array(large.reversed()))
        let cut = extended.plan(nil,query:"selection sort 在哪一块？",budget:25000)
        check(cut.shortened && cut.links["6"] == "long6" && cut.links["20"] != nil,"retrieve distant relevant passage and focus")
        check(cut.items.contains { ($0["answer"] as? String)?.contains("唯一例子中间段") == true },"middle content preserved")
        let direct = extended.plan("long6",query:"帮我解释下",quote:"唯一例子中间段",scope:.one,budget:4200)
        check((direct.items.first?["answer"] as? String)?.contains("唯一例子中间段") == true,"quote drives clipping")
        let bytes = cut.items.reduce(0) { n, item in
            let q = item["question"] as? String ?? "", a = item["answer"] as? String ?? ""
            return n + q.utf8.count + a.utf8.count + 128
        }
        check(bytes <= 25000 && !String(describing:cut.items).contains("�"),"bounded UTF8 and no broken characters")
        let numbered = extended.plan(nil,query:"第 9 轮说了什么",budget:25000)
        check(numbered.links["9"] == "long9","prioritize explicit turn")
        check(VisualMode.resolve("auto",question:"请画图解释") == .diagram && VisualMode.resolve("auto",question:"请生成一张插图") == .illustration,"visual mode selection")
        check(VisualMode.resolve("auto",question:"不要生成图片，请用纯文字") == .auto,"no unwanted image")
        check(VisualMode.resolve("diagram",question:"生成图片") == .diagram,"explicit diagram keeps image tool off")
        check(Pictures.decode("anything") == nil && Pictures(base:base).dataURL("../../test") == nil,"invalid image rejected")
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
        check(desk.library.follow && desk.chat.topicID==b && desk.chat.selected==nil,"selecting a turn keeps following")
        go(a)
        desk.refresh()
        check(desk.chat.topicID == a && desk.chat.selected == "t1","restore local focus")
        desk.selectQuote("不存在的文字",passage:"t1",chatID:first)
        check(desk.chat.quote == nil,"reject unrelated quote")
        desk.selectQuote("红桃",passage:"t1",chatID:"other")
        check(desk.chat.quote == nil,"reject another chat")
        desk.selectQuote("红桃",passage:"t1",chatID:first)
        let scoped = try desk.chat.prompt("为什么",snap.included("t1"))
        let json = try JSONSerialization.jsonObject(with:Data(scoped.utf8)) as? Object
        check(json?["quote"] as? String == "红桃" && !scoped.contains("下过雨"),"grounded quote only")
        desk.choose("scope",id:"one")
        check(desk.chat.quote=="红桃" && desk.library.follow && desk.chat.scope == .one,"scope choice preserves follow")
        desk.choose("pin")
        go(b)
        desk.refresh()
        check(!desk.library.follow && desk.chat.topicID==a && desk.chat.selected=="t1","explicit pin")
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
        check(restored.chat.quote=="红桃" && restored.chat.scope == .one,"quote and sync mode restored")
        restored.send("跟进",id:first,seen:"t1",seenQuote:"过时的段落")
        check(!restored.busy && restored.chat.exchanges.count==1,"stale quote blocked")
        restored.edit("中文草稿",id:first)
        let legacy = Archive(base.appendingPathComponent("legacy"))
        let oldJSON = #"{"chats":[{"id":"past","topicID":"10000000-0000-7000-a000-000000000001","topicName":"模拟旧记录","draft":"","exchanges":[{"id":"old","question":"旧问题","reference":"旧引用","reply":"旧回答","state":"done","created":44}],"updated":42,"selected":"t1"}],"lastID":"past","follow":false,"effort":"low","floating":true,"fontSize":15,"enterSends":true,"autoDock":true}"#
        try FileManager.default.createDirectory(at:legacy.base,withIntermediateDirectories:true)
        try Data(oldJSON.utf8).write(to:legacy.file)
        let migrated = legacy.load()
        check(!migrated.floating && !Library().floating,"normal window default and upgrade")
        check(migrated.follow && migrated.schema == 2 && migrated.chats.first?.exchanges.first?.reply == "旧回答","migrate legacy auto-pin without losing history")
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
        do {
            _ = try mock.handle("item/started",["item":["type":"imageGeneration"]]);check(false,"unexpected image generation")
        } catch { check(true,"image tool opt-in only") }
        check(Astra.friendly("HTTP 429").contains("用量"),"rate limits")
        check(Astra.friendly("login").contains("登录"),"auth")
        print("PASS \(count) checks")
    }
}
