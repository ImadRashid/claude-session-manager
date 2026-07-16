# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

**csm (Claude Session Manager)** — an open-source, nvm/fvm-style multi-account manager for Claude Code. Users log in multiple accounts (`csm login <name>`), pin a project to one (`csm use <name>` writes a `.csmrc` file, like `.nvmrc`), and set a global default (`csm global <name>`). A shell wrapper makes plain `claude` resolve the right account automatically.

**Core mechanism:** each account is an isolated directory under `~/.csm/accounts/<name>/` used as `CLAUDE_CONFIG_DIR` (officially supported by Claude Code). No credential-file editing, no keychain surgery. Resolution order: `$CSM_ACCOUNT` env var → nearest `.csmrc` walking up from `$PWD` → global default in `~/.csm/default`.

No build system — plain bash. **Test with `bash test/run-tests.sh`** (dependency-free; uses a fake `claude` on PATH and an isolated `CSM_DIR` under mktemp, so it never touches real accounts). Lint with `shellcheck bin/csm install.sh test/run-tests.sh` and `plutil -lint extras/*.plist`. CI (`.github/workflows/ci.yml`) runs all of that on ubuntu + macos for every push/PR — keep it green.

To reproduce a scenario manually, use the same isolation pattern as the test suite: a fake `claude` script on `PATH` plus `CSM_DIR=/tmp/...`. A fake that exits nonzero exercises keepalive's stale-account path. The shell hook must work under both bash and zsh (`eval "$(csm shell)"`); the suite tests both.

## Layout

- **`bin/csm`** — the entire CLI, a single bash script with a `case` dispatch. The shell integration (a `claude()` wrapper function plus `csm_account_tag` for prompts) is embedded in the `shell)` heredoc and emitted by `csm shell`; users enable it with `eval "$(csm shell)"` in their rc file. There is deliberately no separate hook file to keep in sync.
- **`install.sh`** — dual-mode: copies `bin/csm` from a local checkout, or curls it from the repo raw URL (curl-pipe install). Installs to `$CSM_INSTALL_DIR` (default `~/.local/bin`).
- **`extras/com.csm.keepalive.plist`** — optional launchd agent running `csm keepalive` at 9am/6pm + on load. Uses `/bin/sh -lc` with a PATH prefix, since launchd doesn't expand `$HOME` in ProgramArguments.
- **`extras/systemd/`** — Linux equivalent: a oneshot service + timer with `Persistent=true` (the launchd wake-catch-up analog). Keepalive schedule changes must be mirrored in both.
- **`test/run-tests.sh`** — the whole test suite, plain bash assertions (no bats). Behavior changes need a test here.

## Design invariants

- **Runtime state lives in `$CSM_DIR`** (default `~/.csm`): `accounts/<name>/` dirs, `default` (global default name), `.last-keepalive` (epoch stamp), `keepalive.log`. Account names are validated to `[a-zA-Z0-9._-]` and may not start with `.`, so name-vs-state collisions in the tree can't happen.
- **Keepalive exists because** Claude Code OAuth tokens are short-lived (~8h) and idle accounts miss refresh, forcing re-login. Three overlapping triggers, all deliberate: the opportunistic check inside the `claude()` wrapper (fires via hidden `csm keepalive-due` at most once per `KEEPALIVE_INTERVAL`, backgrounded — the most important one since it's tied to real usage), launchd `StartCalendarInterval` (catches up after sleep, unlike cron), and launchd `RunAtLoad`. Changing keepalive behavior means reviewing all three. `keepalive` stamps `.last-keepalive` *before* running to stop concurrent shells double-firing, and exits nonzero only for dead refresh tokens (`invalid_grant`), not network blips.
- **Keepalive refreshes tokens directly** (cswap-style, adopted deliberately): `refresh_credentials()` reads a profile's `.credentials.json`, and if within 30 min of expiry POSTs the refresh-token grant to Anthropic's token endpoint (`OAUTH_TOKEN_URL`, test-overridable via `CSM_OAUTH_TOKEN_URL`) using Claude Code's public client id, then substitutes the rotated tokens in place and swaps the file atomically. It cooperates with Claude Code's advisory lock protocol (`<config-dir>.lock` directory, mkdir mutex, stale >10s — npm proper-lockfile semantics). **Never corrupt this file**: validate before `mv`, keep writes atomic. Tokens go to Anthropic's endpoint and nowhere else — SECURITY.md documents this boundary precisely; keep code and doc in sync.
- **macOS Keychain facts** (verified 2026-07-15 on a real Mac): the *default* `~/.claude` login stores OAuth creds in a Keychain item with the fixed service name `Claude Code-credentials`; custom `CLAUDE_CONFIG_DIR` profiles do NOT read that item (verified: an imported copy without `.credentials.json` fails auth), so per-profile isolation holds. `csm import` from `~/.claude` therefore extracts the Keychain item into the profile's `.credentials.json` — after which the profile and the default login share one token lineage and whichever refreshes first invalidates the other (rotation). Where a *fresh* `/login` under a custom config dir stores creds (file vs keychain) is still unverified.
- **Exit codes are part of the interface**: `resolve` exits nonzero when nothing resolves (the hook tolerates it with `|| true`), `current` exits nonzero on no/missing account, `keepalive` on any stale account. Scripts and the hook depend on these.
- macOS has no `timeout(1)`; anything needing one must go through the `with_timeout` helper (falls back to `gtimeout`, then no timeout).
- `bin/csm` runs under `set -euo pipefail` — mind errexit semantics when adding `cmd && var=1`-style lines.

## Privacy rule (critical)

This repo is public. Never let real account names, client/customer names, personal emails, or machine-specific paths appear in committed files, examples, issue text, or commit messages. Examples use fictional names (`personal`, `client-acme`). If output from a real machine is needed (e.g. `csm ls`, `csm doctor`), redact account names first.

## Releasing

Bump `CSM_VERSION` in `bin/csm`, add a CHANGELOG entry, tag `vX.Y.Z`, push the tag. Then update the Homebrew formula in the `ImadRashid/homebrew-tap` repo: new tarball URL + `sha256` (`curl -L <tarball-url> | shasum -a 256`).

## Known open items (discussed, not built)

- VS Code/JetBrains extension support — extensions don't inherit shell functions; needs per-workspace env (`terminal.integrated.env.osx` or similar).
- Always-on keepalive host (VPS/Pi) for periods when the laptop is off.
- A `status` command showing per-account token expiry countdown.
- Demo GIF/asciinema for the README.
