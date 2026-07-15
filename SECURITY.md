# Security Policy

## What csm does and doesn't touch

csm manages Claude Code accounts by pointing the officially supported `CLAUDE_CONFIG_DIR` environment variable at per-account directories under `~/.csm/accounts/`. Within that design:

- csm **never reads, parses, or transmits credentials**. Claude Code itself writes and refreshes whatever it stores inside each account directory; csm only creates the directories and sets the environment variable.
- csm makes **no network calls of its own**, with two explicit exceptions: `csm upgrade` (downloads `bin/csm` from this repository over HTTPS and syntax-checks it before installing) and `csm keepalive` (runs `claude --print "ok"`, i.e. Claude Code talks to Anthropic, not csm).
- Everything is local: account names, pins (`.csmrc`), and the global default are plain-text files on your machine.

Things to be aware of as a user:

- `~/.csm/accounts/<name>/` contains whatever Claude Code stores for a login — treat it like `~/.claude`. Don't commit it, sync it, or back it up to untrusted places.
- `.csmrc` files contain only an account *name* (a label you chose), never credentials. Still, if your account names are sensitive (e.g. client names), gitignore `.csmrc` instead of committing it.
- The curl-pipe installer is convenient but requires trusting this repo; you can always read `install.sh` first or install by copying `bin/csm` manually.

## Reporting a vulnerability

Please **do not** open a public issue for security problems. Use GitHub's private vulnerability reporting: the **Security** tab of this repository → **Report a vulnerability**. You'll get a response as quickly as possible, typically within a few days.
