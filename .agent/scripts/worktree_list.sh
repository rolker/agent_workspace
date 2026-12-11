#!/bin/bash
# .agent/scripts/worktree_list.sh
# Summary: List the active worktrees of the workspace and the registered projects (--json for structured output)
#
# Usage:
#   ./worktree_list.sh [--verbose] [--json]
#
# Shows all active worktrees including:
#   - Issue number / skill name
#   - Type (project/workspace)
#   - Branch name
#   - Path
#   - Status (clean/dirty)
#
# Options:
#   --json    Output structured JSON to stdout (diagnostics to stderr)
#
# Its root is the main checkout, as for worktree_create.sh, also as a
# worktree's copy, so the registered projects' worktrees are listed from
# there too; it refuses as that script does.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/_worktree_helpers.sh"

# A repository named by GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE or
# GIT_COMMON_DIR in the caller's environment would make every `git -C <dir>`
# below answer for that repository instead of <dir>, so worktrees would be
# made, listed or removed in it (issue 585). This script runs as a process
# of its own, so they are dropped for it alone.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

# The workspace's main checkout, found from this script's location (also
# when this is the copy inside a linked worktree); a refusal stops here
# (issue 585).
ROOT_DIR="$(wt_main_root "$SCRIPT_DIR" worktree_list.sh)" || exit 1

# ---------------------------------------------------- user-tier guard (#265) ---
# This script is promoted to the user tier (.agent/user_tier_scripts.txt), so
# it can be invoked from any cwd on the machine. Refuse outside the workspace
# checkout and outside every registered project root, BEFORE any git/gh call,
# so a stray invocation in an unrelated repo touches nothing. See
# docs/decisions/0016-session-roots-and-the-user-tier.md.
registry_require_root "$ROOT_DIR" || exit 1

VERBOSE=false
JSON_OUTPUT=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        --json)
            JSON_OUTPUT=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--verbose] [--json]"
            echo ""
            echo "Options:"
            echo "  -v, --verbose    Show detailed status for each worktree"
            echo "      --json       Output structured JSON to stdout"
            exit 0
            ;;
        *)
            echo "Error: Unknown option $1" >&2
            exit 1
            ;;
    esac
done

# JSON array accumulator
JSON_ENTRIES=()
DIRTY_COUNT=0

# Helper: escape a string for JSON (handles quotes, backslashes, newlines)
json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

# Helper: build a JSON object for one worktree
# Arguments: type issue skill path branch status repo files_changed
build_json_entry() {
    local type="$1" issue="$2" skill="$3" path="$4" branch="$5"
    local status="$6" repo="$7" files_changed="$8"

    local issue_val="null"
    [ -n "$issue" ] && issue_val="$issue"

    local skill_val="null"
    [ -n "$skill" ] && skill_val="\"$(json_escape "$skill")\""

    local repo_val="null"
    [ -n "$repo" ] && repo_val="\"$(json_escape "$repo")\""

    local branch_val="null"
    [ -n "$branch" ] && branch_val="\"$(json_escape "$branch")\""

    printf '{"type":"%s","issue":%s,"skill":%s,"path":"%s","branch":%s,"status":"%s","repo":%s,"files_changed":%s}' \
        "$type" "$issue_val" "$skill_val" \
        "$(json_escape "$path")" "$branch_val" "$status" \
        "$repo_val" "${files_changed:-0}"
}

cd "$ROOT_DIR"

if [ "$JSON_OUTPUT" = false ]; then
    echo "========================================"
    echo "Git Worktrees"
    echo "========================================"
    echo ""
fi

# Get worktree list from git (workspace repo: main + workspace worktrees)
WORKTREES=$(git worktree list --porcelain)

WORKSPACE_COUNT=0
PROJECT_COUNT=0
REGISTRY_MALFORMED=false

# Helper: extract issue/repo/skill from worktree directory basename.
# [known_repo]: the registered project whose worktrees directory holds it.
# A project's slug is its registry name, which may hold "-" and "." (the
# generic patterns below allow neither, and a "-" makes the split between
# slug and skill ambiguous), so a basename that starts with that name is
# split at it first.
# A backport worktree (issue 520), issue-{REPO_SLUG}-{NUMBER}-backport-
# {BASE_SLUG}, sets WT_BACKPORT to the base's slug as well; the caller
# shows the base from the branch when it can (wt_branch_backport_base).
extract_issue_repo() {
    local basename="$1" known="${2:-}" rest
    WT_ISSUE=""
    WT_REPO=""
    WT_SKILL=""
    WT_BACKPORT=""
    if [[ "$basename" =~ ^(issue-.+-[0-9]+)-backport-(.+)$ ]]; then
        WT_BACKPORT="${BASH_REMATCH[2]}"
        basename="${BASH_REMATCH[1]}"
    fi

    if [ -n "$known" ] && [[ "$basename" == "skill-$known-"* ]]; then
        rest="${basename#"skill-$known-"}"
        if [[ "$rest" =~ ^([a-zA-Z0-9_-]+)-([0-9]{8}-[0-9]{6}(-[0-9]+)?)$ ]]; then
            WT_REPO="$known"
            WT_SKILL="${BASH_REMATCH[1]}"
            return 0
        fi
    fi
    if [ -n "$known" ] && [[ "$basename" == "issue-$known-"* ]]; then
        rest="${basename#"issue-$known-"}"
        if [[ "$rest" =~ ^[0-9]+$ ]]; then
            WT_REPO="$known"
            WT_ISSUE="$rest"
            return 0
        fi
    fi

    # Skill format: skill-{REPO_SLUG}-{SKILL_NAME}-{TIMESTAMP}
    if [[ "$basename" =~ ^skill-([a-zA-Z0-9_]+)-([a-zA-Z0-9_-]+)-([0-9]{8}-[0-9]{6}(-[0-9]+)?)$ ]]; then
        WT_REPO="${BASH_REMATCH[1]}"
        WT_SKILL="${BASH_REMATCH[2]}"
    # New format: issue-{REPO_SLUG}-{NUMBER}
    elif [[ "$basename" =~ ^issue-([a-zA-Z0-9_]+)-([0-9]+)$ ]]; then
        WT_REPO="${BASH_REMATCH[1]}"
        WT_ISSUE="${BASH_REMATCH[2]}"
    # Legacy format: issue-{NUMBER}
    elif [[ "$basename" =~ ^issue-([0-9]+)$ ]]; then
        WT_ISSUE="${BASH_REMATCH[1]}"
        WT_REPO="(legacy)"
    fi
}

# Print a worktree entry
print_worktree() {
    local path="$1"
    local branch="$2"
    local head="$3"

    local type="main"
    local issue=""
    local repo=""
    local skill=""
    local backport=""

    if [[ "$path" == *"/worktrees/workspace/"* ]]; then
        type="workspace"
        extract_issue_repo "$(basename "$path")"
        issue="$WT_ISSUE"
        repo="$WT_REPO"
        skill="$WT_SKILL"
        if [ -n "$WT_BACKPORT" ] && [ -n "$issue" ]; then
            backport="$(wt_branch_backport_base "$branch")" || backport="$WT_BACKPORT"
        fi
        ((WORKSPACE_COUNT++)) || true
    elif [[ "$path" == *"/.workspace-worktrees/"* ]]; then
        # A workspace worktree in the retired pre-#25 location (issue #265
        # part 4): git still has it, so it is shown, as `retired` (never
        # `main`), and counted in no total. make validate names the location.
        type="retired"
    fi

    # Check if clean or dirty and count changed files
    local status="clean"
    local files_changed=0
    if [ -d "$path" ]; then
        local porcelain
        porcelain="$(git -C "$path" status --porcelain 2>/dev/null || true)"
        if [ -n "$porcelain" ]; then
            status="dirty"
            files_changed=$(echo "$porcelain" | wc -l)
            files_changed=$((files_changed + 0))  # strip whitespace
        fi
    fi

    # Track dirty count (exclude main and retired — summary.total excludes
    # them too)
    if [ "$status" = "dirty" ] && [ "$type" != "main" ] && [ "$type" != "retired" ]; then
        ((DIRTY_COUNT++)) || true
    fi

    # Collect JSON entry
    local display_branch="${branch:-detached at $head}"
    JSON_ENTRIES+=("$(build_json_entry "$type" "$issue" "$skill" "$path" "$display_branch" "$status" "$repo" "$files_changed")")

    # Format text output
    if [ "$JSON_OUTPUT" = false ]; then
        if [ "$type" == "retired" ]; then
            echo "[retired] .workspace-worktrees/ is no longer used: remove it with git worktree remove, then recreate it with worktree_create.sh"
            echo "   Path:   $path"
            echo "   Branch: $display_branch"
            echo "   Status: $status"
        elif [ "$type" == "main" ]; then
            echo "[main] Main Workspace"
            echo "   Path:   $path"
            echo "   Branch: $display_branch"
            echo "   Status: $status"
        elif [ -n "$skill" ]; then
            echo "[workspace] Skill: $skill - Repository: $repo"
            echo "   Path:   $path"
            echo "   Branch: $display_branch"
            echo "   Status: $status"
            if [ "$VERBOSE" = true ] && [ -d "$path" ]; then
                echo "   Files changed: $files_changed"
            fi
        else
            echo "[workspace] Issue #$issue${backport:+ (backport $backport)} - Repository: $repo"
            echo "   Path:   $path"
            echo "   Branch: $display_branch"
            echo "   Status: $status"
            if [ "$VERBOSE" = true ] && [ -d "$path" ]; then
                echo "   Files changed: $files_changed"
            fi
        fi
        echo ""
    fi
}

# Parse and display workspace worktrees from git worktree list
CURRENT_PATH=""
CURRENT_BRANCH=""
CURRENT_HEAD=""

while IFS= read -r line || [ -n "$line" ]; do
    if [[ $line == worktree* ]]; then
        if [ -n "$CURRENT_PATH" ]; then
            print_worktree "$CURRENT_PATH" "$CURRENT_BRANCH" "$CURRENT_HEAD"
        fi
        CURRENT_PATH="${line#worktree }"
        CURRENT_BRANCH=""
        CURRENT_HEAD=""
    elif [[ $line == HEAD* ]]; then
        CURRENT_HEAD="${line#HEAD }"
    elif [[ $line == branch* ]]; then
        CURRENT_BRANCH="${line#branch refs/heads/}"
    fi
done <<< "$WORKTREES"

if [ -n "$CURRENT_PATH" ]; then
    print_worktree "$CURRENT_PATH" "$CURRENT_BRANCH" "$CURRENT_HEAD"
fi

# Discover the project worktrees in one registered root's worktree dir
_scan_project_worktrees() {
    local search_dir="$1"
    local known_repo="${2:-}"

    [ -d "$search_dir" ] || return 0

    for proj_wt in "$search_dir"/issue-* "$search_dir"/skill-*; do
        [ -d "$proj_wt" ] || continue
        local_backport=""

        if [ -f "$proj_wt/.worktree-repos" ]; then
            # ADR-0012 package worktree: the manifest header and entries are
            # authoritative — never parse the directory name for this shape.
            # Header fields are read directly (not via wt_read_manifest's
            # side-effect globals, which a command substitution would run
            # in a subshell and discard); entries come from wt_read_manifest.
            local _header _issue_full _manifest_entries
            _header="$(head -n1 "$proj_wt/.worktree-repos")"
            local_repo="$(sed -n 's/^# project=\([^ ]*\).*/\1/p' <<< "$_header")"
            _issue_full="$(sed -n 's/.* issue=\([^ ]*\).*/\1/p' <<< "$_header")"
            local_skill=""
            local_backport="$(sed -n 's/.* backport=\([^ ]*\).*/\1/p' <<< "$_header")"
            if [[ "$_issue_full" == *#* ]]; then
                local_issue="${_issue_full##*#}"
            else
                local_issue="$_issue_full"
            fi
            _manifest_entries="$(wt_read_manifest "$proj_wt")"
            local_status="clean"
            local_changed=0
            local -a _wt_branches=()
            local _m_origin _m_rel _m_branch _dest _porcelain
            while IFS=$'\t' read -r _m_origin _m_rel _m_branch; do
                [ -z "$_m_rel" ] && continue
                if [ "$_m_rel" = "." ]; then
                    _dest="$proj_wt"
                else
                    _dest="$proj_wt/$_m_rel"
                fi
                [ -n "$_m_branch" ] && _wt_branches+=("$_m_branch")
                [ -d "$_dest" ] || continue
                _porcelain="$(git -C "$_dest" status --porcelain 2>/dev/null || true)"
                if [ -n "$_porcelain" ]; then
                    local_status="dirty"
                    local_changed=$((local_changed + $(wc -l <<< "$_porcelain")))
                fi
            done <<< "$_manifest_entries"
            local_branch="$(IFS=,; echo "${_wt_branches[*]:-}")"
            [ "$local_status" = "dirty" ] && ((DIRTY_COUNT++)) || true
        else
            extract_issue_repo "$(basename "$proj_wt")" "$known_repo"
            local_issue="$WT_ISSUE"
            local_repo="$WT_REPO"
            local_skill="$WT_SKILL"

            local_branch=$(git -C "$proj_wt" branch --show-current 2>/dev/null || echo "")
            if [ -n "$WT_BACKPORT" ] && [ -n "$local_issue" ]; then
                local_backport="$(wt_branch_backport_base "$local_branch")" || local_backport="$WT_BACKPORT"
            fi

            # Check dirty status and count changed files
            local_status="clean"
            local_changed=0
            local_porcelain="$(git -C "$proj_wt" status --porcelain 2>/dev/null || true)"
            if [ -n "$local_porcelain" ]; then
                local_status="dirty"
                local_changed=$(echo "$local_porcelain" | wc -l)
                local_changed=$((local_changed + 0))
                ((DIRTY_COUNT++)) || true
            fi
        fi

        # Collect JSON entry
        JSON_ENTRIES+=("$(build_json_entry "project" "$local_issue" "$local_skill" "$proj_wt" "${local_branch:-}" "$local_status" "$local_repo" "$local_changed")")

        # Format text output
        if [ "$JSON_OUTPUT" = false ]; then
            if [ -n "$local_skill" ]; then
                echo "[project] Skill: $local_skill - Repository: $local_repo"
            else
                echo "[project] Issue #$local_issue${local_backport:+ (backport $local_backport)} - Repository: $local_repo"
            fi
            echo "   Path:   $proj_wt"
            echo "   Branch: ${local_branch:-unknown}"
            echo "   Status: $local_status"

            if [ "$VERBOSE" = true ]; then
                echo "   Files changed: $local_changed"
            fi

            echo ""
        fi
        ((PROJECT_COUNT++)) || true
    done
}

# Registered roots: <root>/worktrees/ (or its worktrees= override), one
# per registered non-parent project (#265). Issue #265 part 4 retired the
# worktrees/project/<name>/ fallback and the project/worktrees/ shape:
# nothing there is listed. A malformed registry is reported, not silently
# shown as "no project worktrees" (same fail-closed rule dashboard.sh
# applies).
if registry_entries "$ROOT_DIR" >/dev/null 2>&1 || [ $? -ne 2 ]; then
    while IFS=$'\t' read -r _reg_name _reg_dir; do
        [ -z "$_reg_dir" ] && continue
        _scan_project_worktrees "$_reg_dir" "$_reg_name"
    done < <(wt_registry_worktree_dirs "$ROOT_DIR" 2>/dev/null)
    unset _reg_name _reg_dir
else
    echo "⚠️  Project registry (.agent/projects.local) is malformed; project worktrees are NOT listed until it is fixed." >&2
    REGISTRY_MALFORMED=true
fi

# --- Output ---

if [ "$JSON_OUTPUT" = true ]; then
    TOTAL=$(( PROJECT_COUNT + WORKSPACE_COUNT ))
    # JSON consumers usually drop stderr, so the malformed state must be in
    # the document itself: "project" is null (unknown), not 0, and the flag
    # says why.
    if [ "$REGISTRY_MALFORMED" = true ]; then
        PROJECT_JSON=null
    else
        PROJECT_JSON="$PROJECT_COUNT"
    fi

    # Build JSON array
    printf '{"worktrees":['
    first=true
    for entry in "${JSON_ENTRIES[@]}"; do
        if [ "$first" = true ]; then
            first=false
        else
            printf ','
        fi
        printf '%s' "$entry"
    done
    printf '],"summary":{"total":%d,"project":%s,"workspace":%d,"dirty":%d,"registry_malformed":%s}}\n' \
        "$TOTAL" "$PROJECT_JSON" "$WORKSPACE_COUNT" "$DIRTY_COUNT" "$REGISTRY_MALFORMED"
    exit 0
fi

# Text output continues below

if [ -z "$WORKTREES" ] && [ "$WORKSPACE_COUNT" -eq 0 ] && [ "$PROJECT_COUNT" -eq 0 ]; then
    echo "No worktrees found."
    echo ""
    echo "Create one with:"
    echo "  ./.agent/scripts/worktree_create.sh --issue <number> --type workspace"
    exit 0
fi

echo "========================================"
echo "Summary"
echo "========================================"
echo "  Workspace worktrees: $WORKSPACE_COUNT"
if [ "$REGISTRY_MALFORMED" = true ]; then
    echo "  Project worktrees:   NOT LISTED (project registry malformed — fix .agent/projects.local)"
else
    echo "  Project worktrees:   $PROJECT_COUNT"
fi
echo ""
echo "Locations:"
echo "  Workspace: worktrees/workspace/"
echo "  Project:   <registered root>/worktrees/ (or its worktrees= override)"
