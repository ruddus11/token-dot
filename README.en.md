![TokenDot: the expanded per-account usage panel attached to the notch](docs/assets/hero.png)

# TokenDot

[![License: MIT](https://img.shields.io/github/license/ruddus11/token-dot)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ruddus11/token-dot)](https://github.com/ruddus11/token-dot/releases)
[![CI](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml/badge.svg)](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml)

[한국어](README.md) | English

TokenDot is a macOS widget that sits in the notch and shows per-account AI usage limits. For Claude, Codex, Antigravity (Gemini) and Grok it shows the 5-hour and weekly usage and the reset time in one panel. It does not calculate cost or budget.

The app UI is in Korean.

- [Why](#why)
- [Features](#features)
- [Supported accounts](#supported-accounts)
- [Install](#install)
- [Configuration](#configuration)
- [Usage](#usage)
- [What it does not do](#what-it-does-not-do)
- [Privacy and security](#privacy-and-security)
- [Troubleshooting and FAQ](#troubleshooting-and-faq)
- [Under consideration](#under-consideration)
- [Contributing](#contributing)
- [Changelog](#changelog)
- [License](#license)

## Why

Using several AI coding tools on several accounts means several limits, each shown in a different place: a CLI command, a log file, a web page. Finding out that an account is at 95% usually happens when a request fails.

TokenDot reads what is already on the Mac and puts the numbers in one spot that is always visible, the notch. The collapsed notch shows the highest usage across accounts. Expanding it shows each account separately.

## Features

### Collapse and expand

Click the notch, or hover briefly, to expand a per-account panel. Click outside or move the pointer away to close it. On a Mac without a notch, it attaches to the top center of the main display.

<p>
  <img src="docs/assets/demo.gif" alt="The collapsed notch expanding into the per-account panel and closing again" width="560">
</p>

### Expanded panel

Each account shows 5-hour and weekly usage (plus 30 days for Codex), time until reset, and the reset time in the Mac's local time. The top right has the fetch time, a refresh arrow, and a power icon that quits the app.

<p>
  <img src="docs/assets/panel.png" alt="Expanded panel with one row per account, six accounts" width="720">
</p>

### Collapsed notch and colors

The collapsed notch shows the highest usage among valid records. Usage of 80% or more is orange; 100% or more is red. The image shows 42%, 87% and 100%, top to bottom.

<p>
  <img src="docs/assets/collapsed.png" alt="Three collapsed notch states: normal 42%, orange 87%, red 100%" width="500">
</p>

### When a fetch fails

If a fetch is blocked for a while, the last successful value stays dimmed, with the reason and the time that value was read under the account name. In the image, Claude hit a 429 (rate limited) and Claude 2 had a temporary error. The Antigravity row is healthy. The labels in the app are in Korean.

<p>
  <img src="docs/assets/state-held.png" alt="Rows with dimmed last values after a rate limit and a failed fetch" width="500">
</p>

### When there is no value

If a login has expired or a file is missing and no value was ever read, the row says "no data" (데이터 없음) with the reason, and for logins, a short hint on how to recover.

<p>
  <img src="docs/assets/state-error.png" alt="Rows showing expired login, login required, and no data" width="500">
</p>

### Past records

A value past its reset time, or older than the window it describes, is marked as a past record and dimmed. It is also left out of the maximum on the collapsed notch.

<p>
  <img src="docs/assets/state-stale.png" alt="Rows marked as past records and records from days ago" width="500">
</p>

### Launch at login

The last line of the panel toggles launch at login. If macOS needs you to approve it in System Settings, the line says so. The image shows off, on, and approval needed, top to bottom.

<p>
  <img src="docs/assets/state-login-item.png" alt="The launch at login line in three states" width="500">
</p>

All numbers and times in these images are made-up values.

## Supported accounts

| Account | Where it reads | What it reads |
|---|---|---|
| Claude / Claude 2 | Anthropic usage API (`api.anthropic.com`), using the login stored in the keychain, or a credentials file in the account folder such as `~/.claude-acct2/.credentials.json` | 5-hour and weekly usage, reset time |
| Codex / Codex 2 | JSONL logs in `~/.codex/sessions` and `~/.codex2/sessions` | Latest `token_count.rate_limits`. `window_minutes` tells the 5-hour, weekly and 30-day windows apart |
| Antigravity (Gemini) | Output of `~/.local/bin/agy usage --json` | 5-hour and weekly limits of `Gemini Models` |
| Grok | `~/Library/Application Support/TokenDot/grok.json` | Weekly usage and reset time (Grok has no 5-hour limit here) |

Claude 2 and Codex 2 are for a second account. Claude 2 uses `~/.claude-acct2` and Codex 2 uses `~/.codex2`. Both locations can be changed (see [Configuration](#configuration)).

Notes:

- The endpoint TokenDot uses for Claude usage is not in Anthropic's public documentation. If Anthropic changes or blocks it, Claude values may stop working.
- Codex values are the latest ones written to a session log, not a live query. If you have not used Codex for a while, they may be old. Such values are labeled like "N days ago".
- Antigravity needs `agy` installed at `~/.local/bin/agy`, or the path set as described below.
- Values past their reset time, or older than the window they describe, are shown as past records.

### Grok

TokenDot does not connect to Grok. It reads `grok.json`, and you keep that file up to date. The file must contain `weekly_used_percent` (0 to 100), `weekly_resets_at`, `updated_at`, and non-empty `plan` and `source`. If the file is missing or malformed, the Grok row shows "no data" (데이터 없음). If `updated_at` is more than 6 hours old, the row is marked as an "N hours ago" record and is left out of the maximum shown on the collapsed notch.

```json
{
  "weekly_used_percent": 42.5,
  "weekly_resets_at": "2030-01-22T09:00:00+09:00",
  "updated_at": "2030-01-17T12:00:00+09:00",
  "plan": "SuperGrok",
  "source": "my-script"
}
```

The values above are made up.

`tools/update-grok-json.sh` writes this file in the right format. It validates its arguments, writes to a temporary file in the same folder and then replaces the target, so a failed run leaves the old file alone. It needs `python3`.

```sh
tools/update-grok-json.sh 42.5 2030-01-22T09:00:00+09:00 SuperGrok my-script
```

Arguments are `<weekly_used_percent> <weekly_resets_at> [plan] [source]`. `plan` defaults to `Grok` and `source` to `manual`; `updated_at` is set to the time of the run. To try the script without touching the real file, point `TOKENDOT_GROK_FILE` at a temporary path:

```sh
TOKENDOT_GROK_FILE=/tmp/grok-test.json tools/update-grok-json.sh 42.5 2030-01-22T09:00:00+09:00
```

[tools/GROK.md](tools/GROK.md) (in Korean) covers the file format, cron and launchd examples, and running the script from a scheduled agent.

## Install

Requires macOS 14 or later. Building from source also needs the Swift tools that come with Xcode.

### From a release

1. Download `TokenDot-0.1.0-macos.zip` (v0.1.0) from [Releases](https://github.com/ruddus11/token-dot/releases).
2. Unzip it and move `TokenDot.app` somewhere such as `/Applications`.
3. Open it.

The app is ad-hoc signed and not notarized, so Gatekeeper blocks the first launch. Use one of these:

- macOS 14 or earlier: right-click (or Control-click) the app in Finder, choose Open, then Open again in the dialog.
- macOS 15 or later: right-click > Open no longer bypasses the check. Try to open the app once, then go to System Settings > Privacy & Security, scroll down, and click Open Anyway for TokenDot. Confirm with your password or Touch ID. The wording may differ slightly between OS versions.
- Terminal: remove the quarantine attribute and the app opens without the warning. Adjust the path.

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

`build.sh` does a release build and makes an ad-hoc signed `build/TokenDot.app`. It does not launch the app. If `build/TokenDot.app` already exists, the script moves it to the Trash and replaces it with the new build.

## Configuration

Override default paths with environment variables.

| Variable | Meaning | Default |
|---|---|---|
| `TOKENDOT_AGY` | `agy` executable | `~/.local/bin/agy` |
| `TOKENDOT_CLAUDE2_DIR` | Second Claude config folder | `~/.claude-acct2` |
| `TOKENDOT_CODEX2_DIR` | Second Codex folder | `~/.codex2` |
| `TOKENDOT_GROK_FILE` | Location of `grok.json` | `~/Library/Application Support/TokenDot/grok.json` |

An app opened from Finder or as a login item does not receive variables set in your shell (`.zshrc` and so on). To use environment variables, do one of these:

- Launch from a terminal: `open --env TOKENDOT_AGY=/path/to/agy /Applications/TokenDot.app`. This applies to that launch only.
- Run `launchctl setenv TOKENDOT_AGY /path/to/agy` and reopen the app. Apps started afterwards receive it. It is lost on reboot, so to keep it you need a LaunchAgent that runs the command at login.

You can also set a path in the app's preferences. Environment variables take precedence over this, and preferences persist when the app is opened from Finder or as a login item. The keys are the same as the variable names above.

```sh
defaults write local.tokendot.app TOKENDOT_AGY /path/to/agy
```

To remove it:

```sh
defaults delete local.tokendot.app TOKENDOT_AGY
```

Restart TokenDot after changing a value.

## Usage

- The app has no Dock icon. It appears only in the notch.
- It reads again at launch, on wake from sleep, and about every 125 seconds. When you open the panel, it reads again only if more than 60 seconds have passed since the last fetch started.
- The arrow next to the fetch time refreshes manually.
- Antigravity is queried every 15 minutes (5 minutes after a failure). Claude is queried about every 110 seconds and honors `Retry-After` on a 429 response.
- The widget appears only when the app is started without arguments. `--help` prints usage and exits.

Developer commands:

```sh
BIN=build/TokenDot.app/Contents/MacOS/TokenDot
"$BIN" --selftest   # checks against synthetic data
"$BIN" --report     # prints current usage to the terminal
```

### How it works

TokenDot is a single executable written in SwiftUI and AppKit.

- `Sources/TokenDot/Core`: data model, per-account fetching, the Codex JSONL parser, refresh timing, and the fetch-result cache.
- `Sources/TokenDot/UI`: notch position calculation, window and event handling, row layout.

For Codex, it reads from the end of the log for the latest valid `rate_limits` and does not fill missing windows with old records. For Claude and Antigravity, only the result (usage and times) is saved to `~/Library/Application Support/TokenDot/cache/`, shared between the app and `--report`. No fetch is repeated within its interval.

## What it does not do

- It does not switch accounts or distribute work. It shows usage and leaves the choice of account to you.
- It does not calculate cost or budget.
- It does not log in or refresh tokens. Log in to Claude, Codex and `agy` yourself.
- It does not fetch Grok values. Updating `grok.json` is up to you.

## Privacy and security

- It reads only local data on this Mac: the logs, keychain entry, `grok.json` and `agy` output listed above.
- Tokens are not written to files, logs, reports or caches. The Claude token is read from the keychain (or `.credentials.json` in the account folder), used for one request, and only checked for expiry. TokenDot runs no token refresh or login command.
- The only network request TokenDot makes itself is the Claude usage query to `https://api.anthropic.com/api/oauth/usage`. It is sent from an ephemeral session with no cookies or cache, and redirects are not followed. TokenDot sends data to no other server.
- Antigravity is queried by running `agy`, so any traffic by `agy` itself is outside TokenDot's control. TokenDot runs only `agy usage --json`, inside a sandbox so that no browser or login window opens.
- No usage statistics or analytics are collected.

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## Troubleshooting and FAQ

### macOS says the app is damaged or from an unidentified developer

The build is ad-hoc signed and not notarized. Follow the steps in [From a release](#from-a-release). The `xattr` command removes the quarantine flag that the download adds.

### I opened the app and nothing appeared

The app has no Dock icon or window. Look at the notch, or at the top center of the main display on a Mac without a notch. If it is not there, check whether TokenDot is running in Activity Monitor. It only shows the widget when started without arguments.

### The Claude row shows an error or old values

TokenDot needs a Claude login that is still valid. Sign in with Claude Code, then wait for the next refresh or press the refresh arrow. TokenDot does not refresh tokens itself. The usage endpoint is unofficial, so a change on Anthropic's side can also break it. A failed row keeps its last good value dimmed, with the reason and the time shown.

### The second Claude or Codex account is missing

Claude 2 and Codex 2 look in `~/.claude-acct2` and `~/.codex2`. If your second account lives elsewhere, set `TOKENDOT_CLAUDE2_DIR` or `TOKENDOT_CODEX2_DIR` as described in [Configuration](#configuration).

### Codex shows an old value

Codex values come from the latest session log. Run Codex once and the value updates. A value older than its window is labeled as a past record.

### Antigravity shows no data

Check that `agy usage --json` works in a terminal and that `agy` is at `~/.local/bin/agy`. Otherwise set `TOKENDOT_AGY`.

### The Grok row says "no data"

The file `grok.json` is missing or does not match the format. See [Grok](#grok).

### My environment variable has no effect

Apps opened from Finder or as a login item do not inherit shell variables. Use `defaults write local.tokendot.app <KEY> <value>`, or see [Configuration](#configuration).

### How do I remove it?

Quit the app with the power icon, turn off launch at login in the panel, and move `TokenDot.app` to the Trash. To remove its data too, delete `~/Library/Application Support/TokenDot/` and any `TOKENDOT_*` keys you set with `defaults delete local.tokendot.app <KEY>`.

## Under consideration

These are things being weighed, not promises or a schedule.

- Developer ID signing and notarization, which would remove the Gatekeeper steps. It needs an Apple Developer account.
- A Homebrew cask once releases are signed.
- An English UI.

Bug reports and requests go to [Issues](https://github.com/ruddus11/token-dot/issues).

## Contributing

Bug reports, fixes and documentation changes are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) for the build and checks to run before a pull request. Please do not post tokens or personal logs in issues.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

MIT License. See [LICENSE](LICENSE).
