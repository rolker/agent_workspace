#!/usr/bin/env bash
# Tests for the ros2_colcon adapter's test limits (issue 643): the layer
# bound .agent/project_types/ros2_colcon/run_bounded.py, the test verb that
# runs each layer's colcon under it (timeouts, failures, interrupts), the
# per-test default through
# .agent/project_types/ros2_colcon/pytest_plugin/pytest_default_timeout.py,
# and validate's finding when pytest-timeout is missing.
#
# No ROS and no network: colcon is a fake on PATH whose behaviour each
# layer chooses with a .mode file, and pytest-timeout's presence is a stub
# module on PYTHONPATH. A fake's background child writes its pid to a file
# and is checked with kill -0 (never pgrep -f: a pattern also matches this
# suite's own command lines). Limits are 1 to 3 s and the grace 1 s; every
# wait in the suite is bounded (bounded_run, wait_for), and the end checks
# that no process a fake started is left running.
#
# Run: bash .agent/scripts/tests/test_ros2_colcon_test_limits.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"
HELPER="$REAL_ROOT/.agent/project_types/ros2_colcon/run_bounded.py"
PLUGIN_DIR="$REAL_ROOT/.agent/project_types/ros2_colcon/pytest_plugin"

PASS=0
FAIL=0
SKIPPED=0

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
        echo "    unexpected needle: ${needle}"
        echo "    haystack:          ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

SANDBOX="$(mktemp -d)"

# Every pid file a fake wrote, under the sandbox. A process still alive at
# the end is a failure (reported by check_no_strays) and is killed here
# too, so a failing run leaves nothing behind.
kill_strays() {
    local f p
    while IFS= read -r f; do
        p="$(cat "$f" 2>/dev/null)" || continue
        [ -n "$p" ] && kill -KILL "$p" 2>/dev/null || true
    done < <(find "$SANDBOX" -name '*.pid' 2>/dev/null)
}
trap 'kill_strays; rm -rf "$SANDBOX"' EXIT

# Is the pid in <file> gone? Polls up to 3 s (a process killed a moment ago
# may still be a zombie until its new parent reaps it).
gone() {  # <pid file>
    local p _
    p="$(cat "$1" 2>/dev/null)" || return 1
    [ -n "$p" ] || return 1
    for _ in $(seq 1 30); do
        kill -0 "$p" 2>/dev/null || return 0
        sleep 0.1
    done
    return 1
}

assert_gone() {  # <label> <pid file>
    if gone "$2"; then
        assert_eq "$1" gone gone
    else
        assert_eq "$1" gone "alive or no pid file ($2)"
    fi
}

# Wait up to <secs> for <file> to exist and be non-empty.
wait_for() {  # <file> <secs>
    local _
    for _ in $(seq 1 $(($2 * 10))); do
        [ -s "$1" ] && return 0
        sleep 0.1
    done
    return 1
}

# Run a command in a session of its own, with INT at its default (a
# non-interactive bash starts `&` jobs with INT ignored, and a signal
# ignored on entry cannot be trapped), stdin from /dev/null. Sets BR_DIR,
# whose pid file holds the command's pid (its process group's id too) and
# whose out and rc files are written when it ends. bounded_wait waits for
# it; nothing waits without a bound.
bounded_start() {  # <command> [args...]
    BR_DIR="$(mktemp -d -p "$SANDBOX")"
    (
        rc=0
        env --default-signal=INT setsid bash -c 'echo $$ >"$1"; shift; exec "$@"' _ "$BR_DIR/leader.pid" "$@" \
            >"$BR_DIR/out" 2>&1 </dev/null || rc=$?
        echo "$rc" >"$BR_DIR/rc.tmp"
        mv "$BR_DIR/rc.tmp" "$BR_DIR/rc"
    ) 2>/dev/null &
    wait_for "$BR_DIR/leader.pid" 10 || true
}

# Wait up to <secs> for the bounded_start command to end; past it, KILL its
# group and record rc=hung. Sets BR_RC and BR_OUT.
bounded_wait() {  # <secs>
    if ! wait_for "$BR_DIR/rc" "$1"; then
        kill -KILL -- "-$(cat "$BR_DIR/leader.pid")" 2>/dev/null || true
        wait_for "$BR_DIR/rc" 5 || true
        BR_RC=hung
    else
        BR_RC="$(cat "$BR_DIR/rc")"
    fi
    BR_OUT="$(cat "$BR_DIR/out")"
}

bounded_run() {  # <secs> <command> [args...]
    local secs="$1"
    shift
    bounded_start "$@"
    bounded_wait "$secs"
}

# ---- fakes ----

# A command that hangs: it starts a background `sleep` (its pid in
# <dir>/child.pid, its own in <dir>/self.pid) and loops. IGNORE_TERM=1 makes
# it ignore TERM before it starts the child, which inherits that, so only a
# KILL to the whole group ends both.
HANG="$SANDBOX/hang.sh"
cat >"$HANG" <<'EOF'
#!/usr/bin/env bash
[ "${IGNORE_TERM:-}" = 1 ] && trap '' TERM
echo $$ >"$1/self.pid"
sleep 300 &
echo $! >"$1/child.pid"
while :; do sleep 1; done
EOF
chmod +x "$HANG"

# Fake colcon: the layer's .mode file says what it does (pass, fail, hang,
# hang_ignore). It always leaves .ran, records the plugin's environment in
# .env and the helper's parent, process group and arguments in .parent.
make_fake_colcon() {
    local sb="$1"
    mkdir -p "$sb/bin"
    cat >"$sb/bin/colcon" <<'EOF'
#!/usr/bin/env bash
here="$(pwd -P)"
touch "$here/.ran"
{
    echo "PYTEST_PLUGINS=${PYTEST_PLUGINS:-}"
    echo "RC_PYTEST_DEFAULT_TIMEOUT=${RC_PYTEST_DEFAULT_TIMEOUT:-}"
    echo "PYTHONPATH=${PYTHONPATH:-}"
} >"$here/.env"
echo "$(ps -o ppid=,pgid= -p "$PPID" | xargs) | $(ps -o args= -p "$PPID")" >"$here/.parent"
mode="$(cat "$here/.mode" 2>/dev/null || echo pass)"
case "$mode" in
    pass) exit 0 ;;
    fail) exit 3 ;;
    hang) exec "${HANG:?}" "$here" ;;
    hang_ignore) IGNORE_TERM=1 exec "${HANG:?}" "$here" ;;
esac
EOF
    chmod +x "$sb/bin/colcon"
}

# A sandbox workspace: the dispatcher, the registry library and the
# ros2_colcon type copied in; a project "tiered" with layers l1 and l2 on
# the bootstrap route, each with one repo checked out (validate passes),
# a fake underlay, the fake colcon, and settings from the arguments
# (key=value lines for .agent/projects.d/tiered).
make_project() {  # [key=value]...
    local sb proj mdir l
    sb="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$sb/.agent/scripts" "$sb/.agent/project_types" "$sb/.agent/projects.d"
    cp "$REAL_ROOT/.agent/scripts/adapter" "$REAL_ROOT/.agent/scripts/_project_registry.sh" "$sb/.agent/scripts/"
    cp -r "$REAL_ROOT/.agent/project_types/ros2_colcon" "$sb/.agent/project_types/"
    proj="$sb/projects/tiered"
    mdir="$proj/configs/manifest"
    mkdir -p "$mdir/repos" "$sb/rosroot/fakefox"
    printf 'l1\nl2\n' >"$mdir/layers.txt"
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: fakefox\n' >"$mdir/bootstrap.yaml"
    for l in l1 l2; do
        printf 'repositories:\n  pkg_%s:\n    type: git\n    url: file:///nonexistent/pkg.git\n    version: fakefox\n' "$l" \
            >"$mdir/repos/$l.repos"
        mkdir -p "$proj/layers/main/${l}_ws/src/pkg_$l"
    done
    echo 'true' >"$sb/rosroot/fakefox/setup.bash"
    echo "tiered ros2_colcon projects/tiered" >>"$sb/.agent/projects.local"
    if [ "$#" -gt 0 ]; then
        printf '%s\n' "$@" >"$sb/.agent/projects.d/tiered"
    fi
    make_fake_colcon "$sb"
    # pytest-timeout "present" by default: an importable stub.
    mkdir -p "$sb/pt_present" "$sb/pt_absent"
    : >"$sb/pt_present/pytest_timeout.py"
    echo 'raise ImportError("stub: pytest-timeout absent")' >"$sb/pt_absent/pytest_timeout.py"
    echo "$sb"
}

layer() { echo "$1/projects/tiered/layers/main/$2_ws"; }

# The adapter's command line, as a person runs it, in the sandbox, into the
# array A (bounded_run runs a program, not a function); PT=absent makes
# pytest-timeout unimportable, GRACE sets RC_TEST_LAYER_GRACE (default 1).
adapter_argv() {  # <sb> <verb> [args...]
    local sb="$1"
    shift
    A=(env -C "$sb" PATH="$sb/bin:$PATH" ROS_ROOT_DIR="$sb/rosroot" HANG="$HANG"
        RC_TEST_LAYER_GRACE="${GRACE:-1}" PYTHONPATH="$sb/pt_${PT:-present}"
        "$sb/.agent/scripts/adapter" --project tiered "$@")
}

# ---- the helper ----

test_helper_timeout_obedient() {
    echo "TEST: helper: past the limit, a command that obeys TERM and its child are ended; exit 124"
    local d start
    d="$(mktemp -d -p "$SANDBOX")"
    start=$SECONDS
    bounded_run 15 python3 -I "$HELPER" 1 1 -- "$HANG" "$d"
    assert_eq "exit 124" "124" "$BR_RC"
    assert_contains "says the limit passed" "ran past its limit of 1 s" "$BR_OUT"
    assert_gone "the command is gone" "$d/self.pid"
    assert_gone "its child is gone" "$d/child.pid"
    assert_eq "ended within the limit and the grace (under 6 s)" "yes" "$([ $((SECONDS - start)) -lt 6 ] && echo yes || echo "no: $((SECONDS - start)) s")"
}

test_helper_timeout_ignores_term() {
    echo "TEST: helper: a command and child that ignore TERM are KILLed as a group after the grace; exit 124"
    local d
    d="$(mktemp -d -p "$SANDBOX")"
    bounded_run 15 env IGNORE_TERM=1 python3 -I "$HELPER" 1 1 -- "$HANG" "$d"
    assert_eq "exit 124" "124" "$BR_RC"
    assert_gone "the command is gone" "$d/self.pid"
    assert_gone "its child (TERM ignored, inherited) is gone" "$d/child.pid"
}

test_helper_exit_status_and_none() {
    echo "TEST: helper: the command's own status, 128+n for a signal, 'none' waits; bad arguments exit 125"
    bounded_run 10 python3 -I "$HELPER" none 1 -- sh -c 'sleep 1; exit 7'
    assert_eq "limit none: the command's status" "7" "$BR_RC"
    bounded_run 10 python3 -I "$HELPER" 3 1 -- sh -c 'exit 0'
    assert_eq "status 0" "0" "$BR_RC"
    bounded_run 10 python3 -I "$HELPER" none 1 -- sh -c 'kill -USR1 $$'
    assert_eq "killed by USR1: 128+10" "138" "$BR_RC"
    bounded_run 10 python3 -I "$HELPER" 0 1 -- true
    assert_eq "limit 0 refused" "125" "$BR_RC"
    bounded_run 10 python3 -I "$HELPER" 1.5 1 -- true
    assert_eq "limit 1.5 refused" "125" "$BR_RC"
    bounded_run 10 python3 -I "$HELPER" 1 1 true
    assert_eq "no -- refused" "125" "$BR_RC"
    bounded_run 10 python3 -I "$HELPER" 1 1 -- "$SANDBOX/no-such-command"
    assert_eq "a command that cannot run: 127" "127" "$BR_RC"
}

test_helper_normal_exit_clears_group() {
    echo "TEST: helper: a command that ends by itself has what it left in its group ended (decision: a normal exit clears the group)"
    local d
    d="$(mktemp -d -p "$SANDBOX")"
    # shellcheck disable=SC2016  # expanded by the inner sh
    bounded_run 15 python3 -I "$HELPER" 10 1 -- sh -c 'sleep 300 & echo $! >"$1/child.pid"; exit 5' _ "$d"
    assert_eq "the command's status" "5" "$BR_RC"
    assert_gone "the child it left is gone" "$d/child.pid"
    # shellcheck disable=SC2016
    bounded_run 15 python3 -I "$HELPER" 10 1 -- sh -c 'trap "" TERM; sleep 300 & echo $! >"$1/child2.pid"; exit 0' _ "$d"
    assert_eq "status 0" "0" "$BR_RC"
    assert_gone "a left child that ignores TERM is KILLed" "$d/child2.pid"
}

test_helper_signals() {
    echo "TEST: helper: INT, TERM or HUP to it ends the command's group; exit 128 plus the number"
    local sig num d
    for sig in INT TERM HUP; do
        num="$(kill -l "$sig")"
        d="$(mktemp -d -p "$SANDBOX")"
        bounded_start env IGNORE_TERM=1 python3 -I "$HELPER" none 1 -- "$HANG" "$d"
        wait_for "$d/child.pid" 10 || true
        kill -s "$sig" "$(cat "$BR_DIR/leader.pid")"
        bounded_wait 10
        assert_eq "$sig: exit $((128 + num))" "$((128 + num))" "$BR_RC"
        assert_gone "$sig: the command is gone" "$d/self.pid"
        assert_gone "$sig: its child is gone" "$d/child.pid"
    done
}

test_helper_second_signal_kills_at_once() {
    echo "TEST: helper: a second signal during the grace KILLs the group at once"
    local d start
    d="$(mktemp -d -p "$SANDBOX")"
    start=$SECONDS
    bounded_start env IGNORE_TERM=1 python3 -I "$HELPER" none 30 -- "$HANG" "$d"
    wait_for "$d/child.pid" 10 || true
    kill -TERM "$(cat "$BR_DIR/leader.pid")"
    sleep 0.5
    kill -TERM "$(cat "$BR_DIR/leader.pid")" 2>/dev/null || true
    bounded_wait 10
    assert_eq "exit 143" "143" "$BR_RC"
    assert_gone "the command is gone" "$d/self.pid"
    assert_gone "its child is gone" "$d/child.pid"
    assert_eq "well before the 30 s grace (under 5 s)" "yes" "$([ $((SECONDS - start)) -lt 5 ] && echo yes || echo "no: $((SECONDS - start)) s")"
}

# ---- the test verb ----

test_verb_timeout_then_pass() {
    echo "TEST: test verb: a layer that times out is reported as timed out, the next layer still runs and passes, exit 1"
    local sb mode
    for mode in hang hang_ignore; do
        sb="$(make_project test_layer_timeout=2)"
        echo "$mode" >"$(layer "$sb" l1)/.mode"
        adapter_argv "$sb" test
        bounded_run 20 "${A[@]}"
        assert_eq "$mode: exit 1" "1" "$BR_RC"
        assert_contains "$mode: timeout named" "ERROR: timed out after 2 s in layer l1" "$BR_OUT"
        assert_not_contains "$mode: not reported as a failure" "tests failed for layer: l1" "$BR_OUT"
        assert_contains "$mode: summary lists it" "Tests timed out in layers: l1 (after 2 s)" "$BR_OUT"
        assert_not_contains "$mode: no failed list" "Tests failed in layers" "$BR_OUT"
        assert_eq "$mode: l2 ran" "yes" "$([ -e "$(layer "$sb" l2)/.ran" ] && echo yes || echo no)"
        assert_gone "$mode: the hung colcon is gone" "$(layer "$sb" l1)/self.pid"
        assert_gone "$mode: its child is gone" "$(layer "$sb" l1)/child.pid"
    done
}

test_verb_failure_is_not_a_timeout() {
    echo "TEST: test verb: an ordinary failing layer is a failure, not a timeout"
    local sb
    sb="$(make_project test_layer_timeout=3)"
    echo fail >"$(layer "$sb" l1)/.mode"
    adapter_argv "$sb" test
    bounded_run 20 "${A[@]}"
    assert_eq "exit 1" "1" "$BR_RC"
    assert_contains "failure named" "ERROR: tests failed for layer: l1" "$BR_OUT"
    assert_contains "failed list" "Tests failed in layers: l1" "$BR_OUT"
    assert_not_contains "no timeout" "timed out" "$BR_OUT"
    assert_eq "l2 ran" "yes" "$([ -e "$(layer "$sb" l2)/.ran" ] && echo yes || echo no)"
}

test_verb_defaults_none_and_parent() {
    echo "TEST: test verb: defaults, 'none', and the helper is the adapter's child in its process group"
    local sb leader parent
    sb="$(make_project)"
    adapter_argv "$sb" test
    bounded_run 20 "${A[@]}"
    assert_eq "passing run: exit 0" "0" "$BR_RC"
    assert_contains "passing run: unchanged last line" "All layer tests passed." "$BR_OUT"
    leader="$(cat "$BR_DIR/leader.pid")"
    parent="$(cat "$(layer "$sb" l1)/.parent")"
    assert_contains "helper's parent and group are the adapter's" "$leader $leader |" "$parent"
    assert_contains "default layer limit 14400, grace from the environment" "run_bounded.py 14400 1 -- colcon test" "$parent"
    assert_contains "default per-test limit 1200" "RC_PYTEST_DEFAULT_TIMEOUT=1200" "$(cat "$(layer "$sb" l1)/.env")"

    sb="$(make_project test_layer_timeout=none pytest_timeout=7)"
    adapter_argv "$sb" test
    bounded_run 20 "${A[@]}"
    assert_eq "limit none: exit 0" "0" "$BR_RC"
    assert_contains "limit none reaches the helper" "run_bounded.py none 1 -- colcon test" "$(cat "$(layer "$sb" l2)/.parent")"
    assert_contains "pytest_timeout=7 reaches the plugin" "RC_PYTEST_DEFAULT_TIMEOUT=7" "$(cat "$(layer "$sb" l2)/.env")"
}

test_verb_interrupts() {
    echo "TEST: test verb: INT, TERM or HUP to the adapter's group during a hang ends the run as interrupted"
    local sb sig num mode l1
    for sig in INT TERM HUP; do
        num="$(kill -l "$sig")"
        for mode in hang hang_ignore; do
            sb="$(make_project test_layer_timeout=60)"
            l1="$(layer "$sb" l1)"
            echo "$mode" >"$l1/.mode"
            adapter_argv "$sb" test; bounded_start "${A[@]}"
            if ! wait_for "$l1/child.pid" 15; then
                assert_eq "$sig/$mode: the fake started" "started" "no child.pid"
            fi
            kill -s "$sig" -- "-$(cat "$BR_DIR/leader.pid")"
            bounded_wait 15
            assert_eq "$sig/$mode: exit $((128 + num))" "$((128 + num))" "$BR_RC"
            assert_contains "$sig/$mode: says interrupted" "ERROR: interrupted (SIG$sig) in layer l1; remaining layers not run" "$BR_OUT"
            assert_not_contains "$sig/$mode: not a timeout" "timed out" "$BR_OUT"
            assert_eq "$sig/$mode: l2 not run" "no" "$([ -e "$(layer "$sb" l2)/.ran" ] && echo yes || echo no)"
            assert_gone "$sig/$mode: the hung colcon is gone" "$l1/self.pid"
            assert_gone "$sig/$mode: its child is gone" "$l1/child.pid"
        done
    done
}

test_verb_plugin_environment() {
    echo "TEST: test verb: the plugin's environment is set only when pytest-timeout is importable; a warning when it is not; nothing with pytest_timeout=none"
    local sb env
    sb="$(make_project)"
    adapter_argv "$sb" test
    bounded_run 20 "${A[@]}"
    env="$(cat "$(layer "$sb" l1)/.env")"
    assert_contains "present: PYTEST_PLUGINS set" "PYTEST_PLUGINS=pytest_default_timeout" "$env"
    assert_contains "present: the plugin's directory first on PYTHONPATH" "PYTHONPATH=$sb/.agent/project_types/ros2_colcon/pytest_plugin:$sb/pt_present" "$env"
    assert_not_contains "present: no warning" "WARNING" "$BR_OUT"

    sb="$(make_project)"
    PT=absent adapter_argv "$sb" test
    bounded_run 20 "${A[@]}"
    env="$(cat "$(layer "$sb" l1)/.env")"
    assert_eq "absent: exit 0 (not a failure)" "0" "$BR_RC"
    assert_contains "absent: warning names the package" "WARNING: pytest-timeout is not importable by python3, so the per-test limit (pytest_timeout=1200 s) is not applied; install the distribution package python3-pytest-timeout" "$BR_OUT"
    assert_eq "absent: warned once" "1" "$(grep -c 'WARNING: pytest-timeout' <<<"$BR_OUT")"
    assert_contains "absent: PYTEST_PLUGINS not set" "PYTEST_PLUGINS=
" "$env"
    assert_contains "absent: RC_PYTEST_DEFAULT_TIMEOUT not set" "RC_PYTEST_DEFAULT_TIMEOUT=
" "$env"

    sb="$(make_project pytest_timeout=none)"
    PT=absent adapter_argv "$sb" test
    bounded_run 20 "${A[@]}"
    assert_not_contains "none: no warning" "WARNING" "$BR_OUT"
    assert_contains "none: PYTEST_PLUGINS not set" "PYTEST_PLUGINS=
" "$(cat "$(layer "$sb" l1)/.env")"
}

test_validate_finding() {
    echo "TEST: validate: a missing pytest-timeout is a finding, unless pytest_timeout=none"
    local sb
    sb="$(make_project)"
    adapter_argv "$sb" validate
    bounded_run 20 "${A[@]}"
    assert_eq "present: exit 0" "0" "$BR_RC"
    PT=absent adapter_argv "$sb" validate
    bounded_run 20 "${A[@]}"
    assert_eq "absent: exit 1" "1" "$BR_RC"
    assert_contains "absent: the finding" "❌ pytest-timeout is not importable by python3" "$BR_OUT"
    assert_contains "absent: counted" "Validation failed: 1 issue(s)." "$BR_OUT"
    sb="$(make_project pytest_timeout=none)"
    PT=absent adapter_argv "$sb" validate
    bounded_run 20 "${A[@]}"
    assert_eq "none: exit 0" "0" "$BR_RC"
}

# ---- the pytest plugin ----

have_pytest() { python3 -c 'import pytest' >/dev/null 2>&1; }

test_plugin_stub_config() {
    echo "TEST: plugin: sets PYTEST_TIMEOUT only when pytest-timeout is loaded and no option, variable or ini value is set"
    if ! have_pytest; then
        echo "  SKIPPED: pytest is not importable by python3"
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi
    local out
    out="$(PYTHONPATH="$PLUGIN_DIR" python3 - <<'EOF'
import os
import pytest_default_timeout as p


class PM:
    def __init__(self, loaded):
        self.loaded = loaded

    def hasplugin(self, name):
        return self.loaded and name == "timeout"


class Config:
    def __init__(self, loaded=True, option=None, ini=""):
        self.pluginmanager = PM(loaded)
        self.option, self.ini = option, ini

    def getoption(self, name, default=None):
        assert name == "timeout"
        return self.option

    def getini(self, name):
        if not self.pluginmanager.loaded:
            raise ValueError("unknown configuration value: %r" % name)
        return self.ini


def case(label, config, env_before=None, limit="9"):
    os.environ.pop("PYTEST_TIMEOUT", None)
    os.environ.pop(p.LIMIT_VARIABLE, None)
    if env_before is not None:
        os.environ["PYTEST_TIMEOUT"] = env_before
    if limit is not None:
        os.environ[p.LIMIT_VARIABLE] = limit
    p.pytest_configure(config)
    print("%s=%s" % (label, os.environ.get("PYTEST_TIMEOUT", "<unset>")))


case("nothing_set", Config())
case("option_set", Config(option=5.0))
case("env_set", Config(), env_before="3")
case("ini_set", Config(ini="4"))
case("not_loaded", Config(loaded=False))
case("no_limit_variable", Config(), limit=None)
EOF
)"
    assert_contains "nothing set: the default" "nothing_set=9" "$out"
    assert_contains "--timeout given: left alone" "option_set=<unset>" "$out"
    assert_contains "PYTEST_TIMEOUT set: kept" "env_set=3" "$out"
    assert_contains "ini timeout set: left alone" "ini_set=<unset>" "$out"
    assert_contains "pytest-timeout not loaded: nothing, getini not read" "not_loaded=<unset>" "$out"
    assert_contains "no limit given by the adapter: nothing" "no_limit_variable=<unset>" "$out"
}

test_plugin_real_pytest_without_timeout_plugin() {
    echo "TEST: plugin: a real pytest with pytest-timeout not loaded runs normally (no INTERNALERROR)"
    if ! have_pytest; then
        echo "  SKIPPED: pytest is not importable by python3"
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi
    local d
    d="$(mktemp -d -p "$SANDBOX")"
    printf 'def test_ok():\n    assert True\n' >"$d/test_ok.py"
    printf '[pytest]\n' >"$d/pytest.ini"
    bounded_run 60 env -C "$d" PYTEST_PLUGINS=pytest_default_timeout PYTHONPATH="$PLUGIN_DIR" \
        RC_PYTEST_DEFAULT_TIMEOUT=5 python3 -m pytest -q -p no:cacheprovider -p no:timeout test_ok.py
    assert_eq "-p no:timeout: exit 0" "0" "$BR_RC"
    assert_not_contains "-p no:timeout: no INTERNALERROR" "INTERNALERROR" "$BR_OUT"
    assert_contains "-p no:timeout: the test ran" "1 passed" "$BR_OUT"
}

test_plugin_real_pytest_timeout() {
    echo "TEST: plugin: with a real pytest-timeout, a test with no limit gets the default and an ini limit is kept"
    if ! have_pytest || ! python3 -c 'import pytest_timeout' >/dev/null 2>&1; then
        echo "  SKIPPED: pytest-timeout is not importable by python3 (install python3-pytest-timeout to run this case)"
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi
    local d
    d="$(mktemp -d -p "$SANDBOX")"
    printf 'import time\n\ndef test_slow():\n    time.sleep(3)\n' >"$d/test_slow.py"
    printf '[pytest]\n' >"$d/pytest.ini"
    bounded_run 60 env -C "$d" PYTEST_PLUGINS=pytest_default_timeout PYTHONPATH="$PLUGIN_DIR${PYTHONPATH:+:$PYTHONPATH}" \
        RC_PYTEST_DEFAULT_TIMEOUT=1 python3 -m pytest -q -p no:cacheprovider test_slow.py
    assert_eq "no limit of its own: fails at the default" "1" "$BR_RC"
    assert_contains "no limit of its own: pytest-timeout's report" "Timeout" "$BR_OUT"
    printf '[pytest]\ntimeout = 10\n' >"$d/pytest.ini"
    bounded_run 60 env -C "$d" PYTEST_PLUGINS=pytest_default_timeout PYTHONPATH="$PLUGIN_DIR${PYTHONPATH:+:$PYTHONPATH}" \
        RC_PYTEST_DEFAULT_TIMEOUT=1 python3 -m pytest -q -p no:cacheprovider test_slow.py
    assert_eq "ini timeout = 10: kept, the test passes" "0" "$BR_RC"
}

check_no_strays() {
    echo "TEST: no process a fake started is left running"
    local f p left=""
    while IFS= read -r f; do
        p="$(cat "$f" 2>/dev/null)" || continue
        case "$f" in */leader.pid) continue ;; esac
        if [ -n "$p" ] && kill -0 "$p" 2>/dev/null; then
            left="$left $p($f)"
        fi
    done < <(find "$SANDBOX" -name '*.pid')
    assert_eq "no stray processes" "" "$left"
}

test_helper_timeout_obedient
test_helper_timeout_ignores_term
test_helper_exit_status_and_none
test_helper_normal_exit_clears_group
test_helper_signals
test_helper_second_signal_kills_at_once
test_verb_timeout_then_pass
test_verb_failure_is_not_a_timeout
test_verb_defaults_none_and_parent
test_verb_interrupts
test_verb_plugin_environment
test_validate_finding
test_plugin_stub_config
test_plugin_real_pytest_without_timeout_plugin
test_plugin_real_pytest_timeout
check_no_strays

echo ""
if [ "$SKIPPED" -gt 0 ]; then
    echo "=== SKIPPED: $SKIPPED case(s), each named above ==="
fi
echo "=== Results: ${PASS} passed, ${FAIL} failed, ${SKIPPED} skipped ==="
[[ $FAIL -eq 0 ]]
