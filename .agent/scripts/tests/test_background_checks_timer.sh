#!/usr/bin/env bash
# .agent/scripts/tests/test_background_checks_timer.sh
# Tests for .agent/scripts/background_checks_timer.sh (issue #644 part (d)):
# the nightly timer's install, remove and status. install: --dry-run writes
# and runs nothing; the two units hold every line (ExecStart the main
# checkout's runner, oneshot, KillMode=mixed, TimeoutStartSec from
# background_run_limit, TimeoutStopSec=240, the cleaned PATH, no After=,
# the time, Persistent, RandomizedDelaySec, WantedBy); daemon-reload on
# every install (so a failed or skipped one is retried) and never enable
# or start without --enable; a repeat install rewrites nothing and
# re-cleans the PATH it keeps; another ExecStart, an unset
# background_results, a missing runner, an all-bad PATH and bad options
# refuse; PATH cleaning drops blanks, %, $, quotes and never expands a
# glob. --unit-dir other than the user manager's directory makes no
# systemctl call at all. remove: refuses when systemctl does not answer,
# disables first only when enabled or active (a failing disable keeps the
# files), then deletes (dangling links too) and reloads, and leaves the
# store alone. status: matching, the time limits differing, another
# ExecStart, a hand edit, a missing final newline, a different caller PATH
# (never drift), lingering, the timer's state (an unknown unit's empty
# is-enabled is "not enabled"), a systemctl that does not answer or is
# missing. TimeoutStopSec is checked against the runner's own GRACE,
# STOP_SNAPSHOT_CAP and probe timeouts, and `systemd-analyze --user
# verify` reads the generated files when present.
#
# Hermetic: nothing here installs a unit, starts or enables a timer, runs
# daemon-reload or touches the user's systemd. Every run of the script has
# HOME and XDG_CONFIG_HOME in a `mktemp -d` sandbox (honours TMPDIR), so
# its default unit directory is the sandbox's, an environment emptied by
# `env -i`, and a PATH built here: a folder of links to just the tools the
# script needs (no systemctl, no loginctl), then a folder holding a stub
# systemctl and one holding a stub loginctl, each logging every call, then
# /usr/share and /etc (real directories holding neither tool, so the
# recorded PATH has something to keep). The stub systemctl answers as a
# real user manager does for a unit it does not know (is-enabled: nothing
# on stdout, exit 1; is-active: `inactive`, exit 3). The sandbox workspace
# is a git repository holding a copy of the checkout's .agent/scripts. The
# real unit directory's listing is taken before and checked unchanged
# after every case.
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
for tool in bash sh env dirname basename git sed head tail wc cat mktemp chmod mv rm mkdir id grep cut tr \
    sort readlink realpath ls date stat timeout flock jq uname; do
    if p="$(command -v "$tool" 2>/dev/null)" && [ -x "$p" ]; then ln -s "$p" "$LINKS/$tool"; fi
done

# The stub systemctl: logs each call with the number of unit files in
# STUB_UNIT_DIR at that moment. STUB_FAIL=1 answers nothing and fails every
# call (a user manager that cannot be reached); STUB_FAIL_VERB=<verb> fails
# that verb alone. is-enabled answers STUB_ENABLED, and when it is unset
# what a real manager answers for a unit it does not know: nothing on
# stdout, an error on stderr, exit 1. is-active answers STUB_ACTIVE
# (default inactive, exit 3); show answers STUB_NEXT.
SYSD="$SANDBOX/stub_systemctl"
mkdir -p "$SYSD"
cat > "$SYSD/systemctl" <<'EOF'
#!/usr/bin/env bash
n=0
for f in "$STUB_UNIT_DIR"/agent-workspace-background-checks.*; do [ -e "$f" ] && n=$((n + 1)); done
echo "$* files=$n" >> "$STUB_LOG"
if [ "${STUB_FAIL:-0}" = 1 ]; then echo "Failed to connect to bus" >&2; exit 1; fi
if [ -n "${STUB_FAIL_VERB:-}" ] && [ "$2" = "$STUB_FAIL_VERB" ]; then echo "Failed: $2" >&2; exit 1; fi
case " $* " in
    *" is-enabled "*)
        if [ -z "${STUB_ENABLED:-}" ]; then echo "Failed to get unit file state: No such file" >&2; exit 1; fi
        echo "$STUB_ENABLED"; [ "$STUB_ENABLED" = enabled ] ;;
    *" is-active "*) echo "${STUB_ACTIVE:-inactive}"; [ "${STUB_ACTIVE:-inactive}" = active ] || exit 3 ;;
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
mkdir -p "$HOME_SB"

# A fresh sandbox workspace with its settings (background_results set
# unless --no-store), its own XDG_CONFIG_HOME, a store and a log. Sets WS,
# MAIN, CFG, UNITS (the default unit directory under CFG), LOG, STORE, D.
new_ws() {
    D="$(mktemp -d -p "$SANDBOX")"
    WS="$D/ws"
    mkdir -p "$WS/.agent"
    cp -r "$REAL_ROOT/.agent/scripts" "$WS/.agent/scripts"
    rm -rf "$WS/.agent/scripts/tests"
    printf '.agent/settings.local\n' > "$WS/.gitignore"
    gitq -C "$WS" init --quiet
    gitq -C "$WS" add -A
    gitq -C "$WS" commit --quiet -m sandbox
    MAIN="$(cd "$WS" && pwd -P)"
    CFG="$D/config"
    mkdir -p "$CFG"
    UNITS="$CFG/systemd/user"
    LOG="$D/log"
    STORE="$D/store"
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
    OUT="$(cd "$WS" && /usr/bin/env -i HOME="$HOME_SB" XDG_CONFIG_HOME="$CFG" PATH="$path" \
        STUB_LOG="$LOG" STUB_UNIT_DIR="$UNITS" "${extra[@]}" \
        "$WS/.agent/scripts/background_checks_timer.sh" "$@" 2>&1)" || RC=$?
}
tm() { run_with "$FULL_PATH" "$@"; }

SVC_NAME=agent-workspace-background-checks.service
TMR_NAME=agent-workspace-background-checks.timer
svc() { cat "$UNITS/$SVC_NAME" 2>/dev/null; }
tmr() { cat "$UNITS/$TMR_NAME" 2>/dev/null; }
mtimes() { stat -c '%y' "$UNITS"/agent-workspace-background-checks.* 2>/dev/null; }
writes_in_log() { grep -E '^--user (daemon-reload|enable|disable|start|restart|stop)' "$LOG" || true; }
nfiles() { find "$UNITS" -maxdepth 1 -name 'agent-workspace-background-checks.*' 2>/dev/null | wc -l; }

# ---- install ----

test_dry_run() {
    echo "TEST: install --dry-run prints both units, writes no file and calls no systemctl"
    new_ws
    tm -- install --dry-run --enable
    assert_eq "exit 0" "0" "$RC"
    assert_contains "the service is printed" "ExecStart=$MAIN/.agent/scripts/background_checks.sh run" "$OUT"
    assert_contains "the timer is printed" "OnCalendar=*-*-* 02:30" "$OUT"
    assert_contains "says it would enable" "would run: systemctl --user enable --now $TMR_NAME" "$OUT"
    assert_eq "no unit directory" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_install_writes_units() {
    echo "TEST: install writes both units with every line, reloads, and neither enables nor starts"
    new_ws
    run_with "rel/bin:/nonexistent/bin:$LINKS:$SYSD:$LOGIN:/usr/share:/usr/share:$SANDBOX:/tmp:/etc" -- install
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
    tm -- install --time 03:15
    assert_eq "exit 0" "0" "$RC"
    assert_contains "TimeoutStartSec for 3600" $'\nTimeoutStartSec=4200\n' "$(svc)"
    assert_contains "OnCalendar with --time 03:15" $'\nOnCalendar=*-*-* 03:15\n' "$(tmr)"
    # A repeat install without --time keeps the installed time.
    tm -- install
    assert_contains "a repeat install keeps 03:15" $'\nOnCalendar=*-*-* 03:15\n' "$(tmr)"
    check_real_unchanged
}

test_install_all_bad_path() {
    echo "TEST: a PATH with nothing left to record once cleaned refuses (exit 2) and writes nothing"
    new_ws
    run_with "rel:/nonexistent:$LINKS:$SYSD:$LOGIN" -- install
    assert_eq "exit 2" "2" "$RC"
    assert_contains "says why" "no directory of PATH is left" "$OUT"
    assert_eq "no file" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_clean_path_characters_and_globs() {
    echo "TEST: PATH cleaning drops entries with a blank, %, \$ or a quote, and never expands a glob"
    new_ws
    local pc="$D/pc" weird p
    mkdir -p "$pc/good" "$pc/globbed" "$pc/has blank" "$pc/pct%d" "$pc/dol\$x" "$pc/quo'te" "$pc/dq\"x"
    weird="$pc/good:$pc/glob*:$pc/has blank:$pc/pct%d:$pc/dol\$x:$pc/quo'te:$pc/dq\"x"
    # The temporary-folder filter is pointed elsewhere (test hook) so the
    # sandbox's own folders reach the character and glob filters.
    run_with "$LINKS:$SYSD:$LOGIN:$weird" BG_TIMER_TEMP_ROOTS=/nonexistent-root TMPDIR= -- install --dry-run
    assert_eq "exit 0" "0" "$RC"
    p="$(printf '%s\n' "$OUT" | sed -n 's/^Environment=PATH=//p')"
    assert_eq "only the plain folders are kept; the glob is not expanded" "$LINKS:$SYSD:$LOGIN:$pc/good" "$p"
    check_real_unchanged
}

test_clean_path_resolves_links_and_dots() {
    echo "TEST: PATH cleaning resolves links and .. before the temporary-folder filter"
    new_ws
    local troot="$D/troot" p
    mkdir -p "$troot/bin" "$D/plain/bin" "$D/plain/x"
    ln -s "$troot/bin" "$D/link"
    ln -s "$troot" "$D/rootlink"
    # A folder inside the sandbox stands in for /tmp (test hook), so no
    # file is made outside TMPDIR.
    run_with "$LINKS:$SYSD:$LOGIN:$D/plain/x/../../troot/bin:$D/link:$D/plain/bin" \
        BG_TIMER_TEMP_ROOTS="$troot" TMPDIR= -- install --dry-run
    assert_eq "exit 0" "0" "$RC"
    p="$(printf '%s\n' "$OUT" | sed -n 's/^Environment=PATH=//p')"
    assert_eq "the .. entry and the link into the temp root are dropped" "$LINKS:$SYSD:$LOGIN:$D/plain/bin" "$p"
    # The root itself through a link: an entry under its target is dropped.
    run_with "$LINKS:$SYSD:$LOGIN:$troot/bin:$D/plain/bin" \
        BG_TIMER_TEMP_ROOTS="$D/rootlink" TMPDIR= -- install --dry-run
    p="$(printf '%s\n' "$OUT" | sed -n 's/^Environment=PATH=//p')"
    assert_eq "a temp root given through a link: the entry under it is dropped" "$LINKS:$SYSD:$LOGIN:$D/plain/bin" "$p"
    check_real_unchanged
}

test_install_relative_store() {
    echo "TEST: install refuses a background_results the runner would refuse (not absolute or ~/)"
    new_ws
    echo "background_results=rel/store" > "$WS/.agent/settings.local"
    tm -- install
    assert_eq "relative: exit 2" "2" "$RC"
    assert_contains "relative: the runner's wording" "background_results must be an absolute or ~/ path, got 'rel/store'" "$OUT"
    assert_eq "relative: no file" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "relative: no systemctl call" "" "$(cat "$LOG")"
    echo "background_results=~/store" > "$WS/.agent/settings.local"
    tm -- install
    assert_eq "a ~/ path: exit 0" "0" "$RC"
    check_real_unchanged
}

test_install_directory_at_unit_path() {
    echo "TEST: install refuses (exit 2) a directory, or a link to one, at a unit's path, and writes nothing"
    new_ws
    mkdir -p "$UNITS/$SVC_NAME"
    tm -- install
    assert_eq "a directory: exit 2" "2" "$RC"
    assert_contains "a directory: says so" "$UNITS/$SVC_NAME is a directory" "$OUT"
    assert_eq "a directory: nothing moved into it" "" "$(ls -A "$UNITS/$SVC_NAME")"
    assert_eq "a directory: the timer not written" "no" "$([ -e "$UNITS/$TMR_NAME" ] && echo yes || echo no)"
    assert_eq "a directory: no systemctl call" "" "$(cat "$LOG")"
    rmdir "$UNITS/$SVC_NAME"
    mkdir -p "$D/elsewhere"
    ln -s "$D/elsewhere" "$UNITS/$TMR_NAME"
    tm -- install
    assert_eq "a link to one: exit 2" "2" "$RC"
    assert_contains "a link to one: says so" "$UNITS/$TMR_NAME is a directory" "$OUT"
    assert_eq "a link to one: nothing moved into its target" "" "$(ls -A "$D/elsewhere")"
    assert_eq "a link to one: the service not written" "no" "$([ -e "$UNITS/$SVC_NAME" ] && echo yes || echo no)"
    check_real_unchanged
}

test_install_enable() {
    echo "TEST: --enable adds exactly enable --now of the timer"
    new_ws
    tm -- install --enable
    assert_eq "exit 0" "0" "$RC"
    assert_eq "the stub log" $'--user daemon-reload files=2\n--user enable --now agent-workspace-background-checks.timer files=2' "$(cat "$LOG")"
    check_real_unchanged
}

test_install_repeat_unchanged() {
    echo "TEST: a second install says unchanged and rewrites nothing (it still reloads)"
    local before
    new_ws
    tm -- install
    before="$(mtimes)"
    : > "$LOG"
    sleep 0.05
    tm -- install
    assert_eq "exit 0" "0" "$RC"
    assert_contains "says unchanged" "unchanged: $UNITS/$SVC_NAME" "$OUT"
    assert_eq "mtimes kept" "$before" "$(mtimes)"
    assert_eq "a reload, no enable" "--user daemon-reload files=2" "$(writes_in_log)"
    check_real_unchanged
}

test_install_reload_retried() {
    echo "TEST: a failed or skipped daemon-reload is made by the next install, though nothing changed"
    new_ws
    tm STUB_FAIL_VERB=daemon-reload -- install
    assert_eq "the failed reload: exit 2" "2" "$RC"
    assert_contains "says to run install again" "run install again" "$OUT"
    : > "$LOG"
    tm -- install
    assert_eq "the retry: exit 0" "0" "$RC"
    assert_contains "the retry: unchanged" "unchanged: $UNITS/$SVC_NAME" "$OUT"
    assert_eq "the retry reloads" "--user daemon-reload files=2" "$(writes_in_log)"

    new_ws
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- install
    assert_contains "no systemctl: the reload is skipped" "daemon-reload skipped" "$OUT"
    tm -- install
    assert_eq "with systemctl: exit 0" "0" "$RC"
    assert_eq "with systemctl: the skipped reload is made" "--user daemon-reload files=2" "$(writes_in_log)"
    check_real_unchanged
}

test_install_reused_path_recleaned() {
    echo "TEST: a repeat install re-cleans the PATH it keeps and reads the last Environment=PATH= line"
    new_ws
    tm -- install
    sed -i "s|^Environment=PATH=.*|Environment=FOO=1\nEnvironment=PATH=/tmp:/nonexistent:/usr/share:/etc|" "$UNITS/$SVC_NAME"
    run_with "$LINKS:$SYSD:$LOGIN:/etc" -- install
    assert_eq "exit 0" "0" "$RC"
    assert_contains "the kept PATH, cleaned" $'\nEnvironment=PATH=/usr/share:/etc\n' "$(svc)"
    assert_not_contains "the hand-added line is gone" "FOO=1" "$(svc)"
    check_real_unchanged
}

test_install_other_execstart() {
    echo "TEST: install over a unit with another ExecStart refuses; --force replaces it"
    new_ws
    tm -- install
    sed -i 's|^ExecStart=.*|ExecStart=/elsewhere/.agent/scripts/background_checks.sh run|' "$UNITS/$SVC_NAME"
    : > "$LOG"
    tm -- install
    assert_eq "exit 2" "2" "$RC"
    assert_contains "names the other path" "/elsewhere/.agent/scripts/background_checks.sh" "$OUT"
    assert_contains "the file is untouched" "ExecStart=/elsewhere/" "$(svc)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    tm -- install --force
    assert_eq "--force: exit 0" "0" "$RC"
    assert_contains "--force: replaced" "ExecStart=$MAIN/.agent/scripts/background_checks.sh run" "$(svc)"
    check_real_unchanged
}

test_install_no_store() {
    echo "TEST: install with background_results unset refuses (exit 2) and writes nothing"
    new_ws --no-store
    tm -- install --enable
    assert_eq "exit 2" "2" "$RC"
    assert_contains "names the setting" "background_results is not set" "$OUT"
    assert_eq "no file" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_install_no_runner() {
    echo "TEST: install refuses (exit 2) when the main checkout's runner is missing, and writes nothing"
    new_ws
    rm -f "$WS/.agent/scripts/background_checks.sh"
    tm -- install --enable
    assert_eq "exit 2" "2" "$RC"
    assert_contains "names the runner" "$MAIN/.agent/scripts/background_checks.sh is not an executable file" "$OUT"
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
        tm -- install $a
        assert_eq "install $a: exit 1" "1" "$RC"
    done
    tm -- status --dry-run
    assert_eq "status --dry-run: exit 1" "1" "$RC"
    tm -- remove --enable
    assert_eq "remove --enable: exit 1" "1" "$RC"
    assert_eq "no file" "no" "$([ -e "$UNITS" ] && echo yes || echo no)"
    assert_eq "no systemctl call" "" "$(cat "$LOG")"
    check_real_unchanged
}

test_install_without_systemctl() {
    echo "TEST: without systemctl install writes the files and says the reload was skipped; --enable exits 2"
    new_ws
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- install
    assert_eq "exit 0" "0" "$RC"
    assert_contains "says the reload was skipped" "daemon-reload skipped" "$OUT"
    assert_eq "the files are written" "yes" "$([ -f "$UNITS/$TMR_NAME" ] && echo yes || echo no)"
    new_ws
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- install --enable
    assert_eq "--enable: exit 2" "2" "$RC"
    assert_eq "--enable: the files are written" "yes" "$([ -f "$UNITS/$SVC_NAME" ] && echo yes || echo no)"
    check_real_unchanged
}

# ---- --unit-dir ----

test_unit_dir_makes_no_systemctl_call() {
    echo "TEST: --unit-dir other than the user manager's makes no systemctl call; the default spelled out does"
    local other
    new_ws
    other="$D/other"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active -- install --unit-dir "$other"
    assert_eq "install: exit 0" "0" "$RC"
    assert_eq "install: the files are in the other directory" "yes" "$([ -f "$other/$SVC_NAME" ] && echo yes || echo no)"
    assert_contains "install: says no call was made" "no systemctl call made" "$OUT"
    tm -- install --unit-dir "$other" --enable
    assert_eq "install --enable: exit 1" "1" "$RC"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active -- status --unit-dir "$other"
    assert_contains "status: the state is not asked" "timer state: not asked" "$OUT"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active -- remove --unit-dir "$other"
    assert_eq "remove: exit 0" "0" "$RC"
    assert_eq "remove: the files are gone" "0" "$(find "$other" -name 'agent-workspace-background-checks.*' | wc -l)"
    assert_contains "remove: says no call was made" "no systemctl call made" "$OUT"
    assert_eq "no systemctl call at all" "" "$(grep -v '^loginctl ' "$LOG")"

    tm -- install --unit-dir "$UNITS/"
    assert_eq "the default, spelled out: reloaded" "--user daemon-reload files=2" "$(writes_in_log)"
    check_real_unchanged
}

# ---- remove ----

test_remove() {
    echo "TEST: remove disables first only when enabled, deletes both files, then reloads; leaves the store"
    new_ws
    tm -- install
    mkdir -p "$UNITS/timers.target.wants"
    ln -s "$UNITS/$TMR_NAME" "$UNITS/timers.target.wants/$TMR_NAME"
    : > "$LOG"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active -- remove
    assert_eq "exit 0" "0" "$RC"
    assert_eq "the order: disable with the files there, then reload with them gone" \
        $'--user disable --now agent-workspace-background-checks.timer files=2\n--user daemon-reload files=0' "$(writes_in_log)"
    assert_eq "both files gone" "0" "$(nfiles)"
    assert_eq "the enable link gone" "no" "$([ -L "$UNITS/timers.target.wants/$TMR_NAME" ] && echo yes || echo no)"
    assert_eq "the store untouched" '{"kept":true}' "$(cat "$STORE/_workspace/results.json")"

    new_ws
    tm -- install
    : > "$LOG"
    tm STUB_ENABLED=disabled STUB_ACTIVE=inactive -- remove
    assert_eq "disabled: exit 0" "0" "$RC"
    assert_eq "disabled: reload only" "--user daemon-reload files=0" "$(writes_in_log)"

    : > "$LOG"
    tm -- remove
    assert_eq "absent: exit 0" "0" "$RC"
    assert_contains "absent: says so" "nothing to remove" "$OUT"
    assert_eq "absent: the reload only (a failed one before is made)" "--user daemon-reload files=0" "$(writes_in_log)"
    check_real_unchanged
}

test_remove_reload_retried() {
    echo "TEST: remove after a failed daemon-reload: a second remove finds no files and still reloads"
    new_ws
    tm -- install
    : > "$LOG"
    tm STUB_FAIL_VERB=daemon-reload -- remove
    assert_eq "the failed reload: exit 2" "2" "$RC"
    assert_eq "the files are deleted" "0" "$(nfiles)"
    : > "$LOG"
    tm -- remove
    assert_eq "the retry: exit 0" "0" "$RC"
    assert_contains "the retry: nothing to remove" "nothing to remove" "$OUT"
    assert_eq "the retry reloads" "--user daemon-reload files=0" "$(writes_in_log)"
    : > "$LOG"
    tm STUB_FAIL_VERB=daemon-reload -- remove
    assert_eq "a retry whose reload fails: exit 2" "2" "$RC"
    : > "$LOG"
    tm -- remove --dry-run
    assert_contains "--dry-run: says it would reload" "would run: systemctl --user daemon-reload" "$OUT"
    assert_eq "--dry-run: no write call" "" "$(writes_in_log)"
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- remove
    assert_eq "no systemctl: exit 0" "0" "$RC"
    check_real_unchanged
}

test_remove_unknown_unit() {
    echo "TEST: remove where the manager does not know the unit (empty is-enabled) deletes without a warning"
    new_ws
    tm -- install
    : > "$LOG"
    tm -- remove
    assert_eq "exit 0" "0" "$RC"
    assert_not_contains "no warning" "WARNING" "$OUT"
    assert_eq "reload only" "--user daemon-reload files=0" "$(writes_in_log)"
    check_real_unchanged
}

test_remove_refuses_without_answer() {
    echo "TEST: remove refuses (exit 2) and keeps the files when systemctl does not answer"
    new_ws
    tm -- install
    : > "$LOG"
    tm STUB_FAIL=1 -- remove
    assert_eq "exit 2" "2" "$RC"
    assert_contains "says why" "did not answer" "$OUT"
    assert_eq "the files stay" "2" "$(nfiles)"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

test_remove_disable_fails() {
    echo "TEST: a failing disable --now stops remove (exit 2) with the files kept and no reload"
    new_ws
    tm -- install
    : > "$LOG"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active STUB_FAIL_VERB=disable -- remove
    assert_eq "exit 2" "2" "$RC"
    assert_eq "the files stay" "2" "$(nfiles)"
    assert_eq "the disable only" "--user disable --now agent-workspace-background-checks.timer files=2" "$(writes_in_log)"
    check_real_unchanged
}

test_remove_dangling_links() {
    echo "TEST: remove deletes a dangling link at a unit's path"
    new_ws
    mkdir -p "$UNITS"
    ln -s "$D/nowhere" "$UNITS/$SVC_NAME"
    tm -- remove
    assert_eq "exit 0" "0" "$RC"
    assert_contains "deleted" "deleted: $UNITS/$SVC_NAME" "$OUT"
    assert_eq "the link is gone" "no" "$([ -L "$UNITS/$SVC_NAME" ] && echo yes || echo no)"
    check_real_unchanged
}

test_remove_dry_run() {
    echo "TEST: remove --dry-run deletes nothing and runs no write"
    new_ws
    tm -- install
    : > "$LOG"
    tm STUB_ENABLED=enabled -- remove --dry-run
    assert_eq "exit 0" "0" "$RC"
    assert_contains "would disable" "would run: systemctl --user disable --now" "$OUT"
    assert_eq "the files stay" "2" "$(nfiles)"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

# ---- status ----

test_status_not_installed() {
    echo "TEST: status with nothing installed"
    new_ws
    tm -- status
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
    tm -- install
    : > "$LOG"
    tm -- status
    assert_contains "service matches" "service: matches what install would write" "$OUT"
    assert_contains "timer matches" "timer: matches what install would write (nightly at 02:30)" "$OUT"
    assert_contains "ExecStart is this checkout's" "(this main checkout's runner)" "$OUT"
    assert_not_contains "no differing limits" "the time limits differ" "$OUT"
    echo "background_run_limit=3600" >> "$WS/.agent/settings.local"
    tm -- status
    assert_contains "the differing-limits line, both numbers" \
        "the time limits differ (unit 7800 s, settings 4200 s): run \`install\` again" "$OUT"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

test_status_other_execstart_and_hand_edit() {
    echo "TEST: status names another ExecStart, a hand-edited line and a missing final newline"
    new_ws
    tm -- install
    sed -i 's|^ExecStart=.*|ExecStart=/elsewhere/.agent/scripts/background_checks.sh run|' "$UNITS/$SVC_NAME"
    tm -- status
    assert_contains "another ExecStart" "ExecStart: /elsewhere/.agent/scripts/background_checks.sh run, not this main checkout's runner" "$OUT"
    assert_contains "the service differs" "service: differs from what install would write" "$OUT"
    new_ws
    tm -- install
    sed -i 's|^Nice=10$|Nice=5|' "$UNITS/$SVC_NAME"
    : > "$LOG"
    tm -- status
    assert_contains "the hand-edited line" "line 9: unit 'Nice=5', install would write 'Nice=10'" "$OUT"
    sed -i 's|^Persistent=true$|Persistent=false|' "$UNITS/$TMR_NAME"
    tm -- status
    assert_contains "a hand-edited timer" "timer: differs from what install would write, line 6: unit 'Persistent=false'" "$OUT"
    new_ws
    tm -- install
    printf '%s' "$(svc)" > "$D/svc.nonl" && mv "$D/svc.nonl" "$UNITS/$SVC_NAME"
    : > "$LOG"
    tm -- status
    assert_contains "a missing final newline" "service: differs from what install would write, the unit has no final newline" "$OUT"
    assert_eq "no write call" "" "$(writes_in_log)"
    check_real_unchanged
}

test_status_other_path() {
    echo "TEST: units installed from one PATH match from another; the recorded PATH is a fact, not drift"
    local before
    new_ws
    tm -- install
    before="$(mtimes)"
    : > "$LOG"
    run_with "$LINKS:$SYSD:$LOGIN:/etc" -- status
    assert_contains "matches" "service: matches what install would write" "$OUT"
    assert_contains "shows the recorded PATH" "recorded PATH: /usr/share:/etc" "$OUT"
    assert_eq "status: no write call" "" "$(writes_in_log)"
    sleep 0.05
    run_with "$LINKS:$SYSD:$LOGIN:/etc" -- install
    assert_eq "repeat install: exit 0" "0" "$RC"
    assert_contains "repeat install: unchanged" "unchanged: $UNITS/$SVC_NAME" "$OUT"
    assert_eq "repeat install: mtimes kept" "$before" "$(mtimes)"
    run_with "$LINKS:$SYSD:$LOGIN:/etc" -- install --force
    assert_contains "--force records the new shell's PATH" $'\nEnvironment=PATH=/etc\n' "$(svc)"
    check_real_unchanged
}

test_status_lingering() {
    echo "TEST: status shows the lingering setting read-only, asked for id -un"
    new_ws
    tm STUB_LINGER=yes -- status
    assert_contains "Linger=yes" "lingering: yes" "$OUT"
    assert_contains "asked for the user from id -un, with USER unset" "loginctl show-user $(id -un) -p Linger" "$(cat "$LOG")"
    tm STUB_LINGER=no -- status
    assert_contains "Linger=no, with what it means" "lingering: no (the timer fires only while a session of" "$OUT"
    assert_contains "Linger=no: never changed here" "this script never changes it" "$OUT"
    run_with "$LINKS:$SYSD:$GOOD_DIRS" -- status
    assert_contains "loginctl missing" "lingering: not asked" "$OUT"
    assert_not_contains "no set-linger call" "enable-linger" "$(cat "$LOG")"
    check_real_unchanged
}

test_status_timer_state() {
    echo "TEST: status asks systemctl for the timer's state; no answer is 'could not be asked', never 'disabled'"
    new_ws
    tm -- install
    : > "$LOG"
    tm STUB_ENABLED=enabled STUB_ACTIVE=active "STUB_NEXT=Sat 2026-12-05 02:34:00 EST" -- status
    assert_contains "enabled" "timer enabled: enabled" "$OUT"
    assert_contains "active" "timer active: active" "$OUT"
    assert_contains "the next run" "next run: Sat 2026-12-05 02:34:00 EST" "$OUT"
    tm -- status
    assert_contains "an unknown unit (empty is-enabled): not enabled" "timer enabled: not enabled" "$OUT"
    assert_contains "an unknown unit: inactive" "timer active: inactive" "$OUT"
    tm STUB_FAIL=1 -- status
    assert_eq "no answer: exit 0" "0" "$RC"
    assert_contains "no answer: could not be asked" "timer state: could not be asked (systemctl --user did not answer)" "$OUT"
    assert_not_contains "no answer: never disabled" "disabled" "$OUT"
    run_with "$LINKS:$LOGIN:$GOOD_DIRS" -- status
    assert_eq "no systemctl: exit 0" "0" "$RC"
    assert_contains "no systemctl: could not be asked" "timer state: could not be asked (systemctl not found)" "$OUT"
    assert_eq "no write call in any status" "" "$(writes_in_log)"
    check_real_unchanged
}

# ---- The stop timeout and the runner ----

# The default of `<NAME>="${<HOOK>:-<n>}"` or the value of `<NAME>=<n>` in
# the real runner's text.
runner_number() {  # <name>
    sed -n -e "s/^$1=\"\\\${[A-Z_]*:-\\([0-9]*\\)}\"\$/\\1/p" -e "s/^$1=\\([0-9][0-9]*\\)\$/\\1/p" \
        "$REAL_ROOT/.agent/scripts/background_checks.sh" | head -n 1
}

test_stop_timeout_derivation() {
    echo "TEST: TimeoutStopSec covers the runner's longest stop: during a check and during a probe"
    local grace max_check_grace cap model stop n bound=0 during_check during_card during_model
    grace="$(runner_number GRACE)"
    max_check_grace="$(runner_number MAX_CHECK_GRACE)"
    cap="$(runner_number STOP_SNAPSHOT_CAP)"
    model="$(runner_number MODEL_PROBE_TIMEOUT)"
    for n in grace max_check_grace cap model; do
        assert_eq "the runner's $n is read" "yes" "$([[ "${!n}" =~ ^[0-9]+$ ]] && echo yes || echo no)"
    done
    new_ws
    tm -- install
    stop="$(sed -n 's/^TimeoutStopSec=//p' "$UNITS/$SVC_NAME")"
    if [[ "$grace$max_check_grace$cap$model" =~ ^[0-9]+$ ]]; then
        # A check's own grace (describe's grace:, at most MAX_CHECK_GRACE)
        # is its group's kill only; its leftovers and the retake keep GRACE.
        during_check=$(( max_check_grace + 2 * grace + cap ))
        during_card=$(( grace + grace + cap + grace ))
        during_model=$(( model + cap + grace ))
        for n in $during_check $during_card $during_model; do [ "$n" -gt "$bound" ] && bound="$n"; done
    fi
    assert_eq "TimeoutStopSec ($stop) >= the longest stop ($bound: check $during_check, card probe $during_card, model probe $during_model)" "yes" \
        "$([[ "$stop" =~ ^[0-9]+$ ]] && [ "$bound" -gt 0 ] && [ "$stop" -ge "$bound" ] && echo yes || echo no)"
    check_real_unchanged
}

test_systemd_analyze_verify() {
    echo "TEST: systemd-analyze --user verify accepts the generated units (only when present)"
    local sa out rc=0
    if ! sa="$(command -v systemd-analyze)"; then
        echo "  SKIP: systemd-analyze not found"; SKIP=$((SKIP + 1)); return 0
    fi
    new_ws
    tm -- install
    # Reads the two files only; HOME, XDG_CONFIG_HOME and XDG_RUNTIME_DIR
    # point into the sandbox, so its user search path is the sandbox's.
    # verify also loads the machine's own user socket units; under a long
    # TMPDIR (as under run_script_tests.sh) their socket paths in the
    # sandbox runtime dir pass the socket path limit (about 108 bytes) and
    # verify reports those units ("File name too long ... Refusing"), still
    # exiting 0. That is why only lines naming our two units are judged.
    mkdir -p "$SANDBOX/runtime"
    out="$(cd "$UNITS" && /usr/bin/env -i HOME="$HOME_SB" XDG_CONFIG_HOME="$CFG" \
        XDG_RUNTIME_DIR="$SANDBOX/runtime" PATH="$LINKS:$GOOD_DIRS" \
        "$sa" --user verify "$UNITS/$SVC_NAME" "$UNITS/$TMR_NAME" 2>&1)" || rc=$?
    assert_eq "verify exits 0 (output: ${out:-none})" "0" "$rc"
    # Only what verify says about our two units is judged; a line about
    # another unit of the machine's is shown, not failed.
    assert_eq "verify says nothing about our units" "" "$(printf '%s\n' "$out" | grep -F 'agent-workspace-background-checks' || true)"
    local others
    others="$(printf '%s\n' "$out" | grep -vF 'agent-workspace-background-checks' | grep -v '^$' || true)"
    if [ -n "$others" ]; then
        echo "  NOTE: verify said, about other units: $(printf '%s\n' "$others" | head -n 3)"
    fi
    check_real_unchanged
}

ALL_TESTS=(
    test_dry_run
    test_install_writes_units
    test_install_limit_and_time
    test_install_all_bad_path
    test_clean_path_characters_and_globs
    test_clean_path_resolves_links_and_dots
    test_install_relative_store
    test_install_directory_at_unit_path
    test_install_enable
    test_install_repeat_unchanged
    test_install_reload_retried
    test_install_reused_path_recleaned
    test_install_other_execstart
    test_install_no_store
    test_install_no_runner
    test_bad_options
    test_install_without_systemctl
    test_unit_dir_makes_no_systemctl_call
    test_remove
    test_remove_reload_retried
    test_remove_unknown_unit
    test_remove_refuses_without_answer
    test_remove_disable_fails
    test_remove_dangling_links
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
