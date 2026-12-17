import AppKit
import SwiftUI

@MainActor
enum RenderTool {
    static func run(outputDir: String, rows: [Usage]) throws {
        _ = NSApplication.shared
        let dir = URL(fileURLWithPath: outputDir, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let store = UsageStore(rows: rows)
        let geometry = NotchGeometry.preferredScreen().map(NotchGeometry.detect) ?? .sample
        let notch = geometry.hasNotch ? geometry : .sample
        let flat = NotchGeometry(hasNotch: false, notchWidth: 0, barHeight: 24)
        for (name, geo, expanded) in [("collapsed-notch", notch, false), ("collapsed-no-notch", flat, false),
                                      ("expanded", notch, true)] {
            let state = IslandState()
            state.expanded = expanded
            state.geometry = geo
            let view = ZStack(alignment: .top) {
                Color(red: 0.24, green: 0.28, blue: 0.32)
                Rectangle().fill(Color(white: 0.78)).frame(height: geo.barHeight)
                IslandRoot(store: store, state: state)
            }
            .frame(width: 660, height: expanded ? NotchGeometry.expandedSize.height + 38 : 88)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { throw CocoaError(.fileWriteUnknown) }
            let url = dir.appendingPathComponent("v4-\(name).png")
            try png.write(to: url, options: .atomic)
            print("wrote \(url.lastPathComponent)")
        }
    }
}
