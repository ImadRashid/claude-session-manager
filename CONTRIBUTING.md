# Contributing to csm

Thanks for your interest! csm is deliberately small: one dependency-free bash script. Contributions that keep it that way are the easiest to merge.

## Ground rules

- **No dependencies.** `bin/csm` must run on stock macOS bash 3.2 and any Linux bash — no bash 4+ features (no associative arrays, no `${var,,}`), no external tools beyond POSIX basics + `curl`. macOS has no `timeout(1)`; use the `with_timeout` helper.
- **shellcheck-clean.** CI runs `shellcheck` on every script. Targeted `# shellcheck disable=` comments with a reason are fine; blanket disables are not.
- **Exit codes are part of the interface.** `resolve`, `current`, and `keepalive` communicate through exit codes that the shell hook and user scripts depend on. Don't change them without a very good reason.
- **The shell hook lives inside `bin/csm`** (the `shell)` heredoc) so there's no second copy to drift. Keep it POSIX-function compatible with both bash and zsh.

## Running the tests

```bash
bash test/run-tests.sh
```

The suite is dependency-free and safe: it uses a fake `claude` binary on `PATH` and an isolated `CSM_DIR` under `mktemp -d`, so it never touches real accounts or `~/.csm`. Use the same pattern when testing manually:

```bash
mkdir -p /tmp/fake
printf '#!/bin/bash\necho "config=$CLAUDE_CONFIG_DIR"\n' > /tmp/fake/claude
chmod +x /tmp/fake/claude
PATH="/tmp/fake:$PWD/bin:$PATH" CSM_DIR=/tmp/csm-test csm login demo </dev/null
```

A fake `claude` that exits nonzero exercises the keepalive stale-detection path.

## Submitting changes

1. Fork, branch, make your change.
2. Add or update tests in `test/run-tests.sh` for any behavior change.
3. Run `bash test/run-tests.sh` and `shellcheck bin/csm install.sh test/run-tests.sh`.
4. Open a PR describing what changed and why. Keep PRs focused — one change per PR.

For anything nontrivial, open an issue first so we can agree on the approach before you invest time.
