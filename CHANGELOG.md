# Changelog

All notable changes to csm are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and csm adheres to
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed
- `csm keepalive` now refreshes OAuth tokens **directly** against Anthropic's token endpoint (the same refresh-token grant Claude Code performs), instead of pinging `claude --print`. It consumes no usage, distinguishes dead refresh tokens (`invalid_grant` → re-login) from network blips (retry later), cooperates with Claude Code's advisory credential lock, and writes rotated tokens back atomically. Profiles without file credentials still fall back to the `claude --print` ping.
- `csm import` on macOS now extracts the default login's credential from the Keychain (with the standard macOS consent prompt) into the new profile, since copying `~/.claude` alone doesn't bring Keychain-stored credentials along.

### Added
- `csm import <name> [<dir>]` — adopt an already-logged-in Claude Code config (default `~/.claude`) as a csm account without re-logging in. Copies the config dir (plus the sibling `~/.claude.json` state file in the default layout), leaves the original untouched, and verifies the imported login actually works.
- `csm rename <old> <new>` — rename an account without logging out; updates the global default if it pointed at the old name. `.csmrc` pins referencing the old name must be updated manually.

## [0.1.0] - 2026-07-15

Initial release.

### Added
- Account management: `csm login`, `csm logout`, `csm ls` — each account isolated in its own `CLAUDE_CONFIG_DIR` under `~/.csm/accounts/<name>/`.
- Per-project pinning: `csm use` writes a `.csmrc` file (like `.nvmrc`) that applies to the directory and everything below it; `csm unuse` removes it.
- Global default account: `csm global [<name>]`.
- Resolution order: `$CSM_ACCOUNT` env var → nearest `.csmrc` walking up → global default.
- Inspection: `csm current`, `csm resolve`, `csm which`, `csm env`, `csm doctor`.
- `csm exec <name>` for one-off runs with a specific account.
- `csm shell` — emits a `claude()` wrapper function (bash/zsh) so plain `claude` auto-selects the right account, plus `csm_account_tag` for prompts.
- `csm keepalive` — refreshes every account's login token and reports stale accounts; fires opportunistically from the shell hook at most once per 24h, with optional launchd (macOS) and systemd (Linux) schedules in `extras/`.
- `csm upgrade` — self-update from GitHub with a syntax check before installing.
- Installer (`install.sh`) supporting local checkout and curl-pipe modes.

[0.1.0]: https://github.com/ImadRashid/claude-session-manager/releases/tag/v0.1.0
