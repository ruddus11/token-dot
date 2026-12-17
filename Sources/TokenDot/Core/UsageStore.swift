import Foundation
import Combine

enum RefreshPolicy {
    static let minimum: TimeInterval = 60

    /// Whole seconds until a network poll is allowed again.
    static func wait(lastStart: Date?, now: Date) -> Int {
        guard let lastStart else { return 0 }
        return Int(min(minimum, max(0, minimum - now.timeIntervalSince(lastStart))).rounded(.up))
    }
}

@MainActor
final class UsageStore: ObservableObject {
    @Published private(set) var rows: [Usage]
    @Published private(set) var updated: Date?
    @Published private(set) var running = false
    /// Set while a manual refresh is waiting for the network poll limit to pass.
    @Published private(set) var pending: Date?
    private var timer: Timer?
    private var lastStart: Date?
    private var pendingTask: Task<Void, Never>?

    init(rows: [Usage]? = nil) {
        self.rows = rows ?? Account.allCases.map { Usage($0, reason: "조회 중") }
        if rows != nil { updated = Date() }
    }

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 125, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer?.tolerance = 5
    }

    func refresh() {
        guard !running, RefreshPolicy.wait(lastStart: lastStart, now: Date()) == 0 else { return }
        pendingTask?.cancel()
        pending = nil
        lastStart = Date()
        read(Account.allCases)
    }

    func refreshManually() {
        guard !running, pending == nil else { return }
        let wait = RefreshPolicy.wait(lastStart: lastStart, now: Date())
        guard wait > 0 else { return refresh() }
        read(Account.allCases.filter(\.isLocal))
        pending = Date().addingTimeInterval(TimeInterval(wait))
        pendingTask = Task { [weak self] in
            repeat {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                self?.refresh()
            } while self?.pending != nil
        }
    }

    private func read(_ accounts: [Account]) {
        running = true
        Task {
            _ = await Self.snapshot(accounts) { result in
                if let i = self.rows.firstIndex(where: { $0.account == result.account }) {
                    self.rows[i] = Usage.merged(previous: self.rows[i], new: result, now: Date())
                }
            }
            if accounts.count == Account.allCases.count { updated = Date() }
            running = false
        }
    }

    // Publish each answer as it arrives so a slow network cannot hide local readings.
    static func snapshot(_ accounts: [Account] = Account.allCases,
                         onResult: (Usage) -> Void = { _ in }) async -> [Usage] {
        await withTaskGroup(of: Usage.self) { group in
            for account in accounts { group.addTask { await ProviderUsage.read(account) } }
            var values: [Account: Usage] = [:]
            for await row in group {
                values[row.account] = row
                onResult(row)
            }
            return Account.allCases.compactMap { values[$0] }
        }
    }
}
