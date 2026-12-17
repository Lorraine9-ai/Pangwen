import Foundation

@main
struct Live {
    static func main() throws {
        signal(SIGPIPE,SIG_IGN)
        let source = LocalContext()
        guard let id = try source.route() else { throw Notice("请先打开一条本地 Codex 主对话。") }
        let t = try source.topic(id)
        let snap = try source.snapshot(t)
        print("Local route confirmed, public turns:",snap.passages.count, "current visible text length:",snap.passages.first?.text.count ?? 0)
        print("Recent thread count:",try source.recent(t).count)
        guard CommandLine.arguments.contains("--live") else { return }
        let request = Astra(folder:URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("empty"))
        let sample = #"{"reference":[{"question":"样品名称？","answer":"样品的名称是蓝莓。","focus":true,"partial":false}],"history":[],"question":"只写主回答中的样品名，不要标点。"}"#
        var deltas = 0
        request.start(prompt:sample,effort:"low",owner:t.userID) { type,payload in
            if type == "delta" { deltas += 1 }
            if type == "error" { print(type,payload);exit(1) }
            if type == "done" {
                print("Model:",Astra.model, "streamed events:",deltas,"synthetic answer:",payload)
                exit(payload.contains("蓝莓") && deltas > 0 ? 0 : 2)
            }
        }
        dispatchMain()
    }
}
