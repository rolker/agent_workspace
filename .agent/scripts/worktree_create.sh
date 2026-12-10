#!/bin/bash
# .agent/scripts/worktree_create.sh
# Summary: Create an isolated worktree for an issue or an allowlisted skill (workspace, project or package worktree)
#
# Usage:
#   ./worktree_create.sh --issue <number> --type workspace|project [--branch <name>] [--plan-file <path>]
#   ./worktree_create.sh --issue <owner/repo#N> --type project --layer <l> --package-repos <a,b> [--base <branch>]
#   ./worktree_create.sh --skill <name> --type workspace
#   ./worktree_create.sh --skill <name> --type project --project <name>
#   ./worktree_create.sh --issue <N|owner/repo#N> --type <t> --backport <base> [...]
#
# Backport worktrees (issue 520): --backport <base> makes the worktree a
# merged fix of the issue is carried to a second branch <base> of the same
# repository in. backport.sh is its one caller in the review loop (it
# checks the source pull request, picks its commits and writes the
# `## Backport` entry); /start-task does not take it. Branch
# feature/issue-<N>-backport-<base>, a form reserved for backports (a
# --branch of that form without --backport is refused), started from
# origin/<base>, fetched now (origin lacking it or not answering stops
# creation, also with --allow-unverified-branch); directory the ordinary
# one plus -backport-<slug> (<slug>: <base> lower-cased, every / as ~,
# wt_backport_slug, the records folder's rule). Refused: with --skill,
# --parent-issue, --workflow, --plan-file or --branch; a --base other than
# <base>; a backport branch that already exists locally or on origin (a
# backport is made fresh; backport.sh says what to do with one that
# exists); a <base> that differs only in case from an existing backport
# branch's base or worktree's (the two would share one directory and one
# records folder), naming the existing one. A package worktree (--layer) keeps only the owning
# repository's entry, renamed to the backport branch (--package-repos
# naming any other repository is refused; a sibling's adapter branch would
# collide with the ordinary worktree's, and a backport is checked by CI,
# not a local build against siblings), and its header records base=<base>
# and backport=<base>. The ordinary issue lookups skip a backport worktree;
# worktree_enter.sh, worktree_remove.sh and dispatch_phase.sh find it with
# --backport <base>.
#
# Worktree Types:
#   workspace - For infrastructure work (.agent/, docs/, skills/)
#               Created in: worktrees/workspace/issue-<slug>-<N>/
#               Git worktree of the workspace repo
#
#   project   - For changes to a project repo
#               Created in: <registered root>/worktrees/issue-<slug>-<N>/
#               (or its worktrees= override); only a registered project
#               has worktrees (#265 part 4)
#               Git worktree of the project repo
#               Draft PRs target the project repo (-R <project-remote>)
#
# Skill worktrees (--skill, no issue): branch skill/<name>-<timestamp>.
# Types per skill (skill_worktree_types): research and inspiration-tracker
# take --type workspace for the workspace and --type project for a project
# (issue 728); onboard-project takes --type project only.
# With --type project the worktree is of one repository alone, the
# adapter's worktree_repos manifest being keyed to an issue, so it is not
# asked: for onboard-project (a project that uses no issues, #332) the
# project root's own repository, and a root that is not the top of a git
# repository is refused; for research and inspiration-tracker the
# project's home repository (records_home_root, issue 726: the root's own
# repository when the root is one and home_repo names no other), so a
# root that is not a git repository works when home_repo is set, and a
# refusal of the home lookup (naming home_repo) stops creation before
# anything is made. The origin, its GitHub slug and the draft PR's target
# are then the home repository's; the worktree still goes under the
# root's worktrees/ (or worktrees=), named by the project, so
# worktree_enter.sh and worktree_remove.sh --skill find it as before, and
# the root's own exclusion of that folder (wt_ensure_exclusion) is
# unchanged.
#
# Checks before anything is made: a project root need only be a directory,
# but each repo the worktree is made of must be the top of a git repository
# (not a directory inside an enclosing one); a single-repository project's
# one repo is its root, refused as "project checkout is not a git
# repository", checked before the issue lookup and any `gh` call, and a bare
# --issue from such a root is not looked up (issue 503). A bare --issue for
# a project whose origin is not on GitHub, or which has no origin, is not
# looked up either (no `gh issue view`, no `gh pr view`); the worktree is
# made and a note says why (issue 428).
#
# Base branch (issue 429): a package worktree's new owning branch starts
# from --base <branch> (with --layer), else the project's pin of the owning
# repository (_pr_base.sh); neither giving a branch refuses before anything
# is made. It starts from origin/<base>, fetched now, untracked, or creation
# stops (also with --allow-unverified-branch). With --parent-issue the pin
# is not read: the branch starts from the parent's branch, recorded as the
# base when found. An owning branch that already exists needs --base naming
# where it started (wt_check_named_base: origin has it and the branch shares
# history with it), else creation refuses and rolls back; with
# --parent-issue it is accepted with no base= recorded and a note, and
# `dispatch_phase.sh base --base <branch>` records one later. The
# .worktree-repos header records base=, and distro= from the adapter's
# session_distro, asked first from the calling directory so a refusal comes
# before anything is made (issue 503 part 3). Refused combinations: --base
# with --parent-issue, --branch with --layer, and an empty or invalid --base
# (wt_valid_branch_name).
#
# Root (issue 585): the workspace root is the main checkout git names for
# the script's location (wt_main_root in _worktree_helpers.sh), also when it
# runs as the copy inside a linked worktree, so the new worktree goes where
# the main checkout keeps them and the main checkout's registry is read.
# Where there is no such checkout (not the top of a git checkout; a linked
# worktree whose main checkout git does not name; a folder git cannot
# confirm is its own main checkout; a main checkout without the workspace
# scripts) it refuses, exit 1, with git's own error line where git failed,
# before any git write or `gh` call. The four worktree scripts share this
# root and then run the user-tier guard registry_require_root. Run as a
# worktree's copy it reads --workflow files from the main checkout and calls
# the main checkout's project-type adapter (also through _pr_base.sh), so a
# branch's own changes to those are not used through its copy.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The directory this script was called from. Every adapter call for one
# worktree comes from it: the calls made before the `cd "$ROOT_DIR"` below
# run in it, and the one after passes it with the dispatcher's --from, so
# a type that reads the calling directory reads the same one each time.
CALLER_DIR="$PWD"

source "$SCRIPT_DIR/_worktree_helpers.sh"
source "$SCRIPT_DIR/_issue_helpers.sh"
source "$SCRIPT_DIR/_project_registry.sh"

# A repository named by GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE or
# GIT_COMMON_DIR in the caller's environment would make every `git -C <dir>`
# below answer for that repository instead of <dir>, so worktrees would be
# made, listed or removed in it (issue 585). This script runs as a process
# of its own, so they are dropped for it alone.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

# The workspace's main checkout, found from this script's location (also
# when this is the copy inside a linked worktree); a refusal stops here,
# before any git or gh call (issue 585).
ROOT_DIR="$(wt_main_root "$SCRIPT_DIR" worktree_create.sh)" || exit 1

# ---------------------------------------------------- user-tier guard (#265) ---
# This script is promoted to the user tier (.agent/user_tier_scripts.txt), so
# it can be invoked from any cwd on the machine. Refuse outside the workspace
# checkout and outside every registered project root, BEFORE any git/gh call,
# so a stray invocation in an unrelated repo touches nothing. See
# docs/decisions/0016-session-roots-and-the-user-tier.md.
registry_require_root "$ROOT_DIR" || exit 1

# ADR-0012: a package worktree names its layer and package repos
# explicitly; --issue must then be the qualified owner/repo#N form so
# worktree_repos can tell the issue's own repo from its siblings.
LAYER=""
PACKAGE_REPOS=""

# Look up <want> on origin for the new branch <new> (<want> is <new>
# itself or its parent), never prompting and bounded by WT_FETCH_TIMEOUT
# (wt_lookup_for_new_branch, #323). Status 0 present (origin/<want> is
# current), 1 absent (WT_FETCH_OUTCOME and WT_FETCH_REASON say which and
# why); when origin cannot tell, creation stops here (exit 1, before
# anything is made, the reason on stderr) rather than start a branch that
# could diverge from one origin has, unless --allow-unverified-branch.
# Usage: fetch_remote_branch <repo> <want> <new>
fetch_remote_branch() {
    local rc=0
    wt_lookup_for_new_branch "$1" "$2" "$3" || rc=$?
    [ "$rc" -eq 2 ] && exit 1
    return "$rc"
}

# After a failed wt_add_new_branch of the workspace path (#323), as
# _wt_add_repo does. Only what this run made is undone: status 1 says this
# run made the branch, so remove it, with a worktree left on it (only one
# on that branch is ours), and report a branch that cannot be deleted;
# status 2 says it made nothing (another run may have created the branch
# meanwhile), so nothing is touched. Then exit 1.
# Usage: wt_add_new_branch ... || undo_new_branch_checkout $? <start point>
undo_new_branch_checkout() {
    echo "ERROR: could not check out a new '$BRANCH_NAME' from $2 at $WORKTREE_DIR" >&2
    [ "$1" -eq 1 ] || exit 1
    if [ "$(git -C "$WORKTREE_DIR" symbolic-ref -q HEAD 2>/dev/null)" = "refs/heads/$BRANCH_NAME" ]; then
        git -C "$ROOT_DIR" worktree remove --force "$WORKTREE_DIR" >/dev/null 2>&1 || true
    fi
    if git -C "$ROOT_DIR" show-ref --verify --quiet "refs/heads/$BRANCH_NAME"; then
        if git -C "$ROOT_DIR" branch -D "$BRANCH_NAME" >/dev/null 2>&1; then
            echo "  The branch '$BRANCH_NAME' made for it was removed again." >&2
        else
            echo "  WARNING: the branch '$BRANCH_NAME' made for it is left in $ROOT_DIR; remove it with: git -C $ROOT_DIR branch -D $BRANCH_NAME" >&2
        fi
    fi
    exit 1
}

# An existing branch's parent sets only the draft PR's base (#323): found
# locally or on origin, the PR targets it (PARENT_BRANCH_FOUND=true); any
# other lookup outcome is said with its reason, never taken as "no parent"
# in silence. For the workspace and the project types alike.
# Usage: check_existing_branch_parent <repo>
check_existing_branch_parent() {
    local repo="$1"
    if git -C "$repo" show-ref --verify --quiet "refs/heads/$PARENT_BRANCH" || \
       git -C "$repo" show-ref --verify --quiet "refs/remotes/origin/$PARENT_BRANCH"; then
        PARENT_BRANCH_FOUND=true
        return 0
    fi
    wt_fetch_named_branch "$repo" "$PARENT_BRANCH" || true
    case "$WT_FETCH_OUTCOME" in
        present)
            PARENT_BRANCH_FOUND=true
            ;;
        absent)
            echo "WARNING: parent branch '$PARENT_BRANCH' is neither local nor on origin ($WT_FETCH_REASON); a draft PR that --plan-file opens here targets the default branch. Once '$PARENT_BRANCH' is on origin, retarget it with: gh pr edit --base $PARENT_BRANCH" >&2
            ;;
        *)
            echo "WARNING: cannot tell whether origin has parent branch '$PARENT_BRANCH': $WT_FETCH_REASON. A draft PR that --plan-file opens here targets the default branch; if origin has '$PARENT_BRANCH', retarget it with: gh pr edit --base $PARENT_BRANCH" >&2
            ;;
    esac
    return 0
}

# extract_gh_slug is provided by _issue_helpers.sh (sourced above)

# Defaults
ISSUE_NUM=""
SKILL_NAME=""
WORKTREE_TYPE=""
BRANCH_NAME=""
REPO_SLUG=""
PROJECT_REPO=""
PLAN_FILE=""
PARENT_ISSUE_NUM=""
# --base <branch> (issue 429): a package worktree's base branch, the one
# the owning repository's pull request targets. Without it the base is the
# project's pin of the owning repository (pr_base_for); a package worktree
# with an owning entry always has one. The owning entry's new branch
# starts from origin's copy of it (_wt_add_repo's strict start path) and
# the manifest header records it as base=; for an owning branch that
# already existed only a --base given by name is recorded, after
# wt_check_named_base. With --parent-issue the pin is not read (the branch
# starts from the parent's). run-issue passes what
# `dispatch_phase.sh base` printed (the project's pin, or the owner's
# --base override).
BASE_BRANCH=""
# --backport <base> (issue 520): see the header.
BACKPORT_BASE=""
WORKFLOW=""
PRINT_PATH_ONLY=false
# --allow-unverified-branch: start a new branch even when origin cannot
# tell whether it has it (wt_lookup_for_new_branch). Set here, so an
# environment value does not apply it unasked. Read by the helpers in
# _worktree_helpers.sh (wt_lookup_for_new_branch).
# shellcheck disable=SC2034
WT_ALLOW_UNVERIFIED_BRANCH=false
# A skill branch name minted this run (timestamped): origin cannot have it,
# so neither this script nor _wt_add_repo asks origin about it.
WT_MINTED_BRANCH=""

# Pre-scan for --print-path-only so quiet-mode redirection activates BEFORE
# the main argument parser runs. Without this, parse-time errors (unknown
# flag, missing required value) would leak to stdout and pollute the path
# channel. The flag is still consumed by the main parse loop below — this
# pre-scan only handles the redirect side-effect.
for _arg in "$@"; do
    if [ "$_arg" = "--print-path-only" ]; then
        PRINT_PATH_ONLY=true
        exec 3>&1
        exec 1>&2
        break
    fi
done
unset _arg

# Skills allowed to create worktrees without a GitHub issue: ALLOWED_SKILLS,
# is_allowed_skill, skill_worktree_types, skill_worktree_type_ok and
# skill_uses_home_repo come from _worktree_helpers.sh
# (the one list, shared with merge_pr.sh's skill-branch classifier, issue 478).

show_usage() {
    echo "Usage: $0 (--issue <number> | --skill <name>) --type workspace|project [options]"
    echo ""
    echo "Options:"
    echo "  --issue <number>      Issue number (required, unless --skill is used)"
    echo "  --skill <name>        Skill name (alternative to --issue; allowed: ${ALLOWED_SKILLS[*]})"
    echo "  --type <type>         Worktree type: 'workspace' or 'project' (required)"
    echo "  --project <name>      Registered project name from .agent/projects.local (alias: --repo)"
    echo "                        (--type project only; default: the registered root the"
    echo "                        current directory is in, else the single registered project)"
    echo "  --repo-slug <slug>    Repository slug for naming (auto-detected if not provided)"
    echo "  --layer <name>        Layer to worktree (ros2_colcon package worktrees; requires"
    echo "                        --package-repos and a qualified --issue owner/repo#N)"
    echo "  --package-repos <a,b> Comma-separated package-repo directory names to worktree"
    echo "                        (requires --layer)"
    echo "  --branch <name>       Custom branch name (default: feature/issue-<N>)"
    echo "  --parent-issue <N>    Parent issue number; branches from parent's feature branch"
    echo "  --base <branch>       Package worktrees only (with --layer): the owning repository's"
    echo "                        base branch; without it, the project's pin of that repository"
    echo "                        (adapter repo_pin), and a pin that is no branch refuses. Its new"
    echo "                        branch starts from origin/<branch> (never the local copy, never"
    echo "                        origin's default branch); creation stops when origin lacks it or"
    echo "                        does not answer, also with --allow-unverified-branch. An owning"
    echo "                        branch that already exists needs --base naming where it started"
    echo "                        (checked: on origin, history in common). Recorded as base= in"
    echo "                        .worktree-repos. Not with --parent-issue (the parent's branch is"
    echo "                        the start then; an owning branch that already exists is accepted"
    echo "                        with no base= recorded, and dispatch_phase.sh base --base <branch>"
    echo "                        records one later)"
    echo "  --backport <base>     A backport worktree (backport.sh's): branch"
    echo "                        feature/issue-<N>-backport-<base> from origin/<base>, directory"
    echo "                        <ordinary name>-backport-<slug>; see the header"
    echo "  --plan-file <path>    Path to approved plan file; creates draft PR (a relative path is"
    echo "                        relative to the directory the script is run from)"
    echo "  --workflow <name>     Workflow template; initializes progress.md (e.g., collaborative)"
    echo "  --print-path-only     Suppress all stdout except the final worktree path on success"
    echo "                        (errors go to stderr; exit code reflects success/failure)"
    echo "  --allow-unverified-branch"
    echo "                        Start a new branch even when origin cannot be asked whether"
    echo "                        it has that branch or its parent (offline); without it,"
    echo "                        creation stops there"
    echo ""
    echo "Examples:"
    echo "  $0 --issue 123 --type workspace"
    echo "  $0 --issue 123 --type project --workflow collaborative"
    echo "  $0 --skill research --type workspace"
    echo "  $0 --skill research --type project --project <name>"
    echo "  WT=\$($0 --issue 123 --type workspace --print-path-only)"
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
                echo "Error: --skill requires a skill name"
                show_usage
                exit 1
            fi
            SKILL_NAME="$2"
            shift 2
            ;;
        --type)
            WORKTREE_TYPE="$2"
            shift 2
            ;;
        --project|--repo)
            if [[ -z "${2:-}" || "$2" == -* ]]; then
                echo "Error: --project requires a project name"
                show_usage
                exit 1
            fi
            PROJECT_REPO="$2"
            shift 2
            ;;
        --repo-slug)
            REPO_SLUG="$2"
            shift 2
            ;;
        --layer)
            if [[ -z "${2:-}" || "$2" == -* ]]; then
                echo "Error: --layer requires a layer name"
                exit 1
            fi
            LAYER="$2"
            shift 2
            ;;
        --package-repos)
            if [[ -z "${2:-}" || "$2" == -* ]]; then
                echo "Error: --package-repos requires a comma-separated list of repo names"
                exit 1
            fi
            PACKAGE_REPOS="$2"
            shift 2
            ;;
        --branch)
            BRANCH_NAME="$2"
            shift 2
            ;;
        --parent-issue)
            if [[ -z "${2:-}" || "$2" == -* ]]; then
                echo "Error: --parent-issue requires an issue number"
                exit 1
            fi
            if ! [[ "$2" =~ ^[0-9]+$ ]]; then
                echo "Error: --parent-issue value must be a number, got '$2'"
                exit 1
            fi
            PARENT_ISSUE_NUM="$2"
            shift 2
            ;;
        --base)
            if [[ $# -lt 2 || -z "$2" ]]; then
                echo "Error: --base requires a branch name"
                exit 1
            fi
            if ! wt_valid_branch_name "$2"; then
                echo "Error: --base '$2' is not a valid branch name"
                exit 1
            fi
            BASE_BRANCH="$2"
            shift 2
            ;;
        --backport)
            if [[ $# -lt 2 || -z "$2" ]]; then
                echo "Error: --backport requires a branch name"
                exit 1
            fi
            if ! wt_valid_branch_name "$2" || [[ "$2" == *[[:space:]]* ]]; then
                echo "Error: --backport '$2' is not a valid branch name"
                exit 1
            fi
            BACKPORT_BASE="$2"
            shift 2
            ;;
        --plan-file)
            PLAN_FILE="$2"
            # A relative path is relative to the caller's directory: made
            # absolute here, before the script changes directory (the plan
            # is read later from ROOT_DIR and from inside the worktree).
            [[ -z "$PLAN_FILE" || "$PLAN_FILE" == /* ]] || PLAN_FILE="$CALLER_DIR/$PLAN_FILE"
            shift 2
            ;;
        --workflow)
            if [[ -z "${2:-}" || "$2" == -* ]]; then
                echo "Error: --workflow requires a workflow name"
                show_usage
                exit 1
            fi
            WORKFLOW="$2"
            shift 2
            ;;
        --print-path-only)
            PRINT_PATH_ONLY=true
            shift
            ;;
        --allow-unverified-branch)
            # shellcheck disable=SC2034  # read by _worktree_helpers.sh
            WT_ALLOW_UNVERIFIED_BRANCH=true
            shift
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        *)
            echo "Error: Unknown option $1"
            show_usage
            exit 1
            ;;
    esac
done

# (Quiet-mode redirect was set up by the pre-scan above, before parsing.)

# Validate --issue XOR --skill
if [ -n "$ISSUE_NUM" ] && [ -n "$SKILL_NAME" ]; then
    echo "Error: --issue and --skill are mutually exclusive"
    exit 1
fi
if [ -z "$ISSUE_NUM" ] && [ -z "$SKILL_NAME" ]; then
    echo "Error: either --issue or --skill is required"
    show_usage
    exit 1
fi
if [ -n "$SKILL_NAME" ] && [ -n "$PARENT_ISSUE_NUM" ]; then
    echo "Error: --parent-issue cannot be used with --skill"
    exit 1
fi
# A base and a parent would be two start points for one branch: a package
# issue's branch starts from its base (the pin), a sub-issue's from its
# parent's branch.
if [ -n "$BASE_BRANCH" ] && [ -n "$PARENT_ISSUE_NUM" ]; then
    echo "Error: --base cannot be used with --parent-issue (each names the branch's start point)"
    exit 1
fi

# A backport worktree (issue 520): its branch and start point are fixed by
# --backport, so nothing else may name them; and the branch form is
# reserved, so it is not made by --branch alone.
if [ -n "$BACKPORT_BASE" ]; then
    if [ -z "$ISSUE_NUM" ]; then
        echo "Error: --backport needs --issue (a backport carries an issue's merged fix)"
        exit 1
    fi
    _bp_conflict=""
    [ -n "$PARENT_ISSUE_NUM" ] && _bp_conflict="--parent-issue"
    [ -n "$WORKFLOW" ] && _bp_conflict="--workflow"
    [ -n "$PLAN_FILE" ] && _bp_conflict="--plan-file"
    [ -n "$BRANCH_NAME" ] && _bp_conflict="--branch"
    if [ -n "$_bp_conflict" ]; then
        echo "Error: --backport cannot be used with $_bp_conflict (a backport branch is feature/issue-<N>-backport-<base>, started from origin/<base>; backport.sh writes its records and opens its pull request)"
        exit 1
    fi
    unset _bp_conflict
    if [ -n "$BASE_BRANCH" ] && [ "$BASE_BRANCH" != "$BACKPORT_BASE" ]; then
        echo "Error: --base $BASE_BRANCH differs from --backport $BACKPORT_BASE: a backport's branch starts from and targets its backport base"
        exit 1
    fi
    # The base comes from --backport; a --base naming the same branch is
    # dropped here so the package-only check below does not refuse it.
    BASE_BRANCH=""
elif [ -n "$BRANCH_NAME" ] && wt_branch_backport_base "$BRANCH_NAME" >/dev/null; then
    echo "Error: --branch $BRANCH_NAME has the form feature/issue-<N>-backport-<base>, which is reserved for backport worktrees; backport.sh makes those (worktree_create.sh --backport <base>)"
    exit 1
fi

# Validate skill against allowlist
if [ -n "$SKILL_NAME" ]; then
    if ! is_allowed_skill "$SKILL_NAME"; then
        echo "Error: Skill '$SKILL_NAME' is not in the allowlist"
        echo "Allowed skills: ${ALLOWED_SKILLS[*]}"
        exit 1
    fi
    # Generate synthetic ID with timestamp + collision-resistant suffix
    _SKILL_TS=$(date +"%Y%m%d-%H%M%S")
    _SKILL_NANO=$(date +"%N" 2>/dev/null)
    if [ -z "$_SKILL_NANO" ] || [ "$_SKILL_NANO" = "N" ] || [ "$_SKILL_NANO" = "%N" ]; then
        _SKILL_NANO=$RANDOM
    fi
    SYNTHETIC_ID="${SKILL_NAME}-${_SKILL_TS}-${_SKILL_NANO}"
    unset _SKILL_TS _SKILL_NANO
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

# Validate worktree type (required)
if [ -z "$WORKTREE_TYPE" ]; then
    echo "Error: --type is required (workspace or project)"
    show_usage
    exit 1
fi
if [ "$WORKTREE_TYPE" = "layer" ]; then
    echo "Error: --type layer no longer exists."
    echo "Use: --type project --layer <name> --package-repos <a,b> --issue owner/repo#N"
    exit 1
fi
if [ "$WORKTREE_TYPE" != "workspace" ] && [ "$WORKTREE_TYPE" != "project" ]; then
    echo "Error: --type must be 'workspace' or 'project'"
    exit 1
fi
if [ -n "$SKILL_NAME" ] && ! skill_worktree_type_ok "$SKILL_NAME" "$WORKTREE_TYPE"; then
    echo "Error: --skill $SKILL_NAME is for --type $(skill_worktree_types "$SKILL_NAME" | sed 's/ / or --type /g') worktrees, not --type $WORKTREE_TYPE"
    exit 1
fi

# --- Qualified --issue (owner/repo#N), and --layer/--package-repos gating ---
# ADR-0012: nothing about a package worktree is inferred. A qualified
# --issue is required whenever --layer/--package-repos are used (so
# worktree_repos can tell the issue's own repo from its siblings); a bare
# number is otherwise accepted unchanged (workspace worktrees, legacy
# single-repo project worktrees).
ISSUE_REF="$ISSUE_NUM"
ISSUE_OWNER_REPO=""
if [ -n "$ISSUE_NUM" ] && [[ "$ISSUE_NUM" == *#* ]]; then
    if [[ "$ISSUE_NUM" =~ ^([^/#]+/[^/#]+)#([0-9]+)$ ]]; then
        ISSUE_OWNER_REPO="${BASH_REMATCH[1]}"
        ISSUE_REF="$ISSUE_NUM"
        ISSUE_NUM="${BASH_REMATCH[2]}"
    else
        echo "Error: qualified --issue must be owner/repo#N, got '$ISSUE_NUM'"
        exit 1
    fi
fi
if [ -n "$LAYER" ] || [ -n "$PACKAGE_REPOS" ]; then
    if [ "$WORKTREE_TYPE" != "project" ]; then
        echo "Error: --layer/--package-repos are only valid with --type project"
        exit 1
    fi
    if [ -z "$LAYER" ] || [ -z "$PACKAGE_REPOS" ]; then
        echo "Error: --layer and --package-repos must be given together"
        exit 1
    fi
    if [ -z "$ISSUE_OWNER_REPO" ]; then
        echo "Error: --layer/--package-repos require a qualified --issue owner/repo#N"
        exit 1
    fi
fi
if [ -n "$BASE_BRANCH" ] && [ -z "$LAYER" ]; then
    echo "Error: --base is only valid for a package worktree (--type project --layer <l> --package-repos <a,b>)"
    exit 1
fi
# --branch names the issue's branch in the one repository a worktree is of.
# In a package worktree the adapter names every repository's branch
# (feature/issue-<N> for the owning one, feature/<repo>-issue-<N> for each
# sibling), so a custom name matches no entry: the owning branch would go
# unrecognised and start from origin's default branch with no base.
if [ -n "$BRANCH_NAME" ] && [ -n "$LAYER" ]; then
    echo "Error: --branch is not valid for a package worktree (--layer): the adapter names each repository's branch (feature/issue-<N> for the repository that owns the issue), and a package worktree's owning branch must start from its base"
    exit 1
fi

# Validate workflow template if provided
if [ -n "$WORKFLOW" ]; then
    if [ -n "$SKILL_NAME" ]; then
        echo "Error: --workflow cannot be used with --skill"
        exit 1
    fi
    if ! [[ "$WORKFLOW" =~ ^[a-z0-9][a-z0-9_-]*$ ]]; then
        echo "Error: Invalid workflow name '$WORKFLOW' — must match [a-z0-9][a-z0-9_-]*"
        exit 1
    fi
    WORKFLOW_FILE="$ROOT_DIR/.agent/workflows/${WORKFLOW}.md"
    if [ ! -f "$WORKFLOW_FILE" ]; then
        echo "Error: Workflow template not found: $WORKFLOW_FILE"
        echo "Available workflows:"
        for wf in "$ROOT_DIR"/.agent/workflows/*.md; do
            [ -f "$wf" ] && [ "$(basename "$wf")" != "README.md" ] && echo "  $(basename "$wf" .md)"
        done
        exit 1
    fi
fi

if [ -n "$PROJECT_REPO" ] && [ "$WORKTREE_TYPE" != "project" ]; then
    echo "Error: --project is only valid with --type project"
    exit 1
fi

# For project type, resolve the project checkout: an explicit --project name
# from the registry, the registered root the cwd is in, or the single
# registered project (issue #227; #265 part 4 retired project/).
PROJECT_NAME=""
if [ "$WORKTREE_TYPE" == "project" ]; then
    PROJECT_DIR=""
    if [ -n "$PROJECT_REPO" ]; then
        # --project (alias: --repo)
        _RC=0
        _ENTRY="$(registry_lookup "$ROOT_DIR" "$PROJECT_REPO")" || _RC=$?
        if [ "$_RC" -ne 0 ]; then
            if [ "$_RC" -eq 1 ]; then
                echo "Error: project '$PROJECT_REPO' is not registered in $(registry_file "$ROOT_DIR")"
                _NAMES="$(registry_names "$ROOT_DIR" 2>/dev/null || true)"
                if [ -n "$_NAMES" ]; then
                    echo "Registered projects:"
                    sed 's/^/  /' <<< "$_NAMES"
                else
                    echo "  (no projects registered — register one: .agent/scripts/register_project"".sh <path>)"
                fi
            fi
            exit 1
        fi
        PROJECT_NAME="$PROJECT_REPO"
        PROJECT_DIR="$(cut -f2 <<< "$_ENTRY")"
        # A parent root (#265): use its default_instance / only instance —
        # the same resolution enter/remove apply, so the round trip holds.
        if [ "$(cut -f1 <<< "$_ENTRY")" = "$REGISTRY_PARENT_TYPE" ]; then
            PROJECT_NAME="$(registry_resolve_project_arg "$ROOT_DIR" "$PROJECT_REPO")" || exit 1
            _ENTRY="$(registry_lookup "$ROOT_DIR" "$PROJECT_NAME")" || exit 1
            PROJECT_DIR="$(cut -f2 <<< "$_ENTRY")"
            echo "Using instance '$PROJECT_NAME' of '$PROJECT_REPO' ($PROJECT_DIR)"
        fi
    else
        # No --project: the registered root the cwd is in (its hosting dir,
        # or its worktrees= dir wherever that lies: registry_resolve_session_dir),
        # else the single registered project (parent roots are not
        # candidates: their instances are, #265). Issue #265 part 4 retired
        # the project/ symlink step: a project/ checkout is never used.
        _ENTRIES=""
        _RC=0
        _CWD_ENTRY="$(registry_resolve_session_dir "$ROOT_DIR" "$PWD")" || _RC=$?
        [ "$_RC" -eq 2 ] && exit 1
        if [ "$_RC" -eq 0 ]; then
            # A cwd in a parent root selects its default/only instance.
            _CWD_NAME="$(registry_resolve_project_arg "$ROOT_DIR" "$(cut -f1 <<< "$_CWD_ENTRY")")" || exit 1
            _ENTRIES="$(printf '%s\t' "$_CWD_NAME"; registry_lookup "$ROOT_DIR" "$_CWD_NAME")" || exit 1
        else
            _ENTRIES="$(registry_entries "$ROOT_DIR")" || exit 1
            [ -n "$_ENTRIES" ] && _ENTRIES="$(awk -F'\t' -v p="$REGISTRY_PARENT_TYPE" '$2 != p' <<< "$_ENTRIES")"
        fi
        _COUNT=0
        [ -n "$_ENTRIES" ] && _COUNT="$(wc -l <<< "$_ENTRIES")"
        if [ "$_COUNT" -eq 1 ]; then
            PROJECT_NAME="$(cut -f1 <<< "$_ENTRIES")"
            PROJECT_DIR="$(cut -f3 <<< "$_ENTRIES")"
            echo "Using registered project '$PROJECT_NAME' ($PROJECT_DIR)"
        else
            # registry_no_project_message names the registration script with
            # the split-token idiom (issue #295 hub guard).
            echo "Error: $(registry_no_project_message "$ROOT_DIR" "$PWD")"
            exit 1
        fi
    fi
    # The root need only be a directory: a root holding clones need not be a
    # git repository itself (issue 503). Each repository the worktree is made
    # of is checked once the list is resolved, before anything is made; for
    # a single-repository project that is the root itself, with this message.
    if [ ! -e "$PROJECT_DIR" ]; then
        echo "Error: project root does not exist: $PROJECT_DIR"
        exit 1
    fi
    if [ ! -d "$PROJECT_DIR" ]; then
        echo "Error: project checkout is not a git repository: $PROJECT_DIR"
        [ -n "$PROJECT_NAME" ] && echo "Clone the project there or fix .agent/projects.local"
        exit 1
    fi
fi

# A package worktree's distro (issue 503 part 3): the adapter's
# session_distro, asked first and from CALLER_DIR (with --from, like
# worktree_env), so a refusal (several distros and the call in none of
# them) comes before anything is made. Its answer goes into the header as
# distro=; a type with no distro prints nothing and none is written. The
# main checkout's adapter, as for every adapter call here (issue 585; see
# resolve_worktree_repos).
SESSION_DISTRO=""
resolve_session_distro() {
    local -a sd_args=(--from "$CALLER_DIR")
    [ -n "$PROJECT_NAME" ] && sd_args+=(--project "$PROJECT_NAME")
    if ! SESSION_DISTRO="$("$ROOT_DIR/.agent/scripts/adapter" "${sd_args[@]}" session_distro)"; then
        exit 1
    fi
    if [ -n "$SESSION_DISTRO" ] && ! [[ "$SESSION_DISTRO" =~ ^[a-z0-9_]+$ ]]; then
        echo "Error: adapter session_distro printed '$SESSION_DISTRO', which is not a distro name a manifest header can hold"
        exit 1
    fi
}

# The repositories a project worktree is made of (the adapter's
# worktree_repos, ADR-0012), into REPO_LINES, each checked to be the top of
# its own git repository before any directory, branch or worktree is made,
# so a refusal leaves nothing behind. The "." entry is the project root
# itself; a plain directory inside an enclosing repository is refused, not
# taken for that enclosing repository (as the skill branch below checks).
resolve_worktree_repos() {
    [ -n "$LAYER" ] && resolve_session_distro
    WR_ADAPTER_ARGS=()
    [ -n "$PROJECT_NAME" ] && WR_ADAPTER_ARGS+=(--project "$PROJECT_NAME")
    WR_VERB_ARGS=(--issue "$ISSUE_REF")
    [ -n "$LAYER" ] && WR_VERB_ARGS+=(--layer "$LAYER")
    [ -n "$PACKAGE_REPOS" ] && WR_VERB_ARGS+=(--package-repos "$PACKAGE_REPOS")
    # The main checkout's adapter, as for every adapter call here: the
    # adapter takes its workspace root from its own location, so only that
    # copy reads the main checkout's registry when this script is the copy
    # in a linked worktree (issue 585). From the main checkout it is the
    # adapter beside this script.
    if ! REPO_LINES="$("$ROOT_DIR/.agent/scripts/adapter" "${WR_ADAPTER_ARGS[@]}" worktree_repos "${WR_VERB_ARGS[@]}")"; then
        exit 1
    fi
    if [ -z "$REPO_LINES" ]; then
        echo "Error: worktree_repos returned no repos to worktree"
        exit 1
    fi
    while IFS=$'\t' read -r WR_ORIGIN WR_REL _; do
        [ -z "$WR_ORIGIN" ] && continue
        _WR_TOP="$(git -C "$WR_ORIGIN" rev-parse --show-toplevel 2>/dev/null)" || _WR_TOP=""
        [ -n "$_WR_TOP" ] && { _WR_TOP="$(cd "$_WR_TOP" 2>/dev/null && pwd -P)" || _WR_TOP=""; }
        if [ -n "$_WR_TOP" ] && [ "$_WR_TOP" = "$(cd "$WR_ORIGIN" 2>/dev/null && pwd -P)" ]; then
            continue
        fi
        if [ "$WR_REL" = "." ]; then
            echo "Error: project checkout is not a git repository: $PROJECT_DIR"
            [ -n "$PROJECT_NAME" ] && echo "Clone the project there or fix .agent/projects.local"
        else
            echo "ERROR: manifest entry is not a git repository: $WR_ORIGIN" >&2
        fi
        exit 1
    done <<< "$REPO_LINES"
}

# A backport worktree's repositories (issue 520), from REPO_LINES as the
# adapter gave them: only the owning entry is kept (the one on
# feature/issue-<N>; for a single repository its "." entry), its branch
# renamed to the backport branch. A sibling named by --package-repos is
# refused, not dropped in silence: its adapter branch would collide with
# the ordinary worktree's, and a backport is checked by CI, not by a local
# build against siblings.
backport_repo_lines() {
    local own="feature/issue-${ISSUE_NUM}" kept n others
    kept="$(awk -F'\t' -v b="$own" 'NF && $3 == b' <<< "$REPO_LINES")"
    n="$(grep -c . <<< "$kept" || true)"
    if [ "${n:-0}" -ne 1 ]; then
        echo "Error: --backport carries the repository that owns $ISSUE_DISPLAY_REF, and $n of this worktree's repositories are on $own${PACKAGE_REPOS:+ (--package-repos $PACKAGE_REPOS)}; one is needed. Nothing was made."
        exit 1
    fi
    others="$(awk -F'\t' -v b="$own" 'NF && $3 != b { n = split($2, p, "/"); print p[n] }' <<< "$REPO_LINES" | paste -sd, -)"
    if [ -n "$others" ]; then
        echo "Error: --backport carries only the repository that owns $ISSUE_DISPLAY_REF; --package-repos also names $others. Name the owning repository alone. Nothing was made."
        exit 1
    fi
    REPO_LINES="$(awk -F'\t' -v OFS='\t' -v nb="$(wt_backport_branch "$ISSUE_NUM" "$BACKPORT_BASE")" '{ $3 = nb; print }' <<< "$kept")"
}

# The --workflow scaffold's records gate (issue 393): sets PROGRESS_FILE to
# the place the records lookup puts the issue's progress.md, in the issue's
# own checkout (issue_checkout_of; a package worktree's owning repository),
# after that path passes the write gate (records_path --write, which refuses
# a symlink on the way), and the nearest existing folder above it is a
# directory (a regular file at .agent/work-plans/issue-<N> is refused). An
# existing progress.md is kept only when it is a regular file; anything else
# there (a directory, a device) is refused. Returns 1 on a refusal, the
# reason on stderr. A project worktree runs it before its rollback trap is
# disarmed and a workspace worktree removes what it made on a refusal, so
# either way a refusal leaves nothing behind.
wf_progress_gate() {
    # shellcheck source=_resolve_work_plans_dir.sh
    source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"
    local checkout
    checkout=$(issue_checkout_of "$WORKTREE_DIR" "$ISSUE_NUM") || return 1
    PROGRESS_FILE=$(records_file "$ISSUE_NUM" progress "$checkout") || return 1
    records_path --write "$PROGRESS_FILE" "$checkout" >/dev/null || return 1
    # The folders the scaffold would make (mkdir -p) must be folders where
    # they exist: the nearest existing one above progress.md is a
    # directory, or the scaffold's mkdir would fail after the gate passed.
    local above
    above=$(dirname "$PROGRESS_FILE")
    while [ ! -e "$above" ] && [ ! -L "$above" ] && [ "$above" != "/" ]; do
        above=$(dirname "$above")
    done
    if [ ! -d "$above" ]; then
        echo "Error: $above exists and is not a directory, so progress.md cannot be made at $PROGRESS_FILE" >&2
        return 1
    fi
    if [ -L "$PROGRESS_FILE" ] || { [ -e "$PROGRESS_FILE" ] && [ ! -f "$PROGRESS_FILE" ]; }; then
        echo "Error: $PROGRESS_FILE exists and is not a regular file; it is neither kept as the issue's timeline nor replaced" >&2
        return 1
    fi
}
PROGRESS_FILE=""

# The repository a research or inspiration-tracker project worktree is of
# (issue 728): the project's home repository, resolved now, before the
# issue lookup and any gh call, so a refusal (naming home_repo) leaves
# nothing behind. Asked from the calling directory when it is under the
# root and of the root's own project, so a root of several distros answers
# for the caller's distro (from the root itself the adapter refuses, and so
# does the lookup), else from the root (wt_home_lookup_dir). Every other
# project worktree reads the root (PROJECT_GIT_DIR is
# PROJECT_DIR): its origin, slug and repository.
SKILL_HOME=""
PROJECT_GIT_DIR="${PROJECT_DIR:-}"
if [ "$WORKTREE_TYPE" == "project" ] && [ -n "$SKILL_NAME" ] && skill_uses_home_repo "$SKILL_NAME"; then
    # shellcheck source=_resolve_work_plans_dir.sh
    source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"
    _SH_FROM="$(wt_home_lookup_dir "$PROJECT_DIR" "$CALLER_DIR")"
    if ! SKILL_HOME="$(records_home_root "$_SH_FROM")" || [ -z "$SKILL_HOME" ]; then
        echo "Error: --skill $SKILL_NAME --type project makes a worktree of the project's home repository, and the home lookup for '$PROJECT_NAME' refused (above). Nothing was made."
        exit 1
    fi
    PROJECT_GIT_DIR="$SKILL_HOME"
    unset _SH_FROM
fi

# A project root that is not a git repository (issue 503): its repositories
# are resolved and checked now, before the issue lookup and any gh call, so
# a single-repository project (its one repository is the root) is refused
# first, as before; and a bare --issue is not looked up anywhere (below),
# since no repository of the root names the issue's.
REPO_LINES=""
ROOT_NOT_GIT=false
# A skill worktree of the home repository reads that repository instead, a
# git repository whenever the lookup answered: ROOT_NOT_GIT is false then.
if [ "$WORKTREE_TYPE" == "project" ] && ! git -C "$PROJECT_GIT_DIR" rev-parse --git-dir &>/dev/null; then
    ROOT_NOT_GIT=true
    if [ -z "$SKILL_NAME" ]; then
        resolve_worktree_repos
    fi
fi

# --- Auto-detect repo slug ---
if [ -z "$REPO_SLUG" ]; then
    REMOTE_URL=""

    if [ "$WORKTREE_TYPE" == "project" ] && [ -d "$PROJECT_GIT_DIR" ]; then
        REMOTE_URL=$(git -C "$PROJECT_GIT_DIR" remote get-url origin 2>/dev/null || echo "")
    fi

    if [ -n "$PROJECT_NAME" ]; then
        # Registry-selected project: the registry name is the worktree repo
        # key (<root>/worktrees/ — matches enter/remove --project), so
        # it must be used raw. Its charset is validated by the registry
        # parser and is a subset of what wt_project_base accepts; sanitizing
        # '.'/'-' to '_' here would break enter/remove --project <name> lookup.
        GH_REPO_SLUG=$(extract_gh_slug "$REMOTE_URL")
        REPO_SLUG="$PROJECT_NAME"
    else
        if [ -z "$REMOTE_URL" ]; then
            REMOTE_URL=$(git -C "$ROOT_DIR" remote get-url origin 2>/dev/null || echo "")
        fi

        if [ -n "$REMOTE_URL" ]; then
            GH_REPO_SLUG=$(extract_gh_slug "$REMOTE_URL")
            REPO_SLUG=$(basename "$REMOTE_URL" .git)
            # Normalize known workspace repo name
            if [ "$REPO_SLUG" == "agent_workspace" ]; then
                REPO_SLUG="workspace"
            fi
            REPO_SLUG=$(echo "$REPO_SLUG" | sed 's/[^A-Za-z0-9_]/_/g')
        else
            GH_REPO_SLUG=""
            REPO_SLUG="workspace"
        fi
    fi
    echo "Auto-detected repository slug: $REPO_SLUG"
else
    # --repo-slug given; still auto-detect GH_REPO_SLUG for gh CLI
    GH_REPO_SLUG=""
    if [ "$WORKTREE_TYPE" == "project" ] && [ -d "$PROJECT_GIT_DIR" ]; then
        _URL=$(git -C "$PROJECT_GIT_DIR" remote get-url origin 2>/dev/null || echo "")
        GH_REPO_SLUG=$(extract_gh_slug "$_URL")
    elif git -C "$ROOT_DIR" remote get-url origin &>/dev/null; then
        _URL=$(git -C "$ROOT_DIR" remote get-url origin)
        GH_REPO_SLUG=$(extract_gh_slug "$_URL")
    fi
    REPO_SLUG=$(echo "$REPO_SLUG" | sed 's/[^A-Za-z0-9_]/_/g')
fi

# --- Determine project GH slug for PR targeting ---
# The home repository's for a research or inspiration-tracker worktree
# (PROJECT_GIT_DIR), so its draft PR goes there.
PROJECT_GH_SLUG=""
if [ "$WORKTREE_TYPE" == "project" ] && [ -d "$PROJECT_GIT_DIR" ]; then
    _PROJ_URL=$(git -C "$PROJECT_GIT_DIR" remote get-url origin 2>/dev/null || echo "")
    PROJECT_GH_SLUG=$(extract_gh_slug "$_PROJ_URL")
fi

# --- Validate issue and fetch title ---
ISSUE_TITLE=""
ISSUE_STATE=""
# Display form for messages: the qualified ref when --issue was qualified,
# else the bare number (unchanged from before ADR-0012).
if [ -n "$ISSUE_OWNER_REPO" ]; then
    ISSUE_DISPLAY_REF="${ISSUE_OWNER_REPO}#${ISSUE_NUM}"
else
    ISSUE_DISPLAY_REF="#${ISSUE_NUM}"
fi
if [ -n "$ISSUE_NUM" ]; then
    # A qualified --issue owner/repo#N names its own repo explicitly — the
    # lookup, the PR-not-issue check, and any error/status message must all
    # target that repo, never the workspace remote or an auto-detected
    # GH_REPO_SLUG (which is the *project*'s repo, not necessarily the
    # issue's — e.g. a package worktree's owning repo can differ from the
    # registered project's own remote).
    # A bare --issue for a project whose origin is not on GitHub, or which
    # has no origin (issue 428): issue titles are read from GitHub, so it is
    # not looked up anywhere. The workspace's repository is not the issue's,
    # and gh without --repo would resolve against the current folder (a
    # workspace pull request with the same number would refuse creation).
    PROJECT_NO_GH=""
    if [ -z "$ISSUE_OWNER_REPO" ] && [ "$ROOT_NOT_GIT" = false ] \
        && [ "$WORKTREE_TYPE" == "project" ] && [ -z "$GH_REPO_SLUG" ]; then
        if [ -n "$(git -C "$PROJECT_DIR" remote get-url origin 2>/dev/null)" ]; then
            PROJECT_NO_GH="elsewhere"
        else
            PROJECT_NO_GH="no-origin"
        fi
    fi
    if [ -n "$ISSUE_OWNER_REPO" ]; then
        _LOOKUP_REPO="$ISSUE_OWNER_REPO"
    elif [ "$ROOT_NOT_GIT" = true ] || [ -n "$PROJECT_NO_GH" ]; then
        # A bare --issue from a project root that is not a git repository,
        # or from one with no GitHub origin: the issue's repository is not
        # known, and the workspace's is not it.
        _LOOKUP_REPO=""
    else
        # Look up issue via git-bug (with sync-on-miss) then gh fallback
        _LOOKUP_REPO="${GH_REPO_SLUG:-}"
        if [ -z "$_LOOKUP_REPO" ]; then
            # Best-effort: extract from workspace remote (the workspace type
            # only: a project with no GitHub origin is taken above)
            _WS_URL=$(git -C "$ROOT_DIR" remote get-url origin 2>/dev/null || echo "")
            _LOOKUP_REPO=$(extract_gh_slug "$_WS_URL")
        fi
    fi
    if [ -n "$_LOOKUP_REPO" ]; then
        issue_lookup "$ISSUE_NUM" --repo "$_LOOKUP_REPO" --root "$ROOT_DIR" || true
    fi
    # Fallback: if slug extraction failed (non-GitHub remote), try gh without
    # --repo (not from a project root that is not a git repository: gh has
    # no repository to resolve there; nor for a project with no GitHub
    # origin, whose issue is not on GitHub).
    if [ -z "$ISSUE_TITLE" ] && [ -z "$_LOOKUP_REPO" ] && [ "$ROOT_NOT_GIT" = false ] \
        && [ -z "$PROJECT_NO_GH" ] && command -v gh &>/dev/null; then
        ISSUE_TITLE=$(gh issue view "$ISSUE_NUM" --json title --jq '.title' 2>/dev/null || echo "")
        ISSUE_STATE=$(gh issue view "$ISSUE_NUM" --json state --jq '.state' 2>/dev/null || echo "")
    fi

    # PR check stays gh-only — git-bug doesn't track PRs. Same repo as the
    # lookup above: the qualified ref's own repo, or the fallback chain.
    if command -v gh &>/dev/null \
        && { [ -n "$_LOOKUP_REPO" ] || { [ "$ROOT_NOT_GIT" = false ] && [ -z "$PROJECT_NO_GH" ]; }; }; then
        _PR_CHECK=""
        if [ -n "$_LOOKUP_REPO" ]; then
            _PR_CHECK=$(gh pr view "$ISSUE_NUM" --repo "$_LOOKUP_REPO" --json state --jq '.state' 2>/dev/null || echo "")
        else
            _PR_CHECK=$(gh pr view "$ISSUE_NUM" --json state --jq '.state' 2>/dev/null || echo "")
        fi
        if [ -n "$_PR_CHECK" ]; then
            echo "Error: $ISSUE_DISPLAY_REF is a pull request, not an issue."
            echo "Use the original issue number instead."
            exit 1
        fi
    fi

    if [ -n "$ISSUE_TITLE" ]; then
        echo "Issue $ISSUE_DISPLAY_REF: $ISSUE_TITLE"
        if [ "$ISSUE_STATE" = "CLOSED" ]; then
            echo "   ⚠️  Warning: Issue $ISSUE_DISPLAY_REF is CLOSED"
        fi
    elif [ -z "$_LOOKUP_REPO" ] && [ "$ROOT_NOT_GIT" = true ]; then
        echo "⚠️  Issue $ISSUE_DISPLAY_REF not looked up: the project root is not a git repository, so the issue's repository is not known (--issue owner/repo#N names it)"
        echo "   Proceeding anyway — verify the issue number is correct."
    elif [ "$PROJECT_NO_GH" = elsewhere ]; then
        echo "Issue $ISSUE_DISPLAY_REF not looked up: issue titles are read from GitHub, and this project's origin is hosted elsewhere."
    elif [ "$PROJECT_NO_GH" = no-origin ]; then
        echo "Issue $ISSUE_DISPLAY_REF not looked up: issue titles are read from GitHub, and this project has no origin."
    else
        echo "⚠️  Could not fetch issue $ISSUE_DISPLAY_REF title (offline or issue does not exist)"
        echo "   Proceeding anyway — verify the issue number is correct."
    fi
else
    echo "Skill worktree: $SKILL_NAME (ID: $SYNTHETIC_ID)"
fi
echo ""

# --- Set default branch name ---
if [ -n "$BACKPORT_BASE" ]; then
    BRANCH_NAME="$(wt_backport_branch "$ISSUE_NUM" "$BACKPORT_BASE")"
fi
if [ -z "$BRANCH_NAME" ]; then
    if [ -n "$SKILL_NAME" ]; then
        BRANCH_NAME="skill/${SYNTHETIC_ID}"
        WT_MINTED_BRANCH="$BRANCH_NAME"
    else
        BRANCH_NAME="feature/issue-${ISSUE_NUM}"
    fi
fi

# Derive parent branch name
PARENT_BRANCH=""
if [ -n "$PARENT_ISSUE_NUM" ]; then
    PARENT_BRANCH="feature/issue-${PARENT_ISSUE_NUM}"
fi

# --- Resolve the worktree repo manifest (ADR-0012, --type project only) ---
# worktree_repos is the single source of truth for which repos compose the
# worktree and what to name their branches — this script never decides
# that itself, and never checks the project type.
if [ "$WORKTREE_TYPE" == "project" ] && [ -n "$SKILL_NAME" ]; then
    # A skill worktree has no issue to key the manifest to: it is a
    # worktree of one repository, on the skill branch: the project root's
    # own (onboard-project), or the home repository (research,
    # inspiration-tracker; PROJECT_GIT_DIR, which the lookup already
    # checked to be a repository's top). The one "." entry writes no
    # .worktree-repos: the worktree itself names its repository.
    _SK_TOP="$(git -C "$PROJECT_GIT_DIR" rev-parse --show-toplevel 2>/dev/null)" || _SK_TOP=""
    _SK_TOP="$(cd "$_SK_TOP" 2>/dev/null && pwd -P)" || _SK_TOP=""
    if [ -z "$_SK_TOP" ] || [ "$_SK_TOP" != "$(cd "$PROJECT_GIT_DIR" && pwd -P)" ]; then
        if [ -n "$SKILL_HOME" ]; then
            echo "Error: a --skill $SKILL_NAME worktree of a project is a worktree of its home repository, and $PROJECT_GIT_DIR is not the top of one"
        else
            echo "Error: a skill worktree of a project is a worktree of its root's own repository, and $PROJECT_DIR is not the top of one"
        fi
        exit 1
    fi
    REPO_LINES="$(printf '%s\t.\t%s' "$PROJECT_GIT_DIR" "$BRANCH_NAME")"
    unset _SK_TOP
elif [ "$WORKTREE_TYPE" == "project" ]; then
    # Already resolved, before the issue lookup, for a root that is not a
    # git repository.
    if [ -z "$REPO_LINES" ]; then
        resolve_worktree_repos
    fi
    if [ -n "$BACKPORT_BASE" ]; then
        backport_repo_lines
    fi
    # --base is the owning repository's base: without an entry on
    # $BRANCH_NAME it would be recorded for a branch this worktree does not
    # have.
    if [ -n "$BASE_BRANCH" ] \
        && ! awk -F'\t' -v b="$BRANCH_NAME" '$3 == b && $2 != "." { f = 1 } END { exit !f }' <<< "$REPO_LINES"; then
        echo "Error: --base $BASE_BRANCH is the base of the owning repository's branch '$BRANCH_NAME', and none of --package-repos $PACKAGE_REPOS is on it (the repository of $ISSUE_DISPLAY_REF is not among them)"
        exit 1
    fi
    # --workflow writes progress.md into the issue's own checkout
    # (issue_checkout_of, below), so that checkout must exist: a lone "."
    # entry (the worktree itself), else exactly one entry on
    # feature/issue-<N>. Checked here, before anything is made: the scaffold
    # runs after the rollback is disarmed, so a refusal there would leave
    # the worktree behind and block a retry.
    if [ -n "$WORKFLOW" ] && [ -n "$ISSUE_NUM" ]; then
        _WF_OWNERS="$(awk -F'\t' -v b="feature/issue-${ISSUE_NUM}" '
            NF { n++; if ($2 == ".") dot++; if ($3 == b) own++ }
            END { if (n == 1 && dot == 1) print 1; else print own + 0 }' <<< "$REPO_LINES")"
        if [ "$_WF_OWNERS" != 1 ]; then
            echo "Error: --workflow $WORKFLOW writes progress.md into the issue's own checkout, and this worktree would have $_WF_OWNERS repositories on feature/issue-${ISSUE_NUM} (one is needed): for a package worktree, the repository of $ISSUE_DISPLAY_REF must be among --package-repos${PACKAGE_REPOS:+ ($PACKAGE_REPOS)}. Nothing was made. Leave out --workflow, or include the owning repository."
            exit 1
        fi
        unset _WF_OWNERS
    fi
    # A package worktree's NEW owning branch always starts from a base (issue
    # 429): the --base given, else the project's pin of the owning
    # repository (_pr_base.sh pr_base_for, adapter repo_pin). Neither giving
    # a branch refuses here, before anything is made: the branch is never
    # started from origin's default branch by omission. With --parent-issue
    # the pin is not read: the branch starts from the parent's branch, as a
    # sub-issue's always has. Siblings get no base. An owning branch that
    # already exists is not started here; see the manifest write below.
    OWN_REL=""
    if [ -n "$LAYER" ]; then
        OWN_REL="$(awk -F'\t' -v b="$BRANCH_NAME" '$3 == b && $2 != "." { print $2; exit }' <<< "$REPO_LINES")"
    fi
    BASE_SOURCE=""
    if [ -n "$OWN_REL" ] && [ -n "$BACKPORT_BASE" ]; then
        # A backport's base is its --backport branch (set below, after the
        # branch-exists check); the pin is not read.
        BASE_SOURCE="--backport"
    elif [ -n "$OWN_REL" ] && [ -z "$BASE_BRANCH" ] && [ -z "$PARENT_ISSUE_NUM" ]; then
        # The main checkout's copy: pr_base_for calls the adapter beside it
        # (see resolve_worktree_repos).
        # shellcheck source=_pr_base.sh
        source "$ROOT_DIR/.agent/scripts/_pr_base.sh"
        PB_ARGS=(--repo "$(basename "$OWN_REL")" --layer "$LAYER")
        [ -n "$PROJECT_NAME" ] && PB_ARGS+=(--project "$PROJECT_NAME")
        if ! BASE_BRANCH="$(pr_base_for "${PB_ARGS[@]}")"; then
            echo "Error: the owning repository's branch '$BRANCH_NAME' needs a base branch to start from, and the project's pin of $(basename "$OWN_REL") gives none (above). A package worktree is not started from origin's default branch by omission; pass --base <branch>. Nothing was made."
            exit 1
        fi
        BASE_SOURCE="the project's pin of $(basename "$OWN_REL")"
    elif [ -n "$OWN_REL" ]; then
        BASE_SOURCE="--base"
    fi
fi

# A backport branch is made fresh from origin/<base>: one that already
# exists (locally or on origin) is refused before anything is made, in the
# repository it would be made in (issue 520). backport.sh says what to do
# with it (resume a failed backport, or remove it for a fresh start). A
# base that differs only in case from an existing backport branch's is
# refused too (wt_backport_fold_clash).
if [ -n "$BACKPORT_BASE" ]; then
    if [ "$WORKTREE_TYPE" == "project" ]; then
        _BP_REPO="$(awk -F'\t' -v b="$BRANCH_NAME" '$3 == b { print $1; exit }' <<< "$REPO_LINES")"
    else
        _BP_REPO="$ROOT_DIR"
    fi
    if git -C "$_BP_REPO" show-ref --verify --quiet "refs/heads/$BRANCH_NAME"; then
        echo "Error: the backport branch '$BRANCH_NAME' already exists in $_BP_REPO; a backport worktree starts a new one from origin/$BACKPORT_BASE. Nothing was made. To resume a backport that failed, run backport.sh again; to start over, remove its worktree (worktree_remove.sh --backport $BACKPORT_BASE) and the branch (git branch -D)."
        exit 1
    fi
    _bp_rc=0
    wt_bounded_git -C "$_BP_REPO" ls-remote --exit-code --heads origin "refs/heads/$BRANCH_NAME" >/dev/null 2>&1 || _bp_rc=$?
    case "$_bp_rc" in
        0)
            echo "Error: origin already has the backport branch '$BRANCH_NAME' (in $_BP_REPO): a backport of issue $ISSUE_DISPLAY_REF to $BACKPORT_BASE was pushed before. Nothing was made. Resume it with /run-issue $ISSUE_NUM --backport $BACKPORT_BASE."
            exit 1
            ;;
        2) ;;
        *)
            echo "Error: cannot tell whether origin has the backport branch '$BRANCH_NAME' (in $_BP_REPO; git ls-remote exited $_bp_rc). Nothing was made; retry when origin answers."
            exit 1
            ;;
    esac
    # A second base that folds onto the same slug as an existing backport
    # branch of this issue (Release and release): the two would share one
    # worktree directory and one records folder, so it is refused, naming
    # the existing one.
    if _bp_clash="$(wt_backport_fold_clash "$_BP_REPO" "$ISSUE_NUM" "$BACKPORT_BASE")"; then
        echo "Error: the backport branch '$_bp_clash' exists in $_BP_REPO for a base that differs from '$BACKPORT_BASE' only in case; the two would share one worktree directory and one records folder (backport-$(wt_backport_slug "$BACKPORT_BASE")). Nothing was made. Finish or remove that backport first."
        exit 1
    fi
    unset _BP_REPO _bp_rc _bp_clash
    if [ "$WORKTREE_TYPE" == "project" ]; then
        BASE_BRANCH="$BACKPORT_BASE"
        [ -z "$BASE_SOURCE" ] && BASE_SOURCE="--backport"
    fi
fi

# --- Determine worktree path ---
if [ -n "$SKILL_NAME" ]; then
    DIR_PREFIX="skill-${REPO_SLUG}-${SYNTHETIC_ID}"
elif [ -n "$LAYER" ]; then
    # Package worktree: the directory name carries the qualified issue for
    # human legibility only — every script that needs project/issue/layer
    # reads the .worktree-repos header instead of parsing this name.
    DIR_PREFIX="issue-${REPO_SLUG}-${ISSUE_OWNER_REPO/\//-}-${ISSUE_NUM}"
else
    DIR_PREFIX="issue-${REPO_SLUG}-${ISSUE_NUM}"
fi
# A backport worktree's directory: the ordinary one plus -backport-<slug>,
# the slug the records folder is named by (issue 520).
if [ -n "$BACKPORT_BASE" ]; then
    DIR_PREFIX="${DIR_PREFIX}-backport-$(wt_backport_slug "$BACKPORT_BASE")"
fi

if [ "$WORKTREE_TYPE" == "project" ]; then
    # Always a registered project (issue #265 part 4): its own root's
    # worktree dir.
    WORKTREE_DIR="$(wt_project_base "$ROOT_DIR" "$PROJECT_NAME")/${DIR_PREFIX}" || exit 1
else
    WORKTREE_DIR="$(wt_workspace_base "$ROOT_DIR")/${DIR_PREFIX}"
fi

# Check if worktree already exists
if [ -d "$WORKTREE_DIR" ]; then
    echo "Error: Worktree already exists at $WORKTREE_DIR"
    if [ -n "$SKILL_NAME" ]; then
        echo "Use 'worktree_enter.sh --skill $SKILL_NAME --type $WORKTREE_TYPE' to enter it"
        echo "Or  'worktree_remove.sh --skill $SKILL_NAME --type $WORKTREE_TYPE' to remove it"
    else
        _BP_FLAG="${BACKPORT_BASE:+ --backport $BACKPORT_BASE}"
        # A backport worktree there for a base that differs only in case
        # (issue 520): it is that base's, named here, never this one's.
        if [ -n "$BACKPORT_BASE" ] && _bp_there="$(wt_backport_base_of "$WORKTREE_DIR" 2>/dev/null)" \
            && [ "$_bp_there" != "$BACKPORT_BASE" ]; then
            echo "It is the backport worktree for base '$_bp_there', which differs from '$BACKPORT_BASE' only in case; two such bases would share one worktree and one records folder, so a second is refused."
            _BP_FLAG=" --backport $_bp_there"
        fi
        echo "Use 'worktree_enter.sh --issue $ISSUE_NUM --type $WORKTREE_TYPE$_BP_FLAG' to enter it"
        echo "Or  'worktree_remove.sh --issue $ISSUE_NUM --type $WORKTREE_TYPE$_BP_FLAG' to remove it"
    fi
    exit 1
fi

cd "$ROOT_DIR"

echo "========================================"
echo "Creating Worktree"
echo "========================================"
if [ -n "$SKILL_NAME" ]; then
    echo "  Skill:      $SKILL_NAME"
    echo "  ID:         $SYNTHETIC_ID"
else
    echo "  Issue:      $ISSUE_DISPLAY_REF"
fi
echo "  Repository: $REPO_SLUG"
echo "  Type:       $WORKTREE_TYPE"
echo "  Branch:     $BRANCH_NAME"
[ -n "$PARENT_BRANCH" ] && echo "  Parent:     #$PARENT_ISSUE_NUM ($PARENT_BRANCH)"
[ -n "$BASE_BRANCH" ] && echo "  Base:       $BASE_BRANCH (from $BASE_SOURCE; a new owning branch starts from origin/$BASE_BRANCH)"
[ -n "$BACKPORT_BASE" ] && echo "  Backport:   to $BACKPORT_BASE (the branch starts from origin/$BACKPORT_BASE)"
[ -n "$LAYER" ] && [ -n "$PARENT_BRANCH" ] && [ -n "$OWN_REL" ] \
    && echo "  Base:       $PARENT_BRANCH (the parent's branch: a new owning branch starts from it, and base= records it when found, as a sub-issue's draft PR targets it)"
echo "  Path:       $WORKTREE_DIR"
echo ""

# For a registered project, ensure its root excludes worktrees/ from its
# own git status (and, for ros2_colcon roots, from colcon) before the
# first worktree lands there. Idempotent (#265). PROJECT_NAME is always
# set for a project worktree since #265 part 4.
if [ "$WORKTREE_TYPE" == "project" ] && [ -n "$PROJECT_NAME" ]; then
    wt_ensure_exclusion "$ROOT_DIR" "$PROJECT_NAME"
fi

mkdir -p "$(dirname "$WORKTREE_DIR")"

# Track whether parent branch was used
PARENT_BRANCH_FOUND=false
# Whether a workspace worktree checked out a local branch that was already there
WS_BRANCH_EXISTED=false
# Whether a new branch's parent lookup already asked origin (no second ask)
PARENT_LOOKED_UP=false

# --- Create the worktree ---
if [ "$WORKTREE_TYPE" == "project" ]; then
    # Project worktrees loop over the worktree_repos manifest — one
    # git-worktree-add per entry, via the shared waterfall helper. Never
    # falls back to a symlink (ADR-0012).
    #
    # Rollback state + trap: WT_ADDED_ENTRIES records every entry actually
    # added this run (dest, origin, branch, whether that branch already
    # existed before the add). The trap is armed right after the FIRST
    # successful add — from that point on, ANY failure (a later add, the
    # manifest write, worktree_env, or env.sh/build.sh/test.sh generation)
    # rolls back every entry added so far and deletes the aggregate dir,
    # via one function rather than an ad-hoc rm/worktree-remove at each
    # call site. It is disarmed once the worktree is fully valid, so an
    # unrelated later failure elsewhere in the script (e.g. --plan-file
    # draft-PR creation) never undoes an otherwise-successful worktree.
    WT_ADDED_ENTRIES=()
    OWN_DEST=""
    OWN_STARTED_FROM_BASE=false
    OWN_STARTED_FROM_PARENT=false

    _wt_rollback_package_worktree() {
        local rc=$?
        trap - ERR EXIT
        echo "ERROR: worktree creation failed — rolling back ${#WT_ADDED_ENTRIES[@]} already-created worktree(s)..." >&2
        local entry dest origin branch existed
        for entry in "${WT_ADDED_ENTRIES[@]}"; do
            IFS='|' read -r dest origin branch existed <<< "$entry"
            git -C "$origin" worktree remove --force "$dest" 2>/dev/null || true
            if [ "$existed" = "no" ] && [ -n "$branch" ]; then
                git -C "$origin" branch -D "$branch" 2>/dev/null || true
            fi
        done
        rm -rf "$WORKTREE_DIR"
        exit "${rc:-1}"
    }

    while IFS=$'\t' read -r WR_ORIGIN WR_REL WR_BRANCH; do
        [ -z "$WR_ORIGIN" ] && continue
        if [ "$WR_REL" = "." ]; then
            WR_DEST="$WORKTREE_DIR"
        else
            WR_DEST="$WORKTREE_DIR/$WR_REL"
        fi
        if ! git -C "$WR_ORIGIN" rev-parse --git-dir >/dev/null 2>&1; then
            echo "ERROR: manifest entry is not a git repository: $WR_ORIGIN" >&2
            if [ "${#WT_ADDED_ENTRIES[@]}" -eq 0 ]; then
                rm -rf "$WORKTREE_DIR"
            fi
            exit 1
        fi
        mkdir -p "$(dirname "$WR_DEST")"
        echo "Adding worktree for $WR_ORIGIN at $WR_DEST (branch '$WR_BRANCH')..."
        WR_BRANCH_EXISTED=no
        git -C "$WR_ORIGIN" show-ref --verify --quiet "refs/heads/$WR_BRANCH" && WR_BRANCH_EXISTED=yes
        # The base belongs to the owning entry alone; a sibling's branch
        # starts as it always has (its repository's default branch).
        WR_BASE=""
        [ "$WR_BRANCH" = "$BRANCH_NAME" ] && [ "$WR_REL" != "." ] && WR_BASE="$BASE_BRANCH"
        # A backport's single repository ("." entry) starts from its base
        # too (issue 520).
        [ -n "$BACKPORT_BASE" ] && [ "$WR_BRANCH" = "$BRANCH_NAME" ] && WR_BASE="$BACKPORT_BASE"
        if ! _wt_add_repo "$WR_ORIGIN" "$WR_DEST" "$WR_BRANCH" "$PARENT_BRANCH" "$WR_BASE"; then
            if [ "${#WT_ADDED_ENTRIES[@]}" -eq 0 ]; then
                rm -rf "$WORKTREE_DIR"
            fi
            exit 1
        fi
        if [ -n "$LAYER" ] && [ "$WR_BRANCH" = "$BRANCH_NAME" ] && [ "$WR_REL" != "." ]; then
            OWN_DEST="$WR_DEST"
            OWN_STARTED_FROM_BASE="$WT_ADD_STARTED_FROM_BASE"
            OWN_STARTED_FROM_PARENT="$WT_ADD_STARTED_FROM_PARENT"
        fi
        WT_ADDED_ENTRIES+=("$WR_DEST|$WR_ORIGIN|$WR_BRANCH|$WR_BRANCH_EXISTED")
        if [ "${#WT_ADDED_ENTRIES[@]}" -eq 1 ]; then
            trap _wt_rollback_package_worktree ERR EXIT
        fi
        if [ "$WR_BRANCH" = "$BRANCH_NAME" ] || [ "$WR_REL" = "." ]; then
            # Owning-repo entry: check parent-branch-found for PR targeting,
            # matching the pre-#252 single-repo semantics. When _wt_add_repo
            # already asked origin about the parent (a new branch), its
            # answer decides: the draft PR targets the parent only when
            # origin has it, never on a stale origin/<parent> left by an
            # earlier fetch. Otherwise ask as the workspace path does.
            if [ -n "$PARENT_BRANCH" ] && [ "$PARENT_BRANCH_FOUND" = false ]; then
                if [ "$WT_ADD_PARENT_LOOKED_UP" = false ]; then
                    check_existing_branch_parent "$WR_ORIGIN"
                elif [ "$WT_FETCH_OUTCOME" = present ]; then
                    PARENT_BRANCH_FOUND=true
                fi
            fi
        fi
    done <<< "$REPO_LINES"

    # Write the per-worktree repo manifest (.worktree-repos, ADR-0012) so
    # every later script (enter/remove/list/dashboard/merge_pr) can compose
    # this worktree's repos without calling the adapter or checking type —
    # EXCEPT when there is exactly one entry with rel path ".": there, the
    # worktree root IS the repo checkout, and wt_read_manifest's legacy
    # fallback already reconstructs that single entry with no file needed.
    # Writing the file in that case would add a permanently untracked file
    # to every single_project (and legacy) worktree's own git status.
    _REPO_LINE_COUNT="$(printf '%s\n' "$REPO_LINES" | grep -c . || true)"
    _WRITE_MANIFEST=true
    if [ "${_REPO_LINE_COUNT:-0}" -eq 1 ]; then
        IFS=$'\t' read -r _rl_origin _rl_rel _rl_branch <<< "$REPO_LINES"
        [ "$_rl_rel" = "." ] && _WRITE_MANIFEST=false
    fi
    # base= is recorded only for a base known or named (issue 429):
    #   - this run started the owning branch at origin's base: that base;
    #   - this run started it from the parent's branch (--parent-issue):
    #     the parent's branch when it is found (locally or on origin,
    #     PARENT_BRANCH_FOUND), the branch a sub-issue's draft PR targets
    #     (check_existing_branch_parent's rule), else nothing;
    #     An owning branch that already existed is accepted here with no
    #     base= and a note (--base is refused with --parent-issue);
    #   - otherwise, the owning branch already existed (locally or on origin): where
    #     it started cannot be known, so the pin is not trusted; only a
    #     --base given by name is recorded, after wt_check_named_base
    #     (origin has it, and the branch shares history with it). Without
    #     --base, or when a check fails, creation stops and the trap rolls
    #     back what this run added (the existing branch is kept).
    MANIFEST_BASE=""
    if [ -n "$OWN_DEST" ]; then
        if [ "$OWN_STARTED_FROM_BASE" = true ]; then
            MANIFEST_BASE="$BASE_BRANCH"
        elif [ -n "$PARENT_BRANCH" ]; then
            if [ "$OWN_STARTED_FROM_PARENT" = true ] && [ "$PARENT_BRANCH_FOUND" = true ]; then
                MANIFEST_BASE="$PARENT_BRANCH"
            else
                echo "Note: no base= recorded: '$BRANCH_NAME' was not started from the parent's branch '$PARENT_BRANCH' by this run (it already existed, or the parent was not found); dispatch_phase.sh base --base <branch> records one later." >&2
            fi
        elif [ "$BASE_SOURCE" != "--base" ]; then
            echo "ERROR: '$BRANCH_NAME' already existed (locally or on origin), so this workspace cannot know which branch it started from, and does not take the pin ($BASE_BRANCH) for it. Nothing is recorded and this worktree is rolled back. Pass --base naming the branch it was started from, or start '$BRANCH_NAME' anew (delete it locally and on origin first)." >&2
            exit 1
        else
            _nb_rc=0
            wt_check_named_base "$OWN_DEST" "$BRANCH_NAME" "$BASE_BRANCH" || _nb_rc=$?
            case "$_nb_rc" in
                0) MANIFEST_BASE="$BASE_BRANCH" ;;
                3)
                    echo "ERROR: '$BRANCH_NAME' already existed, and --base $BASE_BRANCH could not be checked: $WT_BASE_CHECK_REASON. Nothing is recorded and this worktree is rolled back. Retry when origin answers (for a slow origin, raise WT_FETCH_TIMEOUT, now $(wt_fetch_limit)s)." >&2
                    exit 1
                    ;;
                *)
                    echo "ERROR: '$BRANCH_NAME' already existed, and --base $BASE_BRANCH cannot be its base: $WT_BASE_CHECK_REASON. Nothing is recorded and this worktree is rolled back. Pass --base naming the branch it was started from." >&2
                    exit 1
                    ;;
            esac
            unset _nb_rc
        fi
    fi
    if [ "$_WRITE_MANIFEST" = true ]; then
        printf '%s\n' "$REPO_LINES" | wt_write_manifest "$WORKTREE_DIR" "${PROJECT_NAME:-project}" "$ISSUE_REF" "$LAYER" "$MANIFEST_BASE" "$SESSION_DISTRO" "$BACKPORT_BASE"
    fi

    # Generate env.sh/build.sh/test.sh for a package worktree when
    # worktree_env has something to say (ros2_colcon). env.sh is the entry
    # point for a shell that must keep the overlay; build.sh/test.sh are
    # one-shot wrappers that source it fresh.
    if [ -n "$LAYER" ]; then
        WE_ADAPTER_ARGS=(--from "$CALLER_DIR")
        [ -n "$PROJECT_NAME" ] && WE_ADAPTER_ARGS+=(--project "$PROJECT_NAME")
        WE_OUTPUT="$("$ROOT_DIR/.agent/scripts/adapter" "${WE_ADAPTER_ARGS[@]}" worktree_env --worktree "$WORKTREE_DIR")" || {
            echo "Error: worktree_env failed for the new worktree" >&2
            exit 1
        }
        if [ -n "$WE_OUTPUT" ]; then
            printf '%s\n' "$WE_OUTPUT" > "$WORKTREE_DIR/env.sh"
            cat > "$WORKTREE_DIR/build.sh" << BUILD_EOF
#!/usr/bin/env bash
set -e
SELF_DIR="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "\$SELF_DIR/env.sh"
cd "\$SELF_DIR/${LAYER}_ws"
# A package worktree exists to override same-layer packages the hosted
# instance already built — colcon warns (and may hard-error in a future
# release) without --allow-overriding for exactly those. Computed here at
# run time (colcon list, not this generation-time script) so it always
# matches whatever's actually under src/, including packages added later.
OVERRIDES="\$(colcon list --names-only --base-paths src | tr '\n' ' ')"
if [ -n "\$OVERRIDES" ]; then
    # shellcheck disable=SC2086
    colcon build --symlink-install --cmake-args -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \\
        --allow-overriding \$OVERRIDES "\$@"
else
    colcon build --symlink-install --cmake-args -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "\$@"
fi
BUILD_EOF
            chmod +x "$WORKTREE_DIR/build.sh"
            cat > "$WORKTREE_DIR/test.sh" << TEST_EOF
#!/usr/bin/env bash
set -e
SELF_DIR="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "\$SELF_DIR/env.sh"
cd "\$SELF_DIR/${LAYER}_ws"
if [ ! -d install ]; then
    # See build.sh: --allow-overriding is required for a package worktree's
    # whole reason for existing (overriding the hosted instance's same-layer
    # install), computed at run time from what's actually under src/.
    OVERRIDES="\$(colcon list --names-only --base-paths src | tr '\n' ' ')"
    if [ -n "\$OVERRIDES" ]; then
        # shellcheck disable=SC2086
        colcon build --symlink-install --cmake-args -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \\
            --allow-overriding \$OVERRIDES
    else
        colcon build --symlink-install --cmake-args -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
    fi
fi
# Re-source so the freshly built overlay is on top (mirrors adapter_test).
# shellcheck source=/dev/null
source "\$SELF_DIR/env.sh"
colcon test --event-handlers console_direct+ --return-code-on-test-failure "\$@"
colcon test-result --verbose
TEST_EOF
            chmod +x "$WORKTREE_DIR/test.sh"
            echo "Generated env.sh, build.sh, test.sh"
        fi
    fi

    # The --workflow scaffold's records gate runs while the trap is still
    # armed: a refusal rolls the worktree back, so a retry is not stopped at
    # "Worktree already exists". The scaffold below writes to PROGRESS_FILE.
    if [ -n "$WORKFLOW" ] && [ -n "$ISSUE_NUM" ] && ! wf_progress_gate; then
        echo "Error: progress.md (workflow: $WORKFLOW) cannot be initialized: the records lookup refused (see above). The worktree is rolled back." >&2
        exit 1
    fi

    # The worktree is now fully valid — disarm. A failure anywhere later in
    # this script (e.g. --plan-file draft-PR creation) must not roll it back.
    trap - ERR EXIT

else
    # Workspace worktrees are git worktrees of the workspace repo
    if [ -n "$BACKPORT_BASE" ]; then
        # A backport branch (issue 520), refused above when it exists:
        # started from origin/<base>, fetched now, or nothing is made.
        wt_fetch_named_branch "$ROOT_DIR" "$BACKPORT_BASE" || true
        if [ "$WT_FETCH_OUTCOME" != present ]; then
            echo "Error: the backport branch '$BRANCH_NAME' starts from origin/$BACKPORT_BASE, and it could not be fetched: $WT_FETCH_REASON. Nothing was made (--allow-unverified-branch does not apply to a base)." >&2
            exit 1
        fi
        echo "Creating backport branch '$BRANCH_NAME' from 'origin/$BACKPORT_BASE'..."
        wt_add_new_branch "$ROOT_DIR" "$WORKTREE_DIR" "$BRANCH_NAME" "origin/$BACKPORT_BASE" --no-track \
            || undo_new_branch_checkout $? "origin/$BACKPORT_BASE"
    elif git show-ref --verify --quiet "refs/heads/$BRANCH_NAME"; then
        echo "Using existing local branch '$BRANCH_NAME'..."
        git worktree add "$WORKTREE_DIR" "$BRANCH_NAME"
        WS_BRANCH_EXISTED=true
    elif [ "$BRANCH_NAME" != "$WT_MINTED_BRANCH" ] && fetch_remote_branch "$ROOT_DIR" "$BRANCH_NAME" "$BRANCH_NAME"; then
        # Checked out with its own upstream settings (wt_set_upstream), not
        # --track, so a narrowed clone's fetch refspecs are left alone. A
        # failed checkout does not leave the branch it made behind.
        echo "Tracking remote branch 'origin/$BRANCH_NAME'..."
        wt_add_new_branch "$ROOT_DIR" "$WORKTREE_DIR" "$BRANCH_NAME" "origin/$BRANCH_NAME" --no-track \
            || undo_new_branch_checkout $? "origin/$BRANCH_NAME"
        wt_set_upstream "$ROOT_DIR" "$BRANCH_NAME" \
            || undo_new_branch_checkout 1 "origin/$BRANCH_NAME"
    elif [ -n "$PARENT_BRANCH" ]; then
        if git show-ref --verify --quiet "refs/heads/$PARENT_BRANCH"; then
            echo "Creating new branch '$BRANCH_NAME' from parent branch '$PARENT_BRANCH'..."
            wt_add_new_branch "$ROOT_DIR" "$WORKTREE_DIR" "$BRANCH_NAME" "$PARENT_BRANCH" \
                || undo_new_branch_checkout $? "$PARENT_BRANCH"
            PARENT_BRANCH_FOUND=true
        elif fetch_remote_branch "$ROOT_DIR" "$PARENT_BRANCH" "$BRANCH_NAME"; then
            echo "Creating new branch '$BRANCH_NAME' from parent branch 'origin/$PARENT_BRANCH'..."
            wt_add_new_branch "$ROOT_DIR" "$WORKTREE_DIR" "$BRANCH_NAME" "origin/$PARENT_BRANCH" \
                || undo_new_branch_checkout $? "origin/$PARENT_BRANCH"
            PARENT_BRANCH_FOUND=true
        else
            # The parent was looked up just now: the existing-branch block
            # below does not ask origin a second time.
            PARENT_LOOKED_UP=true
            if [ "$WT_FETCH_OUTCOME" = absent ]; then
                echo "⚠️  Parent branch '$PARENT_BRANCH' not found ($WT_FETCH_REASON); falling back to the default branch" >&2
            fi
            START_POINT="$(_wt_default_start_point "$ROOT_DIR")" || exit 1
            echo "Creating new branch '$BRANCH_NAME' from '$START_POINT'..."
            wt_add_new_branch "$ROOT_DIR" "$WORKTREE_DIR" "$BRANCH_NAME" "$START_POINT" --no-track \
                || undo_new_branch_checkout $? "$START_POINT"
        fi
    else
        # The default branch, never the invoking checkout's HEAD (#323):
        # run from inside a feature worktree, HEAD is that feature.
        START_POINT="$(_wt_default_start_point "$ROOT_DIR")" || exit 1
        echo "Creating new branch '$BRANCH_NAME' from '$START_POINT'..."
        wt_add_new_branch "$ROOT_DIR" "$WORKTREE_DIR" "$BRANCH_NAME" "$START_POINT" --no-track \
            || undo_new_branch_checkout $? "$START_POINT"
    fi

    if [ -n "$PARENT_BRANCH" ] && [ "$PARENT_BRANCH_FOUND" = false ] && [ "$PARENT_LOOKED_UP" = false ]; then
        check_existing_branch_parent "$ROOT_DIR"
    fi

    # The --workflow scaffold's records gate needs the checked-out branch
    # (a progress.md it already carries), so it runs here, before anything
    # else is written; a refusal removes the worktree, and the branch when
    # this run made it, so a retry is not stopped at "Worktree already
    # exists". An existing local branch is kept.
    if [ -n "$WORKFLOW" ] && [ -n "$ISSUE_NUM" ] && ! wf_progress_gate; then
        _ws_undo="The worktree is rolled back."
        if ! git -C "$ROOT_DIR" worktree remove --force "$WORKTREE_DIR" >/dev/null 2>&1; then
            _ws_undo="WARNING: the worktree could not be removed; remove it with: worktree_remove.sh --issue $ISSUE_NUM --type workspace"
        elif [ "$WS_BRANCH_EXISTED" = false ] \
            && git -C "$ROOT_DIR" show-ref --verify --quiet "refs/heads/$BRANCH_NAME"; then
            if git -C "$ROOT_DIR" branch -D "$BRANCH_NAME" >/dev/null 2>&1; then
                _ws_undo="The worktree and the branch '$BRANCH_NAME' made for it are rolled back."
            else
                _ws_undo="The worktree is rolled back; WARNING: the branch '$BRANCH_NAME' made for it is left in $ROOT_DIR; remove it with: git -C $ROOT_DIR branch -D $BRANCH_NAME"
            fi
        fi
        echo "Error: progress.md (workflow: $WORKFLOW) cannot be initialized: the records lookup refused (see above). $_ws_undo" >&2
        exit 1
    fi
fi

# --- Set up worktree structure ---
echo ""
echo "Setting up worktree..."

# Ensure scratchpad exists
mkdir -p "$WORKTREE_DIR/.agent/scratchpad"

# Persist parent issue for worktree_enter.sh
if [ -n "$PARENT_ISSUE_NUM" ]; then
    echo "$PARENT_ISSUE_NUM" > "$WORKTREE_DIR/.agent/scratchpad/.parent_issue"
fi

# Initialize progress.md if --workflow was provided, at the place
# where the records lookup puts it (issue 393): in the issue's own checkout,
# which for a package worktree is the owning repository's (issue_checkout_of),
# not the worktree's top folder. That checkout was checked to exist before
# anything was made (above). The path passes the records gate
# (wf_progress_gate, above, which both worktree types run before this
# point and roll back on a refusal), so a symlink on the way is refused, and
# a progress.md the branch already has (a resumed issue's timeline, a
# regular file) is kept, never overwritten.
if [ -n "$WORKFLOW" ] && [ -n "$ISSUE_NUM" ]; then
    if [ -f "$PROGRESS_FILE" ]; then
        echo "Kept the existing progress.md ($PROGRESS_FILE); --workflow $WORKFLOW did not overwrite it"
    else
        mkdir -p "$(dirname "$PROGRESS_FILE")"
        if [ -n "${ISSUE_TITLE:-}" ]; then
            _PROGRESS_HEADING="# Issue #$ISSUE_NUM — $ISSUE_TITLE"
        else
            _PROGRESS_HEADING="# Issue #$ISSUE_NUM"
        fi
        cat > "$PROGRESS_FILE" << PROGRESS_EOF
---
workflow: $WORKFLOW
issue: $ISSUE_NUM
---

$_PROGRESS_HEADING
PROGRESS_EOF
        echo "Initialized progress.md (workflow: $WORKFLOW) at $PROGRESS_FILE"
    fi
fi

echo ""
echo "========================================"
echo "✅ Worktree Created Successfully"
echo "========================================"
if [ -n "$SKILL_NAME" ]; then
    echo "  Skill: $SKILL_NAME (ID: $SYNTHETIC_ID)"
elif [ -n "$ISSUE_TITLE" ]; then
    echo "  Issue $ISSUE_DISPLAY_REF: $ISSUE_TITLE"
fi
[ -n "$PARENT_BRANCH" ] && echo "  Parent: #$PARENT_ISSUE_NUM ($PARENT_BRANCH)"
[ -n "$WORKFLOW" ] && echo "  Workflow: $WORKFLOW"
echo ""

# --- Create draft PR if --plan-file given ---
if [ -n "$PLAN_FILE" ] && [ -n "$LAYER" ]; then
    echo "⚠️  --plan-file draft PR creation is not supported for package worktrees"
    echo "   (the aggregate dir is not itself a git repo; multi-repo PR"
    echo "   resolution is tracked separately). Create PRs per package repo by hand."
    echo "   run-issue's publish step opens the owning repository's pull request against"
    echo "   the recorded base (gh_create_pr.sh -R <owner/repo> --base <base>)."
elif [ -n "$PLAN_FILE" ]; then
    echo "Creating draft PR for issue #${ISSUE_NUM:-${SKILL_NAME}}..."
    echo ""

    if [ -n "$SKILL_NAME" ]; then
        ISSUE_TITLE="Skill update: $SKILL_NAME"
    elif [ -z "$ISSUE_TITLE" ]; then
        echo "  ⚠️  Could not fetch issue title; using generic title"
        ISSUE_TITLE="Issue #$ISSUE_NUM"
    fi

    HAS_PLAN=false
    if [ ! -f "$PLAN_FILE" ]; then
        echo "  ⚠️  Plan file not found: $PLAN_FILE (creating PR without plan comment)"
    else
        HAS_PLAN=true
    fi

    # Auto-detect agent identity
    if [ -z "${AGENT_NAME:-}" ] || [ -z "${AGENT_MODEL:-}" ]; then
        if [ -f "$SCRIPT_DIR/framework_config.sh" ]; then
            # shellcheck source=/dev/null
            source "$SCRIPT_DIR/framework_config.sh"
        fi
        if [ -f "$SCRIPT_DIR/detect_cli_env.sh" ]; then
            # shellcheck source=/dev/null
            source "$SCRIPT_DIR/detect_cli_env.sh" || true
        fi
        if [ -n "${AGENT_FRAMEWORK:-}" ] && [ "$AGENT_FRAMEWORK" != "unknown" ]; then
            FRAMEWORK_KEY="${AGENT_FRAMEWORK%-cli}"
            FRAMEWORK_KEY="${FRAMEWORK_KEY,,}"
            : "${AGENT_NAME:=${FRAMEWORK_NAMES[$FRAMEWORK_KEY]:-AI Agent}}"
            : "${AGENT_MODEL:=${FRAMEWORK_MODELS[$FRAMEWORK_KEY]:-Unknown}}"
        fi
    fi
    DRAFT_AGENT_NAME="${AGENT_NAME:-AI Agent}"
    DRAFT_AGENT_MODEL="${AGENT_MODEL:-Unknown}"

    create_draft_pr() {
        local git_dir="$1"
        local issue_ref="$2"
        local repo_flag="${3:-}"
        local base_flag="${4:-}"

        cd "$git_dir"

        # Push branch
        if ! git rev-parse --verify "origin/$BRANCH_NAME" &>/dev/null; then
            if [ -n "$issue_ref" ]; then
                git commit --allow-empty -m "chore: start work on $issue_ref" || true
            else
                git commit --allow-empty -m "chore: start skill update ($SKILL_NAME)" || true
            fi
        fi
        local pr_title="$ISSUE_TITLE"
        if [ -n "$PLAN_FILE" ]; then
            pr_title="[PLAN] $ISSUE_TITLE"
        fi
        # The PR body, built once: the draft PR's body file and the hint
        # printed after a failed push both use it (gh_create_pr.sh adds
        # the signature that the body file carries).
        local pr_body
        if [ -n "$SKILL_NAME" ]; then
            pr_body="## Summary"$'\n\n'"$ISSUE_TITLE"$'\n\n'"Automated update from the \`$SKILL_NAME\` skill."
        else
            pr_body="## Summary"$'\n\n'"$ISSUE_TITLE"$'\n\n'"Closes $issue_ref"
            [ -n "$PARENT_ISSUE_NUM" ] && pr_body+=$'\n'"Part of #${PARENT_ISSUE_NUM}"
        fi

        # git's stdout (the "set up to track" line) goes out as before this
        # change; its stderr is kept, to be shown only if the push fails.
        # fd 3 is closed for the push: --print-path-only keeps the caller's
        # stdout there (exec 3>&1 above), and an ssh the push starts and
        # leaves running would otherwise hold the caller's $(...) open.
        local push_err
        if ! { push_err="$(git push -u origin "$BRANCH_NAME" 2>&1 >&4 4>&- 3>&-)"; } 4>&1; then
            # Non-fatal: the worktree exists, so the script goes on to its
            # next steps (issue #516). Show git's own error, indented (a
            # rejection may come from a branch origin already has), then
            # lines that can be pasted to push and open the draft PR by
            # hand, quoted with printf %q.
            if [ -n "$push_err" ]; then
                echo "  ⚠️  Push failed — skipping draft PR (non-fatal). git push -u origin $BRANCH_NAME said:"
                # Terminal escape sequences (CSI, e.g. colour codes, whole;
                # also the UTF-8 C1 controls) and other control characters
                # but tab and newline are dropped from a remote hook's
                # output; a carriage return becomes a line break. sed's
                # delimiter is \001, which no bracket range in the CSI
                # pattern takes in. LC_ALL=C makes
                # the ranges bytes and keeps an invalid UTF-8 byte from
                # failing tr or sed; and the display can never end the
                # script (set -e): the warning goes on to return 0.
                local esc=$'\033' d=$'\001' c1=$'\302'"["$'\200'"-"$'\237'"]"
                printf '%s\n' "$push_err" \
                    | LC_ALL=C sed "s${d}${esc}\[[0-?]*[ -/]*[@-~]${d}${d}g; s${d}${c1}${d}${d}g" \
                    | LC_ALL=C tr '\r' '\n' | LC_ALL=C tr -d '\000-\010\013-\037\177' \
                    | LC_ALL=C sed 's/[[:space:]]*$//; s/^/       /' || true
            else
                echo "  ⚠️  Push failed — skipping draft PR (non-fatal)."
            fi
            echo "     Once the cause is fixed, push and open the draft PR by running these"
            echo "     in a shell where AGENT_NAME and AGENT_MODEL are set"
            echo "     (first: source $(printf '%q' "$SCRIPT_DIR/set_git_identity_env.sh") --agent <framework> \"<model-id>\"):"
            local hint_pr
            hint_pr="$(printf '%q --draft' "$SCRIPT_DIR/gh_create_pr.sh")"
            [ -n "$repo_flag" ] && hint_pr+=" -R $(printf '%q' "$repo_flag")"
            [ -n "$base_flag" ] && hint_pr+=" --base $(printf '%q' "$base_flag")"
            hint_pr+=" --title $(printf '%q' "$pr_title") --body $(printf '%q' "$pr_body")"
            echo "       cd $(printf '%q' "$git_dir")"
            echo "       git push -u origin $(printf '%q' "$BRANCH_NAME")"
            echo "       $hint_pr"
            local hint_list
            hint_list="gh pr list --head $(printf '%q' "$BRANCH_NAME")"
            [ -n "$repo_flag" ] && hint_list+=" -R $(printf '%q' "$repo_flag")"
            echo "     Skip the gh_create_pr.sh line if \`$hint_list\` already shows a pull request."
            if [ "$HAS_PLAN" = true ]; then
                local hint_comment
                hint_comment="gh pr comment $(printf '%q' "$BRANCH_NAME")"
                [ -n "$repo_flag" ] && hint_comment+=" -R $(printf '%q' "$repo_flag")"
                hint_comment+=" --body-file $(printf '%q' "$PLAN_FILE")"
                echo "     The plan was not posted; after the PR exists, post it with:"
                echo "       $hint_comment"
            fi
            return 0
        fi

        # Check for existing PR
        local existing_pr=""
        if [ -n "$repo_flag" ]; then
            existing_pr=$(gh pr list --repo "$repo_flag" --head "$BRANCH_NAME" --json url --jq '.[0].url' 2>/dev/null || echo "")
        else
            existing_pr=$(gh pr list --head "$BRANCH_NAME" --json url --jq '.[0].url' 2>/dev/null || echo "")
        fi
        if [ -n "$existing_pr" ]; then
            echo "  ℹ PR already exists: $existing_pr"
            if [ "$HAS_PLAN" = true ]; then
                gh pr comment "$existing_pr" --body-file "$PLAN_FILE" >/dev/null 2>&1 && \
                    echo "  ✓ Plan posted as comment on existing PR"
            fi
            return 0
        fi

        # Create draft PR body
        BODY_FILE=$(mktemp /tmp/gh_body.XXXXXX.md)
        printf '%s\n\n---\n**Authored-By**: `%s`\n**Model**: `%s`\n' \
            "$pr_body" "$DRAFT_AGENT_NAME" "$DRAFT_AGENT_MODEL" > "$BODY_FILE"

        local gh_args=(pr create --draft --title "$pr_title" --body-file "$BODY_FILE")
        [ -n "$repo_flag" ] && gh_args+=(--repo "$repo_flag")
        [ -n "$base_flag" ] && gh_args+=(--base "$base_flag")

        GH_STDERR=$(mktemp /tmp/gh_stderr.XXXXXX)
        local pr_url
        pr_url=$(gh "${gh_args[@]}" 2>"$GH_STDERR") && PR_CREATED=true || PR_CREATED=false

        if [ "$PR_CREATED" = true ]; then
            echo "  ✓ Draft PR created: $pr_url"
            if [ "$HAS_PLAN" = true ]; then
                gh pr comment "$pr_url" --body-file "$PLAN_FILE" >/dev/null 2>&1 && \
                    echo "  ✓ Plan posted as PR comment" || \
                    echo "  ⚠️  Failed to post plan comment (non-fatal)"
            fi
        else
            echo "  ⚠️  Draft PR creation failed (non-fatal)"
            cat "$GH_STDERR" >&2
        fi
        rm -f "$GH_STDERR" "$BODY_FILE"
    }

    PR_PARENT_BASE=""
    if [ "$PARENT_BRANCH_FOUND" = true ]; then
        PR_PARENT_BASE="$PARENT_BRANCH"
    fi

    if [ "$WORKTREE_TYPE" == "workspace" ]; then
        if [ -n "$SKILL_NAME" ]; then
            create_draft_pr "$WORKTREE_DIR" ""
        else
            create_draft_pr "$WORKTREE_DIR" "#$ISSUE_NUM" "" "$PR_PARENT_BASE"
        fi
    elif [ "$WORKTREE_TYPE" == "project" ]; then
        if [ -n "$SKILL_NAME" ]; then
            create_draft_pr "$WORKTREE_DIR" "" "$PROJECT_GH_SLUG"
        else
            create_draft_pr "$WORKTREE_DIR" "#$ISSUE_NUM" "$PROJECT_GH_SLUG" "$PR_PARENT_BASE"
        fi
    fi
    cd "$ROOT_DIR"

    echo ""
fi

# --- Next steps ---
# A qualified --issue owner/repo#N (ADR-0012) must be echoed back qualified
# here too — worktree_enter.sh/worktree_remove.sh resolve a package
# worktree by matching that exact ref against its .worktree-repos header
# (find_worktree_by_issue); a bare number is ambiguous for a project that
# has more than one package worktree and would send the user to the wrong
# command. --project is included whenever this worktree was created
# against a registered project, for the same reason.
_NEXT_STEPS_ISSUE="$ISSUE_NUM"
[ -n "$ISSUE_OWNER_REPO" ] && _NEXT_STEPS_ISSUE="$ISSUE_REF"
_NEXT_STEPS_PROJECT_FLAG=""
[ -n "$PROJECT_NAME" ] && _NEXT_STEPS_PROJECT_FLAG=" --project $PROJECT_NAME"

# Shared pre-commit hook preflight (issue #272): a worktree runs the hook of
# the repository that OWNS it — the workspace's .git/hooks for a workspace
# worktree, the project checkout's for a project worktree — and that hook
# pins the interpreter that installed it. If that path is gone (a hook
# installed from a since-removed worktree's venv), every commit here fails
# with "`pre-commit` not found" unless a venv happens to be on PATH. Ask each
# checkout that commits will actually run in which common dir it belongs
# to: the worktree itself for workspace and single-repo project worktrees,
# every manifest entry for a package worktree (its container is a plain
# directory inside the project tree — asking it would walk up to the
# enclosing repo and report a hook that never runs for these commits).
_HOOK_CHECKOUTS=()
for _hook_entry in ${WT_ADDED_ENTRIES[@]+"${WT_ADDED_ENTRIES[@]}"}; do
    _HOOK_CHECKOUTS+=("${_hook_entry%%|*}")
done
[ "${#_HOOK_CHECKOUTS[@]}" -gt 0 ] || _HOOK_CHECKOUTS=("$WORKTREE_DIR")
_HOOK_SEEN=" "
for _hook_checkout in "${_HOOK_CHECKOUTS[@]}"; do
    _HOOK_COMMON="$(git -C "$_hook_checkout" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
    [ -n "$_HOOK_COMMON" ] && [ -f "$_HOOK_COMMON/hooks/pre-commit" ] || continue
    case "$_HOOK_SEEN" in *" $_HOOK_COMMON "*) continue ;; esac
    _HOOK_SEEN="$_HOOK_SEEN$_HOOK_COMMON "
    _HOOK_PY="$(sed -n 's/^INSTALL_PYTHON=//p' "$_HOOK_COMMON/hooks/pre-commit" | head -1 | tr -d "'\"")"
    if [ -n "$_HOOK_PY" ] && [ ! -x "$_HOOK_PY" ]; then
        echo "⚠️  The shared pre-commit hook points to a Python that no longer exists ($(dirname "$_HOOK_COMMON")):" >&2
        echo "     $_HOOK_PY" >&2
        echo "   Commits in this (and every) worktree of that repo will fail with '\`pre-commit\` not found'." >&2
        echo "   Fix once, from that checkout:  make -C \"$(dirname "$_HOOK_COMMON")\" repair" >&2
        echo "" >&2
    fi
done

if [ -n "$SKILL_NAME" ]; then
    echo "To enter this worktree:"
    echo "  source $SCRIPT_DIR/worktree_enter.sh --skill $SKILL_NAME --type $WORKTREE_TYPE"
    echo ""
    echo "When done, remove with:"
    echo "  $SCRIPT_DIR/worktree_remove.sh --skill $SKILL_NAME --type $WORKTREE_TYPE"
else
    _NEXT_STEPS_BP="${BACKPORT_BASE:+ --backport $BACKPORT_BASE}"
    echo "To enter this worktree:"
    echo "  source $SCRIPT_DIR/worktree_enter.sh --issue $_NEXT_STEPS_ISSUE --type $WORKTREE_TYPE$_NEXT_STEPS_PROJECT_FLAG$_NEXT_STEPS_BP"
    echo ""
    echo "When done, remove with:"
    echo "  $SCRIPT_DIR/worktree_remove.sh --issue $_NEXT_STEPS_ISSUE --type $WORKTREE_TYPE$_NEXT_STEPS_PROJECT_FLAG$_NEXT_STEPS_BP"
fi
echo ""

# Quiet mode: emit only the worktree path on the original stdout (fd 3).
if [ "$PRINT_PATH_ONLY" = true ]; then
    echo "$WORKTREE_DIR" >&3
fi
