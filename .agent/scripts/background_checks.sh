#!/usr/bin/env bash
# .agent/scripts/background_checks.sh
# Summary: The background-check runner: runs each root's switched-on checks unattended and writes one result file per root
#
# The background-check runner (issue #644, part (a)): runs every background
# check switched on for each root, unattended, and writes one result file
# per root for the sit-rep to read. The design is docs/design.md
# (Background checks); how to write a check is
# .agent/knowledge/background_checks.md.
#
# Usage:
#   background_checks.sh run [--root <name>] [--check <name>] [--dry-run]
#   background_checks.sh mark-wrong <root> <check> <id> [<fingerprint>]
#
# run: for each root with checks switched on (the workspace, named
#   `_workspace`, by `background_checks` in .agent/settings.local; each
#   registered project that is not a parent root by `background_checks` in
#   .agent/projects.d/<name>), get the root's repos (the workspace: its main
#   checkout; a project: the main checkout's `adapter --project <name>
#   repos`, run from the main checkout), run each check
#   in turn and write <background_results>/<root>/results.json, whole, under
#   a temporary name renamed into place. One failing check never stops the
#   rest. --root and --check narrow the run; with --check, the root's other
#   checks keep their entries from the previous file. --dry-run prints the
#   roots, their repo lists and checks, and runs and writes nothing (it
#   runs each check's describe, which must not write). After a whole run (no
#   --root, no --check) a root no longer switched on loses its results file
#   (only a real directory directly under the store; a symlink is skipped).
#
# Interrupts: HUP, INT or TERM during a run stops the running check's
#   process group at once (TERM, then KILL after the grace), records it
#   `failed: interrupted (<signal>)` and the root's checks not yet started
#   `skipped: run interrupted (<signal>)`, writes that root's file, runs no
#   later root and exits 128 + the signal number. A check that had already
#   exited when the signal came (just after, or as, it exited) keeps its own
#   result, and the backstop's second snapshot is still taken for it, in
#   the foreground. A check's run, its describe and the card probe run in
#   the background and the runner waits for them, so the signal is handled
#   at once (a describe or card probe stopped so is `skipped: run
#   interrupted (<signal>)`, as is a check whose model probe the signal
#   came during); the model probe and `adapter repos` run in the
#   foreground and are waited out (each bounded). The second snapshot retaken after a signal is capped
#   at STOP_SNAPSHOT_CAP (60 s; test hook BG_STOP_SNAPSHOT_CAP, at least
#   1) instead of the snapshot's usual 300 s; one cut by the cap is
#   `failed: the backstop's second snapshot did not finish (exit 124)`, or
#   (exit 137) when it needed KILL, never "unchanged". Once a signal has
#   come no probe and no check is started (each is `skipped: run
#   interrupted`), so a stop waits out at most the one step running.
#   Worst-case stop time after TERM: during a check, its own grace (its
#   group's kill-after: the runner's grace, or the `grace:` its describe
#   asks for, at most MAX_CHECK_GRACE 90) + the grace (its leftovers) + the
#   cap + the grace (the retake's kill) = 90 + 30 + 60 + 30 = 210 s; during
#   a probe, the probe and its kill (the card
#   probe, stopped at once: the grace for the command + the grace for its
#   group, 30 + 30, never more than CARD_PROBE_TIMEOUT 30 + 30; the model
#   probe, MODEL_PROBE_TIMEOUT 10, has no kill) and then the retake
#   (describe runs before the probes) with its kill (60 + 30) = 150 s; plus writing the root's file. The nightly unit's TimeoutStopSec=240
#   (background_checks_timer.sh) is derived from this and tested with it.
#   The first snapshot and describe are cut at once. The one foreground
#   step bounded by more is `adapter repos` (600 s): a stop during it can
#   outlast TimeoutStopSec, and systemd's KILL then ends the runner; the
#   previous results.json stays (the file is only renamed into place
#   whole), the lock goes with the process and the next run removes the
#   leftover work directory. BG_TEST_SIGNAL_AFTER_WAIT
#   (<signal>:<file>) is a test hook only: once a wait returns and <file>
#   exists, the runner removes it and sends itself <signal>.
#
# Leftovers: describe, run and mark-wrong each run as a process group of
#   their own; when one exits, whatever is left of its group (a worker it
#   started in the background) gets TERM, then KILL after the grace, before
#   the backstop's second snapshot is taken. A check leaves nothing running.
#
# mark-wrong: calls `<check> mark-wrong <id> [<fingerprint>]` (the
#   fingerprint, when given, is the finding's as the owner read it in
#   results.json, passed on as it is) with the check's environment
#   (no BG_OUT), plus BG_RESULTS (the root's results.json, the findings the
#   owner reads), for a check whose `describe` says `mark_wrong: yes`, under
#   the check's describe timeout.
#
# Settings (.agent/settings.local, read by _settings.sh, never sourced):
#   background_results       the result store directory (required)
#   background_model         the model name; unset: model checks are skipped
#   background_model_url     default http://127.0.0.1:11434
#   background_run_limit     seconds for the whole run, default 7200
#   background_card_command  prints the card's busy percentage (split on
#                            blanks, run without a shell); default
#                            nvidia-smi --query-gpu=utilization.gpu
#                            --format=csv,noheader,nounits; busy above 20;
#                            a probe that fails (nonzero exit or no number)
#                            skips model checks, card-only checks still
#                            run; none: no probe, the card is taken as not
#                            busy and model checks run
#   background_checks        the workspace's checks, or none
#
# The check contract (summary; the knowledge note has it whole): a check is
# an executable .agent/background_checks/<name> (BG_CHECKS_DIR overrides
# the directory); `<name> describe` (given BG_ROOT_NAME, BG_ROOT_PATH and
# BG_WORKSPACE, so its answer may be the root's) prints `needs:`,
# `timeout:`, `summary:` and optionally `mark_wrong: yes` and `grace:
# <seconds>` (how long its run gets after TERM before KILL, in place of the
# runner's grace for its own process group only; 1 to MAX_CHECK_GRACE, 90,
# a larger value clamped with a warning); `<name> run` gets BG_ROOT_NAME,
# BG_ROOT_PATH, BG_REPOS, BG_OUT, BG_STATE, BG_WORKSPACE, BG_MODEL,
# BG_MODEL_URL, BG_DEADLINE (the epoch second the runner will cut it:
# its effective limit, which may be shorter than its declared timeout),
# runs in BG_OUT, and exits 0 (ran), 75 (skipped, reason in
# $BG_OUT/reason) or anything else (failed). A finding in
# $BG_OUT/findings.jsonl has a string id, title, verdict, summary and
# first_seen (a real date, YYYY-MM-DD), a list evidence whose entries are
# objects with a string repo, ref and note, and optionally a string url;
# a field outside these rules fails the check, the field named, and a
# field of the check's own is kept as written. Git's repository-selecting
# variables (GIT_DIR and the rest of `git rev-parse --local-env-vars`) are
# removed at the start, for the runner and every check alike.
#
# Time limits: the run has a deadline (background_run_limit). A check runs
# under `timeout --kill-after=<grace> <min(its timeout, time left - grace -
# the leftover sweep's grace - what is kept back)>`, <grace> being its own
# (describe's `grace:`) or the runner's, the sweep (what is left of its
# group once it exits gets TERM, then KILL after the runner's grace) the
# runner's grace, and what is kept back the second snapshot's
# share (twice what the first snapshot took, plus a second) and the grace;
# one cut by the deadline is `failed: run time limit reached`, one cut by
# its own timeout `failed: timeout after <n>s` (exit 124 or 137 counts as
# a cut only when the check lasted its limit; otherwise it is `exit <n>`
# with its stderr), and one not started because less than <floor> seconds
# would be left for it is `skipped: run time limit reached`; a root reached
# then is not asked for its repos. Every step is bounded so that it and its
# kill end by the deadline: `adapter repos` (600 s) and each backstop
# snapshot (300 s) are cut at the time left less the grace when that is
# shorter; describe (30 s), the model probe (10 s) and the card probe (30 s)
# at the time left less the grace and what is kept back, so the second
# snapshot always has its share. A step with not even a second left is not
# started: describe or a probe so is `skipped: run time limit reached`, the
# second snapshot (only after a slower step than expected) `failed: the
# backstop's second snapshot was not taken (run time limit reached)`. So
# the run ends by its deadline (writing the root's file after it takes a
# moment more). A cut `adapter repos` skips the root's checks with `no repo
# list (adapter repos cut at the run time limit (<n>s))`. Grace 30 s and
# floor 60 s, each at least 1; tests shorten them with BG_KILL_GRACE and
# BG_START_FLOOR, and the card probe's own 30 s with BG_CARD_PROBE_TIMEOUT
# (1 to 30: it only shortens it).
#
# Backstop: before each check's describe and after its run (a check skipped
# after describe included) the runner records, per repo (told
# apart by path), HEAD, the index (hash of `git ls-files -s`), `git status
# --porcelain --untracked-files=normal`, the content of modified tracked
# files (hash of `git diff`) and the checked-out branch's ref; a
# difference, a repo gone or a .git broken included, is `failed: changed
# during check <repo>`. Other refs (a new branch, refs/bugs) are not
# compared, nor is the content of an untracked file that was already there.
#
# Exit codes: 0 done (also "already running", and checks that failed or were
# skipped: those are in the result files); 1 usage error, or mark-wrong
# refused or failed; 2 the runner cannot work (background_results unset,
# the store cannot be created or written, the registry is malformed); 129,
# 130 or 143 stopped by HUP, INT or TERM.

set -euo pipefail

# Git's repository-selecting variables (GIT_DIR, GIT_WORK_TREE,
# GIT_INDEX_FILE and the others `git rev-parse --local-env-vars` lists)
# override `git -C`. Every repo the runner looks at, and every repo a check
# is given, is named by path, so they are removed for the runner and all it
# starts (the adapter, the snapshots, the checks). The fixed names cover a
# git that cannot list them.
for _git_var in GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS \
    GIT_CONFIG_COUNT GIT_OBJECT_DIRECTORY GIT_DIR GIT_WORK_TREE GIT_IMPLICIT_WORK_TREE \
    GIT_GRAFT_FILE GIT_INDEX_FILE GIT_NO_REPLACE_OBJECTS GIT_REPLACE_REF_BASE GIT_PREFIX \
    GIT_SHALLOW_FILE GIT_COMMON_DIR $(git rev-parse --local-env-vars 2>/dev/null || true); do
    unset "$_git_var"
done
unset _git_var
# The test_suite check's test-only hooks: never honoured from a runner's
# environment (a stray export would clone and run another repository).
unset BG_TEST_SUITE_CMD BG_TEST_SUITE_URL

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
WS_COPY="$(dirname "$(dirname "$SCRIPT_DIR")")"
SELF="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"
# shellcheck source=_settings.sh
source "$SCRIPT_DIR/_settings.sh"
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh"

# The machine's settings and registry are the main checkout's.
WS_MAIN="$(registry_main_checkout "$WS_COPY")"
CHECKS_DIR="${BG_CHECKS_DIR:-$WS_COPY/.agent/background_checks}"
# Absolute, since each check runs from its own output directory.
case "$CHECKS_DIR" in /*) ;; *) CHECKS_DIR="$PWD/$CHECKS_DIR" ;; esac
GRACE="${BG_KILL_GRACE:-30}"
FLOOR="${BG_START_FLOOR:-60}"
STOP_SNAPSHOT_CAP="${BG_STOP_SNAPSHOT_CAP:-60}"
# The most a check's describe may ask for as its own grace (`grace:`): it
# bounds the stop (header, Interrupts), which the nightly unit's
# TimeoutStopSec is derived from (background_checks_timer.sh).
MAX_CHECK_GRACE=90
CARD_BUSY_ABOVE=20
DEFAULT_TIMEOUT=3600
ADAPTER_TIMEOUT=600
MODEL_PROBE_TIMEOUT=10
CARD_PROBE_TIMEOUT="${BG_CARD_PROBE_TIMEOUT:-30}"
# A failed card probe's reason: the bytes of each stream looked at for its
# first line that is not blank, and that line's longest kept length in
# bytes (the probe runs under LC_ALL=C, so lengths count bytes).
CARD_DIAG_BYTES=4096
CARD_DIAG_LINE_BYTES=150
SNAPSHOT_TIMEOUT=300
DEFAULT_RUN_LIMIT=7200
DEFAULT_MODEL_URL="http://127.0.0.1:11434"
DEFAULT_CARD_COMMAND="nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits"
WORKSPACE_ROOT_NAME="_workspace"
CHECK_NAME_RE='^[a-z][a-z0-9_]*$'
REASON_MAX=2000

usage() {
    sed -n '/^# Usage:/,/^# run:/p' "${BASH_SOURCE[0]}" | sed -e '$d' -e 's/^# \{0,1\}//' >&2
}

die_usage() { echo "ERROR: $*" >&2; usage; exit 1; }

# The store cannot be written: the runner cannot work (exit 2).
die_store() { echo "ERROR: cannot write the result store $STORE${1:+ ($1)}" >&2; exit 2; }

now_iso() { date '+%Y-%m-%dT%H:%M:%S%:z'; }

# A whole number of at most nine digits (no overflow in arithmetic),
# matched in the C locale, where [0-9] is the ten ASCII digits only.
is_uint() { local LC_ALL=C; [[ "$1" =~ ^[0-9]{1,9}$ ]]; }

# A check name: [a-z][a-z0-9_]* in the C locale (another locale's ranges
# can take é or ²), and not none, which switches checks off.
is_check_name() { local LC_ALL=C; [[ "$1" =~ $CHECK_NAME_RE ]] && [ "$1" != none ]; }

# A whole number in base 10: 090 is 90 (bash arithmetic reads it as octal).
dec() { echo $(( 10#$1 )); }

# At least 1: a grace of 0 would turn off the KILL after TERM, and a
# floor of 0 could start a check with `timeout 0`, which is no limit.
if is_uint "$GRACE"; then GRACE="$(dec "$GRACE")"; else GRACE=30; fi
if is_uint "$FLOOR"; then FLOOR="$(dec "$FLOOR")"; else FLOOR=60; fi
if [ "$GRACE" -lt 1 ]; then GRACE=1; fi
if [ "$FLOOR" -lt 1 ]; then FLOOR=1; fi
if is_uint "$CARD_PROBE_TIMEOUT"; then CARD_PROBE_TIMEOUT="$(dec "$CARD_PROBE_TIMEOUT")"; else CARD_PROBE_TIMEOUT=30; fi
if [ "$CARD_PROBE_TIMEOUT" -lt 1 ]; then CARD_PROBE_TIMEOUT=1; fi
if [ "$CARD_PROBE_TIMEOUT" -gt 30 ]; then CARD_PROBE_TIMEOUT=30; fi
if is_uint "$STOP_SNAPSHOT_CAP"; then STOP_SNAPSHOT_CAP="$(dec "$STOP_SNAPSHOT_CAP")"; else STOP_SNAPSHOT_CAP=60; fi
if [ "$STOP_SNAPSHOT_CAP" -lt 1 ]; then STOP_SNAPSHOT_CAP=1; fi

# The last <n> lines of a file, joined with newlines (empty when absent).
tail_of() { [ -f "$1" ] && tail -n "${2:-5}" "$1" || true; }

# ---- settings ----

STORE=""
read_store() {
    STORE="$(settings_get "$WS_MAIN" background_results)" || {
        echo "ERROR: background_results is not set in .agent/settings.local (the result store directory; see .agent/settings.local.example)" >&2
        exit 2
    }
    if [[ "$STORE" != /* ]]; then
        echo "ERROR: background_results must be an absolute or ~/ path, got '$STORE'" >&2
        exit 2
    fi
}

MODEL=""
MODEL_URL=""
RUN_LIMIT=""
CARD_COMMAND=""
read_settings() {
    MODEL="$(settings_get "$WS_MAIN" background_model)" || MODEL=""
    MODEL_URL="$(settings_get "$WS_MAIN" background_model_url)" || MODEL_URL="$DEFAULT_MODEL_URL"
    MODEL_URL="${MODEL_URL%/}"
    RUN_LIMIT="$(settings_get "$WS_MAIN" background_run_limit)" || RUN_LIMIT="$DEFAULT_RUN_LIMIT"
    if is_uint "$RUN_LIMIT" && [ "$(dec "$RUN_LIMIT")" -gt 0 ]; then
        RUN_LIMIT="$(dec "$RUN_LIMIT")"
    else
        echo "WARNING: background_run_limit '$RUN_LIMIT' is not a positive number of seconds; using $DEFAULT_RUN_LIMIT" >&2
        RUN_LIMIT="$DEFAULT_RUN_LIMIT"
    fi
    CARD_COMMAND="$(settings_get "$WS_MAIN" background_card_command)" || CARD_COMMAND="$DEFAULT_CARD_COMMAND"
}

# ---- roots ----

# Print one root per line: <name>\t<path>\t<type>\t<check words>.
# The workspace first, then each registered non-parent project that names
# checks. A project whose settings file is malformed is printed with the
# type `invalid` and no checks (it is not run, and its results file is
# kept), with a line on stderr. Exit 2 when the registry is malformed.
list_roots() {
    local ws_checks entries name type path value rc
    if ws_checks="$(settings_get "$WS_MAIN" background_checks)" && [ -n "$ws_checks" ] && [ "$ws_checks" != none ]; then
        printf '%s\t%s\t%s\t%s\n' "$WORKSPACE_ROOT_NAME" "$WS_MAIN" workspace "$ws_checks"
    fi
    entries="$(registry_entries "$WS_MAIN")" || {
        echo "ERROR: the registry $(registry_file "$WS_MAIN") is malformed (see the lines above); nothing is run" >&2
        return 2
    }
    [ -n "$entries" ] || return 0
    while IFS=$'\t' read -r name type path; do
        [ -n "$name" ] || continue
        [ "$type" = "$REGISTRY_PARENT_TYPE" ] && continue
        rc=0
        value="$(project_file_get "$WS_MAIN" "$name" background_checks 2>/dev/null)" || rc=$?
        if [ "$rc" -eq 2 ]; then
            echo "WARNING: project '$name': its settings file $(project_file_path "$WS_MAIN" "$name") is invalid (project_setting.sh check $name says why); its checks are not run" >&2
            printf '%s\t%s\tinvalid\t\n' "$name" "$path"
            continue
        fi
        [ "$rc" -eq 0 ] || continue
        [ -n "$value" ] && [ "$value" != none ] || continue
        printf '%s\t%s\t%s\t%s\n' "$name" "$path" "$type" "$value"
    done <<< "$entries"
}

# Write the root's repo list (name:path lines) to <file>. On failure print
# the reason (one line) and return 1.
write_repos() {
    local name="$1" path="$2" type="$3" file="$4" err out rc=0
    if [ "$type" = workspace ]; then
        printf '%s:%s\n' "$(basename "$path")" "$path" > "$file"
        return 0
    fi
    err="$(mktemp -p "$WORK")"
    # The main checkout's dispatcher reads the machine's registry; it runs
    # from the main checkout, which its root guard accepts. It is bounded
    # by the time left, so a stalled adapter cannot hold the run past its
    # deadline.
    local limit t0
    if ! limit="$(bounded "$ADAPTER_TIMEOUT")"; then
        printf 'adapter repos not started: run time limit reached\n'
        return 1
    fi
    t0="$(date +%s)"
    out="$(cd "$WS_MAIN" && timeout --kill-after="$GRACE" "$limit" \
        "$WS_MAIN/.agent/scripts/adapter" --project "$name" repos 2>"$err" 9>&-)" || rc=$?
    if { [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; } && [ $(( $(date +%s) - t0 )) -ge "$limit" ]; then
        if [ "$limit" -lt "$ADAPTER_TIMEOUT" ]; then
            printf 'adapter repos cut at the run time limit (%ss)\n' "$limit"
        else
            printf 'adapter repos timed out after %ss\n' "$limit"
        fi
        return 1
    fi
    if [ "$rc" -ne 0 ] || [ -z "$out" ]; then
        # The first line that is not blank, read in bash: a grep piped into
        # head can take SIGPIPE under pipefail.
        local msg="" line
        while IFS= read -r line || [ -n "$line" ]; do
            [[ "$line" =~ ^[[:space:]]*$ ]] && continue
            msg="$line"; break
        done < "$err"
        [ -n "$msg" ] || msg="adapter repos exited $rc with no repos"
        printf '%s\n' "$msg"
        return 1
    fi
    printf '%s\n' "$out" > "$file"
}

# Seconds a step may take: <cap>, or the time left before the run's
# deadline, less <kept back> seconds and the kill grace, when that is
# shorter, so the step and its kill end <kept back> seconds before the
# deadline. Returns 1 (printing 0) when not even one second is left: the
# step is then not started, never started with a floor that would let it
# end past the deadline. With no deadline (mark-wrong, --dry-run) the cap.
bounded() {  # <cap> [<seconds kept back>]
    local cap="$1" keep="${2:-0}" left
    if [ "$DEADLINE" -eq 0 ]; then echo "$cap"; return 0; fi
    left=$(( DEADLINE - keep - $(date +%s) - GRACE ))
    if [ "$left" -lt 1 ]; then echo 0; return 1; fi
    if [ "$left" -lt "$cap" ]; then cap="$left"; fi
    echo "$cap"
}

# Seconds left for a check to start in: the time to the deadline less the
# kill grace.
time_left() { echo $(( DEADLINE - $(date +%s) - GRACE )); }

# ---- pre-skips ----

# describe output of a check, parsed into D_NEEDS, D_TIMEOUT, D_SUMMARY,
# D_MARK_WRONG and D_GRACE (its `grace:`, clamped to 1..MAX_CHECK_GRACE;
# without one the runner's GRACE). describe gets the root (BG_ROOT_NAME,
# BG_ROOT_PATH) and BG_WORKSPACE, so its answer may be the root's. Returns 1 when describe fails (reason in D_ERROR), or was
# not started for lack of time or stopped by a signal (D_SKIP set to the
# skip reason). describe runs through run_bounded, like the check's run:
# its output goes to a file, so a process it leaves behind cannot hold the
# runner, and its process group is stopped when it exits. <kept back> is
# passed to bounded. D_STARTED is 1 once describe was started.
D_NEEDS=""; D_TIMEOUT=""; D_SUMMARY=""; D_MARK_WRONG=""; D_GRACE=""; D_ERROR=""; D_SKIP=""; D_STARTED=0
describe_check() {  # <script> <seconds kept back> <root name> <root path>
    local script="$1" keep="${2:-0}" root="$3" rpath="$4" out o err rc=0 line key value lim
    D_NEEDS=""; D_TIMEOUT="$DEFAULT_TIMEOUT"; D_SUMMARY=""; D_MARK_WRONG=""; D_GRACE="$GRACE"; D_ERROR=""; D_SKIP=""; D_STARTED=0
    if ! lim="$(bounded 30 "$keep")"; then
        D_SKIP="run time limit reached"
        return 1
    fi
    D_STARTED=1
    err="$(mktemp -p "$WORK")"
    o="$(mktemp -p "$WORK")"
    run_bounded "$WORK" "$lim" "$o" "$err" env BG_ROOT_NAME="$root" BG_ROOT_PATH="$rpath" \
        BG_WORKSPACE="$WS_MAIN" "$script" describe || rc=$?
    if [ "$RB_CUT" -eq 1 ]; then
        D_SKIP="run interrupted ($STOP)"
        return 1
    fi
    out="$(cat "$o")"
    if [ "$rc" -ne 0 ]; then
        D_ERROR="describe failed (exit $rc)"
        local t
        t="$(tail_of "$err" 5)"
        [ -n "$t" ] && D_ERROR="$D_ERROR: $t"
        return 1
    fi
    while IFS= read -r line; do
        [[ "$line" == *:* ]] || continue
        key="${line%%:*}"; value="${line#*:}"
        key="$(_project_file_trim "$key")"; value="$(_project_file_trim "$value")"
        case "$key" in
            needs) D_NEEDS="$value" ;;
            timeout) if is_uint "$value" && [ "$(dec "$value")" -gt 0 ]; then D_TIMEOUT="$(dec "$value")"; fi ;;
            summary) D_SUMMARY="$value" ;;
            mark_wrong) D_MARK_WRONG="$value" ;;
            grace)
                if is_uint "$value" && [ "$(dec "$value")" -gt 0 ]; then
                    D_GRACE="$(dec "$value")"
                    if [ "$D_GRACE" -gt "$MAX_CHECK_GRACE" ]; then
                        echo "WARNING: check $(basename "$script") asks for a grace of ${D_GRACE}s; clamped to ${MAX_CHECK_GRACE}s" >&2
                        D_GRACE="$MAX_CHECK_GRACE"
                    fi
                else
                    # The last grace line counts, a bad one too: it never
                    # leaves an earlier good one in force.
                    D_GRACE="$GRACE"
                    echo "WARNING: check $(basename "$script") gives a grace that is not a positive whole number ('$value'); the runner's ${GRACE}s is used" >&2
                fi
                ;;
        esac
    done <<< "$out"
    return 0
}

needs_word() {  # <needs value> <word>
    local w
    local -a ws=()
    read -r -a ws <<< "$1"
    for w in ${ws[@]+"${ws[@]}"}; do [ "$w" = "$2" ] && return 0; done
    return 1
}

# Is the model installed? 0 yes; 1 not installed; 2 the server did not
# answer; 3 no time left to ask (<kept back> is passed to bounded).
model_installed() {  # [<seconds kept back>]
    local tags lim
    lim="$(bounded "$MODEL_PROBE_TIMEOUT" "${1:-0}")" || return 3
    tags="$(curl -fsS --max-time "$lim" "$MODEL_URL/api/tags" 2>/dev/null)" || return 2
    jq -e --arg m "$MODEL" '[.models[]? | (.name, .model) | select(. != null)]
        | any(. == $m or . == ($m + ":latest"))' <<< "$tags" >/dev/null 2>&1 && return 0
    jq -e . <<< "$tags" >/dev/null 2>&1 || return 2
    return 1
}

# Probe the card. Sets CARD_PCT (the highest number its stdout prints, the
# first number of each line) or CARD_NOTE (why there is no reading). When
# the probe ran and failed (nonzero exit, or no number) CARD_FAILED is 1:
# the caller skips model checks and lets card-only checks run, the card
# taken as not busy. background_card_command=none runs no probe: a note,
# CARD_FAILED empty, the card taken as not busy. (An empty value reads as
# unset in settings_get, so it never gets here.) Its stderr is never read
# for numbers. Returns 3 when no time is left to run it (<kept back> is
# passed to bounded) or the run's deadline cut it (timed out under a limit
# below CARD_PROBE_TIMEOUT), else 0. Timed out is the rule the checks use:
# exit 124 (TERM) or 137 (KILL after the grace) and it lasted its whole
# limit; a probe that exits 124 by itself was not cut.
CARD_PCT=""; CARD_NOTE=""; CARD_FAILED=""
probe_card() {  # [<seconds kept back>]
    local -a argv=()
    local out o rc=0 n line first="" chunk err lim cut="" LC_ALL=C
    CARD_PCT=""; CARD_NOTE=""; CARD_FAILED=""
    if [ "$CARD_COMMAND" = none ]; then
        CARD_NOTE="card probe off (background_card_command=none)"
        return 0
    fi
    read -r -a argv <<< "$CARD_COMMAND"
    lim="$(bounded "$CARD_PROBE_TIMEOUT" "${1:-0}")" || return 3
    err="$(mktemp -p "$WORK")"
    o="$(mktemp -p "$WORK")"
    # Through run_bounded, like describe: its output goes to a file, so a
    # worker it leaves behind (one that ignores TERM and keeps stdout open)
    # cannot hold the runner; a signal stops its group at once, and its
    # group is stopped when it exits.
    run_bounded "$PWD" "$lim" "$o" "$err" "${argv[@]}" || rc=$?
    if { [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; } && [ "$RB_MS" -ge $(( lim * 1000 )) ]; then
        cut=1
    fi
    # Cut by the run's deadline (its limit below CARD_PROBE_TIMEOUT), not
    # by its own: the run's time ran out, the card said nothing about
    # itself.
    if [ -n "$cut" ] && [ "$lim" -lt "$CARD_PROBE_TIMEOUT" ]; then
        return 3
    fi
    if [ "$rc" -ne 0 ]; then
        # The first line that is not blank, stdout's before stderr's. Only
        # the first CARD_DIAG_BYTES of each stream are looked at, taken by
        # head into a file (no pipe that could take SIGPIPE, and NUL bytes
        # count toward the limit; a last line with no newline is read too),
        # and the line is cut to CARD_DIAG_LINE_BYTES bytes: a probe that
        # floods one long line costs no more than a short one, in memory or
        # in the reason.
        chunk="$(mktemp -p "$WORK")"
        head -c "$CARD_DIAG_BYTES" "$o" > "$chunk" 2>/dev/null || true
        while IFS= read -r line || [ -n "$line" ]; do
            [[ "$line" =~ [^[:space:]] ]] && { first="$line"; break; }
        done < "$chunk"
        if [ -z "$first" ]; then
            head -c "$CARD_DIAG_BYTES" "$err" > "$chunk" 2>/dev/null || true
            while IFS= read -r line || [ -n "$line" ]; do
                [[ "$line" =~ [^[:space:]] ]] && { first="$line"; break; }
            done < "$chunk"
        fi
        if [ "${#first}" -gt "$CARD_DIAG_LINE_BYTES" ]; then
            first="${first:0:$CARD_DIAG_LINE_BYTES}..."
        fi
        if [ -z "$first" ]; then
            if [ -n "$cut" ]; then first="no answer within ${lim}s"; else first="no output"; fi
        fi
        # 127: the command is not there (no nvidia-smi); name the way back,
        # before the probe's own words so a cut reason still carries it.
        if [ "$rc" -eq 127 ]; then
            first="set background_card_command=none to run without a probe; $first"
        fi
        CARD_NOTE="card probe failed (exit $rc): $first"
        CARD_FAILED=1
        return 0
    fi
    out="$(cat "$o")"
    while IFS= read -r line; do
        [[ "$line" =~ ([0-9]+) ]] || continue
        n="${BASH_REMATCH[1]}"
        is_uint "$n" || n=999
        n="$(dec "$n")"
        if [ -z "$CARD_PCT" ] || [ "$n" -gt "$CARD_PCT" ]; then CARD_PCT="$n"; fi
    done <<< "$out"
    if [ -z "$CARD_PCT" ]; then
        CARD_NOTE="card probe failed: no number in its output"
        CARD_FAILED=1
    fi
}

# ---- backstop ----

# One line per repo: <path>\t<name>\t<hash of what a check could write>.
# Repos are told apart by path: two repos can share a name (ros2_colcon
# names each package repo by its directory, in every layer).
repo_snapshot() {
    local repos="$1" line name path head idx st wt sym ref
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        name="${line%%:*}"; path="${line#*:}"
        # A repo gone or a .git a check broke is a difference to record,
        # never a reason for the runner to stop (each git call that fails
        # leaves a marker in place of its output).
        if [ ! -d "$path" ]; then
            printf '%s\t%s\t%s\n' "$path" "$name" "missing"
            continue
        fi
        head="$(git -C "$path" rev-parse -q --verify HEAD 2>/dev/null)" || head="-"
        idx="$( { git -C "$path" ls-files -s 2>/dev/null || echo "ls-files failed"; } | sha256sum | cut -c1-64)"
        st="$( { GIT_OPTIONAL_LOCKS=0 git -C "$path" status --porcelain --untracked-files=normal 2>/dev/null || echo "status failed"; } | sha256sum | cut -c1-64)"
        # The content of modified tracked files (working tree against the
        # index; the index hash covers staged content), so an edit to a file
        # that was already modified is seen too.
        wt="$( { GIT_OPTIONAL_LOCKS=0 git -C "$path" diff --no-ext-diff --no-textconv --binary 2>/dev/null || echo "diff failed"; } | sha256sum | cut -c1-64)"
        ref="-"
        if sym="$(git -C "$path" symbolic-ref -q HEAD 2>/dev/null)"; then
            ref="$sym=$(git -C "$path" rev-parse -q --verify "$sym" 2>/dev/null || echo -)"
        fi
        printf '%s\t%s\t%s\n' "$path" "$name" "$(printf '%s %s %s %s %s' "$head" "$idx" "$st" "$wt" "$ref" | sha256sum | cut -c1-64)"
    done < "$repos"
}

# The repos whose snapshot differs, joined on the path under the C locale
# (sort and join must collate alike), separated by ", ". Each is named; a
# name that more than one repo of the root has is followed by its path.
snapshot_diff() {
    local before="$1" after="$2"
    LC_ALL=C join -t $'\t' -a1 -a2 -e MISSING -o 0,1.2,2.2,1.3,2.3 \
        <(LC_ALL=C sort -u "$before") <(LC_ALL=C sort -u "$after") \
        | LC_ALL=C awk -F'\t' '
            NR == FNR { count[$2]++; next }
            $4 != $5 {
                n = ($2 != "MISSING") ? $2 : $3
                out = out (out == "" ? "" : ", ") (count[n] > 1 ? n " (" $1 ")" : n)
            }
            END { if (out != "") print out }' "$before" -
}

# ---- recording ----

# Write one check's record to <file>.
# record <file> <name> <status> <reason> <started> <seconds> [<out dir>] [<card>]
# What the check wrote reaches jq as files, never as arguments, so its size
# is not bounded by the argument list; the reason and the card note are
# cut to REASON_MAX characters.
record() {
    local file="$1" name="$2" status="$3" reason="$4" started="$5" seconds="$6" out="${7:-}" card="${8:-}"
    local findings=/dev/null measure=/dev/null counts=/dev/null
    if [ -n "$out" ] && [ "$status" = ran ]; then
        [ -f "$out/findings.jsonl" ] && findings="$out/findings.jsonl"
        [ -f "$out/measure.json" ] && measure="$out/measure.json"
        [ -f "$out/counts.json" ] && counts="$out/counts.json"
    fi
    jq -n --arg status "$status" --arg reason "${reason:0:$REASON_MAX}" --arg started "$started" \
        --argjson seconds "$seconds" --rawfile findings "$findings" \
        --slurpfile measure "$measure" --slurpfile counts "$counts" \
        --arg card "${card:0:$REASON_MAX}" --arg name "$name" '
        {($name): ({status: $status, reason: $reason, started: $started, seconds: $seconds,
          findings: [$findings | split("\n")[] | select(test("\\S")) | fromjson],
          counts: ($counts[0] // {})}
          + (if ($measure | length) == 0 then {} else {measure: $measure[0]} end)
          + (if $card == "" then {} else {card: $card} end))}' > "$file"
}

# Check what a check wrote that ran: findings one JSON object per line, each
# a finding (string id, title, verdict, summary and first_seen, a list
# evidence, a string url when present; each evidence entry an object with a
# string repo, ref and note; first_seen a real date written YYYY-MM-DD),
# measure an object of numbers, counts an object of numbers.
# Prints the problem and returns 1.
output_problem() {
    local out="$1"
    if [ -f "$out/findings.jsonl" ]; then
        # Each line on its own: a pretty-printed object, or two values on
        # one line, is not one JSON value per line. Blank lines are skipped.
        if ! jq -Rne 'all(inputs | select(test("\\S")); try (fromjson | true) catch false)' \
            "$out/findings.jsonl" >/dev/null 2>&1; then
            echo "findings.jsonl is not one JSON object per line"; return 1
        fi
        if ! jq -Rne 'all(inputs | select(test("\\S")) | fromjson;
                type == "object"
                and all(.id, .title, .verdict, .summary, .first_seen; type == "string")
                and (.evidence | type) == "array"
                and ((has("url") | not) or (.url | type) == "string"))' \
            "$out/findings.jsonl" >/dev/null 2>&1; then
            echo "findings.jsonl has a line that is not a finding (a string id, title, verdict, summary and first_seen, and a list evidence)"; return 1
        fi
        if ! jq -Rne 'all(inputs | select(test("\\S")) | fromjson | .evidence[];
                type == "object" and all(.repo, .ref, .note; type == "string"))' \
            "$out/findings.jsonl" >/dev/null 2>&1; then
            echo "findings.jsonl has a finding whose evidence holds an entry that is not an object with a string repo, ref and note"; return 1
        fi
        # A real date written YYYY-MM-DD: strptime alone takes 2026-02-31
        # and 2026-2-3, so the date must come back unchanged from mktime
        # and strftime.
        if ! jq -Rne 'all(inputs | select(test("\\S")) | fromjson | .first_seen;
                . as $d | try (strptime("%Y-%m-%d") | mktime | strftime("%Y-%m-%d") == $d) catch false)' \
            "$out/findings.jsonl" >/dev/null 2>&1; then
            echo "findings.jsonl has a finding whose first_seen is not a date written YYYY-MM-DD"; return 1
        fi
    fi
    local f
    for f in measure counts; do
        [ -f "$out/$f.json" ] || continue
        # -s: the file holds exactly one value (jq -e alone judges the last).
        if ! jq -se 'length == 1 and (.[0] | type == "object" and all(.[]; type == "number"))' "$out/$f.json" >/dev/null 2>&1; then
            echo "$f.json is not a JSON object of numbers"; return 1
        fi
    done
    return 0
}

# ---- running a child ----

# Run <command> from <dir> under `timeout --kill-after=<grace> <limit>`
# (<grace> is RB_KILL_AFTER when set, a check's own grace, else GRACE), in
# the background, and wait for it, so a HUP, INT or TERM to the runner is
# handled at once: on_signal stops the child's process group (timeout leads
# a group of its own, which a terminal's ^C never reaches). <out> and <err>
# are files, or - to keep the runner's. Returns the child's exit code and
# sets RB_MS, its run time in milliseconds, and RB_CUT: 1 when the signal
# stopped the child while it was still running, 0 when it exited on its own
# (a signal that came after it exited, or as it exited, does not count).
RB_MS=0; RB_CUT=0
run_bounded() {  # <dir> <limit> <out> <err> <command>...
    local dir="$1" limit="$2" o="$3" e="$4" rc rc2 ns0 i
    shift 4
    CHILD_CUT=0
    ns0="$(date +%s%N)"
    (
        cd "$dir" || exit 1
        if [ "$o" != - ]; then exec >"$o"; fi
        if [ "$e" != - ]; then exec 2>"$e"; fi
        exec timeout --kill-after="${RB_KILL_AFTER:-$GRACE}" "$limit" "$@"
    ) </dev/null 9>&- &
    CHILD_PID=$!
    # A signal that came just before the child started.
    if [ -n "$STOP" ]; then
        CHILD_CUT=1
        kill -TERM -- "-$CHILD_PID" 2>/dev/null || kill -TERM "$CHILD_PID" 2>/dev/null || true
    fi
    while :; do
        rc=0; wait "$CHILD_PID" || rc=$?
        # A signal ends the wait early; wait again for the child itself.
        if [ -n "$STOP" ] && kill -0 "$CHILD_PID" 2>/dev/null; then continue; fi
        break
    done
    # Test hook only: a signal to the runner once the wait has returned.
    if [ -n "${BG_TEST_SIGNAL_AFTER_WAIT:-}" ] && [ -e "${BG_TEST_SIGNAL_AFTER_WAIT#*:}" ]; then
        rm -f "${BG_TEST_SIGNAL_AFTER_WAIT#*:}"
        kill -s "${BG_TEST_SIGNAL_AFTER_WAIT%%:*}" "$$"
    fi
    RB_MS=$(( ($(date +%s%N) - ns0) / 1000000 ))
    if [ -n "$STOP" ]; then
        # A signal that interrupted the wait as the child exited leaves the
        # wait's 128 + n in rc: the child's own code comes from waiting
        # again (bash keeps it; 127 is an older bash that does not).
        rc2=0; wait "$CHILD_PID" 2>/dev/null || rc2=$?
        [ "$rc2" -eq 127 ] || rc="$rc2"
    fi
    # What is left of the child's group (a worker it left behind, or a
    # process that ignores TERM after a signal) is stopped after every run,
    # not only after a signal: TERM, the runner's grace (never a check's
    # own), then KILL. So nothing a
    # check started runs on past its record, writes after the backstop's
    # second snapshot, or holds on after the lock is released.
    if kill -TERM -- "-$CHILD_PID" 2>/dev/null; then
        for (( i = 0; i < GRACE * 10; i++ )); do
            kill -0 -- "-$CHILD_PID" 2>/dev/null || break
            sleep 0.1
        done
        kill -KILL -- "-$CHILD_PID" 2>/dev/null || true
    fi
    RB_CUT="$CHILD_CUT"
    CHILD_PID=""
    return "$rc"
}

# ---- one check ----

run_one() {  # <root name> <root path> <repos file> <check> <record file>
    local root="$1" rpath="$2" repos="$3" check="$4" rec="$5"
    local started t0 script lim rc=0 reserve changed
    started="$(now_iso)"; t0="$(date +%s)"
    secs() { echo $(( $(date +%s) - t0 )); }

    if [ -n "$STOP" ]; then
        record "$rec" "$check" skipped "run interrupted ($STOP)" "$started" 0; return 0
    fi
    if ! is_check_name "$check"; then
        record "$rec" "$check" failed "bad check name" "$started" 0; return 0
    fi
    script="$CHECKS_DIR/$check"
    if [ ! -e "$script" ]; then
        record "$rec" "$check" failed "no such check" "$started" 0; return 0
    fi
    if [ ! -f "$script" ] || [ ! -x "$script" ]; then
        record "$rec" "$check" failed "not executable: $script" "$started" 0; return 0
    fi
    if [ "$(time_left)" -lt "$FLOOR" ]; then
        record "$rec" "$check" skipped "run time limit reached" "$started" 0; return 0
    fi

    # The backstop's baseline comes before describe, so a write describe
    # makes is seen too. Each snapshot is bounded like any child.
    if ! lim="$(bounded "$SNAPSHOT_TIMEOUT")"; then
        record "$rec" "$check" skipped "run time limit reached" "$started" "$(secs)"; return 0
    fi
    run_bounded "$WORK" "$lim" "$WORK/before" /dev/null "$SELF" __snapshot "$repos" || rc=$?
    if [ "$rc" -ne 0 ]; then
        if [ -n "$STOP" ]; then
            record "$rec" "$check" skipped "run interrupted ($STOP)" "$started" "$(secs)"
        elif [ "$lim" -lt "$SNAPSHOT_TIMEOUT" ]; then
            record "$rec" "$check" skipped "run time limit reached" "$started" "$(secs)"
        else
            record "$rec" "$check" failed "the backstop's snapshot did not finish (exit $rc)" "$started" "$(secs)"
        fi
        return 0
    fi
    # Time for the second snapshot and its kill is kept out of describe,
    # the probes and the check: its share (twice what the first took, and
    # a second) and the grace. Each of those steps ends that many seconds
    # before the deadline (a worker the check leaves behind is stopped
    # within the grace its own kill would have had), so the second snapshot
    # always has its share and ends by the deadline.
    reserve=$(( 2 * ((RB_MS + 999) / 1000) + 1 + GRACE ))

    check_body "$root" "$rpath" "$repos" "$check" "$script" "$reserve"

    # The second snapshot is taken unless nothing of the check ran (its
    # describe not started) or a signal cut the check itself. Once a signal
    # has come (before the snapshot or during it), it is taken in the
    # foreground, waited out under its bound, so a check that finished
    # keeps its result only after the backstop has seen its repos.
    if [ "$R_TOUCHED" -eq 1 ] && [ "$R_CUT" -eq 0 ]; then
        rc=0
        if [ -z "$STOP" ]; then
            if lim="$(bounded "$SNAPSHOT_TIMEOUT")"; then
                run_bounded "$WORK" "$lim" "$WORK/after" /dev/null "$SELF" __snapshot "$repos" || rc=$?
            else
                rc=-1
            fi
        fi
        if [ -n "$STOP" ]; then
            # After a signal the retake is capped (STOP_SNAPSHOT_CAP), so
            # the stop ends within the unit's TimeoutStopSec; one cut so
            # is the failure below, never "unchanged".
            rc=0
            if lim="$(bounded "$STOP_SNAPSHOT_CAP")"; then
                timeout --kill-after="$GRACE" "$lim" "$SELF" __snapshot "$repos" \
                    >"$WORK/after" 2>/dev/null </dev/null 9>&- || rc=$?
            else
                rc=-1
            fi
        fi
        if [ "$rc" -eq -1 ]; then
            R_STATUS=failed
            R_REASON="the backstop's second snapshot was not taken (run time limit reached)"
        elif [ "$rc" -ne 0 ]; then
            R_STATUS=failed
            R_REASON="the backstop's second snapshot did not finish (exit $rc)"
        else
            changed="$(snapshot_diff "$WORK/before" "$WORK/after")"
            if [ -n "$changed" ]; then
                R_STATUS=failed
                R_REASON="changed during check $changed; if another process (a pull, a merge) made the change, a re-run clears it"
            fi
        fi
    fi
    record "$rec" "$check" "$R_STATUS" "$R_REASON" "$started" "$(secs)" "$R_OUT" "$R_CARD"
}

# Everything between the backstop's two snapshots: describe, the pre-skips
# and the check's run. Sets R_STATUS, R_REASON, R_OUT (the output directory
# of a check that ran), R_CARD, R_CUT (1 when a signal stopped the check
# while it ran) and R_TOUCHED (1 once the check's describe was started).
# Describe, the probes and the run each end <seconds kept back> before the
# deadline.
R_STATUS=""; R_REASON=""; R_OUT=""; R_CARD=""; R_CUT=0; R_TOUCHED=0
check_body() {  # <root name> <root path> <repos file> <check> <script> <seconds kept back>
    local root="$1" rpath="$2" repos="$3" check="$4" script="$5" reserve="$6"
    local budget eff cut_by_deadline=0 out err rc reason status state outcome t
    R_STATUS=""; R_REASON=""; R_OUT=""; R_CARD=""; R_CUT=0; R_TOUCHED=0
    rc=0; describe_check "$script" "$reserve" "$root" "$rpath" || rc=$?
    R_TOUCHED="$D_STARTED"
    if [ "$rc" -ne 0 ]; then
        if [ -n "$D_SKIP" ]; then
            R_STATUS=skipped; R_REASON="$D_SKIP"
        else
            R_STATUS=failed; R_REASON="$D_ERROR"
        fi
        return 0
    fi
    # Once a signal has come no probe is started, nor the check: each is
    # skipped as interrupted, so a stop waits out at most the one probe
    # already running (the stop bound in the header holds).
    if [ -n "$STOP" ]; then
        R_STATUS=skipped; R_REASON="run interrupted ($STOP)"; return 0
    fi
    if needs_word "$D_NEEDS" model; then
        if [ -z "$MODEL" ]; then
            R_STATUS=skipped; R_REASON="no model set"; return 0
        fi
        rc=0; model_installed "$reserve" || rc=$?
        # A signal during the probe is the reason, not what the probe saw
        # (a server cut off by it reads as not answering).
        if [ -n "$STOP" ]; then
            R_STATUS=skipped; R_REASON="run interrupted ($STOP)"; return 0
        fi
        if [ "$rc" -eq 1 ]; then
            R_STATUS=skipped; R_REASON="model $MODEL not installed"; return 0
        elif [ "$rc" -eq 2 ]; then
            R_STATUS=skipped; R_REASON="model server not answering at $MODEL_URL"; return 0
        elif [ "$rc" -eq 3 ]; then
            R_STATUS=skipped; R_REASON="run time limit reached"; return 0
        fi
    fi
    if needs_word "$D_NEEDS" model || needs_word "$D_NEEDS" card; then
        rc=0; probe_card "$reserve" || rc=$?
        # Likewise: a probe cut by a signal is not a reading.
        if [ -n "$STOP" ]; then
            R_STATUS=skipped; R_REASON="run interrupted ($STOP)"; return 0
        fi
        if [ "$rc" -eq 3 ]; then
            R_STATUS=skipped; R_REASON="run time limit reached"; return 0
        fi
        if [ -n "$CARD_PCT" ]; then
            R_CARD="${CARD_PCT}%"
            if [ "$CARD_PCT" -gt "$CARD_BUSY_ABOVE" ]; then
                R_STATUS=skipped; R_REASON="card busy (${CARD_PCT}%)"; return 0
            fi
        else
            R_CARD="$CARD_NOTE"
            # A probe that ran and failed (no driver, no nvidia-smi) would
            # leave a model check to time out on a card it cannot use; the
            # probe's own words are the reason. A card-only check still runs.
            if [ -n "$CARD_FAILED" ] && needs_word "$D_NEEDS" model; then
                R_STATUS=skipped; R_REASON="card not usable${CARD_NOTE#card probe failed}"; return 0
            fi
        fi
    fi

    # The time left may have shrunk during the snapshot, describe and the
    # probes; kept back are the check's own kill-after (its grace), the
    # sweep of what its group leaves (the runner's grace, run_bounded) and
    # the second snapshot's share and grace, so all of them end by the
    # deadline.
    budget=$(( DEADLINE - $(date +%s) - D_GRACE - GRACE - reserve ))
    if [ "$budget" -lt "$FLOOR" ]; then
        R_STATUS=skipped; R_REASON="run time limit reached"; return 0
    fi
    if [ -n "$STOP" ]; then
        R_STATUS=skipped; R_REASON="run interrupted ($STOP)"; return 0
    fi
    eff="$D_TIMEOUT"
    if [ "$budget" -lt "$eff" ]; then eff="$budget"; cut_by_deadline=1; fi

    out="$WORK/out.$root.$check"; rm -rf "$out"; mkdir -p "$out" 2>/dev/null || die_store "$out"
    err="$WORK/err.$root.$check"
    state="$STORE/$root/state/$check"
    mkdir -p "$state" 2>/dev/null || die_store "$state"
    rc=0
    # BG_DEADLINE is the epoch second the check will be cut at (its
    # effective limit from now), so a check can stop in time and keep what
    # it found; the declared timeout may be longer.
    # The check's own grace is its group's kill-after only (RB_KILL_AFTER);
    # its leftovers, the snapshots and the probes keep the runner's.
    RB_KILL_AFTER="$D_GRACE"
    run_bounded "$out" "$eff" /dev/null "$err" env BG_ROOT_NAME="$root" BG_ROOT_PATH="$rpath" \
        BG_REPOS="$repos" BG_OUT="$out" BG_STATE="$state" BG_WORKSPACE="$WS_MAIN" \
        BG_MODEL="$MODEL" BG_MODEL_URL="$MODEL_URL" BG_DEADLINE="$(( $(date +%s) + eff ))" \
        "$script" run || rc=$?
    RB_KILL_AFTER=""

    # 124 (TERM) and 137 (KILL after the grace) are timeout's codes, but a
    # check can exit 124 itself or be killed (out of memory): only one that
    # lasted its whole limit was cut.
    outcome="$rc"
    if { [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; } && [ "$RB_MS" -ge $(( eff * 1000 )) ]; then
        outcome="cut"
    fi
    # Interrupted only when the signal stopped the check while it ran: one
    # that had already exited keeps its own result.
    if [ "$RB_CUT" -eq 1 ]; then outcome="interrupted"; R_CUT=1; fi
    case "$outcome" in
        0)
            if reason="$(output_problem "$out")"; then status=ran; reason=""
            else status=failed; fi
            ;;
        75)
            status=skipped
            # Only a regular file is read (a FIFO would block), and only its
            # first REASON_MAX bytes.
            reason=""
            if [ -f "$out/reason" ]; then
                reason="$( { head -c "$REASON_MAX" "$out/reason" | head -n 1; } 2>/dev/null || true)"
                reason="${reason#skipped: }"
                [ -n "$reason" ] || reason="no reason given (\$BG_OUT/reason is empty)"
            elif [ -e "$out/reason" ] || [ -L "$out/reason" ]; then
                reason="no reason given (\$BG_OUT/reason is not a regular file)"
            else
                reason="no reason given (\$BG_OUT/reason is empty)"
            fi
            ;;
        interrupted)
            status=failed
            reason="interrupted ($STOP)"
            ;;
        cut)
            status=failed
            if [ "$cut_by_deadline" -eq 1 ]; then reason="run time limit reached"
            else reason="timeout after ${eff}s"; fi
            ;;
        *)
            status=failed
            reason="exit $rc"
            t="$(tail_of "$err" 5)"
            [ -n "$t" ] && reason="$reason: $t"
            ;;
    esac
    R_STATUS="$status"; R_REASON="$reason"; R_OUT="$out"
}

# ---- one root ----

run_root() {  # <name> <path> <type> <check words>
    local name="$1" rpath="$2" type="$3" words="$4" started dir repos msg check i=0
    local -a checks=() seen=() list=()
    # Split on blanks only: a word such as * is never matched against files.
    read -r -a list <<< "$words"
    started="$(now_iso)"
    dir="$STORE/$name"
    mkdir -p "$dir" 2>/dev/null || die_store "$dir"
    rm -f "$dir"/.results.json.tmp.* 2>/dev/null || true
    for check in ${list[@]+"${list[@]}"}; do
        [[ " ${seen[*]-} " == *" $check "* ]] && continue
        seen+=("$check")
        if [ -n "$ONLY_CHECK" ] && [ "$check" != "$ONLY_CHECK" ]; then continue; fi
        checks+=("$check")
    done
    if [ -n "$ONLY_CHECK" ] && [ "${#checks[@]}" -eq 0 ]; then
        echo "WARNING: root '$name' does not switch on check '$ONLY_CHECK'; nothing run for it" >&2
        return 0
    fi
    local rdir="$WORK/root.$name"
    mkdir -p "$rdir"
    repos="$rdir/repos"
    if [ -n "$STOP" ]; then
        for check in "${checks[@]}"; do
            i=$((i + 1))
            record "$rdir/$(printf '%04d' "$i").json" "$check" skipped "run interrupted ($STOP)" "$(now_iso)" 0
        done
    elif [ "$(time_left)" -lt "$FLOOR" ]; then
        # No check could start: the adapter is not asked for the repos.
        for check in "${checks[@]}"; do
            i=$((i + 1))
            record "$rdir/$(printf '%04d' "$i").json" "$check" skipped "run time limit reached" "$(now_iso)" 0
        done
    elif ! msg="$(write_repos "$name" "$rpath" "$type" "$repos")"; then
        for check in "${checks[@]}"; do
            i=$((i + 1))
            record "$rdir/$(printf '%04d' "$i").json" "$check" skipped "no repo list ($msg)" "$(now_iso)" 0
        done
    else
        for check in "${checks[@]}"; do
            i=$((i + 1))
            run_one "$name" "$rpath" "$repos" "$check" "$rdir/$(printf '%04d' "$i").json"
        done
    fi
    # With --check, the other configured checks keep their old entries. The
    # kept entries go to jq as a file; a previous file that is empty or not
    # an object keeps nothing.
    local keep="$rdir/keep.json"
    echo '{}' > "$keep"
    if [ -n "$ONLY_CHECK" ] && [ -f "$dir/results.json" ]; then
        printf '%s\n' "${seen[@]}" > "$rdir/names"
        jq -c --rawfile names "$rdir/names" --arg only "$ONLY_CHECK" '
            ($names | split("\n")) as $n
            | (.checks // {})
            | with_entries(select(.key as $k | any($n[]; . == $k) and $k != $only))' \
            "$dir/results.json" > "$keep" 2>/dev/null || echo '{}' > "$keep"
    fi
    local tmp
    tmp="$(mktemp "$dir/.results.json.tmp.XXXXXX" 2>/dev/null)" || die_store "$dir"
    {
        if [ "$i" -gt 0 ]; then cat "$rdir"/[0-9]*.json; fi
    } | jq -s --arg root "$name" --arg started "$started" --arg finished "$(now_iso)" --slurpfile keep "$keep" '
        {schema: 1, root: $root, started: $started, finished: $finished,
         checks: (($keep[0] // {}) + (reduce .[] as $c ({}; . + $c)))}' > "$tmp" || die_store "$tmp"
    mv -f "$tmp" "$dir/results.json" || die_store "$dir/results.json"
}

# ---- subcommands ----

# Remove the work directory on exit. HUP, INT and TERM stop the process
# group of the check (or snapshot) running in the background, if any; in a
# run they set STOP, so the run writes the root it is in and ends with
# 128 + the signal, and otherwise they exit at once.
set_traps() {
    trap 'rm -rf "$WORK"' EXIT
    trap 'on_signal HUP 129' HUP
    trap 'on_signal INT 130' INT
    trap 'on_signal TERM 143' TERM
}

on_signal() {  # <signal name> <exit code>
    STOP="$1"; STOP_RC="$2"
    if [ -n "$CHILD_PID" ]; then
        # Cut only a child still running: one that already exited (reaped,
        # or a zombie not yet reaped) keeps its own result. Its group is
        # stopped either way, for anything it left behind.
        if child_running "$CHILD_PID"; then CHILD_CUT=1; fi
        kill -TERM -- "-$CHILD_PID" 2>/dev/null || kill -TERM "$CHILD_PID" 2>/dev/null || true
    fi
    [ "$IN_RUN" -eq 1 ] || exit "$2"
}

# Is <pid> a process that has not exited? A zombie (exited, not yet reaped)
# has; /proc tells it apart where there is one.
child_running() {  # <pid>
    local stat
    kill -0 "$1" 2>/dev/null || return 1
    if [ -r "/proc/$1/stat" ] && IFS= read -r stat < "/proc/$1/stat" 2>/dev/null; then
        stat="${stat##*) }"
        [ "${stat%% *}" != Z ] || return 1
    fi
    return 0
}

ONLY_ROOT=""; ONLY_CHECK=""; DRY=0; WORK=""; DEADLINE=0
STOP=""; STOP_RC=0; CHILD_PID=""; CHILD_CUT=0; IN_RUN=0; RB_KILL_AFTER=""

cmd_run() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --root) [ $# -ge 2 ] && [ -n "$2" ] || die_usage "--root needs a name"; ONLY_ROOT="$2"; shift 2 ;;
            --check) [ $# -ge 2 ] && [ -n "$2" ] || die_usage "--check needs a name"; ONLY_CHECK="$2"; shift 2 ;;
            --dry-run) DRY=1; shift ;;
            *) die_usage "run: unknown argument '$1'" ;;
        esac
    done
    if [ -n "$ONLY_CHECK" ] && ! is_check_name "$ONLY_CHECK"; then
        die_usage "--check '$ONLY_CHECK' is not a check name ([a-z][a-z0-9_]*, not none)"
    fi
    read_store
    read_settings
    local roots rc=0
    if [ "$DRY" -eq 1 ]; then
        roots="$(list_roots)" || exit 2
        WORK="$(mktemp -d)"
        set_traps
        dry_run "$roots"
        return 0
    fi
    mkdir -p "$STORE" 2>/dev/null || die_store
    # fd 9 holds the lock; every child is started with it closed, so a
    # check that leaves a process behind does not keep the lock.
    if ! { exec 9>"$STORE/.lock"; } 2>/dev/null; then die_store "$STORE/.lock"; fi
    if ! flock -n 9; then
        echo "background checks already running (lock $STORE/.lock held); nothing done"
        exit 0
    fi
    DEADLINE=$(( $(date +%s) + RUN_LIMIT ))
    roots="$(list_roots)" || rc=$?
    [ "$rc" -eq 0 ] || exit 2
    # A runner killed outright (KILL, power loss) leaves its work directory
    # behind; the lock is held, so no other run is using one.
    rm -rf "$STORE"/.work.* 2>/dev/null || true
    WORK="$(mktemp -d -p "$STORE" .work.XXXXXX 2>/dev/null)" || die_store
    IN_RUN=1
    set_traps
    local name path type words found=0
    while IFS=$'\t' read -r name path type words; do
        [ -n "$name" ] || continue
        # Interrupted: the root in progress was written; the rest keep
        # their previous files.
        [ -z "$STOP" ] || break
        [ "$type" = invalid ] && continue
        if [ -n "$ONLY_ROOT" ] && [ "$name" != "$ONLY_ROOT" ]; then continue; fi
        found=1
        run_root "$name" "$path" "$type" "$words"
    done <<< "$roots"
    if [ -n "$ONLY_ROOT" ] && [ "$found" -eq 0 ]; then
        echo "WARNING: root '$ONLY_ROOT' has no background checks switched on; nothing run" >&2
    fi
    if [ -n "$STOP" ]; then
        echo "background checks interrupted ($STOP); the root in progress was written, later roots were not run" >&2
        exit "$STOP_RC"
    fi
    if [ -z "$ONLY_ROOT" ] && [ -z "$ONLY_CHECK" ]; then
        remove_switched_off "$roots"
    fi
    return 0
}

# After a whole run: a root in the store that is no longer switched on
# (none, the key removed, the project unregistered) loses its results file,
# so no reader shows findings from checks that no longer run. Its state
# directory is kept for when it is switched on again; a root whose settings
# file is invalid keeps its file.
# The names are matched in bash: under pipefail a producer piped into
# grep -q can take SIGPIPE once grep matches and quits, and the root would
# read as switched off.
remove_switched_off() {  # <roots>
    local dir name line on=$'\n'
    while IFS= read -r line; do
        [ -n "$line" ] && on+="${line%%$'\t'*}"$'\n'
    done <<< "$1"
    # Only a real directory directly under the store: a symlink (to a
    # directory or not) is never followed out of the store.
    for dir in "$STORE"/*; do
        [ -L "$dir" ] && continue
        [ -d "$dir" ] || continue
        name="$(basename "$dir")"
        if [[ "$on" != *$'\n'"$name"$'\n'* ]]; then
            rm -f "$dir/results.json"
        fi
    done
}

dry_run() {
    local roots="$1" name path type words msg check found=0
    local -a list=() seen=()
    if [ -z "$roots" ]; then
        echo "no root has background checks switched on"
        return 0
    fi
    echo "store: $STORE"
    echo "model: ${MODEL:-(none)} at $MODEL_URL; run limit ${RUN_LIMIT}s"
    while IFS=$'\t' read -r name path type words; do
        [ -n "$name" ] || continue
        if [ -n "$ONLY_ROOT" ] && [ "$name" != "$ONLY_ROOT" ]; then continue; fi
        found=1
        seen=()
        echo "root $name ($path)"
        if [ "$type" = invalid ]; then
            echo "  its settings file is invalid; not run"
            continue
        fi
        if msg="$(write_repos "$name" "$path" "$type" "$WORK/repos.$name")"; then
            sed 's/^/  repo /' "$WORK/repos.$name"
        else
            echo "  no repo list ($msg)"
        fi
        read -r -a list <<< "$words"
        for check in ${list[@]+"${list[@]}"}; do
            # Listed once, as run runs it once.
            [[ " ${seen[*]-} " == *" $check "* ]] && continue
            seen+=("$check")
            if [ -n "$ONLY_CHECK" ] && [ "$check" != "$ONLY_CHECK" ]; then continue; fi
            if ! is_check_name "$check"; then
                echo "  check $check: bad check name"
            elif [ ! -e "$CHECKS_DIR/$check" ]; then
                echo "  check $check: no such check"
            elif [ ! -f "$CHECKS_DIR/$check" ] || [ ! -x "$CHECKS_DIR/$check" ]; then
                echo "  check $check: not executable"
            elif describe_check "$CHECKS_DIR/$check" 0 "$name" "$path"; then
                echo "  check $check: $CHECKS_DIR/$check (needs: ${D_NEEDS:-nothing}; timeout ${D_TIMEOUT}s; grace ${D_GRACE}s)${D_SUMMARY:+ $D_SUMMARY}"
            else
                echo "  check $check: $D_ERROR"
            fi
        done
        if [ -n "$ONLY_CHECK" ] && [[ " ${seen[*]-} " != *" $ONLY_CHECK "* ]]; then
            echo "  (check $ONLY_CHECK is not switched on for this root)"
        fi
    done <<< "$roots"
    if [ -n "$ONLY_ROOT" ] && [ "$found" -eq 0 ]; then
        echo "WARNING: root '$ONLY_ROOT' has no background checks switched on; nothing run" >&2
    fi
}

cmd_mark_wrong() {
    [ $# -eq 3 ] || [ $# -eq 4 ] || die_usage "mark-wrong takes <root> <check> <id> [<fingerprint>]"
    local root="$1" check="$2" id="$3" path type entry script rc=0
    local -a seen=()
    if [ $# -eq 4 ]; then
        [[ "$4" =~ ^[0-9a-f]{64}$ ]] || die_usage "the fingerprint is 64 hex digits (results.json's fingerprint)"
        seen=("$4")
    fi
    if ! is_check_name "$check"; then
        die_usage "'$check' is not a check name ([a-z][a-z0-9_]*, not none)"
    fi
    [ -n "$id" ] || die_usage "the finding id is empty"
    read_store
    read_settings
    if [ "$root" = "$WORKSPACE_ROOT_NAME" ]; then
        path="$WS_MAIN"; type=workspace
    else
        entry="$(registry_lookup "$WS_MAIN" "$root")" || rc=$?
        if [ "$rc" -eq 2 ]; then echo "ERROR: the registry is malformed" >&2; exit 2; fi
        if [ "$rc" -ne 0 ]; then echo "ERROR: '$root' is neither $WORKSPACE_ROOT_NAME nor a registered project" >&2; exit 1; fi
        type="$(cut -f1 <<< "$entry")"; path="$(cut -f2 <<< "$entry")"
        if [ "$type" = "$REGISTRY_PARENT_TYPE" ]; then
            echo "ERROR: '$root' is a parent root; its instances are the roots checks run for" >&2; exit 1
        fi
    fi
    script="$CHECKS_DIR/$check"
    if [ ! -f "$script" ] || [ ! -x "$script" ]; then
        echo "ERROR: no executable check '$check' at $script" >&2; exit 1
    fi
    WORK="$(mktemp -d)"
    set_traps
    if ! describe_check "$script" 0 "$root" "$path"; then
        echo "ERROR: check '$check': $D_ERROR" >&2; exit 1
    fi
    if [ "$D_MARK_WRONG" != yes ]; then
        echo "ERROR: check '$check' does not take mark-wrong (its describe has no 'mark_wrong: yes')" >&2
        exit 1
    fi
    local repos="$WORK/repos" msg
    if ! msg="$(write_repos "$root" "$path" "$type" "$repos")"; then
        echo "ERROR: no repo list for '$root': $msg" >&2; exit 1
    fi
    local state="$STORE/$root/state/$check"
    mkdir -p "$state" 2>/dev/null || die_store "$state"
    # Bounded by the check's own timeout, as its run is.
    rc=0
    # BG_RESULTS: the findings the owner reads, so the check marks the
    # finding he saw, not what a run in progress has judged since.
    run_bounded "$WORK" "$D_TIMEOUT" - - env -u BG_OUT BG_ROOT_NAME="$root" BG_ROOT_PATH="$path" \
        BG_REPOS="$repos" BG_STATE="$state" BG_WORKSPACE="$WS_MAIN" BG_MODEL="$MODEL" \
        BG_MODEL_URL="$MODEL_URL" BG_RESULTS="$STORE/$root/results.json" \
        "$script" mark-wrong "$id" "${seen[@]}" || rc=$?
    local elapsed_ms="$RB_MS"
    if { [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; } && [ "$elapsed_ms" -ge $(( D_TIMEOUT * 1000 )) ]; then
        echo "ERROR: check '$check' mark-wrong '$id' timed out after ${D_TIMEOUT}s" >&2
        exit 1
    fi
    if [ "$rc" -ne 0 ]; then
        echo "ERROR: check '$check' mark-wrong '$id' failed (exit $rc)" >&2
        exit 1
    fi
}

[ $# -ge 1 ] || { usage; exit 1; }
sub="$1"; shift
case "$sub" in
    run) cmd_run "$@" ;;
    mark-wrong) cmd_mark_wrong "$@" ;;
    # Internal: the backstop's snapshot of a repo list, run by run_one under
    # a time bound of its own.
    __snapshot) [ $# -eq 1 ] || die_usage "__snapshot takes <repos file>"; repo_snapshot "$1" ;;
    -h|--help) usage; exit 0 ;;
    *) die_usage "unknown subcommand '$sub'" ;;
esac
