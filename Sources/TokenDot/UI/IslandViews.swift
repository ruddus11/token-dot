import SwiftUI

@MainActor
final class IslandState: ObservableObject {
    @Published var expanded = false
    @Published var geometry: NotchGeometry = .sample
}

let islandSpring = Animation.spring(response: 0.36, dampingFraction: 0.88)

struct IslandRoot: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var state: IslandState
    var onToggle: () -> Void = {}

    var body: some View {
        let g = state.geometry
        let size = state.expanded ? NotchGeometry.expandedSize : g.collapsedSize
        let shape = IslandShape(topRadius: state.expanded ? 13 : NotchGeometry.flare,
                                bottomRadius: state.expanded ? 26 : 11)
        ZStack(alignment: .top) {
            shape.fill(.black)
            TimelineView(.periodic(from: .now, by: 30)) { context in
                if state.expanded {
                    UsagePanel(store: store, now: context.date)
                        .padding(.horizontal, 35)
                        .padding(.top, g.barHeight + 6)
                        .padding(.bottom, 9)
                        .frame(width: size.width, height: size.height)
                        .transition(.opacity.animation(.easeIn(duration: 0.16).delay(0.08)))
                } else {
                    CollapsedReadout(peak: Usage.peak(store.rows, now: context.date), geometry: g)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .shadow(color: .black.opacity(state.expanded ? 0.38 : 0), radius: 16, y: 7)
        .contentShape(shape)
        .onTapGesture { if !state.expanded { onToggle() } }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }
}

private struct CollapsedReadout: View {
    let peak: Limit?
    let geometry: NotchGeometry

    var body: some View {
        let color = peak.map(Palette.color) ?? Palette.quiet
        let inset = geometry.hasNotch ? NotchGeometry.flare : 9
        HStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 2.5) {
                ForEach([5, 9, 13], id: \.self) { height in
                    Rectangle().fill(color).frame(width: 3, height: CGFloat(height))
                }
            }
            .padding(.leading, geometry.hasNotch ? inset : 0)
            .frame(width: geometry.hasNotch ? NotchGeometry.wing : 46)
            Spacer(minLength: geometry.notchWidth)
            Text(peak?.display ?? "—")
                .font(.system(size: geometry.hasNotch ? 11 : 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.76)
                .frame(width: geometry.hasNotch ? NotchGeometry.wing - inset : 49)
                .padding(.trailing, inset)
        }
        .frame(width: geometry.collapsedSize.width, height: geometry.barHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("최대 한도 사용률 \(peak?.display ?? "데이터 없음")")
    }
}

private struct UsagePanel: View {
    @ObservedObject var store: UsageStore
    @StateObject private var login = LoginItem()
    let now: Date

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("한도 사용량").font(.system(size: 17, weight: .semibold))
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(status(at: context.date))
                        .font(.system(size: 11).monospacedDigit()).foregroundStyle(Palette.quiet)
                }
                Button { store.refreshManually() } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .medium))
                        .foregroundStyle(store.running || store.pending != nil ? Palette.quiet : Palette.secondary)
                        .frame(width: 22, height: 22).contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(store.running || store.pending != nil)
                .help("새로고침").accessibilityLabel("새로고침")
                Button { NSApp.terminate(nil) } label: {
                    Image(systemName: "power").font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.secondary).frame(width: 20, height: 22)
                }
                .buttonStyle(.plain).help("TokenDot 종료").accessibilityLabel("TokenDot 종료")
            }
            .frame(height: 36)
            .padding(.bottom, 5)
            ForEach(store.rows) { row in
                Rectangle().fill(Palette.line).frame(height: 1)
                AccountRow(row: row, now: now).frame(maxHeight: .infinity)
            }
            Rectangle().fill(Palette.line).frame(height: 1)
            Button { login.toggle() } label: {
                HStack {
                    Text("로그인 시 자동 실행")
                    Spacer()
                    Text(login.label)
                }
                .font(.system(size: 11)).foregroundStyle(Palette.quiet)
                .frame(height: 28).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("로그인 시 자동 실행").accessibilityValue(login.label)
        }
        .foregroundStyle(Palette.ink)
        .lineLimit(1)
    }

    private func status(at date: Date) -> String {
        if store.running { return "조회 중" }
        if let due = store.pending { return "\(max(1, Int(due.timeIntervalSince(date).rounded(.up))))초 뒤 조회" }
        return store.updated.map { ClockText.format($0, "HH:mm") + " 조회" } ?? ""
    }
}

private struct AccountRow: View {
    let row: Usage
    let now: Date

    var body: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                if row.account == .gemini {
                    Text("Antigravity").font(.system(size: 13.5, weight: .medium)).minimumScaleFactor(0.8)
                    Text("(Gemini)").font(.system(size: 11)).foregroundStyle(Palette.secondary)
                } else {
                    Text(row.account.name).font(.system(size: 14, weight: .medium))
                }
                if let note = row.note(now: now) {
                    Text(note).font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(Palette.quiet)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .help(row.issue ?? "")
                }
            }
            .frame(width: 82, alignment: .leading)
            if let reason = row.reason {
                Text(reason == "조회 중" || reason == "데이터 없음" ? reason : "데이터 없음  ·  " + reason)
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(0..<2, id: \.self) { index in
                    Group {
                        if let limit = row.slots[index] {
                            LimitView(limit: limit, account: row.account, staleLabel: row.staleLabel(for: limit, now: now),
                                      held: row.issue != nil, now: now)
                        } else {
                            Text(row.missingLabel(at: index))
                                .font(.system(size: 12)).foregroundStyle(Palette.quiet)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

private struct LimitView: View {
    let limit: Limit
    let account: Account
    let staleLabel: String?
    let held: Bool
    let now: Date

    var body: some View {
        let color = staleLabel == nil && !held ? Palette.color(limit) : Palette.quiet
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(limit.label).font(.system(size: 12, weight: .medium))
                Spacer(minLength: 0)
                Text(limit.display).font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(color)
            }
            GeometryReader { bar in
                Rectangle().fill(Palette.track)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(color).frame(width: bar.size.width * min(1, limit.percent / 100))
                    }
            }.frame(height: 2)
            let reset = ResetText.describe(limit, now: now, account: account)
            Text((staleLabel.map { $0 + " · " } ?? "") + reset)
                .font(.system(size: 10.5).monospacedDigit()).foregroundStyle(Palette.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
