# Security Policy

## Reporting a vulnerability

Do not put vulnerability details in a public issue, a pull request or a discussion.

1. Open the [Security tab](https://github.com/ruddus11/token-dot/security) of this repository. If it shows a **Report a vulnerability** button, use it. That creates a private advisory that only the maintainer can see.
2. If there is no such button (private reporting is a repository setting and may be off), open a public issue titled "Security contact request" with **no details at all**: no description, version, logs or steps. Say only that you have a security report and how you would like to be contacted, without posting an email address or any personal information there if you can avoid it. The maintainer will reply on that issue and move the conversation to a private channel.

When you do have a private channel, include the version, what you did, what happened, and what you expected. Do not include real tokens, credentials or personal logs. If a report needs a credential to reproduce, describe where it appears and leave the value out.

This is a small project maintained by one person. A report is normally acknowledged within a week, and a fix or a decision comes after that. There is no bug bounty.

## Supported versions

Only the latest release receives fixes.

## How TokenDot handles tokens

- The Claude token is read from the macOS keychain, or from `.credentials.json` in the Claude account folder, for one request. Only its expiry is checked.
- Tokens are not written to files, logs, `--report` output or the cache. The cache in `~/Library/Application Support/TokenDot/cache/` holds usage percentages and times.
- TokenDot does not log in, refresh tokens or run any login command.
- The only request TokenDot sends itself goes to `https://api.anthropic.com/api/oauth/usage`. It uses an ephemeral session without cookies or cache and does not follow redirects.
- Antigravity is queried by running `agy usage --json` inside a sandbox. What `agy` sends over the network is outside TokenDot's control.
- Codex and Grok data come from local files. TokenDot sends nothing about them.
- No analytics or usage statistics are collected.

## Known limits

- Releases are ad-hoc signed and not notarized. Verify that you downloaded the file from this repository's Releases page.
- The Claude usage endpoint is not publicly documented and may change.
