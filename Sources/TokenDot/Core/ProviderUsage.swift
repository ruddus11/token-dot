import Foundation
import CryptoKit

enum ReadFailure: Error {
    case loggedOut, expired, keychain, unreadable, unknownExpiry, invalidData
    case noAntigravity, noGeminiQuota, verifyAccount, antigravityLogin, antigravityFailed
    case http(Int)
    case rateLimited(TimeInterval?)

    var reason: String {
        switch self {
        case .loggedOut: "로그아웃"
        case .expired: "로그인 만료"
        case .keychain: "키체인 읽기 실패"
        case .unreadable: "인증 정보 읽기 실패"
        case .unknownExpiry: "인증 만료 시각 확인 불가"
        case .invalidData: "응답 형식 오류"
        case .noAntigravity: "사용량 미지원 · 개인용 Gemini CLI 종료, Antigravity CLI 없음"
        case .noGeminiQuota: "사용량 미지원 · Antigravity 응답에 Gemini 한도 없음"
        case .verifyAccount: "계정 인증 필요 · Antigravity 이용 자격 확인 실패"
        case .antigravityLogin: "로그인 필요 · Antigravity CLI (agy)"
        case .antigravityFailed: "조회 실패 · agy usage 오류"
        case .http(401): "재로그인 필요"
        case .http(403): "사용량 조회 권한 없음"
        case .rateLimited, .http(429): "조회 요청 한도 초과"
        case .http(let status) where (500...599).contains(status): "서버 오류 (HTTP \(status))"
        case .http(let status): "조회 실패 (HTTP \(status))"
        }
    }

    func reason(for account: Account) -> String {
        if case .expired = self, account == .claude || account == .claude2 {
            return reason + " · Claude Code를 한 번 쓰면 복구"
        }
        return reason
    }

    /// Whether the previous answer is still worth showing next to this failure.
    var keepsLastValues: Bool {
        switch self {
        case .loggedOut, .antigravityLogin, .noAntigravity, .http(401), .http(403): false
        default: true
        }
    }

    static func retryAfter(_ header: String?, now: Date = Date()) -> TimeInterval? {
        guard let header = header?.trimmingCharacters(in: .whitespaces) else { return nil }
        if let seconds = TimeInterval(header), seconds.isFinite, seconds >= 0 { return seconds }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f.date(from: header).map { max(0, $0.timeIntervalSince(now)) }
    }

    var transient: Bool {
        if case .rateLimited = self { return true }
        guard case .http(let status) = self else { return false }
        return status == 429 || (500...599).contains(status)
    }

    static func network(_ code: URLError.Code) -> String {
        switch code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: "인터넷 연결 없음"
        case .timedOut: "응답 시간 초과"
        default: "네트워크 오류"
        }
    }
}

// Decode only fields required for a read. Never invoke a CLI login flow or use a refresh token.
private enum Credentials {
    struct Claude: Decodable {
        struct OAuth: Decodable {
            let accessToken: String?
            let expiresAt: Double?
        }
        let claudeAiOauth: OAuth?
    }
    static func read(_ account: Account) throws -> String {
        let auth = try JSONDecoder().decode(Claude.self, from: claudeData(account)).claudeAiOauth
        let (token, expiry) = (auth?.accessToken, auth?.expiresAt)
        guard let token, !token.isEmpty else { throw ReadFailure.loggedOut }
        guard let expiry else { throw ReadFailure.unknownExpiry }
        guard expiry / 1000 > Date().timeIntervalSince1970 else { throw ReadFailure.expired }
        guard !token.contains(where: { $0.isWhitespace }) else { throw ReadFailure.unreadable }
        return token
    }

    private static func file(_ url: URL) throws -> Data {
        guard FileManager.default.fileExists(atPath: url.path) else { throw ReadFailure.loggedOut }
        guard let data = try? Data(contentsOf: url) else { throw ReadFailure.unreadable }
        return data
    }

    private static func claudeData(_ account: Account) throws -> Data {
        var service = "Claude Code-credentials"
        if account == .claude2 {
            let digest = SHA256.hash(data: Data(account.directory.path.utf8))
            service += "-" + digest.prefix(4).map { String(format: "%02x", $0) }.joined()
        }
        // The account-specific Keychain item takes precedence over obsolete credential files.
        // Keep its output on an anonymous pipe, away from terminal, arguments and log files.
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        task.arguments = ["find-generic-password", "-s", service, "-w"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardInput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try task.run()
        let timeout = DispatchWorkItem { if task.isRunning { task.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: timeout)
        defer { timeout.cancel() }
        let data = try pipe.fileHandleForReading.readToEnd()
        task.waitUntilExit()
        if task.terminationStatus == 44 {
            return try file(account.directory.appendingPathComponent(".credentials.json"))
        }
        guard task.terminationStatus == 0, let data else { throw ReadFailure.keychain }
        return data
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum ProviderUsage {
    static func read(_ account: Account) async -> Usage {
        switch account {
        case .codex, .codex2: CodexUsage.read(account)
        case .grok: GrokUsage.read()
        case .gemini:
            await UsageCache.read(account, policy: .antigravity) { try await AntigravityUsage.fetch() }
        case .claude, .claude2:
            await UsageCache.read(account, policy: .claude) {
                let token = try credential(account)
                return try parseClaude(try await request("https://api.anthropic.com/api/oauth/usage", token), for: account)
            }
        }
    }

    private static func credential(_ account: Account) throws -> String {
        do { return try Credentials.read(account) }
        catch let error as ReadFailure { throw error }
        catch { throw ReadFailure.unreadable }
    }

    private static func request(_ address: String, _ token: String) async throws -> Data {
        guard let url = URL(string: address) else { throw ReadFailure.invalidData }
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 10
        let session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var req = URLRequest(url: url)
        req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw ReadFailure.invalidData }
        if http.statusCode == 429 { throw ReadFailure.rateLimited(ReadFailure.retryAfter(http.value(forHTTPHeaderField: "Retry-After"))) }
        guard http.statusCode == 200 else { throw ReadFailure.http(http.statusCode) }
        return data
    }

    static func parseClaude(_ data: Data, for account: Account) throws -> Usage {
        struct Response: Decodable {
            struct Window: Decodable {
                let utilization: Double?
                let resets_at: String?
            }
            let five_hour: Window?
            let seven_day: Window?
        }
        let obj = try JSONDecoder().decode(Response.self, from: data)
        let windows = [(300, obj.five_hour), (10080, obj.seven_day)].compactMap {
            Limit($0.0, $0.1?.utilization, ClockText.parse($0.1?.resets_at))
        }
        return Usage(account, limits: windows, reason: "응답에 한도 정보 없음")
    }
}
