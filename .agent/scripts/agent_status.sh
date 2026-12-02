#!/usr/bin/env bash
# .agent/scripts/agent_status.sh
# Set, show or clear this terminal's two status lines (issue 649): line 1
# the work in plain words, line 2 the state. Part of the optional status
# line of the user tier (user_tier_install.sh --status-line); the
# SessionStart hook tells the session when to call it, and
# status_line_lines.sh draws what it writes.
#
# Usage:
#   agent_status.sh "<the work, in plain words>" "<the state>"
#   agent_status.sh --show     print this session's two lines
#   agent_status.sh --clear    remove this session's lines
#
# The state line must start with one of these prefixes (anything else is
# refused, exit 2, nothing written):
#   WAITING ON YOU:   BLOCKED:   WORKING:   DONE:
#
# Where it writes: ~/.claude/agent-status/<session id>, two lines, each cut
# to 100 characters (a newline or other control character inside a line
# becomes a space). The session id is CLAUDE_CODE_SESSION_ID, else
# CLAUDE_SESSION_ID; with neither, or one that is not a plain file name,
# it refuses (exit 2) rather than write a file every session would share.
# Files there older than 7 days are pruned on each write. --uninstall and
# --no-status-line leave the folder: the files are a few bytes each and
# prune themselves.
#
# Inert unless opted in, and only in scope (ADR-0016 decision 6):
#   - without the opt-in file (~/.claude/agent-workspace-status-line) it
#     does nothing and exits 0, whatever it is given;
#   - outside the workspace checkout and the registered roots it writes
#     nothing, says so on stderr, and exits 0 (the status line is not drawn
#     there either). The scope is this process's working directory.
#
# Exit codes: 0 done (or nothing to do); 2 refused (usage, prefix, session
# id); 1 a write that failed.

set -u

_SELF="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")"
WS_ROOT="$(cd "$(dirname "$_SELF")/../.." 2>/dev/null && pwd)" || exit 0

usage() {
    echo "usage: agent_status.sh \"<the work, in plain words>\" \"<WAITING ON YOU:|BLOCKED:|WORKING:|DONE: ...>\" | --show | --clear" >&2
}

case "${1:-}" in
    -h|--help)
        sed -n '2,/^set -u/p' "${BASH_SOURCE[0]}" | sed '$d'
        exit 0 ;;
esac

# shellcheck source=_status_line_scope.sh
source "$WS_ROOT/.agent/scripts/_status_line_scope.sh" 2>/dev/null || exit 0

# Not opted in: nothing to do, silently.
[[ -f "$STATUS_LINE_OPT_IN_FILE" ]] || exit 0

if ! status_line_in_scope "$WS_ROOT" "$PWD"; then
    echo "status line: not used outside the workspace checkout and registered roots ($PWD) -- nothing written" >&2
    exit 0
fi

MODE="set"
case "${1:-}" in
    --show)  MODE=show ;;
    --clear) MODE=clear ;;
esac
if [[ "$MODE" == set && $# -ne 2 ]] || [[ "$MODE" != set && $# -ne 1 ]]; then
    usage
    exit 2
fi

SID="${CLAUDE_CODE_SESSION_ID:-${CLAUDE_SESSION_ID:-}}"
if [[ -z "$SID" ]]; then
    echo "status line: no session id (CLAUDE_CODE_SESSION_ID or CLAUDE_SESSION_ID) -- run this from a Claude Code session; nothing written" >&2
    exit 2
fi
if ! [[ "$SID" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
    echo "status line: the session id is not a plain file name -- nothing written" >&2
    exit 2
fi

STATUS_DIR="$HOME/.claude/agent-status"
FILE="$STATUS_DIR/$SID"

case "$MODE" in
    show)
        if [[ -f "$FILE" ]]; then
            cat "$FILE"
        else
            echo "(no status line set for this session)"
        fi
        exit 0 ;;
    clear)
        rm -f "$FILE" || exit 1
        exit 0 ;;
esac

# One line, no control characters, at most 100 characters.
clean_line() {  # <text>
    local s="$1"
    s="${s//[[:cntrl:]]/ }"
    printf '%s' "${s:0:100}"
}

WORK="$(clean_line "$1")"
STATE="$(clean_line "$2")"
case "$STATE" in
    "WAITING ON YOU:"*|"BLOCKED:"*|"WORKING:"*|"DONE:"*) ;;
    *)
        echo "status line: the state must start with WAITING ON YOU:, BLOCKED:, WORKING: or DONE: (got: ${STATE:0:40}) -- nothing written" >&2
        exit 2 ;;
esac
if [[ -z "${WORK// /}" ]]; then
    echo "status line: the work line is empty -- say what the work is, in plain words; nothing written" >&2
    exit 2
fi

mkdir -p "$STATUS_DIR" || exit 1
tmp="$(mktemp "$STATUS_DIR/.$SID.XXXXXX")" || exit 1
printf '%s\n%s\n' "$WORK" "$STATE" > "$tmp" && mv "$tmp" "$FILE" || { rm -f "$tmp"; exit 1; }

# Prune sessions untouched for 7 days (files only, this folder only).
find "$STATUS_DIR" -maxdepth 1 -type f -mmin +$((7 * 24 * 60)) -delete 2>/dev/null || true
exit 0
