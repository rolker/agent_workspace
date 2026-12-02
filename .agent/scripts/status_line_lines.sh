#!/usr/bin/env bash
# .agent/scripts/status_line_lines.sh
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
# the input is not JSON or names no session; the session has no file; the
# directory is outside the workspace checkout and every registered root
# (ADR-0016 decision 6). The checks run cheapest first: two file tests,
# one jq call, then the scope test, which may read the registry (a file
# read; no git call, no write). It runs on every redraw of every session
# on an opted-in machine, so outside the scope that is all it costs. It
# never exits non-zero: a status line that fails must never be worse than
# none.

set -u

_SELF="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")"
WS_ROOT="$(cd "$(dirname "$_SELF")/../.." 2>/dev/null && pwd)" || exit 0

# shellcheck source=_status_line_scope.sh
source "$WS_ROOT/.agent/scripts/_status_line_scope.sh" 2>/dev/null || exit 0
[[ -f "$STATUS_LINE_OPT_IN_FILE" ]] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

INPUT="$(cat 2>/dev/null)" || exit 0
[[ -n "$INPUT" ]] || exit 0
FIELDS="$(jq -r '[(.session_id // "" | tostring),
                  (.workspace.project_dir // .workspace.current_dir // .cwd // "" | tostring)]
                 | @tsv' <<< "$INPUT" 2>/dev/null)" || exit 0
IFS=$'\t' read -r SID DIR <<< "$FIELDS"
[[ -n "${SID:-}" && -n "${DIR:-}" ]] || exit 0
[[ "$SID" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || exit 0

FILE="$HOME/.claude/agent-status/$SID"
[[ -f "$FILE" && -r "$FILE" ]] || exit 0
status_line_in_scope "$WS_ROOT" "$DIR" || exit 0

{ IFS= read -r WORK || true; IFS= read -r STATE || true; } < "$FILE" 2>/dev/null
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
