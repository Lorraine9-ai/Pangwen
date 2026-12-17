import Foundation

// No private chat messages are sent by this test. The network request, when
// explicitly selected, consists only of the following artificial lesson.
@main
struct Live {
    static func main() throws {
        signal(SIGPIPE,SIG_IGN)
        if CommandLine.arguments.contains("--local") {
            let source = LocalContext()
            guard let id = try source.route() else { throw Notice("请先打开一条本地 Codex 主对话。") }
            let t = try source.topic(id)
            let snap = try source.snapshot(t)
            let plan = snap.plan(nil)
            print("Local route confirmed, public turns:",snap.passages.count,"focus length:",snap.passages.first?.text.count ?? 0)
            print("Local sync:",plan.summary,"valid turn mapping:",plan.links[String(plan.focus)] == snap.passages.first?.id)
        }
        let image = CommandLine.arguments.contains("--image")
        guard image || CommandLine.arguments.contains("--live") else {return}
        let base = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        let request = Astra(folder:base.appendingPathComponent("empty"))
        let topic = Topic(id:"class",title:"练习",changed:"",userID:"",accountID:"")
        var turns = [Passage]()
        for i in 1...9 {
            let answer = i == 3 ? """
            ## 4.7 萤火虫练习
            用 Selection Sort（选择排序）给 [5, 2, 4, 1] 升序排列。每轮从未排好部分找到最小的元素，与未排好部分的第一个元素交换。
            """ : "这一节讨论如何按下标读取数组元素。"
            turns.append(Passage(id:"k\(i)",question:"课程的第 \(i) 个例子。",answer:answer,status:"completed"))
        }
        let snap = Snapshot(topic:topic,passages:turns.reversed())
        let q = image ? "请生成一张无字教学插图，白色背景，一棵幼苗在透明剖面土壤之上，阳光照到叶片。请用一句话解释光合作用。"
                      : "selection sort 在上面哪一节？请写出原文的小节标题和轮次，再用分步图解演示原数组的排序过程。"
        let sample = try Conversation(topicName:topic.title).prompt(q,image ? [] : snap.plan(nil,query:q).items)
        var deltas = 0, gotImage = false
        request.start(prompt:sample,effort:"low",owner:"",visual:image ? .illustration : .diagram) { type,payload in
            if type == "delta" { deltas += 1 }
            if type == "image" {
                let store = Pictures(base:base)
                guard let id = try? store.save(payload), store.dataURL(id) != nil else {print("FAIL image import");exit(2)}
                gotImage = true
                print("Synthetic picture stored",id)
            }
            if type == "error" { print(type,payload);exit(1) }
            if type == "done" {
                print("Model:",Astra.model, "streamed events:",deltas,"synthetic answer:",payload)
                let ok = image ? gotImage : payload.contains("萤火虫") && payload.contains("```pangwen") && payload.contains("frames")
                exit(ok ? 0 : 2)
            }
        }
        dispatchMain()
    }
}
