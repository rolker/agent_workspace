#!/usr/bin/env bash
# .agent/scripts/background_checks_timer.sh
# The nightly timer for the background-check runner (issue #644, part (d)):
# writes, checks or removes a systemd user service and timer that run this
# machine's main checkout's `.agent/scripts/background_checks.sh run` once
# a night. The design is docs/design.md (Background checks); how to use it
# is .agent/knowledge/background_checks.md, section "Running it nightly".
#
# Usage:
#   background_checks_timer.sh install [--enable] [--time HH:MM] [--force] [--dry-run] [--unit-dir <dir>]
#   background_checks_timer.sh remove [--dry-run] [--unit-dir <dir>]
#   background_checks_timer.sh status [--unit-dir <dir>]
#
# The units: agent-workspace-background-checks.service (a oneshot that runs
#   the runner from the main checkout) and agent-workspace-background-checks.timer
#   (OnCalendar=*-*-* <HH:MM>, default 02:30, Persistent=true,
#   RandomizedDelaySec=10m). The names are fixed, one pair per machine: the
#   main checkout's runner covers the workspace and every registered
#   project. They are written to <dir> (default
#   ${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user; --unit-dir is how the
#   tests keep every file out of the real one), machine-local, never
#   tracked. The service has no [Install] section: only the timer is
#   enabled. No After= line: the model server is a system unit, which a
#   user unit cannot order after; a model that does not answer gives
#   `skipped` model checks, which the sit-rep shows.
#
# install: refuses (exit 2) when background_results is unset in
#   .agent/settings.local (the nightly run would fail every night), when
#   the cleaned PATH (below) is empty, when the main checkout's path holds
#   a character a unit file would need escaped, and when the installed
#   service's ExecStart is another path, unless --force. Writes the two
#   files (each whole, under a temporary name renamed into place; a file
#   that already says the same is left as it is, mtime kept, and said
#   unchanged) and runs `systemctl --user daemon-reload` when it wrote one.
#   It neither enables nor starts the timer: off until --enable, which adds
#   `systemctl --user enable --now agent-workspace-background-checks.timer`.
#   Nothing here ever starts the service itself. Without systemctl the
#   files are written and the reload is said skipped; --enable then exits
#   2. --time sets the time; without it a repeat install keeps the
#   installed timer's time (02:30 for a first install). --dry-run prints
#   the units and what would run, and writes and runs nothing.
#
# The recorded PATH: a user service does not get the login shell's PATH,
#   and the runner and checks need git, gh, jq, python3, timeout, flock and
#   the card command, so the service records the installer's PATH, cleaned:
#   only absolute entries that are existing directories, none under /tmp
#   or $TMPDIR (an agent session's scratch directories), none holding a
#   character outside [A-Za-z0-9._/+@-] (a unit file would read a blank,
#   %, $ or a quote as syntax), no duplicates, in order. It is the one value the unit
#   takes from the caller's shell: a repeat install, without --force,
#   keeps the PATH recorded in the installed service, and status shows it
#   as a fact and never calls it drift. A first install after remove, or
#   --force, records the current shell's.
#
# remove: when systemctl says the timer is enabled or active, runs
#   `systemctl --user disable --now` on it first (a failure stops here,
#   exit 2, files kept); then deletes both files and a link left in
#   <dir>/timers.target.wants/, and runs `systemctl --user daemon-reload`.
#   Nothing installed: says so, exit 0. The result store and the checks'
#   state are never touched. --dry-run says what it would do.
#
# status: read-only, exit 0 (1 on a usage error). One fact per line: each
#   unit file present or not, and whether it matches what install would
#   write now with the time and PATH the file itself carries (the first
#   line that differs when not); the recorded PATH; the unit's
#   TimeoutStartSec against background_run_limit + 600 ("the time limits
#   differ (unit <a> s, settings <b> s): run `install` again" when they
#   do); the unit's ExecStart against this main checkout's runner; the
#   lingering setting (`loginctl show-user <user> -p Linger`, the user from
#   `id -un`; never changed here); the timer's is-enabled, is-active and
#   next run (NextElapseUSecRealtime) from `systemctl --user`, or "could not
#   be asked" when systemctl is missing or does not answer (never read as
#   disabled); and the journal command. Never calls daemon-reload, enable,
#   start or any write.
#
# Time limits: TimeoutStartSec is background_run_limit (default 7200) plus
#   600: the runner ends itself by its deadline, so systemd's cut is the
#   last resort. TimeoutStopSec=240 is derived from the runner's stop path
#   (background_checks.sh, Interrupts): after TERM it takes at most GRACE
#   (30, the check's group) + GRACE (its leftovers) + STOP_SNAPSHOT_CAP (60,
#   the second snapshot retaken) + GRACE (the retake's kill) = 150 s, and
#   about the same during a probe (the probe and its kill, then the
#   retake); 240 leaves a margin. A stop during `adapter repos` (600 s) can
#   outlast it: systemd's KILL then ends the runner and the previous result
#   file stays. KillMode=mixed sends TERM to the runner alone, so it
#   records the running check before anything gets KILL. A change to the
#   runner's grace or cap is a change to this number; the test holds the
#   two together.
#
# Exit codes: 0 done (also nothing to remove, and every status); 1 usage
#   error; 2 refused or failed (see above).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
WS_COPY="$(dirname "$(dirname "$SCRIPT_DIR")")"
# shellcheck source=_settings.sh
source "$SCRIPT_DIR/_settings.sh"
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh"

WS_MAIN="$(registry_main_checkout "$WS_COPY")"
WS_MAIN="$(cd "$WS_MAIN" && pwd -P)"
RUNNER="$WS_MAIN/.agent/scripts/background_checks.sh"

SERVICE=agent-workspace-background-checks.service
TIMER=agent-workspace-background-checks.timer
DEFAULT_TIME="02:30"
DEFAULT_RUN_LIMIT=7200
START_MARGIN=600
TIMEOUT_STOP=240
SAFE_PATH_RE='^/[A-Za-z0-9._/+@-]*$'

usage() {
    sed -n '/^# Usage:/,/^# The units:/p' "${BASH_SOURCE[0]}" | sed -e '$d' -e 's/^# \{0,1\}//' >&2
}
die_usage() { echo "ERROR: $*" >&2; usage; exit 1; }
die() { echo "ERROR: $*" >&2; exit 2; }

is_uint() { local LC_ALL=C; [[ "$1" =~ ^[0-9]{1,9}$ ]]; }

# HH:MM, 00:00 to 23:59, two digits each.
valid_time() { local LC_ALL=C; [[ "$1" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]]; }

# The run limit the runner will use (its own rule: a positive whole number,
# else the default).
run_limit() {
    local v
    v="$(settings_get "$WS_MAIN" background_run_limit)" || { echo "$DEFAULT_RUN_LIMIT"; return 0; }
    if is_uint "$v" && [ "$(( 10#$v ))" -gt 0 ]; then echo "$(( 10#$v ))"; else echo "$DEFAULT_RUN_LIMIT"; fi
}

# The caller's PATH, cleaned (see the header). Prints it; empty when
# nothing is left.
clean_path() {
    local IFS=: entry out="" seen=":" tmpdir="${TMPDIR:-}"
    tmpdir="${tmpdir%/}"
    case "$tmpdir" in /?*) ;; *) tmpdir="" ;; esac
    for entry in $1; do
        [[ "$entry" =~ $SAFE_PATH_RE ]] || continue
        case "$entry" in /tmp|/tmp/*) continue ;; esac
        if [ -n "$tmpdir" ]; then
            case "$entry" in "$tmpdir"|"$tmpdir"/*) continue ;; esac
        fi
        [ -d "$entry" ] || continue
        case "$seen" in *":$entry:"*) continue ;; esac
        seen="$seen$entry:"
        out="${out:+$out:}$entry"
    done
    printf '%s\n' "$out"
}

# The two units, from one place, so install, --dry-run and status write
# and compare the same text.
service_text() {  # <PATH> <run limit>
    cat <<EOF
[Unit]
Description=Agent workspace background checks (nightly)

[Service]
Type=oneshot
WorkingDirectory=$WS_MAIN
ExecStart=$RUNNER run
Environment=PATH=$1
Nice=10
KillMode=mixed
TimeoutStartSec=$(( $2 + START_MARGIN ))
TimeoutStopSec=$TIMEOUT_STOP
EOF
}

timer_text() {  # <HH:MM>
    cat <<EOF
[Unit]
Description=Agent workspace background checks (nightly timer)

[Timer]
OnCalendar=*-*-* $1
Persistent=true
RandomizedDelaySec=10m
Unit=$SERVICE

[Install]
WantedBy=timers.target
EOF
}

# The value of the first `<key>=` line of <file>, empty when absent.
unit_value() {  # <file> <key>
    sed -n "s/^$2=//p" "$1" 2>/dev/null | head -n 1
}

# The PATH an installed service records, empty when none.
file_path() { [ -f "$1" ] && unit_value "$1" Environment | sed -n 's/^PATH=//p' || true; }

# The time an installed timer carries, empty when none or not HH:MM.
file_time() {
    local t
    [ -f "$1" ] || return 0
    t="$(unit_value "$1" OnCalendar)"; t="${t#\*-\*-\* }"
    if valid_time "$t"; then echo "$t"; fi
}

# The ExecStart runner path of an installed service (the command before
# " run").
file_runner() { local e; e="$(unit_value "$1" ExecStart)"; echo "${e% run}"; }

# The first line where <file> and <text> differ: "line <n>: unit '<a>',
# install would write '<b>'"; empty when they are the same.
first_difference() {  # <file> <text>
    local n=0 a b
    local -a fa tb
    mapfile -t fa < "$1"
    mapfile -t tb <<< "$2"
    while [ "$n" -lt "${#fa[@]}" ] || [ "$n" -lt "${#tb[@]}" ]; do
        a="${fa[$n]-(none)}"; b="${tb[$n]-(none)}"
        if [ "$a" != "$b" ]; then
            echo "line $(( n + 1 )): unit '$a', install would write '$b'"
            return 0
        fi
        n=$(( n + 1 ))
    done
}

# Does <file> hold exactly <text>?
same_text() { [ -f "$1" ] && [ "$(cat "$1"; echo x)" = "$(printf '%s\n' "$2"; echo x)" ]; }

# Write <text> to <file> whole, under a temporary name renamed into place.
write_unit() {  # <file> <text>
    local tmp
    tmp="$(mktemp -p "$(dirname "$1")" ".$(basename "$1").XXXXXX")" || die "cannot write in $(dirname "$1")"
    printf '%s\n' "$2" > "$tmp" || { rm -f "$tmp"; die "cannot write $1"; }
    chmod 644 "$tmp"
    mv -f "$tmp" "$1" || { rm -f "$tmp"; die "cannot write $1"; }
}

have_systemctl() { command -v systemctl >/dev/null 2>&1; }

# One word systemctl answers for the timer (is-enabled, is-active), empty
# when it did not answer.
ask() {  # <verb>
    local out
    out="$(systemctl --user "$1" "$TIMER" 2>/dev/null </dev/null)" || true
    out="${out%%$'\n'*}"
    [[ "$out" =~ ^[a-z-]+$ ]] && echo "$out" || true
}

UNIT_DIR=""; ENABLE=0; DRY=0; FORCE=0; TIME=""

parse() {  # <verb> <args>...
    local verb="$1"; shift
    while [ $# -gt 0 ]; do
        case "$1" in
            --unit-dir) [ $# -ge 2 ] && [ -n "$2" ] || die_usage "--unit-dir needs a directory"; UNIT_DIR="$2"; shift 2 ;;
            --enable) [ "$verb" = install ] || die_usage "--enable is for install"; ENABLE=1; shift ;;
            --force) [ "$verb" = install ] || die_usage "--force is for install"; FORCE=1; shift ;;
            --time)
                [ "$verb" = install ] || die_usage "--time is for install"
                [ $# -ge 2 ] || die_usage "--time needs HH:MM"
                valid_time "$2" || die_usage "--time '$2' is not HH:MM (00:00 to 23:59)"
                TIME="$2"; shift 2 ;;
            --dry-run) [ "$verb" != status ] || die_usage "status only reads; --dry-run is for install and remove"; DRY=1; shift ;;
            *) die_usage "$verb: unknown option '$1'" ;;
        esac
    done
    [ -n "$UNIT_DIR" ] || UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
    case "$UNIT_DIR" in /*) ;; *) UNIT_DIR="$PWD/$UNIT_DIR" ;; esac
    SVC_FILE="$UNIT_DIR/$SERVICE"
    TMR_FILE="$UNIT_DIR/$TIMER"
}

cmd_install() {
    parse install "$@"
    settings_get "$WS_MAIN" background_results >/dev/null ||
        die "background_results is not set in $WS_MAIN/.agent/settings.local; the nightly run would fail every night. Set it, then run install again. Nothing written."
    [[ "$WS_MAIN" =~ $SAFE_PATH_RE ]] ||
        die "the main checkout's path '$WS_MAIN' holds a character a unit file would read as syntax (allowed: A-Z a-z 0-9 . _ / + @ -). Nothing written."
    if [ -f "$SVC_FILE" ] && [ "$FORCE" -eq 0 ] && [ "$(file_runner "$SVC_FILE")" != "$RUNNER" ]; then
        die "$SVC_FILE runs '$(file_runner "$SVC_FILE")', not this main checkout's '$RUNNER'. Run with --force to replace it. Nothing written."
    fi
    local path limit time svc tmr
    path=""
    if [ "$FORCE" -eq 0 ]; then path="$(file_path "$SVC_FILE")"; fi
    if [ -z "$path" ]; then
        path="$(clean_path "$PATH")"
        [ -n "$path" ] || die "no directory of PATH is left to record once cleaned (absolute, existing, not under /tmp or \$TMPDIR). Nothing written."
    fi
    time="$TIME"
    [ -n "$time" ] || time="$(file_time "$TMR_FILE")"
    [ -n "$time" ] || time="$DEFAULT_TIME"
    limit="$(run_limit)"
    svc="$(service_text "$path" "$limit")"
    tmr="$(timer_text "$time")"

    if [ "$DRY" -eq 1 ]; then
        echo "--dry-run: nothing is written or run"
        echo "# $SVC_FILE"; printf '%s\n' "$svc"
        echo "# $TMR_FILE"; printf '%s\n' "$tmr"
        echo "would run: systemctl --user daemon-reload (when a file changes)"
        [ "$ENABLE" -eq 0 ] || echo "would run: systemctl --user enable --now $TIMER"
        return 0
    fi

    mkdir -p "$UNIT_DIR" 2>/dev/null || die "cannot create $UNIT_DIR"
    local changed=0 f text
    for f in "$SVC_FILE" "$TMR_FILE"; do
        if [ "$f" = "$SVC_FILE" ]; then text="$svc"; else text="$tmr"; fi
        if same_text "$f" "$text"; then
            echo "unchanged: $f"
        else
            write_unit "$f" "$text"
            echo "wrote: $f"
            changed=1
        fi
    done
    echo "recorded PATH: $path"
    echo "runs: $RUNNER run, nightly at $time (plus up to 10 minutes)"

    if ! have_systemctl; then
        echo "systemctl not found: daemon-reload skipped; the units load at the user manager's next start"
        [ "$ENABLE" -eq 0 ] || die "systemctl not found: cannot enable $TIMER (the files are written)"
        echo "the timer is not enabled; enable it with: $WS_MAIN/.agent/scripts/background_checks_timer.sh install --enable"
        return 0
    fi
    if [ "$changed" -eq 1 ]; then
        systemctl --user daemon-reload </dev/null || die "systemctl --user daemon-reload failed (the files are written)"
        echo "ran: systemctl --user daemon-reload"
    fi
    if [ "$ENABLE" -eq 1 ]; then
        systemctl --user enable --now "$TIMER" </dev/null || die "systemctl --user enable --now $TIMER failed (the files are written)"
        echo "ran: systemctl --user enable --now $TIMER"
    else
        echo "the timer is not enabled by install; enable it with: $WS_MAIN/.agent/scripts/background_checks_timer.sh install --enable"
    fi
}

cmd_remove() {
    parse remove "$@"
    local wants="$UNIT_DIR/timers.target.wants/$TIMER"
    if [ ! -e "$SVC_FILE" ] && [ ! -e "$TMR_FILE" ] && [ ! -L "$wants" ]; then
        echo "not installed in $UNIT_DIR; nothing to remove"
        return 0
    fi
    local enabled="" active="" sysd=0
    if have_systemctl; then
        sysd=1
        enabled="$(ask is-enabled)"
        active="$(ask is-active)"
    fi
    local disable=0
    case "$enabled" in enabled|enabled-runtime) disable=1 ;; esac
    case "$active" in active|activating|reloading) disable=1 ;; esac
    if [ "$DRY" -eq 1 ]; then
        echo "--dry-run: nothing is removed or run"
        [ "$disable" -eq 0 ] || echo "would run: systemctl --user disable --now $TIMER"
        local f
        for f in "$SVC_FILE" "$TMR_FILE" "$wants"; do
            if [ -e "$f" ] || [ -L "$f" ]; then echo "would delete: $f"; fi
        done
        [ "$sysd" -eq 0 ] || echo "would run: systemctl --user daemon-reload"
        return 0
    fi
    if [ "$disable" -eq 1 ]; then
        systemctl --user disable --now "$TIMER" </dev/null || die "systemctl --user disable --now $TIMER failed; nothing deleted"
        echo "ran: systemctl --user disable --now $TIMER"
    elif [ "$sysd" -eq 1 ] && [ -z "$enabled" ]; then
        echo "WARNING: systemctl --user did not answer whether the timer is enabled; deleting the files anyway" >&2
    fi
    local f
    for f in "$SVC_FILE" "$TMR_FILE" "$wants"; do
        if [ -e "$f" ] || [ -L "$f" ]; then
            rm -f "$f" || die "cannot delete $f"
            echo "deleted: $f"
        fi
    done
    if [ "$sysd" -eq 1 ]; then
        systemctl --user daemon-reload </dev/null || die "systemctl --user daemon-reload failed (the files are deleted)"
        echo "ran: systemctl --user daemon-reload"
    else
        echo "systemctl not found: disable and daemon-reload skipped"
    fi
    echo "the result store and the checks' state are left as they are"
}

cmd_status() {
    parse status "$@"
    local path time limit diff runner unit_limit want_limit
    limit="$(run_limit)"
    want_limit=$(( limit + START_MARGIN ))
    echo "unit directory: $UNIT_DIR"
    if [ -f "$SVC_FILE" ]; then
        echo "service: installed ($SVC_FILE)"
        path="$(file_path "$SVC_FILE")"
        [ -n "$path" ] || path="$(clean_path "$PATH")"
        diff="$(first_difference "$SVC_FILE" "$(service_text "$path" "$limit")")"
        if [ -z "$diff" ]; then echo "service: matches what install would write"
        else echo "service: differs from what install would write, $diff"; fi
        path="$(file_path "$SVC_FILE")"
        echo "recorded PATH: ${path:-(none)}"
        unit_limit="$(unit_value "$SVC_FILE" TimeoutStartSec)"
        if [ "$unit_limit" = "$want_limit" ]; then
            echo "time limit: unit $unit_limit s, settings $want_limit s (background_run_limit $limit + $START_MARGIN)"
        else
            echo "the time limits differ (unit ${unit_limit:-none} s, settings $want_limit s): run \`install\` again"
        fi
        runner="$(file_runner "$SVC_FILE")"
        if [ "$runner" = "$RUNNER" ]; then
            echo "ExecStart: $runner run (this main checkout's runner)"
        else
            echo "ExecStart: ${runner:-none} run, not this main checkout's runner ($RUNNER); install --force replaces it"
        fi
    else
        echo "service: not installed ($SVC_FILE)"
    fi
    if [ -f "$TMR_FILE" ]; then
        echo "timer: installed ($TMR_FILE)"
        time="$(file_time "$TMR_FILE")"
        diff="$(first_difference "$TMR_FILE" "$(timer_text "${time:-$DEFAULT_TIME}")")"
        if [ -z "$diff" ]; then echo "timer: matches what install would write (nightly at ${time})"
        else echo "timer: differs from what install would write, $diff"; fi
    else
        echo "timer: not installed ($TMR_FILE)"
    fi

    local user linger
    user="$(id -un 2>/dev/null)" || user=""
    if [ -n "$user" ] && command -v loginctl >/dev/null 2>&1 &&
        linger="$(loginctl show-user "$user" -p Linger 2>/dev/null </dev/null)"; then
        case "$linger" in
            Linger=yes) echo "lingering: yes (the timer fires whether or not $user is logged in)" ;;
            Linger=no) echo "lingering: no (the timer fires only while a session of $user exists; this script never changes it)" ;;
            *) echo "lingering: not asked (loginctl answered '${linger%%$'\n'*}')" ;;
        esac
    else
        echo "lingering: not asked (loginctl missing or did not answer)"
    fi

    local enabled active next
    if have_systemctl; then
        enabled="$(ask is-enabled)"
        active="$(ask is-active)"
        if [ -n "$enabled" ] || [ -n "$active" ]; then
            echo "timer enabled: ${enabled:-could not be asked}"
            echo "timer active: ${active:-could not be asked}"
            next="$(systemctl --user show "$TIMER" -p NextElapseUSecRealtime --value 2>/dev/null </dev/null)" || next=""
            next="${next%%$'\n'*}"
            [ -z "$next" ] || echo "next run: $next"
        else
            echo "timer state: could not be asked (systemctl --user did not answer)"
        fi
    else
        echo "timer state: could not be asked (systemctl not found)"
    fi
    echo "log: journalctl --user -u $SERVICE"
}

[ $# -ge 1 ] || die_usage "a verb is needed: install, remove or status"
verb="$1"; shift
case "$verb" in
    install) cmd_install "$@" ;;
    remove) cmd_remove "$@" ;;
    status) cmd_status "$@" ;;
    -h|--help) usage; exit 0 ;;
    *) die_usage "unknown verb '$verb'" ;;
esac
