import AppKit

/// Physical notch metrics for one screen, in points.
struct NotchGeometry: Equatable {
    var hasNotch: Bool
    var notchWidth: CGFloat      // width of the camera housing (0 when absent)
    var barHeight: CGFloat       // notch height, or menu bar height on displays without a notch

    /// Collapsed island: the notch plus a wing on each side for the status readout.
    // Keep space for the first menu extra, even on a crowded menu bar.
    static let wing: CGFloat = 46
    static let flare: CGFloat = 7
    static let fallbackTabWidth: CGFloat = 104

    var collapsedSize: CGSize {
        hasNotch ? CGSize(width: notchWidth + NotchGeometry.wing * 2, height: barHeight)
                 : CGSize(width: NotchGeometry.fallbackTabWidth, height: barHeight)
    }
    static let expandedSize = CGSize(width: 564, height: 508)

    /// Detects the notch with safeAreaInsets + auxiliaryTopLeft/RightArea (macOS 12+).
    static func detect(_ screen: NSScreen) -> NotchGeometry {
        let menuBar = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            let w = screen.frame.width - left.width - right.width
            return NotchGeometry(hasNotch: true, notchWidth: max(0, w), barHeight: screen.safeAreaInsets.top)
        }
        return NotchGeometry(hasNotch: false, notchWidth: 0, barHeight: min(menuBar, 30))
    }

    /// Prefer the built-in notched display; otherwise the main screen.
    static func preferredScreen() -> NSScreen? {
        NSScreen.screens.first(where: { detect($0).hasNotch }) ?? NSScreen.screens.first ?? NSScreen.main
    }

    /// Typical 14" MacBook Pro values, used only for offscreen renders when no notched screen is present.
    static let sample = NotchGeometry(hasNotch: true, notchWidth: 185, barHeight: 32)
}
