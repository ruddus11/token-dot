import Foundation

/// Only a bare launch may start the GUI; a typo or `--help` must not put a second island on screen.
enum CLIMode: Equatable {
    case app, help, selftest, panelCheck, output
    case invalid(String)

    static let usage = """
    usage: TokenDot [--selftest | --panel-check | --report [--json] [--render <dir>] | --help]
    인자 없이 실행하면 노치 위젯을 띄웁니다.
    """

    static func parse(_ args: [String]) -> CLIMode {
        guard let first = args.first else { return .app }
        if first.hasPrefix("-psn_") || first.hasPrefix("-NS") || first.hasPrefix("-Apple") { return .app }
        if args.contains("--help") || args.contains("-h") { return .help }
        if args == ["--selftest"] { return .selftest }
        if args == ["--panel-check"] { return .panelCheck }
        var index = 0
        var output = false
        while index < args.count {
            switch args[index] {
            case "--report": output = true
            case "--json": break
            case "--render":
                output = true
                if index + 1 < args.count, !args[index + 1].hasPrefix("-") { index += 1 }
            default: return .invalid(args[index])
            }
            index += 1
        }
        return output ? .output : .invalid(first)
    }
}
