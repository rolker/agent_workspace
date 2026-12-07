#!/usr/bin/env bash
# .agent/scripts/status_line_lines.sh
# Summary: Draw this terminal's two status lines from Claude Code's status line JSON on stdin, a colour per state
#
# Draw this terminal's two status lines (issue 649), the ones
# agent_status.sh writes, with a colour per state. Part of the optional
# status line of the user tier (user_tier_install.sh --status-line).
#
# Input: Claude Code's status line JSON on stdin. Read: `.session_id`, and
# the directory that decides the scope: `.workspace.project_dir` (the folder
# the session started in), else `.workspace.current_dir`, else `.cwd`.
# Output: the two lines from ~/.claude/agent-status/<session id>, or
# nothing.
#
# A user with a status line script of their own adds the two lines by
# piping the same JSON through this script:
#
#     input="$(cat)"
#     ... their own line(s) ...
#     printf '%s' "$input" | <workspace checkout>/.agent/scripts/status_line_lines.sh
#
# Colours: a state starting WAITING ON YOU: or BLOCKED: red, WORKING:
# cyan, DONE: green, any other state uncoloured; the work line bright
# white. Control characters in the file are dropped.
#
# Prints nothing, exit 0, when: the opt-in file is absent; jq is missing;
# the input is not JSON or names no session; the directory is outside the
# workspace checkout and every registered root (ADR-0016 decision 6); the
# session has no file.
#
# In scope it also records the directory for the session, in
# ~/.claude/agent-status/.<session id>.dir, so agent_status.sh decides the
# scope by the same folder the line is drawn by (a Bash call is given no
# variable naming it). It writes that record only when it is missing or
# names another folder: once per session, normally.
#
# The checks run cheapest first: two file tests, one jq call, the record
# compared, then the scope test, which may read the registry (a file read;
# no git call). It runs on every redraw of every session on an opted-in
# machine; outside the scope that is all it costs, and it writes nothing
# there. It never exits non-zero: a status line that fails must never be
# worse than none.

set -u

_SELF="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")"
WS_ROOT="$(CDPATH='' cd -- "$(dirname -- "$_SELF")/../.." 2>/dev/null && pwd)" || exit 0

# shellcheck source=_status_line_scope.sh
source "$WS_ROOT/.agent/scripts/_status_line_scope.sh" 2>/dev/null || exit 0
[[ -f "$STATUS_LINE_OPT_IN_FILE" ]] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

INPUT="$(cat 2>/dev/null)" || exit 0
[[ -n "$INPUT" ]] || exit 0
# Each value NUL-ended and read back as it is: an empty value keeps its
# place, a backslash stays one, and an empty string falls back to the next
# folder as a missing one does. field() is the first of its alternatives
# that is neither null nor "".
mapfile -d '' -t F < <(jq -j '
    def field(f): [f | select(. != null) | tostring | gsub("\u0000"; "")]
                  | map(select(. != "")) | (.[0] // "");
    field(.session_id), "\u0000",
    field(.workspace.project_dir, .workspace.current_dir, .cwd), "\u0000"' <<< "$INPUT" 2>/dev/null)
SID="${F[0]:-}"
DIR="${F[1]:-}"
[[ -n "$SID" && -n "$DIR" ]] || exit 0
[[ "$SID" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || exit 0

STATUS_DIR="$HOME/.claude/agent-status"
FILE="$STATUS_DIR/$SID"
RECORD="$STATUS_DIR/.$SID.dir"
RECORDED=""
[[ -f "$RECORD" && -r "$RECORD" ]] && IFS= read -r -d '' RECORDED 2>/dev/null < "$RECORD"
if [[ "$RECORDED" == "$DIR" ]]; then
    # Recorded in scope before; a file to draw is checked against the scope
    # again (a root may have been unregistered since).
    [[ -f "$FILE" && -r "$FILE" ]] || exit 0
    status_line_in_scope "$WS_ROOT" "$DIR" || exit 0
else
    status_line_in_scope "$WS_ROOT" "$DIR" || exit 0
    if mkdir -p "$STATUS_DIR" 2>/dev/null \
       && tmp="$(mktemp "$STATUS_DIR/.$SID.dir.XXXXXX" 2>/dev/null)"; then
        { printf '%s' "$DIR" > "$tmp" && mv -f "$tmp" "$RECORD"; } 2>/dev/null || rm -f "$tmp" 2>/dev/null
    fi
    [[ -f "$FILE" && -r "$FILE" ]] || exit 0
fi

# stderr is redirected before the input: a file gone between the test and
# the open (pruned, or cleared) must print no error into the status line.
{ IFS= read -r WORK || true; IFS= read -r STATE || true; } 2>/dev/null < "$FILE"
WORK="${WORK:-}"
STATE="${STATE:-}"
WORK="${WORK//[[:cntrl:]]/}"
STATE="${STATE//[[:cntrl:]]/}"
[[ -n "$WORK$STATE" ]] || exit 0

ESC=$'\033'
RESET="${ESC}[0m"
WHITE="${ESC}[97m"
case "$STATE" in
    "WAITING ON YOU:"*|"BLOCKED:"*) SCOLOR="${ESC}[31m" ;;
    "WORKING:"*)                    SCOLOR="${ESC}[36m" ;;
    "DONE:"*)                       SCOLOR="${ESC}[32m" ;;
    *)                              SCOLOR="" ;;
esac

[[ -n "$WORK" ]] && printf '%s%s%s\n' "$WHITE" "$WORK" "$RESET"
if [[ -n "$STATE" ]]; then
    if [[ -n "$SCOLOR" ]]; then
        printf '%s%s%s\n' "$SCOLOR" "$STATE" "$RESET"
    else
        printf '%s\n' "$STATE"
    fi
fi
exit 0
