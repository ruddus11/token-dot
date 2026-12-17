import Foundation

enum CodexUsage {
    private struct Event: Decodable {
        struct Payload: Decodable {
            struct Limits: Decodable {
                struct Window: Decodable {
                    let used_percent: Double?
                    let window_minutes: Int?
                    let resets_at: Double?

                    var limit: Limit? {
                        Limit(window_minutes, used_percent, resets_at.map(Date.init(timeIntervalSince1970:)))
                    }
                }
                let limit_id: String?
                let primary: Window?
                let secondary: Window?
            }
            let type: String
            let rate_limits: Limits?
        }
        let timestamp: String
        let type: String
        let payload: Payload
    }

    static func parse(_ line: Data, for account: Account) -> Usage? {
        guard let event = try? JSONDecoder().decode(Event.self, from: line),
              event.type == "event_msg", event.payload.type == "token_count",
              let rates = event.payload.rate_limits,
              rates.limit_id == nil || rates.limit_id == "codex",
              let date = ClockText.parse(event.timestamp) else { return nil }
        let windows = [rates.primary?.limit, rates.secondary?.limit].compactMap { $0 }
        guard !windows.isEmpty else { return nil }
        return Usage(account, at: date, limits: windows)
    }

    static func read(_ account: Account, root: URL? = nil) -> Usage {
        let path = root ?? account.directory.appendingPathComponent("sessions")
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey, .isSymbolicLinkKey]
        var denied = false
        guard let files = FileManager.default.enumerator(at: path, includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles], errorHandler: { _, _ in denied = true; return true }) else {
            return Usage(account, reason: "세션 폴더 읽기 실패")
        }
        var candidates: [(URL, Date)] = []
        for case let file as URL in files where file.pathExtension == "jsonl" {
            guard let info = try? file.resourceValues(forKeys: Set(keys)), info.isRegularFile == true,
                  info.isSymbolicLink != true, let modified = info.contentModificationDate else { continue }
            candidates.append((file, modified))
        }
        var best: Usage?
        for (url, modified) in candidates.sorted(by: { $0.1 > $1.1 }) {
            // Active rollouts may append non-quota events after another file's newer sample.
            if let best, modified.timeIntervalSince(best.sampledAt) < -1 { break }
            do {
                if let row = try lastEvent(in: url, for: account), row.sampledAt > best?.sampledAt ?? .distantPast {
                    best = row
                }
            } catch { denied = true }
        }
        return best ?? Usage(account, reason: denied ? "세션 읽기 실패" : "세션에 한도 기록 없음")
    }

    // Search backwards in chunks. Ignore enormous unrelated tool output and incomplete JSON.
    static func lastEvent(in file: URL, for account: Account, chunk: Int = 65536) throws -> Usage? {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var offset = try handle.seekToEnd()
        var remainder = Data()
        let marker = Data("\"rate_limits\"".utf8)
        while offset > 0 {
            let count = min(Int(offset), chunk)
            offset -= UInt64(count)
            try handle.seek(toOffset: offset)
            guard var page = try handle.read(upToCount: count) else { break }
            page.append(remainder)
            var end = page.endIndex
            for index in page.indices.reversed() where page[index] == 10 {
                let line = page[(index + 1)..<end]
                if line.range(of: marker) != nil, let row = parse(line, for: account) { return row }
                end = index
            }
            remainder = Data(page[..<end].prefix(1 << 20))
        }
        return parse(remainder, for: account)
    }
}
