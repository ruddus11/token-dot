import Foundation

enum SelfTest {
    static func run() -> Bool {
        var total = 0
        var failures = 0
        func check(_ valid: Bool, _ label: String) {
            total += 1
            if !valid { failures += 1 }
            print((valid ? "ok   " : "FAIL ") + label)
        }

        let claude = Data(#"{"five_hour":{"utilization":80,"resets_at":"2025-02-02T01:00:00.123456+00:00"},"seven_day":{"utilization":21.5,"resets_at":"2025-02-06T04:00:00Z"}}"#.utf8)
        let row = try? ProviderUsage.parseClaude(claude, for: .claude2)
        check(row?.limits.map(\.percent) == [80, 21.5], "Claude percentages are already in percent")
        check(row?.limits.compactMap(\.reset).count == 2, "ISO resets with and without fractional seconds")
        check(row?.limits.first?.warning == true && row?.limits.last?.warning == false, "warning threshold")
        let noData = try? ProviderUsage.parseClaude(Data(#"{"five_hour":null,"seven_day":{}}"#.utf8), for: .claude)
        check(noData?.limits.isEmpty == true && noData?.reason != nil, "null does not mean zero")
        let zero = try? ProviderUsage.parseClaude(Data(#"{"five_hour":{"utilization":0}}"#.utf8), for: .claude)
        check(zero?.limits.first?.percent == 0 && zero?.limits.first?.reset == nil, "explicit zero, missing reset")
        check(ReadFailure.expired.reason != ReadFailure.loggedOut.reason, "expired and logged out are distinct")
        check(Account.allCases.map(\.rawValue) == ["claude","claude2","codex","codex2","gemini","grok"], "six stable rows")
        check(Limit(300, -1, nil) == nil && Limit(300, .nan, nil) == nil, "invalid values rejected")
        check(Limit(300, 79.99, nil)?.warning == false && Limit(300, 100, nil)?.warning == true, "warning boundaries")

        let weekly = #"{"window_minutes":10080,"used_percent":84,"resets_at":1800000000}"#
        let short = #"{"window_minutes":300,"used_percent":15}"#
        let month = #"{"window_minutes":43200,"used_percent":33.5}"#
        func event(_ primary: String, _ secondary: String = "null") -> String {
            """
            {"timestamp":"2026-01-01T00:00:00Z","type":"event_msg","payload":{"type":"token_count","rate_limits":{"primary":\(primary),"secondary":\(secondary)}}}
            """
        }
        func parse(_ text: String) -> Usage? { CodexUsage.parse(Data(text.utf8), for: .codex) }
        let weeklyOnly = parse(event(weekly))
        check(weeklyOnly?.slots[0] == nil && weeklyOnly?.slots[1]?.label == "주간", "weekly primary without session")
        check(weeklyOnly?.limits.first?.reset?.timeIntervalSince1970 == 1800000000, "epoch reset in seconds")
        check(parse(event(weekly, short))?.slots.compactMap { $0?.minutes } == [300,10080], "swapped primary/secondary")
        check(parse(event("null", weekly))?.slots[1]?.percent == 84, "missing primary")
        check(parse(event(month))?.slots[1]?.label == "30일", "monthly is not weekly")
        check(parse(event(month))?.missingLabel(at: 0) == "5시간·주간 기록 없음", "both normal windows absent")
        let modelLimit = event(short).replacingOccurrences(of: "\"primary\":", with: "\"limit_id\":\"other\",\"primary\":")
        check(parse(modelLimit) == nil, "do not substitute another quota for the plan")
        check(parse(event("null")) == nil && parse("broken") == nil, "empty and incomplete events")
        check(parse(event(short).replacingOccurrences(of: "token_count", with: "other")) == nil, "ignore unrelated events")
        if let sample = parse(event(short)) {
            let later = sample.sampledAt.addingTimeInterval(18000)
            check(Usage.peak([sample], now: later) == nil, "exclude a full-window-old reading")
            check(Usage.peak([sample], now: later.addingTimeInterval(-1))?.percent == 15, "fresh until expiry")
        } else { check(false, "short limit") }
        check(Limit(300, 90, Date.distantPast)?.stale(since: Date(), now: Date()) == true, "reset passed")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("TokenDot-\(UUID())")
        let path = folder.appendingPathComponent("first.jsonl")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let fixture = event(short) + "\n" + event(month) + "\n{truncated"
            try Data(fixture.utf8).write(to: path)
            let latest = try CodexUsage.lastEvent(in: path, for: .codex2, chunk: 17)
            check(latest?.limits.first?.minutes == 43200, "reverse scan across chunks, skip truncated tail")
            let older = event(weekly).replacingOccurrences(of: "2026-01-01", with: "2025-12-31")
            try Data(older.utf8).write(to: folder.appendingPathComponent("last-write.jsonl"))
            check(CodexUsage.read(.codex2, root: folder).limits.first?.minutes == 43200, "latest event wins over last file write")
        } catch { check(false, "reverse scan fixture") }
        do { try testGemini(check) }
        catch { check(false, "Gemini fixture") }
        do { try testGrok(check) }
        catch { check(false, "Grok fixture") }
        testV4(check)
        testPaths(check)
        print("\(total - failures)/\(total) passed")
        return failures == 0
    }

    private static func testPaths(_ check: (Bool, String) -> Void) {
        let home = "/home/example"
        let cases: [(PathSetting, String)] = [
            (.agy, home + "/.local/bin/agy"),
            (.claude2, home + "/.claude-acct2"),
            (.codex2, home + "/.codex2"),
            (.grok, home + "/Library/Application Support/TokenDot/grok.json"),
        ]
        check(cases.map(\.0.rawValue) == ["TOKENDOT_AGY", "TOKENDOT_CLAUDE2_DIR", "TOKENDOT_CODEX2_DIR", "TOKENDOT_GROK_FILE"],
              "path setting names")
        for (setting, standard) in cases {
            let key = setting.rawValue
            func path(_ env: String?, stored: String? = nil) -> String {
                setting.path(env: env.map { [key: $0] } ?? [:], stored: { _ in stored }, home: home)
            }
            check(path(nil) == standard, "\(key) default")
            check(path("/opt/example/custom") == "/opt/example/custom", "\(key) custom value")
            check(path("") == standard && path("  ", stored: "/opt/example/stored") == standard, "\(key) empty means default")
            check(path("~/custom dir") == home + "/custom dir" && path("~") == home, "\(key) tilde expansion")
            check(path("/opt/~/custom") == "/opt/~/custom", "\(key) only a leading tilde expands")
            check(path(nil, stored: "~/stored") == home + "/stored", "\(key) app preference without environment")
            check(path("/opt/example/env", stored: "/opt/example/stored") == "/opt/example/env", "\(key) environment beats preference")
            check(path(nil, stored: "") == standard, "\(key) empty preference means default")
        }
        func service(_ env: [String: String]) -> String {
            Account.claude2.keychainService(directory: PathSetting.claude2.path(env: env, stored: { _ in nil }, home: home))
        }
        check(service([:]) == "Claude Code-credentials-" + "c00b1f8a", "Claude 2 Keychain service for the default folder")
        check(service(["TOKENDOT_CLAUDE2_DIR": "~/claude-work"]) == "Claude Code-credentials-" + "5b52c203", "Claude 2 Keychain service follows the folder")
        check(service(["TOKENDOT_CLAUDE2_DIR": "~/claude-work/"]) == service(["TOKENDOT_CLAUDE2_DIR": "/home/example/claude-work"]), "Claude 2 Keychain service ignores tilde and trailing slash")
        check(Account.claude.keychainService(directory: home + "/.claude") == "Claude Code-credentials", "first Claude Keychain service has no suffix")
        let env = ["TOKENDOT_CLAUDE2_DIR": "/opt/example/c2", "TOKENDOT_CODEX2_DIR": "/opt/example/x2"]
        func folder(_ account: Account) -> String { account.directory(env: env, stored: { _ in nil }, home: home).path }
        check(folder(.claude2) + "/.credentials.json" == "/opt/example/c2/.credentials.json", "Claude 2 credentials file follows the folder")
        check(folder(.codex2) + "/sessions" == "/opt/example/x2/sessions", "Codex 2 sessions follow the folder")
        check(folder(.claude) == home + "/.claude" && folder(.codex) == home + "/.codex", "first accounts are not affected")
    }

    private final class Box: @unchecked Sendable { var value: Usage? }

    private static func wait(_ work: @escaping @Sendable () async -> Usage) -> Usage {
        let box = Box(), done = DispatchSemaphore(value: 0)
        Task.detached { box.value = await work(); done.signal() }
        done.wait()
        return box.value!
    }

    private static func testGemini(_ check: (Bool, String) -> Void) throws {
        func agy(_ week: String, _ five: String, group: String = "Gemini Models") -> Data {
            Data("""
            {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[
             {"name":"\(group)","buckets":[{"window":"weekly",\(week)},{"window":"5h",\(five)}]},
             {"name":"Claude and GPT models","buckets":[{"window":"weekly","remaining_fraction":0.01}]}]}}}
            """.utf8)
        }
        let used = try AntigravityUsage.parse(agy(#""remaining_fraction":0.625,"reset_time":"2030-01-08T00:00:00Z""#,
                                                  #""remaining_fraction":0.2,"reset_time":"2030-01-01T05:00:00Z""#))
        check(used.slots.compactMap { $0?.minutes } == [300, 10080], "Antigravity has 5-hour and weekly windows")
        check(used.slots.compactMap { $0?.percent } == [80, 37.5], "Antigravity shows used, not remaining; other groups ignored")
        check(used.slots[1]?.reset == ClockText.parse("2030-01-08T00:00:00Z"), "Antigravity reset time of a used window")
        let idle = try AntigravityUsage.parse(agy(#""remaining_fraction":1,"reset_time":"2030-01-08T00:00:00Z""#, #""remaining_fraction":1"#))
        check(idle.limits.allSatisfy { $0.percent == 0 && $0.reset == nil }, "Antigravity untouched windows drop the rolling reset")
        check(idle.limits.allSatisfy { ResetText.describe($0, now: Date(), account: .gemini) == "사용 시작 전" }, "Antigravity untouched windows read as unstarted")
        do { _ = try AntigravityUsage.parse(agy(#""remaining_fraction":1"#, #""remaining_fraction":1"#, group: "Other")); check(false, "Antigravity without Gemini group") }
        catch ReadFailure.noGeminiQuota { check(true, "Antigravity without Gemini group") }
        check((try? AntigravityUsage.parse(Data("{".utf8))) == nil, "Antigravity malformed output")
        check(AntigravityUsage.classify("Eligibility check failed: Your current account is not eligible for Antigravity. Verify your account...").reason.hasPrefix("계정 인증 필요"), "Antigravity eligibility failure")
        check(AntigravityUsage.classify("Error: You are not logged in").reason.hasPrefix("로그인 필요"), "Antigravity logged out")
        check(AntigravityUsage.classify("boom").reason == "조회 실패 · agy usage 오류", "Antigravity unknown failure hides raw text")
        check(Report.line(idle, now: Date()).hasPrefix("Antigravity (Gemini) | 5시간 0%"), "report names the Antigravity row")

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("TokenDot-cache-\(UUID())")
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        final class Calls: @unchecked Sendable { var count = 0 }
        let calls = Calls()
        func poll(_ after: TimeInterval, _ result: Result<Double, Error>) -> Usage {
            wait {
                await UsageCache.read(.claude, in: folder, policy: .claude, now: t0.addingTimeInterval(after)) {
                    calls.count += 1
                    return Usage(.claude, limits: [Limit(300, try result.get(), nil)!])
                }
            }
        }
        check(poll(0, .success(42)).limits.first?.percent == 42 && calls.count == 1, "cache: first poll fetches")
        check(poll(30, .success(99)).limits.first?.percent == 42 && calls.count == 1, "cache: a second process inside the gap does not poll")
        let limited = poll(120, .failure(ReadFailure.rateLimited(900)))
        check(limited.limits.first?.percent == 42 && limited.sampledAt == t0, "cache: 429 keeps last values and their time")
        check(limited.issue == "조회 요청 한도 초과", "cache: 429 is named")
        check(limited.note(now: t0.addingTimeInterval(120)) == "조회 제한\n\(ClockText.format(t0, "HH:mm")) 값", "cache: held row shows when the value was read")
        check(poll(1000, .success(99)).limits.first?.percent == 42 && calls.count == 2, "cache: Retry-After is respected")
        check(poll(1021, .success(55)).limits.first?.percent == 55 && calls.count == 3, "cache: polling resumes after Retry-After")
        check(poll(4000, .failure(URLError(.timedOut))).issue == "응답 시간 초과", "cache: network failure keeps values with no 30-minute cutoff")
        let out = poll(5000, .failure(ReadFailure.loggedOut))
        check(out.limits.isEmpty && out.reason == "로그아웃", "cache: logout clears values")
        check(poll(5001, .success(7)).limits.first?.percent == 7, "cache: a local credential failure does not delay the next poll")
        let stored = (try? String(contentsOf: folder.appending(path: "claude.json"), encoding: .utf8)) ?? ""
        check(stored.contains("percent") && !stored.lowercased().contains("token"), "cache: file holds usage only")

        check(ReadFailure.retryAfter("120") == 120 && ReadFailure.retryAfter(nil) == nil, "Retry-After in seconds")
        check(ReadFailure.retryAfter("Fri, 15 Jan 2027 08:05:00 GMT", now: t0) == 300, "Retry-After as an HTTP date")
    }

    private static func testGrok(_ check: (Bool, String) -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("TokenDot-weekly-\(UUID()).json")
        func read(_ text: String) throws -> Usage {
            try Data(text.utf8).write(to: url)
            return GrokUsage.read(from: url)
        }
        func unavailable(_ row: Usage) -> Bool {
            row.account == .grok && row.limits.isEmpty && row.reason == "데이터 없음"
        }
        check(unavailable(GrokUsage.read(from: url)) && !FileManager.default.fileExists(atPath: url.path),
              "Grok missing file stays absent")
        let fixture = """
        {"weekly_used_percent":42.5,"weekly_resets_at":"2030-01-22T09:00:00+09:00",
         "updated_at":"2030-01-17T12:00:00+0900","plan":"Example","source":"example"}
        """
        let row = try read(fixture)
        guard let weekly = row.slots[1] else { check(false, "Grok weekly reading"); return }
        check(row.account == .grok && row.slots[0] == nil && row.missingLabel(at: 0) == "5시간 없음"
              && weekly.minutes == 10080 && weekly.display == "42.5%", "Grok weekly only, decimal percent")
        check(row.sampledAt == ClockText.parse("2030-01-17T03:00:00Z"), "Grok update offset +0900")
        check(weekly.reset == ClockText.parse("2030-01-22T00:00:00Z"), "Grok reset offset +09:00")
        let boundary = row.sampledAt.addingTimeInterval(6 * 3600)
        let later = boundary.addingTimeInterval(1)
        check(Usage.peak([row], now: boundary) == weekly, "Grok fresh at exactly six hours")
        check(row.staleLabel(for: weekly, now: later) == "6시간 전" && Usage.peak([row], now: later) == nil,
              "Grok stale after six hours, excluded from peak")
        check(Usage.peak([Usage(.codex, at: row.sampledAt, limits: [weekly])], now: later) == weekly,
              "Grok age rule does not affect other accounts")
        check(unavailable(try read("{")), "Grok invalid JSON clears the reading")
        for field in ["weekly_used_percent", "weekly_resets_at", "updated_at", "plan", "source"] {
            check(unavailable(try read(fixture.replacingOccurrences(of: field, with: "missing"))),
                  "Grok missing \(field)")
        }
        for value in ["-0.1", "100.1", "null", "true", #""42.5""#] {
            check(unavailable(try read(fixture.replacingOccurrences(of: "42.5", with: value))),
                  "Grok invalid percent \(value)")
        }
        check(unavailable(try read(fixture.replacingOccurrences(of: "+0900", with: "+0900bad"))),
              "Grok malformed update time")
        check(unavailable(try read(fixture.replacingOccurrences(of: "01-22", with: "01-35"))),
              "Grok invalid reset date")
        for value in [0, 80, 100] {
            let limit = try read(fixture.replacingOccurrences(of: "42.5", with: String(value))).limits.first
            check(limit?.percent == Double(value) && limit?.warning == (value >= 80),
                  "Grok reread \(value)% and warning threshold")
        }
    }

    private final class FakeLoginService: LoginService {
        var state: LoginState
        var fails = false
        var calls: [String] = []
        init(_ state: LoginState) { self.state = state }
        func register() throws {
            calls.append("register")
            if fails { throw CocoaError(.fileWriteUnknown) }
            state = .on
        }
        func unregister() throws {
            calls.append("unregister")
            if fails { throw CocoaError(.fileWriteUnknown) }
            state = .off
        }
    }

    private static func testV4(_ check: (Bool, String) -> Void) {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func text(_ seconds: TimeInterval?, percent: Double = 40, minutes: Int = 300) -> String {
            ResetText.describe(Limit(minutes, percent, seconds.map { now.addingTimeInterval($0) })!, now: now)
        }
        func clock(_ seconds: TimeInterval) -> String {
            let date = now.addingTimeInterval(seconds)
            return ClockText.format(date, Calendar.current.isDate(date, inSameDayAs: now) ? "HH:mm" : "MM-dd HH:mm")
        }
        check(text(3 * 3600 + 15 * 60) == "3시간 15분 뒤 · " + clock(3 * 3600 + 15 * 60), "reset in hours and minutes")
        check(text(2 * 3600) == "2시간 뒤 · " + clock(7200), "reset on a whole hour")
        check(text(42 * 60 + 59) == "42분 뒤 · " + clock(42 * 60 + 59), "reset in minutes, rounded down")
        check(text(30) == "1분 안에 · " + clock(30), "reset within a minute")
        check(text(5 * 86400 + 8 * 3600 + 120, minutes: 10080) == "5일 8시간 뒤 · " + clock(5 * 86400 + 8 * 3600 + 120), "reset in days and hours")
        check(text(23 * 86400 + 60, minutes: 43200) == "23일 뒤 · " + clock(23 * 86400 + 60), "reset on whole days")
        check(text(-1) == ClockText.format(now.addingTimeInterval(-1)) + " 초기화", "passed reset has no countdown")
        check(text(nil, percent: 0) == "사용 시작 전", "unstarted session window")
        check(text(nil, percent: 12) == "초기화 시각 미제공", "used window without reset stays unknown")
        check(text(nil, percent: 0, minutes: 10080) == "초기화 시각 미제공", "only the session window can be unstarted")

        let limit = Limit(10080, 87, now.addingTimeInterval(86400))!
        func row(_ account: Account, age: TimeInterval) -> Usage {
            Usage(account, at: now.addingTimeInterval(-age), limits: [limit])
        }
        check(row(.codex, age: 3599).note(now: now) == nil, "recent record has no age note")
        check(row(.codex, age: 2 * 3600 + 60).note(now: now) == "2시간 전 기록", "codex record age in hours")
        check(row(.codex2, age: 3 * 86400).note(now: now) == "3일 전 기록", "codex record age in days")
        check(row(.grok, age: 7 * 3600).note(now: now) == nil, "Grok stale label is not duplicated")
        check(Usage(.gemini, reason: "x").note(now: now) == nil, "no age note without values")

        check(ReadFailure.network(.notConnectedToInternet) == "인터넷 연결 없음", "offline message")
        check(ReadFailure.network(.timedOut) == "응답 시간 초과", "timeout message")
        check(ReadFailure.network(.cannotParseResponse) == "네트워크 오류", "no raw error code")
        check(ReadFailure.http(503).reason == "서버 오류 (HTTP 503)", "5xx message")
        check(ReadFailure.expired.reason(for: .claude2) == "로그인 만료 · Claude Code를 한 번 쓰면 복구", "Claude expiry says how to recover")
        check(ReadFailure.expired.reason(for: .codex) == "로그인 만료", "expiry hint is Claude only")
        check(ReadFailure.http(429).transient && ReadFailure.http(502).transient, "429 and 5xx are transient")
        check(!ReadFailure.http(401).transient && !ReadFailure.expired.transient && !ReadFailure.loggedOut.transient, "auth failures are not transient")

        let good = row(.claude, age: 125)
        let blip = Usage(.claude, at: now, reason: "인터넷 연결 없음", transient: true)
        let held = Usage.merged(previous: good, new: blip, now: now)
        check(held.limits == good.limits && held.sampledAt == good.sampledAt, "transient failure keeps the last values")
        check(held.note(now: now) == "인터넷 연결 없음\n\(ClockText.format(good.sampledAt, Calendar.current.isDate(good.sampledAt, inSameDayAs: now) ? "HH:mm" : "MM-dd")) 값", "held values are labelled")
        check(Report.line(held, now: now).contains("인터넷 연결 없음"), "report names the failure behind held values")
        check(Usage.merged(previous: held, new: blip, now: now).limits == good.limits, "a second failure still holds")
        check(Usage.merged(previous: good, new: blip, now: now.addingTimeInterval(1800)).limits.isEmpty, "held values expire after 30 minutes")
        check(Usage.merged(previous: good, new: Usage(.claude, reason: "로그아웃"), now: now).limits.isEmpty, "logout clears values at once")
        check(Usage.merged(previous: Usage(.claude, reason: "조회 중"), new: blip, now: now).reason == "인터넷 연결 없음", "nothing to hold shows the error")
        check(Usage.merged(previous: held, new: good, now: now).issue == nil, "success clears the failure label")

        check(RefreshPolicy.wait(lastStart: nil, now: now) == 0, "first refresh is immediate")
        check(RefreshPolicy.wait(lastStart: now.addingTimeInterval(-18), now: now) == 42, "manual refresh waits out the 60s limit")
        check(RefreshPolicy.wait(lastStart: now.addingTimeInterval(-59.4), now: now) == 1, "partial seconds round up")
        check(RefreshPolicy.wait(lastStart: now.addingTimeInterval(-60), now: now) == 0, "limit ends at 60s")
        check(RefreshPolicy.wait(lastStart: now.addingTimeInterval(500), now: now) == 60, "clock moving back cannot block for long")
        check(Account.allCases.filter(\.isLocal) == [.codex, .codex2, .grok], "only file-backed accounts reread inside the limit")

        let off = FakeLoginService(.off)
        MainActor.assumeIsolated {
            let item = LoginItem(service: off)
            check(item.label == "꺼짐" && off.calls.isEmpty, "reading login state registers nothing")
            item.toggle()
            check(item.label == "켜짐" && off.calls == ["register"], "toggle registers")
            item.toggle()
            check(item.label == "꺼짐" && off.calls == ["register", "unregister"], "toggle unregisters")
            off.fails = true
            item.toggle()
            check(item.label == "변경 실패", "registration failure is shown")
            off.fails = false
            off.state = .on
            item.reload()
            check(item.label == "켜짐", "reload picks up a change made in System Settings")
            let pending = FakeLoginService(.needsApproval)
            let waiting = LoginItem(service: pending)
            waiting.toggle()
            check(waiting.label == "시스템 설정에서 허용 필요" && !pending.calls.contains("register"), "approval pending never re-registers")
        }

        check(CLIMode.parse([]) == .app, "no arguments launches the app")
        check(CLIMode.parse(["-psn_0_12345"]) == .app, "LaunchServices argument launches the app")
        check(CLIMode.parse(["--help"]) == .help && CLIMode.parse(["-h"]) == .help, "--help does not launch the app")
        check(CLIMode.parse(["--verison"]) == .invalid("--verison"), "unknown option does not launch the app")
        check(CLIMode.parse(["stray"]) == .invalid("stray"), "stray word does not launch the app")
        check(CLIMode.parse(["--selftest"]) == .selftest && CLIMode.parse(["--panel-check"]) == .panelCheck, "diagnostic modes")
        check(CLIMode.parse(["--report", "--json"]) == .output, "report with json")
        check(CLIMode.parse(["--report", "--render", "Screenshots"]) == .output, "render takes a directory")
        check(CLIMode.parse(["--json"]) == .invalid("--json"), "json alone does not launch the app")
    }
}
