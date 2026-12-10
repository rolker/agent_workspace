#!/bin/bash
# .agent/scripts/worktree_enter.sh
# Summary: Enter a worktree and set up its environment (or print its path or a shell snippet)
# Sourced: yes
#
# Usage:
#   source ./worktree_enter.sh --issue <number> --type workspace|project [--project <name>] [--repo-slug <slug>]
#   source ./worktree_enter.sh --skill <name> --type workspace|project [--project <name>] [--repo-slug <slug>]
#   ./worktree_enter.sh --issue <number> --type workspace|project --print-path
#   ./worktree_enter.sh --issue <number> --type workspace|project --shell-snippet
#   (any --issue form takes --backport <base>: the issue's backport worktree
#   for <base>, issue 520; without it --issue never finds a backport worktree)
#
# Source this script to affect the current shell.
# Execute it only with --print-path or --shell-snippet when you need a
# one-shot output for tools that do not preserve shell state.
# When sourced, it will:
#   1. Change to the worktree directory
#   2. Set helpful environment variables
#
# Examples:
#   source ./.agent/scripts/worktree_enter.sh --issue 123 --type workspace
#   source ./.agent/scripts/worktree_enter.sh --issue 123 --type project
#   source ./.agent/scripts/worktree_enter.sh --skill research --type workspace
#
# Exit: 0 entered; 1 no worktree found, or a refusal (sourced, a refusal
# returns 1 without ending the shell); 3 a package worktree whose
# .worktree-repos records distro= when the adapter's session_distro from the
# calling directory names another distro, both named (ADR-0024).
#
# Its root is the main checkout, as for worktree_create.sh, also as a
# worktree's copy; run as that copy it calls the main checkout's
# check_branch_updates.sh and the main checkout's project-type adapter for
# session_distro, so the distro comparison reads the main checkout's
# registry.

# Don't use set -e since we're sourced
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/_worktree_helpers.sh"
source "$SCRIPT_DIR/_issue_helpers.sh"
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh"

# The workspace's main checkout, found from this script's location (also
# when this is the copy inside a linked worktree). A refusal returns 1
# without ending the caller's shell when sourced (issue 585).
ROOT_DIR="$(wt_main_root "$SCRIPT_DIR" worktree_enter.sh)" || { return 1 2>/dev/null || exit 1; }

# ---------------------------------------------------- user-tier guard (#265) ---
# This script is promoted to the user tier (.agent/user_tier_scripts.txt), so
# it can be invoked from any cwd on the machine. Refuse outside the workspace
# checkout and outside every registered project root, BEFORE any git/gh call,
# so a stray invocation in an unrelated repo touches nothing. See
# docs/decisions/0016-session-roots-and-the-user-tier.md.
registry_require_root "$ROOT_DIR" || { return 1 2>/dev/null || exit 1; }

ISSUE_NUM=""
SKILL_NAME=""
WORKTREE_TYPE=""
REPO_SLUG=""
PROJECT_REPO=""
PRINT_PATH=false
SHELL_SNIPPET=false
BACKPORT_BASE=""

shell_quote() {
    printf "%q" "$1"
}

show_usage() {
    echo "Usage: source $0 (--issue <number> | --skill <name>) --type workspace|project [options]"
    echo ""
    echo "Options:"
    echo "  --issue <number>        Issue number (required, unless --skill is used)"
    echo "  --skill <name>          Skill name (alternative to --issue)"
    echo "  --type <type>           Worktree type: 'workspace' or 'project' (required)"
    echo "  --project <name>        Registered project name (for multi-project disambiguation; alias: --repo)"
    echo "  --repo-slug <slug>      Repository slug (optional, for disambiguation)"
    echo "  --backport <base>       With --issue: the issue's backport worktree for <base>"
    echo "  --print-path            Print the resolved worktree path and exit"
    echo "  --shell-snippet         Print 'cd' and 'export' commands for one-shot eval"
    echo ""
    echo "Note: source the script for interactive shells; use --print-path or"
    echo "      --shell-snippet when your tool runs each command in a fresh shell."
    echo ""
    echo "Examples:"
    echo "  source $0 --issue 123 --type workspace"
    echo "  source $0 --issue 123 --type project"
    echo "  source $0 --skill research --type workspace"
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --issue)
            ISSUE_NUM="$2"
            shift 2
            ;;
        --skill)
            if [[ -z "${2:-}" || "$2" == -* ]]; then
                echo "Error: --skill requires a skill name" >&2
                show_usage >&2
                return 1 2>/dev/null || exit 1
            fi
            SKILL_NAME="$2"
            shift 2
            ;;
        --type)
            WORKTREE_TYPE="$2"
            shift 2
            ;;
        --project|--repo)
            PROJECT_REPO="$2"
            shift 2
            ;;
        --repo-slug)
            REPO_SLUG="$2"
            shift 2
            ;;
        --backport)
            if [[ -z "${2:-}" || "$2" == -* ]]; then
                echo "Error: --backport requires a branch name" >&2
                return 1 2>/dev/null || exit 1
            fi
            BACKPORT_BASE="$2"
            shift 2
            ;;
        --print-path)
            PRINT_PATH=true
            shift
            ;;
        --shell-snippet)
            SHELL_SNIPPET=true
            shift
            ;;
        -h|--help)
            show_usage
            return 0 2>/dev/null || exit 0
            ;;
        *)
            echo "Error: Unknown option $1" >&2
            show_usage >&2
            return 1 2>/dev/null || exit 1
            ;;
    esac
done

# ADR-0012: a package worktree's --issue is qualified (owner/repo#N).
# ISSUE_REF keeps the raw value (bare or qualified) for
# find_worktree_by_issue, which matches a qualified ref against each
# candidate's .worktree-repos header exactly — never by directory name
# alone. ISSUE_NUM is the trailing numeric suffix, used everywhere else
# (issue lookup, directory-name construction for legacy shapes, etc.).
ISSUE_REF="$ISSUE_NUM"
if [ -n "$ISSUE_NUM" ] && [[ "$ISSUE_NUM" == *#* ]]; then
    ISSUE_NUM="${ISSUE_NUM##*#}"
fi

if [ -n "$ISSUE_NUM" ] && [ -n "$SKILL_NAME" ]; then
    echo "Error: --issue and --skill are mutually exclusive" >&2
    show_usage >&2
    return 1 2>/dev/null || exit 1
fi
if [ -z "$ISSUE_NUM" ] && [ -z "$SKILL_NAME" ]; then
    echo "Error: either --issue or --skill is required" >&2
    show_usage >&2
    return 1 2>/dev/null || exit 1
fi
if [ -n "$BACKPORT_BASE" ] && [ -z "$ISSUE_NUM" ]; then
    echo "Error: --backport goes with --issue" >&2
    return 1 2>/dev/null || exit 1
fi
# --type is optional when the cwd already says which checkout this is
# (#317): a cwd under a registered project root derives `--type project
# --project <name>`, a cwd inside the workspace checkout derives `--type
# workspace`. An explicit flag always wins -- this only fills a blank.
if [ -z "$WORKTREE_TYPE" ]; then
    _WT_DERIVED="$(registry_derive_type_from_dir "$ROOT_DIR" "$PWD" 2>/dev/null)" || _WT_DERIVED=""
    if [ -n "$_WT_DERIVED" ]; then
        WORKTREE_TYPE="$(cut -f1 <<< "$_WT_DERIVED")"
        _WT_DERIVED_PROJECT="$(cut -f2 <<< "$_WT_DERIVED")"
        if [ -z "$PROJECT_REPO" ] && [ -n "$_WT_DERIVED_PROJECT" ]; then
            PROJECT_REPO="$_WT_DERIVED_PROJECT"
        fi
        echo "Note: --type omitted; derived --type $WORKTREE_TYPE${PROJECT_REPO:+ --project $PROJECT_REPO} from $PWD" >&2
        unset _WT_DERIVED_PROJECT
    fi
    unset _WT_DERIVED
fi

if [ -z "$WORKTREE_TYPE" ]; then
    echo "Error: --type is required (workspace or project)" >&2
    show_usage >&2
    return 1 2>/dev/null || exit 1
fi
if [ "$WORKTREE_TYPE" != "workspace" ] && [ "$WORKTREE_TYPE" != "project" ]; then
    echo "Error: --type must be 'workspace' or 'project'" >&2
    return 1 2>/dev/null || exit 1
fi
if [ "$PRINT_PATH" = true ] && [ "$SHELL_SNIPPET" = true ]; then
    echo "Error: --print-path and --shell-snippet are mutually exclusive" >&2
    return 1 2>/dev/null || exit 1
fi
if [ -n "$PROJECT_REPO" ] && [ "$WORKTREE_TYPE" == "workspace" ]; then
    echo "Error: --project is only valid with --type project" >&2
    return 1 2>/dev/null || exit 1
fi

# Sanitize repo slug
if [ -n "$REPO_SLUG" ]; then
    REPO_SLUG=$(echo "$REPO_SLUG" | sed 's/[^A-Za-z0-9_]/_/g')
fi

# Resolve base directory for the specified type
_resolve_base_dirs() {
    local type="$1" _cwd_entry=""
    NEW_BASE=""

    if [ "$type" == "workspace" ]; then
        NEW_BASE="$(wt_workspace_base "$ROOT_DIR")"
    else
        # Project type: resolve repo-specific directory. Fail closed on a
        # malformed registry rather than entering on partial state.
        registry_entries "$ROOT_DIR" >/dev/null 2>&1 || {
            [ $? -eq 2 ] && { echo "Error: project registry is malformed; fix .agent/projects.local" >&2; return 1; }; }
        if [ -n "$PROJECT_REPO" ]; then
            # A parent root resolves to its instance, exactly as create did (#265).
            if ! PROJECT_REPO="$(registry_resolve_project_arg "$ROOT_DIR" "$PROJECT_REPO")"; then
                return 1 2>/dev/null || exit 1
            fi
            if ! NEW_BASE="$(wt_project_base "$ROOT_DIR" "$PROJECT_REPO")"; then
                return 1 2>/dev/null || exit 1
            fi
        elif _cwd_entry="$(registry_resolve_session_dir "$ROOT_DIR" "$PWD" 2>/dev/null)"; then
            # The registered root the cwd is in (its hosting dir or its
            # worktrees= dir), as worktree_create.sh picks it; a parent root
            # resolves to its instance.
            if ! PROJECT_REPO="$(registry_resolve_project_arg "$ROOT_DIR" "$(cut -f1 <<< "$_cwd_entry")")"; then
                return 1 2>/dev/null || exit 1
            fi
            if ! NEW_BASE="$(wt_project_base "$ROOT_DIR" "$PROJECT_REPO")"; then
                return 1 2>/dev/null || exit 1
            fi
        else
            # Auto-detect: find the single project with a worktree dir, or
            # list every candidate for --project to disambiguate (#265).
            local -a candidates=()
            local cname cdir
            while IFS=$'\t' read -r cname cdir; do
                [ -z "$cdir" ] && continue
                candidates+=("$cname"$'\t'"$cdir")
            done < <(wt_registry_worktree_dirs "$ROOT_DIR" 2>/dev/null)
            local -a names=()
            local c n
            for c in "${candidates[@]}"; do
                n="$(cut -f1 <<< "$c")"
                [[ " ${names[*]} " == *" $n "* ]] || names+=("$n")
            done
            if [ "${#names[@]}" -eq 1 ]; then
                PROJECT_REPO="${names[0]}"
                if ! NEW_BASE="$(wt_project_base "$ROOT_DIR" "$PROJECT_REPO")"; then
                    return 1 2>/dev/null || exit 1
                fi
            elif [ "${#names[@]}" -gt 1 ]; then
                echo "Error: Multiple projects registered. Use --project to specify:" >&2
                for n in "${names[@]}"; do
                    echo "  --project $n" >&2
                done
                return 1
            fi
        fi
        # Issue #265 part 4: no transition (worktrees/project/<name>/) or
        # legacy (project/worktrees/) location is searched any more.
    fi
}

WORKTREE_DIR=""

_resolve_base_dirs "$WORKTREE_TYPE" || { return 1 2>/dev/null || exit 1; }

if [ -n "$SKILL_NAME" ]; then
    # Skill mode: search the base dir. A research or inspiration-tracker
    # project worktree is taken only from the home repository the caller's
    # directory resolves to (wt_find_skill_worktree, issue 728): a root of
    # several distros keeps every distro's in one worktrees folder.
    _SK_ROOT=""
    if [ "$WORKTREE_TYPE" = "project" ] && [ -n "$PROJECT_REPO" ]; then
        _SK_ROOT="$(wt_resolve_project_repo_root "$ROOT_DIR" "$PROJECT_REPO" 2>/dev/null)" || _SK_ROOT=""
    fi
    _SK_RC=0
    if [ -n "$NEW_BASE" ]; then
        FOUND=$(wt_find_skill_worktree "$NEW_BASE" "$SKILL_NAME" "$REPO_SLUG" "$WORKTREE_TYPE" "$_SK_ROOT" "$PWD") || _SK_RC=$?
    else
        _SK_RC=1
    fi
    unset _SK_ROOT
    if [ "$_SK_RC" -eq 2 ]; then
        unset _SK_RC
        return 1 2>/dev/null || exit 1
    elif [ "$_SK_RC" -eq 0 ]; then
        unset _SK_RC
        WORKTREE_DIR="$FOUND"
    else
        unset _SK_RC
        echo "Error: No $WORKTREE_TYPE worktree found for skill '$SKILL_NAME'" >&2
        echo "" >&2
        echo "Create one with:" >&2
        echo "  .agent/scripts/worktree_create.sh --skill $SKILL_NAME --type $WORKTREE_TYPE" >&2
        return 1 2>/dev/null || exit 1
    fi
else
    # Issue mode: search the base dir. A qualified ISSUE_REF (owner/repo#N)
    # is matched against each candidate's .worktree-repos header exactly
    # (ADR-0012) — never by the trailing number alone.
    # With --backport <base> (issue 520), the issue's backport worktree for
    # <base>; the ordinary lookup and the fallback below never take one.
    if [ -n "$BACKPORT_BASE" ]; then
        _BP_GLOB="issue-*-${ISSUE_NUM}-backport-$(wt_backport_slug "$BACKPORT_BASE")"
        if [ -n "$NEW_BASE" ] && FOUND=$(find_backport_worktree "$NEW_BASE" "$ISSUE_REF" "$BACKPORT_BASE" "$REPO_SLUG"); then
            WORKTREE_DIR="$FOUND"
        fi
    elif [ -n "$NEW_BASE" ] && FOUND=$(find_worktree_by_issue "$NEW_BASE" "$ISSUE_REF" "$REPO_SLUG"); then
        WORKTREE_DIR="$FOUND"
    fi
    if [ -z "$WORKTREE_DIR" ]; then
        CURRENT_TOPLEVEL="$(git rev-parse --show-toplevel 2>/dev/null || echo "")"
        # The current top folder is taken by its name and its state: a
        # backport worktree's only with --backport <base> for its base, and
        # an ordinary one only without it (issue 520).
        _CT_OK=false
        if [ -n "$CURRENT_TOPLEVEL" ]; then
            if [ -n "$BACKPORT_BASE" ]; then
                # shellcheck disable=SC2053  # a glob match is meant
                if [[ "$(basename "$CURRENT_TOPLEVEL")" == $_BP_GLOB ]] \
                    && _CT_BASE="$(wt_backport_base_of "$CURRENT_TOPLEVEL" 2>/dev/null)" \
                    && [ "$(wt_backport_slug "$_CT_BASE")" = "$(wt_backport_slug "$BACKPORT_BASE")" ]; then
                    _CT_OK=true
                fi
            elif [[ "$(basename "$CURRENT_TOPLEVEL")" == issue-*-"$ISSUE_NUM" ]] \
                && ! _wt_is_backport "$CURRENT_TOPLEVEL"; then
                _CT_OK=true
            fi
        fi
        unset _CT_BASE
        if [ "$_CT_OK" = true ]; then
            case "$WORKTREE_TYPE" in
                workspace)
                    if [[ "$CURRENT_TOPLEVEL" == */worktrees/workspace/* ]]; then
                        WORKTREE_DIR="$CURRENT_TOPLEVEL"
                    fi
                    ;;
                project)
                    # Accept a toplevel that is a registered root's
                    # worktree dir plus one path component (#265; the
                    # worktrees/project/ fallback was retired in part 4).
                    _ct_parent="$(dirname "$CURRENT_TOPLEVEL")"
                    while IFS=$'\t' read -r _ct_name _ct_dir; do
                        [ -z "$_ct_dir" ] && continue
                        if [ "$_ct_dir" = "$_ct_parent" ]; then
                            WORKTREE_DIR="$CURRENT_TOPLEVEL"
                            break
                        fi
                    done < <(wt_registry_worktree_dirs "$ROOT_DIR" 2>/dev/null)
                    unset _ct_parent _ct_name _ct_dir
                    ;;
            esac
        fi
        unset CURRENT_TOPLEVEL _CT_OK _BP_GLOB
        if [ -z "$WORKTREE_DIR" ] && [ -n "$BACKPORT_BASE" ]; then
            echo "Error: No $WORKTREE_TYPE backport worktree found for issue #$ISSUE_NUM and base $BACKPORT_BASE" >&2
            echo "" >&2
            echo "backport.sh makes one (run-issue's backport step: /run-issue $ISSUE_NUM --backport $BACKPORT_BASE)." >&2
            return 1 2>/dev/null || exit 1
        elif [ -z "$WORKTREE_DIR" ]; then
            echo "Error: No $WORKTREE_TYPE worktree found for issue #$ISSUE_NUM" >&2
            echo "" >&2
            echo "Create one with:" >&2
            echo "  .agent/scripts/worktree_create.sh --issue $ISSUE_NUM --type $WORKTREE_TYPE" >&2
            return 1 2>/dev/null || exit 1
        fi
    fi
fi

# A package worktree records the distro of the directory it was made from
# (distro= in its .worktree-repos header, ADR-0024). Entering it from a
# directory that chooses another distro would have the session work on one
# distro while every call from inside the worktree reads the other, so it
# is refused, naming both, with exit 3 (found, but not entered; a caller
# tells it from "not found", exit 1). The session's distro is the adapter's
# session_distro from the calling directory. When it names none (a type
# or route without a distro) there is nothing to compare. When it refuses
# (a root with several distros and the call in none of them, as at the
# root, or the calling directory's distro not resolved), the worktree is
# entered, but not silently: stderr says the session's distro could not
# be read, with the adapter's message (or, when a second run prints none,
# a line saying so), and that the recorded distro was not compared. Either way the worktree's own distro= decides inside it.
if [ -z "$SKILL_NAME" ] && [ "$WORKTREE_TYPE" = "project" ] && [ -f "$WORKTREE_DIR/.worktree-repos" ]; then
    wt_read_manifest "$WORKTREE_DIR" >/dev/null
    if [ -n "$WT_MANIFEST_DISTRO" ] && [ -n "$WT_MANIFEST_PROJECT" ]; then
        # stdout and the exit status first, stderr discarded; only when it
        # fails is it asked again for its message (no temporary file, so no
        # failure path of our own before the adapter runs). The main
        # checkout's adapter: it takes its workspace root, and so the
        # registry, from its own location, and a linked worktree's copy has
        # an empty registry (issue 585, as in worktree_create.sh).
        _SD_RC=0
        _SESSION_DISTRO="$("$ROOT_DIR/.agent/scripts/adapter" --from "$PWD" --project "$WT_MANIFEST_PROJECT" session_distro 2>/dev/null)" || _SD_RC=$?
        if [ "$_SD_RC" -ne 0 ]; then
            _SD_MSG="$("$ROOT_DIR/.agent/scripts/adapter" --from "$PWD" --project "$WT_MANIFEST_PROJECT" session_distro 2>&1 >/dev/null)" || true
            echo "Note: this session's distro could not be read from $PWD (adapter session_distro exited $_SD_RC), so the worktree's recorded distro '$WT_MANIFEST_DISTRO' was not compared with it; calls from inside the worktree use '$WT_MANIFEST_DISTRO'. The adapter said:" >&2
            [ -n "$_SD_MSG" ] || _SD_MSG="(no message on a second run)"
            printf '%s\n' "$_SD_MSG" | sed 's/^/  /' >&2
            _SESSION_DISTRO=""
        fi
        if [ -n "$_SESSION_DISTRO" ] && [ "$_SESSION_DISTRO" != "$WT_MANIFEST_DISTRO" ]; then
            echo "Error: the worktree $WORKTREE_DIR was made for distro '$WT_MANIFEST_DISTRO' (distro= in its .worktree-repos), but this session's directory ($PWD) chooses distro '$_SESSION_DISTRO'" >&2
            echo "Enter it from a session in the '$WT_MANIFEST_DISTRO' distro's directory, or remove it and create it again from this one" >&2
            unset _SESSION_DISTRO _SD_MSG _SD_RC
            return 3 2>/dev/null || exit 3
        fi
        unset _SESSION_DISTRO _SD_MSG _SD_RC
    fi
fi

if [ -n "$SKILL_NAME" ]; then
    WORKTREE_SKILL_VALUE="$SKILL_NAME"
    WORKTREE_ISSUE_VALUE=""
    WORKTREE_ISSUE_TITLE_VALUE=""
else
    WORKTREE_SKILL_VALUE=""
    WORKTREE_ISSUE_VALUE="$ISSUE_NUM"
    WORKTREE_ISSUE_TITLE_VALUE=""
fi

if [ "$PRINT_PATH" = true ]; then
    echo "$WORKTREE_DIR"
    return 0 2>/dev/null || exit 0
fi

if [ -z "$SKILL_NAME" ] && [ "$SHELL_SNIPPET" != true ]; then

    # Fetch and display issue title (git-bug first, then gh fallback)
    # Try workspace repo first, then project repo for project-type worktrees
    _ISSUE_TITLE=""
    _WS_SLUG=$(extract_gh_slug "$(git -C "$ROOT_DIR" remote get-url origin 2>/dev/null)")
    if [ -n "$_WS_SLUG" ]; then
        issue_lookup "$ISSUE_NUM" --repo "$_WS_SLUG" --root "$ROOT_DIR" || true
        _ISSUE_TITLE="$ISSUE_TITLE"
    fi
    # If not found in workspace repo, try the project's repo: the
    # registered root the worktree belongs to (#265 part 4: not project/).
    _PJ_ROOT=""
    if [ -z "$_ISSUE_TITLE" ] && [ "$WORKTREE_TYPE" = "project" ]; then
        if [ -n "$PROJECT_REPO" ]; then
            _PJ_ROOT="$(registry_lookup "$ROOT_DIR" "$PROJECT_REPO" 2>/dev/null | cut -f2)" || _PJ_ROOT=""
        else
            _PJ_ROOT="$(registry_resolve_session_dir "$ROOT_DIR" "$WORKTREE_DIR" 2>/dev/null | cut -f3)" || _PJ_ROOT=""
        fi
    fi
    if [ -z "$_ISSUE_TITLE" ] && [ -n "$_PJ_ROOT" ] && git -C "$_PJ_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
        _PJ_SLUG=$(extract_gh_slug "$(git -C "$_PJ_ROOT" remote get-url origin 2>/dev/null)")
        if [ -n "$_PJ_SLUG" ] && [ "$_PJ_SLUG" != "$_WS_SLUG" ]; then
            issue_lookup "$ISSUE_NUM" --repo "$_PJ_SLUG" --root "$ROOT_DIR" || true
            _ISSUE_TITLE="$ISSUE_TITLE"
        fi
    fi
    # Fallback: if slug extraction failed (non-GitHub remote), try gh without --repo
    if [ -z "$_ISSUE_TITLE" ] && [ -z "$_WS_SLUG" ] && command -v gh &>/dev/null; then
        _ISSUE_TITLE=$(gh issue view "$ISSUE_NUM" --json title --jq '.title' 2>/dev/null || echo "")
    fi
    WORKTREE_ISSUE_TITLE_VALUE="$_ISSUE_TITLE"
fi

# Load parent issue from metadata file (written by worktree_create.sh)
_PARENT_ISSUE_FILE="$WORKTREE_DIR/.agent/scratchpad/.parent_issue"
if [ -f "$_PARENT_ISSUE_FILE" ]; then
    WORKTREE_PARENT_ISSUE_VALUE="$(tr -d '[:space:]' < "$_PARENT_ISSUE_FILE")"
else
    WORKTREE_PARENT_ISSUE_VALUE=""
fi
unset _PARENT_ISSUE_FILE

if [ "$SHELL_SNIPPET" = true ]; then
    echo "cd $(shell_quote "$WORKTREE_DIR")"
    echo "export WORKTREE_TYPE=$(shell_quote "$WORKTREE_TYPE")"
    echo "export WORKTREE_ROOT=$(shell_quote "$WORKTREE_DIR")"
    if [ -n "$WORKTREE_SKILL_VALUE" ]; then
        echo "export WORKTREE_SKILL=$(shell_quote "$WORKTREE_SKILL_VALUE")"
        echo "unset WORKTREE_ISSUE"
        echo "unset WORKTREE_ISSUE_TITLE"
    else
        echo "unset WORKTREE_SKILL"
        echo "export WORKTREE_ISSUE=$(shell_quote "$WORKTREE_ISSUE_VALUE")"
        echo "export WORKTREE_ISSUE_TITLE=$(shell_quote "$WORKTREE_ISSUE_TITLE_VALUE")"
    fi
    if [ -n "$WORKTREE_PARENT_ISSUE_VALUE" ]; then
        echo "export WORKTREE_PARENT_ISSUE=$(shell_quote "$WORKTREE_PARENT_ISSUE_VALUE")"
    else
        echo "unset WORKTREE_PARENT_ISSUE"
    fi
    return 0 2>/dev/null || exit 0
fi

if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
    echo "Error: This script must be sourced for interactive use." >&2
    echo "Use --print-path or --shell-snippet when running it as a command." >&2
    exit 1
fi

echo "========================================"
echo "Entering Worktree"
echo "========================================"
if [ -n "$SKILL_NAME" ]; then
    echo "  Skill: $SKILL_NAME"
else
    echo "  Issue:  #$ISSUE_NUM"
fi
echo "  Type:   $WORKTREE_TYPE"
echo "  Path:   $WORKTREE_DIR"
echo ""

# Change to worktree directory
cd "$WORKTREE_DIR" || { echo "Error: Failed to cd to $WORKTREE_DIR" >&2; return 1 2>/dev/null || exit 1; }

# Set environment variables
export WORKTREE_TYPE="$WORKTREE_TYPE"
export WORKTREE_ROOT="$WORKTREE_DIR"

if [ -n "$WORKTREE_SKILL_VALUE" ]; then
    export WORKTREE_SKILL="$WORKTREE_SKILL_VALUE"
    unset WORKTREE_ISSUE WORKTREE_ISSUE_TITLE
    echo "  Skill worktree — no issue to verify"
    echo ""
else
    export WORKTREE_ISSUE="$WORKTREE_ISSUE_VALUE"
    export WORKTREE_ISSUE_TITLE="$WORKTREE_ISSUE_TITLE_VALUE"
    unset WORKTREE_SKILL

    if [ -n "$WORKTREE_ISSUE_TITLE_VALUE" ]; then
        echo "  Title: $WORKTREE_ISSUE_TITLE_VALUE"
        echo "  >>> Verify this matches your task <<<"
        echo ""
    else
        echo "  Title: (could not fetch)"
        echo "  Run: gh issue view $ISSUE_NUM --json title --jq '.title'"
        echo ""
    fi
fi

if [ -n "$WORKTREE_PARENT_ISSUE_VALUE" ]; then
    export WORKTREE_PARENT_ISSUE="$WORKTREE_PARENT_ISSUE_VALUE"
else
    unset WORKTREE_PARENT_ISSUE
fi

# Show current branch
CURRENT_BRANCH=$(git branch --show-current 2>/dev/null)
echo ""
if [ -n "$SKILL_NAME" ]; then
    echo "✅ Now in worktree for skill: $SKILL_NAME"
else
    echo "✅ Now in worktree for issue #$ISSUE_NUM"
fi
echo "   Branch: $CURRENT_BRANCH"
if [ -n "${WORKTREE_PARENT_ISSUE:-}" ]; then
    echo "   Parent: #$WORKTREE_PARENT_ISSUE (feature/issue-$WORKTREE_PARENT_ISSUE)"
fi
echo "   PWD:    $(pwd)"
echo ""

# Check if feature branch is behind default branch
_CHECK_SCRIPT="$ROOT_DIR/.agent/scripts/check_branch_updates.sh"
if [ -x "$_CHECK_SCRIPT" ]; then
    ("$_CHECK_SCRIPT") || true
fi
unset _CHECK_SCRIPT

# Show helpful commands
echo "Helpful commands:"
echo "  git status                    # Check changes"
echo "  git diff                      # See what changed"
if [ -n "$SKILL_NAME" ]; then
    echo "  \"$ROOT_DIR/.agent/scripts/worktree_remove.sh\" --skill $SKILL_NAME --type $WORKTREE_TYPE  # Remove worktree"
else
    echo "  \"$ROOT_DIR/.agent/scripts/worktree_remove.sh\" --issue $ISSUE_NUM --type $WORKTREE_TYPE  # Remove worktree"
fi
