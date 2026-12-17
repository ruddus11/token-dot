# Changelog

All notable changes to this project are recorded here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-17

First public release.

### Added

- Notch widget for macOS 14 or later. The collapsed notch shows the highest usage among valid records. Click or hover to expand a per-account panel.
- Accounts: Claude and Claude 2, Codex and Codex 2, Antigravity (Gemini), Grok.
- 5-hour and weekly usage per account, 30-day usage for Codex, time until reset, and reset time in the Mac's local time.
- Orange at 80% or more, red at 100% or more.
- When a fetch fails, the last good value stays dimmed with the reason and the fetch time. Values past their reset time or older than their window are marked as past records.
- Claude usage from the Anthropic usage API, using the keychain login or `.credentials.json` in the account folder. Requests honor `Retry-After` on a 429 response.
- Codex usage from the latest `token_count.rate_limits` entry in the JSONL session logs.
- Antigravity usage from `agy usage --json`.
- Grok usage from `grok.json`, and `tools/update-grok-json.sh` to write that file. Values older than 6 hours are excluded from the collapsed maximum.
- Launch at login toggle and a quit button in the panel. On a Mac without a notch the widget attaches to the top center of the main display.
- Paths configurable with `TOKENDOT_AGY`, `TOKENDOT_CLAUDE2_DIR`, `TOKENDOT_CODEX2_DIR` and `TOKENDOT_GROK_FILE`, as environment variables or with `defaults write local.tokendot.app`.
- `--selftest` and `--report` command line options.
- `build.sh` for an ad-hoc signed `build/TokenDot.app`, and a CI workflow that builds and runs the self-test.
- Korean and English README, issue and pull request templates, CONTRIBUTING and SECURITY.

### Security

- Tokens are never written to files, logs, reports or caches.
- The only request TokenDot sends itself goes to `api.anthropic.com`, from an ephemeral session that follows no redirects.

[Unreleased]: https://github.com/ruddus11/token-dot/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/ruddus11/token-dot/releases/tag/v0.1.0
