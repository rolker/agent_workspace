#!/usr/bin/env bash
# .agent/scripts/status_line_command.sh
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
SCRIPTS="$(cd "$(dirname "$_SELF")" 2>/dev/null && pwd)" || exit 0
WS_ROOT="$(cd "$SCRIPTS/../.." 2>/dev/null && pwd)" || exit 0

# shellcheck source=_status_line_scope.sh
source "$SCRIPTS/_status_line_scope.sh" 2>/dev/null || exit 0
[[ -f "$STATUS_LINE_OPT_IN_FILE" ]] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

INPUT="$(cat 2>/dev/null)" || exit 0
[[ -n "$INPUT" ]] || exit 0
FIELDS="$(jq -r '[(.workspace.project_dir // .workspace.current_dir // .cwd // "" | tostring),
                  (.workspace.current_dir // .cwd // "" | tostring),
                  (.model.display_name // .model.id // "" | tostring)]
                 | @tsv' <<< "$INPUT" 2>/dev/null)" || exit 0
IFS=$'\t' read -r SCOPE_DIR CUR_DIR MODEL <<< "$FIELDS"
[[ -n "${SCOPE_DIR:-}" ]] || exit 0
status_line_in_scope "$WS_ROOT" "$SCOPE_DIR" || exit 0

NAME="$(basename "${CUR_DIR:-$SCOPE_DIR}")"
LINE="${NAME//[[:cntrl:]]/}"
MODEL="${MODEL:-}"
[[ -n "$MODEL" ]] && LINE="$LINE  ${MODEL//[[:cntrl:]]/}"
printf '%s\n' "$LINE"
printf '%s' "$INPUT" | bash "$SCRIPTS/status_line_lines.sh" 2>/dev/null || true
exit 0
