#!/bin/bash
# .claude/hooks/session_start_project_layer.sh
# SessionStart hook: inject the workspace layer and the project layer into a
# session started anywhere under a registered project root (#317, #265 PR 3).
#
# Today a session only sees the workspace's skills, hooks and instructions
# when it is started in the workspace checkout, because Claude Code loads
# them launch-dir first. This hook closes that gap for project sessions:
# user_tier_install.sh registers it at the user tier with an absolute path,
# so it runs for EVERY session on this machine, and it decides from the
# session's own cwd whether it has anything to say.
#
# Behaviour:
#   - cwd outside the workspace checkout and outside every registered root:
#     exit 0 with no output. Silence is the contract -- an unrelated repo's
#     session must look exactly as it does today.
#   - cwd under a registered root: print the header, how workspace skills
#     are named in this session, the workspace-root idiom, the workspace
#     layer (rendered from AGENTS.md by a pinned heading list) and the
#     project layer.
#   - cwd in the workspace checkout (not under a registered root): no
#     layer, the checkout's own instructions already load.
#   The one branch on top (issue 649): on a machine that opted in to the
#   status line (user_tier_install.sh --status-line, recorded in
#   ~/.claude/agent-workspace-status-line with text=on), the status line
#   block (.agent/status_line_instructions.md, the recorded agent_status.sh
#   path put in) follows the layer under a registered root, and is all that
#   is printed in the workspace checkout, while the status_line_command.sh
#   the record names (statusline_command=) is an executable file. Outside
#   both it is never printed.
#   Without the opt-in, or with any other text= (off, or held: the
#   installer's record while statusLine names a status_line_command.sh
#   that is not an executable file, so nothing draws the line), the output is what it was before the
#   branch existed, in all three places.
#
# This hook does not deliver the workspace SKILLS. They come from the
# agent-workspace Claude Code plugin, which user_tier_install.sh enables
# once, at user scope (ADR-0018), so it reaches every session on the
# machine, namespaced /agent-workspace:<skill> so a project's own
# same-named skill keeps its bare name. The skills' own text still names
# each other by bare slash command, so the header says which form to
# invoke -- that line is for the model, which never sees this comment.
# What is true where (live suite, claude 2.1.323, 2026-11-12):
#   - a registered root, or a git repository nested in one (a package
#     repository under src/): the plugin's names, /agent-workspace:<skill>,
#     unless the project sets the plugin to false in its own settings;
#   - an unregistered folder: the plugin's names too, but this hook is
#     silent there (no workspace root is registered for it);
#   - the workspace checkout's repository: the checkout's tracked
#     .claude/settings.json sets the plugin to false, so a session at the
#     checkout's root or in a worktree of it lists each shipped skill once,
#     bare (this hook prints no layer there: no registered root; on a
#     machine opted in to the status line, only its block). A session
#     started in a subdirectory of the checkout -- a plain subdirectory, or
#     a registered root inside its tree with no .git of its own, where this
#     hook does print -- lists each shipped skill under both names, bare
#     and /agent-workspace:<skill>; both run the same skill. The owner
#     accepted that doubling on 2026-11-12, and the note below says so.
#
# What this hook deliberately does NOT print: any `KEY=value` line meant for
# a script to parse. SessionStart stdout is context text for the model; it
# never reaches a Bash tool call's fresh shell as environment. Scripts that
# need to know which project they are in call registry_resolve_from_dir on
# their own $PWD (see dispatch_phase.sh), and skills locate workspace
# scripts through ~/.claude/agent-workspace-root. Both are recorded in
# docs/decisions/0016-session-roots-and-the-user-tier.md.
#
# Input: the SessionStart JSON payload on stdin (`.cwd` is the only field
# read). Output: plain text on stdout. Always exits 0 -- a hook that fails
# must never stop a session from starting.

set -u

# The user tier installs this file as a symlink under ~/.claude/hooks/, so
# resolve through it to find the workspace checkout this hook belongs to.
_HOOK_PATH="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")"
WS_ROOT="$(cd "$(dirname "$_HOOK_PATH")/../.." 2>/dev/null && pwd)" || exit 0
[[ -n "$WS_ROOT" && -f "$WS_ROOT/.agent/scripts/_project_registry.sh" ]] || exit 0

INPUT="$(cat 2>/dev/null || true)"
CWD=""
if command -v jq >/dev/null 2>&1 && [[ -n "$INPUT" ]]; then
    CWD="$(jq -r '.cwd // ""' <<< "$INPUT" 2>/dev/null || echo "")"
fi
[[ -z "$CWD" ]] && CWD="$PWD"

# shellcheck source=../../.agent/scripts/_project_registry.sh
source "$WS_ROOT/.agent/scripts/_project_registry.sh" 2>/dev/null || exit 0

# --- the optional status line (issue 649) ----------------------------------
# Prints the status line block for <dir> on an opted-in machine with
# text=on, when the recorded statusline_command (the status_line_command.sh
# the statusLine named at the last installer run; none only for a user's
# own statusLine, recorded statusline=yours) is an executable file now, when <dir> is in the status line's
# scope (status_line_in_scope, the one scope function the draw scripts and
# agent_status.sh use too) and the recorded agent_status.sh is an
# executable file at a literal absolute path (the installer refuses any
# other, so the printed command needs no quoting); nothing otherwise, and
# nothing on any read error. Without the opt-in it returns after one file
# test, before any scope work. settings.json itself is not read here: a
# statusLine changed by hand since the last installer run is followed only
# as far as that file test goes (--check reports the rest; re-run the
# installer).
STATUS_TEXT_FILE="$WS_ROOT/.agent/status_line_instructions.md"
status_line_block() {  # <dir>
    local path text cmd bad='[][[:space:]'"'"'"$~\;&|<>()`*?{}!#]'
    # shellcheck source=../../.agent/scripts/_status_line_scope.sh
    source "$WS_ROOT/.agent/scripts/_status_line_scope.sh" 2>/dev/null || return 0
    [[ -f "$STATUS_LINE_OPT_IN_FILE" ]] || return 0
    [[ "$(status_line_opt_in_value text 2>/dev/null)" == on ]] || return 0
    # Only while the statusLine draws: the command it named at the last
    # installer run must be an executable file now. None recorded is the
    # user's own statusLine, theirs to keep drawing, only when the record
    # says statusline=yours; an ours or other record without the key (an
    # earlier build's) names nothing that is known to draw.
    cmd="$(status_line_opt_in_value statusline_command 2>/dev/null)"
    if [[ -z "$cmd" ]]; then
        [[ "$(status_line_opt_in_value statusline 2>/dev/null)" == yours ]] || return 0
    else
        [[ -f "$cmd" && -x "$cmd" ]] || return 0
    fi
    status_line_in_scope "$WS_ROOT" "$1" || return 0
    path="$(status_line_opt_in_value agent_status 2>/dev/null)" || return 0
    [[ "$path" == /* && -f "$path" && -x "$path" ]] || return 0
    [[ "$path" =~ $bad ]] && return 0
    [[ -f "$STATUS_TEXT_FILE" ]] || return 0
    text="$(cat "$STATUS_TEXT_FILE" 2>/dev/null)" || return 0
    [[ -n "$text" ]] || return 0
    printf '%s\n' "${text//"{{AGENT_STATUS}}"/$path}"
}

# The root that owns the cwd, including a worktree in a root's worktrees=
# directory outside its hosting dir -- the same resolution session_root.sh
# uses (registry_resolve_session_dir).
ENTRY="$(registry_resolve_session_dir "$WS_ROOT" "$CWD" 2>/dev/null)" || ENTRY=""
if [[ -z "$ENTRY" ]]; then
    # No registered root. In the workspace checkout (or a worktree under it)
    # its own layer already loads, so only the status line block; on this
    # path the scope function lets it through there and nowhere else.
    status_line_block "$CWD"
    exit 0
fi

IFS=$'\t' read -r P_NAME P_TYPE P_PATH <<< "$ENTRY"
[[ -n "$P_NAME" ]] || exit 0

# ---------------------------------------------------------------------------
# The AGENTS.md sections rendered as the workspace layer. Pinned here on
# purpose: a renamed or deleted heading would otherwise produce a silently
# empty layer, so test_session_start_layer.sh asserts every entry still
# exists in AGENTS.md, extracts a non-empty body, and stops at the next
# same-level heading.
# ---------------------------------------------------------------------------
WORKSPACE_SECTIONS=(
    "Boundaries"
    "Communication Standards"
    "Quality Standard"
    "Tool Usage"
    "Issue-First Policy"
    "AI Signature (Required on all GitHub Issues/PRs/Comments)"
    "Verify Before Claiming"
    "Workspace Cleanliness"
    "Post-Task Verification"
)

# Print the body of `## <heading>` from a markdown file, stopping at the
# next same-level (`## `) heading. Nested `### ` headings are kept.
extract_section() {  # <file> <heading>
    local file="$1" heading="$2"
    awk -v want="## $heading" '
        $0 == want { inside = 1; print; next }
        inside && /^## / { exit }
        inside { print }
    ' "$file"
}

echo "=== agent_workspace session layer ==="
echo "Project: $P_NAME (type: $P_TYPE)"
echo "Project root: $P_PATH"
echo "Session cwd: $CWD"
echo ""

# --- how workspace skills are named here (ADR-0018) ---------------------
# The same location rule run-issue uses (skill_prefix.sh), applied to the
# session's cwd, not the registered root's.
_sp_script="$WS_ROOT/.agent/scripts/skill_prefix.sh"
# One run: stdout carries the verdict on success, stderr the reason on
# failure, and the script writes nothing else.
_sp="$(bash "$_sp_script" --dir "$CWD" 2>&1)"; _sp_rc=$?
if [[ "$_sp_rc" -eq 0 && "$_sp" == "skill_prefix=" ]]; then
    echo "Workspace skills: this session is in the workspace checkout's repository,"
    echo "so they load under their bare names (/review-code, /run-issue, ...)."
    # Below the root of the checkout (or of a worktree of it) the plugin's
    # copy is listed too (header).
    _top="$(cd "$CWD" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null)" || _top=""
    _here="$(cd "$CWD" 2>/dev/null && pwd -P)" || _here="$CWD"
    if [[ -z "$_top" || "$(cd "$_top" 2>/dev/null && pwd -P)" != "$_here" ]]; then
        echo "Started below the checkout's root, this session also lists each of them as"
        echo "/agent-workspace:<skill> (the user-scope plugin); both names run the same"
        echo "skill. Use the bare name."
    fi
elif [[ "$_sp_rc" -eq 0 && "$_sp" == "skill_prefix=agent-workspace:" ]]; then
    echo "Workspace skills: they reach this session through the agent-workspace"
    echo "plugin, namespaced /agent-workspace:<skill> (e.g. /agent-workspace:review-code)."
    echo "Where a skill's text names another skill by its bare slash command, invoke"
    echo "the agent-workspace: form -- a bare /<skill> here may be this project's own"
    echo "skill of the same name. If no agent-workspace: skills are listed, the"
    echo "user-tier plugin is not installed (run the workspace's"
    echo ".agent/scripts/user_tier_install.sh), or this project sets it to false in"
    echo "its own settings."
else
    echo "Workspace skills: no rule says how they are named in this session."
    echo "${_sp#skill_prefix: }"
fi
echo ""

# --- the workspace-root idiom -------------------------------------------
# Stated once, before the workspace layer, because the AGENTS.md sections
# below name workspace scripts and knowledge files by their
# workspace-relative path (`.agent/...`). From a project cwd such a path is
# missing, or is the project's own file when the project has an `.agent/`
# folder, and nothing in a tool-call shell knows where the workspace is --
# this file is how a command chain finds out. The sentence is limited to the
# workspace rules because the project's own guide, printed after them, can
# name paths in the project's `.agent/`.
echo "--- Workspace root ---"
echo "In the workspace rules below, every path written as \`.agent/...\` or"
echo "\`.claude/hooks/...\` is relative to the WORKSPACE ROOT ($WS_ROOT),"
echo "not to this project's root ($P_PATH), even if the project has an"
echo "\`.agent/\` folder of its own. A bare relative path does not reach the"
echo "workspace's file from this session's cwd."
echo ""
echo "The workspace root is recorded in ~/.claude/agent-workspace-root. Read"
echo "it at the head of any command chain that needs a workspace file:"
echo ""
echo "    WS_ROOT=\"\$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)\""
echo "    \"\$WS_ROOT/.agent/scripts/<script>\" ..."
echo ""
echo "The \`|| echo .\` fallback matters: the user tier is optional, and"
echo "without it an uninstalled machine would give you \`/.agent/scripts/...\`."
echo "It is a plain file, not an environment variable and not something this"
echo "hook exports: hook output is context text, never shell environment."
echo ""

# --- workspace layer -----------------------------------------------------
echo "--- Workspace rules (rendered from AGENTS.md) ---"
AGENTS_MD="$WS_ROOT/AGENTS.md"
if [[ -f "$AGENTS_MD" ]]; then
    for heading in "${WORKSPACE_SECTIONS[@]}"; do
        body="$(extract_section "$AGENTS_MD" "$heading")"
        if [[ -n "$body" ]]; then
            printf '%s\n\n' "$body"
        else
            echo "## $heading"
            echo "(section missing from AGENTS.md -- the renderer's heading list is"
            echo "stale; test_session_start_layer.sh should have caught this)"
            echo ""
        fi
    done
else
    echo "(AGENTS.md not found at $AGENTS_MD)"
    echo ""
fi

# --- project layer -------------------------------------------------------
echo "--- Project layer: $P_NAME ---"
echo "Name:  $P_NAME"
echo "Type:  $P_TYPE"
echo "Root:  $P_PATH"

INSTANCES="$(registry_instances "$WS_ROOT" "$P_NAME" 2>/dev/null || true)"
if [[ -n "$INSTANCES" ]]; then
    echo "Instances: $(tr '\n' ' ' <<< "$INSTANCES")"
    DEFAULT_INSTANCE="$(registry_field "$WS_ROOT" "$P_NAME" default_instance 2>/dev/null || true)"
    [[ -n "$DEFAULT_INSTANCE" ]] && echo "Default instance: $DEFAULT_INSTANCE"
fi

PARENT="$(registry_field "$WS_ROOT" "$P_NAME" parent 2>/dev/null || true)"
[[ -n "$PARENT" ]] && echo "Parent root: $PARENT"
DISTRO="$(registry_field "$WS_ROOT" "$P_NAME" distro 2>/dev/null || true)"
[[ -n "$DISTRO" ]] && echo "Distro: $DISTRO"
ROLE="$(registry_field "$WS_ROOT" "$P_NAME" role 2>/dev/null || true)"
[[ -n "$ROLE" ]] && echo "Role: $ROLE"

WT_DIR="$(registry_worktree_dir "$WS_ROOT" "$P_NAME" 2>/dev/null || true)"
[[ -n "$WT_DIR" ]] && echo "Worktrees: $WT_DIR"
echo ""

echo "Build and test go through the adapter, with this project named"
echo "explicitly (several projects are registered on this machine):"
echo ""
echo "    WS_ROOT=\"\$(cat ~/.claude/agent-workspace-root)\""
echo "    \"\$WS_ROOT/.agent/scripts/adapter\" --project $P_NAME build"
echo "    \"\$WS_ROOT/.agent/scripts/adapter\" --project $P_NAME test"
echo "    \"\$WS_ROOT/.agent/scripts/adapter\" --project $P_NAME env"
echo "    \"\$WS_ROOT/.agent/scripts/adapter\" --project $P_NAME validate"
echo ""
echo "Issue scope: issues and PRs for work in this checkout belong to THIS"
echo "project's repo, not agent_workspace. Confirm with \`gh repo view\`."
echo ""

# The project's own conventions, verbatim and unedited -- the workspace
# reads this file, it never writes it.
# Capped: this is spliced into EVERY session under this root, on top of the
# rendered AGENTS.md sections. An unbounded `cat` of a file the workspace
# does not control is an open-ended context cost, and the parent plan's
# "project layer size" open question is about exactly this.
PROJECT_GUIDE_MAX_BYTES=16384
PROJECT_CLAUDE="$P_PATH/.agent/CLAUDE.md"
if [[ -f "$PROJECT_CLAUDE" ]]; then
    echo "--- $P_NAME's own agent guide ($PROJECT_CLAUDE) ---"
    guide_bytes=$(wc -c < "$PROJECT_CLAUDE" 2>/dev/null || echo 0)
    if [[ "$guide_bytes" -gt "$PROJECT_GUIDE_MAX_BYTES" ]]; then
        head -c "$PROJECT_GUIDE_MAX_BYTES" "$PROJECT_CLAUDE"
        echo ""
        echo "[...truncated: $PROJECT_CLAUDE is $guide_bytes bytes, and only the"
        echo " first $PROJECT_GUIDE_MAX_BYTES are spliced into a session. Read the"
        echo " file directly for the rest.]"
    else
        cat "$PROJECT_CLAUDE"
    fi
    echo ""
fi

echo "=== end agent_workspace session layer ==="
status_line_block "$CWD"
exit 0
