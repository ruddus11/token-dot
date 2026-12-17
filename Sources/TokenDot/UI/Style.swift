import SwiftUI

/// Black island that hangs from the top edge. The top corners flare outward (concave)
/// so the shape reads as part of the bezel/notch; the bottom corners are convex.
struct IslandShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { topRadius = newValue.first; bottomRadius = newValue.second }
    }

    func path(in r: CGRect) -> Path {
        let t = min(topRadius, r.width / 4), b = min(bottomRadius, r.height / 2, r.width / 4)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX + t, y: r.minY + t), control: CGPoint(x: r.minX + t, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + t, y: r.maxY - b))
        p.addQuadCurve(to: CGPoint(x: r.minX + t + b, y: r.maxY), control: CGPoint(x: r.minX + t, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - t - b, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX - t, y: r.maxY - b), control: CGPoint(x: r.maxX - t, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - t, y: r.minY + t))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.maxX - t, y: r.minY))
        p.closeSubpath()
        return p
    }
}

enum Palette {
    static let ink = Color(white: 0.96)
    static let secondary = Color(white: 0.69)
    static let quiet = Color(white: 0.57)
    static let line = Color(white: 0.13)
    static let track = Color(white: 0.20)
    static let accent = Color(red: 0.46, green: 0.86, blue: 0.78)
    static let warning = Color(red: 1.0, green: 0.69, blue: 0.31)
    static let full = Color(red: 1.0, green: 0.43, blue: 0.36)

    static func color(_ value: Limit) -> Color {
        value.percent >= 100 ? full : (value.warning ? warning : accent)
    }
}
