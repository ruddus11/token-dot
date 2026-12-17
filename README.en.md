![TokenDot](docs/assets/hero.png)

# TokenDot

[![License: MIT](https://img.shields.io/github/license/ruddus11/token-dot)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ruddus11/token-dot)](https://github.com/ruddus11/token-dot/releases)
[![CI](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml/badge.svg)](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml)

[한국어](README.md) | English

A macOS widget that sits in the notch and shows per-account AI usage limits. It displays the 5-hour and weekly usage and the reset time for Claude, Codex, Antigravity (Gemini) and Grok in one panel. It does not calculate cost or budget.

(The app UI is in Korean.)

## Features

- The collapsed notch shows the highest usage among valid records.
- Click the notch, or hover briefly, to expand a per-account panel. Click outside or move the pointer away to close it.
- Each account shows 5-hour and weekly usage (plus 30 days for Codex), time until reset, and the reset time in the Mac's local time.
- Usage of 80% or more is orange; 100% or more is red.
- If a fetch fails, the last successful value stays dimmed with the reason and the fetch time.
- Launch at login can be toggled in the panel. The power icon at the top right quits the app.
- On a Mac without a notch, it attaches to the top center of the main display.

## Supported accounts

| Account | Source | Data |
|---|---|---|
| Claude / Claude 2 | Anthropic usage API, using the login stored in the keychain (or a credentials file in the account folder such as `~/.claude-acct2/.credentials.json`) | 5-hour and weekly usage, reset time |
| Codex / Codex 2 | JSONL logs in `~/.codex/sessions` and `~/.codex2/sessions` | Latest `token_count.rate_limits` |
| Antigravity (Gemini) | Output of `~/.local/bin/agy usage --json` | 5-hour and weekly limits of `Gemini Models` |
| Grok | `~/Library/Application Support/TokenDot/grok.json` | Weekly usage and reset time |

Notes:

- The Claude endpoint is not in Anthropic's public documentation. If Anthropic changes it, Claude values may stop working.
- Codex values come from the latest session log, not a live query. If you have not used Codex for a while, they may be stale.
- TokenDot does not create `grok.json`. See [tools/GROK.md](tools/GROK.md) for the helper script (`tools/update-grok-json.sh`) and the file format.

## Install

Requires macOS 14 or later. Building from source also needs Xcode's Swift tools.

### From a release

1. Download `TokenDot-0.1.0-macos.zip` (v0.1.0) from [Releases](https://github.com/ruddus11/token-dot/releases).
2. Unzip it and move `TokenDot.app` somewhere such as `/Applications`.
3. Open it.

The app is ad-hoc signed and not notarized, so Gatekeeper blocks the first launch. Use one of these:

- macOS 14 or earlier: right-click (or Control-click) the app in Finder, choose Open, then Open again in the dialog.
- macOS 15 or later: right-click > Open no longer bypasses the check. Try to open the app once, then go to System Settings > Privacy & Security and click Open Anyway for TokenDot. Wording may vary by OS version.
- Terminal: remove the quarantine attribute (adjust the path).

```sh
xattr -d com.apple.quarantine /Applications/TokenDot.app
```

### From source

```sh
git clone https://github.com/ruddus11/token-dot.git
cd token-dot
./build.sh
open build/TokenDot.app
```

`build.sh` makes an ad-hoc signed `build/TokenDot.app` and does not launch it.

## Configuration

Override default paths with environment variables.

| Variable | Meaning | Default |
|---|---|---|
| `TOKENDOT_AGY` | `agy` executable | `~/.local/bin/agy` |
| `TOKENDOT_CLAUDE2_DIR` | Second Claude config folder | `~/.claude-acct2` |
| `TOKENDOT_CODEX2_DIR` | Second Codex folder | `~/.codex2` |
| `TOKENDOT_GROK_FILE` | Location of `grok.json` | `~/Library/Application Support/TokenDot/grok.json` |

Apps opened from Finder or as a login item do not inherit shell environment variables. Either launch from a terminal with `open --env TOKENDOT_AGY=/path/to/agy /Applications/TokenDot.app` (applies to that launch only), or run `launchctl setenv TOKENDOT_AGY /path/to/agy` and reopen the app (lost on reboot unless a LaunchAgent sets it at login).

You can also set a path in the app's preferences. Environment variables take precedence, and this method persists when the app is opened from Finder or as a login item. The keys are the same as the variable names above.

```sh
defaults write local.tokendot.app TOKENDOT_AGY /path/to/agy
```

To remove it:

```sh
defaults delete local.tokendot.app TOKENDOT_AGY
```

## What it does not do

- It does not switch accounts or distribute work.
- It does not calculate cost or budget.
- It does not log in or refresh tokens. Log in to Claude, Codex and `agy` yourself.

## Privacy

- It reads only local data on this Mac: the logs, keychain entry, `grok.json` and `agy` output listed above.
- Tokens are not written to files, logs, reports or caches. The Claude token is read for a single request only.
- The only network request TokenDot makes itself is the Claude usage query to `api.anthropic.com`. Any traffic by `agy` is outside TokenDot's control.
- No usage statistics or analytics are collected.

## License

MIT License. See [LICENSE](LICENSE).
