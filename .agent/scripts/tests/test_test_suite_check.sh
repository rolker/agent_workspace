#!/usr/bin/env bash
# Tests for the nightly test-suite check, .agent/background_checks/test_suite
# (issues #693, #700, #694): pass and fail, the finding and its first_seen kept
# across nights, a pass clearing a failure, the public address (from the
# origin's github.com slug; none: skipped), the clone (upstream's default
# branch tip, not the main checkout's; anonymous, no askpass or .netrc
# reaching it; a failed or timed-out clone fails the check), the copy
# (origin the public URL, unpushable, removed afterwards), the isolation of
# the command (a stand-in real HOME and the fixture main checkout come out
# unchanged; tokens and the ssh agent unset), and nothing left running after
# a deadline cut or a TERM to the check. A project root (#694): its
# test_suite_* settings, the arguments and environment its command gets,
# each exit code's outcome, summary.json (good, missing, malformed, another
# schema), the key that follows member repos' commits, and a TERM mid-run
# with a detached process the run's mark cannot reach.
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
echo "REPOS_MANIFEST_TEST_PYTHON=${REPOS_MANIFEST_TEST_PYTHON-unset}"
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

# Run the check for fixture <d>; extra environment through the caller
# (ROOT_NAME, WS the workspace, CMD the hook, URL, DEADLINE, UNSET_XRD=1 to
# drop XDG_RUNTIME_DIR). Sets RC and REASON.
RC=0; REASON=""
run_check() {
    local d="$1"
    rm -rf "$d/out"; mkdir -p "$d/out"
    RC=0
    local -a xenv=()
    [ -z "${XPATH:-}" ] || xenv=(PATH="$XPATH:$PATH")
    (cd "$d/out" && env ${UNSET_XRD:+-u XDG_RUNTIME_DIR} "${xenv[@]}" HOME="$d/realhome" GH_TOKEN=tok GITHUB_TOKEN=tok SSH_AUTH_SOCK="$d/agent.sock" \
        SSH_ASKPASS="${SSH_ASKPASS-/bin/true}" GIT_SSH_COMMAND="ssh -i $d/realhome/key" \
        BG_ROOT_NAME="${ROOT_NAME:-_workspace}" BG_ROOT_PATH="$d/main" BG_REPOS="$d/repos" \
        BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="${WS:-$d/main}" \
        BG_DEADLINE="${DEADLINE:-$(( $(date +%s) + 600 ))}" BG_TEST_SUITE_URL="${URL-file://$d/up.git}" \
        BG_TEST_SUITE_CMD="${CMD-$d/stub $d}" "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") || RC=$?
    REASON="$(cat "$d/out/reason" 2>/dev/null || true)"
}

# A frozen clock for the check: <d>/bin/date prints <d>/clock for `date
# +%s` (else the real date), and <d>/bin/git adds <bump> seconds to it on a
# clone, so the time a clone takes is exact. Use with XPATH="<d>/bin".
clock_stubs() {  # <d> <epoch> <bump>
    local d="$1" realdate realgit
    realdate="$(command -v date)"; realgit="$(command -v git)"
    mkdir -p "$d/bin"
    echo "$2" > "$d/clock"
    cat > "$d/bin/date" <<EOF
#!/usr/bin/env bash
if [ "\$#" -eq 1 ] && [ "\$1" = +%s ]; then cat "$d/clock"; else exec "$realdate" "\$@"; fi
EOF
    cat > "$d/bin/git" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do
    if [ "\$a" = clone ]; then echo \$(( \$(cat "$d/clock") + $3 )) > "$d/clock"; break; fi
done
exec "$realgit" "\$@"
EOF
    chmod +x "$d/bin/date" "$d/bin/git"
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
    assert_contains "the manifest tool's suites get the main checkout's venv Python (issue 675)" \
        "REPOS_MANIFEST_TEST_PYTHON=$d/main/.venv/bin/python3" "$log"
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

# ---- A project root (issue #694) ----

# A project fixture: make_fixture's, plus <d>/ws (a workspace whose
# .agent/projects.d/proj holds the settings), and upstream given
# tools/nightly.sh (the project's script, committed executable) and
# tools/out.sh (a link out of the copy). The script records its arguments
# (<d>/seen_args), its environment (<d>/seen_env), copies <d>/psum to its
# --out as summary.json when present, and acts on <d>/pmode: exit
# <d>/prc (default), `silent` (that exit, printing nothing), `nul` (that exit after a line with a NUL byte), `own124` (exit 124 at once), `hang` (ignores its
# deadline), `detach` (a detached process without the run's mark, removed
# on TERM), `stubborn` (ignores TERM). Prints <d>.
make_project_fixture() {
    local d w
    d="$(make_fixture)"
    mkdir -p "$d/ws/.agent/projects.d"
    w="$(mktemp -d -p "$SANDBOX")"
    gitq clone --quiet "$d/up.git" "$w/c"
    mkdir -p "$w/c/tools"
    cat > "$w/c/tools/nightly.sh" <<'EOF'
#!/usr/bin/env bash
d="$1"; shift
printf '%s\n' "$*" > "$d/seen_args"
out=""; dl=""
while [ $# -gt 0 ]; do
    case "$1" in --out) out="$2"; shift 2 ;; --deadline) dl="$2"; shift 2 ;; *) shift ;; esac
done
env | LC_ALL=C sort > "$d/seen_env"
[ "$(cat "$d/pmode" 2>/dev/null)" = silent ] && exit "$(cat "$d/prc" 2>/dev/null || echo 0)"
[ "$(cat "$d/pmode" 2>/dev/null)" = nul ] && { printf 'the cache is locked\0 by another run\n'; exit "$(cat "$d/prc" 2>/dev/null || echo 0)"; }
echo "head=$(git rev-parse HEAD)"
echo "origin=$(git remote get-url origin 2>&1)"
[ -e "$d/psum" ] && cp "$d/psum" "$out/summary.json"
case "$(cat "$d/pmode" 2>/dev/null)" in
    own124) echo "deadline $dl reached"; exit 124 ;;
    hang) : > "$d/started"; sleep 300 & echo "$! ${TEST_SUITE_RUN_MARK-}" >> "$d/pids"; wait; exit 0 ;;
    detach)
        env -u TEST_SUITE_RUN_MARK setsid sleep 300 </dev/null >/dev/null 2>&1 &
        kid=$!
        echo "$kid" >> "$d/pids"; echo "$kid" > "$d/detached"
        trap 'kill -TERM "$kid"; : > "$d/cleaned"; exit 143' TERM
        : > "$d/started"
        while :; do sleep 0.2; done ;;
    stubborn) trap '' TERM; sleep 300 & echo "$! ${TEST_SUITE_RUN_MARK-}" >> "$d/pids"; : > "$d/started"; wait; exit 0 ;;
esac
echo "the last line of the log"
exit "$(cat "$d/prc" 2>/dev/null || echo 0)"
EOF
    chmod +x "$w/c/tools/nightly.sh"
    ln -s /bin/true "$w/c/tools/out.sh"
    gitq -C "$w/c" add -A
    gitq -C "$w/c" commit --quiet -m nightly
    gitq -C "$w/c" push --quiet origin HEAD:main
    psettings "$d" "test_suite_command=tools/nightly.sh $d"
    echo "$d"
}

# Write the project's settings file (each argument one key=value line).
psettings() {  # <d> <key=value>...
    local d="$1"; shift
    printf '%s\n' "$@" > "$d/ws/.agent/projects.d/proj"
}

# A summary.json for <d>: <rolling result> <jazzy result> [<member commit>],
# a reason line, failed names and a non-gating tier that failed.
psum() {  # <d> <rolling> <jazzy> [<commit>] [<schema>]
    jq -n --arg r "$2" --arg j "$3" --arg c "${4:-aaaa}" --argjson s "${5:-1}" '
        {schema: $s, reason: "lock held by another run\nsecond line",
         distros: [
            {name: "rolling", result: $r, failed: ["pkg_a.test_one", "pkg_b"],
             repos: [{name: "pkg_a", commit: $c}, {name: "pkg_b", commit: "bbbb"}],
             tiers: [{name: "unit", gating: true, result: $r}, {name: "sim", gating: false, result: "fail"}]},
            {name: "jazzy", result: $j, repos: [{name: "pkg_a", commit: "cccc"}]}]}' > "$1/psum"
}

# run_check for the project root of <d>: the settings' command (no hook).
prun() {  # <d>
    ROOT_NAME=proj CMD="" WS="$1/ws" run_check "$1"
}

test_project_settings() {
    echo "TEST: a project: the command from test_suite_command, unset skips; the repo and branch from their settings; describe's timeout and grace"
    local d sha out
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    psettings "$d" "test_suite_repo=owner/example"
    prun "$d"
    assert_eq "no test_suite_command: skipped" "75" "$RC"
    assert_eq "reason" "no test command for this root" "$REASON"

    psettings "$d" "test_suite_command=tools/nightly.sh $d"
    sha="$(upsha "$d")"
    prun "$d"
    assert_eq "ran" "0" "$RC"
    assert_eq "the root's own repo by default" "commit $sha of main (main), cloned from https://github.com/o/r.git" \
        "$(head -n 1 "$d/out/tests.log")"
    assert_contains "the script ran at the remote HEAD's tip" "head=$sha" "$(cat "$d/out/tests.log")"

    advance "$d" rolling
    sha="$(upsha "$d" rolling)"
    psettings "$d" "test_suite_command=tools/nightly.sh $d" test_suite_repo=owner/example test_suite_branch=rolling
    prun "$d"
    assert_eq "repo and branch: ran" "0" "$RC"
    assert_eq "named owner/example on rolling" "commit $sha of owner/example (rolling), cloned from https://github.com/owner/example.git" \
        "$(head -n 1 "$d/out/tests.log")"
    assert_contains "the script ran at rolling's tip" "head=$sha" "$(cat "$d/out/tests.log")"
    assert_contains "the copy's origin is the repo's public URL" "origin=https://github.com/owner/example.git" "$(cat "$d/out/tests.log")"

    psettings "$d" "test_suite_command=tools/nightly.sh $d" test_suite_branch=gone
    prun "$d"
    assert_eq "a missing branch: failed" "1" "$RC"
    assert_contains "says so" "has no branch gone" "$(cat "$d/stderr")"

    out="$(cd "$SANDBOX" && env BG_ROOT_NAME=proj BG_WORKSPACE="$d/ws" "$CHECK" describe)"
    assert_contains "describe: the default project timeout" "timeout: 3600" "$out"
    assert_contains "describe: the default grace 10 + 20" "grace: 30" "$out"
    psettings "$d" "test_suite_command=tools/nightly.sh $d" test_suite_timeout=5400 test_suite_grace=70
    out="$(cd "$SANDBOX" && env BG_ROOT_NAME=proj BG_WORKSPACE="$d/ws" "$CHECK" describe)"
    assert_contains "describe: the root's timeout" "timeout: 5400" "$out"
    assert_contains "describe: its grace 70 + 20" "grace: 90" "$out"

    psettings "$d" "test_suite_command=tools/out.sh"
    prun "$d"
    assert_eq "a first word that links out of the copy: failed" "1" "$RC"
    assert_contains "says so" "the test command tools/out.sh is not an executable file inside main" "$(cat "$d/stderr")"
    psettings "$d" "test_suite_command=tools/missing.sh"
    prun "$d"
    assert_eq "a missing script: failed" "1" "$RC"
    assert_contains "says so" "the test command tools/missing.sh is not an executable file" "$(cat "$d/stderr")"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
}

test_project_arguments_and_environment() {
    echo "TEST: a project command gets --out, --deadline (the cut less g) and --jobs 4, and the clean environment plus XDG_RUNTIME_DIR alone"
    local d t0 dl want names
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    psettings "$d" "test_suite_command=tools/nightly.sh $d" test_suite_grace=5
    t0="$(date +%s)"
    mkdir -p "$d/rt"
    XDG_RUNTIME_DIR="$d/rt" DBUS_SESSION_BUS_ADDRESS="unix:path=$d/rt/bus" DEADLINE=$(( t0 + 600 )) prun "$d"
    assert_eq "ran" "0" "$RC"
    assert_contains "--out is the run directory, outside the copy" "--out $d/out/run --deadline " "$(cat "$d/seen_args")"
    assert_contains "--jobs 4" "--jobs 4" "$(cat "$d/seen_args")"
    dl="$(sed -n 's/.*--deadline \([0-9]*\).*/\1/p' "$d/seen_args")"
    # KEEP = g + 50 = 55, then g = 5 more: the cut less 60.
    want=$(( t0 + 600 - 60 ))
    assert_eq "--deadline is the cut less KEEP and g ($dl vs $want)" "yes" \
        "$([ -n "$dl" ] && [ "$dl" -ge $(( want - 2 )) ] && [ "$dl" -le $(( want + 2 )) ] && echo yes || echo no)"
    assert_contains "XDG_RUNTIME_DIR passed" "XDG_RUNTIME_DIR=$d/rt" "$(cat "$d/seen_env")"
    assert_not_contains "no DBUS_SESSION_BUS_ADDRESS" "DBUS_SESSION_BUS_ADDRESS" "$(cat "$d/seen_env")"
    assert_not_contains "no GH_TOKEN" "GH_TOKEN" "$(cat "$d/seen_env")"
    assert_not_contains "no SSH_AUTH_SOCK" "SSH_AUTH_SOCK" "$(cat "$d/seen_env")"
    names="$(sed 's/=.*//' "$d/seen_env" | grep -vxE 'PWD|OLDPWD|SHLVL|_' | tr '\n' ' ')"
    assert_eq "nothing else" "GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM GIT_SSH_COMMAND GIT_TERMINAL_PROMPT HOME LANG PATH TEST_SUITE_RUN_MARK TMPDIR XDG_CACHE_HOME XDG_CONFIG_HOME XDG_RUNTIME_DIR XDG_STATE_HOME " "$names"
    UNSET_XRD=1 prun "$d"
    assert_eq "without it: ran" "0" "$RC"
    assert_not_contains "XDG_RUNTIME_DIR absent when the runner has none" "XDG_RUNTIME_DIR" "$(cat "$d/seen_env")"
    assert_eq "a pass: ran, no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
}

test_project_exit_codes() {
    echo "TEST: a project's exit codes: 0 pass, 1 and 3 tests failed, 2 setup or build failed (first_seen kept), 4 failed with its reason, 124 its deadline, others failed"
    local d sha f key
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"

    psum "$d" fail pass
    echo 1 > "$d/prc"
    prun "$d"
    f="$(cat "$d/out/findings.jsonl")"
    assert_eq "1: ran" "0" "$RC"
    assert_eq "1: tests failed" "tests failed" "$(jq -r .verdict <<< "$f")"
    assert_eq "1: title" "Nightly tests on main failed at ${sha:0:12}" "$(jq -r .title <<< "$f")"
    assert_eq "1: summary per distro, non-gating tier named" \
        "rolling fail: pkg_a.test_one, pkg_b; non-gating sim fail; jazzy pass" "$(jq -r .summary <<< "$f")"
    key="$(jq -r .id <<< "$f")"
    assert_eq "1: the key is the sha and the members' hash" "yes" "$([[ "$key" =~ ^$sha-[0-9a-f]{12}$ ]] && echo yes || echo no)"
    assert_eq "1: evidence names the commit" "$sha" "$(jq -r '.evidence[0].ref' <<< "$f")"
    assert_contains "1: evidence names the kept summary" "summary: $d/state/failing.summary.json" "$(jq -r '.evidence[0].note' <<< "$f")"
    assert_eq "1: counts" '{"distros":2,"distros_failed":1,"failed":2}' "$(jq -c '{distros, distros_failed, failed}' "$d/out/counts.json")"
    assert_eq "1: last_summary.json kept" "yes" "$([ -s "$d/state/last_summary.json" ] && echo yes || echo no)"
    assert_eq "1: failing.summary.json kept" "yes" "$([ -s "$d/state/failing.summary.json" ] && echo yes || echo no)"

    echo 3 > "$d/prc"; psum "$d" flaky pass
    prun "$d"
    assert_eq "3: tests failed" "tests failed" "$(jq -r .verdict "$d/out/findings.jsonl")"
    assert_contains "3: says flaky only" "Flaky only. rolling flaky" "$(jq -r .summary "$d/out/findings.jsonl")"

    echo 2 > "$d/prc"; psum "$d" error pass
    echo "$key 2026-01-02 2026-01-03 main" > "$d/state/failing"
    prun "$d"
    f="$(cat "$d/out/findings.jsonl")"
    assert_eq "2: a finding" "setup or build failed" "$(jq -r .verdict <<< "$f")"
    assert_eq "2: its title" "Nightly tests on main: setup or build failed at ${sha:0:12}" "$(jq -r .title <<< "$f")"
    assert_contains "2: its summary" "Setup or build failed. rolling error" "$(jq -r .summary <<< "$f")"
    assert_eq "2: the same key keeps first_seen" "2026-01-02" "$(jq -r .first_seen <<< "$f")"
    prun "$d"
    assert_eq "2: a second night keeps it" "2026-01-02" "$(jq -r .first_seen "$d/out/findings.jsonl")"

    psum "$d" fail pass dddd
    echo 1 > "$d/prc"
    prun "$d"
    assert_eq "a member repo's new commit is a new key" "no" "$([ "$(jq -r .id "$d/out/findings.jsonl")" = "$key" ] && echo yes || echo no)"
    assert_eq "and a new first_seen" "$(today)" "$(jq -r .first_seen "$d/out/findings.jsonl")"
    key="$(jq -r .id "$d/out/findings.jsonl")"

    echo 4 > "$d/prc"; psum "$d" fail error
    prun "$d"
    assert_eq "4: failed" "1" "$RC"
    assert_eq "4: one line" "1" "$(wc -l < "$d/stderr")"
    assert_contains "4: summary.json's reason, its first line, and each distro" \
        "the test command could not run (exit 4); distros: rolling fail, jazzy error; lock held by another run" "$(cat "$d/stderr")"
    assert_not_contains "4: not the reason's second line" "second line" "$(cat "$d/stderr")"
    assert_contains "4: the known failure named" "; main was failing at ${sha:0:12} since $(today)" "$(cat "$d/stderr")"
    assert_eq "4: no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
    assert_eq "4: failing unchanged" "$key" "$(cut -d' ' -f1 "$d/state/failing")"
    rm -f "$d/psum"
    prun "$d"
    assert_contains "4 with no summary.json: the log's last line" \
        "the test command could not run (exit 4); the last line of the log" "$(cat "$d/stderr")"
    jq -n '{schema: 1, distros: [{name: "rolling", result: "error"}]}' > "$d/psum"
    prun "$d"
    assert_contains "4 with a summary.json and no reason: the log's last line" \
        "the test command could not run (exit 4); distros: rolling error; the last line of the log" "$(cat "$d/stderr")"
    assert_not_contains "4 with no reason: never null" "null" "$(cat "$d/stderr")"
    rm -f "$d/psum"

    echo own124 > "$d/pmode"; psum "$d" deadline fail
    prun "$d"
    assert_eq "124: failed" "1" "$RC"
    assert_contains "124: its own deadline, each distro" "the test command stopped at its deadline (" "$(cat "$d/stderr")"
    assert_contains "124: a distro's failure is not hidden" "distros: rolling deadline, jazzy fail" "$(cat "$d/stderr")"
    assert_eq "124: no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
    : > "$d/pmode"

    echo 7 > "$d/prc"
    prun "$d"
    assert_eq "7: failed" "1" "$RC"
    assert_contains "7: exit named" "the test command exited 7; distros: rolling deadline, jazzy fail" "$(cat "$d/stderr")"
    echo 143 > "$d/prc"
    prun "$d"
    assert_contains "143 with no stop: an exit like another" "the test command exited 143" "$(cat "$d/stderr")"

    echo 0 > "$d/prc"; psum "$d" pass pass
    prun "$d"
    assert_eq "0: ran" "0" "$RC"
    assert_eq "0: no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
    assert_eq "0: the known failure cleared" "no" "$([ -e "$d/state/failing" ] || [ -e "$d/state/failing.summary.json" ] && echo yes || echo no)"
    assert_eq "0: counts" '{"distros":2,"distros_failed":0,"failed":2}' "$(jq -c '{distros, distros_failed, failed}' "$d/out/counts.json")"
}

test_project_large_summary() {
    echo "TEST: a summary.json over 128 KiB (one argument's limit), under the 1 MiB cap: the finding and counts are still made"
    local d
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    # 3000 failed names of about 60 bytes: some 190 KB.
    jq -n '{schema: 1, distros: [{name: "rolling", result: "fail",
        failed: [range(3000) | "pkg_\(.).a_test_name_long_enough_to_fill_the_file_quickly_xx"],
        repos: [{name: "pkg_a", commit: "aaaa"}]}]}' > "$d/psum"
    assert_eq "the fixture is over 128 KiB" "yes" "$([ "$(stat -c %s "$d/psum")" -gt 131072 ] && echo yes || echo no)"
    echo 1 > "$d/prc"
    prun "$d"
    assert_eq "ran" "0" "$RC"
    assert_eq "a finding" "tests failed" "$(jq -r .verdict "$d/out/findings.jsonl" 2>&1)"
    assert_contains "its first names and the rest counted" "rolling fail: pkg_0.a_test" "$(jq -r .summary "$d/out/findings.jsonl" 2>&1)"
    assert_contains "counted" "(+2995 more)" "$(jq -r .summary "$d/out/findings.jsonl" 2>&1)"
    assert_eq "counts" '{"distros":1,"distros_failed":1,"failed":3000}' "$(jq -c '{distros, distros_failed, failed}' "$d/out/counts.json" 2>&1)"
    assert_eq "failing recorded" "yes" "$([ -s "$d/state/failing" ] && echo yes || echo no)"
}

test_project_exit4_long_reason() {
    echo "TEST: exit 4 with a reason whose later line is long: its first line is the reason, the check does not abort"
    local d
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    # A second line of 300 KB: a reader that stops after the first line
    # leaves jq writing into a closed pipe.
    jq -n '{schema: 1, reason: ("lock held by another run\n" + ("x" * 300000)),
          distros: [{name: "rolling", result: "error"}]}' > "$d/psum"
    echo 4 > "$d/prc"
    prun "$d"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_eq "one line" "1" "$(wc -l < "$d/stderr")"
    assert_contains "the first line is the reason" "lock held by another run" "$(cat "$d/stderr")"
    assert_not_contains "nothing of the second line" "xxxxxxxx" "$(cat "$d/stderr")"
}

test_project_exit4_silent() {
    echo "TEST: exit 4 with no summary.json reason and a command that printed nothing: 'no reason given', never the check's own log header"
    local d
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    echo silent > "$d/pmode"; echo 4 > "$d/prc"
    prun "$d"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "no reason given" "the test command could not run (exit 4); no reason given" "$(cat "$d/stderr")"
    assert_not_contains "not the header's command line" "command: " "$(cat "$d/stderr")"
}

test_project_summary_lists_not_arrays() {
    echo "TEST: summary.json's failed, repos or tiers given as an object, not a list: ignored, its values never read as names"
    local d sum
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    jq -n '{schema: 1, distros: [{name: "rolling", result: "fail", failed: {k: "objname"},
        repos: {r: {name: "objrepo", commit: "eeee"}}, tiers: {t: {name: "objtier", gating: false, result: "fail"}}}]}' > "$d/psum"
    echo 1 > "$d/prc"
    prun "$d"
    sum="$(jq -r .summary "$d/out/findings.jsonl")"
    assert_eq "the distro's line alone" "rolling fail" "$sum"
    assert_eq "the key is the sha alone (no repos read)" "$(upsha "$d")" "$(jq -r .id "$d/out/findings.jsonl")"
}

test_project_summary_no_distro() {
    echo "TEST: a schema-1 summary.json with no usable distro: the finding says so and falls back to the exit code and the log"
    local d sum v
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    echo 1 > "$d/prc"
    for v in '[]' '[{"name": 3}, "x"]'; do
        jq -n --argjson d "$v" '{schema: 1, distros: $d}' > "$d/psum"
        prun "$d"
        sum="$(jq -r .summary "$d/out/findings.jsonl")"
        assert_contains "$v: says so" "The test command exited 1 and its summary.json lists no usable distro, so the finding is made from the exit code" "$sum"
        assert_contains "$v: with the log's last line" "the last line of the log" "$sum"
    done
}

test_project_failed_reason_keeps_the_failing_distro() {
    echo "TEST: a failed reason with a long cause and a known failure still names the failing distros, before the passing ones"
    local d sha line
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"
    echo "$sha 2026-01-02 2026-01-03 main" > "$d/state/failing"
    jq -n --arg r "$(printf 'r%.0s' $(seq 1 200))" '{schema: 1, reason: $r,
        distros: [{name: "alpha", result: "pass"}, {name: "beta", result: "pass"}, {name: "gamma", result: "pass"},
                  {name: "jazzy", result: "fail"}, {name: "rolling", result: "error"}]}' > "$d/psum"
    echo 4 > "$d/prc"
    prun "$d"
    line="$(cat "$d/stderr")"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "the failing distros first, whole" "distros: jazzy fail, rolling error, alpha pass" "$line"
    assert_contains "the known failure whole" "; main was failing at ${sha:0:12} since 2026-01-02, last tested 2026-01-03" "$line"
    assert_eq "'exit 1: ' and the line fit in 300 (${#line})" "yes" "$([ $(( ${#line} + 8 )) -le 300 ] && echo yes || echo no)"
}

test_project_too_little_time_skips() {
    echo "TEST: a project with less time left than the check keeps back (g + 50) and the command's g: skipped with the reason, never failed"
    local d t0
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    t0="$(date +%s)"
    # g 10: the check needs more than 70 s; 65 s is left.
    DEADLINE=$(( t0 + 65 )) prun "$d"
    assert_eq "skipped (75)" "75" "$RC"
    assert_contains "the reason" "run time limit reached (" "$REASON"
    assert_contains "names what it keeps back" "keeps 70s back" "$REASON"
    assert_eq "nothing cloned" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "the command never ran" "no" "$([ -e "$d/seen_args" ] && echo yes || echo no)"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
}

test_project_exit4_binary_log() {
    echo "TEST: exit 4 whose last log line holds a NUL byte: that line is still the reason (the log is read as text)"
    local d
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    echo nul > "$d/pmode"; echo 4 > "$d/prc"
    prun "$d"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "the line is the reason" "the test command could not run (exit 4); the cache is locked" "$(cat "$d/stderr")"
}

test_project_time_boundary() {
    echo "TEST: a project skips with exactly 2g + 50 seconds left and runs with one more (a frozen clock)"
    local d t0
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    t0="$(date +%s)"
    clock_stubs "$d" "$t0" 0
    # g 10: 2g + 50 = 70.
    XPATH="$d/bin" DEADLINE=$(( t0 + 70 )) prun "$d"
    assert_eq "70 s left: skipped (75)" "75" "$RC"
    assert_eq "70 s left: the reason" "run time limit reached (70s left; this check keeps 70s back for a project whose grace is 10s)" "$REASON"
    assert_eq "70 s left: never cloned" "no" "$([ -e "$d/seen_args" ] && echo yes || echo no)"
    XPATH="$d/bin" DEADLINE=$(( t0 + 71 )) prun "$d"
    assert_eq "71 s left: ran (0)" "0" "$RC"
    assert_eq "71 s left: the command ran" "yes" "$([ -e "$d/seen_args" ] && echo yes || echo no)"
}

test_project_skip_after_the_clone() {
    echo "TEST: a project whose clone took the time left is skipped, never failed, and leaves no copy or mark behind"
    local d t0
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    t0="$(date +%s)"
    # 80 s left passes the 70 s check; the clone takes 15 s, leaving the
    # command 80 - 15 - 60 = 5 <= g.
    clock_stubs "$d" "$t0" 15
    XPATH="$d/bin" DEADLINE=$(( t0 + 80 )) prun "$d"
    assert_eq "skipped (75)" "75" "$RC"
    assert_eq "the reason" "run time limit reached (no time left to start the tests after the copy was made)" "$REASON"
    assert_eq "the command never ran" "no" "$([ -e "$d/seen_args" ] && echo yes || echo no)"
    assert_eq "the copy removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "run.mark removed" "no" "$([ -e "$d/state/run.mark" ] && echo yes || echo no)"
    assert_eq "no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
}

test_project_many_distros_whole() {
    echo "TEST: more distros than fit the reason: whole entries only, failing first, the rest counted"
    local d line
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    jq -n '{schema: 1, reason: "lock held",
        distros: ([range(3) | {name: "passing_distro_number_\(.)", result: "pass"}]
                  + [range(8) | {name: "failing_distro_number_\(.)", result: "fail"}])}' > "$d/psum"
    echo 4 > "$d/prc"
    prun "$d"
    line="$(cat "$d/stderr")"
    assert_contains "failing ones first" "(exit 4); distros: failing_distro_number_0 fail, failing_distro_number_1 fail" "$line"
    assert_contains "the rest counted, then the cause" " more); lock held" "$line"
    assert_not_contains "no passing distro shown before a failing one is" "passing_distro" "$line"
    # Every entry shown is whole: "<name> fail".
    assert_eq "only whole entries" "" "$(sed 's/^.*distros: //; s/ (+[0-9]* more).*$//' <<< "$line" | tr ',' '\n' | sed 's/^ //' | grep -vxE 'failing_distro_number_[0-9] fail' || true)"
}

test_project_long_entry_hides_no_failure() {
    echo "TEST: a non-pass entry too long to fit is counted and the scan goes on: a later failing distro that fits is shown"
    local d line long
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    long="$(printf 'x%.0s' $(seq 1 170))"
    jq -n --arg l "$long" '{schema: 1, distros: [{name: $l, result: "error"},
        {name: "jazzy", result: "fail"}, {name: "rolling", result: "pass"}]}' > "$d/psum"
    echo 4 > "$d/prc"
    prun "$d"
    line="$(cat "$d/stderr")"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "the later failing distro shown, the long one counted" "distros: jazzy fail, rolling pass (+1 more)" "$line"
    assert_not_contains "the long entry is not cut into the line" "xxxxxxxxxx" "$line"
}

test_project_key_unambiguous() {
    echo "TEST: the key's member list is unambiguous: names with spaces or newlines that would join to the same text give different keys"
    local d k1 k2 sha
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"
    echo 1 > "$d/prc"
    jq -n '{schema: 1, distros: [{name: "a b", result: "fail", repos: [{name: "c", commit: "d"}]}]}' > "$d/psum"
    prun "$d"; k1="$(jq -r .id "$d/out/findings.jsonl")"
    jq -n '{schema: 1, distros: [{name: "a", result: "fail", repos: [{name: "b c", commit: "d"}]}]}' > "$d/psum"
    prun "$d"; k2="$(jq -r .id "$d/out/findings.jsonl")"
    assert_eq "spaces: a key with the members' hash" "yes" "$([[ "$k1" =~ ^$sha-[0-9a-f]{12}$ ]] && echo yes || echo no)"
    assert_eq "spaces: different keys" "no" "$([ "$k1" = "$k2" ] && echo yes || echo no)"
    jq -n '{schema: 1, distros: [{name: "r", result: "fail", repos: [{name: "p", commit: "1"}, {name: "q", commit: "2"}]}]}' > "$d/psum"
    prun "$d"; k1="$(jq -r .id "$d/out/findings.jsonl")"
    jq -n '{schema: 1, distros: [{name: "r p 1\nr", result: "fail", repos: [{name: "q", commit: "2"}]}]}' > "$d/psum"
    prun "$d"; k2="$(jq -r .id "$d/out/findings.jsonl")"
    assert_eq "newlines: different keys" "no" "$([ "$k1" = "$k2" ] && echo yes || echo no)"
}

test_project_note_names_only_kept_copies() {
    echo "TEST: the finding names failing.summary.json and failing.log only when their copies were made"
    local d realcp note f
    realcp="$(command -v cp)"
    for f in failing.summary.json failing.log; do
        d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
        # A cp for the check that fails when the copy's target is <f>.
        mkdir -p "$d/bin"
        cat > "$d/bin/cp" <<EOF
#!/usr/bin/env bash
case "\${@: -1}" in */$f) exit 1 ;; esac
exec "$realcp" "\$@"
EOF
        chmod +x "$d/bin/cp"
        psum "$d" fail pass
        echo 1 > "$d/prc"
        XPATH="$d/bin" prun "$d"
        assert_eq "$f: a finding" "tests failed" "$(jq -r .verdict "$d/out/findings.jsonl")"
        note="$(jq -r '.evidence[0].note' "$d/out/findings.jsonl")"
        assert_eq "$f: not left behind" "no" "$([ -e "$d/state/$f" ] && echo yes || echo no)"
        if [ "$f" = failing.summary.json ]; then
            assert_eq "$f: the note names the log alone" "log: $d/state/failing.log" "$note"
        else
            assert_not_contains "$f: the note does not name it as kept" "log: $d/state/failing.log" "$note"
            assert_contains "$f: says it was not kept" "log: not kept" "$note"
            assert_contains "$f: the summary still named" "summary: $d/state/failing.summary.json" "$note"
        fi
    done
}

test_project_tier_result_not_a_string() {
    echo "TEST: a tier whose result is not a string is left out of the finding, never printed as JSON"
    local d sum
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    jq -n '{schema: 1, distros: [{name: "rolling", result: "fail",
        tiers: [{name: "objtier", gating: false, result: {bad: "x"}},
                {name: "numtier", gating: false, result: 3},
                {name: "goodtier", gating: false, result: "fail"}]}]}' > "$d/psum"
    echo 1 > "$d/prc"
    prun "$d"
    sum="$(jq -r .summary "$d/out/findings.jsonl")"
    assert_eq "only the string result" "rolling fail; non-gating goodtier fail" "$sum"
}

test_project_many_distros_long_branch() {
    echo "TEST: a long known-failure note (a long branch name): the distros list still ends with its count, never cut mid-entry"
    local d sha line br
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    sha="$(upsha "$d")"
    br="$(printf 'b%.0s' $(seq 1 120))"
    echo "$sha 2026-01-02 2026-01-03 $br" > "$d/state/failing"
    jq -n '{schema: 1, distros: [range(8) | {name: "failing_distro_number_\(.)", result: "fail"}]}' > "$d/psum"
    echo 5 > "$d/prc"
    prun "$d"
    line="$(cat "$d/stderr")"
    assert_eq "failed (exit 1)" "1" "$RC"
    assert_contains "the count kept before the note" " more); $br was failing at ${sha:0:12}" "$line"
    assert_eq "only whole entries" "" "$(sed 's/^.*distros: //; s/ \{0,1\}(+[0-9]* more).*$//' <<< "$line" | tr ',' '\n' | sed 's/^ //' | grep -vxE '(failing_distro_number_[0-9] fail)?' || true)"
    assert_eq "'exit 1: ' and the line fit in 300 (${#line})" "yes" "$([ $(( ${#line} + 8 )) -le 300 ] && echo yes || echo no)"
}

test_project_summary_unusable() {
    echo "TEST: summary.json missing, malformed or of another schema: the finding is made from the exit code and says so"
    local d want sum
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    echo 1 > "$d/prc"
    for want in "it wrote no summary.json" "its summary.json is not one JSON object" "its summary.json has schema 2, not 1"; do
        case "$want" in
            *"no summary"*) rm -f "$d/psum" ;;
            *"not one"*) echo '{"schema": 1,' > "$d/psum" ;;
            *) psum "$d" fail pass aaaa 2 ;;
        esac
        prun "$d"
        sum="$(jq -r .summary "$d/out/findings.jsonl")"
        assert_eq "$want: a finding" "tests failed" "$(jq -r .verdict "$d/out/findings.jsonl")"
        assert_contains "$want: says so" "The test command exited 1 and $want, so the finding is made from the exit code" "$sum"
        assert_contains "$want: with the log's last lines" "the last line of the log" "$sum"
        assert_eq "$want: the key is the sha alone" "$(upsha "$d")" "$(jq -r .id "$d/out/findings.jsonl")"
        assert_eq "$want: no last_summary.json" "no" "$([ -e "$d/state/last_summary.json" ] && echo yes || echo no)"
    done
}

test_project_deadline_cut() {
    echo "TEST: a project command that runs past its time is cut by timeout ('did not finish'), told apart from its own 124 by the time it took"
    local d t0 secs
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    psettings "$d" "test_suite_command=tools/nightly.sh $d" test_suite_grace=1
    echo hang > "$d/pmode"; psum "$d" fail pass
    t0="$(date +%s)"
    # KEEP is g + 50 = 51: 55 s ahead leaves the command 4 s.
    DEADLINE=$(( t0 + 55 )) prun "$d"
    secs=$(( $(date +%s) - t0 ))
    assert_eq "failed" "1" "$RC"
    assert_contains "did not finish, with each distro" "did not finish in the" "$(cat "$d/stderr")"
    assert_contains "each distro listed" "distros: rolling fail, jazzy pass" "$(cat "$d/stderr")"
    assert_not_contains "not its own deadline" "stopped at its deadline" "$(cat "$d/stderr")"
    assert_eq "nothing left running" "none" "$(no_leftovers "$d")"
    assert_eq "within the cut and the reap (${secs}s)" "yes" "$([ "$secs" -lt 20 ] && echo yes || echo no)"
}

# Start the check for the project root of <d> in the background; sets PID.
start_project_check() {  # <d>
    local d="$1"
    mkdir -p "$d/out"
    (cd "$d/out" && exec env HOME="$d/realhome" BG_ROOT_NAME=proj BG_ROOT_PATH="$d/main" \
        BG_REPOS="$d/repos" BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/ws" \
        BG_DEADLINE=$(( $(date +%s) + 600 )) BG_TEST_SUITE_URL="file://$d/up.git" \
        "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") &
    PID=$!
}

test_project_term_with_an_unmarked_process() {
    echo "TEST: TERM mid-run: a script's detached process without the mark is removed by the script inside its grace; one that ignores TERM is KILLed at the grace"
    local d i rc=0 kid t0 secs
    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    psettings "$d" "test_suite_command=tools/nightly.sh $d" test_suite_grace=3
    echo detach > "$d/pmode"
    # A summary.json the stopped run wrote, and the last run's kept copy:
    # a stop reads neither (its time is the copy's removal's).
    psum "$d" fail pass
    mkdir -p "$d/state"; echo '{"kept": "the last run"}' > "$d/state/last_summary.json"
    start_project_check "$d"
    for (( i = 0; i < 200; i++ )); do [ -e "$d/started" ] && break; sleep 0.1; done
    assert_eq "the script started" "yes" "$([ -e "$d/started" ] && echo yes || echo no)"
    kid="$(cat "$d/detached" 2>/dev/null || true)"
    assert_eq "its detached process runs" "yes" "$([ -n "$kid" ] && [ -r "/proc/$kid/environ" ] && echo yes || echo no)"
    assert_eq "its detached process does not carry the mark (the reaper cannot see it)" "0" \
        "$(tr '\0' '\n' < "/proc/$kid/environ" 2>/dev/null | grep -c '^TEST_SUITE_RUN_MARK=' || true)"
    kill -TERM "$PID"
    wait "$PID" || rc=$?
    assert_eq "ended by the signal (143)" "143" "$rc"
    assert_eq "the script cleaned up on TERM" "yes" "$([ -e "$d/cleaned" ] && echo yes || echo no)"
    assert_eq "nothing left running" "none" "$(no_leftovers "$d")"
    assert_eq "the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    assert_eq "the stopped run's summary.json is not read" "no" "$([ -e "$d/out/summary.read.json" ] && echo yes || echo no)"
    assert_eq "the last run's kept summary stays" '{"kept": "the last run"}' "$(cat "$d/state/last_summary.json" 2>&1)"

    d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
    psettings "$d" "test_suite_command=tools/nightly.sh $d" test_suite_grace=3
    echo stubborn > "$d/pmode"
    start_project_check "$d"
    for (( i = 0; i < 200; i++ )); do [ -e "$d/started" ] && break; sleep 0.1; done
    t0="$(date +%s)"
    rc=0; kill -TERM "$PID"
    wait "$PID" || rc=$?
    secs=$(( $(date +%s) - t0 ))
    assert_eq "stubborn: ended by the signal (143)" "143" "$rc"
    assert_eq "stubborn: after its 3 s grace and the reap, inside g + 20 (${secs}s)" "yes" \
        "$([ "$secs" -ge 3 ] && [ "$secs" -le 23 ] && echo yes || echo no)"
    assert_eq "stubborn: nothing left running" "none" "$(no_leftovers "$d")"
}

test_project_stop_after_the_tests_ended() {
    echo "TEST: TERM after the tests ended (while summary.json is read, or the key made): ends by the signal, last_summary.json and failing unchanged, no finding"
    local d i rc realjq pat
    realjq="$(command -v jq)"
    for pat in 'length == 1' '.repos[]'; do
        d="$(make_project_fixture)"; PIDFILES+=("$d/pids")
        # A jq for the check that, on the call matching <pat>, says so and
        # waits for <d>/go: the TERM lands while the check waits on it.
        mkdir -p "$d/bin"
        cat > "$d/bin/jq" <<EOF
#!/usr/bin/env bash
case "\$*" in
    *"$pat"*)
        : > "$d/paused"
        for (( i = 0; i < 100; i++ )); do [ -e "$d/go" ] && break; sleep 0.1; done ;;
esac
exec "$realjq" "\$@"
EOF
        chmod +x "$d/bin/jq"
        psum "$d" fail pass
        echo 1 > "$d/prc"
        mkdir -p "$d/state" "$d/out"
        echo '{"kept": "the last run"}' > "$d/state/last_summary.json"
        echo "known 2026-01-02 2026-01-03 main" > "$d/state/failing"
        (cd "$d/out" && exec env PATH="$d/bin:$PATH" HOME="$d/realhome" BG_ROOT_NAME=proj BG_ROOT_PATH="$d/main" \
            BG_REPOS="$d/repos" BG_OUT="$d/out" BG_STATE="$d/state" BG_WORKSPACE="$d/ws" \
            BG_DEADLINE=$(( $(date +%s) + 600 )) BG_TEST_SUITE_URL="file://$d/up.git" \
            "$CHECK" run </dev/null >"$d/stdout" 2>"$d/stderr") &
        PID=$!
        for (( i = 0; i < 300; i++ )); do [ -e "$d/paused" ] && break; sleep 0.1; done
        assert_eq "$pat: paused after the tests ended" "yes" "$([ -e "$d/paused" ] && echo yes || echo no)"
        rc=0; kill -TERM "$PID"; : > "$d/go"
        wait "$PID" || rc=$?
        assert_eq "$pat: ended by the signal (143)" "143" "$rc"
        assert_contains "$pat: says so" "stopped by TERM after the tests ended" "$(cat "$d/stderr")"
        assert_eq "$pat: failing unchanged" "known 2026-01-02 2026-01-03 main" "$(cat "$d/state/failing")"
        assert_eq "$pat: no finding" "no" "$([ -s "$d/out/findings.jsonl" ] && echo yes || echo no)"
        assert_eq "$pat: no failing.log" "no" "$([ -e "$d/state/failing.log" ] && echo yes || echo no)"
        if [ "$pat" = 'length == 1' ]; then
            assert_eq "$pat: the last run's kept summary stays" '{"kept": "the last run"}' "$(cat "$d/state/last_summary.json" 2>&1)"
        fi
        assert_eq "$pat: nothing left running" "none" "$(no_leftovers "$d")"
        assert_eq "$pat: the copy is removed" "no" "$([ -e "$d/state/work" ] && echo yes || echo no)"
    done
}

test_describe() {
    echo "TEST: describe: no needs, a timeout, a summary; writes nothing"
    local out
    out="$(cd "$SANDBOX" && "$CHECK" describe)"
    assert_contains "needs nothing" "needs:"$'\n' "$out"$'\n'
    assert_contains "timeout" "timeout: 720" "$out"
    assert_contains "grace: its 10 s and 20 for the reap and removal" "grace: 30" "$out"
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
    test_project_settings
    test_project_arguments_and_environment
    test_project_exit_codes
    test_project_summary_unusable
    test_project_large_summary
    test_project_exit4_long_reason
    test_project_exit4_silent
    test_project_exit4_binary_log
    test_project_summary_lists_not_arrays
    test_project_summary_no_distro
    test_project_failed_reason_keeps_the_failing_distro
    test_project_many_distros_whole
    test_project_long_entry_hides_no_failure
    test_project_key_unambiguous
    test_project_note_names_only_kept_copies
    test_project_many_distros_long_branch
    test_project_tier_result_not_a_string
    test_project_too_little_time_skips
    test_project_time_boundary
    test_project_skip_after_the_clone
    test_project_deadline_cut
    test_project_term_with_an_unmarked_process
    test_project_stop_after_the_tests_ended
)
for t in "${@:-${ALL_TESTS[@]}}"; do "$t"; end_pidfiles; done

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
