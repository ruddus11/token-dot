import Foundation

enum Report {
    static func run(_ rows: [Usage], json: Bool) throws {
        let now = Date()
        if json {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            print(String(decoding: try encoder.encode(rows), as: UTF8.self))
            return
        }
        print("TokenDot  \(ClockText.format(now, "yyyy-MM-dd HH:mm:ss ZZZZZ"))")
        for row in rows { print(line(row, now: now)) }
    }

    static func line(_ row: Usage, now: Date) -> String {
        let name = row.account == .gemini ? row.account.name : row.account.rawValue
        let values = [300, 10080].enumerated().map { index, minutes in
            if row.account == .grok && index == 0 { return row.missingLabel(at: index) }
            return row.limits.first { $0.minutes == minutes }.map { describe($0, row, now) }
                ?? ((index == 0 ? "5시간" : "주간") + " 데이터 없음")
        }
        let other = row.limits.filter { $0.minutes != 300 && $0.minutes != 10080 }
            .map { describe($0, row, now) }
        let detail = row.reason ?? row.issue.map { "\($0) · \(ClockText.format(row.sampledAt, "HH:mm")) 값" } ?? "기록 \(ClockText.format(row.sampledAt, "MM-dd HH:mm:ss"))"
        let details = detail == "데이터 없음" ? [] : [detail]
        return ([name] + values + other + details).joined(separator: " | ")
    }

    private static func describe(_ limit: Limit, _ row: Usage, _ now: Date) -> String {
        let reset = limit.reset.map { ClockText.format($0) } ?? "시각 미제공"
        let stale = row.staleLabel(for: limit, now: now).map { " (\($0))" } ?? ""
        return "\(limit.label) \(limit.display) 초기화 \(reset)\(stale)"
    }
}
