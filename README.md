# csm — Claude Session Manager

Pin a Claude Code account per project, the way `nvm` and `fvm` pin runtime versions.

If you use Claude Code with more than one account — personal and work, or one per client — you know the dance: log out, log back in, forget which account you're on, burn the wrong subscription's usage. `csm` ends it:

```bash
csm login personal          # log in once per account
csm login client-acme

cd ~/projects/acme-app
csm use client-acme         # writes .csmrc — this folder is now pinned

claude                      # just works — runs as client-acme, here and in subfolders
```

## How it works

Claude Code officially supports the `CLAUDE_CONFIG_DIR` environment variable. `csm` gives each account its own config directory under `~/.csm/accounts/<name>/`, so credentials, settings, and session history are fully isolated per account. No credential-file editing, no keychain surgery, no third-party servers — each "account" is just a folder Claude Code is pointed at.

A tiny shell wrapper resolves which account applies whenever you run `claude`:

1. `$CSM_ACCOUNT` environment variable, if set
2. the nearest `.csmrc` file, walking up from the current directory (like `.nvmrc`)
3. the global default (`csm global <name>`)

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/ImadRashid/claude-session-manager/main/install.sh | bash
```

Or from a checkout: `./install.sh`. Then enable the shell integration — add to `~/.zshrc` or `~/.bashrc`:

```bash
eval "$(csm shell)"
```

Verify with `csm doctor`.

## Commands

| Command | What it does |
|---|---|
| `csm login <name>` | Add an account — opens Claude Code so you can `/login`, then exit |
| `csm logout <name>` | Remove an account and its credentials/history (asks first; `-f` to skip) |
| `csm ls` | List accounts, marking the one active in the current directory |
| `csm use <name>` | Pin the current project to an account (writes `.csmrc`) |
| `csm unuse` | Remove the current directory's pin |
| `csm global [<name>]` | Show or set the global default account |
| `csm current` | Show which account applies here, and why |
| `csm exec <name> [args]` | One-off: run Claude Code with a specific account |
| `csm env` | Print an `export CLAUDE_CONFIG_DIR=...` line (use with `eval`) |
| `csm which [<name>]` | Print an account's config directory |
| `csm keepalive` | Refresh every account's login token; report accounts that need re-login |
| `csm doctor` | Check the installation |

## `.csmrc`

A plain-text file containing an account name, dropped in a project root by `csm use`. It applies to that directory and everything below it. Commit it if your teammates should use the same account name; gitignore it if the pin is personal.

## Keepalive (optional but recommended)

Claude Code's OAuth tokens are short-lived, and idle accounts can miss their refresh window — forcing a full re-login and killing any long-running session. `csm keepalive` sends a trivial `claude --print "ok"` to every account to exercise each refresh token, and reports which accounts have actually gone stale instead of failing silently.

It fires automatically from the shell integration (at most once per 24h, in the background, piggybacking on real usage). For coverage on days you don't touch a terminal, macOS users can also install the launchd agent, which runs at 9am/6pm and catches up after sleep:

```bash
cp extras/com.csm.keepalive.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.csm.keepalive.plist
```

Known gap: if the machine is fully off for an extended period, nothing local can run — an always-on host (VPS/Pi) is the only fix, and isn't built yet.

## Notes

- **Terminal only for now.** The Claude Code VS Code/JetBrains extensions don't inherit shell functions. Workaround: set `CLAUDE_CONFIG_DIR` in the workspace (e.g. `.vscode/settings.json` → `terminal.integrated.env.osx`), pointing at `$(csm which <name>)`.
- `csm` never touches `~/.claude` — your existing default login keeps working for directories with no pin and no global default.
- Storage location is overridable via `$CSM_DIR` (default `~/.csm`).

## License

MIT
