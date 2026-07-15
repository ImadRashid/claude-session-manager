# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

**csm (Claude Session Manager)** — an open-source, nvm/fvm-style multi-account manager for Claude Code. Users log in multiple accounts (`csm login <name>`), pin a project to one (`csm use <name>` writes a `.csmrc` file, like `.nvmrc`), and set a global default (`csm global <name>`). A shell wrapper makes plain `claude` resolve the right account automatically.

**Core mechanism:** each account is an isolated directory under `~/.csm/accounts/<name>/` used as `CLAUDE_CONFIG_DIR` (officially supported by Claude Code). No credential-file editing, no keychain surgery. Resolution order: `$CSM_ACCOUNT` env var → nearest `.csmrc` walking up from `$PWD` → global default in `~/.csm/default`.

There is no build system or test framework — plain bash. Validate with `bash -n bin/csm`, `shellcheck bin/csm install.sh`, and `plutil -lint extras/*.plist`.

## Testing without touching real accounts

Point `CSM_DIR` at a temp dir and shadow `claude` with a fake on `PATH`:

```bash
mkdir -p /tmp/fake && printf '#!/bin/bash\necho "config=$CLAUDE_CONFIG_DIR"\n' > /tmp/fake/claude && chmod +x /tmp/fake/claude
PATH="/tmp/fake:$PWD/bin:$PATH" CSM_DIR=/tmp/csm-test csm login work </dev/null
```

`csm keepalive` treats a nonzero exit from `claude --print "ok"` as a stale account, so a fake that exits 1 exercises the failure path. Test the shell hook itself with `eval "$(csm shell)"` in both bash and zsh — it must stay POSIX-function compatible with both.

## Layout

- **`bin/csm`** — the entire CLI, a single bash script with a `case` dispatch. The shell integration (a `claude()` wrapper function plus `csm_account_tag` for prompts) is embedded in the `shell)` heredoc and emitted by `csm shell`; users enable it with `eval "$(csm shell)"` in their rc file. There is deliberately no separate hook file to keep in sync.
- **`install.sh`** — dual-mode: copies `bin/csm` from a local checkout, or curls it from the repo raw URL (curl-pipe install). Installs to `$CSM_INSTALL_DIR` (default `~/.local/bin`).
- **`extras/com.csm.keepalive.plist`** — optional launchd agent running `csm keepalive` at 9am/6pm + on load. Uses `/bin/sh -lc` with a PATH prefix, since launchd doesn't expand `$HOME` in ProgramArguments.

## Design invariants

- **Runtime state lives in `$CSM_DIR`** (default `~/.csm`): `accounts/<name>/` dirs, `default` (global default name), `.last-keepalive` (epoch stamp), `keepalive.log`. Account names are validated to `[a-zA-Z0-9._-]` and may not start with `.`, so name-vs-state collisions in the tree can't happen.
- **Keepalive exists because** Claude Code OAuth tokens are short-lived (~8h) and idle accounts miss refresh, forcing re-login. Three overlapping triggers, all deliberate: the opportunistic check inside the `claude()` wrapper (fires via hidden `csm keepalive-due` at most once per `KEEPALIVE_INTERVAL`, backgrounded — the most important one since it's tied to real usage), launchd `StartCalendarInterval` (catches up after sleep, unlike cron), and launchd `RunAtLoad`. Changing keepalive behavior means reviewing all three. `keepalive` stamps `.last-keepalive` *before* running to stop concurrent shells double-firing, and exits nonzero if any account is stale.
- **Exit codes are part of the interface**: `resolve` exits nonzero when nothing resolves (the hook tolerates it with `|| true`), `current` exits nonzero on no/missing account, `keepalive` on any stale account. Scripts and the hook depend on these.
- macOS has no `timeout(1)`; anything needing one must go through the `with_timeout` helper (falls back to `gtimeout`, then no timeout).
- `bin/csm` runs under `set -euo pipefail` — mind errexit semantics when adding `cmd && var=1`-style lines.

## Known open items (discussed, not built)

- VS Code/JetBrains extension support — extensions don't inherit shell functions; needs per-workspace env (`terminal.integrated.env.osx` or similar).
- Always-on keepalive host (VPS/Pi) for periods when the laptop is off.
- A `status` command showing per-account token expiry countdown.
- Distribution: Homebrew formula/tap. Repo: https://github.com/ImadRashid/claude-session-manager (binary stays `csm`).
