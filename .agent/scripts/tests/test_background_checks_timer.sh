#!/usr/bin/env bash
# .agent/scripts/tests/test_background_checks_timer.sh
# Tests for .agent/scripts/background_checks_timer.sh (issue #644 part (d)):
# the nightly timer's install, remove and status. install: --dry-run writes
# and runs nothing; the two units hold every line (ExecStart the main
# checkout's runner, oneshot, KillMode=mixed, TimeoutStartSec from
# background_run_limit, TimeoutStopSec=240, the cleaned PATH, no After=,
# the time, Persistent, RandomizedDelaySec, WantedBy); daemon-reload and
# never enable or start without --enable; a repeat install rewrites
# nothing; another ExecStart, an unset background_results, an all-bad PATH
# and bad options refuse. remove: disables first only when enabled or
# active, then deletes and reloads, and leaves the store alone. status:
# matching, the time limits differing, another ExecStart, a hand edit, a
# different caller PATH (never drift), lingering, the timer's state, a
# systemctl that does not answer or is missing. TimeoutStopSec is checked
# against the runner's own GRACE and STOP_SNAPSHOT_CAP, and
# `systemd-analyze --user verify` reads the generated files when present.
#
# Hermetic: nothing here installs a unit, starts or enables a timer, runs
# daemon-reload or touches the user's systemd. Every run of the script has
# HOME and XDG_CONFIG_HOME in a `mktemp -d` sandbox (honours TMPDIR), its
# --unit-dir there (or the default under the sandbox's XDG_CONFIG_HOME),
# an environment emptied by `env -i`, and a PATH built here: a folder of
# links to just the tools the script needs (no systemctl, no loginctl),
# then a folder holding a stub systemctl and one holding a stub loginctl,
# each logging every call, then /usr/share and /etc (real directories
# holding neither tool, so the recorded PATH has something to keep). The
# sandbox workspace is a git repository holding a copy of the checkout's
# .agent/scripts. The real unit directory's listing is taken before and
# checked unchanged after every case.
#
# Run: bash .agent/scripts/tests/test_background_checks_timer.sh

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(dirname "$(dirname "$(dirname "$SCRIPT_DIR")")")"

PASS=0
FAIL=0
SKIP=0

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        echo "  PASS: $label"; PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"; echo "    expected: ${expected}"; echo "    actual:   ${actual}"; FAIL=$((FAIL + 1))
    fi
}

assert_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        echo "  PASS: $label"; PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"; echo "    needle:   ${needle}"; echo "    haystack: ${haystack}"; FAIL=$((FAIL + 1))
    fi
}

assert_not_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        echo "  PASS: $label"; PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"; echo "    unwanted: ${needle}"; echo "    haystack: ${haystack}"; FAIL=$((FAIL + 1))
    fi
}

# ---- The real unit directory, read before anything runs ----

REAL_UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
real_listing() {
    if [ -e "$REAL_UNIT_DIR" ]; then
        find "$REAL_UNIT_DIR" -printf '%p %y %s %T@\n' 2>/dev/null | sort
    else
        echo absent
    fi
}
REAL_BEFORE="$(real_listing)"
check_real_unchanged() {
    assert_eq "the real unit directory is unchanged" "$REAL_BEFORE" "$(real_listing)"
}

# ---- Sandbox ----

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

gitq() { git -c user.name=t -c user.email=t@example.invalid -c init.defaultBranch=main "$@"; }

# The folder of links: the tools the script (and its sourced helpers and
# git) use, and no systemctl or loginctl.
LINKS="$SANDBOX/links"
mkdir -p "$LINKS"
for tool in bash sh env dirname basename git sed head cat mktemp chmod mv rm mkdir id grep cut tr \
    sort readlink realpath ls date stat timeout flock jq uname; do
    if p="$(command -v "$tool" 2>/dev/null)" && [ -x "$p" ]; then ln -s "$p" "$LINKS/$tool"; fi
done

# The stub systemctl: logs each call with the number of unit files in
# STUB_UNIT_DIR at that moment; STUB_FAIL=1 answers nothing and fails every
# call; is-enabled and is-active answer STUB_ENABLED and STUB_ACTIVE; show
# answers STUB_NEXT.
SYSD="$SANDBOX/stub_systemctl"
mkdir -p "$SYSD"
cat > "$SYSD/systemctl" <<'EOF'
#!/usr/bin/env bash
n=0
for f in "$STUB_UNIT_DIR"/agent-workspace-background-checks.*; do [ -e "$f" ] && n=$((n + 1)); done
echo "$* files=$n" >> "$STUB_LOG"
if [ "${STUB_FAIL:-0}" = 1 ]; then echo "Failed to connect to bus" >&2; exit 1; fi
args=" $* "
case "$args" in
    *" is-enabled "*) echo "${STUB_ENABLED:-disabled}"; [ "${STUB_ENABLED:-disabled}" = enabled ] ;;
    *" is-active "*) echo "${STUB_ACTIVE:-inactive}"; [ "${STUB_ACTIVE:-inactive}" = active ] ;;
    *" show "*) echo "${STUB_NEXT:-}" ;;
    *) exit 0 ;;
esac
EOF
LOGIN="$SANDBOX/stub_loginctl"
mkdir -p "$LOGIN"
cat > "$LOGIN/loginctl" <<'EOF'
#!/usr/bin/env bash
echo "loginctl $*" >> "$STUB_LOG"
[ "${STUB_LINGER:-no}" != fail ] || exit 1
echo "Linger=${STUB_LINGER:-no}"
EOF
chmod +x "$SYSD/systemctl" "$LOGIN/loginctl"

GOOD_DIRS="/usr/share:/etc"
for g in /usr/share /etc; do
    if [ -e "$g/systemctl" ] || [ -e "$g/loginctl" ]; then
        echo "ERROR: $g holds systemctl or loginctl; this suite cannot build a PATH without them" >&2; exit 1
    fi
done
FULL_PATH="$LINKS:$SYSD:$LOGIN:$GOOD_DIRS"

HOME_SB="$SANDBOX/home"
mkdir -p "$HOME_SB/.config"

# A fresh sandbox workspace with its settings (background_results set
# unless --no-store), a store and a log. Sets WS, MAIN, UNITS, LOG, STORE.
new_ws() {
    local d
    d="$(mktemp -d -p "$SANDBOX")"
    WS="$d/ws"
    mkdir -p "$WS/.agent"
    cp -r "$REAL_ROOT/.agent/scripts" "$WS/.agent/scripts"
    rm -rf "$WS/.agent/scripts/tests"
    printf '.agent/settings.local\n' > "$WS/.gitignore"
    gitq -C "$WS" init --quiet
    gitq -C "$WS" add -A
    gitq -C "$WS" commit --quiet -m sandbox
    MAIN="$(cd "$WS" && pwd -P)"
    UNITS="$d/units"
    LOG="$d/log"
    STORE="$d/store"
    : > "$LOG"
    mkdir -p "$STORE/_workspace"
    echo '{"kept":true}' > "$STORE/_workspace/results.json"
    if [ "${1:-}" = --no-store ]; then
        : > "$WS/.agent/settings.local"
    else
        echo "background_results=$STORE" > "$WS/.agent/settings.local"
    fi
}

# Run the sandbox's script with an emptied environment and <PATH>; extra
# NAME=value words before `--`. Output (stdout and stderr) in OUT, exit
# code in RC.
OUT=""; RC=0
run_with() {  # <PATH> [NAME=value...] -- <args>...
    local path="$1"; shift
    local -a extra=()
    # TMPDIR goes through, so the script drops the sandbox's folders from
    # the recorded PATH wherever the sandbox is.
    [ -z "${TMPDIR:-}" ] || extra+=("TMPDIR=$TMPDIR")
    while [ $# -gt 0 ] && [ "$1" != -- ]; do extra+=("$1"); shift; done
    shift
    RC=0
    OUT="$(cd "$WS" && /usr/bin/env -i HOME="$HOME_SB" XDG_CONFIG_HOME="$HOME_SB/.config" PATH="$path" \
        STUB_LOG="$LOG" STUB_UNIT_DIR="$UNITS" "${extra[@]}" \
        "$WS/.agent/scripts/background_checks_timer.sh" "$@" 2>&1)" || RC=$?
}
tm() { run_with "$FULL_PATH" "$@"; }

svc() { cat "$UNITS/agent-workspace-background-checks.service" 2>/dev/null; }
tmr() { cat "$UNITS/agent-workspace-background-checks.timer" 2>/dev/null; }
mtimes() { stat -c '%y' "$UNITS"/agent-workspace-background-checks.* 2>/dev/null; }
writes_in_log() { grep -E '^--user (daemon-reload|enable|disable|start|restart|stop)' "$LOG" || true; }

# ---- install ----

test_dry_run() {
    echo "TEST: install --dry-run prints both units, writes no file and calls no systemctl"
    new_ws
    tm -- install --dry-run --unit-dir "$UNITS" --enable
    assert_eq "exit 0" "0" "$RC"
    assert_contains "the service is printed" "ExecStart=$MAIN/.agent/scripts/background_checks.sh run" "$OUT"
    assert_contains "the timer is printed" "OnCalendar=*-*-* 02:30" "$OUT"
    assert_eq "no unit directory" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_install_writes_units() {
    echo "TEST: install writes both units with every line, reloads, and neither enables nor starts"
    new_ws
    run_with "rel/bin:/nonexistent/bin:$LINKS:$SYSD:$LOGIN:/usr/share:/usr/share:$SANDBOX:/tmp:/etc" -- install --unit-dir "$UNITS"
    assert_eq "exit 0" "0" "$RC"
    local s t
    s="$(svc)"; t="$(tmr)"
    assert_contains "Type=oneshot" $'\nType=oneshot\n' "$s"
    assert_contains "WorkingDirectory is the main checkout" $'\n'"WorkingDirectory=$MAIN"$'\n' "$s"
    assert_contains "ExecStart is the main checkout's runner, absolute" $'\n'"ExecStart=$MAIN/.agent/scripts/background_checks.sh run"$'\n' "$s"
    assert_contains "KillMode=mixed" $'\nKillMode=mixed\n' "$s"
    assert_contains "Nice=10" $'\nNice=10\n' "$s"
    assert_contains "TimeoutStartSec for the default limit" $'\nTimeoutStartSec=7800\n' "$s"
    assert_contains "TimeoutStopSec=240" $'\nTimeoutStopSec=240' "$s"
    assert_contains "the PATH recorded cleaned: no relative, missing, duplicate or temporary entry" \
        $'\nEnvironment=PATH=/usr/share:/etc\n' "$s"
    assert_not_contains "no After= line" "After=" "$s$t"
    assert_not_contains "the service has no [Install]" "[Install]" "$s"
    assert_contains "OnCalendar default" $'\nOnCalendar=*-*-* 02:30\n' "$t"
    assert_contains "Persistent" $'\nPersistent=true\n' "$t"
    assert_contains "RandomizedDelaySec" $'\nRandomizedDelaySec=10m\n' "$t"
    assert_contains "the timer's unit" $'\nUnit=agent-workspace-background-checks.service\n' "$t"
    assert_contains "WantedBy" $'\nWantedBy=timers.target' "$t"
    assert_eq "the stub log: daemon-reload only" "--user daemon-reload files=2" "$(cat "$LOG")"
    assert_contains "says the timer is not enabled" "not enabled" "$OUT"
    check_real_unchanged
}

test_install_limit_and_time() {
    echo "TEST: TimeoutStartSec follows background_run_limit; --time sets OnCalendar"
    new_ws
    echo "background_run_limit=3600" >> "$WS/.agent/settings.local"
    tm -- install --unit-dir "$UNITS" --time 03:15
    assert_eq "exit 0" "0" "$RC"
    assert_contains "TimeoutStartSec for 3600" $'\nTimeoutStartSec=4200\n' "$(svc)"
    assert_contains "OnCalendar with --time 03:15" $'\nOnCalendar=*-*-* 03:15\n' "$(tmr)"
    # A repeat install without --time keeps the installed time.
    tm -- install --unit-dir "$UNITS"
    assert_contains "a repeat install keeps 03:15" $'\nOnCalendar=*-*-* 03:15\n' "$(tmr)"
    check_real_unchanged
}

test_install_default_unit_dir() {
    echo "TEST: without --unit-dir the units go under XDG_CONFIG_HOME (the sandbox's)"
    new_ws
    UNITS="$HOME_SB/.config/systemd/user"
    tm -- install
    assert_eq "exit 0" "0" "$RC"
    assert_eq "the service is in the sandbox's default directory" "yes" "$([ -f "$UNITS/agent-workspace-background-checks.service" ] && echo yes || echo no)"
    rm -rf "$HOME_SB/.config/systemd"
    check_real_unchanged
}

test_install_all_bad_path() {
    echo "TEST: a PATH with nothing left to record once cleaned refuses (exit 2) and writes nothing"
    new_ws
    run_with "rel:/nonexistent:$LINKS:$SYSD:$LOGIN" -- install --unit-dir "$UNITS"
    assert_eq "exit 2" "2" "$RC"
    assert_contains "says why" "no directory of PATH is left" "$OUT"
    assert_eq "no file" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_install_enable() {
    echo "TEST: --enable adds exactly enable --now of the timer"
    new_ws
    tm -- install --unit-dir "$UNITS" --enable
    assert_eq "exit 0" "0" "$RC"
    assert_eq "the stub log" $'--user daemon-reload files=2\n--user enable --now agent-workspace-background-checks.timer files=2' "$(cat "$LOG")"
    check_real_unchanged
}

test_install_repeat_unchanged() {
    echo "TEST: a second install says unchanged and rewrites nothing"
    local before
    new_ws
    tm -- install --unit-dir "$UNITS"
    before="$(mtimes)"
    : > "$LOG"
    sleep 0.05
    tm -- install --unit-dir "$UNITS"
    assert_eq "exit 0" "0" "$RC"
    assert_contains "says unchanged" "unchanged: $UNITS/agent-workspace-background-checks.service" "$OUT"
    assert_eq "mtimes kept" "$before" "$(mtimes)"
    assert_eq "no reload when nothing changed" "" "$(writes_in_log)"
    check_real_unchanged
}

test_install_other_execstart() {
    echo "TEST: install over a unit with another ExecStart refuses; --force replaces it"
    new_ws
    tm -- install --unit-dir "$UNITS"
    sed -i 's|^ExecStart=.*|ExecStart=/elsewhere/.agent/scripts/background_checks.sh run|' "$UNITS/agent-workspace-background-checks.service"
    : > "$LOG"
    tm -- install --unit-dir "$UNITS"
    assert_eq "exit 2" "2" "$RC"
    assert_contains "names the other path" "/elsewhere/.agent/scripts/background_checks.sh" "$OUT"
    assert_contains "the file is untouched" "ExecStart=/elsewhere/" "$(svc)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    tm -- install --unit-dir "$UNITS" --force
    assert_eq "--force: exit 0" "0" "$RC"
    assert_contains "--force: replaced" "ExecStart=$MAIN/.agent/scripts/background_checks.sh run" "$(svc)"
    check_real_unchanged
}

test_install_no_store() {
    echo "TEST: install with background_results unset refuses (exit 2) and writes nothing"
    new_ws --no-store
    tm -- install --unit-dir "$UNITS" --enable
    assert_eq "exit 2" "2" "$RC"
    assert_contains "names the setting" "background_results is not set" "$OUT"
    assert_eq "no file" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_bad_options() {
    echo "TEST: bad --time, --after (gone) and unknown options exit 1"
    new_ws
    local a
    for a in "--time 25:00" "--time 2:5" "--after ollama.service" "--bogus"; do
        # shellcheck disable=SC2086  # the words are the arguments
        tm -- install --unit-dir "$UNITS" $a
        assert_eq "install $a: exit 1" "1" "$RC"
    done
    tm -- status --dry-run --unit-dir "$UNITS"
    assert_eq "status --dry-run: exit 1" "1" "$RC"
    tm -- remove --enable --unit-dir "$UNITS"
    assert_eq "remove --enable: exit 1" "1" "$RC"
    assert_eq "no file" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_install_without_systemctl() {
    echo "TEST: without systemctl install writes the files and says the reload was skipped; --enable exits 2"
    new_ws
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- install --unit-dir "$UNITS"
    assert_eq "exit 0" "0" "$RC"
    assert_contains "says the reload was skipped" "daemon-reload skipped" "$OUT"
    assert_eq "the files are written" "yes" "$([ -f "$UNITS/agent-workspace-background-checks.timer" ] && echo yes || echo no)"
    new_ws
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- install --unit-dir "$UNITS" --enable
    assert_eq "--enable: exit 2" "2" "$RC"
    assert_eq "--enable: the files are written" "yes" "$([ -f "$UNITS/agent-workspace-background-checks.service" ] && echo yes || echo no)"
    check_real_unchanged
}

# ---- remove ----

test_remove() {
    echo "TEST: remove disables first only when enabled, deletes both files, then reloads; leaves the store"
    new_ws
    tm -- install --unit-dir "$UNITS"
    mkdir -p "$UNITS/timers.target.wants"
    ln -s "$UNITS/agent-workspace-background-checks.timer" "$UNITS/timers.target.wants/agent-workspace-background-checks.timer"
    : > "$LOG"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active -- remove --unit-dir "$UNITS"
    assert_eq "exit 0" "0" "$RC"
    assert_eq "the order: disable with the files there, then reload with them gone" \
        $'--user disable --now agent-workspace-background-checks.timer files=2\n--user daemon-reload files=0' "$(writes_in_log)"
    assert_eq "both files gone" "0" "$(find "$UNITS" -name 'agent-workspace-background-checks.*' | wc -l)"
    assert_eq "the enable link gone" "no" "$([ -L "$UNITS/timers.target.wants/agent-workspace-background-checks.timer" ] && echo yes || echo no)"
    assert_eq "the store untouched" '{"kept":true}' "$(cat "$STORE/_workspace/results.json")"

    new_ws
    tm -- install --unit-dir "$UNITS"
    : > "$LOG"
    tm STUB_ENABLED=disabled STUB_ACTIVE=inactive -- remove --unit-dir "$UNITS"
    assert_eq "disabled: exit 0" "0" "$RC"
    assert_eq "disabled: reload only" "--user daemon-reload files=0" "$(writes_in_log)"

    : > "$LOG"
    tm -- remove --unit-dir "$UNITS"
    assert_eq "absent: exit 0" "0" "$RC"
    assert_contains "absent: says so" "nothing to remove" "$OUT"
    assert_eq "absent: no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_remove_dry_run() {
    echo "TEST: remove --dry-run deletes nothing and runs no write"
    new_ws
    tm -- install --unit-dir "$UNITS"
    : > "$LOG"
    tm STUB_ENABLED=enabled -- remove --dry-run --unit-dir "$UNITS"
    assert_eq "exit 0" "0" "$RC"
    assert_contains "would disable" "would run: systemctl --user disable --now" "$OUT"
    assert_eq "the files stay" "2" "$(find "$UNITS" -name 'agent-workspace-background-checks.*' | wc -l)"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

# ---- status ----

test_status_not_installed() {
    echo "TEST: status with nothing installed"
    new_ws
    tm -- status --unit-dir "$UNITS"
    assert_eq "exit 0" "0" "$RC"
    assert_contains "service not installed" "service: not installed" "$OUT"
    assert_contains "timer not installed" "timer: not installed" "$OUT"
    assert_contains "the journal command" "journalctl --user -u agent-workspace-background-checks.service" "$OUT"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

test_status_matching_and_limits() {
    echo "TEST: status matching; the time limits differing after background_run_limit changes"
    new_ws
    tm -- install --unit-dir "$UNITS"
    : > "$LOG"
    tm -- status --unit-dir "$UNITS"
    assert_contains "service matches" "service: matches what install would write" "$OUT"
    assert_contains "timer matches" "timer: matches what install would write (nightly at 02:30)" "$OUT"
    assert_contains "ExecStart is this checkout's" "(this main checkout's runner)" "$OUT"
    assert_not_contains "no differing limits" "the time limits differ" "$OUT"
    echo "background_run_limit=3600" >> "$WS/.agent/settings.local"
    tm -- status --unit-dir "$UNITS"
    assert_contains "the differing-limits line, both numbers" \
        "the time limits differ (unit 7800 s, settings 4200 s): run \`install\` again" "$OUT"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

test_status_other_execstart_and_hand_edit() {
    echo "TEST: status names another ExecStart and a hand-edited line"
    new_ws
    tm -- install --unit-dir "$UNITS"
    sed -i 's|^ExecStart=.*|ExecStart=/elsewhere/.agent/scripts/background_checks.sh run|' "$UNITS/agent-workspace-background-checks.service"
    tm -- status --unit-dir "$UNITS"
    assert_contains "another ExecStart" "ExecStart: /elsewhere/.agent/scripts/background_checks.sh run, not this main checkout's runner" "$OUT"
    assert_contains "the service differs" "service: differs from what install would write" "$OUT"
    new_ws
    tm -- install --unit-dir "$UNITS"
    sed -i 's|^Nice=10$|Nice=5|' "$UNITS/agent-workspace-background-checks.service"
    : > "$LOG"
    tm -- status --unit-dir "$UNITS"
    assert_contains "the hand-edited line" "line 9: unit 'Nice=5', install would write 'Nice=10'" "$OUT"
    sed -i 's|^Persistent=true$|Persistent=false|' "$UNITS/agent-workspace-background-checks.timer"
    tm -- status --unit-dir "$UNITS"
    assert_contains "a hand-edited timer" "timer: differs from what install would write, line 6: unit 'Persistent=false'" "$OUT"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

test_status_other_path() {
    echo "TEST: units installed from one PATH match from another; the recorded PATH is a fact, not drift"
    local before
    new_ws
    tm -- install --unit-dir "$UNITS"
    before="$(mtimes)"
    : > "$LOG"
    run_with "$LINKS:$SYSD:$LOGIN:/etc" -- status --unit-dir "$UNITS"
    assert_contains "matches" "service: matches what install would write" "$OUT"
    assert_contains "shows the recorded PATH" "recorded PATH: /usr/share:/etc" "$OUT"
    sleep 0.05
    run_with "$LINKS:$SYSD:$LOGIN:/etc" -- install --unit-dir "$UNITS"
    assert_eq "repeat install: exit 0" "0" "$RC"
    assert_contains "repeat install: unchanged" "unchanged: $UNITS/agent-workspace-background-checks.service" "$OUT"
    assert_eq "repeat install: mtimes kept" "$before" "$(mtimes)"
    assert_eq "no write call" "" "$(writes_in_log)"
    run_with "$LINKS:$SYSD:$LOGIN:/etc" -- install --unit-dir "$UNITS" --force
    assert_contains "--force records the new shell's PATH" $'\nEnvironment=PATH=/etc\n' "$(svc)"
    check_real_unchanged
}

test_status_lingering() {
    echo "TEST: status shows the lingering setting read-only, asked for id -un"
    new_ws
    tm STUB_LINGER=yes -- status --unit-dir "$UNITS"
    assert_contains "Linger=yes" "lingering: yes" "$OUT"
    assert_contains "asked for the user from id -un, with USER unset" "loginctl show-user $(id -un) -p Linger" "$(cat "$LOG")"
    tm STUB_LINGER=no -- status --unit-dir "$UNITS"
    assert_contains "Linger=no, with what it means" "lingering: no (the timer fires only while a session of" "$OUT"
    assert_contains "Linger=no: never changed here" "this script never changes it" "$OUT"
    run_with "$LINKS:$SYSD:$GOOD_DIRS" -- status --unit-dir "$UNITS"
    assert_contains "loginctl missing" "lingering: not asked" "$OUT"
    assert_not_contains "no set-linger call" "enable-linger" "$(cat "$LOG")"
    check_real_unchanged
}

test_status_timer_state() {
    echo "TEST: status asks systemctl for the timer's state; no answer is 'could not be asked', never 'disabled'"
    new_ws
    tm -- install --unit-dir "$UNITS"
    : > "$LOG"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active "STUB_NEXT=Sat 2026-12-05 02:34:00 EST" -- status --unit-dir "$UNITS"
    assert_contains "enabled" "timer enabled: enabled" "$OUT"
    assert_contains "active" "timer active: active" "$OUT"
    assert_contains "the next run" "next run: Sat 2026-12-05 02:34:00 EST" "$OUT"
    tm STUB_FAIL=1 -- status --unit-dir "$UNITS"
    assert_eq "no answer: exit 0" "0" "$RC"
    assert_contains "no answer: could not be asked" "timer state: could not be asked (systemctl --user did not answer)" "$OUT"
    assert_not_contains "no answer: never disabled" "disabled" "$OUT"
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- status --unit-dir "$UNITS"
    assert_eq "no systemctl: exit 0" "0" "$RC"
    assert_contains "no systemctl: could not be asked" "timer state: could not be asked (systemctl not found)" "$OUT"
    assert_eq "no write call in any status" "" "$(writes_in_log)"
    check_real_unchanged
}

# ---- The stop timeout and the runner ----

test_stop_timeout_derivation() {
    echo "TEST: TimeoutStopSec is at least the runner's 3 x GRACE + STOP_SNAPSHOT_CAP"
    local runner grace cap stop
    runner="$REAL_ROOT/.agent/scripts/background_checks.sh"
    grace="$(sed -n 's/^GRACE="\${BG_KILL_GRACE:-\([0-9]*\)}"$/\1/p' "$runner")"
    cap="$(sed -n 's/^STOP_SNAPSHOT_CAP="\${BG_STOP_SNAPSHOT_CAP:-\([0-9]*\)}"$/\1/p' "$runner")"
    new_ws
    tm -- install --unit-dir "$UNITS"
    stop="$(sed -n 's/^TimeoutStopSec=//p' "$UNITS/agent-workspace-background-checks.service")"
    assert_eq "the runner's GRACE is read" "yes" "$([[ "$grace" =~ ^[0-9]+$ ]] && echo yes || echo no)"
    assert_eq "the runner's STOP_SNAPSHOT_CAP is read" "yes" "$([[ "$cap" =~ ^[0-9]+$ ]] && echo yes || echo no)"
    assert_eq "TimeoutStopSec ($stop) >= 3 x $grace + $cap" "yes" \
        "$([[ "$stop" =~ ^[0-9]+$ ]] && [[ "$grace" =~ ^[0-9]+$ ]] && [[ "$cap" =~ ^[0-9]+$ ]] && [ "$stop" -ge $(( 3 * grace + cap )) ] && echo yes || echo no)"
    check_real_unchanged
}

test_systemd_analyze_verify() {
    echo "TEST: systemd-analyze --user verify accepts the generated units (only when present)"
    local sa out rc=0
    if ! sa="$(command -v systemd-analyze)"; then
        echo "  SKIP: systemd-analyze not found"; SKIP=$((SKIP + 1)); return 0
    fi
    new_ws
    tm -- install --unit-dir "$UNITS"
    # Reads the two files only; HOME, XDG_CONFIG_HOME and XDG_RUNTIME_DIR
    # point into the sandbox, so its user search path is the sandbox's.
    mkdir -p "$SANDBOX/runtime"; chmod 700 "$SANDBOX/runtime"
    out="$(cd "$UNITS" && /usr/bin/env -i HOME="$HOME_SB" XDG_CONFIG_HOME="$HOME_SB/.config" \
        XDG_RUNTIME_DIR="$SANDBOX/runtime" PATH="$LINKS:$GOOD_DIRS" \
        "$sa" --user verify "$UNITS/agent-workspace-background-checks.service" \
        "$UNITS/agent-workspace-background-checks.timer" 2>&1)" || rc=$?
    assert_eq "verify exits 0 (output: ${out:-none})" "0" "$rc"
    assert_eq "verify says nothing" "" "$out"
    check_real_unchanged
}

ALL_TESTS=(
    test_dry_run
    test_install_writes_units
    test_install_limit_and_time
    test_install_default_unit_dir
    test_install_all_bad_path
    test_install_enable
    test_install_repeat_unchanged
    test_install_other_execstart
    test_install_no_store
    test_bad_options
    test_install_without_systemctl
    test_remove
    test_remove_dry_run
    test_status_not_installed
    test_status_matching_and_limits
    test_status_other_execstart_and_hand_edit
    test_status_other_path
    test_status_lingering
    test_status_timer_state
    test_stop_timeout_derivation
    test_systemd_analyze_verify
)
for t in "${@:-${ALL_TESTS[@]}}"; do "$t"; done

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed, ${SKIP} skipped ==="
[[ $FAIL -eq 0 ]]
