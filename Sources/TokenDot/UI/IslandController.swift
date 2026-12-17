import AppKit
import SwiftUI

/// Pointer interactions must never steal focus from the underlying app.
final class IslandPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Buttons respond on the first click even though the panel is never the key window.
final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Places the island on the notched screen, routes hover/click into expand/collapse, and keeps
/// the panel click-through everywhere outside the visible black shape.
@MainActor
final class IslandController {
    let store: UsageStore
    let state = IslandState()
    private var panel: IslandPanel!
    private var monitors: [Any] = []
    private var collapseWork: DispatchWorkItem?
    private var expandWork: DispatchWorkItem?

    /// Panel is sized for the expanded island plus room for its shadow.
    private let panelSize = CGSize(width: NotchGeometry.expandedSize.width + 80,
                                   height: NotchGeometry.expandedSize.height + 40)

    init(store: UsageStore) { self.store = store }

    func install(show: Bool = true) {
        let p = IslandPanel(contentRect: NSRect(origin: .zero, size: panelSize),
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)   // above the menu bar
        // All Spaces, stays put during Mission Control, not in the window cycle. Not shown over
        // full-screen apps (no .fullScreenAuxiliary) so games and full-screen video are untouched.
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.isMovable = false
        p.hidesOnDeactivate = false
        p.becomesKeyOnlyIfNeeded = true
        p.acceptsMouseMovedEvents = true
        p.ignoresMouseEvents = true
        p.animationBehavior = .none

        let root = IslandRoot(store: store, state: state, onToggle: { [weak self] in self?.setExpanded(true) })
        let host = ClickThroughHostingView(rootView: root)
        host.frame = NSRect(origin: .zero, size: panelSize)
        host.autoresizingMask = [.width, .height]
        p.contentView = host
        panel = p

        guard show else {
            reposition()
            return
        }
        restoreVisibility()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restoreVisibility() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification,
                object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restoreVisibility() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification,
                object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.refresh() }
        }
        installMouseMonitors()
    }

    func restoreVisibility() {
        reposition()
        panel.orderFrontRegardless()
        pointerMoved()
    }

    private func reposition() {
        guard let screen = NotchGeometry.preferredScreen() else { return }
        state.geometry = NotchGeometry.detect(screen)
        let f = screen.frame
        panel.setFrame(NSRect(x: f.midX - panelSize.width / 2, y: f.maxY - panelSize.height,
                              width: panelSize.width, height: panelSize.height), display: true)
    }

    /// Match a separate running app through WindowServer, not the invisible diagnostic panel.
    func describe() -> Bool {
        let p = panel!
        print("styleMask nonactivatingPanel=\(p.styleMask.contains(.nonactivatingPanel)) borderless=\(p.styleMask == [.borderless, .nonactivatingPanel])")
        print("level=\(p.level.rawValue) (mainMenu=\(NSWindow.Level.mainMenu.rawValue), statusBar=\(NSWindow.Level.statusBar.rawValue))")
        print("collectionBehavior canJoinAllSpaces=\(p.collectionBehavior.contains(.canJoinAllSpaces)) stationary=\(p.collectionBehavior.contains(.stationary)) ignoresCycle=\(p.collectionBehavior.contains(.ignoresCycle))")
        print("canBecomeKey=\(p.canBecomeKey) canBecomeMain=\(p.canBecomeMain) ignoresMouseEvents=\(p.ignoresMouseEvents) isVisible=\(p.isVisible)")
        guard let screen = NotchGeometry.preferredScreen(), !screen.frame.isEmpty else {
            print("no accessible NSScreen, live position unavailable")
            return false
        }
        print("geometry \(state.geometry)")
        print("panel frame \(p.frame)  screen \(screen.frame)")
        print("collapsed hit rect \(activeRect())")
        state.expanded = true
        print("expanded hit rect  \(activeRect())")
        state.expanded = false
        guard let primary = NSScreen.screens.first,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else {
            print("live window info unavailable")
            return false
        }
        let expected = CGRect(x: screen.frame.midX - panelSize.width / 2,
                              y: primary.frame.maxY - screen.frame.maxY,
                              width: panelSize.width, height: panelSize.height)
        let pids = NSRunningApplication.runningApplications(withBundleIdentifier: "local.tokendot.app")
            .map(\.processIdentifier).filter { $0 != ProcessInfo.processInfo.processIdentifier }
        for window in info {
            guard let pid = window[kCGWindowOwnerPID as String] as? Int32, pids.contains(pid),
                  window[kCGWindowLayer as String] as? Int == p.level.rawValue,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { continue }
            let aligned = abs(frame.midX - expected.midX) <= 1 && abs(frame.minY - expected.minY) <= 1
            let matches = aligned && frame.size == expected.size
            print("live pid=\(pid) frame=\(frame) topCentered=\(aligned) matchesPanel=\(matches)")
            if matches { return true }
        }
        print("no matching live panel at expected position")
        return false
    }

    /// Screen rect of the black shape in its current state.
    private func activeRect() -> NSRect {
        let size = state.expanded ? NotchGeometry.expandedSize : state.geometry.collapsedSize
        let pf = panel.frame
        var r = NSRect(x: pf.midX - size.width / 2, y: pf.maxY - size.height, width: size.width, height: size.height)
        // Transparent sides must not intercept clicks on adjacent menu extras.
        if !state.expanded { r = r.insetBy(dx: NotchGeometry.flare, dy: 0) }
        return r
    }

    private func installMouseMonitors() {
        let moved: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let g = NSEvent.addGlobalMonitorForEvents(matching: moved, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.pointerMoved() }
        }) { monitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: moved, handler: { [weak self] e in
            MainActor.assumeIsolated { self?.pointerMoved() }
            return e
        }) { monitors.append(l) }
        // A click anywhere else collapses the island (global monitor sees clicks in other apps).
        if let c = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.state.expanded else { return }
                if !self.activeRect().contains(NSEvent.mouseLocation) { self.setExpanded(false) }
            }
        }) { monitors.append(c) }
    }

    private func pointerMoved() {
        let inside = activeRect().contains(NSEvent.mouseLocation)
        panel.ignoresMouseEvents = !inside
        if inside {
            collapseWork?.cancel(); collapseWork = nil
            if !state.expanded && expandWork == nil {
                // Short dwell so sweeping the cursor across the top edge doesn't pop it open.
                let w = DispatchWorkItem { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.expandWork = nil
                        if self.activeRect().contains(NSEvent.mouseLocation) { self.setExpanded(true) }
                    }
                }
                expandWork = w
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: w)
            }
        } else {
            expandWork?.cancel(); expandWork = nil
            if state.expanded && collapseWork == nil {
                let w = DispatchWorkItem { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.collapseWork = nil
                        if !self.activeRect().contains(NSEvent.mouseLocation) { self.setExpanded(false) }
                    }
                }
                collapseWork = w
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: w)
            }
        }
    }

    func setExpanded(_ on: Bool) {
        guard state.expanded != on else { return }
        withAnimation(islandSpring) { state.expanded = on }
        if on { store.refresh() }
        panel.ignoresMouseEvents = !activeRect().contains(NSEvent.mouseLocation)
    }

}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: IslandController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let store = UsageStore()
        controller = IslandController(store: store)
        controller?.install()
        store.start()
        // Screenshot aid: open without pointer input, e.g. `open --env TOKENDOT_EXPAND_FOR=15 build/TokenDot.app`.
        if let seconds = ProcessInfo.processInfo.environment["TOKENDOT_EXPAND_FOR"].flatMap(Double.init),
           (1...120).contains(seconds) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.controller?.setExpanded(true) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6 + seconds) { [weak self] in self?.controller?.setExpanded(false) }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.restoreVisibility()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
