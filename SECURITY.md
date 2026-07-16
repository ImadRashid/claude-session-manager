# Security Policy

## What csm does and doesn't touch

csm manages Claude Code accounts by pointing the officially supported `CLAUDE_CONFIG_DIR` environment variable at per-account directories under `~/.csm/accounts/`. Within that design:

- **Account switching never touches credentials.** Running `claude` through csm only sets an environment variable; Claude Code reads and writes its own files.
- **`csm keepalive` does handle OAuth tokens — locally, and only toward Anthropic.** It reads each profile's `.credentials.json`, and if the access token is near expiry it performs the same refresh-token grant Claude Code itself performs, against **Anthropic's own token endpoint** (`platform.claude.com/v1/oauth/token`, overridable via `CSM_OAUTH_TOKEN_URL`), then writes the rotated tokens back atomically under Claude Code's own advisory lock. Refresh tokens are sent to that endpoint and **nowhere else** — csm has no server, no telemetry, no third-party calls. Profiles without file credentials fall back to a `claude --print "ok"` ping so Claude Code refreshes its own way.
- **`csm import` on macOS may read the Keychain once**, with your consent via the standard macOS Keychain prompt, to copy the default login's credential into the new profile. It never deletes or modifies the Keychain item.
- The only other network call is `csm upgrade`, which downloads `bin/csm` from this repository over HTTPS and syntax-checks it before installing.
- Everything is local: account names, pins (`.csmrc`), and the global default are plain-text files on your machine.

Things to be aware of as a user:

- `~/.csm/accounts/<name>/` contains whatever Claude Code stores for a login — treat it like `~/.claude`. Don't commit it, sync it, or back it up to untrusted places.
- `.csmrc` files contain only an account *name* (a label you chose), never credentials. Still, if your account names are sensitive (e.g. client names), gitignore `.csmrc` instead of committing it.
- The curl-pipe installer is convenient but requires trusting this repo; you can always read `install.sh` first or install by copying `bin/csm` manually.

## Reporting a vulnerability

Please **do not** open a public issue for security problems. Use GitHub's private vulnerability reporting: the **Security** tab of this repository → **Report a vulnerability**. You'll get a response as quickly as possible, typically within a few days.
