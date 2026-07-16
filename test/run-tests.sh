#!/usr/bin/env bash
# csm test suite — dependency-free, safe to run anywhere.
# Uses a fake `claude` binary and an isolated CSM_DIR; never touches
# real accounts or ~/.csm. Works on macOS bash 3.2 and Linux.

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# --- fake claude: records CLAUDE_CONFIG_DIR; fails if the account dir
# --- contains a .stale marker (simulates an expired login).
mkdir -p "$WORK/fakebin"
cat >"$WORK/fakebin/claude" <<'FAKE'
#!/usr/bin/env bash
if [ -n "${CLAUDE_CONFIG_DIR:-}" ] && [ -f "$CLAUDE_CONFIG_DIR/.stale" ]; then
  echo "OAuth token expired" >&2
  exit 1
fi
echo "config=${CLAUDE_CONFIG_DIR:-default} args=$*"
FAKE
chmod +x "$WORK/fakebin/claude"

# --- fake curl: emulates the OAuth token endpoint for direct-refresh tests.
# --- Mode via CSM_TEST_CURL: ok | invalid | down (default down = network error).
cat >"$WORK/fakebin/curl" <<'FAKE'
#!/usr/bin/env bash
out=/dev/null
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    *) shift ;;
  esac
done
case "${CSM_TEST_CURL:-down}" in
  ok)
    printf '{"access_token":"sk-ant-oat01-NEWACCESS","refresh_token":"sk-ant-ort01-NEWREFRESH","expires_in":28800}' >"$out"
    printf 200
    ;;
  invalid)
    printf '{"error":"invalid_grant","error_description":"refresh token revoked"}' >"$out"
    printf 400
    ;;
  *)
    exit 7
    ;;
esac
FAKE
chmod +x "$WORK/fakebin/curl"

export PATH="$WORK/fakebin:$ROOT/bin:$PATH"
export CSM_DIR="$WORK/csm"
unset CSM_ACCOUNT 2>/dev/null || true

PASS=0
FAIL=0

# run <cmd...>: captures combined output in $OUT and exit code in $RC.
run() {
  OUT="$("$@" 2>&1)"
  RC=$?
}

check() { # check <desc> <condition...>
  desc="$1"; shift
  if "$@"; then
    PASS=$((PASS + 1))
    echo "ok   $desc"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL $desc"
    echo "     rc=$RC"
    # shellcheck disable=SC2001
    echo "$OUT" | sed 's/^/     | /'
  fi
}

contains() { case "$OUT" in *"$1"*) return 0 ;; *) return 1 ;; esac; }
rc_is()    { [ "$RC" -eq "$1" ]; }

# ---------------------------------------------------------------- basics
run csm version
check "version prints version"            contains "csm 0."

run csm ls
check "ls with no accounts hints login"   contains "No accounts yet"

run csm current
check "current with nothing exits 1"      rc_is 1

# ---------------------------------------------------------------- login
run csm login </dev/null
check "login without name fails"          rc_is 1

run csm login "bad name" </dev/null
check "login rejects invalid chars"       rc_is 1

run csm login .hidden </dev/null
check "login rejects leading dot"         rc_is 1

run csm login work </dev/null
check "first login becomes global default" contains "global default"
check "account dir created"               test -d "$CSM_DIR/accounts/work"

run csm login work </dev/null
check "duplicate login fails"             rc_is 1

run csm login personal </dev/null
check "second login is not default"       contains "Pin it to a project"

# ---------------------------------------------------------------- import
FAKEHOME="$WORK/fakehome"
mkdir -p "$FAKEHOME/.claude"
echo '{"marker":true}' > "$FAKEHOME/.claude/settings.json"
echo '{"onboarding":true}' > "$FAKEHOME/.claude.json"

run csm import
check "import needs a name"               rc_is 1

run csm import legacy "$WORK/nonexistent"
check "import rejects missing source"     rc_is 1

run csm import work "$FAKEHOME/.claude"
check "import rejects existing name"      rc_is 1

run csm import legacy "$FAKEHOME/.claude"
check "import copies the config dir"      test -f "$CSM_DIR/accounts/legacy/settings.json"
check "import brings sibling .claude.json" test -f "$CSM_DIR/accounts/legacy/.claude.json"
check "import verifies the login"         contains "Verifying"
check "import leaves original untouched"  test -f "$FAKEHOME/.claude/settings.json"
run csm logout legacy -f

# ---------------------------------------------------------------- rename
run csm rename
check "rename needs two names"            rc_is 1

run csm rename nosuch other
check "rename rejects unknown account"    rc_is 1

run csm rename personal work
check "rename rejects existing target"    rc_is 1

run csm rename personal "bad name"
check "rename validates new name"         rc_is 1

run csm rename work biz
check "rename moves the account dir"      test -d "$CSM_DIR/accounts/biz"
check "rename removes the old dir"        test ! -d "$CSM_DIR/accounts/work"
check "rename updates global default"     contains "global default updated"
run csm global
check "default points at new name"        contains "biz"
run csm rename biz work

# ---------------------------------------------------------------- global
run csm global
check "global prints default"             contains "work"

run csm global nosuch
check "global rejects unknown account"    rc_is 1

run csm global personal
check "global can be changed"             contains "personal"
run csm global
check "global change persisted"           contains "personal"
run csm global work

# ---------------------------------------------------------------- pinning
PROJ="$WORK/proj"
mkdir -p "$PROJ/deep/sub"

cd "$PROJ" || exit 1
run csm use nosuch
check "use rejects unknown account"       rc_is 1

run csm use personal
check "use writes pin"                    test -f "$PROJ/.csmrc"
check "pin contains account name"         grep -q personal "$PROJ/.csmrc"

cd "$PROJ/deep/sub" || exit 1
run csm resolve
check "resolve walks up to pin"           contains "personal"

run csm current
check "current explains pin source"       contains ".csmrc"

run env CSM_ACCOUNT=work csm resolve
check "CSM_ACCOUNT overrides pin"         contains "work"

run csm env
check "env prints export line"            contains "export CLAUDE_CONFIG_DIR="
check "env points at pinned account"      contains "/accounts/personal"

run csm which
check "which prints pinned config dir"    contains "/accounts/personal"

run csm which work
check "which accepts explicit name"       contains "/accounts/work"

cd "$PROJ" || exit 1
run csm unuse
check "unuse removes pin"                 test ! -f "$PROJ/.csmrc"
run csm unuse
check "unuse without pin is harmless"     rc_is 0

run csm current
check "falls back to global default"      contains "global default"

echo "ghost" > "$PROJ/.csmrc"
run csm current
check "pin to missing account warns"      contains "WARNING"
check "pin to missing account exits 1"    rc_is 1
rm -f "$PROJ/.csmrc"
cd "$WORK" || exit 1

# ---------------------------------------------------------------- exec
run csm exec personal --print hi
check "exec sets account config dir"      contains "config=$CSM_DIR/accounts/personal"
check "exec forwards args"                contains "args=--print hi"

run csm exec nosuch
check "exec rejects unknown account"      rc_is 1

# ---------------------------------------------------------------- keepalive
run csm keepalive
check "keepalive ok when all healthy"     rc_is 0
check "keepalive stamps timestamp file"   test -f "$CSM_DIR/.last-keepalive"

touch "$CSM_DIR/accounts/personal/.stale"
run csm keepalive
check "keepalive detects stale account"   contains "FAILED"
check "keepalive exits 1 on stale"        rc_is 1
rm -f "$CSM_DIR/accounts/personal/.stale"

run csm keepalive-due
check "keepalive not due right after run" rc_is 1

echo "0" > "$CSM_DIR/.last-keepalive"
run csm keepalive-due
check "keepalive due with ancient stamp"  rc_is 0

echo "garbage" > "$CSM_DIR/.last-keepalive"
run csm keepalive-due
check "corrupt stamp treated as due"      rc_is 0
date +%s > "$CSM_DIR/.last-keepalive"

# ---------------------------------------------------------------- direct token refresh
REFRESH_DIR="$CSM_DIR/accounts/refreshy"
mkdir -p "$REFRESH_DIR"
FUTURE_MS=$(( ( $(date +%s) + 7200 ) * 1000 ))
PAST_MS=$(( ( $(date +%s) - 100 ) * 1000 ))

write_creds() { # write_creds <expiresAt-ms>
  cat >"$REFRESH_DIR/.credentials.json" <<EOF
{"claudeAiOauth":{"accessToken":"sk-ant-oat01-OLDACCESS","refreshToken":"sk-ant-ort01-OLDREFRESH","expiresAt":$1,"scopes":["user:inference"],"subscriptionType":"pro"}}
EOF
}

write_creds "$FUTURE_MS"
run csm keepalive
check "fresh token is left alone"          contains "ok (token still fresh)"
check "fresh token file untouched"         grep -q OLDACCESS "$REFRESH_DIR/.credentials.json"

write_creds "$PAST_MS"
run env CSM_TEST_CURL=ok csm keepalive
check "expired token gets refreshed"       contains "ok (token refreshed)"
check "rotated access token written"       grep -q NEWACCESS "$REFRESH_DIR/.credentials.json"
check "rotated refresh token written"      grep -q NEWREFRESH "$REFRESH_DIR/.credentials.json"
check "other credential fields preserved"  grep -q subscriptionType "$REFRESH_DIR/.credentials.json"
check "expiry timestamp updated"           test "$(sed -n 's/.*"expiresAt"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p' "$REFRESH_DIR/.credentials.json")" -gt "$FUTURE_MS"

write_creds "$PAST_MS"
run env CSM_TEST_CURL=invalid csm keepalive
check "invalid_grant reported as re-login" contains "refresh token rejected"
check "invalid_grant exits 1"              rc_is 1
check "rejected creds file left intact"    grep -q OLDACCESS "$REFRESH_DIR/.credentials.json"

write_creds "$PAST_MS"
run env CSM_TEST_CURL=down csm keepalive
check "endpoint outage is a warning"       contains "WARN"
check "outage does not exit 1"             rc_is 0
check "outage leaves creds intact"         grep -q OLDACCESS "$REFRESH_DIR/.credentials.json"
check "no leftover lock after refresh"     test ! -d "$REFRESH_DIR.lock"

rm -rf "$REFRESH_DIR"

# ---------------------------------------------------------------- shell hook
hook_test() {
  # shellcheck disable=SC2016  # single quotes intentional: expands in the child shell
  "$1" -c '
    eval "$(csm shell)"
    mkdir -p "$1/hookproj" && cd "$1/hookproj"
    csm use personal >/dev/null
    claude --print hello
    csm_account_tag
  ' hook_test "$WORK"
}

run hook_test bash
check "bash hook routes to pinned account" contains "config=$CSM_DIR/accounts/personal"
check "bash hook prints prompt tag"        contains "[personal]"
rm -rf "$WORK/hookproj"

if command -v zsh >/dev/null 2>&1; then
  run hook_test zsh
  check "zsh hook routes to pinned account" contains "config=$CSM_DIR/accounts/personal"
  rm -rf "$WORK/hookproj"
else
  echo "skip zsh hook tests (zsh not installed)"
fi

# ---------------------------------------------------------------- logout
run csm logout personal -f
check "logout -f removes account"         test ! -d "$CSM_DIR/accounts/personal"

run csm logout work -f
check "logout of default clears default"  contains "global default"
run csm global
check "no default after removing it"      contains "No global default"

run csm logout nosuch -f
check "logout rejects unknown account"    rc_is 1

# ---------------------------------------------------------------- summary
echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
