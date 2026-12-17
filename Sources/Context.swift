import CoreGraphics
import Foundation
import SQLite3

typealias Object = [String:Any]

struct Notice: LocalizedError {
    var message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    func short(_ n: Int) -> String {
        let s = prefix(n + 1).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return count > n ? String(s.prefix(n)) + "…" : s
    }
    func limited(_ n: Int) -> String {
        guard count > n else { return self }
        return String(prefix(n * 2 / 3)) + "\n[…中间部分已省略…]\n" + String(suffix(n / 3))
    }
}

// Connections are strictly read-only. Never checkpoint or migrate another app's database.
final class Reader {
    private var db: OpaquePointer?
    init(_ url: URL) throws {
        let rc = sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil)
        guard rc == SQLITE_OK else {
            sqlite3_close(db)
            throw Notice("未能读取 Codex 本地记录，请先在桌面端打开一条本机对话。")
        }
        sqlite3_busy_timeout(db, 180)
    }
    deinit { sqlite3_close(db) }
    func rows(_ sql: String, _ params: [String] = []) throws -> [[String]] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw Notice("当前 Codex 本地记录的格式暂不兼容。可以使用独立侧聊。")
        }
        defer { sqlite3_finalize(statement) }
        for (i,value) in params.enumerated() {
            sqlite3_bind_text(statement, Int32(i+1), value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }
        var result = [[String]]()
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_DONE: return result
            case SQLITE_ROW:
                result.append((0..<sqlite3_column_count(statement)).map { i in
                    guard let s = sqlite3_column_text(statement, i) else { return "" }
                    return String(cString:s)
                })
            default: throw Notice("Codex 正在更新记录，请稍后重试。")
            }
        }
    }
}

struct Topic: Equatable {
    var id: String
    var title: String
    var changed: String
    var userID: String
    var accountID: String
    var summary: Object { ["id":id, "title":title] }
}

struct Passage: Equatable {
    var id: String
    var question: String = ""
    var answer: String = ""
    var progress: [String] = []
    var status: String = ""
    var incomplete: Bool { answer.isEmpty || status == "inProgress" }
    var text: String {
        if !answer.isEmpty { return answer }
        return progress.joined(separator:"\n\n")
    }
    var label: String { question.isEmpty ? text.short(72) : question.short(72) }
    var summary: Object {
        ["id":id, "title":label, "snippet":text.short(98), "status":status,
         "partial":incomplete,"chars":text.count, "hasAnswer":!text.isEmpty]
    }
    var preview: Object { ["question":question, "answer":text, "partial":incomplete] }
}

struct Snapshot {
    let topic: Topic
    // Newest first. One user turn and its public answer form a single reference.
    let passages: [Passage]
    func selection(_ id: String?) -> Passage? {
        if let id { return passages.first { $0.id == id } }
        return passages.first
    }
    func included(_ id: String?) -> [Object] {
        guard let main = selection(id), let i = passages.firstIndex(where: { $0.id == main.id }) else { return [] }
        return passages[i...].prefix(3).enumerated().map { n, p -> Object in
            ["focus":n == 0, "question":p.question.limited(n == 0 ? 6000 : 1250),
             "answer":p.text.limited(n == 0 ? 36000 : 3000), "partial":p.incomplete]
        }.reversed()
    }
}

struct LocalContext {
    var root: URL
    init(_ root: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")) {
        self.root = root
    }
    // These three paths are the only integration points with the desktop app's local storage.
    private func global() throws -> Reader { try Reader(root.appendingPathComponent(".codex-global-state.sqlite")) }
    private func state() throws -> Reader { try Reader(root.appendingPathComponent("state_5.sqlite")) }
    private func history() throws -> Reader { try Reader(root.appendingPathComponent("thread_history_1.sqlite")) }
    func desktopBounds() -> CGRect? {
        guard let json = try? global().rows("SELECT value FROM settings WHERE key='electron-main-window-bounds'").first?.first,
              let rect = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? Object,
              let x = rect["x"] as? Double, let y = rect["y"] as? Double,
              let w = rect["width"] as? Double, let h = rect["height"] as? Double else { return nil }
        return CGRect(x:x,y:y,width:w,height:h)
    }
    func route() throws -> String? {
        let rows = try global().rows("SELECT value FROM settings WHERE key='desktop-last-route-v1'")
        let ids = Set(rows.compactMap { row -> String? in
            guard let data = try? JSONSerialization.jsonObject(with: Data(row[0].utf8)) as? Object,
                  let route = data["route"] as? String else { return nil }
            let parts = route.prefix(while: { $0 != "?" && $0 != "#" }).split(separator:"/")
            guard parts.count >= 2, parts[0] == "local", UUID(uuidString:String(parts[1])) != nil else { return nil }
            return String(parts[1])
        })
        // Never fall back to the most recently *updated* background task.
        return ids.count == 1 && rows.count == 1 ? ids.first : nil
    }
    private static let columns = """
      SELECT id, substr(coalesce(nullif(name,''), nullif(title,''), '未命名对话'),1,160),
             updated_at_ms, creator_user_id, creator_account_id FROM threads
      WHERE source IN ('vscode','cli','appServer') AND archived = 0 AND attached_thread_parent_id IS NULL
      """
    private func topic(_ row: [String]) -> Topic {
        Topic(id:row[0],title:row[1].short(100),changed:row[2],userID:row[3],accountID:row[4])
    }
    func topic(_ id: String) throws -> Topic {
        guard let row = try state().rows(Self.columns + " AND id=? LIMIT 1",[id]).first else {
            throw Notice("原对话未在本机找到，可能已归档。侧聊记录仍然保留。")
        }
        return topic(row)
    }
    func recent(_ current: Topic?) throws -> [Topic] {
        var sql = Self.columns
        var params = [String]()
        if let t = current, !t.accountID.isEmpty {
            sql += " AND creator_user_id=? AND creator_account_id=?"
            params = [t.userID,t.accountID]
        }
        return try state().rows(sql + " ORDER BY recency_at_ms DESC LIMIT 500",params).map(topic)
    }
    // Poll only a revision number when the desktop has not changed. This keeps idle
    // work independent of the size of long transcripts and attachments.
    func revision(_ id: String) -> String? {
        try? history().rows("SELECT items_revision FROM thread_history_projection_state WHERE thread_id=?",[id]).first?.first
    }
    func snapshot(_ t: Topic) throws -> Snapshot {
        let db = try history()
        let rows = try db.rows("""
          SELECT i.turn_id, i.item_type, i.item_json, t.status
          FROM thread_items i LEFT JOIN thread_turns t
          ON i.thread_id = t.thread_id AND i.turn_id = t.turn_id
          WHERE i.thread_id = ? AND i.item_type IN ('userMessage','agentMessage')
          ORDER BY i.rollout_ordinal
          """,[t.id])
        var passages = [Passage]()
        var indexes = [String:Int]()
        for row in rows {
            guard let item = try? JSONSerialization.jsonObject(with:Data(row[2].utf8)) as? Object else {continue}
            let id = row[0]
            if indexes[id] == nil {
                indexes[id] = passages.count
                passages.append(Passage(id:id,status:row[3]))
            }
            guard let i = indexes[id] else { continue }
            if row[1] == "userMessage" {
                let parts = (item["content"] as? [Object] ?? []).compactMap { part -> String? in
                    part["type"] as? String == "text" ? part["text"] as? String : nil
                }
                let text = parts.joined(separator:"\n").trimmed
                if !text.isEmpty {
                    if !passages[i].question.isEmpty { passages[i].question += "\n" }
                    passages[i].question += text
                }
            } else {
                let moderation = item["moderation"] as? Object
                let display = (moderation?["display"] as? Object)?["mode"] as? String
                guard moderation?["moderated"] as? Bool != true, !["hide","block"].contains(display ?? ""),
                      let text = (item["text"] as? String)?.trimmed, !text.isEmpty else { continue }
                switch item["phase"] as? String {
                case "commentary": passages[i].progress.append(text)
                case "final_answer",nil: passages[i].answer = text
                default: continue
                }
            }
        }
        return Snapshot(topic:t,passages:passages.reversed().filter { !$0.question.isEmpty || !$0.text.isEmpty })
    }
}
