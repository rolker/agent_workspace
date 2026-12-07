#!/bin/bash

# Summary: Unified workspace status: health checks, repository sync, git status, worktrees, GitHub PRs and issues
#
# Agent Workspace Dashboard
# Unified workspace status: health checks, repository sync, git status,
# worktree status, and GitHub PRs/issues.
#
# Usage:
#   dashboard.sh [OPTIONS]
#
# OPTIONS:
#   --quick          Quick local-only mode (skip sync and GitHub API calls)
#   --skip-sync      Skip repository fetch step (faster, may show stale data)
#   --skip-github    Skip GitHub PR/issue queries (offline mode)
#   --help           Show this help message
#
# EXAMPLES:
#   dashboard.sh                    # Full dashboard with sync and GitHub
#   dashboard.sh --quick            # Fast local-only check
#   dashboard.sh --skip-sync        # Skip fetch, keep GitHub queries
#
# DEPENDENCIES:
#   Required: git, python3
#   Optional: gh + jq (for GitHub data)

# Note: do not use 'set -e' here; many checks are best-effort and may fail.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$(dirname "$SCRIPT_DIR")")"

# shellcheck source=_issue_helpers.sh
source "$SCRIPT_DIR/_issue_helpers.sh"
# shellcheck source=_worktree_helpers.sh
source "$SCRIPT_DIR/_worktree_helpers.sh"

# --- Parse arguments ---
SKIP_SYNC=false
SKIP_GITHUB=false
while [[ $# -gt 0 ]]; do
    case $1 in
        --quick) SKIP_SYNC=true; SKIP_GITHUB=true; shift ;;
        --skip-sync) SKIP_SYNC=true; shift ;;
        --skip-github) SKIP_GITHUB=true; shift ;;
        --help)
            # The Summary line and the bare # after it are the reference's
            # line, not help text (issue 711).
            awk 'NR>1 && /^# Note: do not use/ {exit} /^# Summary:/ {skip=1; next} skip && /^#$/ {skip=0; next} NR>1 {skip=0; sub(/^# ?/, ""); print}' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# --- Worktree detection ---
# dashboard.sh is a workspace-only script (it reads the registry and the
# settings files relative to the workspace checkout), so the only
# question here is whether THIS COPY of the workspace repo is itself a
# worktree of the workspace repo — never a project worktree: post-#265,
# project worktrees live under their own root, never inside the workspace
# tree (issue #265 part 4 retired the worktrees/project/<repo>/ fallback
# and the .workspace-worktrees/ shape).
WORKTREE_INFO=""
if [[ "$ROOT_DIR" == *"/worktrees/workspace/"* ]]; then
    WORKTREE_INFO="workspace worktree"
    MAIN_ROOT="$(dirname "$(dirname "$(dirname "$ROOT_DIR")")")"
else
    MAIN_ROOT="$ROOT_DIR"
fi

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

check_pass() { echo -e "  ${GREEN}✅ $1${NC}"; }
check_fail() { echo -e "  ${RED}❌ $1${NC}"; }
check_warn() { echo -e "  ${YELLOW}⚠️  $1${NC}"; }

# --- Header ---
echo ""
echo "# Workspace Dashboard"
echo "**Date**: $(date)"
if [ -n "$WORKTREE_INFO" ]; then
    echo "**Context**: Running in $WORKTREE_INFO"
fi
echo ""

SECTION=0

#######################################
# SECTION: HEALTH CHECKS
#######################################

SECTION=$((SECTION + 1))
echo "## $SECTION. Health Checks"
echo ""

FAILED_CHECKS=0

# Required tools
for tool in git python3; do
    if command -v "$tool" &> /dev/null; then
        check_pass "$tool found"
    else
        check_fail "$tool not found"
        ((FAILED_CHECKS++))
    fi
done

# Dev tools
VENV_ROOT="${MAIN_ROOT:-$ROOT_DIR}"
if [ -x "$VENV_ROOT/.venv/bin/pre-commit" ]; then
    check_pass "pre-commit installed in .venv"

    HOOK_FILE=$(git -C "$ROOT_DIR" rev-parse --path-format=absolute --git-path hooks/pre-commit 2>/dev/null || true)
    if [ -n "$HOOK_FILE" ] && [ -f "$HOOK_FILE" ]; then
        INSTALL_PYTHON=$(sed -n 's/^INSTALL_PYTHON=//p' "$HOOK_FILE" | tr -d "'" | tr -d '"')
        if [ -n "$INSTALL_PYTHON" ] && [ -x "$INSTALL_PYTHON" ]; then
            check_pass "pre-commit hook installed"
        else
            check_warn "pre-commit hook has invalid INSTALL_PYTHON. Run: make lint"
        fi
    elif [ -n "$HOOK_FILE" ]; then
        check_warn "pre-commit hook not installed. Run: make lint (auto-installs)"
    fi
else
    check_warn "pre-commit not found. Run: make lint (auto-installs)"
fi

# git-bug (optional)
if command -v git-bug &>/dev/null; then
    check_pass "git-bug found ($(git-bug version 2>/dev/null | head -1))"
else
    check_warn "git-bug not installed (optional: offline issue tracking — run: make skip-git-bug to suppress)"
fi

# Registered projects (issue #227); the registry is the only link to a
# project (issue #265 part 4 retired the project/ directory).
REGISTRY_OK=1
REGISTRY_ENTRIES="$(registry_entries "${MAIN_ROOT:-$ROOT_DIR}")" || {
    REGISTRY_OK=0
    check_fail "projects.local has malformed entries (see errors above)"
    ((FAILED_CHECKS++))
    # Fail closed like the adapter dispatcher: don't report/sync/query a
    # partial project list from a malformed registry.
    REGISTRY_ENTRIES=""
}
# Whether any project is registered, for the "No project is registered"
# lines only: read from the main checkout registry_main_checkout finds (the
# Python mirror is get_main_checkout_root), as make setup, make validate and
# make sync find it (issue #295), so the four agree inside a worktree
# wherever it lives. Everything else here keeps reading MAIN_ROOT's
# registry. A registry with parse errors is not "none". When that lookup
# fell back from a linked worktree whose main checkout git does not name,
# the lines say no registry was found from here instead (issue #265 part 4,
# PR 454's F2).
NONE_REGISTERED=0
NO_REGISTRY_HERE=0
if _MAIN_ENTRIES="$(registry_entries "$(registry_main_checkout "$ROOT_DIR")" 2>/dev/null)" &&
    [ -z "$_MAIN_ENTRIES" ]; then
    NONE_REGISTERED=1
    registry_main_checkout_fallback "$ROOT_DIR" && NO_REGISTRY_HERE=1
fi
if [ -z "$REGISTRY_ENTRIES" ] && [ "$NO_REGISTRY_HERE" -eq 1 ]; then
    check_warn "No registry found from this linked worktree; run it from the main checkout"
elif [ -z "$REGISTRY_ENTRIES" ] && [ "$NONE_REGISTERED" -eq 1 ]; then
    check_warn "No project is registered. Register one: .agent/scripts/register_project.sh <path>"
fi
if [ -n "$REGISTRY_ENTRIES" ]; then
    while IFS=$'\t' read -r _name _type _path; do
        [ -z "$_name" ] && continue
        if [ "$_type" = "$REGISTRY_PARENT_TYPE" ]; then
            # Parent root (#265): groups instances; not a git repo itself.
            _INSTANCES="$(registry_instances "${MAIN_ROOT:-$ROOT_DIR}" "$_name" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
            if [ ! -d "$_path" ]; then
                check_warn "parent root '$_name' registered but directory missing: $_path"
            elif [ -z "$_INSTANCES" ]; then
                check_warn "parent root '$_name' has no instances (add parent=$_name to its instances)"
            else
                check_pass "parent root '$_name' at $_path ($_INSTANCES)"
            fi
            # Nothing reads a parent's settings file (issue #332): the
            # adapter resolves a parent to an instance first.
            _PF="$(project_file_path "${MAIN_ROOT:-$ROOT_DIR}" "$_name")"
            if [ -e "$_PF" ] || [ -L "$_PF" ]; then
                check_warn "parent root '$_name' has a settings file .agent/projects.d/$_name, which nothing reads: settings belong to its instances (${_INSTANCES:-none registered}) (run: .agent/scripts/project_setting.sh check $_name)"
            fi
            continue
        fi
        if [ -d "$_path" ] && git -C "$_path" rev-parse --git-dir &>/dev/null; then
            check_pass "project '$_name' ($_type) checked out"
        else
            check_warn "project '$_name' registered but not checked out at $_path"
        fi
        # Its settings file, .agent/projects.d/<name> (issue #332): a
        # malformed or refused file stops every adapter verb for the project.
        _PF_RC=0
        project_records_check "${MAIN_ROOT:-$ROOT_DIR}" "$_name" >/dev/null 2>&1 || _PF_RC=$?
        if [ "$_PF_RC" -eq 2 ]; then
            check_fail "project '$_name': settings file .agent/projects.d/$_name is invalid (run: .agent/scripts/project_setting.sh check $_name)"
            ((FAILED_CHECKS++))
        elif [ "$_PF_RC" -eq 3 ]; then
            check_warn "project '$_name': records settings in .agent/projects.d/$_name are valid but not yet honoured ($PROJECT_RECORDS_LOOKUP_ISSUE)"
        fi
    done <<< "$REGISTRY_ENTRIES"
fi
# A settings file whose project is not registered is read by nothing. Also
# checked with no project registered (then every file is an orphan), but
# not when the registry is malformed: its names are unknown.
if [ "$REGISTRY_OK" -eq 1 ]; then
    for _pf in "${MAIN_ROOT:-$ROOT_DIR}"/.agent/projects.d/*; do
        [ -f "$_pf" ] || continue
        _pfname="$(basename "$_pf")"
        # A <name>.sh is a retired command config (issue #265 part 4), not a
        # settings file: the stale-shape report names it.
        [[ "$_pfname" == *.sh ]] && continue
        # Fixed-string whole-line match: a name may contain '.', and a
        # file name may start with '-'.
        if ! grep -qxF -- "$_pfname" <<< "$(cut -f1 <<< "$REGISTRY_ENTRIES")"; then
            check_warn "settings file .agent/projects.d/$(basename "$_pf") belongs to no registered project"
        fi
    done
fi
# Retired shapes still on disk (issue #265 part 4): the same report make
# validate prints, read from the main checkout, as warnings.
while IFS= read -r _stale; do
    [ -n "$_stale" ] && check_warn "retired shape: $_stale"
done < <(registry_stale_report "$(registry_main_checkout "$ROOT_DIR")")

# Configuration validation
if [ -f "$SCRIPT_DIR/validate_workspace.py" ]; then
    if python3 "$SCRIPT_DIR/validate_workspace.py" &>/dev/null; then
        check_pass "Workspace configuration valid"
    else
        check_warn "Workspace configuration issue. Run: make validate"
    fi
fi

# Lock status
LOCK_FILE="$ROOT_DIR/.agent/scratchpad/workspace.lock"
if [ -f "$LOCK_FILE" ]; then
    check_warn "Workspace is LOCKED (run: make unlock)"
else
    check_pass "Workspace is unlocked"
fi

# Git status (workspace repo)
cd "$ROOT_DIR" || exit
if git rev-parse --git-dir > /dev/null 2>&1; then
    BRANCH=$(git branch --show-current)
    if [ -n "$(git status --porcelain)" ]; then
        check_warn "Workspace repo has uncommitted changes (branch: $BRANCH)"
    else
        check_pass "Workspace repo is clean (branch: $BRANCH)"
    fi
fi

echo ""
if [ $FAILED_CHECKS -eq 0 ]; then
    echo -e "  ${GREEN}All critical checks passed.${NC}"
else
    echo -e "  ${RED}$FAILED_CHECKS critical check(s) failed.${NC}"
fi
echo ""

#######################################
# SECTION: SYNC REPOSITORIES
#######################################

if [ "$SKIP_SYNC" = false ]; then
    SECTION=$((SECTION + 1))
    echo "## $SECTION. Syncing Repositories"
    echo ""

    echo -n "Syncing workspace repository... "
    if git -C "$ROOT_DIR" fetch --quiet 2>/dev/null; then
        echo "✅"
    else
        echo "⚠️ (fetch failed)"
    fi

    if [ -n "${REGISTRY_ENTRIES:-}" ]; then
        while IFS=$'\t' read -r _name _type _path; do
            [ -z "$_name" ] && continue
            [ -d "$_path" ] && git -C "$_path" rev-parse --git-dir &>/dev/null || continue
            echo -n "Syncing project ($_name)... "
            if git -C "$_path" fetch --quiet 2>/dev/null; then
                echo "✅"
            else
                echo "⚠️ (fetch failed)"
            fi
        done <<< "$REGISTRY_ENTRIES"
    fi

    echo ""
fi

#######################################
# SECTION: REPOSITORY STATUS
#######################################

SECTION=$((SECTION + 1))
echo "## $SECTION. Repository Status"
echo ""

# Workspace repository
echo "### Workspace Repository"
cd "$ROOT_DIR" || exit
if [ -n "$(git status --porcelain)" ]; then
    echo "- **Status**: ⚠️ Modified"
    echo "- **Branch**: $(git branch --show-current)"
    echo ""
    echo "**Modified Files:**"
    echo '```'
    git status --short
    echo '```'
else
    echo "- **Status**: ✅ Clean"
    echo "- **Branch**: $(git branch --show-current)"
fi
echo ""

# Project repositories: the registered projects below; with none, why.
if [ -z "${REGISTRY_ENTRIES:-}" ]; then
    echo "### Project Repositories"
    if [ "${NO_REGISTRY_HERE:-0}" -eq 1 ]; then
        echo "- **Status**: ⚠️ No registry found from this linked worktree; run it from the main checkout"
    elif [ "${NONE_REGISTERED:-0}" -eq 1 ]; then
        echo "- **Status**: ⚠️ No project is registered. Register one: .agent/scripts/register_project.sh <path>"
    elif [ "${REGISTRY_OK:-1}" -eq 0 ]; then
        echo "- **Status**: ⚠️ projects.local has malformed entries (see the checks above)"
    else
        echo "- **Status**: no project is registered in ${MAIN_ROOT:-$ROOT_DIR}/.agent/projects.local"
    fi
    echo ""
fi

# Registered projects (issue #227)
if [ -n "${REGISTRY_ENTRIES:-}" ]; then
    echo "### Registered Projects"
    while IFS=$'\t' read -r _name _type _path; do
        [ -z "$_name" ] && continue
        echo "#### $_name ($_type)"
        if [ "$_type" = "$REGISTRY_PARENT_TYPE" ]; then
            echo "- **Parent root**: $_path"
            echo "- **Instances**: $(registry_instances "${MAIN_ROOT:-$ROOT_DIR}" "$_name" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
            continue
        fi
        if [ -d "$_path" ] && git -C "$_path" rev-parse --git-dir &>/dev/null; then
            _BRANCH=$(git -C "$_path" branch --show-current 2>/dev/null || echo "detached HEAD")
            _REMOTE=$(git -C "$_path" remote get-url origin 2>/dev/null || echo "(no remote)")
            if [ -n "$(git -C "$_path" status --porcelain 2>/dev/null)" ]; then
                echo "- **Status**: ⚠️ Modified"
            else
                echo "- **Status**: ✅ Clean"
            fi
            echo "- **Branch**: $_BRANCH"
            echo "- **Remote**: $_REMOTE"
            echo "- **Path**: $_path"
        else
            echo "- **Status**: ⚠️ Not checked out ($_path)"
        fi
        echo ""
    done <<< "$REGISTRY_ENTRIES"
fi

echo "---"
echo ""

#######################################
# SECTION: ACTIVE WORKTREES
#######################################

SECTION=$((SECTION + 1))
echo "## $SECTION. Active Worktrees"
echo ""

WORKTREE_SCRIPT="$SCRIPT_DIR/worktree_list.sh"
if [ -x "$WORKTREE_SCRIPT" ]; then
    # Workspace worktrees, without the main checkout and without one in the
    # retired .workspace-worktrees/ (issue #265 part 4: counted in no total;
    # worktree_list.sh shows it as [retired], so it is listed below).
    _WT_LINES="$(git -C "$ROOT_DIR" worktree list 2>/dev/null | grep -v "(bare)" | grep -vF "$ROOT_DIR " || true)"
    WT_COUNT=$(grep -vcF "/.workspace-worktrees/" <<< "$_WT_LINES" || true)
    [ -n "$_WT_LINES" ] || WT_COUNT=0
    RETIRED_WT_COUNT=$(grep -cF "/.workspace-worktrees/" <<< "$_WT_LINES" || true)
    # Also count project worktrees: every registered non-parent root's
    # worktree dir (#265; the retired worktrees/project/<name>/ and
    # project/worktrees/ shapes are not counted).
    PROJ_WT_COUNT="$(wt_count_project_worktrees "${MAIN_ROOT:-$ROOT_DIR}")"
    if [ "$WT_COUNT" -gt 0 ] || [ "$PROJ_WT_COUNT" -gt 0 ] || [ "$RETIRED_WT_COUNT" -gt 0 ]; then
        # Each entry's header line and its indented lines; a header kind
        # left out here would leave its lines under the previous entry.
        "$WORKTREE_SCRIPT" 2>/dev/null | grep -E "^(\[main\]|\[workspace\]|\[project\]|\[retired\]|  )" || true
        echo ""
    else
        echo "No active worktrees."
        echo ""
    fi
else
    echo "⚠️ worktree_list.sh not found"
    echo ""
fi

echo "---"
echo ""

#######################################
# SECTION: GITHUB PULL REQUESTS & ISSUES
#######################################

if [ "$SKIP_GITHUB" = false ]; then
    if ! command -v gh &> /dev/null; then
        SECTION=$((SECTION + 1))
        echo "## $SECTION. GitHub Status"
        echo ""
        echo "⚠️ **GitHub CLI (\`gh\`) not found**"
        echo "Install: \`sudo apt install gh\`, then: \`gh auth login\`"
        echo ""
    elif ! gh auth status &> /dev/null; then
        SECTION=$((SECTION + 1))
        echo "## $SECTION. GitHub Status"
        echo ""
        echo "⚠️ **GitHub CLI not authenticated**"
        echo "Run: \`gh auth login\`"
        echo ""
    elif ! command -v jq &> /dev/null; then
        SECTION=$((SECTION + 1))
        echo "## $SECTION. GitHub Status"
        echo ""
        echo "⚠️ **jq not found** (required for GitHub queries)"
        echo "Install: \`sudo apt install jq\`"
        echo ""
    else
        # Build repo list: workspace + project
        REPOS=""
        WS_REMOTE=$(cd "$ROOT_DIR" && git remote get-url origin 2>/dev/null | sed 's|git@github.com:||' | sed 's|https://github.com/||' | sed 's|\.git$||' || true)
        [ -n "$WS_REMOTE" ] && REPOS="$WS_REMOTE"

        if [ -n "${REGISTRY_ENTRIES:-}" ]; then
            while IFS=$'\t' read -r _name _type _path; do
                [ -z "$_name" ] && continue
                [ -d "$_path" ] && git -C "$_path" rev-parse --git-dir &>/dev/null || continue
                _REG_REMOTE=$(git -C "$_path" remote get-url origin 2>/dev/null | sed 's|git@github.com:||' | sed 's|https://github.com/||' | sed 's|\.git$||' || true)
                [ -n "$_REG_REMOTE" ] && REPOS=$(printf '%s\n%s' "$REPOS" "$_REG_REMOTE")
            done <<< "$REGISTRY_ENTRIES"
        fi
        REPOS=$(echo "$REPOS" | sort -u | grep -v '^$')

        # Pull Requests
        SECTION=$((SECTION + 1))
        echo "## $SECTION. GitHub Pull Requests"
        echo ""

        PR_COUNT=0
        PR_OUTPUT=""
        for repo in $REPOS; do
            [ -z "$repo" ] && continue
            prs=$(gh pr list --repo "$repo" --json number,title,url --limit 100 2>/dev/null || echo "[]")
            if [ -n "$prs" ] && [ "$prs" != "[]" ]; then
                while read -r pr_line; do
                    [ -z "$pr_line" ] && continue
                    number=$(echo "$pr_line" | jq -r '.number')
                    title=$(echo "$pr_line" | jq -r '.title')
                    url=$(echo "$pr_line" | jq -r '.url')
                    [ ${#title} -gt 60 ] && title="${title:0:57}..."
                    repo_name=$(basename "$repo")
                    PR_OUTPUT+="| $repo_name | [#$number]($url) | $title |"$'\n'
                    PR_COUNT=$((PR_COUNT + 1))
                done < <(echo "$prs" | jq -c '.[]' 2>/dev/null)
            fi
        done

        if [ $PR_COUNT -gt 0 ]; then
            echo "| Repository | PR | Title |"
            echo "|------------|-----|-------|"
            printf '%s\n' "$PR_OUTPUT"
            echo "**Total Open PRs**: $PR_COUNT"
        else
            echo "✅ No open pull requests"
        fi
        echo ""

        # Issues
        SECTION=$((SECTION + 1))
        echo "## $SECTION. GitHub Issues"
        echo ""

        ISSUE_COUNT=0
        ISSUE_OUTPUT=""
        for repo in $REPOS; do
            [ -z "$repo" ] && continue
            count=$(issue_count_open --repo "$repo" --root "$MAIN_ROOT")
            [[ "$count" =~ ^[0-9]+$ ]] || count=0
            if [ "$count" -gt 0 ]; then
                repo_name=$(basename "$repo")
                issue_url="https://github.com/$repo/issues"
                ISSUE_OUTPUT+="| [$repo_name]($issue_url) | $count |"$'\n'
                ISSUE_COUNT=$((ISSUE_COUNT + count))
            fi
        done

        if [ ${#ISSUE_OUTPUT} -gt 0 ]; then
            echo "| Repository | Open Issues |"
            echo "|------------|-------------|"
            printf '%s\n' "$ISSUE_OUTPUT"
            echo "**Total Open Issues**: $ISSUE_COUNT"
        else
            echo "✅ No open issues"
        fi
        echo ""
    fi

    echo "---"
    echo ""
fi

#######################################
# DONE
#######################################

echo "✅ **Dashboard complete**"
