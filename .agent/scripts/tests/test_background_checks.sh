#!/usr/bin/env bash
# Tests for the background-check runner, .agent/scripts/background_checks.sh
# (issue #644, part (a)): the settings it reads, the roots and their repo
# lists (through the real adapter dispatcher), the check contract (describe,
# run, exit codes, findings, measure, counts, skip reasons), the model and
# card pre-skips against a fake model server and a stub card command, the
# per-check and whole-run time limits, the lock, the result file (shape,
# atomic replacement, a removed check dropping out), the read-only
# backstop, and mark-wrong.
#
# Every fixture is synthetic, built under a mktemp sandbox: a sandbox
# workspace (a git repository with copies of the real scripts and project
# types), synthetic projects (alpha, tiered) and fixture checks written by
# the tests, plus the committed example check in
# .agent/scripts/tests/fixtures/background_checks/. No test needs a GPU, a
# model server (a Python http.server on an ephemeral port stands in), the
# network or systemd.
#
# Run: bash .agent/scripts/tests/test_background_checks.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"
EXAMPLE_CHECK="$SCRIPT_DIR/fixtures/background_checks/example"

unset AGENT_SETTINGS_FILE BG_CHECKS_DIR BG_FETCH BG_KILL_GRACE BG_START_FLOOR BG_TEST_SIGNAL_AFTER_WAIT BG_STOP_SNAPSHOT_CAP

# The tail of the backstop's reason (#706).
RERUN='; if another process (a pull, a merge) made the change, a re-run clears it'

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

# ---- Sandbox helpers ----

SANDBOX="$(mktemp -d)"
# Processes this suite started in the background and stops at exit, one
# "<pid> <mark>" entry each: the process was started with
# BG_TEST_LEFTOVER=<mark> in its environment (<mark> is its sandbox
# directory, a value no other process carries).
BG_PIDS=()
# True when <pid> is running and its environment holds exactly
# BG_TEST_LEFTOVER=<mark>. A pid bash has reaped and the system has given
# to another process (an unrelated one, the real nightly runner, a
# parallel run of this suite) fails it (#706).
has_mark() {  # <pid> <mark>
    [[ "$1" =~ ^[0-9]+$ ]] && [ -n "$2" ] \
        && grep -qzxF -- "BG_TEST_LEFTOVER=$2" "/proc/$1/environ" 2>/dev/null
}
# Drop <pid>'s entry from BG_PIDS: called once that process has been
# stopped and collected.
forget_bg_pid() {
    local e keep=()
    for e in "${BG_PIDS[@]-}"; do [ -n "$e" ] && [ "${e%% *}" != "$1" ] && keep+=("$e"); done
    BG_PIDS=(${keep[@]+"${keep[@]}"})
}
# Stop each process of the "<pid> <mark>" entries given (BG_PIDS when none
# are) that still carries its recorded mark.
stop_bg_pids() {
    local e p m entries=("$@")
    [ "$#" -gt 0 ] || entries=("${BG_PIDS[@]-}")
    for e in "${entries[@]}"; do
        [ -n "$e" ] || continue
        read -r p m <<< "$e"
        if has_mark "$p" "$m"; then kill "$p" 2>/dev/null || true; fi
    done
}
cleanup() {
    stop_bg_pids
    rm -rf "$SANDBOX"
}
trap cleanup EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

# A sandbox: <dir>/ws (the workspace, a git repository with copies of the
# real scripts and both project types), <dir>/checks (BG_CHECKS_DIR),
# <dir>/store (background_results, not created). Prints <dir>.
make_sandbox() {
    local d ws
    d="$(mktemp -d -p "$SANDBOX")"
    ws="$d/ws"
    mkdir -p "$ws/.agent/project_types" "$ws/.agent/projects.d" "$d/checks"
    cp -r "$REAL_ROOT/.agent/scripts" "$ws/.agent/scripts"
    rm -rf "$ws/.agent/scripts/tests"
    cp -r "$REAL_ROOT/.agent/project_types/single_project" "$REAL_ROOT/.agent/project_types/ros2_colcon" \
        "$ws/.agent/project_types/"
    printf '.agent/projects.local\n.agent/projects.d/\n.agent/settings.local\n' > "$ws/.gitignore"
    gitq -C "$ws" init --quiet
    gitq -C "$ws" add -A
    gitq -C "$ws" commit --quiet -m sandbox
    cp "$EXAMPLE_CHECK" "$d/checks/example"
    echo "$d"
}

# settings <dir> <key=value>... : write the workspace's settings file
# (background_results=<dir>/store first unless the first argument is
# --no-store).
settings() {
    local d="$1"; shift
    local f="$d/ws/.agent/settings.local"
    if [ "${1:-}" = --no-store ]; then
        shift; : > "$f"
    else
        echo "background_results=$d/store" > "$f"
    fi
    local kv
    for kv in "$@"; do echo "$kv" >> "$f"; done
}

# A check <name> in <dir>/checks: its describe prints <describe> (\n
# escapes), its run runs <body>.
mkcheck() {
    local d="$1" name="$2" describe="$3" body="$4"
    cat > "$d/checks/$name" <<EOF
#!/usr/bin/env bash
case "\$1" in
    describe) printf '$describe' ;;
    run)
$body
        ;;
    *) exit 64 ;;
esac
EOF
    chmod +x "$d/checks/$name"
}

# A single_project project <name> with a one-commit repository; prints its path.
make_single_project() {
    local d="$1" name="$2" checks="$3" p
    p="$d/projects/$name"
    mkdir -p "$p"
    echo "readme" > "$p/README"
    gitq -C "$p" init --quiet
    gitq -C "$p" add -A
    gitq -C "$p" commit --quiet -m init
    echo "$name single_project $p" >> "$d/ws/.agent/projects.local"
    echo "background_checks=$checks" > "$d/ws/.agent/projects.d/$name"
    echo "$p"
}

# A ros2_colcon project "tiered" (the test_ros2_colcon.sh fixture shape):
# layers l1, l2, with package repos created as git repos when <populate>
# is 1. Prints its path.
make_colcon_project() {
    local d="$1" checks="$2" populate="$3" proj mdir
    proj="$d/projects/tiered"
    mdir="$proj/configs/manifest"
    mkdir -p "$mdir/repos" "$d/rosroot/fakefox"
    echo 'export SOURCED_LAYERS="base"' > "$d/rosroot/fakefox/setup.bash"
    printf 'l1\nl2\n' > "$mdir/layers.txt"
    printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: fakefox\n' > "$mdir/bootstrap.yaml"
    printf 'repositories:\n  pkg_a:\n    type: git\n    url: file:///nonexistent/pkg_a.git\n    version: fakefox\n  pkg_b:\n    type: git\n    url: file:///nonexistent/pkg_b.git\n    version: fakefox\n' > "$mdir/repos/l1.repos"
    printf 'repositories:\n  pkg_c:\n    type: git\n    url: file:///nonexistent/pkg_c.git\n    version: fakefox\n' > "$mdir/repos/l2.repos"
    if [ "$populate" = 1 ]; then
        local layer pkg dir
        for pkg in l1:pkg_a l1:pkg_b l2:pkg_c; do
            layer="${pkg%%:*}"; dir="$proj/layers/main/${layer}_ws/src/${pkg#*:}"
            mkdir -p "$dir"
            echo x > "$dir/file"
            gitq -C "$dir" init --quiet
            gitq -C "$dir" add -A
            gitq -C "$dir" commit --quiet -m init
        done
    fi
    echo "tiered ros2_colcon $proj" >> "$d/ws/.agent/projects.local"
    echo "background_checks=$checks" > "$d/ws/.agent/projects.d/tiered"
    echo "$proj"
}

# Run the sandbox's runner from its workspace; extra environment through
# the caller (VAR=value bg ...).
bg() {
    local d="$1"; shift
    (cd "$d/ws" && BG_CHECKS_DIR="$d/checks" ROS_ROOT_DIR="$d/rosroot" \
        "$d/ws/.agent/scripts/background_checks.sh" "$@")
}

# jq over a root's results.json.
res() {
    local d="$1" root="$2" filter="$3"
    jq -r "$filter" "$d/store/$root/results.json" 2>&1
}

# status and reason of one check, as "<status>: <reason>".
st() { res "$1" "$2" ".checks[\"$3\"] | \"\(.status): \(.reason)\""; }

# A fake model server answering GET /api/tags with the models given (one
# name per line). Sets FAKE_URL. Called in the test's own shell (never in
# $(...), which would wait for the server to close its output).
FAKE_URL=""
start_fake_model() {
    local d="$1" models="$2" portfile
    portfile="$d/port"
    printf '%s\n' "$models" > "$d/models"
    env BG_TEST_LEFTOVER="$d" python3 - "$d/models" "$portfile" >/dev/null 2>&1 <<'PY' &
import http.server, json, sys
models_file, portfile = sys.argv[1], sys.argv[2]
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/api/tags":
            names = [l.strip() for l in open(models_file) if l.strip()]
            body = json.dumps({"models": [{"name": n, "model": n} for n in names]}).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_response(404); self.end_headers()
    def log_message(self, *a):
        pass
s = http.server.HTTPServer(("127.0.0.1", 0), H)
open(portfile + ".tmp", "w").write(str(s.server_address[1]))
import os; os.rename(portfile + ".tmp", portfile)
s.serve_forever()
PY
    BG_PIDS+=("$! $d")
    for _ in $(seq 1 100); do [ -s "$portfile" ] && break; sleep 0.1; done
    FAKE_URL="http://127.0.0.1:$(cat "$portfile")"
}

# ---- Settings and roots ----

test_nothing_switched_on() {
    echo "TEST: nothing switched on: exit 0, no result files"
    local d out rc=0
    d="$(make_sandbox)"
    settings "$d"
    out="$(bg "$d" run 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "no root directory in the store" "" "$(cd "$d/store" && ls)"
}

test_absent_store_key() {
    echo "TEST: background_results absent: exit 2, names the key"
    local d out rc=0
    d="$(make_sandbox)"
    settings "$d" --no-store background_checks=example
    out="$(bg "$d" run 2>&1)" || rc=$?
    assert_eq "exit 2" "2" "$rc"
    assert_contains "names the key" "background_results is not set" "$out"
}

test_store_created() {
    echo "TEST: background_results names a directory that does not exist yet: created, the run goes on"
    local d rc=0
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    [ ! -e "$d/store" ] || echo "  (store existed beforehand)"
    bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "the workspace's example check ran" "ran: " "$(st "$d" _workspace example)"
}

test_none_values() {
    echo "TEST: background_checks=none for the workspace and a project: nothing run"
    local d
    d="$(make_sandbox)"
    settings "$d" background_checks=none
    make_single_project "$d" alpha none >/dev/null
    bg "$d" run >/dev/null 2>&1
    assert_eq "no root directory in the store" "" "$(cd "$d/store" && ls)"
}

test_workspace_bad_name() {
    echo "TEST: the workspace's background_checks with a bad word: failed: bad check name, the others run"
    local d
    d="$(make_sandbox)"
    settings "$d" "background_checks=Bad example ../escape"
    bg "$d" run >/dev/null 2>&1
    assert_eq "Bad" "failed: bad check name" "$(st "$d" _workspace Bad)"
    assert_eq "../escape" "failed: bad check name" "$(st "$d" _workspace ../escape)"
    assert_eq "example still ran" "ran: " "$(st "$d" _workspace example)"
}

test_malformed_project_file_and_registry() {
    echo "TEST: a project's malformed settings file skips that root only; a malformed registry is exit 2"
    local d out rc=0
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    make_single_project "$d" alpha example >/dev/null
    make_single_project "$d" beta example >/dev/null
    echo "bogus=1" >> "$d/ws/.agent/projects.d/beta"
    out="$(bg "$d" run 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "beta named on stderr" "project 'beta'" "$out"
    assert_eq "alpha ran" "ran: " "$(st "$d" alpha example)"
    assert_eq "no file for beta" "no" "$([ -e "$d/store/beta" ] && echo yes || echo no)"
    echo "not a valid line at all" >> "$d/ws/.agent/projects.local"
    rc=0; out="$(bg "$d" run 2>&1)" || rc=$?
    assert_eq "malformed registry: exit 2" "2" "$rc"
    assert_contains "says the registry is malformed" "is malformed" "$out"
}

# ---- The contract ----

test_one_root_many_outcomes() {
    echo "TEST: one root, each outcome: ran with findings, ran with none, skipped, failed, missing, not executable"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" failer 'needs:\n' '        echo "line one" >&2; for i in 1 2 3 4 5 6; do echo "err $i" >&2; done; exit 1'
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    mkcheck "$d" skipper 'needs:\n' '        echo "no items" > "$BG_OUT/reason"; exit 75'
    mkcheck "$d" noexec 'needs:\n' '        exit 0'
    chmod -x "$d/checks/noexec"
    mkcheck "$d" measured 'needs:\n' '        echo "{\"id\":\"x#1\",\"title\":\"t\",\"summary\":\"s\",\"verdict\":\"v\",\"evidence\":[],\"first_seen\":\"2026-12-02\"}" > "$BG_OUT/findings.jsonl"
        echo "{\"shown\":1,\"marked_wrong\":0,\"closed_after\":0}" > "$BG_OUT/measure.json"
        echo "{\"items\":3}" > "$BG_OUT/counts.json"; exit 0'
    mkcheck "$d" badout 'needs:\n' '        echo "not json" > "$BG_OUT/findings.jsonl"; exit 0'
    settings "$d" "background_checks=failer example nothing skipper missing noexec measured badout"
    bg "$d" run >/dev/null 2>&1
    local reason
    reason="$(res "$d" _workspace '.checks.failer.reason')"
    assert_eq "failer: failed" "failed" "$(res "$d" _workspace '.checks.failer.status')"
    assert_eq "failer: exit code and the last five stderr lines" "exit 1: err 2
err 3
err 4
err 5
err 6" "$reason"
    assert_eq "example ran after the failure" "ran: " "$(st "$d" _workspace example)"
    assert_eq "example: one finding, the workspace repo" "repo:ws" "$(res "$d" _workspace '.checks.example.findings[0].id')"
    assert_eq "example: its counts" "1" "$(res "$d" _workspace '.checks.example.counts.runs')"
    assert_eq "nothing: ran" "ran: " "$(st "$d" _workspace nothing)"
    assert_eq "nothing: empty findings" "0" "$(res "$d" _workspace '.checks.nothing.findings | length')"
    assert_eq "skipper: skipped with its reason" "skipped: no items" "$(st "$d" _workspace skipper)"
    assert_eq "missing: failed: no such check" "failed: no such check" "$(st "$d" _workspace missing)"
    assert_contains "noexec: failed: not executable" "failed: not executable" "$(st "$d" _workspace noexec)"
    assert_eq "measured: measure kept" "1" "$(res "$d" _workspace '.checks.measured.measure.shown')"
    assert_eq "measured: counts kept" "3" "$(res "$d" _workspace '.checks.measured.counts.items')"
    assert_contains "badout: failed, names the file" "failed: findings.jsonl is not one JSON object per line" "$(st "$d" _workspace badout)"
    # The state directory is kept between runs.
    bg "$d" run >/dev/null 2>&1
    assert_eq "example's state kept: second run counts 2" "2" "$(res "$d" _workspace '.checks.example.counts.runs')"
}

test_model_and_card() {
    echo "TEST: model and card pre-skips: unset, not installed, installed; card busy; card command broken, missing, no number; none"
    local d url
    local -a pdirs=()
    d="$(make_sandbox)"
    mkcheck "$d" modelcheck 'needs: model\ntimeout: 30\n' '        echo "{\"id\":\"m\",\"title\":\"t\",\"summary\":\"$BG_MODEL@$BG_MODEL_URL\",\"verdict\":\"v\",\"evidence\":[],\"first_seen\":\"2026-12-02\"}" > "$BG_OUT/findings.jsonl"'
    mkcheck "$d" cardcheck 'needs: card\n' '        exit 0'
    mkcheck "$d" plain 'needs:\n' '        exit 0'
    printf '#!/bin/sh\necho 5\n' > "$d/idle"; printf '#!/bin/sh\necho 3\necho 85\n' > "$d/busy"
    printf '#!/bin/sh\necho "no card here" >&2\nexit 9\n' > "$d/broken"
    chmod +x "$d/idle" "$d/busy" "$d/broken"
    start_fake_model "$d" "other:7b
m1:latest"
    url="$FAKE_URL"

    settings "$d" "background_checks=modelcheck plain" "background_card_command=$d/idle" "background_model_url=$url"
    bg "$d" run >/dev/null 2>&1
    assert_eq "no model set" "skipped: no model set" "$(st "$d" _workspace modelcheck)"
    assert_eq "a check that needs nothing still runs" "ran: " "$(st "$d" _workspace plain)"

    settings "$d" "background_checks=modelcheck" "background_card_command=$d/idle" "background_model_url=$url" background_model=m2
    bg "$d" run >/dev/null 2>&1
    assert_eq "model not installed" "skipped: model m2 not installed" "$(st "$d" _workspace modelcheck)"

    settings "$d" "background_checks=modelcheck" "background_card_command=$d/idle" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "installed (m1 matches m1:latest): ran" "ran: " "$(st "$d" _workspace modelcheck)"
    assert_eq "the check got the model and its URL" "m1@$url" "$(res "$d" _workspace '.checks.modelcheck.findings[0].summary')"
    assert_eq "the card reading is recorded" "5%" "$(res "$d" _workspace '.checks.modelcheck.card')"

    settings "$d" "background_checks=modelcheck cardcheck plain" "background_card_command=$d/busy" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "card busy skips a model check (highest reading)" "skipped: card busy (85%)" "$(st "$d" _workspace modelcheck)"
    assert_eq "card busy skips a card check" "skipped: card busy (85%)" "$(st "$d" _workspace cardcheck)"
    assert_eq "card busy leaves a plain check alone" "ran: " "$(st "$d" _workspace plain)"

    settings "$d" "background_checks=cardcheck" "background_card_command=$d/broken"
    bg "$d" run >/dev/null 2>&1
    assert_eq "a broken card command is not busy" "ran: " "$(st "$d" _workspace cardcheck)"
    assert_contains "and the result says the probe failed" "card probe failed (exit 9): no card here" "$(res "$d" _workspace '.checks.cardcheck.card')"

    # A model check is skipped when the probe ran and failed (issue #717): a
    # GPU with no driver, no nvidia-smi, or no number. Card-only still runs.
    printf '#!/bin/sh\necho "no number here"\n' > "$d/nonumber"; chmod +x "$d/nonumber"
    settings "$d" "background_checks=modelcheck cardcheck" "background_card_command=$d/broken" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "a failing probe skips a model check, its first line the reason" "skipped: card not usable (exit 9): no card here" "$(st "$d" _workspace modelcheck)"
    assert_eq "the probe's note is still recorded" "card probe failed (exit 9): no card here" "$(res "$d" _workspace '.checks.modelcheck.card')"
    assert_eq "the card-only check still runs" "ran: " "$(st "$d" _workspace cardcheck)"

    settings "$d" "background_checks=modelcheck" "background_card_command=$d/no-such-probe" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_contains "a probe command that does not exist (exit 127) skips a model check" "skipped: card not usable (exit 127)" "$(st "$d" _workspace modelcheck)"
    assert_contains "exit 127 names the way back, before the probe's own words" "skipped: card not usable (exit 127): set background_card_command=none to run without a probe; " "$(st "$d" _workspace modelcheck)"

    # Exit 127 with a long diagnostic: the way back comes first, so the
    # sit-rep's 300-character cut of the reason still shows it.
    printf '#!/bin/sh\nyes z | tr -d "\\n" | head -c 5000 >&2\nexit 127\n' > "$d/gone"; chmod +x "$d/gone"
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/gone" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    local reason
    reason="$(st "$d" _workspace modelcheck)"
    assert_contains "exit 127, long diagnostic: the way back within the first 300 characters" "card not usable (exit 127): set background_card_command=none to run without a probe; zzz" "${reason:0:300}"

    # A probe that fails saying nothing: the reason says so, never a bare ": ".
    printf '#!/bin/sh
exit 3
' > "$d/silent"; chmod +x "$d/silent"
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/silent" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "a silent failing probe: no output" "skipped: card not usable (exit 3): no output" "$(st "$d" _workspace modelcheck)"

    # Blank lines first: the reason is the first line that is not blank,
    # from stdout, else from stderr.
    printf '#!/bin/sh\necho\necho "   "\necho "driver gone"\nexit 4\n' > "$d/blankout"; chmod +x "$d/blankout"
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/blankout" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "blank stdout lines first: the first non-blank line" "skipped: card not usable (exit 4): driver gone" "$(st "$d" _workspace modelcheck)"
    printf '#!/bin/sh\necho\necho >&2\nprintf "no device" >&2\nexit 5\n' > "$d/blankerr"; chmod +x "$d/blankerr"
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/blankerr" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "blank stdout, blank stderr line first: stderr's first non-blank line" "skipped: card not usable (exit 5): no device" "$(st "$d" _workspace modelcheck)"

    # The default: background_card_command unset probes with nvidia-smi; on a
    # PATH without it the model check is skipped (exit 127). The PATH is a
    # farm of links to every command on the real PATH but nvidia-smi, the
    # first of each name as PATH finds it. Only absolute entries: a relative
    # one (".", ".venv/bin") would give links that point nowhere from the
    # farm, and the runner does not run from here anyway.
    local pdir f
    mkdir -p "$d/nonv"
    IFS=: read -r -a pdirs <<< "$PATH"
    for pdir in "${pdirs[@]}"; do
        case "$pdir" in /*) ;; *) continue ;; esac
        [ -d "$pdir" ] || continue
        for f in "$pdir"/*; do
            [ -x "$f" ] && [ ! -d "$f" ] || continue
            [ "${f##*/}" = nvidia-smi ] && continue
            # -L too: a link already made whose target is gone still holds
            # the name.
            if [ -e "$d/nonv/${f##*/}" ] || [ -L "$d/nonv/${f##*/}" ]; then continue; fi
            ln -s "$f" "$d/nonv/${f##*/}"
        done
    done
    settings "$d" "background_checks=modelcheck cardcheck" "background_model_url=$url" background_model=m1
    PATH="$d/nonv" bg "$d" run >/dev/null 2>&1
    assert_contains "unset card command, no nvidia-smi: the model check is skipped" "skipped: card not usable (exit 127)" "$(st "$d" _workspace modelcheck)"
    assert_contains "and the reason names the way back" "set background_card_command=none" "$(st "$d" _workspace modelcheck)"
    assert_eq "unset, no nvidia-smi: the card-only check still runs" "ran: " "$(st "$d" _workspace cardcheck)"

    settings "$d" "background_checks=modelcheck" "background_card_command=$d/nonumber" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "a probe printing no number skips a model check" "skipped: card not usable: no number in its output" "$(st "$d" _workspace modelcheck)"

    # none: no probe runs, the card is taken as not busy, model checks run.
    settings "$d" "background_checks=modelcheck cardcheck" "background_card_command=none" "background_model_url=$url" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_eq "background_card_command=none: the model check runs" "ran: " "$(st "$d" _workspace modelcheck)"
    assert_eq "none: the card-only check runs" "ran: " "$(st "$d" _workspace cardcheck)"
    assert_eq "none: the note says the probe is off" "card probe off (background_card_command=none)" "$(res "$d" _workspace '.checks.modelcheck.card')"

    settings "$d" "background_checks=modelcheck" "background_card_command=$d/idle" "background_model_url=http://127.0.0.1:9" background_model=m1
    bg "$d" run >/dev/null 2>&1
    assert_contains "no server answering: skipped, names the URL" "skipped: model server not answering at http://127.0.0.1:9" "$(st "$d" _workspace modelcheck)"
}

# ---- Time limits ----

test_check_timeout() {
    echo "TEST: a check cut by its own timeout: failed: timeout after <n>s"
    local d t0 took
    d="$(make_sandbox)"
    mkcheck "$d" slow 'needs:\ntimeout: 2\n' '        sleep 30'
    settings "$d" "background_checks=slow example"
    t0="$(date +%s)"
    BG_KILL_GRACE=2 bg "$d" run >/dev/null 2>&1
    took=$(( $(date +%s) - t0 ))
    assert_eq "slow: timeout" "failed: timeout after 2s" "$(st "$d" _workspace slow)"
    assert_eq "example ran after it" "ran: " "$(st "$d" _workspace example)"
    assert_eq "cut near 2 s (took ${took}s)" "yes" "$([ "$took" -lt 15 ] && echo yes || echo no)"
}

test_run_limit_skips_later_checks() {
    echo "TEST: whole-run limit: a check is not started with under 60 s left (after its kill grace, the sweep's grace and the snapshot's share)"
    local d
    d="$(make_sandbox)"
    # Limit 160: at the start 160 less the check's 30 s kill grace, the
    # sweep's 30 s and the 33 s kept back for the second snapshot (its 3 s
    # share and the 30 s grace) is 67 >= 60, so `first` starts; it takes
    # 12 s, leaving `second` about 67-12=55 < 60, so `second` is not
    # started.
    mkcheck "$d" first 'needs:\n' '        sleep 12'
    mkcheck "$d" second 'needs:\n' '        exit 0'
    settings "$d" "background_checks=first second" background_run_limit=160
    bg "$d" run >/dev/null 2>&1
    assert_eq "first ran" "ran: " "$(st "$d" _workspace first)"
    assert_eq "second skipped" "skipped: run time limit reached" "$(st "$d" _workspace second)"
}

test_budget_counts_the_sweep() {
    echo "TEST: a check's BG_DEADLINE leaves room for its own kill grace and the sweep of its leftovers (the runner's grace), not only the first"
    local d left
    d="$(make_sandbox)"
    mkcheck "$d" teller 'needs:\ntimeout: 3600\ngrace: 5\n' '        echo $(( BG_DEADLINE - $(date +%s) )) > "$BG_STATE/left"'
    settings "$d" background_checks=teller background_run_limit=200
    BG_KILL_GRACE=20 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1
    left="$(cat "$d/store/_workspace/state/teller/left" 2>/dev/null || echo 0)"
    # 200 less the check's 5 s, the sweep's 20 s and the second snapshot's
    # share and grace (20 s and a few): about 150. Without the sweep
    # counted it would be about 170.
    assert_eq "the time given is about 150 s (${left}s)" "yes" "$([ "$left" -ge 135 ] && [ "$left" -le 158 ] && echo yes || echo no)"
}

test_deadline_inside_a_check() {
    echo "TEST: the deadline falls inside a check: cut near the limit, failed: run time limit reached, file written"
    local d t0 took
    d="$(make_sandbox)"
    mkcheck "$d" long 'needs:\ntimeout: 3600\n' '        sleep 100'
    mkcheck "$d" after 'needs:\n' '        exit 0'
    make_single_project "$d" alpha after >/dev/null
    # A limit of 15 s, not less: the time before `long` starts (listing
    # the roots, the first snapshot, describe) comes out of it, and under
    # load a limit of 6 s left `long` under its 1 s floor (skipped, not
    # cut). `long` still sleeps far past the limit, and the run must still
    # end within 3 s of it.
    local limit=15
    settings "$d" "background_checks=long after" background_run_limit=$limit
    t0="$(date +%s)"
    BG_KILL_GRACE=1 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1
    took=$(( $(date +%s) - t0 ))
    assert_eq "long: cut by the run limit" "failed: run time limit reached" "$(st "$d" _workspace long)"
    assert_eq "after: not started" "skipped: run time limit reached" "$(st "$d" _workspace after)"
    assert_eq "the next root still gets its file" "skipped: run time limit reached" "$(st "$d" alpha after)"
    assert_eq "the run ended near its limit (took ${took}s)" "yes" "$([ "$took" -le $((limit + 3)) ] && echo yes || echo no)"
}

# ---- No fetch ----

test_runner_does_not_fetch() {
    echo "TEST: the runner fetches nothing (#700): no ssh call for an ssh origin, origin's refs unchanged, no BG_FETCH"
    local d before
    d="$(make_sandbox)"
    mkdir -p "$d/bin"
    printf '#!/bin/sh\n: > "%s/ssh_ran"\nexit 255\n' "$d" > "$d/bin/ssh"
    chmod +x "$d/bin/ssh"
    gitq -C "$d/ws" remote add origin "ssh://git@example.invalid/x.git"
    gitq -C "$d/ws" update-ref refs/remotes/origin/main HEAD
    mkcheck "$d" fetchseen 'needs:\ntimeout: 60\n' '        printf "%s\n" "${BG_FETCH-unset}" > "$BG_STATE/fetch"'
    settings "$d" "background_checks=fetchseen"
    before="$(git -C "$d/ws" for-each-ref)"
    PATH="$d/bin:$PATH" bg "$d" run >/dev/null 2>&1
    assert_eq "the check ran" "ran: " "$(st "$d" _workspace fetchseen)"
    assert_eq "no ssh call" "no" "$([ -e "$d/ssh_ran" ] && echo yes || echo no)"
    assert_eq "refs unchanged" "$before" "$(git -C "$d/ws" for-each-ref)"
    assert_eq "no FETCH_HEAD" "no" "$([ -e "$d/ws/.git/FETCH_HEAD" ] && echo yes || echo no)"
    assert_eq "no BG_FETCH in the check's environment" "unset" "$(cat "$d/store/_workspace/state/fetchseen/fetch" 2>&1)"
}

test_runner_drops_test_suite_hooks() {
    echo "TEST: the test_suite check's test-only hooks (BG_TEST_SUITE_CMD, BG_TEST_SUITE_URL) never reach a check from the runner"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" hookseen 'needs:\ntimeout: 60\n' '        printf "%s|%s\n" "${BG_TEST_SUITE_CMD-unset}" "${BG_TEST_SUITE_URL-unset}" > "$BG_STATE/hooks"'
    settings "$d" "background_checks=hookseen"
    BG_TEST_SUITE_CMD="/bin/true" BG_TEST_SUITE_URL="file:///elsewhere.git" bg "$d" run >/dev/null 2>&1
    assert_eq "the check ran" "ran: " "$(st "$d" _workspace hookseen)"
    assert_eq "both unset in the check" "unset|unset" "$(cat "$d/store/_workspace/state/hookseen/hooks" 2>&1)"
}

# ---- Lock ----

test_lock_held() {
    echo "TEST: lock held: a second run exits 0, says so and writes nothing"
    local d out rc=0
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    mkdir -p "$d/store"
    # The holder is the process recorded: the subshell becomes sleep (env
    # execs it, so the pid and fd 8 stay), which holds the lock itself. It
    # carries BG_TEST_LEFTOVER=<sandbox dir>, so it is stopped by that mark
    # and never by a bare pid bash may already have reaped (#706).
    ( exec 8>"$d/store/.lock"; flock 8; exec env BG_TEST_LEFTOVER="$d" sleep 30 ) &
    local holder=$!
    echo "$holder" > "$d/holder.pid"
    BG_PIDS+=("$holder $d")
    for _ in $(seq 1 50); do flock -n "$d/store/.lock" true 2>/dev/null || break; sleep 0.1; done
    out="$(bg "$d" run 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_contains "says already running" "already running" "$out"
    assert_eq "no result written" "no" "$([ -e "$d/store/_workspace" ] && echo yes || echo no)"
    # Stopping the holder frees the lock: no child of it is left holding it.
    assert_eq "the holder is found by its mark and stopped" "1" "$(stop_leftover "$d/holder.pid" "$d")"
    wait "$holder" 2>/dev/null || true
    # Collected now, so its pid may be reused: the exit cleanup must not
    # signal it.
    forget_bg_pid "$holder"
    assert_eq "the holder's process was the one holding the lock" "free" \
        "$(flock -n "$d/store/.lock" true 2>/dev/null && echo free || echo held)"
}

test_exit_cleanup_matches_the_mark() {
    echo "TEST: the exit cleanup signals a BG_PIDS entry only while its process carries the recorded mark (#706)"
    local d pid kpid
    d="$(make_sandbox)"
    # One process recorded under another mark than it carries (a reused
    # pid), one under its own.
    env BG_TEST_LEFTOVER="$d/foreign" sleep 30 </dev/null >/dev/null 2>&1 &
    pid=$!
    env BG_TEST_LEFTOVER="$d/own" sleep 30 </dev/null >/dev/null 2>&1 &
    kpid=$!
    # Recorded under their own marks too, so an interrupt stops them.
    BG_PIDS+=("$pid $d/foreign" "$kpid $d/own")
    for _ in $(seq 1 50); do has_mark "$pid" "$d/foreign" && has_mark "$kpid" "$d/own" && break; sleep 0.1; done
    stop_bg_pids "$pid $d/recorded" "$kpid $d/own"
    for _ in $(seq 1 50); do has_mark "$kpid" "$d/own" || break; sleep 0.1; done
    assert_eq "a different mark: left alive" "yes" "$(has_mark "$pid" "$d/foreign" && echo yes || echo no)"
    assert_eq "the recorded mark: stopped" "no" "$(has_mark "$kpid" "$d/own" && echo yes || echo no)"
    # Stopped by its own mark before both are collected.
    stop_bg_pids "$pid $d/foreign"
    wait "$pid" "$kpid" 2>/dev/null || true
    forget_bg_pid "$pid"
    forget_bg_pid "$kpid"
}

# ---- The result file ----

test_result_shape_and_dropout() {
    echo "TEST: result file: the documented shape; a check removed from the settings drops out"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    settings "$d" "background_checks=example nothing missing"
    bg "$d" run >/dev/null 2>&1
    assert_eq "shape" "true" "$(res "$d" _workspace '
        .schema == 1 and .root == "_workspace"
        and (.started | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}[+-][0-9]{2}:[0-9]{2}$"))
        and (.finished | type) == "string"
        and (.checks | type) == "object"
        and all(.checks[]; (.status | IN("ran", "skipped", "failed"))
            and (.reason | type) == "string" and (.started | type) == "string"
            and (.seconds | type) == "number" and (.findings | type) == "array"
            and (.counts | type) == "object")
        and all(.checks.example.findings[]; has("id") and has("title") and has("verdict")
            and has("summary") and (.evidence | type) == "array" and has("first_seen"))')"
    settings "$d" "background_checks=example"
    bg "$d" run >/dev/null 2>&1
    assert_eq "only example left" "example" "$(res "$d" _workspace '.checks | keys | join(" ")')"
}

test_result_atomic() {
    echo "TEST: result file: a runner killed before the rename leaves the old file whole; the next run cleans up"
    local d before rc=0
    d="$(make_sandbox)"
    settings "$d" "background_checks=example"
    bg "$d" run >/dev/null 2>&1
    before="$(cksum < "$d/store/_workspace/results.json")"
    mkdir -p "$d/killbin"
    cat > "$d/killbin/mv" <<'EOF'
#!/usr/bin/env bash
# Kill the runner (the caller) when it renames a results file into place.
case "${@: -1}" in
    */results.json) kill -KILL "$PPID"; exit 1 ;;
esac
exec /bin/mv "$@"
EOF
    chmod +x "$d/killbin/mv"
    PATH="$d/killbin:$PATH" bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "the runner was killed" "137" "$rc"
    assert_eq "old file unchanged" "$before" "$(cksum < "$d/store/_workspace/results.json")"
    assert_eq "a temporary file was left" "1" "$(find "$d/store/_workspace" -name '.results.json.tmp.*' | wc -l)"
    bg "$d" run >/dev/null 2>&1
    assert_eq "the next run removed it" "0" "$(find "$d/store/_workspace" -name '.results.json.tmp.*' | wc -l)"
    # The killed run had run the check (its state counted it) before the kill.
    assert_eq "and replaced the file" "3" "$(res "$d" _workspace '.checks.example.counts.runs')"
}

test_only_check_keeps_others() {
    echo "TEST: run --check <name> replaces that check's entry and keeps the others"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    settings "$d" "background_checks=example nothing"
    bg "$d" run >/dev/null 2>&1
    bg "$d" run --check example >/dev/null 2>&1
    assert_eq "example run again" "2" "$(res "$d" _workspace '.checks.example.counts.runs')"
    assert_eq "nothing kept" "ran: " "$(st "$d" _workspace nothing)"
}

test_dry_run() {
    echo "TEST: --dry-run lists roots, repos and checks and writes nothing"
    local d out p
    d="$(make_sandbox)"
    settings "$d" "background_checks=example missing"
    p="$(make_single_project "$d" alpha example)"
    out="$(bg "$d" run --dry-run 2>&1)"
    assert_contains "the workspace root" "root _workspace ($d/ws)" "$out"
    assert_contains "alpha's repo" "repo alpha:$p" "$out"
    assert_contains "a missing check" "check missing: no such check" "$out"
    assert_eq "no store created" "no" "$([ -e "$d/store" ] && echo yes || echo no)"
}

test_describe_sees_the_root() {
    echo "TEST: describe gets BG_ROOT_NAME, BG_ROOT_PATH and BG_WORKSPACE (run, dry-run and mark-wrong), so its timeout may be the root's"
    local d p out rc
    d="$(make_sandbox)"
    cat > "$d/checks/rootseer" <<EOF
#!/usr/bin/env bash
case "\$1" in
    describe)
        printf 'describe root=%s path=%s ws=%s\n' "\${BG_ROOT_NAME-unset}" "\${BG_ROOT_PATH-unset}" "\${BG_WORKSPACE-unset}" >> '$d/seen'
        t=5; [ "\${BG_ROOT_NAME:-}" = alpha ] && t=7
        printf 'needs:\ntimeout: %s\nmark_wrong: yes\nsummary: root %s\n' "\$t" "\${BG_ROOT_NAME-unset}" ;;
    run) printf '%s\n' "\$(( BG_DEADLINE - \$(date +%s) ))" > "\$BG_STATE/left" ;;
    mark-wrong) exit 0 ;;
    *) exit 64 ;;
esac
EOF
    chmod +x "$d/checks/rootseer"
    settings "$d" background_checks=rootseer
    p="$(make_single_project "$d" alpha rootseer)"
    out="$(bg "$d" run --dry-run 2>&1)"
    assert_contains "dry-run: the workspace's describe names it" "check rootseer: $d/checks/rootseer (needs: nothing; timeout 5s; grace 30s) root _workspace" "$out"
    assert_contains "dry-run: alpha's describe names alpha" "(needs: nothing; timeout 7s; grace 30s) root alpha" "$out"
    : > "$d/seen"
    bg "$d" run >/dev/null 2>&1
    assert_contains "run: the workspace's describe saw its root" "describe root=_workspace path=$d/ws ws=$d/ws" "$(cat "$d/seen")"
    assert_contains "run: alpha's describe saw alpha" "describe root=alpha path=$p ws=$d/ws" "$(cat "$d/seen")"
    assert_eq "run: alpha's check was given its own timeout" "yes" \
        "$(v="$(cat "$d/store/alpha/state/rootseer/left" 2>/dev/null || echo 99)"; [ "$v" -le 7 ] && [ "$v" -ge 5 ] && echo yes || echo no)"
    : > "$d/seen"
    rc=0; out="$(bg "$d" mark-wrong alpha rootseer x 2>&1)" || rc=$?
    assert_eq "mark-wrong: exit 0" "0" "$rc"
    assert_contains "mark-wrong: describe saw alpha" "describe root=alpha path=$p ws=$d/ws" "$(cat "$d/seen")"
}

test_check_grace() {
    echo "TEST: describe's grace: replaces the runner's for the check's own kill and a stop's wait; clamped to 90; leftovers keep the runner's"
    local d t0 took out rc
    # The check ignores TERM: cut at its 2 s timeout, KILLed 4 s later (its
    # grace), not 1 s later (the runner's).
    d="$(make_sandbox)"
    mkcheck "$d" stubborn 'needs:\ntimeout: 2\ngrace: 4\n' "        trap '' TERM; env BG_TEST_LEFTOVER='$d' sleep 30 & echo \$! > '$d/w.pid'; wait; wait"
    settings "$d" background_checks=stubborn
    t0="$(date +%s)"
    BG_KILL_GRACE=1 bg "$d" run >/dev/null 2>&1
    took=$(( $(date +%s) - t0 ))
    assert_eq "cut by its timeout" "failed: timeout after 2s" "$(st "$d" _workspace stubborn)"
    assert_eq "KILLed after its own grace, not the runner's 1 s (took ${took}s)" "yes" \
        "$([ "$took" -ge 6 ] && [ "$took" -lt 20 ] && echo yes || echo no)"
    stop_leftover "$d/w.pid" "$d" >/dev/null

    # A stop while it runs: the runner waits the check's grace, then KILLs.
    d="$(make_sandbox)"
    mkcheck "$d" stubborn 'needs:\ntimeout: 600\ngrace: 4\n' "        trap '' TERM; : > '$d/started'; env BG_TEST_LEFTOVER='$d' sleep 30 & echo \$! > '$d/w.pid'; wait; wait"
    settings "$d" background_checks=stubborn
    BG_KILL_GRACE=1 start_runner "$d" run
    for _ in $(seq 1 150); do [ -e "$d/started" ] && break; sleep 0.1; done
    t0="$(date +%s)"
    signal_runner TERM "$d"
    rc=0; wait "$RUNNER_PID" || rc=$?
    took=$(( $(date +%s) - t0 ))
    assert_eq "stop: the runner exits 143" "143" "$rc"
    assert_eq "stop: interrupted" "failed: interrupted (TERM)" "$(st "$d" _workspace stubborn)"
    assert_eq "stop: waited the check's 4 s grace (took ${took}s)" "yes" \
        "$([ "$took" -ge 3 ] && [ "$took" -lt 20 ] && echo yes || echo no)"
    assert_eq "stop: nothing of it left" "0" "$(stop_leftover "$d/w.pid" "$d")"

    # A worker left behind by a check that exited: stopped after the
    # runner's grace (1 s), not the check's (20 s).
    d="$(make_sandbox)"
    mkcheck "$d" leaver 'needs:\ngrace: 20\n' "        ( trap '' TERM; exec env BG_TEST_LEFTOVER='$d' sleep 40 ) & echo \$! > '$d/w.pid'; exit 0"
    settings "$d" background_checks=leaver
    t0="$(date +%s)"
    BG_KILL_GRACE=1 bg "$d" run >/dev/null 2>&1
    took=$(( $(date +%s) - t0 ))
    assert_eq "leftovers: ran" "ran: " "$(st "$d" _workspace leaver)"
    assert_eq "leftovers: KILLed after the runner's grace, not the check's 20 s (took ${took}s)" "yes" \
        "$([ "$took" -lt 15 ] && echo yes || echo no)"
    assert_eq "leftovers: the worker is gone" "0" "$(stop_leftover "$d/w.pid" "$d")"

    # Clamped to 90 with a warning; a grace that is not a number is the
    # runner's, with a warning.
    d="$(make_sandbox)"
    mkcheck "$d" greedy 'needs:\ngrace: 500\n' '        exit 0'
    mkcheck "$d" wordy 'needs:\ngrace: soon\n' '        exit 0'
    settings "$d" "background_checks=greedy wordy"
    out="$(bg "$d" run --dry-run 2>&1)"
    assert_contains "clamped to 90" "timeout 3600s; grace 90s)" "$out"
    assert_contains "warned" "WARNING: check greedy asks for a grace of 500s; clamped to 90s" "$out"
    assert_contains "not a number: the runner's 30 s" "(needs: nothing; timeout 3600s; grace 30s)" "$out"
    assert_contains "not a number: warned" "WARNING: check wordy gives a grace that is not a positive whole number ('soon')" "$out"
    # A later line that is not a number undoes an earlier good one.
    d="$(make_sandbox)"
    mkcheck "$d" twice 'needs:\ngrace: 50\ngrace: soon\n' '        exit 0'
    settings "$d" "background_checks=twice"
    out="$(bg "$d" run --dry-run 2>&1)"
    assert_contains "a bad second grace: the runner's 30 s" "(needs: nothing; timeout 3600s; grace 30s)" "$out"
}

# ---- Repos through the adapter ----

test_repos_single_project() {
    echo "TEST: a single_project root: BG_REPOS is the adapter's one line"
    local d p
    d="$(make_sandbox)"
    settings "$d"
    p="$(make_single_project "$d" alpha example)"
    bg "$d" run >/dev/null 2>&1
    assert_eq "one finding, the project repo" "repo:alpha" "$(res "$d" alpha '[.checks.example.findings[].id] | join(" ")')"
}

test_repos_many() {
    echo "TEST: a ros2_colcon root: three package repos reach BG_REPOS through adapter repos"
    local d
    d="$(make_sandbox)"
    settings "$d"
    make_colcon_project "$d" example 1 >/dev/null
    bg "$d" run >/dev/null 2>&1
    assert_eq "three findings, one per repo" "repo:pkg_a repo:pkg_b repo:pkg_c" \
        "$(res "$d" tiered '[.checks.example.findings[].id] | join(" ")')"
}

test_repos_adapter_failure() {
    echo "TEST: adapter repos fails: every check of the root is skipped: no repo list"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    settings "$d"
    make_colcon_project "$d" "example nothing" 0 >/dev/null
    bg "$d" run >/dev/null 2>&1
    assert_contains "example skipped" "skipped: no repo list (ERROR: no package repos found" "$(st "$d" tiered example)"
    assert_contains "nothing skipped" "skipped: no repo list (" "$(st "$d" tiered nothing)"
}

# ---- Backstop ----

test_backstop() {
    echo "TEST: backstop: a commit, an edit or a staged file during a check is failed: changed during check <repo>; ... a re-run clears it"
    local d p
    d="$(make_sandbox)"
    mkcheck "$d" committer 'needs:\n' '        while IFS=: read -r n path; do git -C "$path" -c user.name=t -c user.email=t@example.invalid commit --quiet --allow-empty -m x; done < "$BG_REPOS"'
    mkcheck "$d" editor 'needs:\n' '        while IFS=: read -r n path; do echo more >> "$path/README"; done < "$BG_REPOS"'
    mkcheck "$d" stager 'needs:\n' '        while IFS=: read -r n path; do echo new > "$path/NEW"; git -C "$path" add NEW; done < "$BG_REPOS"'
    settings "$d"
    p="$(make_single_project "$d" alpha "committer editor stager example")"
    bg "$d" run >/dev/null 2>&1
    assert_eq "committer" "failed: changed during check alpha$RERUN" "$(st "$d" alpha committer)"
    assert_eq "editor" "failed: changed during check alpha$RERUN" "$(st "$d" alpha editor)"
    assert_eq "stager" "failed: changed during check alpha$RERUN" "$(st "$d" alpha stager)"
    assert_eq "a check that changes nothing, after them" "ran: " "$(st "$d" alpha example)"
}

test_backstop_other_process() {
    echo "TEST: backstop: another process creating a branch and a refs/bugs ref during a clean check: ran"
    local d p marker
    d="$(make_sandbox)"
    marker="$d/marker"
    mkcheck "$d" quiet 'needs:\n' "        touch '$marker.started'
        for i in \$(seq 1 100); do [ -e '$marker.done' ] && break; sleep 0.1; done"
    settings "$d"
    p="$(make_single_project "$d" alpha quiet)"
    bg "$d" run >/dev/null 2>&1 &
    local run_pid=$!
    for _ in $(seq 1 100); do [ -e "$marker.started" ] && break; sleep 0.1; done
    gitq -C "$p" branch other-session-branch
    gitq -C "$p" update-ref refs/bugs/x HEAD
    touch "$marker.done"
    wait "$run_pid" || true
    assert_eq "quiet ran" "ran: " "$(st "$d" alpha quiet)"
}

# ---- mark-wrong ----

test_mark_wrong() {
    echo "TEST: mark-wrong passes the id to the check; a check without it is a clear error"
    local d out rc=0
    d="$(make_sandbox)"
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    settings "$d" "background_checks=example nothing"
    bg "$d" mark-wrong _workspace example "repo:ws" >/dev/null 2>&1 || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "the id reached the check's state" "repo:ws" "$(cat "$d/store/_workspace/state/example/marked_wrong")"
    # A fingerprint, when given, is passed on after the id (round 16);
    # anything but 64 hex digits is a usage error.
    local fp
    fp="$(printf 'a%.0s' $(seq 64))"
    rc=0; bg "$d" mark-wrong _workspace example "repo:ws2" "$fp" >/dev/null 2>&1 || rc=$?
    assert_eq "with a fingerprint: exit 0" "0" "$rc"
    assert_eq "the fingerprint reached the check" "repo:ws2 $fp" \
        "$(tail -n 1 "$d/store/_workspace/state/example/marked_wrong")"
    rc=0; bg "$d" mark-wrong _workspace example "repo:ws2" "xyz" >/dev/null 2>&1 || rc=$?
    assert_eq "a bad fingerprint: usage error" "1" "$rc"
    rc=0; out="$(bg "$d" mark-wrong _workspace nothing "x#1" 2>&1)" || rc=$?
    assert_eq "unsupported: exit 1" "1" "$rc"
    assert_contains "says it does not take mark-wrong" "does not take mark-wrong" "$out"
    rc=0; out="$(bg "$d" mark-wrong nosuch example "x#1" 2>&1)" || rc=$?
    assert_eq "unknown root: exit 1" "1" "$rc"
}

test_mark_wrong_timeout_and_none() {
    echo "TEST: mark-wrong is cut at the check's timeout; the name none is refused by mark-wrong and --check"
    local d out rc=0 t0 took
    d="$(make_sandbox)"
    mkcheck "$d" slowmw 'needs:\ntimeout: 2\nmark_wrong: yes\n' '        exit 0'
    # mkcheck's *) branch exits 64; give slowmw a mark-wrong that hangs.
    sed -i 's/^    \*) exit 64 ;;$/    mark-wrong) sleep 30 ;;\n    *) exit 64 ;;/' "$d/checks/slowmw"
    settings "$d" "background_checks=slowmw"
    t0="$(date +%s)"
    out="$(BG_KILL_GRACE=1 bg "$d" mark-wrong _workspace slowmw "x#1" 2>&1)" || rc=$?
    took=$(( $(date +%s) - t0 ))
    assert_eq "a hanging mark-wrong: exit 1" "1" "$rc"
    assert_contains "says it timed out" "timed out after 2s" "$out"
    assert_eq "cut near 2 s (took ${took}s)" "yes" "$([ "$took" -lt 15 ] && echo yes || echo no)"
    rc=0; out="$(bg "$d" mark-wrong _workspace none "x#1" 2>&1)" || rc=$?
    assert_eq "mark-wrong none: exit 1" "1" "$rc"
    assert_contains "says none is not a check name" "'none' is not a check name" "$out"
    rc=0; out="$(bg "$d" run --check none 2>&1)" || rc=$?
    assert_eq "run --check none: exit 1" "1" "$rc"
    assert_contains "says none is not a check name" "'none' is not a check name" "$out"
}

# ---- Review round 1 (pre-push review of 2026-12-02) ----

test_large_output() {
    echo "TEST: 200 findings of 1 KB and a 200 KB stderr line are recorded; later checks and a --check run keep going"
    local d reason
    d="$(make_sandbox)"
    mkcheck "$d" big 'needs:\n' '        pad="$(head -c 1000 /dev/zero | tr "\\0" x)"
        for i in $(seq 1 200); do printf "{\"id\":\"f%s\",\"title\":\"t\",\"summary\":\"%s\",\"verdict\":\"v\",\"evidence\":[],\"first_seen\":\"2026-12-02\"}\n" "$i" "$pad"; done > "$BG_OUT/findings.jsonl"'
    mkcheck "$d" loud 'needs:\n' '        head -c 200000 /dev/zero | tr "\\0" y >&2; echo >&2; exit 1'
    settings "$d" "background_checks=big loud example"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "big: ran" "ran: " "$(st "$d" _workspace big)"
    assert_eq "big: 200 findings" "200" "$(res "$d" _workspace '.checks.big.findings | length')"
    reason="$(res "$d" _workspace '.checks.loud.reason')" || true
    assert_contains "loud: failed with its exit code" "exit 1: yyy" "$reason"
    assert_eq "loud: the reason is capped" "yes" "$([ "${#reason}" -le 2100 ] && echo yes || echo no)"
    assert_eq "example ran after them" "ran: " "$(st "$d" _workspace example)"
    bg "$d" run --check example >/dev/null 2>&1 || true
    assert_eq "--check example kept big's 200 findings" "200" "$(res "$d" _workspace '.checks.big.findings | length')"
    assert_eq "and example ran again" "2" "$(res "$d" _workspace '.checks.example.counts.runs')"
}

test_two_values_in_counts_and_measure() {
    echo "TEST: counts.json or measure.json holding two objects fails that check only"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" twocounts 'needs:\n' '        printf "{\"a\":1}\n{\"b\":2}\n" > "$BG_OUT/counts.json"'
    mkcheck "$d" twomeasure 'needs:\n' '        printf "{\"shown\":1}{\"shown\":2}" > "$BG_OUT/measure.json"'
    settings "$d" "background_checks=twocounts twomeasure example"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "twocounts" "failed: counts.json is not a JSON object of numbers" "$(st "$d" _workspace twocounts)"
    assert_eq "twomeasure" "failed: measure.json is not a JSON object of numbers" "$(st "$d" _workspace twomeasure)"
    assert_eq "example ran after them" "ran: " "$(st "$d" _workspace example)"
}

test_exit_124_and_137_are_not_timeouts() {
    echo "TEST: a check that exits 124 itself or is killed by SIGKILL is failed: exit <n>: <stderr>, not a timeout"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" own124 'needs:\ntimeout: 60\n' '        echo "my own 124" >&2; exit 124'
    mkcheck "$d" killed 'needs:\ntimeout: 60\n' '        echo "about to be killed" >&2; kill -KILL $$'
    settings "$d" "background_checks=own124 killed"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "own124" "failed: exit 124: my own 124" "$(st "$d" _workspace own124)"
    assert_eq "killed" "failed: exit 137: about to be killed" "$(st "$d" _workspace killed)"
}

# Add a git repository with one commit at <dir>.
add_git_repo() {
    mkdir -p "$1"
    echo x > "$1/file"
    gitq -C "$1" init --quiet
    gitq -C "$1" add -A
    gitq -C "$1" commit --quiet -m init
}

test_backstop_other_process_commit() {
    echo "TEST: backstop: another process committing during a clean check: failed, naming the repo, a re-run clears it (#706)"
    local d p marker
    d="$(make_sandbox)"
    marker="$d/marker"
    mkcheck "$d" quiet 'needs:\n' "        touch '$marker.started'
        for i in \$(seq 1 100); do [ -e '$marker.done' ] && break; sleep 0.1; done"
    settings "$d"
    p="$(make_single_project "$d" alpha quiet)"
    bg "$d" run >/dev/null 2>&1 &
    local run_pid=$!
    for _ in $(seq 1 100); do [ -e "$marker.started" ] && break; sleep 0.1; done
    # The commit must land while the check runs, or the test proves nothing.
    assert_eq "the check started" "yes" "$([ -e "$marker.started" ] && echo yes || echo no)"
    if [ ! -e "$marker.started" ]; then touch "$marker.done"; wait "$run_pid" || true; return 0; fi
    local crc=0
    echo more >> "$p/README"
    gitq -C "$p" commit --quiet -am "a merge lands" || crc=$?
    assert_eq "the other process's commit landed" "0" "$crc"
    touch "$marker.done"
    wait "$run_pid" || true
    assert_eq "quiet failed, the reason names alpha" "failed: changed during check alpha$RERUN" "$(st "$d" alpha quiet)"
    # The re-run's check finds $marker.done already there and ends at once.
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "a re-run clears it" "ran: " "$(st "$d" alpha quiet)"
}

test_backstop_repo_identity() {
    echo "TEST: backstop: repos with one basename are told apart by path (the collation half is test_snapshot_diff_collation)"
    local d p
    d="$(make_sandbox)"
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    mkcheck "$d" touchl2 'needs:\n' '        while IFS=: read -r n path; do case "$path" in */l2_ws/src/pkg_a) echo more >> "$path/file" ;; esac; done < "$BG_REPOS"'
    settings "$d"
    p="$(make_colcon_project "$d" "nothing touchl2" 1)"
    add_git_repo "$p/layers/main/l2_ws/src/pkg_a"
    add_git_repo "$p/layers/main/l1_ws/src/a-b"
    add_git_repo "$p/layers/main/l1_ws/src/ab"
    if locale -a 2>/dev/null | grep -qi '^en_US\.utf-\?8$'; then
        LC_ALL=en_US.UTF-8 bg "$d" run >/dev/null 2>&1 || true
    else
        echo "  (en_US.UTF-8 is not installed; the collation part runs under the ambient locale)"
        bg "$d" run >/dev/null 2>&1 || true
    fi
    assert_eq "a check that changes nothing: ran" "ran: " "$(st "$d" tiered nothing)"
    assert_eq "a change in l2's pkg_a names that repo by its path" \
        "failed: changed during check pkg_a ($p/layers/main/l2_ws/src/pkg_a)$RERUN" "$(st "$d" tiered touchl2)"
}

test_backstop_broken_repo() {
    echo "TEST: backstop: a check that breaks a repo's .git or moves the repo away is recorded; the run goes on"
    local d rc=0
    d="$(make_sandbox)"
    mkcheck "$d" breaker 'needs:\n' '        while IFS=: read -r n path; do rm -rf "$path/.git"; done < "$BG_REPOS"'
    mkcheck "$d" mover 'needs:\n' '        while IFS=: read -r n path; do mv "$path" "$path.gone"; done < "$BG_REPOS"'
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    settings "$d"
    make_single_project "$d" alpha "breaker nothing" >/dev/null
    make_single_project "$d" beta "mover nothing" >/dev/null
    bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "breaker" "failed: changed during check alpha$RERUN" "$(st "$d" alpha breaker)"
    assert_eq "alpha: nothing still recorded" "ran: " "$(st "$d" alpha nothing)"
    assert_eq "mover" "failed: changed during check beta$RERUN" "$(st "$d" beta mover)"
    assert_eq "beta: nothing still recorded" "ran: " "$(st "$d" beta nothing)"
}

test_adapter_repos_bounded() {
    echo "TEST: adapter repos that hangs is cut by the run's deadline; every root still gets its file"
    local d slow t0 took
    d="$(make_sandbox)"
    cp -r "$d/ws/.agent/project_types/single_project" "$d/ws/.agent/project_types/hangtype"
    printf '\nadapter_repos() { sleep 100; }\n' >> "$d/ws/.agent/project_types/hangtype/adapter.sh"
    slow="$d/projects/slow"
    add_git_repo "$slow"
    echo "slow hangtype $slow" >> "$d/ws/.agent/projects.local"
    echo "background_checks=example" > "$d/ws/.agent/projects.d/slow"
    make_single_project "$d" alpha example >/dev/null
    settings "$d" background_run_limit=6
    t0="$(date +%s)"
    BG_KILL_GRACE=1 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_contains "slow: skipped at the run time limit" "skipped: no repo list (adapter repos cut at the run time limit" "$(st "$d" slow example)"
    assert_eq "alpha after it still gets its file" "skipped: run time limit reached" "$(st "$d" alpha example)"
    assert_eq "the run ended near its limit (took ${took}s)" "yes" "$([ "$took" -le 9 ] && echo yes || echo no)"
}

test_glob_words() {
    echo "TEST: check names and needs words are not glob-expanded against the current directory"
    local d out
    d="$(make_sandbox)"
    mkcheck "$d" globneeds 'needs: *\n' '        exit 0'
    touch "$d/ws/model" "$d/ws/zzz"
    settings "$d" "background_checks=* globneeds"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "* is a bad check name" "failed: bad check name" "$(st "$d" _workspace '*')"
    assert_eq "zzz was never a check" "null" "$(res "$d" _workspace '.checks.zzz')"
    assert_eq "needs: * is not needs: model" "ran: " "$(st "$d" _workspace globneeds)"
    out="$(bg "$d" run --dry-run 2>&1)" || true
    assert_contains "--dry-run: * listed as a bad name" "check *: bad check name" "$out"
}

test_run_limit_leading_zero() {
    echo "TEST: background_run_limit=0168 is 168 seconds, not an octal error (8 is no octal digit)"
    local d out rc=0
    d="$(make_sandbox)"
    # 168 leaves the check 168-30-30-33=75 >= 60 seconds (its kill grace,
    # the sweep, the snapshot's share and grace; see the test above).
    settings "$d" background_checks=example background_run_limit=0168
    out="$(bg "$d" run 2>&1)" || rc=$?
    assert_eq "exit 0" "0" "$rc"
    assert_eq "example ran" "ran: " "$(st "$d" _workspace example)"
    out="$(bg "$d" run --dry-run 2>&1)" || true
    assert_contains "--dry-run shows 168 s" "run limit 168s" "$out"
}

test_unwritable_store() {
    echo "TEST: a store that cannot be written is exit 2 for run and mark-wrong"
    local d out rc=0
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    mkdir -p "$d/store"
    chmod 555 "$d/store"
    out="$(bg "$d" run 2>&1)" || rc=$?
    assert_eq "run: exit 2" "2" "$rc"
    assert_contains "run: names the store" "cannot write the result store $d/store" "$out"
    rc=0; out="$(bg "$d" mark-wrong _workspace example "repo:ws" 2>&1)" || rc=$?
    assert_eq "mark-wrong: exit 2" "2" "$rc"
    assert_contains "mark-wrong: names the store" "cannot write the result store" "$out"
    chmod 755 "$d/store"
}

test_store_inside_repo() {
    echo "TEST: a store inside a root's repo with status.showUntrackedFiles=all does not trip the backstop"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    echo "background_results=$d/ws/inside" > "$d/ws/.agent/settings.local"
    echo "background_checks=example nothing" >> "$d/ws/.agent/settings.local"
    gitq -C "$d/ws" config status.showUntrackedFiles all
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "example ran" "ran: " "$(jq -r '.checks.example | "\(.status): \(.reason)"' "$d/ws/inside/_workspace/results.json")"
    assert_eq "nothing ran" "ran: " "$(jq -r '.checks.nothing | "\(.status): \(.reason)"' "$d/ws/inside/_workspace/results.json")"
}

test_backstop_already_dirty() {
    echo "TEST: backstop: an edit to a tracked file that was already modified is seen; an unchanged dirty file is not"
    local d p
    d="$(make_sandbox)"
    mkcheck "$d" editor 'needs:\n' '        while IFS=: read -r n path; do echo more >> "$path/README"; done < "$BG_REPOS"'
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    settings "$d"
    p="$(make_single_project "$d" alpha "nothing editor")"
    echo "dirty before the run" >> "$p/README"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "nothing: ran" "ran: " "$(st "$d" alpha nothing)"
    assert_eq "editor: changed" "failed: changed during check alpha$RERUN" "$(st "$d" alpha editor)"
}

test_findings_one_object_per_line() {
    echo "TEST: findings.jsonl must hold one JSON object per line; blank lines are allowed"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" pretty 'needs:\n' '        printf "{\n  \"id\": \"a\"\n}\n" > "$BG_OUT/findings.jsonl"'
    mkcheck "$d" twoonline 'needs:\n' '        printf "{\"id\":\"a\"} {\"id\":\"b\"}\n" > "$BG_OUT/findings.jsonl"'
    mkcheck "$d" blanks 'needs:\n' '        printf "\n{\"id\":\"a\",\"title\":\"t\",\"summary\":\"s\",\"verdict\":\"v\",\"evidence\":[],\"first_seen\":\"2026-12-02\"}\n\n{\"id\":\"b\",\"title\":\"t\",\"summary\":\"s\",\"verdict\":\"v\",\"evidence\":[],\"first_seen\":\"2026-12-02\"}\n" > "$BG_OUT/findings.jsonl"'
    settings "$d" "background_checks=pretty twoonline blanks"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "pretty-printed" "failed: findings.jsonl is not one JSON object per line" "$(st "$d" _workspace pretty)"
    assert_eq "two on one line" "failed: findings.jsonl is not one JSON object per line" "$(st "$d" _workspace twoonline)"
    assert_eq "blank lines: ran" "ran: " "$(st "$d" _workspace blanks)"
    assert_eq "blank lines: two findings" "a b" "$(res "$d" _workspace '[.checks.blanks.findings[].id] | join(" ")')"
}

test_check_with_bad_previous_file() {
    echo "TEST: run --check with an empty or non-object previous results.json still writes the file"
    local d rc=0
    d="$(make_sandbox)"
    mkcheck "$d" nothing 'needs:\n' '        exit 0'
    settings "$d" "background_checks=example nothing"
    bg "$d" run >/dev/null 2>&1 || true
    : > "$d/store/_workspace/results.json"
    bg "$d" run --check example >/dev/null 2>&1 || rc=$?
    assert_eq "empty previous file: exit 0" "0" "$rc"
    assert_eq "example ran" "ran: " "$(st "$d" _workspace example)"
    echo '[1, 2]' > "$d/store/_workspace/results.json"
    rc=0; bg "$d" run --check example >/dev/null 2>&1 || rc=$?
    assert_eq "an array as previous file: exit 0" "0" "$rc"
    assert_eq "example ran" "ran: " "$(st "$d" _workspace example)"
}

test_work_dirs_cleaned() {
    echo "TEST: a stale .work.* directory is removed; a TERM to the runner removes its own"
    local d marker pid rc=0
    d="$(make_sandbox)"
    marker="$d/marker"
    mkdir -p "$d/store/.work.stale1"
    mkcheck "$d" waiter 'needs:\n' "        touch '$marker'; sleep 3"
    settings "$d" "background_checks=example"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "the stale directory is gone" "0" "$(find "$d/store" -maxdepth 1 -name '.work.*' | wc -l)"
    settings "$d" "background_checks=waiter"
    # The runner carries its own mark and is signalled only while it does:
    # never by a bare pid bash may already have reaped (#706).
    (cd "$d/ws" && BG_CHECKS_DIR="$d/checks" BG_TEST_LEFTOVER="$d/runner" exec "$d/ws/.agent/scripts/background_checks.sh" run) >/dev/null 2>&1 &
    pid=$!
    for _ in $(seq 1 100); do [ -e "$marker" ] && break; sleep 0.1; done
    if has_mark "$pid" "$d/runner"; then kill -TERM "$pid"; fi
    wait "$pid" || rc=$?
    assert_eq "the runner ended on TERM (143)" "143" "$rc"
    assert_eq "its work directory is gone" "0" "$(find "$d/store" -maxdepth 1 -name '.work.*' | wc -l)"
}

test_dry_run_listing() {
    echo "TEST: --dry-run: a directory is not a check, a repeated name is listed once, an unmatched --root warns"
    local d out
    d="$(make_sandbox)"
    mkdir -p "$d/checks/adir"
    settings "$d" "background_checks=example adir example"
    out="$(bg "$d" run --dry-run 2>&1)" || true
    assert_contains "adir: not executable" "check adir: not executable" "$out"
    assert_eq "example listed once" "1" "$(grep -c '^  check example:' <<< "$out")"
    out="$(bg "$d" run --dry-run --root nosuch 2>&1)" || true
    assert_contains "unmatched --root warns" "WARNING: root 'nosuch' has no background checks switched on" "$out"
}

test_parent_root_and_root_filter() {
    echo "TEST: a parent root is never run and refuses mark-wrong; --root runs only the named root"
    local d out rc=0 inst
    d="$(make_sandbox)"
    mkdir -p "$d/projects/fam"
    inst="$d/projects/inst"
    add_git_repo "$inst"
    echo "fam project $d/projects/fam" >> "$d/ws/.agent/projects.local"
    echo "inst single_project $inst parent=fam" >> "$d/ws/.agent/projects.local"
    echo "background_checks=example" > "$d/ws/.agent/projects.d/fam"
    echo "background_checks=example" > "$d/ws/.agent/projects.d/inst"
    settings "$d" background_checks=example
    bg "$d" run --root inst >/dev/null 2>&1 || true
    # The store is listed under LC_ALL=C: a locale's collation can sort
    # "_workspace" after "inst" (GNU ls in en_US.UTF-8 ignores the "_").
    assert_eq "--root inst: only inst's file" "inst" "$(cd "$d/store" && LC_ALL=C ls)"
    assert_eq "inst ran" "ran: " "$(st "$d" inst example)"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "a whole run: no file for the parent" "_workspace inst" "$(cd "$d/store" && LC_ALL=C ls | tr '\n' ' ' | sed 's/ $//')"
    out="$(bg "$d" mark-wrong fam example "x#1" 2>&1)" || rc=$?
    assert_eq "mark-wrong on the parent: exit 1" "1" "$rc"
    assert_contains "says it is a parent root" "is a parent root" "$out"
}

# ---- Review round 2 (pre-push review of 2026-12-02 10:01) ----

test_grace_zero_clamped() {
    echo "TEST: BG_KILL_GRACE=0 is read as 1: a check that ignores TERM is still killed"
    local d t0 took
    d="$(make_sandbox)"
    mkcheck "$d" stubborn 'needs:\ntimeout: 2\n' '        trap "" TERM; while :; do sleep 0.2; done'
    settings "$d" "background_checks=stubborn"
    t0="$(date +%s)"
    BG_KILL_GRACE=0 timeout 25 bash -c 'cd "$1/ws" && BG_CHECKS_DIR="$1/checks" "$1/ws/.agent/scripts/background_checks.sh" run' _ "$d" >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "stubborn: cut at its timeout" "failed: timeout after 2s" "$(st "$d" _workspace stubborn)"
    assert_eq "killed soon after (took ${took}s)" "yes" "$([ "$took" -lt 15 ] && echo yes || echo no)"
}

test_empty_root_and_check() {
    echo "TEST: run --root \"\" and --check \"\" are refused"
    local d out rc=0
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    out="$(bg "$d" run --root "" 2>&1)" || rc=$?
    assert_eq "--root '': exit 1" "1" "$rc"
    assert_contains "says --root needs a name" "--root needs a name" "$out"
    rc=0; out="$(bg "$d" run --check "" 2>&1)" || rc=$?
    assert_eq "--check '': exit 1" "1" "$rc"
    assert_contains "says --check needs a name" "--check needs a name" "$out"
    assert_eq "nothing was run" "no" "$([ -e "$d/store/_workspace" ] && echo yes || echo no)"
}

test_relative_checks_dir() {
    echo "TEST: a relative BG_CHECKS_DIR is read from the directory the runner starts in"
    local d
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    (cd "$d/ws" && BG_CHECKS_DIR=../checks "$d/ws/.agent/scripts/background_checks.sh" run) >/dev/null 2>&1 || true
    assert_eq "example ran" "ran: " "$(st "$d" _workspace example)"
}

# Is en_US.UTF-8 installed? (The locale-dependent tests use it.)
have_en_us() { locale -a 2>/dev/null | grep -qi '^en_US\.utf-\?8$'; }

test_check_name_in_c_locale() {
    echo "TEST: a check name is matched in the C locale: é and x² are bad names under en_US.UTF-8"
    local d out rc=0
    if ! have_en_us; then echo "  (en_US.UTF-8 is not installed; skipped)"; return 0; fi
    d="$(make_sandbox)"
    settings "$d" "background_checks=é x² example"
    LC_ALL=en_US.UTF-8 bg "$d" run >/dev/null 2>&1 || true
    assert_eq "é" "failed: bad check name" "$(st "$d" _workspace 'é')"
    assert_eq "x²" "failed: bad check name" "$(st "$d" _workspace 'x²')"
    assert_eq "example ran" "ran: " "$(st "$d" _workspace example)"
    out="$(LC_ALL=en_US.UTF-8 bg "$d" mark-wrong _workspace 'é' "x#1" 2>&1)" || rc=$?
    assert_eq "mark-wrong é: exit 1" "1" "$rc"
    assert_contains "says it is not a check name" "is not a check name" "$out"
}

test_card_probe_stdout_only() {
    echo "TEST: the card probe reads its stdout only; a failing probe with a large output is a note, not an abort"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" cardcheck 'needs: card\n' '        exit 0'
    printf '#!/bin/sh\necho "warning: 99 retired pages" >&2\necho 5\n' > "$d/noisy"
    printf '#!/bin/sh\nseq 1 300000\nexit 9\n' > "$d/flood"
    chmod +x "$d/noisy" "$d/flood"
    settings "$d" "background_checks=cardcheck" "background_card_command=$d/noisy"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "stderr is not read: ran" "ran: " "$(st "$d" _workspace cardcheck)"
    assert_eq "the reading is stdout's" "5%" "$(res "$d" _workspace '.checks.cardcheck.card')"
    settings "$d" "background_checks=cardcheck" "background_card_command=$d/flood"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "a failing probe: the check ran" "ran: " "$(st "$d" _workspace cardcheck)"
    assert_eq "its note names the first line" "card probe failed (exit 9): 1" "$(res "$d" _workspace '.checks.cardcheck.card')"

    # One huge line with no newline, on stdout and on stderr: only the first
    # 4096 bytes are looked at and the line kept is cut to 150 bytes.
    printf '#!/bin/sh\nyes x | tr -d "\\n" | head -c 3000000\nexit 9\n' > "$d/longout"
    printf '#!/bin/sh\nyes y | tr -d "\\n" | head -c 3000000 >&2\nexit 9\n' > "$d/longerr"
    chmod +x "$d/longout" "$d/longerr"
    local x150 y150
    x150="$(printf '%*s' 150 '' | tr ' ' x)"
    y150="$(printf '%*s' 150 '' | tr ' ' y)"
    settings "$d" "background_checks=cardcheck" "background_card_command=$d/longout"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "one huge stdout line: cut to 150 bytes" "card probe failed (exit 9): $x150..." "$(res "$d" _workspace '.checks.cardcheck.card')"
    settings "$d" "background_checks=cardcheck" "background_card_command=$d/longerr"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "one huge stderr line: cut to 150 bytes" "card probe failed (exit 9): $y150..." "$(res "$d" _workspace '.checks.cardcheck.card')"

    # NUL bytes count toward the 4096: a stdout of 5000 NULs and then a line
    # has nothing in its first 4096 bytes, so stderr's line is the reason.
    printf '#!/bin/sh\nhead -c 5000 /dev/zero\necho "past the limit"\necho "from stderr" >&2\nexit 9\n' > "$d/nuls"
    chmod +x "$d/nuls"
    settings "$d" "background_checks=cardcheck" "background_card_command=$d/nuls"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "NULs count toward the 4096 bytes" "card probe failed (exit 9): from stderr" "$(res "$d" _workspace '.checks.cardcheck.card')"
}

test_skip_reason_regular_file() {
    echo "TEST: the skip reason is read only from a regular file (a FIFO left there does not block)"
    local d t0 took
    d="$(make_sandbox)"
    mkcheck "$d" fifo 'needs:\n' '        mkfifo "$BG_OUT/reason"; exit 75'
    settings "$d" "background_checks=fifo example"
    t0="$(date +%s)"
    timeout 30 bash -c 'cd "$1/ws" && BG_CHECKS_DIR="$1/checks" "$1/ws/.agent/scripts/background_checks.sh" run' _ "$d" >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "fifo: skipped, says why" 'skipped: no reason given ($BG_OUT/reason is not a regular file)' "$(st "$d" _workspace fifo)"
    assert_eq "example ran after it" "ran: " "$(st "$d" _workspace example)"
    assert_eq "no wait (took ${took}s)" "yes" "$([ "$took" -lt 20 ] && echo yes || echo no)"
}

test_mark_wrong_without_bg_out() {
    echo "TEST: mark-wrong does not pass an exported BG_OUT through, and gets BG_RESULTS, the root's result file; a finding's own field is kept"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" mw 'needs:\nmark_wrong: yes\n' '        echo "{\"id\":\"x#1\",\"title\":\"t\",\"verdict\":\"v\",\"summary\":\"s\",\"evidence\":[],\"first_seen\":\"2026-12-02\",\"own\":\"kept\"}" > "$BG_OUT/findings.jsonl"'
    sed -i 's/^    \*) exit 64 ;;$/    mark-wrong) echo "${BG_OUT-unset}" > "$BG_STATE\/seen"; echo "${BG_RESULTS-unset}" > "$BG_STATE\/results" ;;\n    *) exit 64 ;;/' "$d/checks/mw"
    settings "$d" "background_checks=mw"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "a finding's own field is kept" "kept" "$(res "$d" _workspace '.checks.mw.findings[0].own')"
    BG_OUT=/somewhere BG_RESULTS=/elsewhere bg "$d" mark-wrong _workspace mw "x#1" >/dev/null 2>&1 || true
    assert_eq "BG_OUT is unset in mark-wrong" "unset" "$(cat "$d/store/_workspace/state/mw/seen" 2>&1)"
    assert_eq "BG_RESULTS is the root's result file" "$d/store/_workspace/results.json" \
        "$(cat "$d/store/_workspace/state/mw/results" 2>&1)"
}

test_finding_fields_required() {
    echo "TEST: a finding needs its string id, title, verdict, summary and first_seen and a list evidence"
    local d
    d="$(make_sandbox)"
    mkcheck "$d" idonly 'needs:\n' '        echo "{\"id\":\"a\"}" > "$BG_OUT/findings.jsonl"'
    mkcheck "$d" badevidence 'needs:\n' '        echo "{\"id\":\"a\",\"title\":\"t\",\"verdict\":\"v\",\"summary\":\"s\",\"evidence\":\"none\",\"first_seen\":\"2026-12-02\"}" > "$BG_OUT/findings.jsonl"'
    settings "$d" "background_checks=idonly badevidence example"
    bg "$d" run >/dev/null 2>&1 || true
    assert_contains "id only: failed" "failed: findings.jsonl has a line that is not a finding" "$(st "$d" _workspace idonly)"
    assert_contains "evidence not a list: failed" "failed: findings.jsonl has a line that is not a finding" "$(st "$d" _workspace badevidence)"
    assert_eq "example's findings pass" "ran: " "$(st "$d" _workspace example)"
}

test_evidence_and_first_seen_validated() {
    echo "TEST: each evidence entry is an object with a string repo, ref and note; first_seen is a real YYYY-MM-DD date"
    local d name ev fs
    d="$(make_sandbox)"
    # <name> writes one finding with the evidence list <ev> and first_seen <fs>.
    badcheck() {
        local name="$1" ev="$2" fs="$3"
        printf '{"id":"a","title":"t","verdict":"v","summary":"s","evidence":%s,"first_seen":"%s"}\n' "$ev" "$fs" > "$d/$name.jsonl"
        mkcheck "$d" "$name" 'needs:\n' "        cp '$d/$name.jsonl' \"\$BG_OUT/findings.jsonl\""
    }
    badcheck evnotobj '["abc"]' 2026-12-02
    badcheck evnonote '[{"repo":"r","ref":"abc"}]' 2026-12-02
    badcheck evnumref '[{"repo":"r","ref":12,"note":"n"}]' 2026-12-02
    badcheck fsword '[]' yesterday
    badcheck fsrange '[]' 2026-13-40
    badcheck fsfeb '[]' 2026-02-31
    badcheck fsshort '[]' 2026-2-3
    badcheck good '[{"repo":"r","ref":"abc1234","note":"n"}]' 2024-02-29
    settings "$d" "background_checks=evnotobj evnonote evnumref fsword fsrange fsfeb fsshort good example"
    bg "$d" run >/dev/null 2>&1 || true
    for name in evnotobj evnonote evnumref; do
        assert_eq "$name: failed, names evidence" \
            "failed: findings.jsonl has a finding whose evidence holds an entry that is not an object with a string repo, ref and note" \
            "$(st "$d" _workspace "$name")"
    done
    for name in fsword fsrange fsfeb fsshort; do
        assert_eq "$name: failed, names first_seen" \
            "failed: findings.jsonl has a finding whose first_seen is not a date written YYYY-MM-DD" \
            "$(st "$d" _workspace "$name")"
    done
    assert_eq "a good entry and a leap day pass" "ran: " "$(st "$d" _workspace good)"
    assert_eq "the example check stays valid" "ran: " "$(st "$d" _workspace example)"
}

test_bg_deadline_exported() {
    echo "TEST: BG_DEADLINE is the epoch second the runner cuts the check: within its timeout, or the run's cut when that is sooner"
    local d t0 v
    d="$(make_sandbox)"
    mkcheck "$d" deadline 'needs:\ntimeout: 500\n' '        echo "$BG_DEADLINE" > "$BG_STATE/deadline"'
    settings "$d" "background_checks=deadline"
    t0="$(date +%s)"
    bg "$d" run >/dev/null 2>&1
    v="$(cat "$d/store/_workspace/state/deadline/deadline" 2>&1)"
    assert_eq "a whole number" "yes" "$([[ "$v" =~ ^[0-9]+$ ]] && echo yes || echo no)"
    assert_eq "within the check's timeout from now (t0=$t0, value $v)" "yes" \
        "$([[ "$v" =~ ^[0-9]+$ ]] && [ "$v" -gt "$t0" ] && [ "$v" -le $(( $(date +%s) + 500 )) ] && [ "$v" -ge $(( t0 + 490 )) ] && echo yes || echo no)"

    # A run limit of 200 s: the effective limit is 200 less the grace (30)
    # and what is kept back (at least 31 s), well under the declared 500.
    settings "$d" "background_checks=deadline" background_run_limit=200
    t0="$(date +%s)"
    bg "$d" run >/dev/null 2>&1
    v="$(cat "$d/store/_workspace/state/deadline/deadline" 2>&1)"
    assert_eq "the run's cut, not the declared timeout (t0=$t0, value $v)" "yes" \
        "$([[ "$v" =~ ^[0-9]+$ ]] && [ "$v" -gt "$t0" ] && [ "$v" -le $(( t0 + 200 - 30 - 31 + 2 )) ] && echo yes || echo no)"
}

test_snapshot_diff_collation() {
    echo "TEST: snapshot_diff under en_US.UTF-8: identical snapshots whose lines sort apart from their keys show no change"
    local d out
    if ! have_en_us; then echo "  (en_US.UTF-8 is not installed; skipped)"; return 0; fi
    d="$(mktemp -d -p "$SANDBOX")"
    # The runner's own function. In en_US.UTF-8 a whole-line sort ignores
    # the dash and is decided by the hashes, while join compares the keys
    # alone (ab before a-b): without LC_ALL=C the two orders disagree and
    # join pairs nothing, reporting all four repos as changed.
    sed -n '/^snapshot_diff() {/,/^}/p' "$REAL_ROOT/.agent/scripts/background_checks.sh" > "$d/fn.sh"
    printf '/r/a-b\ta-b\tAAAA\n/r/ab\tab\tZZZZ\n/r/a-c\ta-c\tZZZZ\n/r/ac\tac\tAAAA\n' > "$d/snap"
    out="$(LC_ALL=en_US.UTF-8 bash -c 'source "$1"; snapshot_diff "$2" "$2"' _ "$d/fn.sh" "$d/snap" 2>&1)"
    assert_eq "no repo reported" "" "$out"
    printf '/r/a-b\ta-b\tAAAA\n/r/ab\tab\tYYYY\n/r/a-c\ta-c\tZZZZ\n/r/ac\tac\tAAAA\n' > "$d/after"
    out="$(LC_ALL=en_US.UTF-8 bash -c 'source "$1"; snapshot_diff "$2" "$3"' _ "$d/fn.sh" "$d/snap" "$d/after" 2>&1)"
    assert_eq "only the changed repo reported" "ab" "$out"
}

test_switched_off_root_loses_its_file() {
    echo "TEST: a root whose checks are all switched off loses its results file at the next whole run; its state stays"
    local d
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    make_single_project "$d" alpha example >/dev/null
    make_single_project "$d" beta example >/dev/null
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "alpha has a file" "yes" "$([ -f "$d/store/alpha/results.json" ] && echo yes || echo no)"
    echo "background_checks=none" > "$d/ws/.agent/projects.d/alpha"
    bg "$d" run --root beta >/dev/null 2>&1 || true
    assert_eq "a --root run leaves alpha's file" "yes" "$([ -f "$d/store/alpha/results.json" ] && echo yes || echo no)"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "a whole run removes it" "no" "$([ -e "$d/store/alpha/results.json" ] && echo yes || echo no)"
    assert_eq "alpha's state is kept" "yes" "$([ -d "$d/store/alpha/state/example" ] && echo yes || echo no)"
    settings "$d"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "the workspace switched off (key removed): its file goes too" "no" "$([ -e "$d/store/_workspace/results.json" ] && echo yes || echo no)"
    echo "bogus=1" >> "$d/ws/.agent/projects.d/beta"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "a root with an invalid settings file keeps its file" "yes" "$([ -f "$d/store/beta/results.json" ] && echo yes || echo no)"
}

test_switched_on_root_kept_with_many_roots() {
    echo "TEST: a switched-on root named early keeps its file when the root list is long (no pipe that SIGPIPE can fail)"
    local d roots i
    d="$(make_sandbox)"
    # remove_switched_off under the runner's own shell options. The match
    # comes first and the root names run to about 1 MB, far past a pipe's
    # buffer: a producer piped into grep -q would take SIGPIPE once grep
    # matched and quit, and the root would read as switched off.
    sed -n '/^remove_switched_off() {/,/^}/p' "$REAL_ROOT/.agent/scripts/background_checks.sh" > "$d/fn.sh"
    mkdir -p "$d/store/_workspace" "$d/store/gone"
    echo '{}' > "$d/store/_workspace/results.json"
    echo '{}' > "$d/store/gone/results.json"
    roots="$(printf '_workspace\t%s\tworkspace\texample\n' "$d/ws")"
    for i in $(seq 1 4000); do
        roots+=$'\n'"$(printf 'project_with_a_long_name_%0200d\t/p\tsingle_project\texample' "$i")"
    done
    assert_eq "the names pass 4 KB" "yes" "$([ "${#roots}" -gt 4096 ] && echo yes || echo no)"
    printf '%s\n' "$roots" > "$d/roots"
    bash -c 'set -euo pipefail; source "$1"; STORE="$2"; remove_switched_off "$(cat "$3")"' _ "$d/fn.sh" "$d/store" "$d/roots"
    assert_eq "the switched-on root keeps its file" "yes" "$([ -f "$d/store/_workspace/results.json" ] && echo yes || echo no)"
    assert_eq "a root not in the list loses its file" "no" "$([ -e "$d/store/gone/results.json" ] && echo yes || echo no)"
}

# Start the sandbox's runner in the background with SIGINT at its default
# (a background job of a script starts with it ignored, and a shell cannot
# trap a signal ignored at entry). Sets RUNNER_PID. The runner carries
# BG_TEST_LEFTOVER=<dir>/runner, and signal_runner signals it only while
# it does (#706).
RUNNER_PID=""
start_runner() {
    local d="$1"; shift
    (cd "$d/ws" && BG_CHECKS_DIR="$d/checks" BG_TEST_LEFTOVER="$d/runner" exec python3 -c \
        'import os, signal, sys; signal.signal(signal.SIGINT, signal.SIG_DFL); os.execv(sys.argv[1], sys.argv[1:])' \
        "$d/ws/.agent/scripts/background_checks.sh" "$@") >/dev/null 2>&1 &
    RUNNER_PID=$!
}
signal_runner() {  # <signal> <dir>
    if has_mark "$RUNNER_PID" "$2/runner"; then kill "-$1" "$RUNNER_PID"; fi
}

# Stop the fixture's own leftover process, whose pid is in <pid file> (a
# check's child that outlived the runner), if it is still running; prints
# 1 when it was, 0 when not. The fixture starts that process with
# BG_TEST_LEFTOVER=<sandbox dir> in its environment, a value no other
# process carries, and only a pid whose environment holds exactly that
# is signalled: a reused pid, the real nightly runner or a parallel test
# run is left alone (#706).
stop_leftover() {
    local p
    p="$(cat "$1" 2>/dev/null || true)"
    if has_mark "$p" "$2"; then
        kill "$p" 2>/dev/null || true
        echo 1
    else
        echo 0
    fi
}

test_interrupt_stops_the_run() {
    echo "TEST: INT or TERM during a check stops it and the run at once; finished checks are written"
    local d marker sig code t0 took rc
    for sig in INT TERM; do
        d="$(make_sandbox)"
        marker="$d/marker"
        mkcheck "$d" waiter 'needs:\n' "        env BG_TEST_LEFTOVER='$d' sleep 37 & echo \$! > '$d/waiter.pid'; touch '$marker'; wait"
        mkcheck "$d" after 'needs:\n' '        exit 0'
        settings "$d" "background_checks=example waiter after"
        make_single_project "$d" alpha example >/dev/null
        start_runner "$d" run
        for _ in $(seq 1 100); do [ -e "$marker" ] && break; sleep 0.1; done
        t0="$(date +%s)"
        signal_runner "$sig" "$d"
        rc=0; wait "$RUNNER_PID" || rc=$?
        took=$(( $(date +%s) - t0 ))
        code=130; [ "$sig" = TERM ] && code=143
        assert_eq "$sig: the runner exits $code" "$code" "$rc"
        assert_eq "$sig: at once (took ${took}s)" "yes" "$([ "$took" -lt 10 ] && echo yes || echo no)"
        assert_eq "$sig: the check's process is gone" "0" "$(stop_leftover "$d/waiter.pid" "$d")"
        assert_eq "$sig: the finished check is written" "ran: " "$(st "$d" _workspace example)"
        assert_eq "$sig: the cut check" "failed: interrupted ($sig)" "$(st "$d" _workspace waiter)"
        assert_eq "$sig: the check not started" "skipped: run interrupted ($sig)" "$(st "$d" _workspace after)"
        assert_eq "$sig: the next root is not run" "no" "$([ -e "$d/store/alpha/results.json" ] && echo yes || echo no)"
        assert_eq "$sig: no work directory left" "0" "$(find "$d/store" -maxdepth 1 -name '.work.*' | wc -l)"
    done
}

test_switched_off_skips_symlinks() {
    echo "TEST: a whole run never follows a symlink in the store; a real directory not switched on still loses its file"
    local d
    d="$(make_sandbox)"
    settings "$d" background_checks=example
    mkdir -p "$d/store/gone" "$d/outside"
    echo '{}' > "$d/store/gone/results.json"
    echo '{}' > "$d/outside/results.json"
    ln -s "$d/outside" "$d/store/linked"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "the file behind the symlink is kept" "yes" "$([ -f "$d/outside/results.json" ] && echo yes || echo no)"
    assert_eq "the symlink is kept" "yes" "$([ -L "$d/store/linked" ] && echo yes || echo no)"
    assert_eq "a real directory not switched on loses its file" "no" "$([ -e "$d/store/gone/results.json" ] && echo yes || echo no)"
    assert_eq "the switched-on root keeps its file" "ran: " "$(st "$d" _workspace example)"
}

test_signal_after_check_exited() {
    echo "TEST: a signal that comes once a check has exited keeps the check's result; the backstop still runs"
    local d marker rc out
    d="$(make_sandbox)"
    marker="$d/marker"
    # finisher writes the finding in <d>/findings and exits 0; the
    # marker arms the test hook, which signals the runner once the wait for
    # the check has returned.
    mkcheck "$d" finisher 'needs:\n' "        cp '$d/findings' \"\$BG_OUT/findings.jsonl\"; touch '$marker'"
    mkcheck "$d" after 'needs:\n' '        exit 0'
    settings "$d" "background_checks=finisher after"
    finding() { printf '{"id":"%s","title":"t","verdict":"v","summary":"s","first_seen":"2026-12-02","evidence":[]}\n' "$1" > "$d/findings"; }
    finding old
    bg "$d" run >/dev/null 2>&1 || true
    rm -f "$marker"
    assert_eq "first run: the old finding" "old" "$(res "$d" _workspace '.checks.finisher.findings[0].id')"
    finding new
    rc=0; out="$(BG_TEST_SIGNAL_AFTER_WAIT="TERM:$marker" bg "$d" run 2>&1)" || rc=$?
    assert_eq "the runner exits 143" "143" "$rc"
    assert_eq "the hook fired" "no" "$([ -e "$marker" ] && echo yes || echo no)"
    assert_eq "the finished check keeps its result" "ran: " "$(st "$d" _workspace finisher)"
    assert_eq "its new finding replaces the old" "new" "$(res "$d" _workspace '.checks.finisher.findings[0].id')"
    assert_eq "the next check is not started" "skipped: run interrupted (TERM)" "$(st "$d" _workspace after)"

    # The backstop's second snapshot is still taken: a check that wrote to
    # its repo and exited before the signal is still caught.
    local p
    d="$(make_sandbox)"
    marker="$d/marker"
    settings "$d"
    p="$(make_single_project "$d" alpha writer)"
    mkcheck "$d" writer 'needs:\n' "        echo more >> '$p/README'; touch '$marker'"
    rc=0; BG_TEST_SIGNAL_AFTER_WAIT="TERM:$marker" bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "writer: the runner exits 143" "143" "$rc"
    assert_eq "writer: caught by the backstop" "failed: changed during check alpha$RERUN" "$(st "$d" alpha writer)"
}

test_leftover_worker_stopped() {
    echo "TEST: a worker a check leaves behind is stopped when the check exits, before the second snapshot"
    local d p pidfile worker
    d="$(make_sandbox)"
    settings "$d"
    p="$(make_single_project "$d" alpha leaver)"
    pidfile="$d/worker.pid"
    # run starts a worker in the background that writes to the repo two
    # seconds later, and exits 0 at once.
    mkcheck "$d" leaver 'needs:\n' "        sh -c 'echo \$\$ > \"$pidfile\"; sleep 2; echo leaked >> \"$p/README\"' & sleep 0.3; exit 0"
    bg "$d" run >/dev/null 2>&1 || true
    sleep 3
    worker="$(cat "$pidfile" 2>/dev/null || true)"
    assert_eq "the worker is gone" "no" "$([ -n "$worker" ] && kill -0 "$worker" 2>/dev/null && echo yes || echo no)"
    assert_eq "nothing was written after the check" "no" "$(grep -q leaked "$p/README" && echo yes || echo no)"
    assert_eq "leaver ran" "ran: " "$(st "$d" alpha leaver)"
}

test_describe_leftover_does_not_hold_the_run() {
    echo "TEST: a process describe leaves behind holding its output does not hold the run"
    local d t0 took left
    d="$(make_sandbox)"
    cat > "$d/checks/holder" <<EOF
#!/usr/bin/env bash
case "\$1" in
    describe) sleep 23 & echo \$! > "$d/holder.pid"; printf 'needs:\\n' ;;
    run) exit 0 ;;
esac
EOF
    chmod +x "$d/checks/holder"
    settings "$d" background_checks=holder
    t0="$(date +%s)"
    bg "$d" run >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "the run did not wait for it (took ${took}s)" "yes" "$([ "$took" -lt 15 ] && echo yes || echo no)"
    assert_eq "holder ran" "ran: " "$(st "$d" _workspace holder)"
    left="$(cat "$d/holder.pid" 2>/dev/null || true)"
    assert_eq "the describe leftover is gone" "no" "$([ -n "$left" ] && kill -0 "$left" 2>/dev/null && echo yes || echo no)"
}

test_git_dir_from_the_caller_ignored() {
    echo "TEST: GIT_DIR, GIT_WORK_TREE and GIT_INDEX_FILE set by the caller neither blind the backstop nor reach a check"
    local d p other
    d="$(make_sandbox)"
    settings "$d"
    p="$(make_single_project "$d" alpha "writer envprobe")"
    other="$d/other"
    mkdir -p "$other"
    echo x > "$other/f"
    gitq -C "$other" init --quiet
    gitq -C "$other" add -A
    gitq -C "$other" commit --quiet -m other
    mkcheck "$d" writer 'needs:\n' "        echo more >> '$p/README'"
    mkcheck "$d" envprobe 'needs:\n' '        echo "${GIT_DIR-unset} ${GIT_WORK_TREE-unset} ${GIT_INDEX_FILE-unset}" > "$BG_OUT/reason"; exit 75'
    GIT_DIR="$other/.git" GIT_WORK_TREE="$other" GIT_INDEX_FILE="$other/.git/index" \
        bg "$d" run >/dev/null 2>&1 || true
    assert_eq "writer: the change is seen" "failed: changed during check alpha$RERUN" "$(st "$d" alpha writer)"
    assert_eq "the check does not inherit them" "skipped: unset unset unset" "$(st "$d" alpha envprobe)"
}

test_describe_write_seen() {
    echo "TEST: backstop: a write made by describe is seen (the baseline is taken before describe)"
    local d p
    d="$(make_sandbox)"
    settings "$d"
    p="$(make_single_project "$d" alpha "describer")"
    # describe writes into the project's repo; run writes nothing.
    cat > "$d/checks/describer" <<EOF
#!/usr/bin/env bash
case "\$1" in
    describe) echo more >> "$p/README"; printf 'needs:\n' ;;
    run) exit 0 ;;
esac
EOF
    chmod +x "$d/checks/describer"
    bg "$d" run >/dev/null 2>&1 || true
    assert_eq "describer" "failed: changed during check alpha$RERUN" "$(st "$d" alpha describer)"
}

test_card_probe_cut() {
    echo "TEST: a card probe cut by the run's deadline (124 or 137): run time limit reached; cut by its own limit: no answer within it; exit 124 by itself: not a cut"
    local d url t0 took limit
    d="$(make_sandbox)"
    mkcheck "$d" modelcheck 'needs: model\ntimeout: 30\n' '        exit 0'
    printf '#!/bin/sh\nsleep 60\n' > "$d/hang"; chmod +x "$d/hang"
    start_fake_model "$d" "m1:latest"
    url="$FAKE_URL"

    # A limit of 20 s leaves the probe less than its own 30: the deadline
    # cuts it. The run ends within 3 s of its limit, like the other
    # deadline tests (start-up and the results write come after it).
    limit=20
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/hang" "background_model_url=$url" background_model=m1 background_run_limit=$limit
    t0="$(date +%s)"
    BG_KILL_GRACE=1 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "cut by the deadline: run time limit reached" "skipped: run time limit reached" "$(st "$d" _workspace modelcheck)"
    assert_eq "the probe ran until the deadline (took ${took}s)" "yes" "$([ "$took" -ge 5 ] && [ "$took" -le $((limit + 3)) ] && echo yes || echo no)"

    # Its own limit (30 s, shortened to 3 by BG_CARD_PROBE_TIMEOUT) with no
    # output: the reason says no answer, never a bare ": ".
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/hang" "background_model_url=$url" background_model=m1
    BG_KILL_GRACE=1 BG_CARD_PROBE_TIMEOUT=3 bg "$d" run >/dev/null 2>&1 || true
    assert_eq "cut by its own limit: no answer within 3s" "skipped: card not usable (exit 124): no answer within 3s" "$(st "$d" _workspace modelcheck)"

    # A probe that ignores TERM is killed after the grace (exit 137): the
    # same two readings, by how long it ran, not by 124 alone.
    printf '#!/bin/sh\ntrap "" TERM\nsleep 60\n' > "$d/deaf"; chmod +x "$d/deaf"
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/deaf" "background_model_url=$url" background_model=m1 background_run_limit=$limit
    t0="$(date +%s)"
    BG_KILL_GRACE=1 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "ignores TERM, cut by the deadline: run time limit reached" "skipped: run time limit reached" "$(st "$d" _workspace modelcheck)"
    assert_eq "and the probe ran until the deadline (took ${took}s)" "yes" "$([ "$took" -ge 5 ] && [ "$took" -le $((limit + 3)) ] && echo yes || echo no)"
    settings "$d" "background_checks=modelcheck" "background_card_command=$d/deaf" "background_model_url=$url" background_model=m1
    BG_KILL_GRACE=1 BG_CARD_PROBE_TIMEOUT=3 bg "$d" run >/dev/null 2>&1 || true
    assert_eq "ignores TERM, cut by its own limit: no answer within 3s" "skipped: card not usable (exit 137): no answer within 3s" "$(st "$d" _workspace modelcheck)"

    # A probe that exits 124 by itself, at once, under a limit the deadline
    # shortened: not a cut. It failed: the model check is skipped with its
    # exit, and the card-only check still runs.
    printf '#!/bin/sh\nexit 124\n' > "$d/own124"; chmod +x "$d/own124"
    mkcheck "$d" cardcheck 'needs: card\n' '        exit 0'
    settings "$d" "background_checks=modelcheck cardcheck" "background_card_command=$d/own124" "background_model_url=$url" background_model=m1 background_run_limit=$limit
    BG_KILL_GRACE=1 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1 || true
    assert_eq "exits 124 itself: a failed probe, not a deadline cut" "skipped: card not usable (exit 124): no output" "$(st "$d" _workspace modelcheck)"
    assert_eq "exits 124 itself: the card-only check runs" "ran: " "$(st "$d" _workspace cardcheck)"
}

test_snapshots_inside_the_budget() {
    echo "TEST: slow snapshots count inside the check's budget: the run still ends by its deadline"
    local d realgit t0 took
    d="$(make_sandbox)"
    realgit="$(command -v git)"
    mkdir -p "$d/slowgit"
    printf '#!/usr/bin/env bash\ncase " $* " in *" ls-files "*) sleep 3 ;; esac\nexec %s "$@"\n' "$realgit" > "$d/slowgit/git"
    chmod +x "$d/slowgit/git"
    mkcheck "$d" long 'needs:\ntimeout: 3600\n' '        sleep 100'
    settings "$d" "background_checks=long" background_run_limit=20
    t0="$(date +%s)"
    PATH="$d/slowgit:$PATH" BG_KILL_GRACE=1 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "long: cut by the run limit" "failed: run time limit reached" "$(st "$d" _workspace long)"
    assert_eq "the run ended by its limit (took ${took}s)" "yes" "$([ "$took" -le 20 ] && echo yes || echo no)"
}

test_second_snapshot_kept_inside_the_deadline() {
    echo "TEST: describe near the deadline leaves the second snapshot its time: the run ends by its deadline"
    local d realgit t0 took
    d="$(make_sandbox)"
    realgit="$(command -v git)"
    mkdir -p "$d/slowgit"
    # Each snapshot takes 5 s and ignores TERM (only the KILL after the
    # grace stops it early); describe ignores TERM and would take 60 s.
    printf '#!/usr/bin/env bash\ncase " $* " in *" ls-files "*) trap "" TERM; sleep 5 ;; esac\nexec %s "$@"\n' "$realgit" > "$d/slowgit/git"
    chmod +x "$d/slowgit/git"
    cat > "$d/checks/slowdesc" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    describe) trap '' TERM; sleep 60; printf 'needs:\n' ;;
    run) exit 0 ;;
esac
EOF
    chmod +x "$d/checks/slowdesc"
    settings "$d" "background_checks=slowdesc" background_run_limit=40
    t0="$(date +%s)"
    PATH="$d/slowgit:$PATH" BG_KILL_GRACE=3 BG_START_FLOOR=1 bg "$d" run >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "the run ended by its limit (took ${took}s)" "yes" "$([ "$took" -le 40 ] && echo yes || echo no)"
    assert_eq "describe was cut, the second snapshot finished" "failed: describe failed (exit 137)" "$(st "$d" _workspace slowdesc)"
}

# ---- Part (d): the cap on the snapshot retaken after a signal ----

# A stub git in <d>/stubbin that sleeps <secs> in `git status` once
# <d>/slow exists, and otherwise runs the real git.
make_slow_git() {
    local d="$1" secs="$2" real
    real="$(command -v git)"
    mkdir -p "$d/stubbin"
    cat > "$d/stubbin/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" status "*) [ -e '$d/slow' ] && sleep $secs ;; esac
exec '$real' "\$@"
EOF
    chmod +x "$d/stubbin/git"
}

test_stop_snapshot_capped() {
    echo "TEST: after a signal the retaken second snapshot is capped; one cut so is failed, never unchanged"
    local d marker t0 took rc
    d="$(make_sandbox)"
    marker="$d/marker"
    make_slow_git "$d" 20
    settings "$d" background_checks=finisher
    # The check exits 0 and arms both the slow git status and the signal
    # hook, so the signal comes once the check has exited and the second
    # snapshot is retaken in the foreground.
    mkcheck "$d" finisher 'needs:\n' "        touch '$d/slow' '$marker'"
    t0="$(date +%s)"
    rc=0; PATH="$d/stubbin:$PATH" BG_KILL_GRACE=1 BG_STOP_SNAPSHOT_CAP=1 \
        BG_TEST_SIGNAL_AFTER_WAIT="TERM:$marker" bg "$d" run >/dev/null 2>&1 || rc=$?
    took=$(( $(date +%s) - t0 ))
    assert_eq "the runner exits 143" "143" "$rc"
    assert_eq "the stop ends within the cap and the grace (took ${took}s)" "yes" "$([ "$took" -lt 12 ] && echo yes || echo no)"
    assert_eq "the cut retake is failed" "failed: the backstop's second snapshot did not finish (exit 124)" "$(st "$d" _workspace finisher)"
    assert_eq "the root's file is written" "yes" "$([ -f "$d/store/_workspace/results.json" ] && echo yes || echo no)"
}

test_stop_snapshot_cap_only_after_signal() {
    echo "TEST: without a signal the second snapshot is not capped: one slower than the cap completes"
    local d rc
    d="$(make_sandbox)"
    make_slow_git "$d" 3
    settings "$d" background_checks=finisher
    mkcheck "$d" finisher 'needs:\n' "        touch '$d/slow'"
    rc=0; PATH="$d/stubbin:$PATH" BG_KILL_GRACE=1 BG_STOP_SNAPSHOT_CAP=1 bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "the runner exits 0" "0" "$rc"
    assert_eq "the slow snapshot completed" "ran: " "$(st "$d" _workspace finisher)"
}

test_stop_snapshot_cap_in_header() {
    echo "TEST: the runner's header states the stop-snapshot cap by name"
    local header
    header="$(sed -n '1,/^set -euo pipefail/p' "$REAL_ROOT/.agent/scripts/background_checks.sh")"
    assert_contains "the header names STOP_SNAPSHOT_CAP" "STOP_SNAPSHOT_CAP (60 s" "$header"
    assert_contains "the header names the test hook" "BG_STOP_SNAPSHOT_CAP" "$header"
    assert_contains "the header names the residual stop" "outlast TimeoutStopSec" "$header"
    assert_contains "the header names exit 137 for a retake that needed KILL" "(exit 137) when it needed KILL" "$header"
}

test_no_probe_after_signal() {
    echo "TEST: once a signal has come no probe is started: the check is skipped as interrupted"
    local d rc
    # card: describe arms the signal hook; the card command must not run.
    d="$(make_sandbox)"
    cat > "$d/checks/carder" <<EOF
#!/usr/bin/env bash
case "\$1" in
    describe) touch '$d/marker'; printf 'needs: card\n' ;;
    run) exit 0 ;;
esac
EOF
    chmod +x "$d/checks/carder"
    printf '#!/usr/bin/env bash\ntouch %q\necho 0\n' "$d/card_ran" > "$d/card"
    chmod +x "$d/card"
    settings "$d" background_checks=carder "background_card_command=$d/card"
    rc=0; BG_TEST_SIGNAL_AFTER_WAIT="TERM:$d/marker" bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "card: the runner exits 143" "143" "$rc"
    assert_eq "card: the card probe did not run" "no" "$([ -e "$d/card_ran" ] && echo yes || echo no)"
    assert_eq "card: skipped as interrupted" "skipped: run interrupted (TERM)" "$(st "$d" _workspace carder)"

    # model: the model server address answers nothing; without the check
    # the probe runs and the reason is the server, not the signal.
    d="$(make_sandbox)"
    cat > "$d/checks/modeler" <<EOF
#!/usr/bin/env bash
case "\$1" in
    describe) touch '$d/marker'; printf 'needs: model\n' ;;
    run) exit 0 ;;
esac
EOF
    chmod +x "$d/checks/modeler"
    settings "$d" background_checks=modeler background_model=m background_model_url=http://127.0.0.1:9 "background_card_command=$d/card"
    printf '#!/usr/bin/env bash\necho 0\n' > "$d/card"; chmod +x "$d/card"
    rc=0; BG_TEST_SIGNAL_AFTER_WAIT="TERM:$d/marker" bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "model: the runner exits 143" "143" "$rc"
    assert_eq "model: skipped as interrupted, the model not asked" "skipped: run interrupted (TERM)" "$(st "$d" _workspace modeler)"
}

test_no_card_probe_after_signal_in_model_probe() {
    echo "TEST: a signal during the model probe: the card probe is not started"
    local d rc
    d="$(make_sandbox)"
    mkcheck "$d" modeler 'needs: model\n' '        exit 0'
    printf '#!/usr/bin/env bash\ntouch %q\necho 0\n' "$d/card_ran" > "$d/card"
    chmod +x "$d/card"
    # A stub curl stands in for the model server: it answers that the
    # model is installed, then sends TERM to the sandbox's runner while the
    # probe is still running (signal_runner_lines). The runner handles the
    # signal once the probe returns, with the model found.
    mkdir -p "$d/stubbin"
    { echo '#!/usr/bin/env bash'; echo "echo '{\"models\":[{\"name\":\"m\",\"model\":\"m\"}]}'"; signal_runner_lines "$d"; } > "$d/stubbin/curl"
    chmod +x "$d/stubbin/curl"
    settings "$d" background_checks=modeler background_model=m background_model_url=http://127.0.0.1:9 "background_card_command=$d/card"
    rc=0; PATH="$d/stubbin:$PATH" bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "the runner exits 143" "143" "$rc"
    assert_eq "the card probe did not run" "no" "$([ -e "$d/card_ran" ] && echo yes || echo no)"
    assert_eq "skipped as interrupted" "skipped: run interrupted (TERM)" "$(st "$d" _workspace modeler)"
}

# A stub that sends TERM to the sandbox's runner: its farthest ancestor
# whose command line is exactly `bash <d>/ws/.agent/scripts/background_checks.sh
# run`, the path compared whole (a subshell of the runner has the same
# command line, so the farthest match is the runner itself). Prints the
# lines to add to a stub script; takes the sandbox <d>.
#
# Rule for every test: a test signals only what it started, by pid or by
# its own sandbox's exact path, never by a pattern. The nightly run runs
# this suite inside the real runner, whose command line has the same shape
# (#706).
signal_runner_lines() {
    local d="$1"
    printf 'want=%q\n' "$d/ws/.agent/scripts/background_checks.sh"
    cat <<'EOF'
pid=$PPID; runner=""
while [ "$pid" -gt 1 ]; do
    mapfile -d '' -t argv < "/proc/$pid/cmdline" 2>/dev/null || argv=()
    if [ "${#argv[@]}" -eq 3 ] && [ "${argv[1]}" = "$want" ] && [ "${argv[2]}" = run ]; then runner="$pid"; fi
    pid="$(awk '{print $4}' "/proc/$pid/stat")"
done
[ -z "$runner" ] || kill -TERM "$runner"
EOF
}

test_signal_during_probe_is_interrupted() {
    echo "TEST: a signal during a probe is recorded as run interrupted, not as what the probe saw"
    local d rc
    # model: the stub curl signals the runner and answers nothing.
    d="$(make_sandbox)"
    mkcheck "$d" modeler 'needs: model\n' '        exit 0'
    printf '#!/usr/bin/env bash\necho 0\n' > "$d/card"; chmod +x "$d/card"
    mkdir -p "$d/stubbin"
    { echo '#!/usr/bin/env bash'; signal_runner_lines "$d"; echo 'exit 7'; } > "$d/stubbin/curl"
    chmod +x "$d/stubbin/curl"
    settings "$d" background_checks=modeler background_model=m background_model_url=http://127.0.0.1:9 "background_card_command=$d/card"
    rc=0; PATH="$d/stubbin:$PATH" bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "model: the runner exits 143" "143" "$rc"
    assert_eq "model: interrupted, not 'not answering'" "skipped: run interrupted (TERM)" "$(st "$d" _workspace modeler)"

    # card: the card command signals the runner and reads busy.
    d="$(make_sandbox)"
    mkcheck "$d" carder 'needs: card\n' '        exit 0'
    { echo '#!/usr/bin/env bash'; echo 'echo 99'; signal_runner_lines "$d"; } > "$d/card"
    chmod +x "$d/card"
    settings "$d" background_checks=carder "background_card_command=$d/card"
    rc=0; bg "$d" run >/dev/null 2>&1 || rc=$?
    assert_eq "card: the runner exits 143" "143" "$rc"
    assert_eq "card: interrupted, not 'card busy'" "skipped: run interrupted (TERM)" "$(st "$d" _workspace carder)"
}

test_signal_stub_spares_an_outer_runner() {
    echo "TEST: the signalling stub stops its own sandbox's runner, never an outer runner (#706)"
    local d rc outer
    # The nightly run runs this suite inside the real runner, whose command
    # line has the same shape as the sandbox runner's. A decoy stands in
    # for it: a script at another <path>/.agent/scripts/background_checks.sh,
    # started as `bash <path> run`, that starts the sandbox runner (bg's
    # directory and environment, repeated) and records a TERM it receives.
    d="$(make_sandbox)"
    mkcheck "$d" modeler 'needs: model\n' '        exit 0'
    printf '#!/usr/bin/env bash\necho 0\n' > "$d/card"; chmod +x "$d/card"
    mkdir -p "$d/stubbin"
    { echo '#!/usr/bin/env bash'; signal_runner_lines "$d"; echo 'exit 7'; } > "$d/stubbin/curl"
    chmod +x "$d/stubbin/curl"
    settings "$d" background_checks=modeler background_model=m background_model_url=http://127.0.0.1:9 "background_card_command=$d/card"
    outer="$d/outer/.agent/scripts/background_checks.sh"
    mkdir -p "$(dirname "$outer")"
    {
        echo '#!/usr/bin/env bash'
        printf 'trap %q TERM\n' "touch $(printf %q "$d/outer_signalled")"
        printf 'cd %q || exit 1\n' "$d/ws"
        printf 'rc=0; BG_CHECKS_DIR=%q ROS_ROOT_DIR=%q PATH=%q %q run >/dev/null 2>&1 || rc=$?\n' \
            "$d/checks" "$d/rosroot" "$d/stubbin:$PATH" "$d/ws/.agent/scripts/background_checks.sh"
        printf 'echo "$rc" > %q\n' "$d/inner_rc"
    } > "$outer"
    chmod +x "$outer"
    rc=0; bash "$outer" run || rc=$?
    assert_eq "the decoy finished" "0" "$rc"
    assert_eq "the sandbox runner exits 143" "143" "$(cat "$d/inner_rc" 2>/dev/null || echo none)"
    assert_eq "the sandbox runner was interrupted" "skipped: run interrupted (TERM)" "$(st "$d" _workspace modeler)"
    assert_eq "the outer runner was not signalled" "no" "$([ -e "$d/outer_signalled" ] && echo yes || echo no)"
}

test_card_probe_worker_does_not_hold_the_run() {
    echo "TEST: a card probe worker that ignores TERM and keeps stdout open holds neither the run nor a stop"
    local d t0 took left rc
    # No signal: the card command prints its reading and exits, leaving the
    # worker behind on its stdout.
    d="$(make_sandbox)"
    mkcheck "$d" carder 'needs: card\n' '        exit 0'
    cat > "$d/card" <<EOF
#!/usr/bin/env bash
( trap '' TERM; exec sleep 27 ) &
echo \$! > '$d/worker.pid'
echo 5
EOF
    chmod +x "$d/card"
    settings "$d" background_checks=carder "background_card_command=$d/card"
    t0="$(date +%s)"
    BG_KILL_GRACE=2 bg "$d" run >/dev/null 2>&1 || true
    took=$(( $(date +%s) - t0 ))
    assert_eq "the run did not wait for the worker (took ${took}s)" "yes" "$([ "$took" -lt 15 ] && echo yes || echo no)"
    assert_eq "the reading is kept" "5%" "$(res "$d" _workspace '.checks.carder.card')"
    assert_eq "the check ran" "ran: " "$(st "$d" _workspace carder)"
    left="$(cat "$d/worker.pid" 2>/dev/null || true)"
    assert_eq "the worker is gone" "no" "$([ -n "$left" ] && kill -0 "$left" 2>/dev/null && echo yes || echo no)"

    # A stop during the probe: the card command itself ignores TERM and
    # holds its stdout; the stop is not held for the probe's 30 s.
    d="$(make_sandbox)"
    mkcheck "$d" carder 'needs: card\n' '        exit 0'
    cat > "$d/card" <<EOF
#!/usr/bin/env bash
trap '' TERM
env BG_TEST_LEFTOVER='$d' sleep 33 &
echo \$! > '$d/worker.pid'
touch '$d/marker'
wait
EOF
    chmod +x "$d/card"
    settings "$d" background_checks=carder "background_card_command=$d/card"
    BG_KILL_GRACE=2 start_runner "$d" run
    for _ in $(seq 1 150); do [ -e "$d/marker" ] && break; sleep 0.1; done
    t0="$(date +%s)"
    signal_runner TERM "$d"
    rc=0; wait "$RUNNER_PID" || rc=$?
    took=$(( $(date +%s) - t0 ))
    assert_eq "stop: the runner exits 143" "143" "$rc"
    assert_eq "stop: at once (took ${took}s)" "yes" "$([ "$took" -lt 15 ] && echo yes || echo no)"
    assert_eq "stop: interrupted" "skipped: run interrupted (TERM)" "$(st "$d" _workspace carder)"
    assert_eq "stop: the worker is gone" "0" "$(stop_leftover "$d/worker.pid" "$d")"
}

# Run the tests named as arguments, or every test.
ALL_TESTS=(
    test_nothing_switched_on
    test_absent_store_key
    test_store_created
    test_none_values
    test_workspace_bad_name
    test_malformed_project_file_and_registry
    test_one_root_many_outcomes
    test_model_and_card
    test_check_timeout
    test_run_limit_skips_later_checks
    test_card_probe_cut
    test_deadline_inside_a_check
    test_budget_counts_the_sweep
    test_lock_held
    test_exit_cleanup_matches_the_mark
    test_result_shape_and_dropout
    test_result_atomic
    test_only_check_keeps_others
    test_dry_run
    test_describe_sees_the_root
    test_check_grace
    test_repos_single_project
    test_repos_many
    test_repos_adapter_failure
    test_backstop
    test_backstop_other_process
    test_backstop_other_process_commit
    test_mark_wrong
    test_mark_wrong_timeout_and_none
    test_large_output
    test_two_values_in_counts_and_measure
    test_exit_124_and_137_are_not_timeouts
    test_backstop_repo_identity
    test_backstop_broken_repo
    test_adapter_repos_bounded
    test_glob_words
    test_run_limit_leading_zero
    test_unwritable_store
    test_store_inside_repo
    test_backstop_already_dirty
    test_findings_one_object_per_line
    test_check_with_bad_previous_file
    test_work_dirs_cleaned
    test_dry_run_listing
    test_parent_root_and_root_filter
    test_grace_zero_clamped
    test_empty_root_and_check
    test_relative_checks_dir
    test_check_name_in_c_locale
    test_card_probe_stdout_only
    test_skip_reason_regular_file
    test_mark_wrong_without_bg_out
    test_finding_fields_required
    test_evidence_and_first_seen_validated
    test_bg_deadline_exported
    test_snapshot_diff_collation
    test_switched_off_root_loses_its_file
    test_switched_on_root_kept_with_many_roots
    test_interrupt_stops_the_run
    test_signal_after_check_exited
    test_leftover_worker_stopped
    test_describe_leftover_does_not_hold_the_run
    test_git_dir_from_the_caller_ignored
    test_switched_off_skips_symlinks
    test_describe_write_seen
    test_snapshots_inside_the_budget
    test_second_snapshot_kept_inside_the_deadline
    test_stop_snapshot_capped
    test_stop_snapshot_cap_only_after_signal
    test_stop_snapshot_cap_in_header
    test_no_probe_after_signal
    test_no_card_probe_after_signal_in_model_probe
    test_signal_during_probe_is_interrupted
    test_signal_stub_spares_an_outer_runner
    test_card_probe_worker_does_not_hold_the_run
    test_runner_does_not_fetch
    test_runner_drops_test_suite_hooks
)
for t in "${@:-${ALL_TESTS[@]}}"; do "$t"; done

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
