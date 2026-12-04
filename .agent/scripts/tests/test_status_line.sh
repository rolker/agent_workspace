#!/usr/bin/env bash
# .agent/scripts/tests/test_status_line.sh
# Tests for the optional status line's scripts (issue 649):
# _status_line_scope.sh, agent_status.sh, status_line_lines.sh and
# status_line_command.sh. The installer's opt-in is tested in
# test_user_tier_install.sh, the SessionStart hook's branch in
# test_session_start_layer.sh, and the "inert outside roots" rule with the
# opt-in present in test_user_tier_guard.sh.
#
# Hermetic: one `mktemp -d` sandbox (it honours TMPDIR) holds a workspace
# copy with its own registry, a registered root, an unrelated folder and
# the HOME every script runs with. The real ~/.claude is never read or
# written; no network, no git call by the scripts (a git shim on PATH
# counts any).
#
# Run: bash .agent/scripts/tests/test_status_line.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WS_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

command -v jq >/dev/null 2>&1 || { echo "FATAL: jq is required" >&2; exit 1; }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

WSC="$SANDBOX/ws"
mkdir -p "$WSC/.agent/scripts"
for f in _project_registry.sh _status_line_scope.sh agent_status.sh status_line_lines.sh status_line_command.sh; do
    cp "$WS_ROOT/.agent/scripts/$f" "$WSC/.agent/scripts/"
done
cp -r "$WS_ROOT/.agent/project_types" "$WSC/.agent/"

PROOT="$SANDBOX/demo"
WTD="$SANDBOX/ws/worktrees/project/demo"
mkdir -p "$PROOT/src" "$WTD/issue-demo-1"
echo "demo single_project $PROOT worktrees=$WTD" > "$WSC/.agent/projects.local"

OUTSIDE="$SANDBOX/unrelated"
mkdir -p "$OUTSIDE"

FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME/.claude"
OPT_IN="$FAKE_HOME/.claude/agent-workspace-status-line"
STATUS_DIR="$FAKE_HOME/.claude/agent-status"
opt_in() { printf 'checkout=%s\nagent_status=%s\ntext=on\nstatusline=ours\n' "$WSC" "$WSC/.agent/scripts/agent_status.sh" > "$OPT_IN"; }
opt_out() { rm -f "$OPT_IN"; }

# A git shim first on PATH: the scripts must make no git call.
SHIM="$SANDBOX/bin"
GIT_LOG="$SANDBOX/git-calls"
mkdir -p "$SHIM"
printf '#!/usr/bin/env bash\necho "$*" >> "%s"\nexec %s "$@"\n' "$GIT_LOG" "$(command -v git)" > "$SHIM/git"
chmod +x "$SHIM/git"
: > "$GIT_LOG"

# agent_status.sh from <dir> with session <sid> ("" for none).
AS="$WSC/.agent/scripts/agent_status.sh"
as() {  # <dir> <sid> <args...>
    local dir="$1" sid="$2"
    shift 2
    (cd "$dir" && env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_SESSION_ID HOME="$FAKE_HOME" PATH="$SHIM:$PATH" \
        ${sid:+CLAUDE_CODE_SESSION_ID="$sid"} bash "$AS" "$@")
}
# The draw scripts, with a status line payload.
payload() {  # <session id> <project_dir> [current_dir]
    jq -cn --arg s "$1" --arg p "$2" --arg c "${3:-$2}" \
        '{session_id: $s, cwd: $c, workspace: {current_dir: $c, project_dir: $p}, model: {display_name: "Test Model"}}'
}
draw() {  # <script> <payload>
    HOME="$FAKE_HOME" PATH="$SHIM:$PATH" bash "$WSC/.agent/scripts/$1" <<< "$2"
}
ESC=$'\033'

# --------------------------------------------------------- not opted in ---
opt_out
out="$(as "$WSC" s1 "the work" "WORKING: on it" 2>&1)"; rc=$?
[[ "$rc" -eq 0 && -z "$out" && ! -e "$STATUS_DIR" ]] \
    && pass "agent_status.sh without the opt-in: does nothing, says nothing, exit 0" \
    || fail "agent_status.sh without the opt-in (rc=$rc out=$out)"
mkdir -p "$STATUS_DIR"; printf 'w\nWORKING: x\n' > "$STATUS_DIR/s1"
out="$(draw status_line_lines.sh "$(payload s1 "$WSC")")"; rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] \
    && pass "status_line_lines.sh without the opt-in prints nothing, even with a session file" \
    || fail "status_line_lines.sh without the opt-in (rc=$rc out=$out)"
out="$(draw status_line_command.sh "$(payload s1 "$WSC")")"; rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] \
    && pass "status_line_command.sh without the opt-in prints nothing" \
    || fail "status_line_command.sh without the opt-in (rc=$rc out=$out)"
rm -rf "$STATUS_DIR"

opt_in

# ------------------------------------------------------- the scope rule ---
# shellcheck source=../_status_line_scope.sh
source "$WSC/.agent/scripts/_status_line_scope.sh"
for d in "$WSC" "$WSC/.agent" "$WTD/issue-demo-1" "$PROOT" "$PROOT/src"; do
    status_line_in_scope "$WSC" "$d" \
        && pass "in scope: ${d#"$SANDBOX"/}" || fail "not in scope, but should be: $d"
done
for d in "$OUTSIDE" "$SANDBOX" "$SANDBOX/no-such-dir"; do
    status_line_in_scope "$WSC" "$d" \
        && fail "in scope, but should not be: $d" || pass "not in scope: ${d#"$SANDBOX"/}"
done
# A registry that does not parse is "not in scope" for a folder outside the
# workspace (any error is false); the workspace itself needs no registry.
cp "$WSC/.agent/projects.local" "$SANDBOX/reg.saved"
echo 'bad!name single_project /x' > "$WSC/.agent/projects.local"
( source "$WSC/.agent/scripts/_status_line_scope.sh"; status_line_in_scope "$WSC" "$PROOT" ) 2>/dev/null \
    && fail "a broken registry put a root in scope" || pass "a registry that does not parse: a root is not in scope"
( source "$WSC/.agent/scripts/_status_line_scope.sh"; status_line_in_scope "$WSC" "$WSC" ) 2>/dev/null \
    && pass "...and the workspace checkout still is" || fail "a broken registry took the workspace out of scope"
mv "$SANDBOX/reg.saved" "$WSC/.agent/projects.local"

# ------------------------------------------------------ agent_status.sh ---
out="$(as "$OUTSIDE" s1 "the work" "WORKING: on it" 2>"$SANDBOX/err")"; rc=$?
err="$(cat "$SANDBOX/err")"
[[ "$rc" -eq 1 && -z "$out" && ! -e "$STATUS_DIR" && "$err" == *"cd to the folder the session started in"* ]] \
    && pass "outside the scope, the session's folder not recorded: writes nothing, exit 1, says to cd back" \
    || fail "outside the scope, nothing recorded (rc=$rc out=$out err=$err)"

out="$(as "$WSC" s1 "why the nightly build fails" "WORKING: reading the logs" 2>&1)"; rc=$?
[[ "$rc" -eq 0 && -z "$out" && "$(cat "$STATUS_DIR/s1")" == $'why the nightly build fails\nWORKING: reading the logs' ]] \
    && pass "in the workspace checkout: writes the two lines for the session" \
    || fail "write in the workspace checkout (rc=$rc out=$out file=$(cat "$STATUS_DIR/s1" 2>/dev/null))"

as "$PROOT/src" s2 "a registered root's work" "DONE: merged" >/dev/null 2>&1
[[ "$(sed -n 2p "$STATUS_DIR/s2" 2>/dev/null)" == "DONE: merged" && "$(sed -n 1p "$STATUS_DIR/s1")" == "why the nightly build fails" ]] \
    && pass "under a registered root: writes too, one file per session, the other session's left alone" \
    || fail "write under a registered root (s2: $(cat "$STATUS_DIR/s2" 2>/dev/null))"
as "$WTD/issue-demo-1" s3 "a worktree's work" "BLOCKED: need the key" >/dev/null 2>&1
[[ -f "$STATUS_DIR/s3" ]] && pass "in a root's worktrees= folder: writes" || fail "no write in a root's worktrees= folder"

for bad in "working: lower case" "WAITING: half a prefix" "input" ""; do
    before="$(cat "$STATUS_DIR/s1")"
    out="$(as "$WSC" s1 "the work" "$bad" 2>&1)"; rc=$?
    [[ "$rc" -eq 2 && "$(cat "$STATUS_DIR/s1")" == "$before" && "$out" == *"must start with"* ]] \
        && pass "refuses a state line '$bad' (exit 2, nothing written)" \
        || fail "state '$bad' (rc=$rc out=$out)"
done
for good in "WAITING ON YOU: review the code" "BLOCKED: the token" "WORKING: x" "DONE: y"; do
    as "$WSC" s4 "w" "$good" >/dev/null 2>&1 && [[ "$(sed -n 2p "$STATUS_DIR/s4")" == "$good" ]] \
        && pass "accepts the prefix of '$good'" || fail "refused '$good'"
done
out="$(as "$WSC" s1 "   " "WORKING: x" 2>&1)"; rc=$?
[[ "$rc" -eq 2 && "$out" == *"work line is empty"* ]] && pass "refuses an empty work line" || fail "empty work line (rc=$rc out=$out)"

long="$(printf 'w%.0s' $(seq 1 150))"
as "$WSC" s5 "$long" "WORKING: $long" >/dev/null 2>&1
l1="$(sed -n 1p "$STATUS_DIR/s5")"; l2="$(sed -n 2p "$STATUS_DIR/s5")"
[[ "${#l1}" -eq 100 && "${#l2}" -eq 100 && "$l2" == "WORKING: "* ]] \
    && pass "each line is cut to 100 characters" || fail "cut (${#l1}, ${#l2})"
as "$WSC" s6 $'two\nlines' $'WORKING: a\tb' >/dev/null 2>&1
[[ "$(wc -l < "$STATUS_DIR/s6")" -eq 2 && "$(sed -n 1p "$STATUS_DIR/s6")" == "two lines" && "$(sed -n 2p "$STATUS_DIR/s6")" == "WORKING: a b" ]] \
    && pass "a newline or tab inside a line becomes a space: the file stays two lines" \
    || fail "control characters not replaced ($(cat -A "$STATUS_DIR/s6"))"

out="$(as "$WSC" "" "w" "WORKING: x" 2>&1)"; rc=$?
[[ "$rc" -eq 2 && "$out" == *"no session id"* && ! -e "$STATUS_DIR/unknown" ]] \
    && pass "no session id: refuses (exit 2), no file named unknown" || fail "no session id (rc=$rc out=$out)"
out="$(cd "$WSC" && env -u CLAUDE_CODE_SESSION_ID HOME="$FAKE_HOME" CLAUDE_SESSION_ID=s7 bash "$AS" w "DONE: d" 2>&1)"; rc=$?
[[ "$rc" -eq 0 && -f "$STATUS_DIR/s7" ]] && pass "CLAUDE_SESSION_ID is the fallback session id" || fail "fallback id (rc=$rc out=$out)"
out="$(as "$WSC" "../escape" "w" "WORKING: x" 2>&1)"; rc=$?
[[ "$rc" -eq 2 && ! -e "$FAKE_HOME/.claude/escape" ]] && pass "a session id that is not a plain file name is refused" || fail "id ../escape (rc=$rc)"

out="$(as "$WSC" s1 --show 2>&1)"
[[ "$out" == $'why the nightly build fails\nWORKING: reading the logs' ]] && pass "--show prints the session's two lines" || fail "--show ($out)"
as "$WSC" s1 --clear >/dev/null 2>&1
[[ ! -e "$STATUS_DIR/s1" ]] && pass "--clear removes the session's file" || fail "--clear left the file"
out="$(as "$WSC" s1 --show 2>&1)"
[[ "$out" == *"no status line set"* ]] && pass "--show with nothing set says so" || fail "--show after clear ($out)"
out="$(as "$WSC" s1 --show extra 2>&1)"; rc=$?
[[ "$rc" -eq 2 && "$out" == *usage* ]] && pass "a stray argument is a usage error" || fail "stray argument (rc=$rc)"

# Prune: a session untouched for 8 days goes on the next write; one from
# yesterday stays.
printf 'old\nDONE: x\n' > "$STATUS_DIR/old-session"
printf 'recent\nDONE: x\n' > "$STATUS_DIR/recent-session"
touch -d '8 days ago' "$STATUS_DIR/old-session"
touch -d '1 day ago' "$STATUS_DIR/recent-session"
as "$WSC" s8 "w" "WORKING: x" >/dev/null 2>&1
[[ ! -e "$STATUS_DIR/old-session" && -e "$STATUS_DIR/recent-session" ]] \
    && pass "a write prunes files older than 7 days and keeps newer ones" \
    || fail "prune (old: $([[ -e "$STATUS_DIR/old-session" ]] && echo kept || echo gone), recent: $([[ -e "$STATUS_DIR/recent-session" ]] && echo kept || echo gone))"
# The writing session's own folder record is written once and never
# refreshed, so a session older than 7 days must keep it; another
# session's old record goes.
printf '%s' "$WSC" > "$STATUS_DIR/.s8.dir"
printf '%s' "$WSC" > "$STATUS_DIR/.gone-session.dir"
touch -d '8 days ago' "$STATUS_DIR/.s8.dir" "$STATUS_DIR/.gone-session.dir"
as "$WSC" s8 "w" "WORKING: x" >/dev/null 2>&1
[[ -e "$STATUS_DIR/.s8.dir" && ! -e "$STATUS_DIR/.gone-session.dir" ]] \
    && pass "the prune keeps the writing session's own folder record however old, and removes another's" \
    || fail "prune of folder records (own: $([[ -e "$STATUS_DIR/.s8.dir" ]] && echo kept || echo gone), other: $([[ -e "$STATUS_DIR/.gone-session.dir" ]] && echo kept || echo gone))"
# Each write refreshes the writing session's own record, so a session that
# is still writing keeps it when another session's write prunes.
[[ -n "$(find "$STATUS_DIR/.s8.dir" -mmin -60 2>/dev/null)" ]] \
    && pass "a write refreshes the session's own folder record" \
    || fail "the session's own folder record was not refreshed by its write"
touch -d '8 days ago' "$STATUS_DIR/.s8.dir"
as "$WSC" s8 "w" "WORKING: x" >/dev/null 2>&1
as "$WSC" s9 "w" "WORKING: x" >/dev/null 2>&1
[[ -e "$STATUS_DIR/.s8.dir" ]] \
    && pass "another session's write keeps a record its session refreshed by writing" \
    || fail "another session's write pruned a record its session had just written through"
rm -f "$STATUS_DIR/.s8.dir" "$STATUS_DIR/s9"

# The scope agent_status.sh uses is the one the line is drawn by: the
# session's folder, as the draw script records it on its first draw in
# scope; the shell's own folder only while nothing is recorded.
rm -rf "$STATUS_DIR"
out="$(draw status_line_lines.sh "$(payload r1 "$PROOT" "$PROOT/src")")"
[[ -z "$out" && "$(cat "$STATUS_DIR/.r1.dir" 2>/dev/null)" == "$PROOT" ]] \
    && pass "the first draw in scope records the session's folder (project_dir), with no file to draw yet" \
    || fail "no record of the session's folder ($(cat "$STATUS_DIR/.r1.dir" 2>/dev/null))"
out="$(as "$OUTSIDE" r1 "the work" "WORKING: moved out" 2>&1)"; rc=$?
[[ "$rc" -eq 0 && -z "$out" && "$(sed -n 2p "$STATUS_DIR/r1" 2>/dev/null)" == "WORKING: moved out" ]] \
    && pass "the shell moved outside, the session's folder in scope: writes, exit 0" \
    || fail "write from outside with a recorded root (rc=$rc out=$out)"
out="$(draw status_line_lines.sh "$(payload r1 "$PROOT" "$OUTSIDE")")"
[[ "$out" == *"WORKING: moved out"* ]] && pass "...and the line drawn for that session shows it" || fail "the line written from outside is not drawn ($out)"
out="$(as "$OUTSIDE" r1 --show 2>&1)"; rc=$?
[[ "$rc" -eq 0 && "$out" == *"WORKING: moved out"* ]] && pass "--show from outside, with the session's folder recorded" || fail "--show from outside (rc=$rc out=$out)"
touch -d '1 hour ago' "$STATUS_DIR/.r1.dir"
rec_mtime="$(stat -c %Y "$STATUS_DIR/.r1.dir")"
draw status_line_lines.sh "$(payload r1 "$PROOT")" >/dev/null
[[ "$(stat -c %Y "$STATUS_DIR/.r1.dir")" == "$rec_mtime" ]] \
    && pass "a redraw with the same folder leaves the record alone (no write per redraw)" || fail "the record was rewritten on a redraw"
# Recorded in scope, then the root left the registry: the line is no longer
# drawn there, so nothing is written and nothing goes stale (exit 0, a note).
printf '%s' "$OUTSIDE" > "$STATUS_DIR/.r2.dir"
out="$(as "$PROOT" r2 "the work" "WORKING: x" 2>&1)"; rc=$?
[[ "$rc" -eq 0 && ! -e "$STATUS_DIR/r2" && "$out" == *"no status line is drawn for it"* ]] \
    && pass "the recorded folder is outside the scope: writes nothing even from a root, exit 0, says why" \
    || fail "recorded folder outside (rc=$rc out=$out)"
# The draw never records a folder outside the scope.
draw status_line_lines.sh "$(payload r3 "$OUTSIDE")" >/dev/null
[[ ! -e "$STATUS_DIR/.r3.dir" ]] && pass "a draw outside the scope records nothing" || fail "a draw outside the scope wrote a record"
rm -rf "$STATUS_DIR"; mkdir -p "$STATUS_DIR"

# ------------------------------------------------- status_line_lines.sh ---
for case in "WAITING ON YOU: answer|${ESC}[31m" "BLOCKED: key|${ESC}[31m" "WORKING: x|${ESC}[36m" "DONE: y|${ESC}[32m"; do
    st="${case%%|*}"; col="${case#*|}"
    printf 'the work\n%s\n' "$st" > "$STATUS_DIR/c1"
    out="$(draw status_line_lines.sh "$(payload c1 "$WSC")")"
    [[ "$out" == "${ESC}[97mthe work${ESC}[0m"$'\n'"${col}${st}${ESC}[0m" ]] \
        && pass "draws '${st%%:*}:' in its colour, the work line bright white" \
        || fail "colour for '$st' ($(cat -v <<< "$out"))"
done
printf 'the work\nsomething else\n' > "$STATUS_DIR/c1"
out="$(draw status_line_lines.sh "$(payload c1 "$WSC")")"
[[ "$(sed -n 2p <<< "$out")" == "something else" ]] && pass "a state with another prefix is printed uncoloured" || fail "uncoloured state ($(cat -v <<< "$out"))"
printf 'the work\x1b]0;title\x07\nWORKING: x\n' > "$STATUS_DIR/c1"
out="$(draw status_line_lines.sh "$(payload c1 "$WSC")")"
[[ "$(sed -n 1p <<< "$out")" == "${ESC}[97mthe work]0;title${ESC}[0m" ]] \
    && pass "control characters in the file are dropped before drawing" || fail "control characters drawn ($(cat -v <<< "$out"))"

out="$(draw status_line_lines.sh "$(payload no-such-session "$WSC")")"; rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] && pass "no file for the session: prints nothing" || fail "absent file (rc=$rc out=$out)"
for garbage in 'not json' '' '[]' '{"session_id": "c1"}' '{"session_id": "../x", "cwd": "/"}'; do
    out="$(draw status_line_lines.sh "$garbage" 2>&1)"; rc=$?
    [[ "$rc" -eq 0 && -z "$out" ]] && pass "input '${garbage:0:30}': prints nothing, exit 0" || fail "input '$garbage' (rc=$rc out=$out)"
done
printf 'the work\nWORKING: x\n' > "$STATUS_DIR/c1"
out="$(draw status_line_lines.sh "$(payload c1 "$PROOT")")"
[[ "$out" == *"the work"* ]] && pass "draws under a registered root" || fail "no lines under a registered root"
out="$(draw status_line_lines.sh "$(payload c1 "$OUTSIDE")")"; rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] && pass "outside the scope: prints nothing, even with the session's file there" || fail "outside scope drew ($out)"
# The folder the session started in decides, before the current folder.
out="$(draw status_line_lines.sh "$(payload c1 "$PROOT" "$OUTSIDE")")"
[[ "$out" == *"the work"* ]] && pass "started in a root, now in a folder outside: still drawn (project_dir first)" || fail "project_dir not preferred"
out="$(draw status_line_lines.sh "$(payload c1 "$OUTSIDE" "$PROOT")")"
[[ -z "$out" ]] && pass "started outside, now in a root: not drawn" || fail "current_dir won over project_dir ($out)"
out="$(draw status_line_lines.sh "$(jq -cn --arg c "$WSC" '{session_id: "c1", cwd: $c}')")"
[[ "$out" == *"the work"* ]] && pass "with no workspace object, .cwd decides" || fail ".cwd fallback"
# Fields are read as they are: an empty string falls back as a missing
# value does, and a backslash in a folder name stays one.
out="$(draw status_line_lines.sh "$(jq -cn --arg c "$WSC" '{session_id: "c1", cwd: $c, workspace: {project_dir: "", current_dir: $c}}')")"
[[ "$out" == *"the work"* ]] && pass "an empty project_dir falls back to current_dir" || fail "empty project_dir did not fall back ($out)"
out="$(draw status_line_lines.sh "$(jq -cn --arg c "$WSC" '{session_id: "", cwd: $c}')")"; rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] && pass "an empty session_id: prints nothing (the folder is not read as the id)" || fail "empty session_id (out=$out)"
BS_DIR="$WSC/back\\slash"
mkdir -p "$BS_DIR"
printf 'the work\nWORKING: x\n' > "$STATUS_DIR/c2"
out="$(draw status_line_lines.sh "$(payload c2 "$BS_DIR")")"
[[ "$out" == *"the work"* && "$(cat "$STATUS_DIR/.c2.dir")" == "$BS_DIR" ]] \
    && pass "a folder with a backslash: in scope, drawn, recorded with one backslash" \
    || fail "backslash folder (out=$out record=$(cat "$STATUS_DIR/.c2.dir" 2>/dev/null))"
# A file that passes the -f/-r tests but cannot be opened (one pruned or
# cleared between the test and the read looks the same to the open): the
# draw prints no shell error into the user's status line. /proc/1/maps is
# such a file for a user that is not root (mode 0444, open checked against
# ptrace); where it opens, the case is skipped.
if [[ -f /proc/1/maps && -r /proc/1/maps ]] && ! cat /proc/1/maps >/dev/null 2>&1; then
    printf 'the work\nWORKING: x\n' > "$STATUS_DIR/c3"
    ln -sfn /proc/1/maps "$STATUS_DIR/.c3.dir"
    err="$(draw status_line_lines.sh "$(payload c3 "$WSC")" 2>&1 >/dev/null)"; rc=$?
    [[ "$rc" -eq 0 && -z "$err" ]] \
        && pass "a session record that cannot be opened: no error printed" \
        || fail "unopenable record (rc=$rc stderr=$err)"
    ln -sfn /proc/1/maps "$STATUS_DIR/c3"
    out="$(draw status_line_lines.sh "$(payload c3 "$WSC")" 2>&1)"; rc=$?
    [[ "$rc" -eq 0 && -z "$out" ]] \
        && pass "a session file that cannot be opened: prints nothing, no error" \
        || fail "unopenable session file (rc=$rc out=$out)"
    rm -f "$STATUS_DIR/c3" "$STATUS_DIR/.c3.dir"
    # agent_status.sh reads the same record: no shell error either.
    ln -sfn /proc/1/maps "$STATUS_DIR/.c4.dir"
    err="$(as "$WSC" c4 "w" "WORKING: x" 2>&1 >/dev/null)"; rc=$?
    [[ "$rc" -eq 0 && -z "$err" && -f "$STATUS_DIR/c4" ]] \
        && pass "agent_status.sh with a folder record that cannot be opened: no error, written by the shell's folder" \
        || fail "agent_status.sh, unopenable record (rc=$rc stderr=$err)"
    rm -f "$STATUS_DIR/c4" "$STATUS_DIR/.c4.dir"
else
    echo "  SKIP: no file here passes -r but fails to open (/proc/1/maps opens: root?); the unopenable-file cases did not run"
fi

# ----------------------------------------------- status_line_command.sh ---
out="$(draw status_line_command.sh "$(payload c1 "$PROOT" "$PROOT/src")")"
[[ "$(sed -n 1p <<< "$out")" == "src  Test Model" && "$(sed -n 2p <<< "$out")" == *"the work"* && "$(wc -l <<< "$out")" -eq 3 ]] \
    && pass "the minimal status line: folder name and model, then the two lines" \
    || fail "status_line_command.sh ($(cat -v <<< "$out"))"
out="$(draw status_line_command.sh "$(payload c1 "$OUTSIDE")")"; rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] && pass "status_line_command.sh outside the scope prints nothing" || fail "command outside scope ($out)"
out="$(draw status_line_command.sh "$(jq -cn --arg p "$PROOT" '{session_id: "c1", cwd: "", workspace: {project_dir: $p, current_dir: ""}, model: {display_name: "Test Model"}}')")"
[[ "$(sed -n 1p <<< "$out")" == "demo  Test Model" ]] \
    && pass "status_line_command.sh: an empty current folder keeps its place (the model is not read as the folder)" \
    || fail "status_line_command.sh with empty fields ($(cat -v <<< "$out"))"
out="$(draw status_line_command.sh "$(payload c1 "$PROOT" "$BS_DIR")")"
[[ "$(sed -n 1p <<< "$out")" == 'back\slash  Test Model' ]] \
    && pass "status_line_command.sh: a backslash in the folder name is printed once" \
    || fail "status_line_command.sh backslash ($(sed -n 1p <<< "$out"))"
out="$(draw status_line_command.sh 'not json')"; rc=$?
[[ "$rc" -eq 0 && -z "$out" ]] && pass "status_line_command.sh on garbage prints nothing, exit 0" || fail "command on garbage (rc=$rc)"

# ------------------------------------------------ cost outside the scope ---
# Every redraw of every session on an opted-in machine runs the draw
# script, unregistered folders included: there it reads files only, makes
# no git call, writes nothing, and returns promptly.
: > "$GIT_LOG"
home_before="$(find "$FAKE_HOME" -printf '%p %s %T@\n' | sort)"
start=$(date +%s%N)
for s in status_line_lines.sh status_line_command.sh; do
    timeout 5 bash -c 'HOME="$1" PATH="$2" bash "$3" <<< "$4"' _ "$FAKE_HOME" "$SHIM:$PATH" "$WSC/.agent/scripts/$s" "$(payload c1 "$OUTSIDE")" >/dev/null
done
ms=$(( ($(date +%s%N) - start) / 1000000 ))
[[ ! -s "$GIT_LOG" ]] && pass "outside the scope: no git call" || fail "a draw script called git: $(cat "$GIT_LOG")"
[[ "$(find "$FAKE_HOME" -printf '%p %s %T@\n' | sort)" == "$home_before" ]] \
    && pass "outside the scope: nothing written under HOME" || fail "a draw script wrote under HOME"
[[ "$ms" -lt 5000 ]] && pass "outside the scope: both draw scripts return within 5 s (took ${ms} ms)" || fail "draw scripts took ${ms} ms"
: > "$GIT_LOG"
as "$WSC" s9 "w" "WORKING: x" >/dev/null 2>&1
as "$OUTSIDE" s9 "w" "WORKING: x" >/dev/null 2>&1
[[ ! -s "$GIT_LOG" ]] && pass "agent_status.sh makes no git call" || fail "agent_status.sh called git: $(cat "$GIT_LOG")"

echo ""
echo "test_status_line: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
