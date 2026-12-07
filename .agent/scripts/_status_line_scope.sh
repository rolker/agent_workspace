#!/bin/bash
# .agent/scripts/_status_line_scope.sh
# Summary: The optional status line's one scope rule (status_line_in_scope) and its opt-in file
# Sourced: yes
#
# The one scope rule of the optional status line (issue 649): where the
# SessionStart hook prints the status line instructions, where
# agent_status.sh writes a session's two lines, and where the status line
# scripts draw them. Sourced; defines one function and the name of the
# opt-in file, and runs nothing.
#
# user-tier: inert
#
# The rule (ADR-0016 decision 6: the user tier does nothing outside the
# workspace checkout and the registered roots): a directory is in scope when
# it is the workspace checkout or under it, or when a registered root owns
# it, a root's worktrees= directory included (registry_resolve_session_dir,
# the resolution the SessionStart hook uses). The workspace checkout is not
# a registered root, so the registry alone would miss it.
#
# Cheapest first: the workspace prefix is a string compare; only when it
# fails is the registry read (a file read, no git call, no write). Any error
# -- a directory that does not exist, a registry that does not parse, a
# helper that cannot be sourced -- is "not in scope".
#
# Used by the SessionStart hook, agent_status.sh, status_line_lines.sh,
# status_line_command.sh and user_tier_install.sh.

# The opt-in, and its record (user_tier_install.sh --status-line writes it):
# flat key=value lines. Without this file every status line piece does
# nothing.
STATUS_LINE_OPT_IN_FILE="${HOME}/.claude/agent-workspace-status-line"

# status_line_in_scope <ws_root> <dir>: exit 0 when <dir> is in scope.
status_line_in_scope() {
    local ws="$1" dir="$2" abs wsabs
    [[ -n "$ws" && -n "$dir" ]] || return 1
    abs="$(CDPATH='' cd -- "$dir" 2>/dev/null && pwd -P)" || return 1
    wsabs="$(CDPATH='' cd -- "$ws" 2>/dev/null && pwd -P)" || return 1
    if [[ "$abs" == "$wsabs" || "$abs" == "$wsabs/"* ]]; then
        return 0
    fi
    if ! declare -F registry_resolve_session_dir >/dev/null 2>&1; then
        # shellcheck source=_project_registry.sh
        source "$ws/.agent/scripts/_project_registry.sh" 2>/dev/null || return 1
    fi
    registry_resolve_session_dir "$ws" "$abs" >/dev/null 2>&1
}

# status_line_opt_in_value <key>: print the value of <key> from the opt-in
# file (the last line that sets it); nothing, exit 1, when the file or the
# key is missing.
status_line_opt_in_value() {
    local key="$1" line val="" found=1
    [[ -f "$STATUS_LINE_OPT_IN_FILE" && -r "$STATUS_LINE_OPT_IN_FILE" ]] || return 1
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        if [[ "$line" == "$key="* ]]; then
            val="${line#"$key="}"
            found=0
        fi
    done < "$STATUS_LINE_OPT_IN_FILE"
    [[ "$found" -eq 0 ]] || return 1
    printf '%s\n' "$val"
}
