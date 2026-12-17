import Foundation

/// Gemini quota as reported by `agy usage --json`. No other agy command is ever run.
enum AntigravityUsage {
    static let binary = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/bin/agy")

    // A logged-out agy must not be able to put a browser or a login window on screen.
    private static let sandbox = #"(version 1)(allow default)(deny lsopen)(deny process-exec (literal "/usr/bin/open") (literal "/usr/bin/osascript"))"#

    static func fetch() async throws -> Usage {
        guard FileManager.default.isExecutableFile(atPath: binary.path) else { throw ReadFailure.noAntigravity }
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global().async { continuation.resume(with: Result { try run() }) }
        }
    }

    private static func run() throws -> Usage {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
        task.arguments = ["-p", sandbox, binary.path, "usage", "--json"]
        task.currentDirectoryURL = FileManager.default.temporaryDirectory
        task.standardInput = FileHandle.nullDevice
        // Output stays in memory: it is parsed or classified, never logged.
        let out = Pipe(), err = Pipe()
        task.standardOutput = out
        task.standardError = err
        try task.run()
        let timeout = DispatchWorkItem { if task.isRunning { task.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 30, execute: timeout)
        defer { timeout.cancel() }
        var errors = Data()
        let group = DispatchGroup()
        DispatchQueue.global().async(group: group) { errors = (try? err.fileHandleForReading.readToEnd()) ?? Data() }
        let data = (try? out.fileHandleForReading.readToEnd()) ?? Data()
        group.wait()
        task.waitUntilExit()
        if task.terminationReason == .uncaughtSignal { throw URLError(.timedOut) }
        if task.terminationStatus == 0, let usage = try? parse(data) { return usage }
        throw classify(String(decoding: data + errors, as: UTF8.self))
    }

    static func parse(_ data: Data) throws -> Usage {
        struct Response: Decodable {
            struct Command: Decodable {
                struct Payload: Decodable {
                    struct Group: Decodable {
                        struct Bucket: Decodable {
                            let window: String?
                            let remaining_fraction: Double?
                            let reset_time: String?
                        }
                        let name: String
                        let buckets: [Bucket]?
                    }
                    let groups: [Group]
                }
                let data: Payload
            }
            let status: String
            let command: Command
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        guard response.status == "SUCCESS" else { throw ReadFailure.invalidData }
        let buckets = response.command.data.groups.first { $0.name == "Gemini Models" }?.buckets ?? []
        let limits = buckets.compactMap { bucket -> Limit? in
            guard let minutes = ["5h": 300, "weekly": 10080][bucket.window ?? ""],
                  let left = bucket.remaining_fraction, (0...1).contains(left) else { return nil }
            let used = ((1 - left) * 10000).rounded() / 100
            // An untouched window reports "now + window" as its reset, which is not a real reset time.
            return Limit(minutes, used, left == 1 ? nil : ClockText.parse(bucket.reset_time))
        }
        guard !limits.isEmpty else { throw ReadFailure.noGeminiQuota }
        return Usage(.gemini, limits: limits)
    }

    static func classify(_ output: String) -> ReadFailure {
        let text = output.lowercased()
        if ["not eligible", "eligibility check failed", "verify your account"].contains(where: text.contains) {
            return .verifyAccount
        }
        if ["not logged in", "not signed in", "log in", "login", "sign in", "unauthenticated", "authentication"]
            .contains(where: text.contains) { return .antigravityLogin }
        return .antigravityFailed
    }
}
