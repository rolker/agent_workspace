#!/usr/bin/env bash
# Tests for the nightly test-suite check, .agent/background_checks/test_suite
# (issue #693): pass and fail, the finding and its first_seen kept across
# nights, a pass clearing a failure, the runner's failed fetch (skip on a
# commit already tested, run "as last fetched" on a new one), the copy (made
# at origin's default branch, unpushable, removed afterwards), the isolation
# of the command (a stand-in real HOME and the fixture main checkout come out
# unchanged; tokens and the ssh agent unset), and nothing left running after
# a deadline cut or a TERM to the check.
#
# The check is run directly with the BG_* variables the runner would set,
# against a synthetic main checkout and a bare upstream under a mktemp
# sandbox, with a stub test command given through BG_TEST_SUITE_CMD (the
# check's test-only hook). No network, no systemd, no real HOME.
#
# covers: .agent/background_checks/test_suite
#
# Run: bash .agent/scripts/tests/test_test_suite_check.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"
CHECK="$REAL_ROOT/.agent/background_checks/test_suite"

unset BG_TEST_SUITE_CMD BG_FETCH BG_DEADLINE

PASS=0
FAIL=0

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    expected: ${expected}"
        echo "    actual:   ${actual}"
        FAIL=$((FAIL + 1))
    fi
}

assert_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    needle:   ${needle}"
        echo "    haystack: ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

assert_not_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    unexpected: ${needle}"
        echo "    haystack:   ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

SANDBOX="$(mktemp -d)"
PIDFILES=()
cleanup() {
    local f p
    for f in "${PIDFILES[@]-}"; do
        { [ -n "$f" ] && [ -f "$f" ]; } || continue
        while read -r p; do kill -KILL "$p" 2>/dev/null || true; done < "$f"
    done
    chmod -R u+rwX "$SANDBOX" 2>/dev/null || true
    rm -rf "$SANDBOX"
}
trap cleanup EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

# A fixture: <d>/up.git (the upstream), <d>/main (the main checkout, origin
# = up.git, fetched), <d>/repos (BG_REPOS), <d>/state, <d>/out, <d>/ctl
# (the stub's mode), <d>/stub (the test command), <d>/realhome (a stand-in
# real HOME). Prints <d>.
make_fixture() {
    local d
    d="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$d/seed" "$d/state" "$d/out" "$d/realhome/.claude" "$d/realhome/.config/gh"
    echo one > "$d/seed/file"
    printf 'ignored.txt\n' > "$d/seed/.gitignore"
    gitq -C "$d/seed" init --quiet
    gitq -C "$d/seed" add -A
    gitq -C "$d/seed" commit --quiet -m one
    gitq clone --quiet --bare "$d/seed" "$d/up.git"
    gitq clone --quiet "$d/up.git" "$d/main"
    echo ignored > "$d/main/ignored.txt"
    printf 'main:%s\n' "$d/main" > "$d/repos"
    echo marker > "$d/realhome/marker"
    printf '%s\n' "$d/main" > "$d/realhome/.claude/agent-workspace-root"
    echo "token: secret" > "$d/realhome/.config/gh/hosts.yml"
    echo pass > "$d/ctl"
    cat > "$d/stub" <<'EOF'
#!/usr/bin/env bash
# The stub test command: $1 is the fixture directory.
d="$1"
mode="$(cat "$d/ctl")"
echo "pwd=$PWD"
echo "HOME=$HOME"
echo "TMPDIR=${TMPDIR-unset}"
echo "XDG_CONFIG_HOME=${XDG_CONFIG_HOME-unset}"
echo "GH_TOKEN=${GH_TOKEN-unset}"
echo "GITHUB_TOKEN=${GITHUB_TOKEN-unset}"
echo "SSH_AUTH_SOCK=${SSH_AUTH_SOCK-unset}"
echo "SSH_ASKPASS=${SSH_ASKPASS-unset}"
echo "LANG=${LANG-unset}"
echo "head=$(git rev-parse HEAD)"
echo "origin=$(git remote get-url origin 2>&1)"
echo "email=$(git config user.email)"
# What a suite might do: write in HOME, in the copy, follow the root
# pointer, push.
echo x > "$HOME/written"
echo x > written_in_copy
if root="$(cat "$HOME/.claude/agent-workspace-root" 2>/dev/null)"; then echo x > "$root/leaked"; fi
git push origin HEAD:refs/heads/pushed >/dev/null 2>&1; echo "push_rc=$?"
case "$mode" in
    pass)
        echo "run_script_tests: all 3 suites passed in 1s"; exit 0 ;;
    fail)
        echo ""
        echo "===== FAILED: test_alpha.sh ====="
        echo "TEST: alpha"
        echo "  FAIL: alpha broke"
        echo "===== end of test_alpha.sh ====="
        echo ""
        echo "===== FAILED: test_beta.sh ====="
        echo "beta exploded"
        echo "===== end of test_beta.sh ====="
        echo "run_script_tests: 2 of 3 suites failed in 1s: test_alpha.sh test_beta.sh" >&2
        exit 1 ;;
    hang)
        # A worker in a session of its own, then a long wait.
        setsid sleep 300 < /dev/null > /dev/null 2>&1 &
        echo "$!" >> "$d/pids"
        sleep 300 &
        echo "$!" >> "$d/pids"
        : > "$d/started"
        wait ;;
esac
EOF
    chmod +x "$d/stub"
    echo "$d"
}

# Run the check for fixture <d>; extra environment through the caller.
# Sets RC and REASON.
RC=0; REASON=""
run_check() {
    local d="$1"
    rm -rf "$d/out"; mkdir -p "$d/out"
    RC=0
    (cd "$d/out" && env HOME="$d/realhome" GH_TOKEN=tok GITHUB_TOKEN=tok SSH_AUTH_SOCK="$d/agent.sock" \
        BG_ROOT_NAME="${ROOT_NAME:-_workspace}" BG_ROOT_PATH="$d/main" BG_REPOS="$d/repos" \
        BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/main" \
        BG_DEADLINE="${DEADLINE:-$(( $(date +%s) + 600 ))}" BG_FETCH="${FETCH:-ok}" \
        BG_TEST_SUITE_CMD="${CMD-$d/stub $d}" "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") || RC=$?
    REASON="$(cat "$d/out/reason" 2>/dev/null || true)"
}

# A new commit on upstream, fetched into the main checkout's origin/main.
advance() {
    local d="$1" w
    w="$(mktemp -d -p "$SANDBOX")"
    gitq clone --quiet "$d/up.git" "$w/c"
    echo "$RANDOM" >> "$w/c/file"
    gitq -C "$w/c" commit --quiet -am next
    gitq -C "$w/c" push --quiet origin HEAD:main
    gitq -C "$d/main" fetch --quiet --no-write-fetch-head origin
}

# What the main checkout and the stand-in HOME hold.
fingerprint() {
    local d="$1"
    (cd "$d/main" && git rev-parse HEAD && git ls-files -s | sha256sum && git status --porcelain --ignored \
        && find . -path ./.git -prune -o -print | LC_ALL=C sort && git for-each-ref)
    (cd "$d/realhome" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum)
}

no_leftovers() {  # <d>
    local p alive=""
    [ -f "$1/pids" ] || { echo none; return 0; }
    while read -r p; do kill -0 "$p" 2>/dev/null && alive+="$p "; done < "$1/pids"
    echo "${alive:-none}"
}

today() { date +%F; }

test_pass() {
    echo "TEST: a pass: exit 0, no finding, last_pass written, counts, the log names the commit"
    local d sha
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    sha="$(git -C "$d/main" rev-parse origin/main)"
    run_check "$d"
    assert_eq "exit 0" "0" "$RC"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
    assert_eq "last_pass" "$sha $(today)" "$(cat "$d/state/last_pass" 2>&1)"
    assert_eq "no failing state" "no" "$([ -e "$d/state/failing" ] && echo yes || echo no)"
    assert_eq "counts" '{"suites":3,"failed":0}' "$(jq -c '{suites, failed}' "$d/out/counts.json" 2>&1)"
    assert_contains "first line names the commit" "commit $sha of main (main)" "$(head -n 1 "$d/out/tests.log")"
    assert_contains "the command ran at that commit" "head=$sha" "$(cat "$d/out/tests.log")"
    assert_eq "the log is kept in the state" "yes" "$([ -s "$d/state/last_tests.log" ] && echo yes || echo no)"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "the work home is removed" "no" "$([ -e "$d/state/work-home" ] && echo yes || echo no)"
}

test_fail_then_same_then_pass_then_new() {
    echo "TEST: a failure is one finding keyed by the sha; the same sha keeps first_seen; a pass clears; a new failing sha is today"
    local d sha f sha2
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    sha="$(git -C "$d/main" rev-parse origin/main)"
    echo fail > "$d/ctl"
    run_check "$d"
    assert_eq "exit 0 (ran)" "0" "$RC"
    f="$(cat "$d/out/findings.jsonl")"
    assert_eq "one finding" "1" "$(jq -s length <<< "$f")"
    assert_eq "id is the sha" "$sha" "$(jq -r .id <<< "$f")"
    assert_eq "verdict" "tests failed" "$(jq -r .verdict <<< "$f")"
    assert_eq "title" "Nightly tests on main failed at ${sha:0:12}" "$(jq -r .title <<< "$f")"
    assert_contains "summary names alpha and its FAIL line" "Failed: test_alpha.sh (FAIL: alpha broke); test_beta.sh (beta exploded)" "$(jq -r .summary <<< "$f")"
    assert_contains "summary names beta and its first line" "test_beta.sh (beta exploded)" "$(jq -r .summary <<< "$f")"
    assert_eq "evidence" "main $sha" "$(jq -r '.evidence[0] | "\(.repo) \(.ref)"' <<< "$f")"
    assert_eq "first_seen today" "$(today)" "$(jq -r .first_seen <<< "$f")"
    assert_eq "counts" '{"suites":3,"failed":2}' "$(jq -c '{suites, failed}' "$d/out/counts.json" 2>&1)"

    # The same sha failing again, first seen on an earlier day.
    echo "$sha 2026-01-02 2026-01-02" > "$d/state/failing"
    run_check "$d"
    assert_eq "same sha keeps first_seen" "2026-01-02" "$(jq -r .first_seen "$d/out/findings.jsonl")"
    assert_eq "failing state keeps it" "$sha 2026-01-02 $(today)" "$(cat "$d/state/failing")"

    echo pass > "$d/ctl"
    run_check "$d"
    assert_eq "a pass clears the failing state" "no" "$([ -e "$d/state/failing" ] && echo yes || echo no)"
    assert_eq "a pass writes no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"

    echo "$sha 2026-01-02 2026-01-02" > "$d/state/failing"
    advance "$d"
    sha2="$(git -C "$d/main" rev-parse origin/main)"
    echo fail > "$d/ctl"
    run_check "$d"
    assert_eq "a new failing sha is the id" "$sha2" "$(jq -r .id "$d/out/findings.jsonl")"
    assert_eq "and is first seen today" "$(today)" "$(jq -r .first_seen "$d/out/findings.jsonl")"
}

test_fetch_failed() {
    echo "TEST: a failed fetch: skip with the reason on a commit already tested; run 'as last fetched' on a new one"
    local d sha sha2
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    sha="$(git -C "$d/main" rev-parse origin/main)"
    run_check "$d"
    assert_eq "first run passes" "0" "$RC"
    FETCH="failed: Permission denied (publickey)." run_check "$d"
    assert_eq "skipped (75)" "75" "$RC"
    assert_eq "the reason" "fetch failed (Permission denied (publickey).); ${sha:0:12} already tested $(today): passed" "$REASON"
    assert_eq "no copy made" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"

    echo fail > "$d/ctl"
    advance "$d"
    sha2="$(git -C "$d/main" rev-parse origin/main)"
    FETCH="failed: Permission denied (publickey)." run_check "$d"
    assert_eq "an untested commit runs" "0" "$RC"
    assert_contains "the log's first line says as last fetched" "commit $sha2 of main (main), main as last fetched (failed: Permission denied (publickey).)" "$(head -n 1 "$d/out/tests.log")"
    assert_contains "the finding says as last fetched" "main as last fetched" "$(jq -r .summary "$d/out/findings.jsonl")"

    FETCH="failed: Permission denied (publickey)." run_check "$d"
    assert_eq "the failing commit again: skipped" "75" "$RC"
    assert_contains "the reason says what the last test found" "${sha2:0:12} already tested $(today): tests failed" "$REASON"

    FETCH="not fetched" run_check "$d"
    assert_eq "not fetched on a tested commit: skipped too" "75" "$RC"
    assert_contains "named as not fetched" "not fetched; ${sha2:0:12} already tested" "$REASON"
}

test_isolation() {
    echo "TEST: isolation: the stand-in HOME and the main checkout come out unchanged; HOME, TMPDIR, tokens, ssh agent are the sandbox's or unset; the copy cannot push"
    local d before after log up_refs
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    up_refs="$(git -C "$d/up.git" for-each-ref)"
    before="$(fingerprint "$d")"
    run_check "$d"
    after="$(fingerprint "$d")"
    log="$(cat "$d/out/tests.log")"
    assert_eq "ran" "0" "$RC"
    assert_eq "main checkout and stand-in HOME unchanged" "$before" "$after"
    assert_eq "no file leaked through the root pointer" "no" "$([ -e "$d/main/leaked" ] && echo yes || echo no)"
    assert_contains "cwd is the copy" "pwd=$d/state/work" "$log"
    assert_contains "HOME is the work home" "HOME=$d/state/work-home" "$log"
    assert_contains "TMPDIR inside it" "TMPDIR=$d/state/work-home/tmp" "$log"
    assert_contains "XDG_CONFIG_HOME inside it" "XDG_CONFIG_HOME=$d/state/work-home/.config" "$log"
    assert_contains "GH_TOKEN unset" "GH_TOKEN=unset" "$log"
    assert_contains "GITHUB_TOKEN unset" "GITHUB_TOKEN=unset" "$log"
    assert_contains "SSH_AUTH_SOCK unset" "SSH_AUTH_SOCK=unset" "$log"
    assert_contains "a git identity" "email=nightly-tests@localhost.invalid" "$log"
    assert_contains "origin is upstream, not the main checkout" "origin=$d/up.git" "$log"
    assert_not_contains "push failed" "push_rc=0" "$log"
    assert_eq "upstream gained no ref" "$up_refs" "$(git -C "$d/up.git" for-each-ref)"
}

test_no_test_command_and_no_origin() {
    echo "TEST: a root with no test command is skipped; a repo with no origin/main is skipped"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    ROOT_NAME=alpha CMD="" run_check "$d"
    assert_eq "skipped" "75" "$RC"
    assert_eq "reason" "no test command for this root" "$REASON"
    git -C "$d/main" update-ref -d refs/remotes/origin/HEAD 2>/dev/null || true
    git -C "$d/main" update-ref -d refs/remotes/origin/main
    run_check "$d"
    assert_eq "no default branch: skipped" "75" "$RC"
    assert_contains "reason" "no default branch resolves" "$REASON"
}

test_deadline_cut_leaves_nothing() {
    echo "TEST: a deadline cut: the check fails (no finding), nothing of the command left running, the copy removed"
    local d t0 secs
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    echo hang > "$d/ctl"
    t0="$(date +%s)"
    # KEEP is 60 s: 63 s ahead leaves the command 3 s.
    DEADLINE=$(( t0 + 63 )) run_check "$d"
    secs=$(( $(date +%s) - t0 ))
    assert_eq "failed (non-zero, not 75)" "yes" "$([ "$RC" -ne 0 ] && [ "$RC" -ne 75 ] && echo yes || echo no)"
    assert_contains "says it did not finish" "did not finish" "$(cat "$d/stderr")"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
    assert_eq "nothing left running" "none" "$(no_leftovers "$d")"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "within the cut and the reap (${secs}s)" "yes" "$([ "$secs" -lt 20 ] && echo yes || echo no)"
}

test_term_leaves_nothing() {
    echo "TEST: TERM to the check: passed on, nothing left running, the copy and work home removed"
    local d pid i rc=0
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    echo hang > "$d/ctl"
    mkdir -p "$d/out"
    (cd "$d/out" && exec env HOME="$d/realhome" BG_ROOT_NAME=_workspace BG_ROOT_PATH="$d/main" \
        BG_REPOS="$d/repos" BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/main" \
        BG_DEADLINE=$(( $(date +%s) + 600 )) BG_FETCH=ok BG_TEST_SUITE_CMD="$d/stub $d" \
        "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") &
    pid=$!
    for (( i = 0; i < 200; i++ )); do [ -e "$d/started" ] && break; sleep 0.1; done
    assert_eq "the command started" "yes" "$([ -e "$d/started" ] && echo yes || echo no)"
    kill -TERM "$pid"
    wait "$pid" || rc=$?
    assert_eq "the check ended by the signal (143)" "143" "$rc"
    assert_eq "nothing left running" "none" "$(no_leftovers "$d")"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "the work home is removed" "no" "$([ -e "$d/state/work-home" ] && echo yes || echo no)"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
}

test_describe() {
    echo "TEST: describe: no needs, a timeout, a summary; writes nothing"
    local out
    out="$(cd "$SANDBOX" && "$CHECK" describe)"
    assert_contains "needs nothing" "needs:"$'\n' "$out"$'\n'
    assert_contains "timeout" "timeout: 720" "$out"
    assert_contains "summary" "summary: " "$out"
}

ALL_TESTS=(
    test_describe
    test_pass
    test_fail_then_same_then_pass_then_new
    test_fetch_failed
    test_isolation
    test_no_test_command_and_no_origin
    test_deadline_cut_leaves_nothing
    test_term_leaves_nothing
)
for t in "${@:-${ALL_TESTS[@]}}"; do "$t"; done

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
