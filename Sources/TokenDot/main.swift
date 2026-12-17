import AppKit
import Foundation

let args = CommandLine.arguments
let mode = CLIMode.parse(Array(args.dropFirst()))

switch mode {
case .help:
    print(CLIMode.usage)
    exit(0)
case .invalid(let argument):
    FileHandle.standardError.write(Data("알 수 없는 인자: \(argument)\n\(CLIMode.usage)\n".utf8))
    exit(2)
default: break
}

if mode == .selftest {
    exit(SelfTest.run() ? 0 : 1)
}

if mode == .panelCheck {
    _ = NSApplication.shared
    let valid = MainActor.assumeIsolated {
        let controller = IslandController(store: UsageStore())
        controller.install(show: false)
        return controller.describe()
    }
    exit(valid ? 0 : 1)
}

if mode == .output {
    Task { @MainActor in
        let rows = await UsageStore.snapshot()
        do {
            if args.contains("--report") { try Report.run(rows, json: args.contains("--json")) }
            if let i = args.firstIndex(of: "--render") {
                let dir = i + 1 < args.count ? args[i + 1] : "Screenshots"
                try RenderTool.run(outputDir: dir, rows: rows)
            }
            exit(0)
        } catch {
            print("TokenDot output failed (\((error as NSError).code))")
            exit(1)
        }
    }
    RunLoop.main.run()
    exit(1)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
