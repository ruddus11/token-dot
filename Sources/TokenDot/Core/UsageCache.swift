import Foundation

/// Last answer per polled account, shared by the app and `--report` so they do not poll twice
/// and a failed poll does not erase the values. Holds percentages and times only, never credentials.
enum UsageCache {
    static let folder = URL.applicationSupportDirectory.appending(path: "TokenDot/cache", directoryHint: .isDirectory)

    struct Policy {
        /// Gap between successful polls, and between retries of a failed one.
        let every: TimeInterval
        let retry: TimeInterval
        static let claude = Policy(every: 110, retry: 60)
        // Each agy run takes about 4s and leaves a log file in its own folder.
        static let antigravity = Policy(every: 900, retry: 300)
    }

    private struct Record: Codable {
        struct Window: Codable {
            let minutes: Int
            let percent: Double
            let reset: Double?
        }
        var windows: [Window]
        var sampledAt: Double
        var nextAt: Double
        var issue: String?

        func usage(_ account: Account) -> Usage {
            let limits = windows.compactMap { Limit($0.minutes, $0.percent, $0.reset.map(Date.init(timeIntervalSince1970:))) }
            return Usage(account, at: Date(timeIntervalSince1970: sampledAt), limits: limits, reason: issue,
                         issue: limits.isEmpty ? nil : issue)
        }
    }

    static func read(_ account: Account, in folder: URL = folder, policy: Policy,
                     now: Date = Date(), fetch: () async throws -> Usage) async -> Usage {
        let file = folder.appending(path: account.rawValue + ".json")
        let saved = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
        let time = now.timeIntervalSince1970
        if let saved, saved.nextAt > time, saved.nextAt - time < 6 * 3600 { return saved.usage(account) }

        var record = saved ?? Record(windows: [], sampledAt: time, nextAt: 0, issue: "조회 중")
        // Claim the slot first, so a second process starting now waits instead of polling too.
        record.nextAt = time + 35
        save(record, to: file)
        do {
            let usage = try await fetch()
            record = Record(windows: usage.limits.compactMap { limit in
                limit.minutes.map { .init(minutes: $0, percent: limit.percent, reset: limit.reset?.timeIntervalSince1970) }
            }, sampledAt: now.timeIntervalSince1970, nextAt: time + policy.every, issue: usage.reason)
        } catch {
            let failure = error as? ReadFailure
            if let failure, !failure.keepsLastValues { record.windows = [] }
            if let code = (error as? URLError)?.code {
                record.issue = ReadFailure.network(code)
            } else {
                record.issue = (failure ?? .invalidData).reason(for: account)
            }
            switch failure {
            case .rateLimited(let after): record.nextAt = time + min(6 * 3600 - 1, max(60, after ?? 300))
            // Decided from the local credential without a request, so recheck on the next poll.
            case .loggedOut, .expired, .keychain, .unreadable, .unknownExpiry: record.nextAt = 0
            default: record.nextAt = time + policy.retry
            }
        }
        save(record, to: file)
        return record.usage(account)
    }

    private static func save(_ record: Record, to file: URL) {
        guard let data = try? JSONEncoder().encode(record) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }
}
