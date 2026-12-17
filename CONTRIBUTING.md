# Contributing

Bug reports, fixes and documentation changes are welcome. For a larger change, open an issue first so the direction can be agreed before you write code.

## Build

Requires macOS 14 or later and the Swift tools from Xcode (Swift 5.10 or later).

```sh
git clone https://github.com/ruddus11/token-dot.git
cd token-dot
./build.sh
```

`build.sh` produces an ad-hoc signed `build/TokenDot.app` and does not launch it. An existing `build/TokenDot.app` is moved to the Trash first.

## Checks

CI runs the same two steps on every push and pull request.

```sh
./build.sh
build/TokenDot.app/Contents/MacOS/TokenDot --selftest
```

`--selftest` runs against synthetic data and needs no accounts. `--report` prints real usage from your own Mac, so look at the output before pasting any of it anywhere.

If you change parsing, refresh timing or the panel layout, also run the app and check the result with your own accounts.

## Before you open a pull request

- The build and `--selftest` pass.
- The change does one thing. Unrelated cleanup goes in a separate pull request.
- No tokens, credentials, email addresses, account names, home-directory paths or personal logs in code, tests, screenshots or the description. Use made-up values like those in `tools/GROK.md`.
- Tokens stay out of files, logs, reports and caches. New network requests need a reason stated in the description, since TokenDot currently sends one request to `api.anthropic.com` and nothing else.
- Screenshots in `docs/assets/` come from the real app and contain only usage numbers.
- User-facing text changes are made in both `README.md` and `README.en.md`. Add a line to `CHANGELOG.md` under Unreleased.
- Do not commit build output, `grok.json`, or fonts and source files for images.

## Reporting a vulnerability

Do not post vulnerability details in an issue or pull request. See [SECURITY.md](SECURITY.md) for how to report one privately.

## License

By contributing you agree that your contribution is licensed under the [MIT License](LICENSE).
