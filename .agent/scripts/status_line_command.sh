#!/usr/bin/env bash
# .agent/scripts/status_line_command.sh
# Summary: The minimal Claude Code status line the installer sets when the user has none: folder, model, and the two status lines
#
# A minimal Claude Code status line (issue 649), for a user who has none:
# one line with the session's folder name and model, then this terminal's
# two status lines from status_line_lines.sh. user_tier_install.sh
# --status-line sets `statusLine` to this script only when settings.json
# has no `statusLine` of its own; a user with their own script calls
# status_line_lines.sh from it instead (see that script's header).
#
# Input: Claude Code's status line JSON on stdin (`.workspace.project_dir`,
# else `.workspace.current_dir`, else `.cwd`, for the scope; the current
# folder's name and `.model.display_name` for the first line).
#
# Prints nothing, exit 0, without the opt-in file, without jq, on input
# that is not JSON, and outside the workspace checkout and every registered
# root (ADR-0016 decision 6). Cheapest checks first, as in
# status_line_lines.sh, whose cost note applies: it runs on every redraw
# of every session on an opted-in machine. Never exits non-zero.

set -u

_SELF="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")"
SCRIPTS="$(CDPATH='' cd -- "$(dirname -- "$_SELF")" 2>/dev/null && pwd)" || exit 0
WS_ROOT="$(CDPATH='' cd -- "$SCRIPTS/../.." 2>/dev/null && pwd)" || exit 0

# shellcheck source=_status_line_scope.sh
source "$SCRIPTS/_status_line_scope.sh" 2>/dev/null || exit 0
[[ -f "$STATUS_LINE_OPT_IN_FILE" ]] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

INPUT="$(cat 2>/dev/null)" || exit 0
[[ -n "$INPUT" ]] || exit 0
# Each value NUL-ended and read back as it is (as in status_line_lines.sh):
# an empty value keeps its place, a backslash stays one, and "" falls back
# as a missing value does.
mapfile -d '' -t F < <(jq -j '
    def field(f): [f | select(. != null) | tostring | gsub("\u0000"; "")]
                  | map(select(. != "")) | (.[0] // "");
    field(.workspace.project_dir, .workspace.current_dir, .cwd), "\u0000",
    field(.workspace.current_dir, .cwd), "\u0000",
    field(.model.display_name, .model.id), "\u0000"' <<< "$INPUT" 2>/dev/null)
SCOPE_DIR="${F[0]:-}"
CUR_DIR="${F[1]:-}"
MODEL="${F[2]:-}"
[[ -n "$SCOPE_DIR" ]] || exit 0
status_line_in_scope "$WS_ROOT" "$SCOPE_DIR" || exit 0

NAME="$(basename -- "${CUR_DIR:-$SCOPE_DIR}")"
LINE="${NAME//[[:cntrl:]]/}"
[[ -n "$MODEL" ]] && LINE="$LINE  ${MODEL//[[:cntrl:]]/}"
printf '%s\n' "$LINE"
printf '%s' "$INPUT" | bash "$SCRIPTS/status_line_lines.sh" 2>/dev/null || true
exit 0
