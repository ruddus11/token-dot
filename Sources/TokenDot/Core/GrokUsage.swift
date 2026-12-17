import Foundation

enum GrokUsage {
    private struct Snapshot: Decodable {
        let weekly_used_percent: Double
        let weekly_resets_at: Date
        let updated_at: Date
        let plan: String
        let source: String
    }

    private static let file = URL.applicationSupportDirectory
        .appending(path: "TokenDot/grok.json")

    static func read(from url: URL = file) -> Usage {
        // The bot owns this file. A partial update can be retried on the next poll.
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        formatter.isLenient = false
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .formatted(formatter)
        guard let data = try? Data(contentsOf: url),
              let snapshot = try? decoder.decode(Snapshot.self, from: data),
              !snapshot.plan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !snapshot.source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              (0...100).contains(snapshot.weekly_used_percent),
              let weekly = Limit(10080, snapshot.weekly_used_percent, snapshot.weekly_resets_at)
        else { return Usage(.grok, reason: "데이터 없음") }
        return Usage(.grok, at: snapshot.updated_at, limits: [weekly])
    }
}
