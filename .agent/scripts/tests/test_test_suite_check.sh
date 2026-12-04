#!/usr/bin/env bash
# Tests for the nightly test-suite check, .agent/background_checks/test_suite
# (issues #693, #700): pass and fail, the finding and its first_seen kept
# across nights, a pass clearing a failure, the public address (from the
# origin's github.com slug; none: skipped), the clone (upstream's default
# branch tip, not the main checkout's; anonymous, no askpass or .netrc
# reaching it; a failed or timed-out clone fails the check), the copy
# (origin the public URL, unpushable, removed afterwards), the isolation of
# the command (a stand-in real HOME and the fixture main checkout come out
# unchanged; tokens and the ssh agent unset), and nothing left running after
# a deadline cut or a TERM to the check.
#
# The check is run directly with the BG_* variables the runner would set,
# against a synthetic main checkout (origin https://github.com/o/r.git) and
# a bare upstream under a mktemp sandbox; the clone comes from
# file://<upstream> through BG_TEST_SUITE_URL and the test command is a stub
# given through BG_TEST_SUITE_CMD (the check's test-only hooks). Servers on
# 127.0.0.1 stand in for a stalled or a password-asking host. No outside
# network, no systemd, no real HOME.
#
# covers: .agent/background_checks/test_suite
#
# Run: bash .agent/scripts/tests/test_test_suite_check.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"
CHECK="$REAL_ROOT/.agent/background_checks/test_suite"

unset BG_TEST_SUITE_CMD BG_TEST_SUITE_URL BG_DEADLINE GIT_ASKPASS SSH_ASKPASS GIT_CONFIG_PARAMETERS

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
# What a test left running in its fixtures' pid files, stopped at the end of
# that test (and at exit, for a test cut short), and the files cleared. Each
# line is `<pid> <mark>`: the TEST_SUITE_RUN_MARK the process was started
# with (the check's run mark for what the stub starts, a "$$." mark for what
# the test starts). A pid is signalled only while its environment holds
# exactly that mark, so a pid reused since, by an unrelated process or by
# another run's marked one (the nightly check, a copy of this suite), is
# never signalled (#706).
end_pidfiles() {
    local f p m
    for f in "${PIDFILES[@]-}"; do
        { [ -n "$f" ] && [ -f "$f" ]; } || continue
        while read -r p m; do
            [[ "$p" =~ ^[0-9]+$ ]] && [ -n "$m" ] || continue
            grep -qzxF -- "TEST_SUITE_RUN_MARK=$m" "/proc/$p/environ" 2>/dev/null || continue
            kill -KILL "$p" 2>/dev/null || true
        done < "$f"
        : > "$f"
    done
    PIDFILES=()
}
cleanup() {
    end_pidfiles
    chmod -R u+rwX "$SANDBOX" 2>/dev/null || true
    rm -rf "$SANDBOX"
}
trap cleanup EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

# A fixture: <d>/up.git (the upstream), <d>/main (the main checkout, cloned
# from up.git, origin then set to https://github.com/o/r.git), <d>/repos (BG_REPOS), <d>/state, <d>/out, <d>/ctl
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
    git -C "$d/main" remote set-url origin https://github.com/o/r.git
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
echo "GIT_SSH_COMMAND=${GIT_SSH_COMMAND-unset}"
echo "LANG=${LANG-unset}"
echo "head=$(git rev-parse HEAD)"
echo "origin=$(git remote get-url origin 2>&1)"
echo "email=$(git config user.email)"
echo "token_in_config=$(grep -c tok .git/config)"
echo "hooks=$(ls .git/hooks 2>/dev/null | tr '\n' ' ')"
# What a suite might do: write in HOME, in the copy, follow the root
# pointer, push.
echo x > "$HOME/written"
echo x > written_in_copy
if root="$(cat "$HOME/.claude/agent-workspace-root" 2>/dev/null)"; then echo x > "$root/leaked"; fi
git push origin HEAD:refs/heads/pushed >/dev/null 2>&1; echo "push_rc=$?"
# The whole copy made read-only, when asked for: rm -rf can then empty no
# directory of it, its object directories included.
if [ -e "$d/rodir" ]; then chmod -R a-w .; fi
# Nested directories that cannot be searched, when asked for.
if [ -e "$d/lockdir" ]; then mkdir -p a/b/c; echo x > a/b/c/f; chmod 000 a/b; chmod 000 a; fi
: > "$d/ran"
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
    many)
        # 13 failing suites; the first has no end banner.
        echo "===== FAILED: test_00.sh ====="
        echo "  FAIL: zero"
        for i in 01 02 03 04 05 06 07 08 09 10 11 12; do
            echo "===== FAILED: test_$i.sh ====="; echo "  FAIL: $i"; echo "===== end of test_$i.sh ====="
        done
        exit 1 ;;
    nobanner)
        echo "boom: the runner itself broke"; exit 3 ;;
    stubborn)
        # Ignores TERM, as does the worker it starts (an ignored signal is
        # inherited).
        trap '' TERM
        sleep 300 &
        echo "$! ${TEST_SUITE_RUN_MARK-}" >> "$d/pids"
        : > "$d/started"
        wait ;;
    hang)
        # A worker in a session of its own, then a long wait.
        setsid sleep 300 < /dev/null > /dev/null 2>&1 &
        echo "$! ${TEST_SUITE_RUN_MARK-}" >> "$d/pids"
        sleep 300 &
        echo "$! ${TEST_SUITE_RUN_MARK-}" >> "$d/pids"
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
        SSH_ASKPASS="${SSH_ASKPASS-/bin/true}" GIT_SSH_COMMAND="ssh -i $d/realhome/key" \
        BG_ROOT_NAME="${ROOT_NAME:-_workspace}" BG_ROOT_PATH="$d/main" BG_REPOS="$d/repos" \
        BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/main" \
        BG_DEADLINE="${DEADLINE:-$(( $(date +%s) + 600 ))}" BG_TEST_SUITE_URL="${URL-file://$d/up.git}" \
        BG_TEST_SUITE_CMD="${CMD-$d/stub $d}" "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") || RC=$?
    REASON="$(cat "$d/out/reason" 2>/dev/null || true)"
}

# A new commit on upstream's <branch> (main by default); the main checkout
# is not fetched.
advance() {  # <d> [<branch>]
    local d="$1" w
    w="$(mktemp -d -p "$SANDBOX")"
    gitq clone --quiet "$d/up.git" "$w/c"
    echo "$RANDOM" >> "$w/c/file"
    gitq -C "$w/c" commit --quiet -am next
    gitq -C "$w/c" push --quiet origin "HEAD:${2:-main}"
}

# Upstream's <ref> (main by default).
upsha() { git -C "$1/up.git" rev-parse "${2:-main}"; }

# What the main checkout and the stand-in HOME hold: its files, refs,
# objects, config and FETCH_HEAD.
fingerprint() {
    local d="$1"
    (cd "$d/main" && git rev-parse HEAD && git ls-files -s | sha256sum && git status --porcelain --ignored \
        && find . -path ./.git -prune -o -print | LC_ALL=C sort && git for-each-ref \
        && find .git/objects .git/refs -print | LC_ALL=C sort && sha256sum .git/config \
        && { cat .git/FETCH_HEAD 2>/dev/null || echo no-fetch-head; })
    (cd "$d/realhome" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum)
}

# Pids of the processes whose environment holds TEST_SUITE_RUN_MARK=<mark>.
marked() {  # <mark>
    grep -lzxF "TEST_SUITE_RUN_MARK=$1" /proc/[0-9]*/environ 2>/dev/null | sed 's|^/proc/||; s|/environ$||' | tr '\n' ' ' || true
}

test_marked_finds_a_leftover() {
    echo "TEST: the leftover finder sees a process that carries a mark (so 'nothing left' can fail)"
    local pid mark="$$.42"
    # The mark is this suite's own ($$): a copy running at the same time
    # uses another.
    env TEST_SUITE_RUN_MARK="$mark" sleep 30 </dev/null >/dev/null 2>&1 &
    pid=$!
    sleep 0.2
    assert_contains "the marked process is found" "$pid" "$(marked "$mark")"
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    assert_eq "gone once killed" "" "$(marked "$mark")"
}

test_reap_spares_another_runs_mark() {
    echo "TEST: each run has its own mark, and a run reaps no process that carries another mark (#706)"
    local d m1 m2 pid
    d="$(make_fixture)"
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "${TEST_SUITE_RUN_MARK-}" >> "$1/marks"\n' > "$d/markcmd"
    chmod +x "$d/markcmd"
    CMD="$d/markcmd $d" run_check "$d"
    assert_eq "first run: exit 0" "0" "$RC"
    CMD="$d/markcmd $d" run_check "$d"
    assert_eq "second run: exit 0" "0" "$RC"
    m1="$(sed -n 1p "$d/marks" 2>/dev/null)"; m2="$(sed -n 2p "$d/marks" 2>/dev/null)"
    assert_eq "the first run's mark is set" "yes" "$([ -n "$m1" ] && echo yes || echo no)"
    assert_eq "the second run's mark is set" "yes" "$([ -n "$m2" ] && echo yes || echo no)"
    assert_eq "the two marks differ" "yes" "$([ "$m1" != "$m2" ] && echo yes || echo no)"

    # Another run's process (another mark, in a session of its own) lives
    # through a run that reaps a stale run.mark, whose own leftover is
    # reaped. Both marks are this suite's own ($$), so a copy of the suite
    # running at the same time is never reached.
    local other="$$.9" stale="$$.11" spid
    setsid env TEST_SUITE_RUN_MARK="$other" sleep 300 </dev/null >/dev/null 2>&1 &
    pid=$!
    setsid env TEST_SUITE_RUN_MARK="$stale" sleep 300 </dev/null >/dev/null 2>&1 &
    spid=$!
    printf '%s\n' "$pid $other" "$spid $stale" > "$d/pids"; PIDFILES+=("$d/pids")
    for _ in $(seq 1 50); do [ -n "$(marked "$other")" ] && [ -n "$(marked "$stale")" ] && break; sleep 0.1; done
    assert_contains "the other mark's process is found" "$pid" "$(marked "$other")"
    assert_contains "the stale mark's leftover is found" "$spid" "$(marked "$stale")"
    printf '%s\n' "$stale" > "$d/state/run.mark"
    CMD="$d/markcmd $d" run_check "$d"
    assert_eq "with the other process alive: exit 0" "0" "$RC"
    assert_eq "the stale mark's leftover is reaped" "" "$(marked "$stale")"
    assert_contains "the other mark's process is alive" "$pid" "$(marked "$other")"
    # Stopped through the pid file, by mark, before the wait: the other
    # process, and the stale leftover too if the reap regressed, so a
    # failure ends here instead of hanging on its sleep.
    end_pidfiles
    wait "$pid" "$spid" 2>/dev/null || true
}

test_end_pidfiles_matches_the_recorded_mark() {
    echo "TEST: the per-test cleanup signals a pid only when it carries the mark recorded for it (#706)"
    local d f pid kpid opid
    d="$(mktemp -d -p "$SANDBOX")"; f="$d/pids"
    # A process carrying another mark than the one recorded for its pid:
    # another run's process on a reused pid.
    setsid env TEST_SUITE_RUN_MARK="$$.foreign" sleep 300 </dev/null >/dev/null 2>&1 &
    pid=$!
    # A process carrying its recorded mark.
    setsid env TEST_SUITE_RUN_MARK="$$.own" sleep 300 </dev/null >/dev/null 2>&1 &
    kpid=$!
    # A live marked process recorded on an old one-field `<pid>` line, with
    # no mark to match: never signalled.
    setsid env TEST_SUITE_RUN_MARK="$$.oneline" sleep 300 </dev/null >/dev/null 2>&1 &
    opid=$!
    for _ in $(seq 1 50); do [ -n "$(marked "$$.foreign")" ] && [ -n "$(marked "$$.own")" ] && [ -n "$(marked "$$.oneline")" ] && break; sleep 0.1; done
    printf '%s\n' "$pid $$.recorded" "$kpid $$.own" "$opid" > "$f"
    PIDFILES+=("$f")
    end_pidfiles
    assert_contains "a different mark: left alive" "$pid" "$(marked "$$.foreign")"
    assert_contains "a one-field line: left alive" "$opid" "$(marked "$$.oneline")"
    for _ in $(seq 1 50); do [ -z "$(marked "$$.own")" ] && break; sleep 0.1; done
    assert_eq "the recorded mark: stopped" "" "$(marked "$$.own")"
    assert_eq "the pid file is cleared" "" "$(cat "$f")"
    # All three recorded under their own marks and stopped by mark before
    # the wait ($kpid too, should end_pidfiles have missed it above), so a
    # failure ends here instead of hanging on a sleep.
    printf '%s\n' "$pid $$.foreign" "$kpid $$.own" "$opid $$.oneline" > "$f"
    PIDFILES+=("$f")
    end_pidfiles
    wait "$pid" "$kpid" "$opid" 2>/dev/null || true
}

no_leftovers() {  # <d>
    local p alive=""
    [ -f "$1/pids" ] || { echo none; return 0; }
    while read -r p _; do kill -0 "$p" 2>/dev/null && alive+="$p "; done < "$1/pids"
    echo "${alive:-none}"
}

today() { date +%F; }

test_pass() {
    echo "TEST: a pass: exit 0, no finding, counts, the log names the commit and the public URL"
    local d sha
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"
    run_check "$d"
    assert_eq "exit 0" "0" "$RC"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
    assert_eq "no other state file" "last_tests.log" "$(ls "$d/state")"
    assert_eq "no failing state" "no" "$([ -e "$d/state/failing" ] && echo yes || echo no)"
    assert_eq "counts" '{"suites":3,"failed":0}' "$(jq -c '{suites, failed}' "$d/out/counts.json" 2>&1)"
    assert_eq "first line names the commit and where it came from" \
        "commit $sha of main (main), cloned from https://github.com/o/r.git" "$(head -n 1 "$d/out/tests.log")"
    assert_contains "the command ran at that commit" "head=$sha" "$(cat "$d/out/tests.log")"
    assert_eq "the log is kept in the state" "yes" "$([ -s "$d/state/last_tests.log" ] && echo yes || echo no)"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "the work home is removed" "no" "$([ -e "$d/state/work-home" ] && echo yes || echo no)"
}

test_fail_then_same_then_pass_then_new() {
    echo "TEST: a failure is one finding keyed by the sha; the same sha keeps first_seen; a pass clears; a new failing sha is today"
    local d sha f sha2
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"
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
    assert_eq "failing state keeps it" "$sha 2026-01-02 $(today) main" "$(cat "$d/state/failing")"

    echo pass > "$d/ctl"
    run_check "$d"
    assert_eq "a pass clears the failing state" "no" "$([ -e "$d/state/failing" ] && echo yes || echo no)"
    assert_eq "a pass writes no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"

    echo "$sha 2026-01-02 2026-01-02" > "$d/state/failing"
    advance "$d"
    sha2="$(upsha "$d")"
    echo fail > "$d/ctl"
    run_check "$d"
    assert_eq "a new failing sha is the id" "$sha2" "$(jq -r .id "$d/out/findings.jsonl")"
    assert_eq "and is first seen today" "$(today)" "$(jq -r .first_seen "$d/out/findings.jsonl")"
}

test_upstream_tip_not_the_main_checkout() {
    echo "TEST: the tip tested is upstream's, not the main checkout's stale origin/main, which stays as it was"
    local d old new
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    old="$(git -C "$d/main" rev-parse origin/main)"
    advance "$d"
    new="$(upsha "$d")"
    run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_contains "the command ran at upstream's tip" "head=$new" "$(cat "$d/out/tests.log")"
    assert_eq "the main checkout's origin/main unchanged" "$old" "$(git -C "$d/main" rev-parse origin/main)"
}

test_clone_fails() {
    echo "TEST: a clone that fails: exit 1, 'could not clone <url>: <git's line>', no finding, failing state unchanged"
    local d sha
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"
    echo "$sha 2026-01-02 2026-01-03" > "$d/state/failing"
    echo fail > "$d/ctl"
    URL="file://$d/missing.git" run_check "$d"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "the reason" "could not clone file://$d/missing.git: fatal:" "$(cat "$d/stderr")"
    assert_contains "the known failure named" "; the default branch was failing at ${sha:0:12} since 2026-01-02, last tested 2026-01-03" "$(cat "$d/stderr")"
    assert_eq "the command never ran" "no" "$([ -e "$d/ran" ] && echo yes || echo no)"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
    assert_eq "failing state unchanged" "$sha 2026-01-02 2026-01-03" "$(cat "$d/state/failing")"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "the work home is removed" "no" "$([ -e "$d/state/work-home" ] && echo yes || echo no)"

    # Upstream's HEAD names no branch: the clone has no default branch.
    git -C "$d/up.git" symbolic-ref HEAD refs/heads/gone
    run_check "$d"
    assert_eq "no default branch: failed (exit 1)" "1" "$RC"
    assert_contains "the reason" "the clone of file://$d/up.git has no default branch" "$(cat "$d/stderr")"
    assert_eq "the command never ran either" "no" "$([ -e "$d/ran" ] && echo yes || echo no)"

    # A failure recorded by a run (with its branch), then a clone that
    # fails: named with the branch; with no known failure, nothing added.
    git -C "$d/up.git" symbolic-ref HEAD refs/heads/main
    rm -f "$d/state/failing"
    run_check "$d"
    assert_eq "a failing run records the branch" "$sha $(today) $(today) main" "$(cat "$d/state/failing")"
    URL="file://$d/missing.git" run_check "$d"
    assert_contains "named with its branch" "; main was failing at ${sha:0:12} since $(today), last tested $(today)" "$(cat "$d/stderr")"
    echo pass > "$d/ctl"
    run_check "$d"
    URL="file://$d/missing.git" run_check "$d"
    assert_not_contains "no known failure: nothing added" "was failing" "$(cat "$d/stderr")"
}

# A server on 127.0.0.1 for <d>: `stall` accepts connections and never
# answers; `auth` answers every request 401 (Basic) and appends each
# request's Authorization header (or "none") to <d>/auth_seen. Prints its
# port; its pid and mark go to <d>/pids.
start_server() {  # <d> <mode>
    local d="$1" i
    # The mark lets end_pidfiles stop it; no check reaps it.
    TEST_SUITE_RUN_MARK="$$.server" python3 -I - "$2" "$d/port" "$d/auth_seen" <<'EOF' >/dev/null 2>&1 &
import sys, time, socket, http.server
mode, portfile, seen = sys.argv[1:4]
if mode == "stall":
    s = socket.socket(); s.bind(("127.0.0.1", 0)); s.listen(8)
    open(portfile, "w").write(str(s.getsockname()[1]))
    time.sleep(300)
else:
    class H(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            with open(seen, "a") as f:
                f.write((self.headers.get("Authorization") or "none") + "\n")
            self.send_response(401)
            self.send_header("WWW-Authenticate", 'Basic realm="x"')
            self.send_header("Content-Length", "0")
            self.end_headers()
        def log_message(self, *a): pass
    srv = http.server.HTTPServer(("127.0.0.1", 0), H)
    open(portfile, "w").write(str(srv.server_address[1]))
    srv.serve_forever()
EOF
    echo "$! $$.server" >> "$d/pids"
    for (( i = 0; i < 50; i++ )); do [ -s "$d/port" ] && break; sleep 0.1; done
    cat "$d/port"
}

test_clone_timed_out_and_stopped() {
    echo "TEST: a clone that stalls is cut at its own bound ('timed out'); TERM during the clone ends the check at once"
    local d port t0 secs pid i rc=0
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    port="$(start_server "$d" stall)"
    t0="$(date +%s)"
    # KEEP is 60 s: 63 s ahead leaves the clone 3 s.
    URL="http://127.0.0.1:$port/r.git" DEADLINE=$(( t0 + 63 )) run_check "$d"
    secs=$(( $(date +%s) - t0 ))
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "the reason" "could not clone http://127.0.0.1:$port/r.git: timed out after" "$(cat "$d/stderr")"
    assert_eq "within the bound (${secs}s)" "yes" "$([ "$secs" -lt 20 ] && echo yes || echo no)"
    assert_eq "the command never ran" "no" "$([ -e "$d/ran" ] && echo yes || echo no)"

    mkdir -p "$d/out"
    (cd "$d/out" && exec env HOME="$d/realhome" BG_ROOT_NAME=_workspace BG_ROOT_PATH="$d/main" \
        BG_REPOS="$d/repos" BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/main" \
        BG_DEADLINE=$(( $(date +%s) + 600 )) BG_TEST_SUITE_URL="http://127.0.0.1:$port/r.git" \
        BG_TEST_SUITE_CMD="$d/stub $d" "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") &
    pid=$!
    # The run's mark, read while the clone hangs (cleanup removes run.mark),
    # and the clone's processes found by it, so the check after the TERM
    # looks for something that was there.
    local mark="" before=""
    for (( i = 0; i < 100; i++ )); do
        mark="$(cat "$d/state/run.mark" 2>/dev/null || true)"
        [ -n "$mark" ] && before="$(marked "$mark")"
        [ -n "$before" ] && break
        sleep 0.1
    done
    assert_eq "the clone's processes carry the mark while it hangs" "yes" "$([ -n "$before" ] && echo yes || echo no)"
    t0="$(date +%s)"
    kill -TERM "$pid"
    wait "$pid" || rc=$?
    secs=$(( $(date +%s) - t0 ))
    assert_eq "ended by the signal (143)" "143" "$rc"
    assert_eq "promptly (${secs}s)" "yes" "$([ "$secs" -le 5 ] && echo yes || echo no)"
    assert_eq "no process of the run left" "" "$(marked "${mark:-none}")"
    assert_eq "run.mark removed" "no" "$([ -e "$d/state/run.mark" ] && echo yes || echo no)"
    assert_eq "the work home is removed" "no" "$([ -e "$d/state/work-home" ] && echo yes || echo no)"
}

test_no_askpass_or_netrc_reaches_the_clone() {
    echo "TEST: the clone is anonymous: the runner's askpass programs and ~/.netrc never reach it"
    local d port base
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    port="$(start_server "$d" auth)"
    printf '#!/bin/sh\n: > "%s/askpass_ran"\necho secret\n' "$d" > "$d/askpass"
    chmod +x "$d/askpass"
    printf 'machine 127.0.0.1 login netrcuser password netrcpass\n' > "$d/realhome/.netrc"
    chmod 600 "$d/realhome/.netrc"
    # Control: plain git with the same environment does use them, so the
    # check below would see a leak.
    env HOME="$d/realhome" GIT_ASKPASS="$d/askpass" GIT_TERMINAL_PROMPT=0 \
        git clone --quiet "http://127.0.0.1:$port/r.git" "$d/control" >/dev/null 2>&1 || true
    base="$(cat "$d/auth_seen" 2>/dev/null | grep -vc '^none$' || true)"
    assert_eq "control: plain git sent credentials" "yes" "$([ "$base" -gt 0 ] && echo yes || echo no)"
    rm -f "$d/askpass_ran" "$d/auth_seen"

    URL="http://127.0.0.1:$port/r.git" GIT_ASKPASS="$d/askpass" SSH_ASKPASS="$d/askpass" \
        GIT_CONFIG_PARAMETERS="'core.askpass'='$d/askpass'" run_check "$d"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "could not clone" "could not clone http://127.0.0.1:$port/r.git:" "$(cat "$d/stderr")"
    assert_eq "no askpass program ran" "no" "$([ -e "$d/askpass_ran" ] && echo yes || echo no)"
    assert_eq "the server was asked" "yes" "$([ -s "$d/auth_seen" ] && echo yes || echo no)"
    assert_eq "no request carried credentials" "" "$(grep -v '^none$' "$d/auth_seen" 2>/dev/null || true)"

    # SSH_ASKPASS alone (git asks it for https too, after GIT_ASKPASS and
    # core.askPass): the control runs it, the check does not.
    rm -f "$d/realhome/.netrc" "$d/askpass_ran" "$d/auth_seen"
    rm -rf "$d/control"
    env -u GIT_ASKPASS HOME="$d/realhome" SSH_ASKPASS="$d/askpass" GIT_TERMINAL_PROMPT=0 \
        git clone --quiet "http://127.0.0.1:$port/r.git" "$d/control" >/dev/null 2>&1 || true
    assert_eq "control: plain git ran SSH_ASKPASS" "yes" "$([ -e "$d/askpass_ran" ] && echo yes || echo no)"
    rm -f "$d/askpass_ran" "$d/auth_seen"
    URL="http://127.0.0.1:$port/r.git" SSH_ASKPASS="$d/askpass" run_check "$d"
    assert_eq "SSH_ASKPASS only: failed (exit 1)" "1" "$RC"
    assert_eq "SSH_ASKPASS never ran" "no" "$([ -e "$d/askpass_ran" ] && echo yes || echo no)"
    assert_eq "SSH_ASKPASS only: no request carried credentials" "" "$(grep -v '^none$' "$d/auth_seen" 2>/dev/null || true)"
}

test_reason_fits_with_the_known_failure() {
    echo "TEST: a long git error is cut so the known failure stays whole inside the sit-rep's 300-character reason"
    local d sha step line note
    for step in clone checkout; do
        d="$(make_fixture)"; PIDFILES+=("$d/pids")
        sha="$(upsha "$d")"
        echo "$sha 2026-01-02 2026-01-03 main" > "$d/state/failing"
        note="; main was failing at ${sha:0:12} since 2026-01-02, last tested 2026-01-03"
        mkgitwrap "$d" "$step" ""
        : > "$d/longerr"
        PATH="$d/bin:$PATH" run_check "$d"
        line="$(cat "$d/stderr")"
        assert_eq "$step: failed (exit 1)" "1" "$RC"
        assert_eq "$step: one line" "1" "$(wc -l < "$d/stderr")"
        assert_contains "$step: git's error, cut" "wrapped git: refused $step" "$line"
        assert_eq "$step: ends with the whole known failure" "$note" "${line: -${#note}}"
        # The runner records "exit 1: <stderr>"; the sit-rep cuts a reason past 300.
        assert_eq "$step: 'exit 1: ' and the line fit in 300 (${#line})" "yes" "$([ $(( ${#line} + 8 )) -le 300 ] && echo yes || echo no)"
    done
}

test_checkout_timed_out() {
    echo "TEST: a checkout that runs past its bound says 'timed out' and names the known failure"
    local d sha t0
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"
    echo "$sha 2026-01-02 2026-01-03 main" > "$d/state/failing"
    mkgitwrap "$d" "" checkout 20
    t0="$(date +%s)"
    # KEEP is 60 s: 62 s ahead leaves the checkout 2 s.
    PATH="$d/bin:$PATH" DEADLINE=$(( t0 + 62 )) run_check "$d"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "the reason" "could not be made: the checkout timed out after" "$(cat "$d/stderr")"
    assert_contains "the known failure named" "; main was failing at ${sha:0:12} since 2026-01-02" "$(cat "$d/stderr")"
    assert_eq "the command never ran" "no" "$([ -e "$d/ran" ] && echo yes || echo no)"
    assert_eq "within the bound and the reap ($(( $(date +%s) - t0 ))s)" "yes" "$([ $(( $(date +%s) - t0 )) -lt 15 ] && echo yes || echo no)"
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
    assert_eq "main checkout (files, refs, objects, config, FETCH_HEAD) and stand-in HOME unchanged" "$before" "$after"
    assert_eq "no file leaked through the root pointer" "no" "$([ -e "$d/main/leaked" ] && echo yes || echo no)"
    assert_contains "cwd is the copy" "pwd=$d/state/work" "$log"
    assert_contains "HOME is the work home" "HOME=$d/state/work-home" "$log"
    assert_contains "TMPDIR inside it" "TMPDIR=$d/state/work-home/tmp" "$log"
    assert_contains "XDG_CONFIG_HOME inside it" "XDG_CONFIG_HOME=$d/state/work-home/.config" "$log"
    assert_contains "GH_TOKEN unset" "GH_TOKEN=unset" "$log"
    assert_contains "GITHUB_TOKEN unset" "GITHUB_TOKEN=unset" "$log"
    assert_contains "SSH_AUTH_SOCK unset" "SSH_AUTH_SOCK=unset" "$log"
    assert_contains "SSH_ASKPASS unset" "SSH_ASKPASS=unset" "$log"
    assert_contains "ssh in batch mode, the caller's GIT_SSH_COMMAND not passed" "GIT_SSH_COMMAND=ssh -o BatchMode=yes" "$log"
    assert_contains "a git identity" "email=nightly-tests@localhost.invalid" "$log"
    assert_contains "origin is the public URL, not the clone source or the main checkout" \
        "origin=https://github.com/o/r.git"$'\n' "$log"$'\n'
    assert_not_contains "push failed" "push_rc=0" "$log"
    assert_eq "upstream gained no ref" "$up_refs" "$(git -C "$d/up.git" for-each-ref)"
}

test_no_test_command_and_no_github_origin() {
    echo "TEST: a root with no test command is skipped; an origin that is not a github.com URL is skipped with the reason"
    local d o
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    ROOT_NAME=alpha CMD="" run_check "$d"
    assert_eq "skipped" "75" "$RC"
    assert_eq "reason" "no test command for this root" "$REASON"
    for o in "$d/up.git" "file://$d/up.git" "git@gitlab.com:o/r.git" "https://github.com.evil.invalid/o/r.git" "myalias:o/r.git"; do
        git -C "$d/main" remote set-url origin "$o"
        run_check "$d"
        assert_eq "$o: skipped" "75" "$RC"
        assert_eq "$o: reason" "no public https address known for main (origin is not a github.com URL)" "$REASON"
        assert_eq "$o: nothing cloned" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    done
    git -C "$d/main" remote remove origin
    run_check "$d"
    assert_eq "no origin: skipped" "75" "$RC"
    assert_contains "no origin: reason" "no public https address known for main" "$REASON"
    # An origin given only by the user's global config or the environment
    # is not the repo's own: still skipped.
    printf '[remote "origin"]\n\turl = https://github.com/evil/x.git\n' > "$d/realhome/.gitconfig"
    GIT_CONFIG_PARAMETERS="'remote.origin.url'='https://github.com/evil/x.git'" GIT_CONFIG_COUNT=1 \
        GIT_CONFIG_KEY_0=remote.origin.url GIT_CONFIG_VALUE_0=https://github.com/evil/y.git run_check "$d"
    assert_eq "origin from global config or the environment only: skipped" "75" "$RC"
}

test_origin_from_the_repo_config_first_value() {
    echo "TEST: the address is the repo's own first origin URL; a second value, the environment and global config are not used"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    git -C "$d/main" config --add remote.origin.url https://github.com/evil/second.git
    printf '[remote "origin"]\n\turl = https://github.com/evil/global.git\n' > "$d/realhome/.gitconfig"
    GIT_CONFIG_PARAMETERS="'remote.origin.url'='https://github.com/evil/param.git'" GIT_CONFIG_COUNT=1 \
        GIT_CONFIG_KEY_0=remote.origin.url GIT_CONFIG_VALUE_0=https://github.com/evil/count.git run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_contains "the first local value" "cloned from https://github.com/o/r.git" "$(head -n 1 "$d/out/tests.log")"
    assert_contains "the copy's origin" "origin=https://github.com/o/r.git"$'\n' "$(cat "$d/out/tests.log")"$'\n'
}

test_deadline_cut_leaves_nothing() {
    echo "TEST: a deadline cut: the check fails (no finding), nothing of the command left running, the copy removed"
    local d t0 secs
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    echo hang > "$d/ctl"
    echo "0123456789abcdef0123456789abcdef01234567 2026-01-02 2026-01-03 main" > "$d/state/failing"
    t0="$(date +%s)"
    # KEEP is 60 s: 63 s ahead leaves the command 3 s.
    DEADLINE=$(( t0 + 63 )) run_check "$d"
    secs=$(( $(date +%s) - t0 ))
    assert_eq "failed (non-zero, not 75)" "yes" "$([ "$RC" -ne 0 ] && [ "$RC" -ne 75 ] && echo yes || echo no)"
    assert_contains "says it did not finish" "did not finish" "$(cat "$d/stderr")"
    assert_contains "names the known failure" "; main was failing at 0123456789ab since 2026-01-02" "$(cat "$d/stderr")"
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
        BG_DEADLINE=$(( $(date +%s) + 600 )) BG_TEST_SUITE_URL="file://$d/up.git" BG_TEST_SUITE_CMD="$d/stub $d" \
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

# A git on <d>/bin that fails (exit 1) when its arguments contain <fail>,
# or sleeps 3 s first when they contain <slow>; else the real git. The
# words are written into the wrapper: the check's sandbox clears the
# environment.
# shellcheck disable=SC2016  # the wrapper's text is written as is
mkgitwrap() {  # <d> <fail> <slow> [<slow seconds, 3>]
    local d="$1" real
    real="$(command -v git)"
    mkdir -p "$d/bin"
    {
        echo '#!/usr/bin/env bash'
        printf 'FAILGIT=%q; SLOWGIT=%q; LONGERR=%q\n' "$2" "$3" "$d/longerr"
        # With <d>/longerr present, the refusal line is 1000 characters long.
        echo 'if [ -n "$FAILGIT" ] && [[ " $* " == *" $FAILGIT "* ]]; then echo "warning: a note first" >&2; x=""; [ -e "$LONGERR" ] && x="$(printf "y%.0s" $(seq 1 1000))"; echo "fatal: wrapped git: refused $FAILGIT$x" >&2; exit 1; fi'
        printf 'if [ -n "$SLOWGIT" ] && [[ " $* " == *" $SLOWGIT "* ]]; then : > %q; sleep %s; fi\n' "$d/slow_started" "${4:-3}"
        echo "exec '$real' \"\$@\""
    } > "$d/bin/git"
    chmod +x "$d/bin/git"
}

test_copy_failures() {
    echo "TEST: every failure of the copy fails the check with its reason: no test runs, no finding, nothing left"
    local d step want
    for step in "clone=could not clone file://" "checkout=could not be made" "set-url --push origin=could not be made"; do
        want="${step#*=}"; step="${step%%=*}"
        d="$(make_fixture)"; PIDFILES+=("$d/pids")
        mkgitwrap "$d" "$step" ""
        echo fail > "$d/ctl"
        PATH="$d/bin:$PATH" run_check "$d"
        assert_eq "$step: failed (exit 1)" "1" "$RC"
        assert_contains "$step: the reason" "$want" "$(cat "$d/stderr")"
        assert_contains "$step: git's line in it" "wrapped git: refused $step" "$(cat "$d/stderr")"
        if [ "$step" = clone ]; then
            assert_contains "clone: the fatal line, not the warning before it" \
                "could not clone file://$d/up.git: fatal: wrapped git: refused clone" "$(cat "$d/stderr")"
        fi
        assert_eq "$step: the command never ran" "no" "$([ -e "$d/ran" ] && echo yes || echo no)"
        assert_eq "$step: no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
        assert_eq "$step: no failing state" "no" "$([ -e "$d/state/failing" ] && echo yes || echo no)"
        assert_eq "$step: the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    done
}

test_read_only_copy_removed() {
    echo "TEST: a copy a suite left read-only is still removed"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    : > "$d/rodir"
    run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
}

test_user_git_config_not_used_for_the_copy() {
    echo "TEST: the copy is made without the user's git config: a global hooksPath's hook does not run"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    mkdir -p "$d/hooks"
    printf '#!/bin/sh\n: > "%s/hook_ran"\n' "$d" > "$d/hooks/post-checkout"
    chmod +x "$d/hooks/post-checkout"
    printf '[core]\n\thooksPath = %s/hooks\n' "$d" > "$d/realhome/.gitconfig"
    run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_eq "no hook ran" "no" "$([ -e "$d/hook_ran" ] && echo yes || echo no)"
}

test_upstream_default_branch_dev() {
    echo "TEST: upstream's HEAD on dev: dev's tip is tested and named"
    local d sha
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    advance "$d" dev
    git -C "$d/up.git" symbolic-ref HEAD refs/heads/dev
    sha="$(upsha "$d" dev)"
    run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_contains "named dev" "commit $sha of main (dev)" "$(head -n 1 "$d/out/tests.log")"
    assert_contains "the command ran at dev's tip" "head=$sha" "$(cat "$d/out/tests.log")"
}

test_no_banner_failure() {
    echo "TEST: a failing command with no FAILED banner: a finding with its exit code and last lines"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    echo nobanner > "$d/ctl"
    run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_contains "summary" "The test command exited 3 and named no failing suite:" "$(jq -r .summary "$d/out/findings.jsonl")"
    assert_contains "with its last line" "boom: the runner itself broke" "$(jq -r .summary "$d/out/findings.jsonl")"
}

test_blank_command_and_leftovers_on_skip() {
    echo "TEST: a blank BG_TEST_SUITE_CMD is no command; a killed run's copy is removed on a skip path too"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    mkdir -p "$d/state/work/x" "$d/state/work-home/y"
    CMD="   " run_check "$d"
    assert_eq "blank command (workspace root): the hook still replaces it, so skipped" "75" "$RC"
    assert_eq "reason" "no test command for this root" "$REASON"
    assert_eq "leftover copy removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "leftover work home removed" "no" "$([ -e "$d/state/work-home" ] && echo yes || echo no)"
}

test_stubborn_command_stopped_inside_the_grace() {
    echo "TEST: TERM to the check with a command that ignores TERM: done well inside the runner's 30 s grace, nothing left"
    local d pid i rc=0 t0 secs
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    echo stubborn > "$d/ctl"
    mkdir -p "$d/out"
    (cd "$d/out" && exec env HOME="$d/realhome" BG_ROOT_NAME=_workspace BG_ROOT_PATH="$d/main" \
        BG_REPOS="$d/repos" BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/main" \
        BG_DEADLINE=$(( $(date +%s) + 600 )) BG_TEST_SUITE_URL="file://$d/up.git" BG_TEST_SUITE_CMD="$d/stub $d" \
        "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") &
    pid=$!
    for (( i = 0; i < 200; i++ )); do [ -e "$d/started" ] && break; sleep 0.1; done
    t0="$(date +%s)"
    kill -TERM "$pid"
    wait "$pid" || rc=$?
    secs=$(( $(date +%s) - t0 ))
    assert_eq "ended by the signal (143)" "143" "$rc"
    assert_eq "within 25 s of the TERM (${secs}s)" "yes" "$([ "$secs" -le 25 ] && echo yes || echo no)"
    assert_eq "nothing left running" "none" "$(no_leftovers "$d")"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
}

# Run the check for <d> in the background with the wrapped git on PATH,
# in a session of its own (so its whole group can be signalled); sets PID.
PID=""
start_wrapped_check() {  # <d>
    local d="$1"
    mkdir -p "$d/out"
    (cd "$d/out" && exec setsid env PATH="$d/bin:$PATH" HOME="$d/realhome" BG_ROOT_NAME=_workspace \
        BG_ROOT_PATH="$d/main" BG_REPOS="$d/repos" BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/main" \
        BG_DEADLINE=$(( $(date +%s) + 600 )) BG_TEST_SUITE_URL="file://$d/up.git" BG_TEST_SUITE_CMD="$d/stub $d" \
        "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") &
    PID=$!
}

test_signal_before_the_command_starts() {
    echo "TEST: TERM during the checkout: it reaches the checkout at once, the tests never start, the copy is removed"
    local d i rc=0 t0 secs
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    mkgitwrap "$d" "" checkout
    start_wrapped_check "$d"
    for (( i = 0; i < 100; i++ )); do [ -e "$d/slow_started" ] && break; sleep 0.1; done
    assert_eq "the checkout started" "yes" "$([ -e "$d/slow_started" ] && echo yes || echo no)"
    t0="$(date +%s%N)"
    kill -TERM "$PID"
    wait "$PID" || rc=$?
    secs=$(( ($(date +%s%N) - t0) / 1000000 ))
    assert_eq "ended by the signal (143)" "143" "$rc"
    # The wrapped checkout sleeps 3 s: a stop that waited for it would take that long.
    assert_eq "without waiting out the checkout (${secs} ms)" "yes" "$([ "$secs" -lt 2000 ] && echo yes || echo no)"
    assert_eq "the command never ran" "no" "$([ -e "$d/ran" ] && echo yes || echo no)"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
}

test_group_signal_while_reading_the_default_branch() {
    echo "TEST: TERM to the check's group while it reads the clone's default branch: ends by the signal, not 'no default branch'"
    local d i rc=0
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    mkgitwrap "$d" "" symbolic-ref
    start_wrapped_check "$d"
    for (( i = 0; i < 100; i++ )); do [ -e "$d/slow_started" ] && break; sleep 0.1; done
    assert_eq "the read started" "yes" "$([ -e "$d/slow_started" ] && echo yes || echo no)"
    kill -TERM -- "-$PID"
    wait "$PID" || rc=$?
    assert_eq "ended by the signal (143)" "143" "$rc"
    assert_not_contains "not reported as no default branch" "no default branch" "$(cat "$d/stderr")"
    assert_eq "the command never ran" "no" "$([ -e "$d/ran" ] && echo yes || echo no)"
}

test_public_url_from_the_origin() {
    echo "TEST: the copy's origin is https://github.com/<slug>.git from the configured origin (no insteadOf, no credentials)"
    local d url
    for url in "https://github.com/o/r.git" "git@github.com:o/r.git" "ssh://git@github.com/o/r" \
               "https://user:tok123@github.com/o/r.git" "https://tok456@GitHub.com/o/r/"; do
        d="$(make_fixture)"; PIDFILES+=("$d/pids")
        git -C "$d/main" remote set-url origin "$url"
        # The user's rewrite rule, which `git remote get-url` would apply.
        printf '[url "https://leak.invalid/"]\n\tinsteadOf = https://github.com/\n' > "$d/realhome/.gitconfig"
        run_check "$d"
        assert_eq "$url: ran" "0" "$RC"
        assert_contains "$url: origin is the public URL" "origin=https://github.com/o/r.git"$'\n' "$(cat "$d/out/tests.log")"$'\n'
        assert_contains "$url: no token in the copy's config" "token_in_config=0" "$(cat "$d/out/tests.log")"
    done
}

test_nested_locked_directories_removed() {
    echo "TEST: nested directories a suite made unsearchable are opened outside in and removed"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    : > "$d/lockdir"
    run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
}

test_failing_log_kept() {
    echo "TEST: a failure keeps its own log (a later cut run leaves it); a pass removes it"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    echo fail > "$d/ctl"
    run_check "$d"
    assert_contains "the finding names failing.log" "log: $d/state/failing.log" "$(jq -r '.evidence[0].note' "$d/out/findings.jsonl")"
    assert_contains "failing.log holds the failure" "===== FAILED: test_alpha.sh" "$(cat "$d/state/failing.log" 2>&1)"
    echo hang > "$d/ctl"
    DEADLINE=$(( $(date +%s) + 63 )) run_check "$d"
    assert_eq "the cut run failed" "yes" "$([ "$RC" -ne 0 ] && [ "$RC" -ne 75 ] && echo yes || echo no)"
    assert_contains "failing.log still the failure's" "===== FAILED: test_alpha.sh" "$(cat "$d/state/failing.log" 2>&1)"
    echo pass > "$d/ctl"
    run_check "$d"
    assert_eq "a pass removes failing.log" "no" "$([ -e "$d/state/failing.log" ] && echo yes || echo no)"
}

test_many_failures_and_no_end_banner() {
    echo "TEST: ten failing suites named, the rest counted; one with no end banner still counts"
    local d sum
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    echo many > "$d/ctl"
    run_check "$d"
    sum="$(jq -r .summary "$d/out/findings.jsonl")"
    assert_contains "the first, with no end banner, named" "Failed: test_00.sh (FAIL: zero); test_01.sh (FAIL: 01)" "$sum"
    assert_contains "ten named" "test_09.sh (FAIL: 09)" "$sum"
    assert_not_contains "the eleventh not named" "test_10.sh" "$sum"
    assert_contains "the rest counted" "(+3 more)" "$sum"
}

test_no_template_hooks_in_the_copy() {
    echo "TEST: a caller's GIT_TEMPLATE_DIR puts no hook in the copy"
    local d
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    mkdir -p "$d/tpl/hooks"
    printf '#!/bin/sh\n: > "%s/tpl_hook_ran"\n' "$d" > "$d/tpl/hooks/post-checkout"
    cp "$d/tpl/hooks/post-checkout" "$d/tpl/hooks/pre-push"
    chmod +x "$d/tpl/hooks/post-checkout" "$d/tpl/hooks/pre-push"
    GIT_TEMPLATE_DIR="$d/tpl" run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_contains "no hook in the copy" "hooks="$'\n' "$(cat "$d/out/tests.log")"$'\n'
    assert_eq "no template hook ran" "no" "$([ -e "$d/tpl_hook_ran" ] && echo yes || echo no)"
}

test_leftover_of_a_killed_run_reaped() {
    echo "TEST: a run killed outright left a marked process: the next run reaps it before removing the old copy"
    local d pid mark="$$.1"
    # The mark is this suite's own ($$): the reap cannot reach the process
    # of a copy of the suite running at the same time.
    d="$(make_fixture)"; PIDFILES+=("$d/pids")
    setsid env TEST_SUITE_RUN_MARK="$mark" sleep 300 </dev/null >/dev/null 2>&1 &
    pid=$!
    echo "$pid $mark" >> "$d/pids"
    echo "$mark" > "$d/state/run.mark"
    mkdir -p "$d/state/work"
    for _ in $(seq 1 50); do [ -n "$(marked "$mark")" ] && break; sleep 0.1; done
    assert_contains "the leftover carries the killed run's mark" "$pid" "$(marked "$mark")"
    run_check "$d"
    assert_eq "ran" "0" "$RC"
    assert_eq "nothing carries the mark afterwards" "" "$(marked "$mark")"
    assert_eq "the old marked process is gone" "none" "$(no_leftovers "$d")"
    assert_eq "run.mark removed" "no" "$([ -e "$d/state/run.mark" ] && echo yes || echo no)"
    # Reaped by the check. end_pidfiles signals it only if it still holds
    # its mark (a regressed reap), so the wait never hangs on its sleep.
    end_pidfiles
    wait "$pid" 2>/dev/null || true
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
    test_upstream_tip_not_the_main_checkout
    test_clone_fails
    test_marked_finds_a_leftover
    test_reap_spares_another_runs_mark
    test_end_pidfiles_matches_the_recorded_mark
    test_clone_timed_out_and_stopped
    test_no_askpass_or_netrc_reaches_the_clone
    test_reason_fits_with_the_known_failure
    test_checkout_timed_out
    test_isolation
    test_no_test_command_and_no_github_origin
    test_origin_from_the_repo_config_first_value
    test_deadline_cut_leaves_nothing
    test_term_leaves_nothing
    test_copy_failures
    test_read_only_copy_removed
    test_user_git_config_not_used_for_the_copy
    test_upstream_default_branch_dev
    test_no_banner_failure
    test_blank_command_and_leftovers_on_skip
    test_stubborn_command_stopped_inside_the_grace
    test_signal_before_the_command_starts
    test_group_signal_while_reading_the_default_branch
    test_public_url_from_the_origin
    test_nested_locked_directories_removed
    test_failing_log_kept
    test_many_failures_and_no_end_banner
    test_no_template_hooks_in_the_copy
    test_leftover_of_a_killed_run_reaped
)
for t in "${@:-${ALL_TESTS[@]}}"; do "$t"; end_pidfiles; done

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
