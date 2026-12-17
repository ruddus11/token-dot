import Foundation
import CryptoKit

enum Account: String, CaseIterable, Codable, Identifiable {
    case claude, claude2, codex, codex2, gemini, grok
    var id: Self { self }

    // Read from files on this Mac, so rereading is not subject to the network poll limit.
    var isLocal: Bool { [.codex, .codex2, .grok].contains(self) }

    var name: String {
        switch self {
        case .claude: "Claude"
        case .claude2: "Claude 2"
        case .codex: "Codex"
        case .codex2: "Codex 2"
        case .gemini: "Antigravity (Gemini)"
        case .grok: "Grok"
        }
    }

    var directory: URL { directory() }

    func directory(env: [String: String] = ProcessInfo.processInfo.environment,
                   stored: (String) -> String? = PathSetting.preference,
                   home: String = PathSetting.userHome) -> URL {
        URL(fileURLWithPath: directoryPath(env: env, stored: stored, home: home), isDirectory: true)
    }

    func directoryPath(env: [String: String] = ProcessInfo.processInfo.environment,
                       stored: (String) -> String? = PathSetting.preference,
                       home: String = PathSetting.userHome) -> String {
        switch self {
        case .claude2: PathSetting.claude2.path(env: env, stored: stored, home: home)
        case .codex2: PathSetting.codex2.path(env: env, stored: stored, home: home)
        default: home + "/." + rawValue
        }
    }

    // Claude Code suffixes the Keychain item of a non-default config folder with a hash of its path.
    func keychainService(directory: String) -> String {
        let service = "Claude Code-credentials"
        guard self == .claude2 else { return service }
        let digest = SHA256.hash(data: Data(directory.precomposedStringWithCanonicalMapping.utf8))
        return service + "-" + digest.prefix(4).map { String(format: "%02x", $0) }.joined()
    }
}

struct Limit: Encodable, Equatable {
    let minutes: Int?
    let percent: Double
    let reset: Date?
    let model: String?

    init?(_ minutes: Int?, _ used: Double?, _ reset: Date?, model: String? = nil) {
        guard let used, used.isFinite, used >= 0, (minutes ?? 1) > 0,
              minutes != nil || model != nil else { return nil }
        self.minutes = minutes
        percent = used
        self.reset = reset
        self.model = model
    }

    var label: String {
        if let model { return model }
        switch minutes {
        case 300: return "5시간"
        case 10080: return "주간"
        case let n? where n % 1440 == 0: return "\(n / 1440)일"
        case let n? where n % 60 == 0: return "\(n / 60)시간"
        default: return "\(minutes ?? 0)분"
        }
    }

    var warning: Bool { percent >= 80 }
    var display: String {
        percent.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).precision(.fractionLength(0...2))) + "%"
    }

    func stale(since sample: Date, now: Date) -> Bool {
        if let reset, reset <= now { return true }
        guard let minutes else { return false }
        return now.timeIntervalSince(sample) >= Double(minutes) * 60
    }
}

struct Usage: Identifiable, Encodable {
    let account: Account
    let sampledAt: Date
    let limits: [Limit]
    let reason: String?
    /// The latest read failed and `limits` are the previous answer.
    let issue: String?
    /// The read failed in a way that is expected to pass on its own.
    let transient: Bool
    var id: Account { account }

    init(_ account: Account, at date: Date = Date(), limits: [Limit] = [], reason: String? = nil,
         issue: String? = nil, transient: Bool = false) {
        self.account = account
        sampledAt = date
        self.limits = limits
        self.reason = limits.isEmpty ? (reason ?? "한도 기록 없음") : nil
        self.issue = issue
        self.transient = transient
    }

    static func merged(previous: Usage, new: Usage, now: Date) -> Usage {
        guard new.transient, !previous.limits.isEmpty,
              now.timeIntervalSince(previous.sampledAt) < 1800 else { return new }
        return Usage(new.account, at: previous.sampledAt, limits: previous.limits, issue: new.reason)
    }

    /// Caption under the account name. Silent while the values are current.
    func note(now: Date) -> String? {
        if let issue {
            let head = issue.components(separatedBy: " · ")[0]
            let short = head == ReadFailure.http(429).reason ? "조회 제한" : (head.count <= 10 ? head : "조회 실패")
            let today = Calendar.current.isDate(sampledAt, inSameDayAs: now)
            return short + "\n" + ClockText.format(sampledAt, today ? "HH:mm" : "MM-dd") + " 값"
        }
        let age = now.timeIntervalSince(sampledAt)
        guard !limits.isEmpty, age >= 3600 else { return nil }
        if account == .grok && age > 6 * 3600 { return nil }
        return age < 86400 ? "\(Int(age / 3600))시간 전 기록" : "\(Int(age / 86400))일 전 기록"
    }

    // A longer single window belongs on the right, with its own period label.
    var slots: [Limit?] {
        if limits.count > 1 { return limits.sorted { ($0.minutes ?? 0) < ($1.minutes ?? 0) }.map(Optional.some) }
        let only = limits.first
        if let minutes = only?.minutes, minutes > 300 { return [nil, only] }
        return [only, nil]
    }

    func missingLabel(at index: Int) -> String {
        if account == .grok && index == 0 { return "5시간 없음" }
        if !limits.contains(where: { $0.minutes == 300 || $0.minutes == 10080 }) {
            return "5시간·주간 기록 없음"
        }
        return index == 0 ? "5시간 기록 없음" : "주간 기록 없음"
    }

    func staleLabel(for limit: Limit, now: Date) -> String? {
        let age = now.timeIntervalSince(sampledAt)
        if account == .grok && age > 6 * 3600 {
            return "\(Int(age / 3600))시간 전"
        }
        return limit.stale(since: sampledAt, now: now) ? "지난 기록" : nil
    }

    static func peak(_ rows: [Usage], now: Date) -> Limit? {
        rows.flatMap { row in
            row.limits.filter { row.staleLabel(for: $0, now: now) == nil }
        }.max { $0.percent < $1.percent }
    }
}

enum ClockText {
    static func parse(_ text: String?) -> Date? {
        guard let text else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions.insert(.withFractionalSeconds)
        return f.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }

    static func format(_ date: Date, _ pattern: String = "MM-dd HH:mm") -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = pattern
        return f.string(from: date)
    }
}

enum ResetText {
    static func describe(_ limit: Limit, now: Date, account: Account? = nil) -> String {
        guard let reset = limit.reset else {
            return (limit.minutes == 300 || account == .gemini) && limit.percent == 0 ? "사용 시작 전" : "초기화 시각 미제공"
        }
        let left = Int(reset.timeIntervalSince(now))
        guard left > 0 else { return ClockText.format(reset) + " 초기화" }
        let (days, hours, minutes) = (left / 86400, left % 86400 / 3600, left % 3600 / 60)
        let wait: String
        if days > 0 { wait = "\(days)일" + (hours > 0 ? " \(hours)시간" : "") + " 뒤" }
        else if hours > 0 { wait = "\(hours)시간" + (minutes > 0 ? " \(minutes)분" : "") + " 뒤" }
        else if minutes > 0 { wait = "\(minutes)분 뒤" }
        else { wait = "1분 안에" }
        let today = Calendar.current.isDate(reset, inSameDayAs: now)
        return wait + " · " + ClockText.format(reset, today ? "HH:mm" : "MM-dd HH:mm")
    }
}
