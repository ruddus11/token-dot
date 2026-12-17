import Foundation

/// Locations that can be moved. Each key is read from the environment first, then from the
/// app's preferences (`defaults write local.tokendot.app <key> <path>`), because an app opened
/// from Finder or as a login item does not inherit shell variables. Empty means the default.
enum PathSetting: String {
    case agy = "TOKENDOT_AGY"
    case claude2 = "TOKENDOT_CLAUDE2_DIR"
    case codex2 = "TOKENDOT_CODEX2_DIR"
    case grok = "TOKENDOT_GROK_FILE"

    private var standard: String {
        switch self {
        case .agy: "~/.local/bin/agy"
        case .claude2: "~/.claude-acct2"
        case .codex2: "~/.codex2"
        case .grok: "~/Library/Application Support/TokenDot/grok.json"
        }
    }

    static var userHome: String { FileManager.default.homeDirectoryForCurrentUser.path }

    static func preference(_ key: String) -> String? {
        CFPreferencesCopyAppValue(key as CFString, "local.tokendot.app" as CFString) as? String
    }

    func path(env: [String: String] = ProcessInfo.processInfo.environment,
              stored: (String) -> String? = PathSetting.preference,
              home: String = PathSetting.userHome) -> String {
        var value = (env[rawValue] ?? stored(rawValue) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { value = standard }
        if value == "~" || value.hasPrefix("~/") { value = home + value.dropFirst() }
        if !value.hasPrefix("/") { value = home + "/" + value }
        while value.count > 1 && value.hasSuffix("/") { value.removeLast() }
        return value
    }
}
