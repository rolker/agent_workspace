#!/bin/bash
# .agent/scripts/merge_pr.sh
# Summary: Merge a PR on an issue or skill branch through the review-loop merge gate, then remove its worktree, delete the branch and sync
#
# Usage:
#   .agent/scripts/merge_pr.sh --pr <N> [--type workspace|project] [--no-roadmap-update] [--no-wait] [--allow-pending-review]
#   .agent/scripts/merge_pr.sh --pr <N> --repo <owner/repo> [--no-roadmap-update] [--no-wait] [--allow-pending-review]
#   .agent/scripts/merge_pr.sh --pr <owner/repo#N> [--no-roadmap-update] [--no-wait] [--allow-pending-review]
#
# --repo <owner/repo> (or an equivalent qualified --pr owner/repo#N) resolves
# the PR against exactly that repo — no workspace/project auto-detection —
# for a package-repo PR (ADR-0012 package worktree). Without it, behaviour
# is unchanged from before #252 PR 2.
#
# If --type is omitted, the script auto-detects by checking which worktree
# exists for the issue. If neither or both exist, it asks.
#
# Branches it merges:
#   - issue branches: feature/issue-<N> or feature/ISSUE-<N>-<description>
#     (owning repo) or feature/<repo>-issue-<N> (package-worktree sibling
#     repo, ADR-0012); the case of "issue" is ignored in both forms
#   - skill branches (issue 478): skill/<name>-<YYYYMMDD>-<HHMMSS>[-<n>],
#     the research / inspiration-tracker (workspace, or a project's home
#     repository, issue 728) and onboard-project (project repo) worktrees.
#     A project's home repository (records_home_root) that is another
#     checkout than the root's (a root that is not a git repository, or a
#     home_repo naming another) is asked too; only such a skill PR is
#     merged from it, any other is refused naming --repo. --repo naming
#     the home repository merges such a skill PR as the project's too.
#     A skill PR has no issue and so no timeline:
#     the gate is report-only for it (owner's G1), condition (a) is always
#     unmet, and the `## Merge (report-only)` record goes on the PR as a
#     comment. The roadmap step is a stated no-op. Step 4 removes the
#     worktree that has the PR's head branch checked out
#     (worktree_remove.sh --path), never the newest of that skill's name.
#   - backport branches (issue 520): feature/issue-<N>-backport-<base>,
#     made by backport.sh. Its timeline is the backport folder
#     (issue-<N>/backport-<slug>/). The roadmap step is skipped (the
#     issue's roadmap row belongs to its default-branch merge). Its base
#     must be the one its branch names, exactly: any other base, or one
#     that cannot be read, is refused before anything is pushed (exit 1),
#     in every mode, --report-only and --force-unreviewed included, for a
#     project pull request too. Without a review meeting
#     condition (a), CI stands in for the review only for a clean
#     backport (_backport_ci_bar: newest ## Backport complete, no
#     **Hand-Resolved**, no review entry after it, only records changed
#     since), judged again at the head CI is read on and the merge is
#     bound to when a push moved it after the gate (a head no longer
#     clean, or unreadable, refuses where the gate is enforced); either
#     way CI is then its check: at least one check
#     concluded success and every other success, skipped or neutral (an
#     allow-list; all skipped or neutral is `no-success`, refused); no CI,
#     never-registered, timeout, --no-wait and ci_wait=never refuse it;
#     --force-unreviewed still overrides. Step 4 removes the backport
#     worktree (by its branch, --path; a package one with --backport
#     <base> from its header), never the issue's ordinary one.
#   Any other branch is refused.
#
# Limitations:
#   - A project PR is found through the project checkout's `origin`
#     remote: it must be the PR's GitHub repository. No `origin` exits
#     early ("has no 'origin' remote configured"); an `origin` that is
#     another repository finds no open PR. Such a PR is merged by hand.
#   - If run from inside the worktree being removed, your shell's CWD
#     will be invalid after the script completes — cd to the workspace root
#
# Steps:
#   1. Roadmap update (commit + push to feature branch before merge) — skipped
#      for a package-repo PR; the roadmap lives in this repo, not the package repo
#   1.5. Review-loop merge gate (records a Merge entry; see below)
#   2. Under `ci_wait=wait` (below): decide the CI target SHA — the
#      reviewed head (pre-Step-1) when the
#      only diff since then is bookkeeping: paths this run committed itself
#      (the roadmap file, the gate's own progress.md record) or merge-time
#      document files whoever pushed them (any work-plan dir, the roadmap;
#      #323), else the actual current head (issue #284). Then wait
#      for CI on that target SHA — --no-wait skips this CI poll and the
#      review hold below — and
#      let mergeability settle, which always runs (#290): this script's own
#      Step 1 / 1.5 pushes make GitHub recompute mergeability whether or
#      not CI is waited on. Copilot's review check-run is never CI (#300):
#      its conclusion is ignored, but while it is still running the wait
#      holds the merge until it completes (or the CI timeout) unless
#      --allow-pending-review (or --no-wait) opts in. Until the review
#      commit's check-runs have been read once, the hold is unresolved:
#      no merge, and a refusal at the CI grace deadline (#323).
#      Under `ci_wait=never` no CI verdict is read (no target decision, no
#      workflow count, no check-run but the review commit's); the review
#      hold above stays, read from the commit before this run's own pushes.
#   3. Merge the PR (--merge strategy). After a failed `gh pr merge` the
#      PR's state is read (`--json state`): MERGED is success, CLOSED
#      stops. A checked head that could not be read, or a head that moved
#      since the checks, stops too. Otherwise mergeability is re-polled
#      once (CONFLICTING stops) and the merge retried once. Both attempts
#      are bound to the checked head with --match-head-commit (the first
#      only when it was read). gh's error text is shown, never matched
#      (#691).
#   4. Remove the worktree:
#      - Workspace/project (single-repo) PR: cd to root first; fails
#        safely if uncommitted changes.
#      - Package-repo PR (ADR-0012): delete the merged branch locally and on
#        origin in its own repo only, and `pull --ff-only` that repo's main
#        checkout. Then check every OTHER repo in the package worktree's
#        manifest for an open PR on its branch; if any is open, keep the
#        worktree and print which package PRs still block cleanup, otherwise
#        remove the worktree.
#   5. Delete local and remote branches (single-repo path only — step 4 already
#      did this for a package-repo PR, in its own repo). The remote branch
#      is deleted the same way on both paths (delete_remote_branch): an
#      already-gone branch counts as deleted, any other failure is printed
#      with git's stderr and marks the cleanup incomplete; a PR from a fork
#      (isCrossRepository) deletes nothing on origin and removes no local
#      worktree or branch of the same name
#   6. Pull main to sync (workspace and project repos; single-repo path only),
#      then delete the local branch (`branch -d`, after the sync so a
#      merged branch with no upstream reads as merged into HEAD)
#
# The wait step (issue #186; SHA-targeted poll and mergeability settle
# added by #284/#271) is covered by automated tests, not manual steps:
# see test_merge_pr_gate.sh's "CI wait" and "mergeability" cases, which
# drive a stubbed `gh api`/`gh pr view` through no-CI, not-yet-registered,
# pending, failed, and UNKNOWN-mergeable sequences without any network,
# auth, or throwaway PR dependency.
#
# "No CI configured" (issue 428, item 2): when no check has registered on
# the CI target, the wait ends at once with a note if the repository has
# no active workflow that could register one. `actions/workflows` lists
# GitHub's hosted features as `dynamic/...` entries even with no workflow
# file, so the count leaves out a fixed list of them
# (MERGE_PR_CI_WORKFLOW_LEAVE_OUT, with the evidence for each entry): the
# hosted reviewer, Dependabot and Pages. A leave-out acts only before any
# check registers on the pull request's head; a registered check is waited
# for as before. A list longer than one page (100) or with no `workflows`
# array is an unknown count, never 0. Known gaps, left as they are:
#   (1) a workflow file that runs only on other events (a tag, a schedule)
#       still counts, so such a repository still waits 120 s and then gets
#       the `--no-wait` hint (reading each file's `on:` is not worth it);
#   (2) a required check from an outside app with no workflow file counts
#       0, as before this change;
#   (3) the hosted coding agent's `dynamic/copilot-swe-agent/...` workflow
#       runs on its own pull-request branches, so it can register checks
#       and is counted: a repository with only the hosted reviewer and the
#       coding agent still gets the 120 s wait and the `--no-wait` hint.
#
# Whether the merge waits for CI (issue 550) is each root's choice, the
# setting `ci_wait`: `wait` (the default) or `never`, read once the PR's
# kind is known and before Step 1 pushes anything. One path for every kind:
#   - a workspace PR (a workspace skill PR too): the tracked
#     .agent/workspace_settings of the main checkout (ROOT_DIR), never the
#     copy beside this script, which may be the branch under review;
#   - a project PR (a project skill PR too): .agent/projects.d/<name>,
#     <name> the --project selection or the registry entry whose root is
#     the project checkout (never a folder's name);
#   - a package PR: the project named by its package worktree's manifest;
#     a package-repository PR with no package worktree here (or a project
#     PR merged with --repo) has no known project and waits.
# Every run prints the value and its source. An invalid value, a duplicate
# or an empty value (or a malformed projects.d file) refuses with exit 2
# before anything is pushed or merged. `--no-wait` still differs from
# `never`: it also skips the review hold, for one merge.
# .agent/scripts/ci_wait.sh prints the same value for the loop.
#
# Exit codes:
#   0 — success
#   1 — merge failed or dependency missing
#   2 — invalid arguments, or a `ci_wait` setting that cannot be read
#
# Package PRs (issue 429): an owning PR whose base differs from the
# worktree's recorded base= is a report-only gate reason, and cleanup
# fast-forwards the owning repository's own checkout from origin's base by
# name (`pull --ff-only origin <base>`, never the configured upstream) only
# when it is clean and on the PR's base, else fetches only and says so. The
# gate reads and records the owning PR (feature/issue-<N>) in the owning
# checkout; a sibling repository's PR reads no timeline and its record goes
# on that PR. The owning checkout's timeline is read only when it is its
# repository's top folder, on the PR's branch and its HEAD equals origin's
# copy (a checkout ahead of origin is not read), and then from the committed
# progress.md at that commit, never the working copy, so an uncommitted
# approval never passes. The record is committed there only when the working
# copy's progress.md is the committed one (no assume-unchanged or
# skip-worktree flag) or absent from both, else it goes on the PR with the
# reason; a refused commit or push puts progress.md back first, and a push
# that times out is settled by a bounded fetch (kept when origin has the
# record commit, else undone and posted as a PR comment). A record comment
# counts only when its first line is exactly one of the two record headings;
# the duplicate check compares with the newest record (by **When**; a tie or
# an unreadable time records again).
#
# The gate's calls to origin (its fetch, the CI-target fetch, the record
# push) are time-limited by WT_FETCH_TIMEOUT (wt_bounded_git) with no
# terminal prompt, so an SSH passphrase prompt with no agent fails at the
# limit. Run as the copy inside the PR's own worktree, it removes that
# worktree, whose worktree_remove.sh is the one running (intended, issue
# 585).

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=_issue_helpers.sh
source "$SCRIPT_DIR/_issue_helpers.sh"
# shellcheck source=_worktree_helpers.sh
source "$SCRIPT_DIR/_worktree_helpers.sh"
# shellcheck source=_resolve_default_branch.sh
source "$SCRIPT_DIR/_resolve_default_branch.sh"
# shellcheck source=_bookkeeping.sh
source "$SCRIPT_DIR/_bookkeeping.sh"
# records_path: the records gate the gate's timeline lookup passes (issue 429)
# shellcheck source=_resolve_work_plans_dir.sh
source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"
# ci_wait_for: the root's choice of CI wait (issue 550)
# shellcheck source=_ci_wait_setting.sh
source "$SCRIPT_DIR/_ci_wait_setting.sh"

PR_NUMBER=""
WORKTREE_TYPE=""
REPO_ARG=""
REPO_KIND=""   # workspace | project | package — derived from --repo when given
PROJECT_ARG="" # registered project name; selects among package worktrees that
               # host the same repo+branch under different instances
NO_ROADMAP_UPDATE=false
NO_WAIT=false
# Review-loop merge gate (issue #269 PR F). Enforced by default on
# workspace PRs since #300 (owner rule: a merge only happens when everything
# is clean unless he says skip): a gate gap refuses with exit 1 and no
# merge. --report-only restores the earlier behaviour — print what would
# have been refused, record it, proceed. --enforce is kept as an explicit
# alias of the default. Project/package PRs stay report-only in every mode
# until #265 settles where their timelines live; skill PRs (no issue, so no
# timeline) are report-only in every mode too (owner's G1, issue 478).
ENFORCE_MERGE_GATE=true
FORCE_UNREVIEWED=false
# A code-review check-run that is still running (Copilot's, #300) holds the
# merge by default even when CI is green or absent, and under
# `ci_wait=never` too: merging past an unfinished review is opt-in
# (--allow-pending-review). --no-wait skips the whole wait and so also opts
# in. Automatic Copilot review is off on every repository (owner,
# 2026-11-23; issue 452) and the loop requests none (since pull request
# 639), so such a run is one a person requested by hand. An absent
# check-run holds nothing, and a concluded one (a failure or a quota notice
# included) holds nothing either: only a review in flight is waited for.
ALLOW_PENDING_REVIEW=false

USAGE="Usage: $0 --pr <N|owner/repo#N> [--repo owner/repo] [--project <name>] [--type workspace|project] [--no-roadmap-update] [--no-wait] [--allow-pending-review] [--report-only|--enforce] [--force-unreviewed]"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --pr)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --pr" >&2; exit 2; }
            PR_NUMBER="$2"; shift 2 ;;
        --repo)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --repo" >&2; exit 2; }
            REPO_ARG="$2"; shift 2 ;;
        --project)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --project" >&2; exit 2; }
            PROJECT_ARG="$2"; shift 2 ;;
        --type)
            [[ $# -lt 2 ]] && { echo "ERROR: Missing value for --type" >&2; exit 2; }
            WORKTREE_TYPE="$2"; shift 2 ;;
        --no-roadmap-update)
            NO_ROADMAP_UPDATE=true; shift ;;
        --no-wait)
            NO_WAIT=true; shift ;;
        --allow-pending-review)
            ALLOW_PENDING_REVIEW=true; shift ;;
        --enforce)
            ENFORCE_MERGE_GATE=true; shift ;;
        --report-only)
            ENFORCE_MERGE_GATE=false; shift ;;
        --force-unreviewed)
            FORCE_UNREVIEWED=true; shift ;;
        *)
            echo "ERROR: Unknown argument: $1" >&2
            echo "$USAGE" >&2
            exit 2 ;;
    esac
done

if [[ -z "$PR_NUMBER" ]]; then
    echo "ERROR: --pr <N> is required" >&2
    echo "$USAGE" >&2
    exit 2
fi

# --- Repo-qualified PR ref: --pr owner/repo#N is equivalent to --repo
#     owner/repo --pr N. Both may be given as long as they agree. ---
if [[ "$PR_NUMBER" == */*#* ]]; then
    if [[ "$PR_NUMBER" =~ ^([^/#[:space:]]+/[^/#[:space:]]+)#([0-9]+)$ ]]; then
        _QUALIFIED_REPO="${BASH_REMATCH[1]}"
        if [[ -n "$REPO_ARG" ]] && [[ "$REPO_ARG" != "$_QUALIFIED_REPO" ]]; then
            echo "ERROR: --repo $REPO_ARG conflicts with qualified --pr $PR_NUMBER" >&2
            exit 2
        fi
        REPO_ARG="$_QUALIFIED_REPO"
        PR_NUMBER="${BASH_REMATCH[2]}"
        unset _QUALIFIED_REPO
    else
        echo "ERROR: qualified --pr must be owner/repo#N, got '$PR_NUMBER'" >&2
        exit 2
    fi
elif [[ "$PR_NUMBER" == *#* ]]; then
    echo "ERROR: qualified --pr must be owner/repo#N, got '$PR_NUMBER'" >&2
    exit 2
fi

if [[ -n "$WORKTREE_TYPE" ]] && [[ "$WORKTREE_TYPE" != "workspace" && "$WORKTREE_TYPE" != "project" ]]; then
    echo "ERROR: --type must be 'workspace' or 'project'" >&2
    exit 2
fi

# --- Resolve workspace root (main tree) ---
# Use `git worktree list --porcelain` instead of $SCRIPT_DIR/../.. so the
# resolution is correct when the script is invoked from inside a
# worktree (e.g. `make merge-pr` from a feature worktree). With the
# relative-path approach, ROOT_DIR resolved to the worktree root, not
# the main tree, so downstream worktree detection and cleanup silently
# skipped. See issue #146.
#
# git worktree list always prints the main worktree first, in absolute
# form, regardless of invocation cwd.
# `|| true` so invocation outside any repo (git fails, pipefail would
# otherwise trip set -e) falls through to the explicit empty-string
# check below with a clearer error.
ROOT_DIR=$({ git -C "$SCRIPT_DIR" worktree list --porcelain 2>/dev/null \
    | head -n1 | sed 's/^worktree //'; } || true)
if [[ -z "$ROOT_DIR" ]]; then
    echo "ERROR: merge_pr.sh must run from within a git repository" >&2
    exit 1
fi

# ---------------------------------------------------- user-tier guard (#265) ---
# This script is promoted to the user tier (.agent/user_tier_scripts.txt), so
# it can be invoked from any cwd on the machine. Refuse outside the workspace
# checkout and outside every registered project root, BEFORE any git/gh call,
# so a stray invocation in an unrelated repo touches nothing. See
# docs/decisions/0016-session-roots-and-the-user-tier.md.
registry_require_root "$ROOT_DIR" || exit 1

# --project must name a registered project, whatever --type says (issue
# #265 part 4; plan review S6): an unregistered name is refused here, once,
# instead of being compared raw against manifest headers and matching
# nothing in silence. _PROJECT_SEL is the resolved instance (a parent root
# becomes its default/only instance), the form manifest headers record.
_PROJECT_SEL=""
if [[ -n "$PROJECT_ARG" ]]; then
    _PROJECT_SEL="$(registry_resolve_project_arg "$ROOT_DIR" "$PROJECT_ARG")" || exit 1
fi

# --- Helper: find a worktree for a given branch ---
# Issue #173: asking git for the authoritative location of a branch's
# worktree side-steps every path-encoding bug: anything git tracks as a
# worktree shows up here regardless of where it lives on disk.
# Note: this awk parser assumes worktree paths do not contain newlines.
# git's own docs flag that pathological case and recommend `--porcelain -z`
# with NUL-aware parsing for true robustness. We don't bother — newlines in
# worktree paths would break a lot more than this script.
#
# This path covers single-repo project worktrees and workspace
# worktrees. ADR-0012 package worktrees (multi-repo, `.worktree-repos`
# manifest) are resolved separately below by scanning manifests, since
# they are not a single `git worktree add` against $repo.
find_worktree_for_branch() {
    local repo="$1"
    local branch="$2"
    git -C "$repo" worktree list --porcelain 2>/dev/null \
        | awk -v target="refs/heads/$branch" '
            /^worktree / { wt = substr($0, 10); next }
            /^branch /   { if ($2 == target) { print wt; exit } }
        '
}

# --- Helper: delete the PR's head branch on a checkout's origin ---
# One mechanism for every PR (issue 478; the package path's rule, factored
# out): GitHub may auto-delete the head branch on merge, so an absent ref
# (ls-remote --exit-code rc 2) is the desired end state, not a failure. A
# ref that is still there, or a remote that cannot be asked, goes through
# push --delete. A failure prints git's own stderr, naming the branch left
# behind, and returns 1; the caller marks the cleanup incomplete. `origin`
# is the PR's repository on every path: the PR was found through it.
delete_remote_branch() {  # <checkout> <branch> <label>
    local repo="$1" branch="$2" label="$3" lsr_rc=0 err=""
    # A PR from a fork: its head branch lives in the fork, and a branch of
    # the same name on origin is someone else's, so nothing is deleted.
    if [[ "${PR_CROSS_REPO:-false}" == true ]]; then
        echo "  ℹ️  Remote branch left alone: PR #${PR_NUMBER} is from a fork, so '$branch' on origin ($label) is not its head branch"
        return 0
    fi
    # The full ref name: ls-remote patterns match a ref's tail, so a bare
    # "$branch" would also match refs/heads/<x>/$branch.
    git -C "$repo" ls-remote --exit-code origin "refs/heads/$branch" >/dev/null 2>&1 || lsr_rc=$?
    if [[ $lsr_rc -eq 2 ]]; then
        echo "  ✅ Remote branch already gone ($label, auto-deleted on merge)"
        return 0
    fi
    if err="$(git -C "$repo" push origin --delete "$branch" 2>&1)"; then
        echo "  ✅ Remote branch deleted ($label)"
        return 0
    fi
    # GitHub's auto-delete can land between the ls-remote and the push:
    # the ref is gone, which is the end state wanted. Asked again by exit
    # code (rc 2: no such ref), not by git's message, which is localized.
    lsr_rc=0
    git -C "$repo" ls-remote --exit-code origin "refs/heads/$branch" >/dev/null 2>&1 || lsr_rc=$?
    if [[ $lsr_rc -eq 2 ]]; then
        echo "  ✅ Remote branch already gone ($label, auto-deleted on merge)"
        return 0
    fi
    echo "  ⚠️  Could not delete remote branch '$branch' in $label:" >&2
    echo "     ${err:-no output}" >&2
    return 1
}

# --- Discover the workspace and (optional) project remotes ---
# Workspace remote always exists (we just resolved ROOT_DIR via git).
# Project remote is only resolved when a registered project resolves. An
# empty project remote for a resolved project is a misconfiguration — surface
# it now rather than letting it manifest as a silent "PR not found"
# (issue #173 root cause).
#
# Skipped when --repo (or a qualified --pr) was given: that names the PR's
# repo explicitly, so the workspace/project two-remote auto-detection below
# is irrelevant (deliverable 1, #252 PR 2).
WS_REMOTE=$(git -C "$ROOT_DIR" remote get-url origin 2>/dev/null || echo "")
PJ_REMOTE=""
PJ_REPO_ROOT=""
# The project's checkout root (#265): an explicit --project name, the
# registered root the cwd is in, or the single registered non-parent
# project — same precedence worktree_create.sh applies (issue #265 part 4
# retired the project/ symlink step). Silent when nothing resolves and
# --type project was not given: the PR is then looked up in the workspace
# alone; a malformed registry stops the script whatever --type is;
# --repo/a qualified --pr skips this whole block, same as before.
# PJ_REPO_ROOT is the one project root every later lookup uses (#379): the
# Step 1 roadmap worktree lookup, the review gate's timeline lookup, the
# main-tree guards in front of the gate's ancestry check and its Step 1.5
# record commit, and the cleanup. It is set whenever WORKTREE_TYPE ends up
# `project`: an explicit --type project exits below when it is not, and an
# auto-detected project PR needs PJ_REMOTE, read from it. For a skill PR
# found in the project's home repository (issue 728, below) it becomes
# that home checkout once the PR is classified; PJ_PROJECT_ROOT keeps the
# registered root.
if [[ -z "$REPO_ARG" ]]; then
    _pj_root_err="$(mktemp)"
    _pj_root_rc=0
    PJ_REPO_ROOT="$(wt_resolve_project_repo_root "$ROOT_DIR" "$PROJECT_ARG" 2>"$_pj_root_err")" || _pj_root_rc=$?
    if [[ $_pj_root_rc -ne 0 ]]; then
        PJ_REPO_ROOT=""
        if [[ $_pj_root_rc -eq 2 ]] || [[ "$WORKTREE_TYPE" == "project" ]]; then
            # A malformed registry (rc 2) stops the merge whatever --type
            # is: looking the PR up in the workspace alone could match a
            # workspace PR of a project PR's number (issue #173). With
            # --type project a project root is required: fail fast with
            # the reason (ambiguous registration, no --project given, or
            # nothing registered at all) instead of running on with no
            # project checkout.
            cat "$_pj_root_err" >&2
            rm -f "$_pj_root_err"
            unset _pj_root_err
            exit 1
        fi
    fi
    rm -f "$_pj_root_err"
    unset _pj_root_err _pj_root_rc
fi
# A git root with no origin is refused below, once the home repository is
# known: a research or inspiration-tracker PR of its home repository (issue
# 728) is still found when that one has an origin.
PJ_NO_ORIGIN=false
if [[ -n "$PJ_REPO_ROOT" ]] && [[ -e "$PJ_REPO_ROOT/.git" ]]; then
    PJ_REMOTE=$(git -C "$PJ_REPO_ROOT" remote get-url origin 2>/dev/null || echo "")
    if [[ -z "$REPO_ARG" ]] && [[ -z "$PJ_REMOTE" ]] && [[ "$WORKTREE_TYPE" != "workspace" ]]; then
        PJ_NO_ORIGIN=true
    fi
fi

# --- The project's home repository (issue 728) ---
# research and inspiration-tracker make a project's skill worktree in the
# project's home repository (records_home_root, issue 726; worktree_create.sh),
# which is another checkout than PJ_REPO_ROOT when the root is not a git
# repository, or when its home_repo names another. Its origin is then asked
# too (PJ_HOME_REMOTE), and a PR found there is merged only as such a
# skill's PR: any other is refused after the branch is classified (below),
# naming --repo, the way it was merged before. Asked from the calling
# directory when it is under the root and of the root's own project (a
# root of several distros answers for the caller's distro; from the root
# itself the lookup refuses), else from the root (wt_home_lookup_dir). A
# refusal of the lookup is kept (PJ_HOME_ERR): when the PR is open in the
# workspace or the root's repository it stops the merge, as a gh failure
# on the home does (the home was not asked), unless the project has no
# home at all (PJ_HOME_NONE); when no repository has the PR open, it is
# shown in the not-found message. Skipped for --type workspace; with --repo
# it is made only for a research or inspiration-tracker branch (below).
# A separate home checkout whose origin is the root's own (PJ_HOME_SAME)
# is not asked again: a PR found in the root's repository is the same
# one, and such a skill's PR then runs on the home checkout.
PJ_PROJECT_ROOT="$PJ_REPO_ROOT"
PJ_HOME_ROOT=""
PJ_HOME_REMOTE=""
PJ_HOME_ERR=""
PJ_HOME_NONE=false
PJ_HOME_MALFORMED=false
PJ_HOME_SAME=false
PR_FROM_HOME=false
# same_remote <url> <url>: the two name one repository (equal URLs, or
# equal GitHub slugs; GitHub owner and repository names ignore case).
same_remote() {
    [[ -n "$1" && -n "$2" ]] || return 1
    [[ "$1" == "$2" ]] && return 0
    local a b
    a="$(extract_gh_slug "$1")"; b="$(extract_gh_slug "$2")"
    [[ -n "$a" && "${a,,}" == "${b,,}" ]]
}
# remote_is_repo <url> <--repo value>: the remote is the repository --repo
# names (its URL, or its GitHub slug, case ignored).
remote_is_repo() {
    [[ -n "$1" && -n "$2" ]] || return 1
    [[ "$1" == "$2" ]] && return 0
    local a
    a="$(extract_gh_slug "$1")"
    [[ -n "$a" && "${a,,}" == "${2,,}" ]]
}
# resolve_project_home <root>: sets PJ_HOME_ROOT, PJ_HOME_REMOTE,
# PJ_HOME_ERR and PJ_HOME_SAME for the project at <root>, whose origin is
# PJ_REMOTE (empty when it has none). The home is left unset when it is
# the root's own checkout.
resolve_project_home() {
    local root="$1" rootp from home errf rc=0
    rootp="$(cd "$root" 2>/dev/null && pwd -P)" || rootp=""
    from="$(wt_home_lookup_dir "$root" "$PWD")"
    errf="$(mktemp)"
    home="$(records_home_root "$from" 2>"$errf")" || rc=$?
    if [[ $rc -eq 2 ]]; then
        # A malformed settings file (or registry): the home cannot be told.
        # Kept as a refused lookup (PJ_HOME_MALFORMED), not a stop here: a
        # workspace PR's merge never reads the project's settings, so it is
        # stopped only as any refused home lookup stops it (the home was not
        # asked; --type workspace is the way around it). A PR of the root's
        # own repository stops on it with exit 2, below: its merge reads the
        # same file (ci_wait).
        PJ_HOME_MALFORMED=true
    fi
    if [[ $rc -eq 0 ]] && [[ -n "$home" ]]; then
        if [[ "$(cd "$home" 2>/dev/null && pwd -P)" != "$rootp" ]]; then
            PJ_HOME_ROOT="$home"
            PJ_HOME_REMOTE=$(git -C "$home" remote get-url origin 2>/dev/null || echo "")
            if [[ -z "$PJ_HOME_REMOTE" ]]; then
                PJ_HOME_ERR="the project's home repository $home has no 'origin' remote configured"
            elif same_remote "$PJ_HOME_REMOTE" "$PJ_REMOTE"; then
                PJ_HOME_SAME=true
            fi
        fi
    else
        PJ_HOME_ERR="$(cat "$errf")"
        # The project names no home repository and its root cannot stand
        # in for one (records_home_root's "sets no home_repo" refusal):
        # worktree_create.sh then makes no research or inspiration-tracker
        # worktree of it, so no home holds a PR to rule out (PJ_HOME_NONE).
        # Any other refusal leaves a home that could not be asked.
        if grep -q "sets no home_repo" <<< "$PJ_HOME_ERR"; then
            PJ_HOME_NONE=true
        fi
    fi
    rm -f "$errf"
}
if [[ -z "$REPO_ARG" ]] && [[ -n "$PJ_REPO_ROOT" ]] && [[ "$WORKTREE_TYPE" != "workspace" ]]; then
    resolve_project_home "$PJ_REPO_ROOT"
fi
if [[ "$PJ_NO_ORIGIN" == true ]] && { [[ -z "$PJ_HOME_REMOTE" ]] || [[ "$PJ_HOME_SAME" == true ]]; }; then
    echo "ERROR: $PJ_REPO_ROOT has no 'origin' remote configured." >&2
    echo "  Cannot resolve project PRs. Configure the remote, or pass" >&2
    echo "  --type workspace if this is intentionally workspace-only." >&2
    if [[ -n "$PJ_HOME_ERR" ]]; then
        echo "  The project's home repository, where a research or inspiration-tracker" >&2
        echo "  pull request of the project is, was not found either:" >&2
        sed 's/^/    /' <<< "$PJ_HOME_ERR" >&2
    fi
    exit 1
fi

# --- Resolve which repo owns the PR (collision-safe) ---
# PR numbers are repo-local: workspace #84 ≠ project #84. Trying repos
# in sequence and taking the first hit (the original design) silently
# picks the wrong one when both repos have an open PR with the same
# number. Query both, filter to OPEN, then:
#   0 hits → error
#   1 hit  → use it (and implicitly determine WORKTREE_TYPE if --type
#            was not supplied)
#   2 hits → error and require --type to disambiguate
# When --type IS supplied, query only the matching repo.
# When --repo (or a qualified --pr) IS supplied, query only that repo —
# this whole workspace/project disambiguation is skipped entirely.

# Query a single repo. On OPEN PR, populates QUERY_BRANCH/QUERY_TITLE
# and returns 0. On not-found OR not-OPEN, returns 1 silently. On other
# errors (auth, network), prints the error and returns 2.
# QUERY_CROSS is "true" for a PR from a fork (isCrossRepository): its head
# branch lives in the fork, not in this repository's origin.
QUERY_BRANCH=""
QUERY_TITLE=""
QUERY_CROSS=""
query_pr() {
    local remote="$1"
    local out err rc=0
    local err_file
    err_file=$(mktemp)
    out=$(gh pr view "$PR_NUMBER" -R "$remote" \
            --json state,headRefName,title,isCrossRepository 2>"$err_file") || rc=$?
    err=$(<"$err_file")
    rm -f "$err_file"

    if [[ $rc -eq 0 ]] && [[ -n "$out" ]]; then
        local state
        state=$(echo "$out" | jq -r '.state // empty')
        if [[ "$state" == "OPEN" ]]; then
            QUERY_BRANCH=$(echo "$out" | jq -r '.headRefName // empty')
            QUERY_TITLE=$(echo "$out" | jq -r '.title // empty')
            QUERY_CROSS=$(echo "$out" | jq -r '.isCrossRepository // false')
            return 0
        fi
        return 1   # exists but not OPEN — irrelevant for merge
    fi

    # Distinguish "PR not found" from auth/network errors. Silently
    # picking the only authed repo would be the same class of bug
    # we're fixing — propagate other errors and require --type.
    # Match gh's current "GraphQL: Could not resolve to a PullRequest" wording
    # plus a few likely future variants. If gh ever rephrases not-found, an
    # unmatched not-found error would surface as rc=2 (auth/network), forcing
    # the user to pass --type — annoying but not unsafe (the alternative,
    # silently picking the only authed match, is the bug class we're fixing).
    case "$err" in
        *"Could not resolve to"*|*"GraphQL: Could not"*|*"no pull"*|*"404"* \
        |*"not found"*|*"Not Found"*|*"could not find"*|*"Could not find"*)
            return 1 ;;
        *)
            echo "ERROR: gh failed against $remote:" >&2
            echo "  $err" >&2
            return 2 ;;
    esac
}

GH_REPO_ARGS=()
PR_BRANCH=""
PR_CROSS_REPO=false
PR_REPO_SLUG=""

if [[ -n "$REPO_ARG" ]]; then
    # --- Explicit repo — no workspace/project auto-detection ---
    if query_pr "$REPO_ARG"; then
        PR_BRANCH="$QUERY_BRANCH"
        PR_CROSS_REPO="$QUERY_CROSS"
        GH_REPO_ARGS=("-R" "$REPO_ARG")
        PR_REPO_SLUG="$REPO_ARG"
        # Derive what kind of repo this is from the remotes we know about,
        # and refuse a --type that contradicts it: a wrong --type would send
        # cleanup at the wrong checkout (e.g. --repo <workspace> --type
        # project would remove a project worktree after merging a workspace
        # PR). Anything that is neither the workspace nor the resolved
        # project's remote is a package repo (REPO_KIND=package): it is only
        # ever cleaned up through a matching .worktree-repos manifest, never
        # through the single-repo path.
        if [[ -n "$WS_REMOTE" ]] && _ws_slug="$(extract_gh_slug "$WS_REMOTE")" && [[ "${_ws_slug,,}" == "${REPO_ARG,,}" ]]; then
            REPO_KIND="workspace"
        elif [[ -n "$PJ_REMOTE" ]] && _pj_slug="$(extract_gh_slug "$PJ_REMOTE")" && [[ "${_pj_slug,,}" == "${REPO_ARG,,}" ]]; then
            REPO_KIND="project"
        else
            REPO_KIND="package"
        fi
        # A research or inspiration-tracker branch (issue 728) in the
        # project's home repository, named with --repo (as the collision of
        # the root's and the home's PR numbers asks): the project is
        # resolved as without --repo, and when --repo is its home
        # repository's origin the PR is that project's skill PR, cleaned up
        # in the home checkout. Anything else stays a package PR.
        if [[ "$REPO_KIND" == "package" ]] && [[ "$PR_CROSS_REPO" != true ]] \
            && [[ "$PR_BRANCH" =~ ^skill/([A-Za-z0-9_.-]+)-[0-9]{8}-[0-9]{6}(-[0-9]+)?$ ]] \
            && skill_uses_home_repo "${BASH_REMATCH[1]}"; then
            if _rh_root="$(wt_resolve_project_repo_root "$ROOT_DIR" "$PROJECT_ARG" 2>/dev/null)" && [[ -n "$_rh_root" ]]; then
                PJ_REMOTE=""
                [[ -e "$_rh_root/.git" ]] && PJ_REMOTE=$(git -C "$_rh_root" remote get-url origin 2>/dev/null || echo "")
                resolve_project_home "$_rh_root"
                if [[ -n "$PJ_HOME_ROOT" ]] && remote_is_repo "$PJ_HOME_REMOTE" "$REPO_ARG"; then
                    REPO_KIND="project"
                    PJ_REPO_ROOT="$_rh_root"
                    PJ_PROJECT_ROOT="$_rh_root"
                    PR_FROM_HOME=true
                elif [[ -z "$PJ_HOME_ROOT" ]] && [[ -n "$PJ_REMOTE" ]] && [[ -z "$PJ_HOME_ERR" ]] \
                    && remote_is_repo "$PJ_REMOTE" "$REPO_ARG"; then
                    # The root is its own home repository.
                    REPO_KIND="project"
                    PJ_REPO_ROOT="$_rh_root"
                    PJ_PROJECT_ROOT="$_rh_root"
                elif [[ "$PJ_HOME_MALFORMED" == true ]]; then
                    # --repo names the repository, so the merge goes on;
                    # whether it is the project's home cannot be told.
                    sed 's/^/WARNING: /' <<< "$PJ_HOME_ERR" >&2
                    echo "  The project's home repository could not be told, so $REPO_ARG's PR is merged" >&2
                    echo "  as a package pull request (its worktree is cleaned up only through a .worktree-repos manifest)." >&2
                fi
            fi
            unset _rh_root
        fi
        if [[ -n "$WORKTREE_TYPE" ]] && [[ "$WORKTREE_TYPE" != "$REPO_KIND" ]]; then
            echo "ERROR: --type $WORKTREE_TYPE conflicts with --repo $REPO_ARG (which is the $REPO_KIND repo)." >&2
            echo "  Drop --type; it is derived from --repo." >&2
            exit 2
        fi
        if [[ "$REPO_KIND" == "package" ]]; then
            WORKTREE_TYPE=""   # never the single-repo cleanup path
        else
            WORKTREE_TYPE="$REPO_KIND"
        fi
    else
        _rc=$?
        if [[ $_rc -eq 2 ]]; then
            exit 1
        fi
        echo "ERROR: PR #${PR_NUMBER} not open in repo $REPO_ARG." >&2
        exit 1
    fi
else
    # stop_home_not_asked <what the home is>: PR_NUMBER is open in the
    # workspace or the root's own repository (WS_HIT / PJ_HIT) while the
    # project's home repository was not asked (PJ_HOME_ERR says why), so a
    # PR of the same number there is not ruled out. Exits 1.
    stop_home_not_asked() {
        echo "ERROR: PR #${PR_NUMBER} is open in the $($WS_HIT && echo workspace || echo "project's") repository, but the project's home" >&2
        echo "  repository $1, where a research or inspiration-tracker pull request" >&2
        echo "  of the project is, could not be asked, so a PR of the same number there was not ruled out:" >&2
        sed 's/^/    /' <<< "$PJ_HOME_ERR" >&2
        if $WS_HIT; then
            echo "  Pass --type workspace to merge the workspace's PR, or --repo <owner/repo> to name another." >&2
        else
            echo "  Pass --repo <owner/repo> to name the one to merge (the root's own pull request is then" >&2
            echo "  merged as a package pull request: its worktree is cleaned up only through a" >&2
            echo "  .worktree-repos manifest)." >&2
        fi
        echo "  Nothing was merged." >&2
        exit 1
    }
    WS_HIT=false; WS_BRANCH=""; WS_TITLE=""; WS_CROSS=false
    PJ_HIT=false; PJ_BRANCH=""; PJ_TITLE=""; PJ_CROSS=false
    HM_HIT=false; HM_BRANCH=""; HM_TITLE=""; HM_CROSS=false

    if [[ -z "$WORKTREE_TYPE" || "$WORKTREE_TYPE" == "workspace" ]] && [[ -n "$WS_REMOTE" ]]; then
        if query_pr "$WS_REMOTE"; then
            WS_HIT=true
            WS_BRANCH="$QUERY_BRANCH"
            WS_TITLE="$QUERY_TITLE"
            WS_CROSS="$QUERY_CROSS"
        elif [[ $? -eq 2 ]]; then
            echo "  Pass --type to bypass auto-detection." >&2
            exit 1
        fi
    fi

    if [[ -z "$WORKTREE_TYPE" || "$WORKTREE_TYPE" == "project" ]] && [[ -n "$PJ_REMOTE" ]]; then
        if query_pr "$PJ_REMOTE"; then
            PJ_HIT=true
            PJ_BRANCH="$QUERY_BRANCH"
            PJ_TITLE="$QUERY_TITLE"
            PJ_CROSS="$QUERY_CROSS"
        elif [[ $? -eq 2 ]]; then
            echo "  Pass --type to bypass auto-detection." >&2
            exit 1
        fi
    fi

    # The home repository is asked last. A gh failure there stops the
    # merge when the PR number is open elsewhere, as a failure on the
    # workspace or the root does (issue #173): the PR meant may be the
    # home's, and merging the other one of the same number is the bug
    # class that rule guards against. --repo (or --type workspace for a
    # workspace PR, which does not ask the home) names the one to merge.
    # When the number is open nowhere else, the error is kept in
    # PJ_HOME_ERR and shown in the not-found message. A refused home
    # lookup (no PJ_HOME_REMOTE to ask) stops the same way (issue 728).
    if [[ -z "$WORKTREE_TYPE" || "$WORKTREE_TYPE" == "project" ]] && [[ -n "$PJ_HOME_REMOTE" ]] && [[ "$PJ_HOME_SAME" != true ]]; then
        _hm_errf="$(mktemp)"
        _hm_rc=0
        query_pr "$PJ_HOME_REMOTE" 2>"$_hm_errf" || _hm_rc=$?
        if [[ $_hm_rc -eq 0 ]]; then
            HM_HIT=true
            HM_BRANCH="$QUERY_BRANCH"
            HM_TITLE="$QUERY_TITLE"
            HM_CROSS="$QUERY_CROSS"
        elif [[ $_hm_rc -eq 2 ]]; then
            PJ_HOME_ERR="$(cat "$_hm_errf")"
            if $WS_HIT || $PJ_HIT; then
                rm -f "$_hm_errf"
                stop_home_not_asked "($PJ_HOME_REMOTE)"
            fi
        fi
        rm -f "$_hm_errf"
        unset _hm_errf _hm_rc
    elif [[ -z "$WORKTREE_TYPE" || "$WORKTREE_TYPE" == "project" ]] && [[ -n "$PJ_HOME_ERR" ]] \
        && [[ "$PJ_HOME_NONE" != true ]] && { $WS_HIT || $PJ_HIT; }; then
        if $PJ_HIT && [[ "$PJ_HOME_MALFORMED" == true ]]; then
            # A malformed settings file (or registry) and a PR of the
            # root's own repository, whose merge reads that file: the file
            # is the error to fix.
            cat <<< "$PJ_HOME_ERR" >&2
            $WS_HIT && echo "  (PR #${PR_NUMBER} is open in the workspace too: --type workspace merges that one.)" >&2
            echo "  Nothing was pushed or merged." >&2
            exit 2
        fi
        # The home lookup refused (a root of several distros asked from
        # the root itself, an adapter failure, a malformed settings file)
        # or the home has no origin: the home was never asked, the same gap
        # as a gh failure there.
        stop_home_not_asked "(not resolved)"
    fi

    if $PJ_HIT && $HM_HIT; then
        # Both are project repositories, so --type cannot tell them apart.
        echo "ERROR: PR #${PR_NUMBER} is open in the project's repository and in its home repository:" >&2
        echo "  project: $PJ_TITLE" >&2
        echo "  home:    $HM_TITLE ($(extract_gh_slug "$PJ_HOME_REMOTE"))" >&2
        $WS_HIT && echo "  (and in the workspace: $WS_TITLE)" >&2
        echo "  Pass --repo <owner/repo> to name the one to merge: a research or inspiration-tracker" >&2
        echo "  pull request of the home repository is still merged as the project's, while the root's" >&2
        echo "  own pull request is merged as a package pull request (its worktree is cleaned up only" >&2
        echo "  through a .worktree-repos manifest; an onboard-project pull request is refused there)." >&2
        echo "  Nothing was merged." >&2
        exit 2
    elif $WS_HIT && { $PJ_HIT || $HM_HIT; }; then
        echo "ERROR: PR #${PR_NUMBER} is open in BOTH repos:" >&2
        echo "  workspace: $WS_TITLE" >&2
        if $PJ_HIT; then
            echo "  project:   $PJ_TITLE" >&2
        else
            echo "  project:   $HM_TITLE (the project's home repository)" >&2
        fi
        echo "  Pass --type workspace or --type project to disambiguate." >&2
        exit 2
    elif $WS_HIT; then
        WORKTREE_TYPE="workspace"
        PR_BRANCH="$WS_BRANCH"
        PR_CROSS_REPO="$WS_CROSS"
        # Set -R for the workspace too — `gh pr merge` without -R falls back to
        # the CWD's git remote, which is the project repo when the script is
        # invoked from a project worktree (or anywhere else not under the
        # workspace tree). Without this, query_pr could correctly identify the
        # workspace PR while the actual merge step targets the wrong repo.
        GH_REPO_ARGS=("-R" "$WS_REMOTE")
        PR_REPO_SLUG="$(extract_gh_slug "$WS_REMOTE")"
    elif $PJ_HIT; then
        WORKTREE_TYPE="project"
        PR_BRANCH="$PJ_BRANCH"
        PR_CROSS_REPO="$PJ_CROSS"
        GH_REPO_ARGS=("-R" "$PJ_REMOTE")
        PR_REPO_SLUG="$(extract_gh_slug "$PJ_REMOTE")"
    elif $HM_HIT; then
        WORKTREE_TYPE="project"
        PR_BRANCH="$HM_BRANCH"
        PR_CROSS_REPO="$HM_CROSS"
        PR_FROM_HOME=true
        GH_REPO_ARGS=("-R" "$PJ_HOME_REMOTE")
        PR_REPO_SLUG="$(extract_gh_slug "$PJ_HOME_REMOTE")"
    else
        if [[ -n "$WORKTREE_TYPE" ]]; then
            echo "ERROR: PR #${PR_NUMBER} not open in $WORKTREE_TYPE repo." >&2
        else
            echo "ERROR: PR #${PR_NUMBER} not open in either workspace or project." >&2
        fi
        if [[ -n "$PJ_HOME_ERR" ]]; then
            # A research or inspiration-tracker PR of a project is in its
            # home repository, which could not be asked (issue 728): its
            # lookup refused, it has no origin, or gh failed there.
            echo "  The project's home repository, where a research or inspiration-tracker" >&2
            echo "  pull request of the project is, was not asked:" >&2
            sed 's/^/    /' <<< "$PJ_HOME_ERR" >&2
        fi
        exit 1
    fi
fi

# Branch classifier. Issue number extraction accepts both issue branch
# shapes: the owning repo's feature/issue-<N> (AGENTS.md's
# feature/ISSUE-<N>-<description> too), and a package-worktree sibling
# repo's feature/<repo>-issue-<N> (ADR-0012; repo name only, no owner).
# The case of "issue" is ignored in both, as every other branch parser
# does (records_backport_sub, wt_branch_backport_base; issue 755). A
# skill worktree's branch, skill/<name>-<YYYYMMDD>-<HHMMSS> with
# worktree_create.sh's optional -<n> suffix (issue 478), sets SKILL_PR
# and leaves ISSUE_NUM empty: every issue-derived step below (roadmap,
# timeline read and record, issue worktree removal) is skipped for it,
# by name.
SKILL_PR=false
SKILL_NAME=""
# The owning form is matched first: the sibling form's greedy repo part
# would read feature/issue-520-backport-jazzy-issue-42 (a backport branch,
# issue 520), in any case, as issue 42. The class is spelled out rather
# than using sed's I flag, which BSD sed lacks.
if [[ "$PR_BRANCH" =~ ^feature/[Ii][Ss][Ss][Uu][Ee]-([0-9]+) ]]; then
    ISSUE_NUM="${BASH_REMATCH[1]}"
else
    ISSUE_NUM=$(echo "$PR_BRANCH" | sed -nE 's#^feature/([A-Za-z0-9_.-]+-)?[Ii][Ss][Ss][Uu][Ee]-([0-9]+).*#\2#p')
fi
if [[ -z "$ISSUE_NUM" ]]; then
    # Only a skill on worktree_create.sh's allowlist (ALLOWED_SKILLS, the
    # one list, in _worktree_helpers.sh): a hand-named skill/<other>-...
    # branch is no skill worktree's, and taking it as one would skip the
    # gate a workspace PR has enforced.
    # It must also be in a repository that skill makes worktrees of
    # (skill_worktree_types: onboard-project the project, research and
    # inspiration-tracker the workspace or a project, issue 728), and not
    # from a fork: a fork's branch is no worktree here.
    if [[ "$PR_BRANCH" =~ ^skill/([A-Za-z0-9_.-]+)-([0-9]{8}-[0-9]{6})(-[0-9]+)?$ ]] \
        && is_allowed_skill "${BASH_REMATCH[1]}"; then
        SKILL_NAME="${BASH_REMATCH[1]}"
        _sk_types="$(skill_worktree_types "$SKILL_NAME" | sed 's/ / or /g')"
        if [[ "$PR_CROSS_REPO" == true ]]; then
            echo "ERROR: PR #${PR_NUMBER} ('$PR_BRANCH') is from a fork; a skill pull request is merged only from a" >&2
            echo "  skill worktree's branch in the ${_sk_types} repository itself. Nothing was merged." >&2
            exit 1
        fi
        if ! skill_worktree_type_ok "$SKILL_NAME" "${WORKTREE_TYPE:-package}"; then
            echo "ERROR: PR #${PR_NUMBER} ('$PR_BRANCH') is in the ${WORKTREE_TYPE:-package} repository, but skill" >&2
            echo "  '$SKILL_NAME' makes ${_sk_types} worktrees only; it is not merged as a skill PR. Nothing was merged." >&2
            exit 1
        fi
        unset _sk_types
        SKILL_PR=true
    else
        echo "ERROR: Could not extract issue number from branch '$PR_BRANCH'" >&2
        echo "Expected pattern: feature/issue-<N>, feature/ISSUE-<N>-<desc>," >&2
        echo "feature/<repo>-issue-<N> (package-worktree sibling repo)," >&2
        echo "or skill/<name>-<YYYYMMDD>-<HHMMSS>[-<n>] (skill worktree)" >&2
        echo "  (<name> is one of the skill worktree allowlist: ${ALLOWED_SKILLS[*]})" >&2
        exit 1
    fi
fi
# A PR found in the project's home repository alone (issue 728): only a
# research or inspiration-tracker PR is merged from there, and every later
# project step (the gate's worktree lookup, the cleanup, the branch delete
# and the sync) then runs on the home checkout. Any other PR there is
# refused before anything runs, as it was before the home repository was
# asked (it was not found then): its repository is named with --repo, and
# it is merged as a package PR.
if [[ "$PR_FROM_HOME" == true ]]; then
    if [[ "$SKILL_PR" != true ]] || ! skill_uses_home_repo "$SKILL_NAME"; then
        echo "ERROR: PR #${PR_NUMBER} ('$PR_BRANCH') is in ${PR_REPO_SLUG:-$PJ_HOME_REMOTE}, the project's home repository ($PJ_HOME_ROOT)," >&2
        echo "  not the project root's own repository; from there only a research or inspiration-tracker" >&2
        echo "  skill pull request is merged without --repo. Pass --repo ${PR_REPO_SLUG:-<owner/repo>} to merge it as a" >&2
        echo "  package pull request. Nothing was merged." >&2
        exit 1
    fi
    PJ_REPO_ROOT="$PJ_HOME_ROOT"
elif [[ "$PJ_HOME_SAME" == true ]] && [[ "$WORKTREE_TYPE" == "project" ]] \
    && [[ "$SKILL_PR" == true ]] && skill_uses_home_repo "$SKILL_NAME"; then
    # The home checkout shares the root's origin, so the PR found there is
    # the home's too, and its worktree is of the home checkout.
    PJ_REPO_ROOT="$PJ_HOME_ROOT"
elif [[ "$WORKTREE_TYPE" == "project" ]] && [[ "$SKILL_PR" == true ]] && skill_uses_home_repo "$SKILL_NAME" \
    && { [[ -n "$PJ_HOME_ROOT" ]] || [[ -n "$PJ_HOME_ERR" ]]; }; then
    # A research or inspiration-tracker PR in the root's own repository
    # while the project's home is another repository, or its lookup
    # refused: such a skill's worktrees are made only in the home
    # (worktree_create.sh), so this branch is no worktree of it. The
    # --repo path refuses the same case.
    echo "ERROR: PR #${PR_NUMBER} ('$PR_BRANCH') is in the project root's own repository, but a $SKILL_NAME" >&2
    echo "  worktree of the project is made only in its home repository, so it is not merged as a skill PR." >&2
    if [[ -n "$PJ_HOME_ERR" ]]; then
        echo "  The project's home repository could not be resolved:" >&2
        sed 's/^/    /' <<< "$PJ_HOME_ERR" >&2
    else
        echo "  The project's home repository: $PJ_HOME_ROOT" >&2
    fi
    echo "  Nothing was merged." >&2
    exit 1
fi

echo "========================================"
if [[ "$SKILL_PR" == true ]]; then
    echo "Merging PR #${PR_NUMBER} (skill ${SKILL_NAME})"
else
    echo "Merging PR #${PR_NUMBER} (issue #${ISSUE_NUM})"
fi
echo "========================================"

# --- Manifest-driven worktree lookup (ADR-0012 package worktrees) ---
# Scan every `.worktree-repos` manifest for an entry whose owning repo
# matches PR_REPO_SLUG and whose recorded branch matches PR_BRANCH:
# under every registered non-parent root's worktree dir (#265; the
# worktrees/project/<name>/ fallback was retired in part 4). Directory
# names are never parsed for this shape — only the manifest's entries (and
# header) are read. A miss here (no manifest matches, e.g. a single-repo
# project PR or a workspace PR) falls
# back to find_worktree_for_branch below, unchanged from before #252 PR 2.
PKG_WT_DIR=""
PKG_WT_PROJECT=""
PKG_WT_ISSUE=""
# The header's base= (issue 429): the base the owning repository's branch
# started from and its pull request should target. Empty for a worktree
# that records none.
PKG_WT_BASE=""
# The owning checkout's path relative to the worktree (issue 429 part 2):
# the matched entry's own relative path when the PR's branch is the owning
# repository's feature/issue-<N>, else empty (a sibling repository's PR).
# Carried inside the _PKG_MATCHES record, like the base, so a later manifest
# or the --project filter cannot leave it describing another worktree.
PKG_OWN_REL=""
declare -a _PKG_MATCHES=()
if [[ -n "$PR_REPO_SLUG" ]]; then
    declare -a _PKG_MANIFESTS=()
    while IFS=$'\t' read -r _reg_name _reg_dir; do
        [[ -z "$_reg_dir" ]] && continue
        for _m in "$_reg_dir"/*/.worktree-repos; do
            [[ -f "$_m" ]] && _PKG_MANIFESTS+=("$_m")
        done
    done < <(wt_registry_worktree_dirs "$ROOT_DIR" 2>/dev/null)
    unset _reg_name _reg_dir _m
    for _manifest in "${_PKG_MANIFESTS[@]:-}"; do
        [[ -f "$_manifest" ]] || continue
        _wtdir="$(dirname "$_manifest")"
        _entries="$(wt_read_manifest "$_wtdir")"
        _found=false
        while IFS=$'\t' read -r _m_origin _m_rel _m_branch; do
            [[ -z "$_m_origin" ]] && continue
            [[ "$_m_branch" != "$PR_BRANCH" ]] && continue
            _m_remote="$(git -C "$_m_origin" remote get-url origin 2>/dev/null || echo "")"
            _m_slug="$(extract_gh_slug "$_m_remote")"
            if [[ -n "$_m_slug" ]] && [[ "$_m_slug" == "$PR_REPO_SLUG" ]]; then
                _found=true
                break
            fi
        done <<< "$_entries"
        if [[ "$_found" == true ]]; then
            # Header fields read directly (not via wt_read_manifest's own
            # side-effect globals, which a `$(...)` call above would discard —
            # see the worktree_list.sh fix in PR 1's post-review pass).
            _header="$(head -n1 "$_manifest")"
            _hdr_project="$(sed -n 's/^# project=\([^ ]*\).*/\1/p' <<< "$_header")"
            _hdr_issue="$(sed -n 's/.* issue=\([^ ]*\).*/\1/p' <<< "$_header")"
            _hdr_base="$(sed -n 's/.* base=\([^ ]*\).*/\1/p' <<< "$_header")"
            # --project narrows to one registered instance; otherwise collect
            # every match — the same repo+branch can be worktreed under more
            # than one ros2_colcon instance (each has its own checkout), and
            # glob order must not silently pick one. The manifest header
            # stores the RESOLVED instance name (worktree_create resolves a
            # parent such as demo to demo-rolling before writing it), so the
            # selector is resolved the same way before comparing; the raw
            # --project value stays for user-facing messages.
            if [[ -n "$_PROJECT_SEL" ]]; then
                if [[ "$_hdr_project" != "$_PROJECT_SEL" ]]; then
                    continue
                fi
            fi
            # The owning entry is the one on owning_branch_of's branch
            # (feature/issue-<N>, or feature/issue-<N>-backport-<base> in a
            # backport worktree, issue 520: the one rule issue_checkout_of
            # applies); a sibling repository's entry
            # (feature/<repo>-issue-<N>) records none.
            _own_rel=""
            if [[ -n "$ISSUE_NUM" ]] && _own_branch="$(owning_branch_of "$_wtdir" "$ISSUE_NUM")" \
                && [[ "$_m_branch" == "$_own_branch" ]]; then
                _own_rel="$_m_rel"
            fi
            # One tab-separated record per match, read back below with a
            # tab IFS, which collapses empty fields: an empty value is
            # written as "-" (no project, issue, branch or path is named
            # "-") and mapped back on read, so a later field never shifts left.
            _PKG_MATCHES+=("$_wtdir"$'\t'"${_hdr_project:--}"$'\t'"${_hdr_issue:--}"$'\t'"${_hdr_base:--}"$'\t'"${_own_rel:--}")
        fi
    done
    if [[ "${#_PKG_MATCHES[@]}" -gt 1 ]]; then
        echo "ERROR: $PR_REPO_SLUG branch '$PR_BRANCH' is worktreed under more than one project:" >&2
        for _pm in "${_PKG_MATCHES[@]}"; do
            IFS=$'\t' read -r _pm_dir _pm_project _pm_issue _pm_base _pm_own <<< "$_pm"
            [[ "$_pm_project" == "-" ]] && _pm_project=""
            echo "  --project $_pm_project   ($_pm_dir)" >&2
        done
        echo "  Pass --project <name> to say which one this merge cleans up. Nothing was merged." >&2
        exit 2
    elif [[ "${#_PKG_MATCHES[@]}" -eq 1 ]]; then
        IFS=$'\t' read -r PKG_WT_DIR PKG_WT_PROJECT PKG_WT_ISSUE PKG_WT_BASE PKG_OWN_REL <<< "${_PKG_MATCHES[0]}"
        [[ "$PKG_WT_PROJECT" == "-" ]] && PKG_WT_PROJECT=""
        [[ "$PKG_WT_ISSUE" == "-" ]] && PKG_WT_ISSUE=""
        [[ "$PKG_WT_BASE" == "-" ]] && PKG_WT_BASE=""
        [[ "$PKG_OWN_REL" == "-" ]] && PKG_OWN_REL=""
    fi
    unset _manifest _wtdir _entries _found _m_origin _m_rel _m_branch _m_remote _m_slug _header _hdr_project _hdr_issue _hdr_base _own_rel _own_branch _pm _pm_dir _pm_project _pm_issue _pm_base _pm_own
fi
IS_PACKAGE_PR=false
[[ -n "$PKG_WT_DIR" ]] && IS_PACKAGE_PR=true
# A backport pull request (issue 520): its head branch is
# feature/issue-<N>-backport-<base> (records_backport_sub names its records
# folder from it). BACKPORT_BASE is <base> as the branch spells it; a
# package backport worktree's header records it as backport= too
# (PKG_WT_BACKPORT, read for Step 4's removal).
BACKPORT_PR=false
BACKPORT_BASE=""
PKG_WT_BACKPORT=""
if [[ -n "$ISSUE_NUM" ]] && [[ -n "$(records_backport_sub "$ISSUE_NUM" "$PR_BRANCH")" ]]; then
    BACKPORT_PR=true
    BACKPORT_BASE="$(wt_branch_backport_base "$PR_BRANCH")"
    if [[ -n "$PKG_WT_DIR" ]]; then
        PKG_WT_BACKPORT="$(wt_backport_base_of "$PKG_WT_DIR")" || {
            echo "ERROR: the package worktree $PKG_WT_DIR of backport PR #${PR_NUMBER} has a header backport.sh did not write (above). Nothing was merged." >&2
            exit 2
        }
        # The worktree that holds the branch is that base's backport: its
        # header names the same base, exactly (bases that differ only in
        # case never share a backport worktree).
        if [[ "$PKG_WT_BACKPORT" != "$BACKPORT_BASE" ]]; then
            echo "ERROR: backport PR #${PR_NUMBER} is for base '$BACKPORT_BASE', but the package worktree $PKG_WT_DIR holding its branch records backport=${PKG_WT_BACKPORT:-(none)}. Nothing was merged." >&2
            exit 2
        fi
    fi
fi
# Skill worktrees are single-repository workspace or project worktrees
# (worktree_create.sh); a skill branch in a package repository is nothing
# this script knows how to clean up, so it is refused before anything runs.
if [[ "$SKILL_PR" == true ]] && { [[ "$IS_PACKAGE_PR" == true ]] || [[ "${REPO_KIND:-}" == "package" ]]; }; then
    echo "ERROR: PR #${PR_NUMBER} is a skill branch ('$PR_BRANCH') in package repository ${PR_REPO_SLUG:-?};" >&2
    echo "  skill pull requests are merged only for the workspace or the project repository. Nothing was merged." >&2
    exit 1
fi

# --- Whether this merge waits for CI: the root's ci_wait (issue 550) ---
# Read now, with the kind known and before Step 1 pushes anything, so an
# invalid setting refuses with nothing pushed or merged. Read from the main
# checkout (ROOT_DIR), never from beside this script (see the header).
CI_WAIT=""
CI_WAIT_SOURCE=""
_ciw_kind=""
_ciw_name=""
if [[ "$IS_PACKAGE_PR" == true ]]; then
    if [[ -n "$PKG_WT_PROJECT" ]]; then
        _ciw_kind=project; _ciw_name="$PKG_WT_PROJECT"
    else
        CI_WAIT_SOURCE="default: the package worktree's manifest names no project"
    fi
elif [[ "${REPO_KIND:-}" == "package" ]]; then
    CI_WAIT_SOURCE="default: no package worktree here names this repository's project"
elif [[ "$WORKTREE_TYPE" == "workspace" ]]; then
    _ciw_kind=workspace
elif [[ "$WORKTREE_TYPE" == "project" ]]; then
    if [[ -n "$_PROJECT_SEL" ]]; then
        _ciw_name="$_PROJECT_SEL"
    elif [[ -n "$PJ_PROJECT_ROOT" ]]; then
        # The registered root, also for a PR of its home repository.
        _ciw_name="$(ci_wait_project_of_root "$ROOT_DIR" "$PJ_PROJECT_ROOT" 2>/dev/null)" || _ciw_name=""
    fi
    if [[ -n "$_ciw_name" ]]; then
        _ciw_kind=project
    else
        CI_WAIT_SOURCE="default: no registered project has this checkout as its root"
    fi
else
    CI_WAIT_SOURCE="default: this pull request's root is not known"
fi
if [[ -n "$_ciw_kind" ]]; then
    _ciw_rc=0
    if [[ "$_ciw_kind" == workspace ]]; then
        _ciw_out="$(ci_wait_for "$ROOT_DIR" workspace)" || _ciw_rc=$?
    else
        _ciw_out="$(ci_wait_for "$ROOT_DIR" project "$_ciw_name")" || _ciw_rc=$?
    fi
    if [[ $_ciw_rc -ne 0 ]]; then
        {
            echo "ERROR: the ci_wait setting for this pull request's root cannot be read (reasons above)."
            echo "  Allowed values: wait (the default) or never. Fix it (for a project:"
            echo "  .agent/scripts/project_setting.sh set <name> ci_wait=wait|never) and re-run."
            echo "  Nothing was pushed or merged."
        } >&2
        exit 2
    fi
    CI_WAIT="${_ciw_out%%$'\t'*}"
    CI_WAIT_SOURCE="${_ciw_out#*$'\t'}"
else
    CI_WAIT="$CI_WAIT_DEFAULT"
fi
# Fail closed: only `wait` and `never` mean anything below. Any other value
# (empty, or a reader that changed shape) refuses here, before Step 1 pushes,
# never falls through to a branch that skips the wait.
if [[ "$CI_WAIT" != wait && "$CI_WAIT" != never ]]; then
    {
        echo "ERROR: the ci_wait setting for this pull request's root resolved to '${CI_WAIT}' (${CI_WAIT_SOURCE:-no source}),"
        echo "  which is neither wait nor never. Nothing was pushed or merged."
    } >&2
    exit 2
fi
echo "  ci_wait=${CI_WAIT} (${CI_WAIT_SOURCE})"
unset _ciw_kind _ciw_name _ciw_rc _ciw_out

# --- Capture the reviewed head, before any push this run makes (#284) ---
# This is the SHA a `## Local Review` / `## Integrated Review` entry
# correlates with, and the SHA CI is already considered verified for.
# Read once here and reuse it for the Step 1.5 gate's own headRefOid /
# comments / body fetch below, instead of a second `gh pr view` call.
_head_json=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json headRefOid,comments,body,baseRefName 2>/dev/null || echo "")
HEAD_REVIEWED=""
[[ -n "$_head_json" ]] && HEAD_REVIEWED=$(jq -r '.headRefOid // empty' <<<"$_head_json" 2>/dev/null || echo "")
# The branch the PR targets, from the same read (issue 429): the gate
# compares it with a package worktree's recorded base, and Step 4 pulls the
# owning repository's own checkout only when it sits on it. Empty when it
# could not be read.
PR_BASE_REF=""
[[ -n "$_head_json" ]] && PR_BASE_REF=$(jq -r '.baseRefName // empty' <<<"$_head_json" 2>/dev/null || echo "")
# A backport pull request (issue 520) targets the base its branch names,
# exactly: feature/issue-<N>-backport-<base> into <base>. The branch name is
# reserved for that form, so any other base, or one that cannot be read, is
# refused before anything is pushed or merged, in every mode (workspace or
# project, --report-only and --force-unreviewed included): merging it would
# put the backport's picks into another branch.
if [[ "$BACKPORT_PR" == true ]]; then
    if [[ -z "$PR_BASE_REF" ]]; then
        echo "ERROR: backport PR #${PR_NUMBER}'s base branch could not be read, so it was not compared with '$BACKPORT_BASE', the base its branch $PR_BRANCH names. Nothing was merged." >&2
        exit 1
    elif [[ "$PR_BASE_REF" != "$BACKPORT_BASE" ]]; then
        echo "ERROR: backport PR #${PR_NUMBER} targets '$PR_BASE_REF', but its branch $PR_BRANCH is a backport to '$BACKPORT_BASE'. Retarget it to '$BACKPORT_BASE' (gh pr edit ${PR_NUMBER} --base '$BACKPORT_BASE'). Nothing was merged." >&2
        exit 1
    fi
fi

# Paths this run's own steps commit, so the Step 3 CI-target decision can
# tell "the head moved because this script updated a document it owns" from
# "the head moved for any other reason". Populated only when the commit
# actually lands (not merely staged).
declare -a _STEP1_COMMITTED_PATHS=()
_STEP15_COMMITTED_PATH=""
# The SHA of every commit this run makes on the PR branch (Step 1's roadmap
# commit, Step 1.5's record commit), so the CI wait can find the head
# before this run's own pushes (the review-hold SHA, #323). Added when the
# commit lands, not when its own push does: Step 1's push can fail and
# Step 1.5's push then carries that commit to origin. Removed again only
# when the commit itself is undone (Step 1.5's refused push).
declare -a _RUN_COMMITTED_SHAS=()

# --- Step 1: Roadmap update (pre-merge) ---
if [[ "$NO_ROADMAP_UPDATE" == false ]]; then
    if [[ "$IS_PACKAGE_PR" == true ]] || [[ "${REPO_KIND:-}" == "package" ]]; then
        echo "  Package PR (repo: $PR_REPO_SLUG) — skipping roadmap update"
        echo "  (the roadmap lives in this repo, not the package repo)"
    elif [[ "$SKILL_PR" == true ]]; then
        echo "  Skill PR — no issue to mark done, skipping roadmap update"
    elif [[ "$BACKPORT_PR" == true ]]; then
        # Issue 520: the issue's roadmap row is ticked by its default-branch
        # merge, never by a backport to a second branch.
        echo "  Backport PR: the issue's roadmap row belongs to its default-branch merge — skipping roadmap update"
    else
        echo "  Checking roadmap for #${ISSUE_NUM}..."

        # Resolve the worktree that has the feature branch checked out via
        # find_worktree_for_branch (issue #173) — git is the authority on
        # where worktrees live, so we don't have to re-encode path
        # conventions here. For project worktrees, list against the project
        # repo since project worktrees are tracked there.
        _WT_REPO="$ROOT_DIR"
        [[ "$WORKTREE_TYPE" == "project" ]] && _WT_REPO="$PJ_REPO_ROOT"
        _WT_ROOT=$(find_worktree_for_branch "$_WT_REPO" "$PR_BRANCH")

        if [[ -z "$_WT_ROOT" ]]; then
            echo "  ⚠️  No worktree found for issue #${ISSUE_NUM} — skipping roadmap update"
        else
            # Belt-and-braces: confirm git's worktree-list output really is on
            # the expected branch (handles a detached-HEAD edge case where the
            # `branch ` line was present but transient).
            _WT_BRANCH=$(git -C "$_WT_ROOT" branch --show-current 2>/dev/null || echo "")
            if [[ "$_WT_BRANCH" != "$PR_BRANCH" ]]; then
                echo "  ⚠️  Worktree is on '${_WT_BRANCH:-unknown}', expected '$PR_BRANCH' — skipping roadmap update"
            else
                # Run update_roadmap.sh in the worktree (stdout = changed file paths, stderr = status)
                _CHANGED_FILES=$("$SCRIPT_DIR/update_roadmap.sh" --issue "$ISSUE_NUM" --root "$_WT_ROOT" || true)

                if [[ -n "$_CHANGED_FILES" ]]; then
                    echo "  Committing roadmap update to feature branch..."
                    _WT_TOPLEVEL=$(git -C "$_WT_ROOT" rev-parse --show-toplevel 2>/dev/null || echo "")

                    if [[ -z "$_WT_TOPLEVEL" ]]; then
                        echo "  ⚠️  Unable to resolve worktree root — skipping roadmap commit"
                    else
                        # Stage changed files using paths relative to the worktree root
                        declare -a _ROADMAP_STAGED_PATHS=()
                        while IFS= read -r changed_file; do
                            [[ -z "$changed_file" ]] && continue
                            case "$changed_file" in
                                "${_WT_TOPLEVEL}"/*)
                                    _REL="${changed_file#"${_WT_TOPLEVEL}/"}"
                                    git -C "$_WT_ROOT" add -- "$_REL" 2>/dev/null && _ROADMAP_STAGED_PATHS+=("$_REL")
                                    ;;
                                *)
                                    echo "  ⚠️  Skipping non-repo path: $changed_file" >&2
                                    ;;
                            esac
                        done <<< "$_CHANGED_FILES"

                        if git -C "$_WT_ROOT" diff --cached --quiet 2>/dev/null; then
                            echo "  ⚠️  No staged changes — skipping roadmap commit"
                        else
                            if git -C "$_WT_ROOT" commit -m "Update roadmap: mark #${ISSUE_NUM} as done" 2>/dev/null; then
                                echo "  ✅ Roadmap updated"
                                [[ "${#_ROADMAP_STAGED_PATHS[@]}" -gt 0 ]] && _STEP1_COMMITTED_PATHS+=("${_ROADMAP_STAGED_PATHS[@]}")
                                _step1_sha=$(git -C "$_WT_ROOT" rev-parse HEAD 2>/dev/null || echo "")
                                [[ -n "$_step1_sha" ]] && _RUN_COMMITTED_SHAS+=("$_step1_sha")
                            else
                                echo "  ⚠️  Roadmap commit failed — proceeding with merge"
                            fi
                            git -C "$_WT_ROOT" push origin "$PR_BRANCH" 2>/dev/null \
                                && echo "  ✅ Roadmap commit pushed" \
                                || echo "  ⚠️  Roadmap push failed — proceeding with merge"
                        fi
                    fi
                fi
            fi
        fi
    fi
else
    echo "  Roadmap update skipped (--no-roadmap-update)"
fi

# --- Step 1.5: Review-loop merge gate (issue #269 PR F, Layer 1) ---
# Two preconditions from issue #269:
#   (a) the linked issue's latest `## Local Review` / `## Integrated Review`
#       entry correlates with the PR head SHA — equal to it, or an ancestor
#       with only progress.md / roadmap commits in between (#286) — and is
#       not changes-requested
#       (Local Review: **Verdict**: approved; Integrated Review: no open
#       must-fix / cross-confirmed finding);
#   (b) a PR comment carrying the pinned "## Decision summary" heading.
# Modes:
#   default        enforce (#300) — refuses (exit 1, no merge, no entry) —
#                  workspace PRs only (owner's containment measure 2;
#                  project/package PRs stay report-only until #265 settles
#                  where their timelines live; skill PRs, which have no
#                  issue timeline, are report-only too, issue 478).
#                  --enforce is an explicit
#                  alias of this default.
#   --report-only  names what it would have refused, proceeds, and records
#                  a `## Merge (report-only)` entry (the pre-#300 default)
#   --force-unreviewed
#                  bypasses both conditions with a banner and records a
#                  `## Merge (unreviewed)` entry (all modes, all scopes)
# The durable record goes to the issue's progress.md in the PR's open
# worktree (via progress_append.sh, then pushed), or, when no worktree is
# open for the PR's repo, as a comment on the PR itself. This push moves
# the PR head — Step 2 below (issue #284) is what actually keeps that push
# from racing the merge: it targets CI at the pre-push reviewed head when
# the only diff is this script's own committed paths (this record among
# them), instead of waiting on "whatever runs exist" for a head that has
# already moved. A pass in report-only mode records nothing.
# Layer 2 (NOT implemented — Ask-First, ADR-0004): this gate is local-only.
# A "Merge" click on GitHub bypasses it entirely. The server-side complement
# would be a required status check on workspace PRs asserting the same two
# conditions from the PR's own data — a workflow step that reads the linked
# issue's progress.md at the head commit and the PR body/comments — and a
# branch-protection rule requiring it. Enabling that changes CI and branch
# protection, so it waits on the owner's explicit decision.

_gate_reasons=()
# One rule for every gate reason (#309): each value it interpolates — a path,
# a SHA, an entry heading, a **Status** / **Verdict** value, a count — goes
# through _bk_display (_bookkeeping.sh), so the joined reasons are safe
# ASCII on one line. They are printed and committed as the `**Conditions**:`
# of a `## Merge (...)` record, and progress_read.py must still parse it.
# Reuse the pre-Step-1 read (#284) instead of a second `gh pr view` call.
# This is also correctness-bearing: the review entry the gate looks for
# correlates with the head as of BEFORE this run's own roadmap push, not
# whatever the head has moved to by the time Step 1.5 runs.
_gate_json="$_head_json"
_gate_head="$HEAD_REVIEWED"
_gate_head_short="${_gate_head:0:7}"
# Which worktree holds the issue's timeline (same resolution Step 1 uses).
# A package PR (issue 429 part 2): the owning repository's PR reads and
# records in the owning checkout (A), the manifest entry it matched; a
# sibling repository's PR keeps the container, which is no checkout, so it
# reads no timeline and its record goes on its own PR. _GATE_PKG_ROLE is
# "owning", "sibling" or empty (not a package PR).
_gate_wt=""
_GATE_PKG_ROLE=""
if [[ -n "$PKG_WT_DIR" ]]; then
    if [[ -n "$PKG_OWN_REL" ]]; then
        _GATE_PKG_ROLE="owning"
        if [[ "$PKG_OWN_REL" == "." ]]; then
            _gate_wt="$PKG_WT_DIR"
        else
            _gate_wt="$PKG_WT_DIR/$PKG_OWN_REL"
        fi
    else
        _GATE_PKG_ROLE="sibling"
        _gate_wt="$PKG_WT_DIR"
    fi
else
    _gate_wt_repo="$ROOT_DIR"
    [[ "$WORKTREE_TYPE" == "project" ]] && _gate_wt_repo="$PJ_REPO_ROOT"
    _gate_wt=$(find_worktree_for_branch "$_gate_wt_repo" "$PR_BRANCH" || true)
fi
# The owning checkout must be its repository's top folder (resolved). A
# folder that is gone, or that exists but is no longer a checkout, would
# otherwise resolve through `rev-parse --show-toplevel` to an enclosing
# repository, which would then supply the timeline, the ancestry check, the
# CI target and the record commit. _GATE_OWN_PROBLEM says which, empty when
# the checkout is sound; the gate then reads no timeline there, _ci_wt stays
# empty, and the record goes on the PR.
# _GATE_OWN_PROBLEM and _GATE_OWN_NOREAD (below) are display-safe as built:
# each value in them goes through _bk_display on its own, so its 256-byte
# cap applies to a value, never to the whole sentence. Capping the sentence
# cut its meaning off whenever the checkout's path was long (the gate reason
# then ended "so it is not...(+N bytes)"); the gate reasons quote them as
# they are.
_GATE_OWN_PROBLEM=""
if [[ "$_GATE_PKG_ROLE" == "owning" ]]; then
    if [[ ! -d "$_gate_wt" ]]; then
        _GATE_OWN_PROBLEM="the owning checkout $(_bk_display "$_gate_wt") does not exist"
    else
        _gate_own_top=$(git -C "$_gate_wt" rev-parse --show-toplevel 2>/dev/null || true)
        if [[ -z "$_gate_own_top" || "$(cd "$_gate_wt" && pwd -P)" != "$(cd "$_gate_own_top" && pwd -P)" ]]; then
            _GATE_OWN_PROBLEM="the owning checkout $(_bk_display "$_gate_wt") is not a git checkout's top folder"
        fi
    fi
fi
# A sound owning checkout's timeline is the PR branch's only when the
# checkout has that branch checked out and its HEAD equals origin's copy of
# it. Otherwise its progress.md may be another branch's, an older one that
# lacks a newer review (behind or diverged), or hold entries origin does not
# have (ahead: unpushed commits), and none of those may pass the gate.
# _GATE_OWN_NOREAD says why the timeline is not read (empty: it is read);
# the repository itself stays usable for the ancestry check and the CI
# target (_ci_wt), and the record goes on the PR. Origin is asked with a
# bounded fetch by explicit refspec; an origin that cannot be asked is a
# reason, never a pass. Workspace and project PRs never reach this: their
# worktree is found by its branch, and their timeline read is unchanged.
_GATE_OWN_NOREAD=""
_GATE_OWN_SHA=""
if [[ "$_GATE_PKG_ROLE" == "owning" && -z "$_GATE_OWN_PROBLEM" ]]; then
    _gate_own_branch=$(git -C "$_gate_wt" symbolic-ref --short -q HEAD 2>/dev/null || true)
    if [[ -z "$_gate_own_branch" ]]; then
        _GATE_OWN_NOREAD="the owning checkout $(_bk_display "$_gate_wt") has a detached HEAD, not $(_bk_display "$PR_BRANCH")"
    elif [[ "$_gate_own_branch" != "$PR_BRANCH" ]]; then
        _GATE_OWN_NOREAD="the owning checkout $(_bk_display "$_gate_wt") is on $(_bk_display "$_gate_own_branch"), not $(_bk_display "$PR_BRANCH")"
    else
        _gate_own_rc=0
        _gate_own_err=$( (cd "$_gate_wt" && wt_bounded_git fetch --quiet origin -- "+refs/heads/$PR_BRANCH:refs/remotes/origin/$PR_BRANCH") 2>&1 >/dev/null ) || _gate_own_rc=$?
        if [[ "$_gate_own_rc" -ne 0 ]]; then
            _GATE_OWN_NOREAD="origin's $(_bk_display "$PR_BRANCH") could not be fetched in the owning checkout $(_bk_display "$_gate_wt") ($(_bk_display "$(wt_fetch_why "$_gate_own_rc" "$_gate_own_err")")), so it is not known to be current"
        else
            _gate_own_origin=$(git -C "$_gate_wt" rev-parse -q --verify "refs/remotes/origin/$PR_BRANCH^{commit}" 2>/dev/null || true)
            if [[ -z "$_gate_own_origin" ]]; then
                _GATE_OWN_NOREAD="the fetch of $(_bk_display "$PR_BRANCH") in the owning checkout $(_bk_display "$_gate_wt") wrote no origin/$(_bk_display "$PR_BRANCH"), so it is not known to be current"
            elif ! git -C "$_gate_wt" merge-base --is-ancestor "$_gate_own_origin" HEAD 2>/dev/null; then
                _GATE_OWN_NOREAD="the owning checkout $(_bk_display "$_gate_wt") does not contain origin's $(_bk_display "$PR_BRANCH") at ${_gate_own_origin:0:7} (local $(git -C "$_gate_wt" rev-parse --short=7 HEAD 2>/dev/null || echo '?'))"
            elif [[ "$(git -C "$_gate_wt" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null || true)" != "$_gate_own_origin" ]]; then
                # Ahead of origin: unpushed commits. Their timeline may hold
                # entries origin does not have, and a record committed on
                # top would push them to the PR branch with it.
                _gate_own_ahead=$(git -C "$_gate_wt" rev-list --count "$_gate_own_origin..HEAD" 2>/dev/null || echo '?')
                _gate_own_plural="s"
                [[ "$_gate_own_ahead" == 1 ]] && _gate_own_plural=""
                _GATE_OWN_NOREAD="the owning checkout $(_bk_display "$_gate_wt") has $(_bk_display "$_gate_own_ahead") commit${_gate_own_plural} not on origin's $(_bk_display "$PR_BRANCH") at ${_gate_own_origin:0:7} (local $(git -C "$_gate_wt" rev-parse --short=7 HEAD 2>/dev/null || echo '?'))"
            else
                _GATE_OWN_SHA="$_gate_own_origin"
            fi
        fi
    fi
fi
# The timeline the gate reads. A workspace or project PR reads its
# worktree's progress.md. An owning package PR reads the COMMITTED copy at
# the commit that equals origin's branch (_GATE_OWN_SHA), never the working
# copy: an untracked, ignored, symlinked, edited, staged, deleted or
# index-flagged file in the checkout cannot change what the gate reads. Its
# content goes to a private temporary folder, removed on exit, and every
# reader below (the review check, the duplicate check) reads that file.
# _gate_progress_label names the timeline in reasons. A refusal leaves no
# timeline and says why below.
_gate_progress=""
_gate_progress_label=""
_gate_refusal=""
_GATE_TMP_DIR=""
_gate_tmp_cleanup() { [[ -n "$_GATE_TMP_DIR" ]] && rm -rf -- "$_GATE_TMP_DIR"; return 0; }
# The timeline's path relative to the checkout: issue-<N>/progress.md, or
# on a backport branch (feature/issue-<N>-backport-<base>, issue 520) its
# own issue-<N>/backport-<slug>/progress.md. The folder comes from the PR's
# branch name alone (records_backport_sub, the rule records_dir applies),
# never from the working copy: a symbolic link or anything else in the
# checkout cannot turn a backport branch's read into the issue's folder,
# where the source branch's merged timeline would pass the gate. The
# checks below (records_path, _gate_rec_unsafe) refuse an unsafe folder.
_gate_rel_dir=".agent/work-plans/issue-${ISSUE_NUM}"
if [[ "$SKILL_PR" != true ]]; then
    _gate_rel_dir+="$(records_backport_sub "$ISSUE_NUM" "$PR_BRANCH")"
fi
_gate_rel="$_gate_rel_dir/progress.md"
if [[ -n "$_GATE_OWN_SHA" ]]; then
    # The records gate's location rule, on the checkout itself: inside a
    # package worktree only the issue's own checkout is read.
    if _gate_refusal=$(issue_checkout_guard "$_gate_wt" "$ISSUE_NUM" "$_gate_wt" 2>&1 >/dev/null); then
        _gate_refusal=""
        _gate_own_entry=$(git -C "$_gate_wt" ls-tree "$_GATE_OWN_SHA" -- "$_gate_rel" 2>/dev/null || true)
        _gate_own_mode="${_gate_own_entry%% *}"
        if [[ -z "$_gate_own_entry" ]]; then
            :
        elif [[ "$_gate_own_mode" != 100644 && "$_gate_own_mode" != 100755 ]]; then
            _gate_refusal="$_gate_rel at ${_GATE_OWN_SHA:0:7} is not a regular file in the commit (mode $_gate_own_mode)"
        else
            _GATE_TMP_DIR=$(mktemp -d)
            trap _gate_tmp_cleanup EXIT
            trap 'exit 129' HUP
            trap 'exit 130' INT
            trap 'exit 143' TERM
            if git -C "$_gate_wt" cat-file blob "$_GATE_OWN_SHA:$_gate_rel" > "$_GATE_TMP_DIR/progress.md" 2>/dev/null; then
                _gate_progress="$_GATE_TMP_DIR/progress.md"
                _gate_progress_label="$_gate_wt/$_gate_rel at ${_GATE_OWN_SHA:0:7}"
            else
                _gate_refusal="$_gate_rel at ${_GATE_OWN_SHA:0:7} could not be read from the commit"
            fi
        fi
    else
        _gate_refusal=$(head -n1 <<< "$_gate_refusal" | sed 's/^ERROR: //')
    fi
elif [[ "$SKILL_PR" != true && -n "$_gate_wt" && -z "$_GATE_OWN_PROBLEM" && -z "$_GATE_OWN_NOREAD" && "$_GATE_PKG_ROLE" != "owning" ]]; then
    # A skill PR (issue 478) has no issue, so no timeline is read; its
    # _gate_wt is still resolved above, since it feeds _ci_wt (the CI
    # target's local history). The path passes the records gate (records_path) like every other
    # records read.
    _gate_cand="$_gate_wt/$_gate_rel"
    # The working copy is read at the place the path names: a symbolic link
    # on the way (the .agent folders, the issue's or backport folder, the
    # file) could put another timeline there, such as a backport folder
    # linked to the issue's own folder and its source timeline (issue 520).
    # The same rule as the records lookup (_wpd_link_on_way, issue 520).
    _gate_link=$(_wpd_link_on_way "$_gate_wt" "$_gate_cand") || _gate_link=""
    if [[ -n "$_gate_link" ]]; then
        _gate_refusal="$_gate_link in $_gate_wt is a symlink, so the timeline $_gate_rel is not read through it"
    elif _gate_refusal=$(records_path "$_gate_cand" "$_gate_wt" 2>&1 >/dev/null); then
        _gate_refusal=""
        [[ -f "$_gate_cand" ]] && _gate_progress="$_gate_cand" && _gate_progress_label="$_gate_cand"
    else
        _gate_refusal=$(head -n1 <<< "$_gate_refusal" | sed 's/^ERROR: //')
    fi
fi
# The git repo the ancestry/paths checks run in (gate condition (a) and the
# Step 2 CI target): the PR's own worktree, and never a main tree (the
# workspace's or the project's checkout root) even if it happens to have the
# branch checked out (AGENTS.md forbids feature commits there). Empty means
# "no local history to verify against".
_ci_wt=""
if [[ "$_GATE_PKG_ROLE" != "sibling" && -n "$_gate_wt" && -z "$_GATE_OWN_PROBLEM" ]]; then
    _ci_wt_top=$(git -C "$_gate_wt" rev-parse --show-toplevel 2>/dev/null || true)
    if [[ -n "$_ci_wt_top" ]]; then
        _ci_is_main=false
        for _mt in "$ROOT_DIR" "$PJ_REPO_ROOT"; do
            if [[ -d "$_mt" ]] && [[ "$(cd "$_mt" && pwd -P)" == "$(cd "$_ci_wt_top" && pwd -P)" ]]; then
                _ci_is_main=true
            fi
        done
        [[ "$_ci_is_main" == false ]] && _ci_wt="$_ci_wt_top"
    fi
fi
# (a) latest review entry at the head, approved. The reader's --type filter
# already includes `## External Review` as Integrated Review's recognized
# predecessor (ADR-0013); it is judged by the Integrated Review rule: it
# must be **Status**: complete (#309) and have no open must-fix /
# cross-confirmed finding.
# "At the head" (#286): the entry's SHA equals HEAD_REVIEWED, or is an
# ancestor of it with only merge-time document files changed in between —
# recording the review itself commits progress.md on the branch, so the
# literal head is always one commit past the SHA the entry names.
_gate_review=""
_gate_n_before_a=${#_gate_reasons[@]}
if [[ -z "$_gate_head" ]]; then
    _gate_reasons+=("could not read the PR head SHA")
elif [[ -z "$_gate_progress" ]]; then
    if [[ "$SKILL_PR" == true ]]; then
        # Condition (a) is read only from an issue's progress.md, so it is
        # always unmet for a skill PR: no PR-comment review reader exists.
        _gate_reasons+=("skill pull request: no issue timeline")
    elif [[ "$_GATE_PKG_ROLE" == "sibling" ]]; then
        # A sibling's gate is not read in the owning checkout: that timeline
        # is the owning PR's. Name where the issue's records are, when the
        # manifest has an owning entry (the one place: issue_checkout_of).
        if _gate_own_dir=$(issue_checkout_of "$PKG_WT_DIR" "$ISSUE_NUM" 2>/dev/null); then
            _gate_reasons+=("a sibling repository's pull request: this issue's records are in $(_bk_display "$_gate_own_dir"), and a sibling's gate is not read there")
        else
            _gate_reasons+=("a sibling repository's pull request: package worktree $(_bk_display "$PKG_WT_DIR") has no single checkout on feature/issue-$(_bk_display "$ISSUE_NUM"), so no timeline is read for it")
        fi
    elif [[ -n "$_GATE_OWN_PROBLEM" ]]; then
        _gate_reasons+=("$_GATE_OWN_PROBLEM, so no timeline is read for issue #$(_bk_display "$ISSUE_NUM")")
    elif [[ -n "$_GATE_OWN_NOREAD" ]]; then
        _gate_reasons+=("$_GATE_OWN_NOREAD; its timeline is not read for issue #$(_bk_display "$ISSUE_NUM")")
    elif [[ -n "$_gate_refusal" ]]; then
        _gate_reasons+=("the records gate refused the timeline in $(_bk_display "$_gate_wt"): $(_bk_display "$_gate_refusal")")
    else
        if [[ -n "$_GATE_OWN_SHA" ]]; then
            _gate_reasons+=("no progress.md for issue #$(_bk_display "$ISSUE_NUM") committed at origin's $(_bk_display "$PR_BRANCH") (${_GATE_OWN_SHA:0:7}) in $(_bk_display "$_gate_wt")")
        else
            _gate_reasons+=("no progress.md for issue #$(_bk_display "$ISSUE_NUM") in an open worktree (looked for $(_bk_display "${_gate_wt:-<no worktree found for $PR_BRANCH>}"))")
        fi
    fi
else
    _gate_read_rc=0
    _gate_read_json=$(python3 "$SCRIPT_DIR/progress_read.py" "$_gate_progress" --type "Local Review" --type "Integrated Review" 2>/dev/null) || _gate_read_rc=$?
    if [[ "$_gate_read_rc" -ne 0 ]]; then
        _gate_reasons+=("progress.md at $(_bk_display "$_gate_progress_label") could not be parsed (progress_read.py exit $_gate_read_rc — malformed file, e.g. an unterminated code fence)")
    else
        _gate_review=$(jq -c --arg head "$_gate_head_short" '
            .entries | map(select(.base_type == "Local Review" or .base_type == "Integrated Review" or .base_type == "External Review")) | last // empty
            | {type, sha: (.correlation.sha // ""), verdict: (.fields.Verdict // ""),
               status: ((.status // "") | gsub("^\\s+|\\s+$"; "")),
               open_mustfix: ([.findings[] | select((.checked | not) and ((.source_hint // "") | test("^(must-fix|cross-confirmed)")))] | length),
               at_head: (((.correlation.sha // "")[0:7]) == $head)}' <<<"$_gate_read_json" 2>/dev/null || echo "")
    fi
    if [[ "$_gate_read_rc" -ne 0 ]]; then
        :
    elif [[ -z "$_gate_review" ]]; then
        _gate_reasons+=("no ## Local Review / ## Integrated Review entry in $(_bk_display "$_gate_progress_label")")
    else
        _gate_r_type=$(jq -r '.type' <<<"$_gate_review")
        _gate_r_sha=$(jq -r '.sha' <<<"$_gate_review")
        _gate_covered=$(jq -r '.at_head' <<<"$_gate_review")
        _gate_stale_why=""
        # Only a verified difference (helper rc 1) is a "stale review". Every
        # other not-covered outcome was never checked — no worktree, a SHA
        # that does not resolve, helper rc 3 — and must not read as stale
        # (an operator may reach for --force-unreviewed). Both refuse.
        _gate_stale_label="review coverage could not be confirmed"
        if [[ "$_gate_covered" != "true" ]]; then
            if [[ -z "$_ci_wt" ]]; then
                _gate_stale_why="no local worktree to verify ancestry"
            else
                (cd "$_ci_wt" && wt_bounded_git fetch --quiet origin -- "+refs/heads/$PR_BRANCH:refs/remotes/origin/$PR_BRANCH") 2>/dev/null || true
                _gate_r_full=$(git -C "$_ci_wt" rev-parse --verify --quiet "${_gate_r_sha}^{commit}" 2>/dev/null || echo "")
                _gate_h_full=$(git -C "$_ci_wt" rev-parse --verify --quiet "${_gate_head}^{commit}" 2>/dev/null || echo "")
                if [[ -z "$_gate_r_full" ]]; then
                    _gate_stale_why="\`$(_bk_display "${_gate_r_sha:-?}")\` does not resolve to one commit in $(_bk_display "$_ci_wt")"
                elif [[ -z "$_gate_h_full" ]]; then
                    _gate_stale_why="head \`$(_bk_display "$_gate_head_short")\` is not present locally"
                else
                    _gate_bk_rc=0
                    _gate_stale_why=$(_review_bookkeeping_between "$_ci_wt" "$_gate_r_full" "$_gate_h_full" "$ISSUE_NUM") || _gate_bk_rc=$?
                    if [[ "$_gate_bk_rc" -eq 0 ]]; then
                        _gate_covered=true
                        echo "  review at \`${_gate_r_sha:0:7}\` covers head \`${_gate_head_short}\`: only work-plan / progress.md / roadmap changed since"
                    elif [[ "$_gate_bk_rc" -eq 1 ]]; then
                        _gate_stale_label="stale review"
                    fi
                fi
            fi
        fi
        if [[ "$_gate_covered" != "true" ]]; then
            # _gate_stale_why is already display-safe (_bk_display inside
            # the helper, or above); the label is a constant.
            _gate_reasons+=("latest $(_bk_display "$_gate_r_type") entry is at \`$(_bk_display "${_gate_r_sha:-?}")\`, not the PR head \`$(_bk_display "$_gate_head_short")\` (${_gate_stale_label}: ${_gate_stale_why})")
        elif [[ "$_gate_r_type" == "Local Review" && "$(jq -r '.verdict' <<<"$_gate_review")" != "approved" ]]; then
            _gate_reasons+=("latest Local Review at the head has **Verdict**: $(_bk_display "$(jq -r '.verdict' <<<"$_gate_review")"), not approved")
        elif [[ "$_gate_r_type" != "Local Review" \
                && "$(jq -r '.status | ascii_downcase' <<<"$_gate_review")" != "complete" ]]; then
            # A partial or failed triage decided nothing (#309, the rule
            # review_progress.sh sources applies to supersession): its own
            # open-box count says nothing about the findings it never ruled on.
            _gate_reasons+=("latest $(_bk_display "$_gate_r_type") at the head has **Status**: $(_bk_display "$(jq -r '.status | if . == "" then "<missing>" else . end' <<<"$_gate_review")"), not complete — a partial or failed triage decided nothing")
        elif [[ "$_gate_r_type" != "Local Review" && "$(jq -r '.open_mustfix' <<<"$_gate_review")" != "0" ]]; then
            _gate_reasons+=("latest Integrated Review at the head still has $(_bk_display "$(jq -r '.open_mustfix' <<<"$_gate_review")") open must-fix/cross-confirmed finding(s)")
        fi
    fi
fi
# Whether condition (a) holds: a review entry was read and nothing above
# refused it. _gate_n_after_a marks where condition (a)'s reasons end.
_GATE_A_MET=false
_gate_n_after_a=${#_gate_reasons[@]}
[[ -n "$_gate_review" && "$_gate_n_after_a" -eq "$_gate_n_before_a" ]] && _GATE_A_MET=true
# _backport_ci_bar: why CI may not stand in for a review on this backport
# pull request (issue 520), or nothing when it may. CI stands in only for a
# clean backport as backport.sh made it: the PR's base is the one its branch
# names; the timeline was read; its newest `## Backport` is complete, names
# no **Hand-Resolved** pick (code no one reviewed) and has no review entry
# after it (a review there is judged by condition (a)); and the commits
# since that entry's **Branch** commit change only the issue's records and
# roadmap files (the rule a review's coverage uses), so no code was added
# by hand after the picks.
_backport_ci_bar() {
    local bp sha full
    if [[ -z "$PR_BASE_REF" || "$PR_BASE_REF" != "$BACKPORT_BASE" ]]; then
        echo "the pull request does not target $(_bk_display "$BACKPORT_BASE"), the base its branch names"; return
    fi
    if [[ -z "$_gate_progress" ]]; then
        echo "no timeline was read for it"; return
    fi
    bp=$(python3 "$SCRIPT_DIR/progress_read.py" "$_gate_progress" 2>/dev/null | jq -c '
        .entries as $e
        | ([range(0; $e | length) | select($e[.].base_type == "Backport")] | last) as $i
        | if $i == null then empty else
            {status: (($e[$i].status // "") | ascii_downcase | gsub("^\\s+|\\s+$"; "")),
             hand: (($e[$i].fields["Hand-Resolved"] // "") | gsub("^\\s+|\\s+$"; "")),
             sha: ($e[$i].correlation.sha // ""),
             reviews_after: ([$e[($i + 1):][] | select(.base_type == "Local Review" or .base_type == "Integrated Review" or .base_type == "External Review")] | length)}
          end' 2>/dev/null) || bp=""
    if [[ -z "$bp" ]]; then
        echo "its timeline $(_bk_display "$_gate_progress_label") has no ## Backport entry"; return
    fi
    if [[ "$(jq -r .status <<<"$bp")" != complete ]]; then
        echo "its newest ## Backport is **Status**: $(_bk_display "$(jq -r '.status | if . == "" then "<missing>" else . end' <<<"$bp")"), not complete"; return
    fi
    if [[ -n "$(jq -r .hand <<<"$bp")" ]]; then
        echo "its newest ## Backport names a pick resolved by hand (**Hand-Resolved**: $(_bk_display "$(jq -r .hand <<<"$bp")")), code no one reviewed"; return
    fi
    if [[ "$(jq -r .reviews_after <<<"$bp")" != 0 ]]; then
        echo "a review entry follows its newest ## Backport, and that review does not meet condition (a)"; return
    fi
    sha=$(jq -r .sha <<<"$bp")
    if [[ -z "$_gate_head" ]]; then
        echo "the PR head could not be read"; return
    fi
    [[ "${sha:0:7}" == "${_gate_head:0:7}" ]] && return
    if [[ -z "$_ci_wt" ]]; then
        echo "no local worktree to check that only records changed after its ## Backport at \`$(_bk_display "${sha:0:12}")\`"; return
    fi
    # The head is origin's: fetch the branch first, as the review path
    # does, so a local worktree behind origin is not judged on a head it
    # does not hold.
    (cd "$_ci_wt" && wt_bounded_git fetch --quiet origin -- "+refs/heads/$PR_BRANCH:refs/remotes/origin/$PR_BRANCH") 2>/dev/null || true
    if ! git -C "$_ci_wt" rev-parse --verify --quiet "${_gate_head}^{commit}" >/dev/null 2>&1; then
        echo "the PR head \`$(_bk_display "${_gate_head:0:12}")\` is not present in $(_bk_display "$_ci_wt") after a fetch, so the commits after its ## Backport could not be read"; return
    fi
    full=$(_review_bookkeeping_between "$_ci_wt" "$sha" "$_gate_head" "$ISSUE_NUM") \
        || echo "commits after its ## Backport at \`$(_bk_display "${sha:0:12}")\` change more than the issue's records: ${full}"
}
# A backport (issue 520) with no review meeting condition (a) is checked by
# CI: the CI wait below requires a check that ran and succeeded, refuses
# --no-wait, ci_wait=never, no CI, checks that never registered and a
# timeout, and allows only success, skipped and neutral conclusions. CI
# stands in for the review (condition (a)'s reasons are dropped, the
# decision summary and the base check still apply) only when
# _backport_ci_bar finds nothing; otherwise (a)'s reasons stand, with why
# CI cannot stand in. --force-unreviewed still overrides, with its record.
BACKPORT_NEEDS_CI=false
if [[ "$BACKPORT_PR" == true && "$_GATE_A_MET" == false && "$FORCE_UNREVIEWED" != true ]]; then
    BACKPORT_NEEDS_CI=true
    _bp_bar="$(_backport_ci_bar)"
    if [[ -z "$_bp_bar" ]]; then
        _bp_keep=()
        for _bp_i in "${!_gate_reasons[@]}"; do
            if [[ "$_bp_i" -lt "$_gate_n_before_a" || "$_bp_i" -ge "$_gate_n_after_a" ]]; then
                _bp_keep+=("${_gate_reasons[$_bp_i]}")
            fi
        done
        _gate_reasons=(${_bp_keep[@]+"${_bp_keep[@]}"})
        echo "  Backport PR: no review at its head; a clean, complete backport is checked by CI, which must run and pass below"
    else
        _gate_reasons+=("CI does not stand in for a review on this backport: $_bp_bar")
    fi
fi
# (b) decision summary on the PR: in its body (the PR template's section)
# or in any comment.
if [[ -z "$_gate_json" ]] || ! jq -e '[(.body // ""), (.comments[]? | .body // "")] | map(select(test("(^|\\n)## Decision summary"))) | length > 0' <<<"$_gate_json" >/dev/null 2>&1; then
    _gate_reasons+=("no \"## Decision summary\" heading in the PR body or a PR comment")
fi
# A package PR's base (issue 429): the owning repository's PR (on
# feature/issue-<N>) must target the base its worktree recorded, the branch
# its feature branch started from. base= describes the owning entry only, so
# a sibling repository's PR (feature/<repo>-issue-<N>) is not compared, and a
# worktree that records no base says nothing. Report-only, like every
# package reason.
# The owning branch is owning_branch_of's (a backport worktree's owning
# entry is on its backport branch, issue 520).
_gate_own_branch=""
[[ -n "$PKG_WT_DIR" && -n "$ISSUE_NUM" ]] && _gate_own_branch="$(owning_branch_of "$PKG_WT_DIR" "$ISSUE_NUM" 2>/dev/null)"
if [[ -n "$PKG_WT_BASE" && -n "$_gate_own_branch" && "$PR_BRANCH" == "$_gate_own_branch" ]]; then
    if [[ -z "$PR_BASE_REF" ]]; then
        _gate_reasons+=("the PR's base branch could not be read, so it was not compared with this worktree's recorded base $(_bk_display "$PKG_WT_BASE")")
    elif [[ "$PR_BASE_REF" != "$PKG_WT_BASE" ]]; then
        _gate_reasons+=("targets $(_bk_display "$PR_BASE_REF"); this worktree's recorded base is $(_bk_display "$PKG_WT_BASE")")
    fi
fi

# The record's progress.md in the checkout, as it was before the record was
# written: its working-tree copy (or none), its index entry (or none) and
# which of its folders did not exist. _gate_rec_restore puts back exactly
# that, so a refused commit or an undone push leaves the checkout as it was
# whether progress.md was there before the record or not, and a later run's
# duplicate check never reads a leftover entry.
_GS_REL="" _GS_ABS="" _GS_COPY="" _GS_INDEX="" _GS_STATUS=""
declare -a _GS_NEW_DIRS=()
# Prints why the record cannot be written safely in <checkout>, or nothing:
# progress.md, or one of the folders on its way, is a symlink (dangling or
# not) or exists as something other than a regular file or a folder. Such a
# path is never written, snapshotted or restored: it is left exactly as
# found and the record goes on the PR.
_gate_rec_unsafe() {  # <checkout>
    local wt="$1" rel p
    local -a rels=(.agent .agent/work-plans ".agent/work-plans/issue-${ISSUE_NUM}")
    [[ "$_gate_rel_dir" != ".agent/work-plans/issue-${ISSUE_NUM}" ]] && rels+=("$_gate_rel_dir")
    for rel in "${rels[@]}"; do
        p="$wt/$rel"
        if [[ -L "$p" ]]; then
            echo "$rel in $wt is a symlink"; return 0
        elif [[ -e "$p" && ! -d "$p" ]]; then
            echo "$rel in $wt is not a folder"; return 0
        fi
    done
    p="$wt/$_gate_rel"
    if [[ -L "$p" ]]; then
        echo "$_gate_rel in $wt is a symlink"
    elif [[ -e "$p" && ! -f "$p" ]]; then
        echo "$_gate_rel in $wt is not a regular file"
    fi
}
# An owning package checkout: the record is committed only when the working
# copy's progress.md is the committed one at _GATE_OWN_SHA (HEAD, equal to
# origin's branch): a tracked regular file that git itself sees as
# unchanged in content and mode, in the index and in the working tree (git
# diff, with git's own line-ending rules), with no assume-unchanged /
# skip-worktree flag; or absent from both the commit and the working copy
# (the record then creates it). Prints why it is not, or nothing.
# (Symlinks and non-folders on the way are _gate_rec_unsafe's, checked
# first.)
_gate_rec_not_committed() {  # <checkout>
    local wt="$1" rel="$_gate_rel" sha="$_GATE_OWN_SHA" entry mode idx tag rc staged=false unstaged=false
    if [[ "$(git -C "$wt" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null || true)" != "$sha" ]]; then
        echo "the owning checkout $wt is no longer at ${sha:0:7}"; return 0
    fi
    entry=$(git -C "$wt" ls-tree "$sha" -- "$rel" 2>/dev/null || true)
    idx=$(git -C "$wt" ls-files -s -- "$rel" 2>/dev/null || true)
    if [[ -z "$entry" ]]; then
        if [[ -e "$wt/$rel" || -L "$wt/$rel" ]]; then
            if [[ -n "$idx" ]]; then
                echo "$rel in $wt is staged but not committed at ${sha:0:7}"
            elif git -C "$wt" check-ignore -q --no-index -- "$rel" 2>/dev/null; then
                echo "$rel in $wt is ignored and untracked (not committed at ${sha:0:7})"
            else
                echo "$rel in $wt is untracked (not committed at ${sha:0:7})"
            fi
        elif [[ -n "$idx" ]]; then
            echo "$rel in $wt has staged changes (not committed at ${sha:0:7})"
        fi
        return 0
    fi
    mode="${entry%% *}"
    if [[ "$mode" != 100644 && "$mode" != 100755 ]]; then
        echo "$rel at ${sha:0:7} is not a regular file in the commit (mode $mode)"; return 0
    fi
    # assume-unchanged (tag in lower case) or skip-worktree (S, s): git
    # hides the file's changes and git add takes none of them, so the
    # record commit would be empty while its append stays behind.
    tag=$(git -C "$wt" ls-files -v -- "$rel" 2>/dev/null | cut -c1)
    case "$tag" in
        [[:lower:]]|S) echo "$rel in $wt is marked assume-unchanged or skip-worktree in the index, so its changes are not known"; return 0 ;;
    esac
    # Staged: the index against the commit. Unstaged: the working tree
    # against the index. Both compare mode as well as content. Exit 1 is a
    # difference; anything else is not known, and never "the same".
    rc=0; git -C "$wt" diff --cached --quiet --no-ext-diff --no-textconv "$sha" -- "$rel" >/dev/null 2>&1 || rc=$?
    case "$rc" in
        0) ;;
        1) staged=true ;;
        *) echo "git diff --cached could not compare $rel in $wt with ${sha:0:7} (exit $rc)"; return 0 ;;
    esac
    rc=0; git -C "$wt" diff --quiet --no-ext-diff --no-textconv -- "$rel" >/dev/null 2>&1 || rc=$?
    case "$rc" in
        0) ;;
        1) unstaged=true ;;
        *) echo "git diff could not compare $rel in $wt with the index (exit $rc)"; return 0 ;;
    esac
    if [[ "$staged" == true && "$unstaged" == true ]]; then
        echo "$rel in $wt has staged and unstaged changes"
    elif [[ "$staged" == true ]]; then
        echo "$rel in $wt has staged changes"
    elif [[ "$unstaged" == true ]]; then
        echo "$rel in $wt has unstaged changes"
    fi
    return 0
}
_gate_rec_snapshot() {  # <checkout>
    local wt="$1" d
    _GS_REL="$_gate_rel"
    _GS_ABS="$wt/$_GS_REL"
    _GS_COPY=""
    if [[ -f "$_GS_ABS" ]]; then
        _GS_COPY=$(mktemp)
        cp "$_GS_ABS" "$_GS_COPY"
    fi
    _GS_INDEX=$(git -C "$wt" ls-files -s -- "$_GS_REL" 2>/dev/null || true)
    _GS_STATUS=$(git -C "$wt" status --porcelain -- "$_GS_REL" 2>/dev/null || true)
    _GS_NEW_DIRS=()
    local -a dirs=("$wt/.agent/work-plans/issue-${ISSUE_NUM}" "$wt/.agent/work-plans" "$wt/.agent")
    # The backport folder first: rmdir removes the deepest new folder first.
    [[ "$_gate_rel_dir" != ".agent/work-plans/issue-${ISSUE_NUM}" ]] && dirs=("$wt/$_gate_rel_dir" "${dirs[@]}")
    for d in "${dirs[@]}"; do
        [[ -d "$d" ]] || _GS_NEW_DIRS+=("$d")
    done
}
_gate_rec_restore() {  # <checkout>; returns 0 when progress.md is as it was
    local wt="$1" mode sha rest d rc=0
    if [[ -n "$_GS_INDEX" ]]; then
        read -r mode sha rest <<< "$_GS_INDEX"
        git -C "$wt" update-index --cacheinfo "$mode,$sha,$_GS_REL" 2>/dev/null || rc=1
    else
        git -C "$wt" rm -q --cached --ignore-unmatch -- "$_GS_REL" >/dev/null 2>&1 || rc=1
    fi
    if [[ -n "$_GS_COPY" ]]; then
        cp "$_GS_COPY" "$_GS_ABS" || rc=1
    else
        # Only the regular file the record created is removed; anything
        # else found there was not ours and stays.
        if [[ -f "$_GS_ABS" && ! -L "$_GS_ABS" ]]; then
            rm -f "$_GS_ABS"
        fi
        for d in ${_GS_NEW_DIRS[@]+"${_GS_NEW_DIRS[@]}"}; do
            rmdir "$d" 2>/dev/null || true
        done
    fi
    [[ "$(git -C "$wt" status --porcelain -- "$_GS_REL" 2>/dev/null || true)" == "$_GS_STATUS" ]] || rc=1
    return "$rc"
}
_gate_rec_snapshot_drop() {
    if [[ -n "$_GS_COPY" ]]; then
        rm -f "$_GS_COPY"
    fi
    _GS_COPY=""
}

_gate_record() {  # <entry type> <one-line why>
    local etype="$1" why="$2" entry body_file mode
    # Plain string assembly, not `$([[ ... ]] && ...)`: under `set -e` a
    # false test as the last command of a substitution aborts the script.
    mode="report-only"
    [[ "$ENFORCE_MERGE_GATE" == true ]] && mode="enforce"
    [[ "$FORCE_UNREVIEWED" == true ]] && mode="${mode}, --force-unreviewed"
    entry="## ${etype}
**Status**: complete
**When**: $(date '+%Y-%m-%d %H:%M %:z')
**By**: merge_pr.sh (${AGENT_NAME:-unknown agent})

**PR**: #${PR_NUMBER} at \`${_gate_head_short:-unknown}\`
**Mode**: ${mode}
**Scope**: ${WORKTREE_TYPE:-package}
**Conditions**: ${why}"
    # Timeline path: only when the resolved worktree is itself a git repo
    # (a package worktree's container is not a repo; the owning PR's
    # _gate_wt is its owning checkout, which is; a sibling PR keeps the
    # container and always takes the PR-comment path) and an agent identity
    # is set (progress_append.sh refuses to commit without).
    local why_comment="no open worktree for the PR's repo" wt_top="" unsafe=""
    # "Is a repo" must mean the directory IS a repo root, not that some
    # ancestor is one: `git rev-parse --show-toplevel` walks up, and a
    # package worktree container lives under the workspace checkout, so the
    # naive check would resolve to the live main tree and commit there
    # (round-2 review). A sibling package PR never takes this path at all.
    # A skill PR (issue 478) never takes it either: it has no issue, so no
    # timeline, and nothing is committed or pushed on its branch.
    # _GATE_REC_COMMENT_ONLY (a reason) sends the record to the PR comment
    # path: set for a record written after the head the merge is bound to
    # was read, where a timeline commit and push would move that head.
    if [[ -z "${_GATE_REC_COMMENT_ONLY:-}" && "$SKILL_PR" != true && "$_GATE_PKG_ROLE" != "sibling" && -n "$_gate_wt" && -z "$_GATE_OWN_PROBLEM" && -z "$_GATE_OWN_NOREAD" ]]; then
        wt_top=$(git -C "$_gate_wt" rev-parse --show-toplevel 2>/dev/null || true)
        if [[ -z "$wt_top" || "$(cd "$_gate_wt" && pwd -P)" != "$(cd "$wt_top" && pwd -P)" ]]; then
            wt_top=""
        fi
        # Never a main tree (the workspace's or the project's checkout root,
        # #379), even when it happens to have the PR branch checked out:
        # AGENTS.md forbids feature commits there (round-3 review). The
        # record goes on the PR.
        if [[ -n "$wt_top" ]]; then
            for _mt in "$ROOT_DIR" "$PJ_REPO_ROOT"; do
                [[ -d "$_mt" ]] && [[ "$(cd "$_mt" && pwd -P)" == "$(cd "$wt_top" && pwd -P)" ]] && { wt_top=""; why_comment="the PR branch is checked out in the main tree, which never takes feature commits"; break; }
            done
        fi
        # The record is committed and pushed only from a checkout that has
        # the PR's branch checked out: a commit on another branch would not
        # reach the PR, and `push origin <PR branch>` would then report
        # nothing to push. A workspace or project PR's _gate_wt is found by
        # its branch, so this holds there by construction; an owning
        # package checkout (the manifest's entry) can have moved.
        if [[ -n "$wt_top" ]]; then
            local cur_branch
            cur_branch=$(git -C "$_gate_wt" symbolic-ref --short -q HEAD 2>/dev/null || true)
            if [[ -z "$cur_branch" ]]; then
                wt_top=""
                why_comment="the checkout $_gate_wt has a detached HEAD, not $PR_BRANCH, so the record is not committed there"
            elif [[ "$cur_branch" != "$PR_BRANCH" ]]; then
                wt_top=""
                why_comment="the checkout $_gate_wt is on $cur_branch, not $PR_BRANCH, so the record is not committed there"
            fi
        fi
    fi
    if [[ -n "$wt_top" ]]; then
        if [[ -z "${AGENT_NAME:-}" || -z "${AGENT_EMAIL:-}" ]]; then
            why_comment="no agent identity set (source set_git_identity_env.sh) for a timeline commit"
        elif unsafe=$(_gate_rec_unsafe "$_gate_wt") && [[ -n "$unsafe" ]]; then
            why_comment="${unsafe}, so the record is not written there (left as found)"
        elif [[ "$_GATE_PKG_ROLE" == "owning" ]] && unsafe=$(_gate_rec_not_committed "$_gate_wt") && [[ -n "$unsafe" ]]; then
            # The record is committed only when the working copy's
            # progress.md is the committed one; otherwise the commit would
            # take someone's uncommitted text with it, or be empty.
            why_comment="${unsafe}, so the record is not committed there (left as found)"
        else
            local head_before append_rc=0 rec_sha="" push_rc=0
            head_before=$(git -C "$_gate_wt" rev-parse -q --verify HEAD 2>/dev/null || echo "")
            _gate_rec_snapshot "$_gate_wt"
            printf '%s\n' "$entry" | "$SCRIPT_DIR/progress_append.sh" -C "$_gate_wt" "$ISSUE_NUM" >/dev/null 2>&1 || append_rc=$?
            if [[ "$append_rc" -eq 0 ]]; then
                rec_sha=$(git -C "$_gate_wt" rev-parse HEAD 2>/dev/null || echo "")
                [[ -n "$rec_sha" ]] && _RUN_COMMITTED_SHAS+=("$rec_sha")
                # Bounded like every call to origin. Run from the checkout
                # rather than through -C: the path then never passes through
                # timeout's argv, which may not carry a non-UTF-8 path intact.
                (cd "$_gate_wt" && wt_bounded_git push -q origin "$PR_BRANCH") 2>/dev/null || push_rc=$?
                if [[ "$push_rc" -eq 0 ]]; then
                    _gate_rec_snapshot_drop
                    _STEP15_COMMITTED_PATH="$_gate_rel"
                    echo "  📝 ${etype} entry recorded in ${_gate_wt}/${_gate_rel} and pushed"
                    return 0
                fi
                # A push that timed out may have reached origin before it
                # stalled: a bounded fetch of the branch (explicit refspec)
                # decides. Origin's branch contains the record commit (it is
                # the tip, or an ancestor of it when another push landed on
                # top): it was pushed, keep it. Otherwise, whether origin
                # answers without it or cannot be asked at all, undo it and
                # post the record as a PR comment below: the record is then
                # on the PR, at worst twice, and never only in a local commit
                # that nothing would push before the merge.
                local after_why="" dup_note=""
                if [[ "$push_rc" -eq 124 || "$push_rc" -eq 137 ]]; then
                    local fetch_rc=0 fetch_err="" origin_tip=""
                    fetch_err=$( (cd "$_gate_wt" && wt_bounded_git fetch --quiet origin -- "+refs/heads/$PR_BRANCH:refs/remotes/origin/$PR_BRANCH") 2>&1 >/dev/null ) || fetch_rc=$?
                    if [[ "$fetch_rc" -eq 0 ]]; then
                        origin_tip=$(git -C "$_gate_wt" rev-parse -q --verify "refs/remotes/origin/$PR_BRANCH^{commit}" 2>/dev/null || true)
                    fi
                    if [[ -n "$origin_tip" && -n "$rec_sha" ]] && git -C "$_gate_wt" merge-base --is-ancestor "$rec_sha" "$origin_tip" 2>/dev/null; then
                        _gate_rec_snapshot_drop
                        _STEP15_COMMITTED_PATH="$_gate_rel"
                        echo "  📝 ${etype} entry recorded in ${_gate_wt}/${_gate_rel} and pushed (the push timed out after $(wt_fetch_limit)s; origin's $PR_BRANCH contains the record commit)"
                        return 0
                    fi
                    if [[ "$fetch_rc" -ne 0 ]]; then
                        after_why="was not known to be pushed: the push timed out after $(wt_fetch_limit)s and origin could not be asked afterwards ($(wt_fetch_why "$fetch_rc" "$fetch_err"))"
                        dup_note="; if origin took it, this comment is a second copy"
                    elif [[ -z "$origin_tip" ]]; then
                        after_why="was not known to be pushed: the push timed out after $(wt_fetch_limit)s and the fetch wrote no origin/$PR_BRANCH"
                        dup_note="; if origin took it, this comment is a second copy"
                    else
                        after_why="was not pushed: the push timed out after $(wt_fetch_limit)s and origin's $PR_BRANCH does not contain it"
                    fi
                fi
                # Push refused, or timed out and origin answers without the
                # record commit: undo exactly that one-file commit and put
                # progress.md back as it was, so nothing is left
                # half-recorded, then fall back to the PR comment (one
                # record, never a stranded commit plus a comment).
                if [[ -n "$rec_sha" && "$rec_sha" != "$head_before" ]]; then
                    git -C "$_gate_wt" reset -q --soft HEAD~1 2>/dev/null || true
                fi
                if [[ -n "$rec_sha" ]]; then
                    local -a kept=()
                    local k
                    for k in ${_RUN_COMMITTED_SHAS[@]+"${_RUN_COMMITTED_SHAS[@]}"}; do
                        [[ "$k" == "$rec_sha" ]] || kept+=("$k")
                    done
                    _RUN_COMMITTED_SHAS=(${kept[@]+"${kept[@]}"})
                fi
                local push_what="could not be pushed to origin"
                [[ -n "$after_why" ]] && push_what="$after_why"
                if [[ "$(git -C "$_gate_wt" rev-parse -q --verify HEAD 2>/dev/null || echo "")" == "$head_before" ]] \
                        && _gate_rec_restore "$_gate_wt"; then
                    why_comment="the timeline commit ${push_what} (undone locally)${dup_note}"
                else
                    why_comment="the timeline commit ${push_what}, and undoing it in $_gate_wt did not leave progress.md as it was${dup_note}"
                fi
            elif [[ "$(git -C "$_gate_wt" rev-parse -q --verify HEAD 2>/dev/null || echo "")" != "$head_before" ]]; then
                # Not expected: progress_append.sh fails before its commit.
                why_comment="progress_append.sh exited $append_rc after HEAD moved in $_gate_wt; the checkout was left as it is"
            elif [[ "$append_rc" -eq 3 ]]; then
                # git add or the commit failed (e.g. a commit hook in the
                # checkout's own repository) after the entry was appended
                # and staged: put progress.md back as it was.
                local took_out="the entry was taken back out"
                _gate_rec_restore "$_gate_wt" || took_out="taking the entry back out did not leave progress.md as it was"
                why_comment="the timeline commit in $_gate_wt was refused (progress_append.sh exit 3: a git failure such as a commit hook), and ${took_out}"
            else
                # Exit 2 or 4: refused before anything was written; nothing
                # to restore, and nothing is touched.
                why_comment="progress_append.sh refused the timeline entry (exit $append_rc)"
            fi
            _gate_rec_snapshot_drop
        fi
    elif [[ -n "${_GATE_REC_COMMENT_ONLY:-}" ]]; then
        why_comment="$_GATE_REC_COMMENT_ONLY"
    elif [[ "$SKILL_PR" == true ]]; then
        why_comment="a skill pull request has no issue timeline, so its record goes on the PR"
    elif [[ "$_GATE_PKG_ROLE" == "sibling" ]]; then
        why_comment="a sibling repository's pull request records on its own PR, not in the owning checkout's timeline"
    elif [[ -n "$_GATE_OWN_PROBLEM" ]]; then
        why_comment="$_GATE_OWN_PROBLEM"
    elif [[ -n "$_GATE_OWN_NOREAD" ]]; then
        why_comment="$_GATE_OWN_NOREAD; the record is not committed there"
    fi
    body_file=$(mktemp)
    printf '%s\n\n---\n**Authored-By**: `%s`\n**Model**: `%s`\n' "$entry" "${AGENT_NAME:-merge_pr.sh}" "${AGENT_MODEL:-unknown}" > "$body_file"
    if gh pr comment "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --body-file "$body_file" >/dev/null 2>&1; then
        echo "  📝 ${why_comment} — ${etype} record posted as a comment on ${PR_REPO_SLUG:-the PR}#${PR_NUMBER}"
    else
        echo "  ⚠️  ${etype} record could not be written anywhere (${why_comment}; PR comment failed)" >&2
    fi
    rm -f "$body_file"
}

# --- Idempotent record (issue #284) ---
# A retry after a failed merge (or any second run against the same PR)
# must not append a second Merge entry for the SAME situation: that grows
# the timeline unboundedly and, worse, moves the head again (progress.md
# push) for no new information. "Same situation" means the latest existing
# Merge (report-only)/(unreviewed) entry for this PR carries the identical
# entry type AND the identical **Conditions** text this run just computed
# — an exact match, not "any prior record exists": a run whose reasons
# have genuinely changed (a review landed, a new gap appeared) still gets
# a fresh entry so the timeline reflects what actually happened. Checked
# against progress.md when a worktree is open, else the PR's own comments
# (the same store `_gate_record` itself falls back to).
#
# Deliberate ADR-0013 exception: matching is keyed on PR number + entry
# type + Conditions text, NOT the entry's SHA correlation field, even
# though ADR-0013 otherwise correlates Merge entries by head SHA. The SHA
# in these entries is `HEAD_REVIEWED`, which the CI-target exemption above
# can hold constant across an otherwise-legitimate repeat run (the script's
# own paths-only pushes don't move it) — keying on SHA would make the
# idempotency check trivially always match (nothing to compare) or never
# match (the SHA is identical by construction), neither of which is what
# "same situation" means here. Owner's decision on #284.
# Which of two **When** values is newer: prints "a", "b", or "doubt" for a
# tie (the field has minute resolution) or a value that does not parse.
_gate_newer_when() {  # <when a> <when b>
    python3 - "$1" "$2" <<'PY' 2>/dev/null || echo doubt
import sys
from datetime import datetime
try:
    a, b = (datetime.strptime(v.strip(), "%Y-%m-%d %H:%M %z") for v in sys.argv[1:3])
except ValueError:
    print("doubt")
else:
    print("a" if a > b else "b" if b > a else "doubt")
PY
}
# A PR comment is a record only when its first line, with trailing blanks
# and a carriage return trimmed, is exactly one of the two headings: a
# heading quoted inside a body, or a first line that is a heading plus more
# text, is not one; an empty or null body is not one either. Prints the
# newest such body (jq filter). Anything else that is not a string (a body
# or a comment of another type) makes jq fail, and _gate_rec_comment says
# so: the store is then unread, never "no record".
_GATE_REC_COMMENT_JQ='[.comments[]? | .body // ""]
    | map(select(((split("\n")[0] // "") | sub("\\s+$"; "")) as $h
        | $h == "## Merge (report-only)" or $h == "## Merge (unreviewed)"))
    | last // empty'
# Prints the newest record comment's body in <json> (empty: none). Returns
# 1, after saying so, when the comments could not be read: the caller then
# records rather than skip on a store it never read.
_gate_rec_comment() {  # <json>
    local out rc=0
    out=$(jq -r "$_GATE_REC_COMMENT_JQ" <<<"$1" 2>/dev/null) || rc=$?
    if [[ "$rc" -ne 0 ]]; then
        echo "  ⚠️  the PR's comments could not be read for the duplicate check (jq exit $rc) — recording rather than skipping" >&2
        return 1
    fi
    printf '%s' "$out"
}
# The value of a record field in a comment body, trailing blanks and a
# carriage return trimmed (a body edited into CRLF still matches).
_gate_rec_field() {  # <body> <field name>
    grep -m1 "^\*\*$2\*\*: " <<<"$1" | sed "s/^\*\*$2\*\*: //; s/[[:space:]]*\$//" || true
}
_gate_already_recorded() {  # <entry type> <conditions text>
    local etype="$1" why="$2" read_json rc=0 latest l_cond
    local t_type="" t_cond="" t_when="" t_sha="" c_body="" c_type="" c_cond="" c_when="" newer=""
    # A comment-only record (_GATE_REC_COMMENT_ONLY) is compared against
    # the PR's comments, the store it is written to.
    if [[ -n "$_gate_progress" && -z "${_GATE_REC_COMMENT_ONLY:-}" ]]; then
        read_json=$(python3 "$SCRIPT_DIR/progress_read.py" "$_gate_progress" --type "Merge (report-only)" --type "Merge (unreviewed)" 2>/dev/null) || rc=$?
        [[ $rc -ne 0 ]] && return 1
        latest=$(jq -c --arg pr "$PR_NUMBER" \
            '.entries | map(select(.correlation.kind == "pr" and (.correlation.pr|tostring) == $pr)) | last // empty' \
            <<<"$read_json" 2>/dev/null || echo "")
        if [[ -n "$latest" && "$latest" != "null" ]]; then
            t_type=$(jq -r '.type' <<<"$latest")
            t_cond=$(jq -r '.fields.Conditions // ""' <<<"$latest")
            t_when=$(jq -r '.fields.When // ""' <<<"$latest")
            t_sha=$(jq -r '.correlation.sha // ""' <<<"$latest")
        fi
        if [[ "$_GATE_PKG_ROLE" != "owning" ]]; then
            # A workspace or project PR: the timeline alone, as before.
            if [[ -n "$t_type" && "$t_type" == "$etype" && "$t_cond" == "$why" ]]; then
                echo "  ℹ️  already recorded at \`${t_sha:0:7}\`, same conditions — skipping a duplicate ${etype} entry"
                return 0
            fi
            return 1
        fi
        # An owning package PR's record can be in either store: its
        # timeline, or the PR's comments when a record fell back there (a
        # commit hook that refused it, an undone push). The newest record
        # across both is the one compared, by the entries' own **When**
        # (both stores carry the same entry text). A tie (the field has
        # minute resolution) or a value that does not parse is doubt, and
        # doubt records again rather than skip.
        local c_json="${_gate_json:-}"
        [[ -n "$c_json" ]] || c_json='{}'
        c_body=$(_gate_rec_comment "$c_json") || return 1
        if [[ -n "$c_body" ]]; then
            c_type=$(head -n1 <<<"$c_body" | sed 's/^## //; s/[[:space:]]*$//')
            c_cond=$(_gate_rec_field "$c_body" Conditions)
            c_when=$(_gate_rec_field "$c_body" When)
        fi
        if [[ -z "$t_type" && -z "$c_type" ]]; then
            return 1
        elif [[ -n "$t_type" && -n "$c_type" ]]; then
            newer=$(_gate_newer_when "$t_when" "$c_when")
            if [[ "$newer" == doubt ]]; then
                echo "  ℹ️  the newest record (timeline \`${t_when:-?}\` against PR comment \`${c_when:-?}\`) cannot be told apart — recording rather than skipping on doubt"
                return 1
            fi
        elif [[ -n "$t_type" ]]; then
            newer=a
        else
            newer=b
        fi
        if [[ "$newer" == a && "$t_type" == "$etype" && "$t_cond" == "$why" ]]; then
            echo "  ℹ️  already recorded at \`${t_sha:0:7}\`, same conditions — skipping a duplicate ${etype} entry"
            return 0
        elif [[ "$newer" == b && "$c_type" == "$etype" && "$c_cond" == "$why" ]]; then
            echo "  ℹ️  already recorded (as a PR comment), same conditions — skipping a duplicate ${etype} entry"
            return 0
        fi
        return 1
    elif [[ -n "$_gate_json" ]]; then
        # No timeline read: the PR's comments are the store. The newest
        # record of either type is the one compared (a body that starts with
        # its heading; a heading quoted inside a body is not a record), and
        # it matches only when it is of the requested type with the same
        # conditions: a report-only record after an unreviewed one is the
        # newest state, and a later --force-unreviewed run records again.
        latest=$(_gate_rec_comment "$_gate_json") || return 1
        [[ -z "$latest" ]] && return 1
        [[ "$(head -n1 <<<"$latest" | sed 's/^## //; s/[[:space:]]*$//')" == "$etype" ]] || return 1
        l_cond=$(_gate_rec_field "$latest" Conditions)
        if [[ "$l_cond" == "$why" ]]; then
            echo "  ℹ️  already recorded (as a PR comment), same conditions — skipping a duplicate ${etype} entry"
            return 0
        fi
        return 1
    fi
    return 1
}

if [[ "${#_gate_reasons[@]}" -eq 0 ]]; then
    echo "  ✅ Review gate: approved review at head \`${_gate_head_short}\` and a decision summary are present"
else
    _gate_why=$(IFS=';'; echo "${_gate_reasons[*]}")
    if [[ "$FORCE_UNREVIEWED" == true ]]; then
        echo "  ⚠️  --force-unreviewed: bypassing the review gate — ${_gate_why}"
        _gate_already_recorded "Merge (unreviewed)" "$_gate_why" || _gate_record "Merge (unreviewed)" "$_gate_why"
    elif [[ "$ENFORCE_MERGE_GATE" == true && "$WORKTREE_TYPE" == "workspace" && "$SKILL_PR" != true ]]; then
        {
            echo "ERROR: review gate refused to merge PR #${PR_NUMBER}:"
            for _r in "${_gate_reasons[@]}"; do echo "  - $_r"; done
            echo "  Run the review loop (review-code / triage-reviews, then post the decision summary),"
            echo "  pass --report-only to proceed with a ## Merge (report-only) record,"
            echo "  or pass --force-unreviewed to bypass with a ## Merge (unreviewed) record."
        } >&2
        exit 1
    else
        _gate_mode_note="report-only"
        # Don't name --enforce here: enforcement is the default, so the
        # caller usually passed no flag at all (#300 round 4).
        if [[ "$SKILL_PR" == true ]]; then
            # Owner's G1 (issue 478): a skill PR is gated like a project PR.
            [[ "$ENFORCE_MERGE_GATE" == true ]] && _gate_mode_note="report-only: a skill pull request has no issue timeline, so the gate reports and records on the PR"
        else
            [[ "$ENFORCE_MERGE_GATE" == true ]] && _gate_mode_note="report-only: gate enforcement applies to workspace PRs only until #265 settles project timelines"
        fi
        echo "  ⚠️  Review gate (${_gate_mode_note}): would have refused — ${_gate_why}"
        _gate_already_recorded "Merge (report-only)" "$_gate_why" || _gate_record "Merge (report-only)" "$_gate_why"
    fi
fi

# --- Bookkeeping paths for the CI target (#300, owner rule; #323) ---
# "The exception is for merging after adding an updated progress or related
# doc": a progress.md / work-plan / roadmap commit pushed after a CI-verified
# head needs no new CI round. Any issue's work-plan dir (a CI question, not
# a review one: a document commit needs no new CI round whoever's timeline
# it is), plus the roadmap set shared with the review policy
# (_bookkeeping.sh; with the PR's worktree, bookkeeping_roadmap_paths adds
# the file the project's `roadmap` setting names, issue #551, escaped so
# the pattern match below takes it literally). One
# definition, read by Step 2's allowed set and by the walk-back below.
MERGE_PR_CI_BOOKKEEPING_PATTERNS=(".agent/work-plans/*")
if [[ -n "$_ci_wt" ]]; then
    mapfile -t -O 1 MERGE_PR_CI_BOOKKEEPING_PATTERNS < <(bookkeeping_roadmap_paths "$_ci_wt")
else
    MERGE_PR_CI_BOOKKEEPING_PATTERNS+=("${BOOKKEEPING_ROADMAP_PATHS[@]}")
fi

# --- Step 2: Decide the CI target (issue #284) ---
# The naive target is "whatever the head is right now", but Step 1.5's own
# record push (and Step 1's roadmap push) may have moved the head past
# HEAD_REVIEWED, and so may a host's bookkeeping push that gh's
# headRefOid has not caught up with (#323: HEAD_REVIEWED then lags behind
# a commit this run did not make). When the ONLY diff between
# HEAD_REVIEWED and the current head is bookkeeping — paths this run
# committed itself, or merge-time document files (MERGE_PR_CI_BOOKKEEPING_PATTERNS)
# whoever committed them — CI on HEAD_REVIEWED already covers the change
# that matters and the new head is exempt from a second CI round. Every
# other case — a concurrent push of anything else, a force-push, a code
# path — targets the actual current head, in full.
CI_TARGET_SHA=""
# (_ci_wt — the PR's own worktree, never the main tree — was resolved
# alongside the gate above, since both use it.)

# The PR's head as it is now, or nothing when it cannot be read. Read here
# for the CI target and again before Step 3's merge retry (#691), the same
# way both times so the two answers compare.
_current_head() {
    local head="" json
    # An explicit refspec, as wt_fetch_named_branch uses: a --single-branch
    # or narrowed clone's configured refspec need not cover the PR branch,
    # and a plain `fetch origin <b>` there writes FETCH_HEAD only, leaving
    # a stale origin/<b> to become the CI target. A PR from a fork
    # (PR_CROSS_REPO) has its head branch in the fork: origin/<b> there is
    # another branch of the same name, so its head is gh's headRefOid.
    if [[ "${PR_CROSS_REPO:-false}" != true ]] && [[ -n "$_ci_wt" ]] && (cd "$_ci_wt" && wt_bounded_git fetch --quiet origin -- "+refs/heads/$PR_BRANCH:refs/remotes/origin/$PR_BRANCH") 2>/dev/null; then
        head=$(git -C "$_ci_wt" rev-parse "origin/$PR_BRANCH" 2>/dev/null || echo "")
    fi
    if [[ -z "$head" ]]; then
        # A fork PR, or no local worktree to fetch in (package PR, no open
        # worktree for this branch, or the fetch/rev-parse failed) — fall
        # back to a fresh gh read. No exemption is possible without a local
        # diff to verify.
        json=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json headRefOid 2>/dev/null || echo "")
        head=$(jq -r '.headRefOid // empty' <<<"${json:-}" 2>/dev/null || echo "")
    fi
    printf '%s' "$head"
}
HEAD_NOW="$(_current_head)"

if [[ "$CI_WAIT" == never ]]; then
    # ci_wait=never (issue 550): no CI verdict is read, so there is no CI
    # target to decide. HEAD_NOW (fetched above) is all the review hold
    # below needs.
    :
elif [[ -z "$HEAD_NOW" ]]; then
    CI_TARGET_SHA="$HEAD_REVIEWED"
    echo "  ⚠️  could not determine the current PR head — waiting for CI on the reviewed head \`${HEAD_REVIEWED:0:7}\`"
elif [[ -z "$HEAD_REVIEWED" ]] || [[ "$HEAD_NOW" == "$HEAD_REVIEWED" ]]; then
    CI_TARGET_SHA="$HEAD_NOW"
elif [[ -z "$_ci_wt" ]]; then
    CI_TARGET_SHA="$HEAD_NOW"
    echo "  CI target: new head \`${HEAD_NOW:0:7}\` (no local worktree to verify ancestry/paths for an exemption)"
else
    # Allowed set: what THIS run committed (Step 1 roadmap paths, Step 1.5
    # progress.md) plus the CI bookkeeping patterns, the same set the
    # walk-back below uses (#323) — the question is "did anything but
    # bookkeeping land since we captured HEAD_REVIEWED", a CI question, not
    # "is the review still current". A head whose tree equals
    # HEAD_REVIEWED's (empty diff, e.g. an empty commit) is exempt too
    # (#286 review): CI on the reviewed tree already covers it.
    declare -a _ci_committed_paths=()
    [[ "${#_STEP1_COMMITTED_PATHS[@]}" -gt 0 ]] && _ci_committed_paths+=("${_STEP1_COMMITTED_PATHS[@]}")
    [[ -n "$_STEP15_COMMITTED_PATH" ]] && _ci_committed_paths+=("$_STEP15_COMMITTED_PATH")
    _ci_why=""
    if _ci_why=$(_only_bookkeeping_between "$_ci_wt" "$HEAD_REVIEWED" "$HEAD_NOW" ${_ci_committed_paths[@]+"${_ci_committed_paths[@]}"} "${MERGE_PR_CI_BOOKKEEPING_PATTERNS[@]}"); then
        CI_TARGET_SHA="$HEAD_REVIEWED"
        _ci_own_paths="none"
        [[ "${#_ci_committed_paths[@]}" -gt 0 ]] && _ci_own_paths="$(IFS=,; echo "${_ci_committed_paths[*]}")"
        echo "  CI target: reviewed head \`${HEAD_REVIEWED:0:7}\` — new head \`${HEAD_NOW:0:7}\` only touches bookkeeping: merge-time document files (work plans, roadmap) and paths this script committed itself (${_ci_own_paths})"
    else
        CI_TARGET_SHA="$HEAD_NOW"
        echo "  CI target: new head \`${HEAD_NOW:0:7}\` — ${_ci_why}"
    fi
fi

# --- Step 2 (cont.): Wait for CI on the CI target SHA (issue #284, fixes #271) ---
# Replaces `gh pr checks --watch --fail-fast`, which watches whatever runs
# exist for "the current head" at call time — the wrong SHA once Step 1 /
# Step 1.5 have pushed, and indistinguishable-from-failure when a repo has
# no CI at all (#271: "no checks reported" treated as a hard failure).
#
# MERGE_PR_CI_POLL_SECONDS / _GRACE_SECONDS / _TIMEOUT_SECONDS exist so
# tests can run with zero sleeps; the review hold under ci_wait=never uses
# the same three. --no-wait skips this CI poll and the review hold, for one
# merge (a root that never waits sets ci_wait=never instead, issue 550);
# the mergeability settle below always
# runs (#290), since it guards against this script's own pushes, not CI.
MERGE_PR_CI_POLL_SECONDS="${MERGE_PR_CI_POLL_SECONDS:-10}"
MERGE_PR_CI_GRACE_SECONDS="${MERGE_PR_CI_GRACE_SECONDS:-120}"
MERGE_PR_CI_TIMEOUT_SECONDS="${MERGE_PR_CI_TIMEOUT_SECONDS:-1800}"
# Copilot's code-review check-run is a review signal, not CI (#300). It
# reports `conclusion: failure` for a "Changes recommended" verdict (already
# consumed by triage-reviews -> ## Integrated Review) and for quota
# exhaustion (PR #308), so it is excluded from CI classification by name,
# for ANY conclusion. One named run, not a list — widen only for a second
# confirmed offender.
readonly MERGE_PR_CI_EXCLUDE_CHECK_RUN="copilot-pull-request-reviewer"
_ci_excluded_noted=false
# Workflows that never register a check this wait could be waiting for on
# a pull request (issue 428, item 2). GitHub lists its hosted features as
# `dynamic/...` workflows in `actions/workflows` even in a repository with
# no workflow file, so counting every entry turned "no CI" into a 120 s
# wait and a `--no-wait` demand (a project's merge, 2026-11-02 and 11-09:
# the one entry was the hosted reviewer). An entry ending in `/` is a path
# prefix, any other an exact path.
#   - The hosted reviewer's two paths: its check-run is the one excluded
#     by name above; it is a review signal, not CI.
#   - `dynamic/dependabot/` and `dynamic/pages/`: an API read of every
#     dynamic workflow of this owner's repositories (issue 428 plan review,
#     2026-11-20) found 123 runs of them, every one `event: dynamic` on the
#     default branch and none linked to a pull request: Pages builds on a
#     push to its publishing branch, Dependabot runs on its own schedule.
# A leave-out acts only while no check has registered on the head (the
# `none` state below): a check that registers is waited for as before.
# Everything else counts, `dynamic/github-code-scanning/` included (code
# scanning's default setup does put check-runs on pull requests).
readonly MERGE_PR_CI_WORKFLOW_LEAVE_OUT=(
    "dynamic/agents/copilot-pull-request-reviewer"
    "dynamic/copilot-pull-request-reviewer/copilot-pull-request-reviewer"
    "dynamic/dependabot/"
    "dynamic/pages/"
)

_ci_count_workflows() {  # reads the actions/workflows JSON on stdin; prints the number of active workflows not on the leave-out list, or "unknown"
    # "unknown", never 0, when the answer is not the whole list: no
    # `workflows` array, a `total_count` that is missing or not a number
    # (so the list cannot be shown to be whole), or a `total_count` larger
    # than the entries returned (a list past one page, per_page=100). A
    # disabled workflow registers no checks, so only `active` entries count.
    jq -r --args '
        ($ARGS.positional) as $skip
        | if (.workflows | type) != "array" then "unknown"
          elif (.total_count | type) != "number" then "unknown"
          elif .total_count > (.workflows | length) then "unknown"
          else [.workflows[]
                | select(.state == "active")
                | (.path // "") as $p
                | select([$skip[] | . as $s
                          | if ($s | endswith("/")) then ($p | startswith($s)) else $p == $s end]
                         | any | not)]
               | length
          end' "${MERGE_PR_CI_WORKFLOW_LEAVE_OUT[@]}" 2>/dev/null || echo "unknown"
}

_ci_excluded_verdicts() {  # stdin: {"check_runs":[...]} -- prints the excluded review run's verdicts, comma-joined (conclusion=<c>, or status=<s> while it runs); rc nonzero when jq cannot read it
    jq -r --arg x "$MERGE_PR_CI_EXCLUDE_CHECK_RUN" \
        '[(.check_runs // [])[] | select(.name == $x)
          | if .conclusion == null then "status=" + (.status // "in_progress") else "conclusion=" + .conclusion end]
         | join(",")' 2>/dev/null
}

# The review hold's read under ci_wait=never (issue 550): the check-runs
# of <sha> only. The commit /status API carries CI statuses and nothing of
# the review, so a failure there must not leave the hold unread.
# Only an answer whose every page carries a `check_runs` array is a read:
# an empty body, `{}`, or a page with a null or missing `check_runs` says
# nothing about the review, and taking it as "no runs" would release the
# hold unread.
_ci_review_poll_state() {  # <sha> -- prints "read|<excluded>", or "error|" when the check-runs could not be read
    local sha="$1" runs_json runs_rc=0 excluded
    runs_json=$(gh api "repos/${PR_REPO_SLUG}/commits/${sha}/check-runs" -X GET --paginate -f per_page=100 2>/dev/null \
        | jq -c -s 'if length > 0 and all(.[]; type == "object" and (.check_runs | type) == "array")
                    then {check_runs: [.[].check_runs[]]}
                    else error("no check_runs array") end' 2>/dev/null) || runs_rc=$?
    if [[ $runs_rc -ne 0 ]] || [[ -z "$runs_json" ]]; then
        echo "error|"
        return
    fi
    if ! excluded=$(_ci_excluded_verdicts <<<"$runs_json"); then
        echo "error|"
        return
    fi
    echo "read|${excluded}"
}

_ci_poll_state() {  # <sha> -- prints "<state>|<excluded>": state is one of none pending failed success error, and no-success for a backport whose CI is its check (BACKPORT_NEEDS_CI, issue 520: checks registered, none failed or pending, none concluded success); excluded is a comma-joined list of the excluded run's verdicts (conclusion=<c>, or status=<s> while it is still running), empty when the excluded run is absent
    # "error" (issue #284 review) is distinct from "none": a nonzero `gh
    # api` exit (rate limit, network, 5xx, auth) or unparseable JSON is a
    # failure to LEARN the CI state, not evidence the repo has no CI — the
    # caller must keep retrying it (bounded by the grace deadline) rather
    # than falling through to the no-CI pass.
    # The excluded-run note is NOT printed here: the caller invokes this
    # function inside `$(...)`, so any flag set in this body mutates a
    # subshell copy and cannot suppress a repeat on the next poll. The
    # once-per-run decision therefore lives in the caller, which reads the
    # second field of the printed "<state>|<excluded>" pair.
    local sha="$1" runs_json status_json runs_rc=0 status_rc=0 registered pending failed excluded="" culprits
    # -X GET is load-bearing (#289): `-f` alone turns the request into a
    # POST, which GitHub answers with 404 on every poll.
    runs_json=$(gh api "repos/${PR_REPO_SLUG}/commits/${sha}/check-runs" -X GET --paginate -f per_page=100 2>/dev/null \
        | jq -c -s '{check_runs: [.[].check_runs[]?]}') || runs_rc=$?
    status_json=$(gh api "repos/${PR_REPO_SLUG}/commits/${sha}/status" 2>/dev/null) || status_rc=$?
    if [[ $runs_rc -ne 0 ]] || [[ $status_rc -ne 0 ]]; then
        echo "error|"
        return
    fi
    [[ -z "$runs_json" ]] && runs_json='{"check_runs":[]}'
    [[ -z "$status_json" ]] && status_json='{"statuses":[]}'
    if ! jq -e . >/dev/null 2>&1 <<<"$runs_json" || ! jq -e . >/dev/null 2>&1 <<<"$status_json"; then
        echo "error|"
        return
    fi
    # Drop the excluded review check-run BEFORE every classification below
    # (registered / failed / pending alike), so a head whose only run is
    # Copilot's counts as "no checks registered", never as success (#300).
    # Pure filter over data already fetched — no extra request.
    # A null conclusion means the run hasn't finished, so report its
    # `status` (queued / in_progress) rather than inventing a
    # `conclusion=pending` the API never returned (#300 review).
    excluded=$(_ci_excluded_verdicts <<<"$runs_json" || echo "")
    runs_json=$(jq -c --arg x "$MERGE_PR_CI_EXCLUDE_CHECK_RUN" \
        '{check_runs: [(.check_runs // [])[] | select(.name != $x)]}' <<<"$runs_json" 2>/dev/null || echo '{"check_runs":[]}')
    registered=$(jq -n --argjson r "$runs_json" --argjson s "$status_json" \
        '(($r.check_runs // []) | length) + (($s.statuses // []) | length) > 0' 2>/dev/null || echo false)
    if [[ "$registered" != "true" ]]; then
        echo "none|${excluded}"
        return
    fi
    culprits=$(jq -n -r --argjson r "$runs_json" --argjson s "$status_json" '
        ([($r.check_runs // [])[] | select(.conclusion == "failure" or .conclusion == "cancelled" or .conclusion == "timed_out" or .conclusion == "action_required" or .conclusion == "startup_failure" or .conclusion == "stale") | "\(.name // "<unnamed check-run>") (\(.conclusion))"]
         + [($s.statuses // [])[] | select(.state == "failure" or .state == "error") | "\(.context // "<unnamed status>") (\(.state))"])
        | join(", ")' 2>/dev/null || echo "")
    failed=false; [[ -n "$culprits" ]] && failed=true
    if [[ "$failed" == "true" ]]; then
        # Name what actually failed so the next false positive is
        # diagnosable from the script's own output (#300).
        echo "  CI failed: ${culprits}" >&2
        echo "failed|${excluded}"
        return
    fi
    pending=$(jq -n --argjson r "$runs_json" --argjson s "$status_json" '
        (([($r.check_runs // [])[] | select(.conclusion == null)] | length) > 0)
        or (([($s.statuses // [])[] | select(.state == "pending")] | length) > 0)' 2>/dev/null || echo false)
    if [[ "$pending" == "true" ]]; then
        echo "pending|${excluded}"
        return
    fi
    # A backport whose CI is its check (issue 520, BACKPORT_NEEDS_CI): an
    # allow-list, so a conclusion GitHub adds later refuses too. Every
    # finished check-run concluded success, skipped or neutral, every
    # status is success, and at least one of them is a success; all
    # skipped or neutral is "no-success". Every other pull request reads
    # as before: success.
    if [[ "${BACKPORT_NEEDS_CI:-false}" == true ]]; then
        local outside nsucc
        outside=$(jq -n -r --argjson r "$runs_json" --argjson s "$status_json" '
            ([($r.check_runs // [])[] | select(.conclusion != null and .conclusion != "success" and .conclusion != "skipped" and .conclusion != "neutral") | "\(.name // "<unnamed check-run>") (\(.conclusion))"]
             + [($s.statuses // [])[] | select(.state != "success") | "\(.context // "<unnamed status>") (\(.state))"])
            | join(", ")' 2>/dev/null || echo "unreadable")
        if [[ -n "$outside" ]]; then
            echo "  CI for a backport: a check concluded outside success, skipped and neutral: ${outside}" >&2
            echo "failed|${excluded}"
            return
        fi
        nsucc=$(jq -n --argjson r "$runs_json" --argjson s "$status_json" '
            ([($r.check_runs // [])[] | select(.conclusion == "success")] | length)
            + ([($s.statuses // [])[] | select(.state == "success")] | length)' 2>/dev/null || echo 0)
        if [[ "$nsucc" == 0 ]]; then
            echo "no-success|${excluded}"
            return
        fi
    fi
    echo "success|${excluded}"
}

# --- Bookkeeping-only commits and the CI target (#300, owner rule) ---
# The Step 2 exemption above compares the current head with HEAD_REVIEWED,
# the head gh reported: it covers bookkeeping pushed after that head,
# by this run or by the host. This walk covers bookkeeping the host pushed
# BEFORE gh's head (HEAD_REVIEWED itself is a bookkeeping commit with no
# CI verdict). A batch push runs CI only on its tip, so the walk takes the
# newest bookkeeping-only ancestor whose checks actually reached a verdict.
# Its path set is MERGE_PR_CI_BOOKKEEPING_PATTERNS, defined above Step 2.
_is_bookkeeping_path() {  # <path> -- rc 0 when the path is a merge-time document file
    local p="$1" pat
    for pat in "${MERGE_PR_CI_BOOKKEEPING_PATTERNS[@]}"; do
        # shellcheck disable=SC2053  # unquoted RHS on purpose: pattern match
        [[ "$p" == $pat ]] && return 0
    done
    return 1
}
_ci_walk_bookkeeping() {  # <wt> <start-sha> -- prints ancestors of <start>, newest first, reachable through bookkeeping-only single-parent commits; stops at the first other commit, a merge, a root commit, the default branch, or 25 steps
    local wt="$1" cur="$2" base default_branch line parents p n=0
    local -a paths
    # The stop bound is the repo's own default branch, not a hardcoded
    # `origin/main`: where they differ (or origin/main is absent) the
    # merge-base would fail silently and drop this bound entirely.
    default_branch=$(resolve_default_branch "$wt" 2>/dev/null || echo "")
    [[ -n "$default_branch" ]] && base=$(git -C "$wt" merge-base "$cur" "$default_branch" 2>/dev/null || echo "")
    while [[ $n -lt 25 ]]; do
        [[ -n "$base" && "$cur" == "$base" ]] && return 0
        # `rev-list --parents -n 1` prints "<commit> <parent>...", so a root
        # commit yields a single field. Count fields on the WHOLE line: a
        # `cut -d' ' -f2-` on a one-field line returns the line itself, which
        # would make a root look like its own parent and self-diff to empty.
        line=$(git -C "$wt" rev-list --parents -n 1 "$cur" 2>/dev/null)
        [[ $(wc -w <<<"$line") -eq 2 ]] || return 0
        parents="${line#* }"
        # --no-renames: a code file moved into a work-plan dir still lists
        # its old path, and --no-relative / --ignore-submodules=none keep
        # user diff config from filtering paths, as in _bookkeeping.sh (#309).
        # -z: NUL-terminated, unquoted paths, so core.quotePath cannot turn
        # a non-ASCII work-plan file into a quoted string that fails the
        # pattern match. git's exit status arrives as an unterminated
        # "rc=<N>" trailer after the last NUL (left in $p by the final read);
        # a failed diff stops the walk, as before.
        paths=()
        while IFS= read -r -d '' p; do
            paths+=("$p")
        done < <(git -C "$wt" diff --no-renames --no-relative --ignore-submodules=none --name-only -z "$parents" "$cur" 2>/dev/null; printf 'rc=%s' "$?")
        [[ "$p" == "rc=0" ]] || return 0
        for p in ${paths[@]+"${paths[@]}"}; do
            [[ -z "$p" ]] && continue
            _is_bookkeeping_path "$p" || return 0
        done
        cur="$parents"
        echo "$cur"
        n=$((n + 1))
    done
}

_wait_for_mergeable() {  # prints the settled `mergeable` value; rc 1 on timeout (prints UNKNOWN, or LOOKUP_FAILED when the last poll could not reach GitHub), rc 2 on CONFLICTING
    local start deadline now state json lookup_failed
    start=$(date +%s)
    deadline=$((start + MERGE_PR_CI_GRACE_SECONDS))
    while :; do
        lookup_failed=false
        json=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json mergeable,mergeStateStatus 2>/dev/null) || lookup_failed=true
        [[ -z "$json" ]] && json='{}'
        state=$(jq -r '.mergeable // "UNKNOWN"' <<<"$json" 2>/dev/null || echo "UNKNOWN")
        if [[ "$state" == "CONFLICTING" ]]; then
            echo "$state"
            return 2
        fi
        if [[ "$state" != "UNKNOWN" ]]; then
            echo "$state"
            return 0
        fi
        now=$(date +%s)
        if [[ "$now" -ge "$deadline" ]]; then
            # Keep an unreachable GitHub distinguishable from a real UNKNOWN.
            if [[ "$lookup_failed" == true ]]; then echo "LOOKUP_FAILED"; else echo "$state"; fi
            return 1
        fi
        [[ "$MERGE_PR_CI_POLL_SECONDS" -gt 0 ]] && sleep "$MERGE_PR_CI_POLL_SECONDS"
    done
}

# Which SHA the pending-review hold is read from (#323): the head before
# this run's own pushes, i.e. the newest commit on the PR branch that this
# run did not make. Walk back from HEAD_NOW over exactly the SHAs this run
# committed (_RUN_COMMITTED_SHAS); the first other commit is the one a
# review runs on. Reading HEAD_NOW itself would wait on a review
# re-triggered by our own push, deadlocking every merge the script makes;
# reading the CI target would miss a review running on a host commit the
# Step 2 exemption covers (gh's headRefOid lagging behind a host push). A
# host push landing after ours is the head itself and is never walked
# over. What it must never follow is the bookkeeping WALK-BACK below, which
# moves CI_TARGET_SHA to an ancestor whose check-runs say nothing about
# this head's review (#300 rounds 4-5). Prints nothing with no HEAD_NOW, no
# local worktree to walk in, or a parent that cannot be read: the caller
# supplies its fallback (the CI target under ci_wait=wait; under
# ci_wait=never, issue 550, HEAD_NOW when this run committed nothing, else
# the reviewed head).
_ci_review_sha_before_own_pushes() {
    local hold n=0 own k
    [[ -n "$HEAD_NOW" && -n "$_ci_wt" ]] || return 0
    hold="$HEAD_NOW"
    while [[ -n "$hold" && "$n" -le "${#_RUN_COMMITTED_SHAS[@]}" ]]; do
        own=false
        for k in ${_RUN_COMMITTED_SHAS[@]+"${_RUN_COMMITTED_SHAS[@]}"}; do
            [[ "$k" == "$hold" ]] && { own=true; break; }
        done
        [[ "$own" == false ]] && break
        hold=$(git -C "$_ci_wt" rev-parse --verify --quiet "${hold}^" 2>/dev/null || echo "")
        n=$((n + 1))
    done
    [[ -n "$hold" ]] && printf '%s\n' "$hold"
    return 0
}

# A backport with no review is checked by CI alone (issue 520): skipping
# the CI wait would merge it unchecked.
if [[ "$BACKPORT_NEEDS_CI" == true ]] && { [[ "$NO_WAIT" == true ]] || [[ "$CI_WAIT" == never ]]; }; then
    {
        if [[ "$NO_WAIT" == true ]]; then
            echo "ERROR: PR #${PR_NUMBER} is a backport with no review at its head, so CI that ran and passed is its check, and --no-wait skips the CI wait. No merge attempted."
        else
            echo "ERROR: PR #${PR_NUMBER} is a backport with no review at its head, so CI that ran and passed is its check, and this root's ci_wait=never reads no CI (${CI_WAIT_SOURCE}). No merge attempted."
        fi
        echo "  A backport without CI goes to review-code first (its review then stands in for CI),"
        echo "  or --force-unreviewed merges it with a ## Merge (unreviewed) record."
    } >&2
    exit 1
fi
# A backport that CI stands in for (issue 520) was judged on the head gh
# named at the gate (_gate_head, HEAD_REVIEWED); CI is read and the merge
# is bound (--match-head-commit) at HEAD_NOW. A push between the two reads
# would merge a head never judged, so the stand-in is judged again at
# HEAD_NOW whenever it differs. Where the gate is enforced (a workspace
# pull request, as above) a head no longer clean, or one that cannot be
# read (nothing to bind the merge to), refuses; where the gate only
# reports, it is reported and recorded as a ## Merge (report-only) PR
# comment.
if [[ "$BACKPORT_NEEDS_CI" == true && -z "${_bp_bar:-}" ]]; then
    _bp_enforced=false
    [[ "$ENFORCE_MERGE_GATE" == true && "$WORKTREE_TYPE" == "workspace" && "$SKILL_PR" != true ]] && _bp_enforced=true
    _bp_now_why=""
    if [[ -z "$HEAD_NOW" ]]; then
        _bp_now_why="its current head could not be read, so the merge cannot be bound to the head it was judged on (\`${_gate_head:0:7}\`)"
    elif [[ "$HEAD_NOW" != "$_gate_head" ]]; then
        _bp_judged="$_gate_head"
        _gate_head="$HEAD_NOW"
        _bp_bar="$(_backport_ci_bar)"
        if [[ -n "$_bp_bar" ]]; then
            _bp_now_why="its head moved from \`${_bp_judged:0:7}\` (where the backport was judged clean) to \`${HEAD_NOW:0:7}\`, and at that head CI does not stand in for a review: ${_bp_bar}"
        else
            echo "  Backport PR: head moved to \`${HEAD_NOW:0:7}\` since the gate; judged again there, still a clean backport (CI and the merge are bound to it)"
        fi
    fi
    if [[ -n "$_bp_now_why" && "$_bp_enforced" == true ]]; then
        {
            echo "ERROR: PR #${PR_NUMBER} is a backport with no review, and ${_bp_now_why}. No merge attempted."
            echo "  Run merge_pr.sh again to judge the current head, send it to review-code,"
            echo "  or pass --force-unreviewed to merge it with a ## Merge (unreviewed) record."
        } >&2
        exit 1
    elif [[ -n "$_bp_now_why" ]]; then
        echo "  ⚠️  Backport PR (report-only): ${_bp_now_why}"
        # Recorded like the gate's own report-only reason (Step 1.5), but
        # on the PR: HEAD_NOW is already the head CI is read on and the
        # merge is bound to, and a timeline commit pushed now would move it.
        [[ -n "$HEAD_NOW" ]] && _gate_head_short="${HEAD_NOW:0:7}"
        _GATE_REC_COMMENT_ONLY="the head CI is read on and the merge is bound to was already read, and a timeline commit would move it"
        _gate_already_recorded "Merge (report-only)" "$_bp_now_why" || _gate_record "Merge (report-only)" "$_bp_now_why"
        _GATE_REC_COMMENT_ONLY=""
    fi
fi
if [[ "$NO_WAIT" == false && "$CI_WAIT" == wait ]]; then
    echo "  Waiting for CI on \`${CI_TARGET_SHA:0:7}\`..."
    # A failed workflows-count lookup must NOT be assumed to mean "zero
    # workflows" (issue #284 review) — that would let a `gh api` outage
    # masquerade as "no CI configured" and merge unverified. "unknown"
    # keeps the `none` branch below from taking the no-ci exit; it waits
    # out the grace window and errors instead, same as a real repo whose
    # checks just haven't registered yet. The count leaves out the
    # workflows that never register a check on a pull request
    # (MERGE_PR_CI_WORKFLOW_LEAVE_OUT, issue 428).
    _ci_wf_rc=0
    _ci_wf_json=$(gh api "repos/${PR_REPO_SLUG}/actions/workflows?per_page=100" 2>/dev/null) || _ci_wf_rc=$?
    if [[ $_ci_wf_rc -ne 0 ]]; then
        _ci_wf_count="unknown"
    else
        [[ -z "$_ci_wf_json" ]] && _ci_wf_json='{}'
        if jq -e . >/dev/null 2>&1 <<<"$_ci_wf_json"; then
            _ci_wf_count=$(_ci_count_workflows <<<"$_ci_wf_json")
            [[ "$_ci_wf_count" =~ ^[0-9]+$ ]] || _ci_wf_count="unknown"
        else
            _ci_wf_count="unknown"
        fi
    fi
    _ci_start=$(date +%s)
    _ci_deadline=$((_ci_start + MERGE_PR_CI_TIMEOUT_SECONDS))
    _ci_grace_deadline=$((_ci_start + MERGE_PR_CI_GRACE_SECONDS))
    _ci_result=""
    _ci_walked=false
    # The review hold's SHA (_ci_review_sha_before_own_pushes, above); with
    # no walk possible it stays CI_TARGET_SHA as Step 2 decided it.
    _ci_review_sha="$(_ci_review_sha_before_own_pushes)"
    [[ -z "$_ci_review_sha" ]] && _ci_review_sha="$CI_TARGET_SHA"
    _ci_head_excluded_last=""
    # Whether the review SHA's check-runs have been read at least once
    # (#323 review). Until they have, "no review running" is unknown, not
    # true: an empty last-seen state must never release the hold. The hold
    # stays unresolved, and at the grace deadline the wait refuses
    # (review-unreadable) rather than merge past a review it never saw.
    _ci_review_read=false
    while :; do
        _ci_poll_out=$(_ci_poll_state "$CI_TARGET_SHA")
        _ci_state="${_ci_poll_out%%|*}"
        _ci_excluded="${_ci_poll_out#*|}"
        if [[ "$_ci_review_sha" == "$CI_TARGET_SHA" && "$_ci_state" != error ]]; then
            _ci_review_read=true
        fi
        # Bookkeeping walk-back (#300, owner rule), once, on the first poll:
        # when the target has no verdict yet (nothing registered, or still
        # running), a bookkeeping-only ancestor that already reached success
        # or failure IS the verdict for this code — switch to it and re-poll.
        if [[ "$_ci_walked" == false ]]; then
            _ci_walked=true
            if [[ "$_ci_state" == none || "$_ci_state" == pending ]] && [[ -n "$_ci_wt" ]]; then
                _ci_switched=false
                _ci_pre_switch_sha="$CI_TARGET_SHA"
                for _ci_cand in $(_ci_walk_bookkeeping "$_ci_wt" "$CI_TARGET_SHA"); do
                    _ci_probe=$(_ci_poll_state "$_ci_cand" 2>/dev/null); _ci_probe="${_ci_probe%%|*}"
                    if [[ "$_ci_probe" == success || "$_ci_probe" == failed ]]; then
                        echo "  CI target: \`${_ci_cand:0:7}\` — \`${CI_TARGET_SHA:0:7}\` differs from it only by bookkeeping commits (progress.md / work plans / roadmap); its checks already reached a verdict (#300)"
                        CI_TARGET_SHA="$_ci_cand"
                        _ci_switched=true
                        break
                    fi
                done
                if [[ "$_ci_switched" == true ]]; then
                    # When this poll read the review SHA itself (the
                    # pre-switch target was the review SHA), its excluded
                    # state is the last one actually seen. Seed the carry-over
                    # before the `continue` drops it: otherwise a failed first
                    # head re-read after the switch falls back to "" and a
                    # green target merges past a running review (#300 round 5).
                    # When it read another commit (#323: the review SHA can
                    # differ from the CI target), that commit's review state
                    # says nothing about the review SHA's, so nothing is seeded
                    # and the hold waits for a read of the review SHA itself.
                    if [[ "$_ci_pre_switch_sha" == "$_ci_review_sha" ]]; then
                        _ci_head_excluded_last="$_ci_excluded"
                    fi
                    continue
                fi
            fi
        fi
        # Review state always comes from the real PR head, even after the
        # walk-back switched CI_TARGET_SHA to a bookkeeping ancestor: the
        # ancestor carries the CI verdict for this code, the head carries
        # the review. Re-read it every poll (not once, before the switch) so
        # a review that finishes mid-wait releases the hold. `2>/dev/null`
        # keeps a head-only CI failure out of the log — the head's CI state
        # is deliberately not this loop's verdict once it has walked back.
        if [[ "$_ci_review_sha" != "$CI_TARGET_SHA" ]]; then
            _ci_head_out=$(_ci_poll_state "$_ci_review_sha" 2>/dev/null)
            if [[ "${_ci_head_out%%|*}" == error ]]; then
                # A failed read must not silently drop a hold an earlier
                # poll established; keep the last state we actually saw.
                _ci_excluded="$_ci_head_excluded_last"
            else
                _ci_excluded="${_ci_head_out#*|}"
                _ci_head_excluded_last="$_ci_excluded"
                _ci_review_read=true
            fi
        fi
        # A review check-run that has not finished (`status=...`, no
        # conclusion) holds the merge unless the caller opted in: its
        # verdict is not CI, but merging under an unfinished review is
        # not the default (#300, owner rule).
        # `_ci_excluded` is a comma-joined list — a re-triggered review adds a
        # second run of the same name — so match anywhere, not anchored.
        _ci_review_pending=false
        if [[ "$_ci_excluded" == *status=* ]] && [[ "$ALLOW_PENDING_REVIEW" == false ]]; then
            _ci_review_pending=true
        fi
        # Never read yet: unresolved, so CI's green cannot merge (#323 review).
        _ci_review_unknown=false
        if [[ "$_ci_review_read" == false ]] && [[ "$ALLOW_PENDING_REVIEW" == false ]]; then
            _ci_review_unknown=true
        fi
        if [[ -n "$_ci_excluded" ]] && [[ "$_ci_excluded_noted" != "$_ci_excluded" ]]; then
            # Once per distinct state (running -> completed), not once per
            # poll — and the flag lives HERE, in the loop's own shell,
            # because `_ci_poll_state` is read through a command
            # substitution and cannot carry state back out of it.
            if [[ "$_ci_review_pending" == true ]]; then
                echo "  (check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' ${_ci_excluded}: review still in progress — waiting for it before merging; --allow-pending-review merges without it)"
            else
                echo "  (check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' ${_ci_excluded} is a review signal, excluded from CI — not used to block the merge)"
            fi
            _ci_excluded_noted="$_ci_excluded"
        fi
        _ci_now=$(date +%s)
        case "$_ci_state" in
            success)
                if [[ "$_ci_review_pending" == true ]]; then
                    if [[ "$_ci_now" -ge "$_ci_deadline" ]]; then
                        _ci_result="review-pending"; break
                    fi
                elif [[ "$_ci_review_unknown" == true ]]; then
                    if [[ "$_ci_now" -ge "$_ci_grace_deadline" ]]; then
                        _ci_result="review-unreadable"; break
                    fi
                else
                    _ci_result="success"; break
                fi
                ;;
            failed)  _ci_result="failed"; break ;;
            no-success) _ci_result="no-success"; break ;;
            error)
                if [[ "$_ci_now" -ge "$_ci_grace_deadline" ]]; then
                    _ci_result="api-error"; break
                fi
                ;;
            none)
                if [[ "$_ci_wf_count" != "unknown" ]] && [[ "${_ci_wf_count:-0}" -eq 0 ]]; then
                    # No CI at all — the pending-review rule still holds.
                    if [[ "$_ci_review_pending" == true ]]; then
                        if [[ "$_ci_now" -ge "$_ci_deadline" ]]; then
                            _ci_result="review-pending"; break
                        fi
                    elif [[ "$_ci_review_unknown" == true ]]; then
                        if [[ "$_ci_now" -ge "$_ci_grace_deadline" ]]; then
                            _ci_result="review-unreadable"; break
                        fi
                    elif [[ "$BACKPORT_NEEDS_CI" == true ]]; then
                        _ci_result="backport-no-ci"; break
                    else
                        _ci_result="no-ci"; break
                    fi
                elif [[ "$_ci_now" -ge "$_ci_grace_deadline" ]]; then
                    _ci_result="never-registered"; break
                fi
                ;;
            *)  # pending, registered
                if [[ "$_ci_now" -ge "$_ci_deadline" ]]; then
                    _ci_result="timeout"; break
                fi
                ;;
        esac
        [[ "$MERGE_PR_CI_POLL_SECONDS" -gt 0 ]] && sleep "$MERGE_PR_CI_POLL_SECONDS"
    done
    # A backport whose CI is its check (issue 520): every way of ending
    # without a check that ran and succeeded refuses, and says what to do.
    if [[ "$BACKPORT_NEEDS_CI" == true ]]; then
        case "$_ci_result" in
            no-success|backport-no-ci|never-registered|timeout)
                case "$_ci_result" in
                    no-success) _bp_ci_why="CI ran but no check succeeded (all skipped or neutral) on \`${CI_TARGET_SHA:0:7}\`" ;;
                    backport-no-ci) _bp_ci_why="${PR_REPO_SLUG} has no CI configured" ;;
                    never-registered) _bp_ci_why="no checks registered for \`${CI_TARGET_SHA:0:7}\` after ${MERGE_PR_CI_GRACE_SECONDS}s" ;;
                    timeout) _bp_ci_why="CI checks did not complete on \`${CI_TARGET_SHA:0:7}\` within ${MERGE_PR_CI_TIMEOUT_SECONDS}s" ;;
                esac
                {
                    echo "ERROR: PR #${PR_NUMBER} is a backport with no review at its head, so CI that ran and passed is its check: ${_bp_ci_why}. No merge attempted."
                    echo "  A backport without CI goes to review-code first (its review then stands in for CI),"
                    echo "  or --force-unreviewed merges it with a ## Merge (unreviewed) record."
                } >&2
                exit 1 ;;
        esac
    fi
    case "$_ci_result" in
        success)
            echo "  ✅ CI checks passed on \`${CI_TARGET_SHA:0:7}\`" ;;
        no-ci)
            echo "  no CI configured for ${PR_REPO_SLUG}; nothing to wait for" ;;
        failed)
            _pr_url=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json url --jq '.url' 2>/dev/null || echo "")
            {
                echo "ERROR: CI checks failed on \`${CI_TARGET_SHA:0:7}\`"
                [[ -n "$_pr_url" ]] && echo "  See: $_pr_url"
                echo "  Fix the failure and re-run, or pass --no-wait to skip the CI wait for this merge"
                echo "  (a root that does not gate its merges on CI sets ci_wait=never; see .agent/scripts/ci_wait.sh)."
            } >&2
            exit 1 ;;
        api-error)
            {
                echo "ERROR: gh api failed repeatedly while checking CI for \`${CI_TARGET_SHA:0:7}\` (rate limit, network, 5xx, or auth) after ${MERGE_PR_CI_GRACE_SECONDS}s"
                echo "  No merge attempted — re-run once the API is reachable, or pass --no-wait to skip the CI wait for this merge"
                echo "  (a root that does not gate its merges on CI sets ci_wait=never; see .agent/scripts/ci_wait.sh)."
            } >&2
            exit 1 ;;
        never-registered)
            {
                echo "ERROR: no checks registered for \`${CI_TARGET_SHA:0:7}\` after ${MERGE_PR_CI_GRACE_SECONDS}s"
                echo "  if this commit is excluded by workflow path filters, re-run with --no-wait"
                echo "  (a root whose pull requests run no CI sets ci_wait=never; see .agent/scripts/ci_wait.sh)"
            } >&2
            exit 1 ;;
        timeout)
            _pr_url=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json url --jq '.url' 2>/dev/null || echo "")
            {
                echo "ERROR: CI checks did not complete on \`${CI_TARGET_SHA:0:7}\` within ${MERGE_PR_CI_TIMEOUT_SECONDS}s"
                [[ -n "$_pr_url" ]] && echo "  See: $_pr_url"
            } >&2
            exit 1 ;;
        review-unreadable)
            {
                echo "ERROR: could not read the check-runs of \`${_ci_review_sha:0:7}\`, the commit the review runs on, within ${MERGE_PR_CI_GRACE_SECONDS}s, so whether review check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' is still in progress is unknown (CI itself is green or absent)"
                echo "  No merge attempted — re-run once the API is reachable, or pass --allow-pending-review to merge without the review state."
            } >&2
            exit 1 ;;
        review-pending)
            _pr_url=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json url --jq '.url' 2>/dev/null || echo "")
            {
                echo "ERROR: review check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' still in progress on \`${_ci_review_sha:0:7}\` after ${MERGE_PR_CI_TIMEOUT_SECONDS}s (CI itself is green or absent)"
                [[ -n "$_pr_url" ]] && echo "  See: $_pr_url"
                echo "  Re-run once the review completes, or pass --allow-pending-review to merge without waiting for it."
            } >&2
            exit 1 ;;
    esac
elif [[ "$NO_WAIT" == true ]]; then
    echo "  CI wait skipped (--no-wait)"
elif [[ "$CI_WAIT" == never && "$ALLOW_PENDING_REVIEW" == true ]]; then
    # ci_wait=never with --allow-pending-review: no CI verdict is read and
    # no review hold applies, so there is nothing left to read.
    echo "  ci_wait=never for this root and --allow-pending-review: nothing to wait for (no CI verdict, no review hold)"
elif [[ "$CI_WAIT" == never ]]; then
    # ci_wait=never (issue 550): no CI verdict is read — no workflow count,
    # no commit status, no check-run of any commit but the review SHA's. The
    # pending-review hold stays (it guards a review a person requested, not
    # CI): one read of the review SHA's check-runs per poll
    # (_ci_review_poll_state), a failed read retried until the grace
    # deadline and then refused as review-unreadable. Its fallback, when the
    # walk cannot run: HEAD_NOW when this run committed nothing (then it
    # cannot be this run's own commit, and it is the newer head, the one
    # `wait` reads too), else the reviewed head, since HEAD_NOW can then be
    # this run's own record commit.
    _ci_review_sha="$(_ci_review_sha_before_own_pushes)"
    if [[ -z "$_ci_review_sha" ]]; then
        if [[ "${#_RUN_COMMITTED_SHAS[@]}" -eq 0 && -n "$HEAD_NOW" ]]; then
            _ci_review_sha="$HEAD_NOW"
        else
            _ci_review_sha="$HEAD_REVIEWED"
        fi
    fi
    if [[ -z "$_ci_review_sha" ]]; then
        # Nothing to read (neither head could be learned from GitHub or the
        # worktree): polling would only time out on an empty SHA, so refuse
        # at once, as unresolved, never as clear.
        {
            echo "ERROR: could not tell which commit a review of PR #${PR_NUMBER} runs on (neither the reviewed head nor the current head could be read), so whether review check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' is still in progress is unknown (CI is not read: ci_wait=never)"
            echo "  No merge attempted — re-run once GitHub answers, or pass --allow-pending-review to merge without the review state."
        } >&2
        exit 1
    fi
    echo "  ci_wait=never for this root; checking only for a review still in progress on \`${_ci_review_sha:0:7}\`"
    _ci_start=$(date +%s)
    _ci_deadline=$((_ci_start + MERGE_PR_CI_TIMEOUT_SECONDS))
    _ci_grace_deadline=$((_ci_start + MERGE_PR_CI_GRACE_SECONDS))
    _ci_result=""
    _ci_review_read=false
    _ci_head_excluded_last=""
    while :; do
        _ci_head_out=$(_ci_review_poll_state "$_ci_review_sha")
        if [[ "${_ci_head_out%%|*}" == error ]]; then
            # A failed read must not drop a hold an earlier poll saw.
            _ci_excluded="$_ci_head_excluded_last"
        else
            _ci_excluded="${_ci_head_out#*|}"
            _ci_head_excluded_last="$_ci_excluded"
            _ci_review_read=true
        fi
        _ci_review_pending=false
        [[ "$_ci_excluded" == *status=* ]] && _ci_review_pending=true
        if [[ -n "$_ci_excluded" ]] && [[ "$_ci_excluded_noted" != "$_ci_excluded" ]]; then
            if [[ "$_ci_review_pending" == true ]]; then
                echo "  (check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' ${_ci_excluded}: review still in progress — waiting for it before merging; --allow-pending-review merges without it)"
            else
                echo "  (check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' ${_ci_excluded}: review finished — not used to block the merge)"
            fi
            _ci_excluded_noted="$_ci_excluded"
        fi
        _ci_now=$(date +%s)
        if [[ "$_ci_review_read" == false ]]; then
            if [[ "$_ci_now" -ge "$_ci_grace_deadline" ]]; then
                _ci_result="review-unreadable"; break
            fi
        elif [[ "$_ci_review_pending" == true ]]; then
            if [[ "$_ci_now" -ge "$_ci_deadline" ]]; then
                _ci_result="review-pending"; break
            fi
        else
            _ci_result="review-clear"; break
        fi
        [[ "$MERGE_PR_CI_POLL_SECONDS" -gt 0 ]] && sleep "$MERGE_PR_CI_POLL_SECONDS"
    done
    case "$_ci_result" in
        review-clear)
            echo "  no review in progress on \`${_ci_review_sha:0:7}\`; CI not read (ci_wait=never)" ;;
        review-unreadable)
            {
                echo "ERROR: could not read the check-runs of \`${_ci_review_sha:0:7}\`, the commit the review runs on, within ${MERGE_PR_CI_GRACE_SECONDS}s, so whether review check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' is still in progress is unknown (CI is not read: ci_wait=never)"
                echo "  No merge attempted — re-run once the API is reachable, or pass --allow-pending-review to merge without the review state."
            } >&2
            exit 1 ;;
        review-pending)
            _pr_url=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json url --jq '.url' 2>/dev/null || echo "")
            {
                echo "ERROR: review check-run '${MERGE_PR_CI_EXCLUDE_CHECK_RUN}' still in progress on \`${_ci_review_sha:0:7}\` after ${MERGE_PR_CI_TIMEOUT_SECONDS}s (CI is not read: ci_wait=never)"
                [[ -n "$_pr_url" ]] && echo "  See: $_pr_url"
                echo "  Re-run once the review completes, or pass --allow-pending-review to merge without waiting for it."
            } >&2
            exit 1 ;;
    esac
else
    # Unreachable while the check after the ci_wait read holds; kept so a
    # value that is neither wait nor never can never skip the wait.
    echo "ERROR: unexpected ci_wait '${CI_WAIT}' at the CI wait; no merge attempted." >&2
    exit 2
fi

# --- Step 2 (cont.): Let mergeability settle before merging (#282, #290) ---
# Right after Step 1 / 1.5's own push, GitHub may still report
# `mergeable: UNKNOWN` while it recomputes — `gh pr merge` refuses
# instantly in that window. Poll until it resolves, bounded by the same
# grace window as the "checks never register" case above. This runs with
# or without --no-wait (#290): the recompute is caused by this script's own
# push, not by CI. rc 2 means it settled to `CONFLICTING`: fail fast with a
# clear message instead of letting `gh pr merge` fail on it below.
_mg_state=""
_mg_rc=0
_mg_state=$(_wait_for_mergeable) || _mg_rc=$?
if [[ $_mg_rc -eq 2 ]]; then
    _pr_url=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json url --jq '.url' 2>/dev/null || echo "")
    {
        echo "ERROR: PR #${PR_NUMBER} has merge conflicts (mergeable: CONFLICTING) — resolve them before merging"
        [[ -n "$_pr_url" ]] && echo "  See: $_pr_url"
    } >&2
    exit 1
elif [[ $_mg_rc -ne 0 ]]; then
    _pr_url=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json url --jq '.url' 2>/dev/null || echo "")
    {
        if [[ "$_mg_state" == "LOOKUP_FAILED" ]]; then
            echo "ERROR: mergeability for PR #${PR_NUMBER} never settled after ${MERGE_PR_CI_GRACE_SECONDS}s — the last poll could not reach GitHub (\`gh pr view\` failed), so the state is unknown rather than reported UNKNOWN"
        else
            echo "ERROR: mergeability for PR #${PR_NUMBER} never settled (still UNKNOWN) after ${MERGE_PR_CI_GRACE_SECONDS}s"
        fi
        [[ -n "$_pr_url" ]] && echo "  See: $_pr_url"
    } >&2
    exit 1
fi
echo "  mergeability: $_mg_state"

# --- Step 3: Merge ---
# GH_REPO_ARGS was set during PR resolution above (-R <repo> for a package
# or project PR, empty for a workspace PR). Don't re-resolve.
#
# GitHub's GraphQL merge has been observed refusing right after our own
# push with a mergeability recompute still in flight even after Step 2's
# settle reported `mergeable` — a narrow remaining race. The decision after
# a failed merge is read from GitHub's state, never from gh's wording
# (#691): first `--json state`, where MERGED (a merge by a race, or gh
# exiting non-zero after the server merged) is success with no second
# merge and CLOSED stops at once; with no checked head read (HEAD_NOW
# empty) there is nothing to bind a retry to, so it stops; then the head is
# read again as HEAD_NOW was, and a head that moved since the checks stops
# (the retry would merge a head nothing checked); otherwise re-poll
# mergeability once more (CONFLICTING stops with the conflict error) and
# retry the merge once. Both attempts are bound to HEAD_NOW with
# --match-head-commit (the first only when HEAD_NOW was read). Any failure takes this
# path, because by the time we read it the race has already ended with
# MERGEABLE, so a state-only trigger would miss it; the cost is that a
# network or auth failure waits up to MERGE_PR_CI_GRACE_SECONDS (while
# mergeability is unknown) before its single retry, then fails with its
# own message. Like the settle, this runs with or without --no-wait (#290).
_do_merge_once() {  # [gh pr merge args...]; gh's own error text goes to stderr for the reader
    gh pr merge "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --merge "$@"
}

# The PR's state as GitHub reports it (OPEN, CLOSED, MERGED), or empty
# when it could not be read.
_pr_state() {
    local json
    json=$(gh pr view "$PR_NUMBER" "${GH_REPO_ARGS[@]}" --json state 2>/dev/null) || return 0
    jq -r '.state // empty' <<<"$json" 2>/dev/null || true
}

echo "  Merging PR..."
_merge_rc=0
# Bound to the head the checks above passed (HEAD_NOW): GitHub refuses the
# merge if a push moved the head since. A head that could not be read
# leaves the first attempt unbound, as before #691, and no retry follows.
_bind_args=()
[[ -n "$HEAD_NOW" ]] && _bind_args=(--match-head-commit "$HEAD_NOW")
_do_merge_once ${_bind_args[@]+"${_bind_args[@]}"} || _merge_rc=$?
if [[ $_merge_rc -ne 0 ]]; then
    _state_after="$(_pr_state)"
    if [[ "$_state_after" == "MERGED" ]]; then
        echo "  gh pr merge exited $_merge_rc, but GitHub reports PR #${PR_NUMBER} as merged"
        _merge_rc=0
    elif [[ "$_state_after" == "CLOSED" ]]; then
        echo "ERROR: Merge failed for PR #${PR_NUMBER}: GitHub reports it closed, so there is nothing to retry" >&2
        exit 1
    else
        # The retry merges only the head the checks above passed. With no
        # such head read (HEAD_NOW empty) there is nothing to bind it to,
        # so it is refused. A head that moved since (a push during the
        # run) is refused, not merged unchecked; a head that cannot be read
        # now cannot be compared, so it is refused too. Either way: run
        # this script again to check the head.
        if [[ -z "$HEAD_NOW" ]]; then
            echo "ERROR: Merge failed for PR #${PR_NUMBER}, and the head the checks passed could not be read before the merge, so a retry could merge a head nothing checked; not retried. Run merge_pr.sh again." >&2
            exit 1
        fi
        _head_after="$(_current_head)"
        if [[ "$_head_after" != "$HEAD_NOW" ]]; then
            echo "ERROR: Merge failed for PR #${PR_NUMBER}, and its head is now \`${_head_after:-unreadable}\`, not the checked \`${HEAD_NOW:0:7}\`; not retried. Run merge_pr.sh again to check the new head." >&2
            exit 1
        fi
        echo "  ⚠️  gh pr merge failed (exit $_merge_rc) — re-polling mergeability once and retrying"
        _mg_retry_rc=0
        _wait_for_mergeable >/dev/null || _mg_retry_rc=$?
        if [[ $_mg_retry_rc -eq 2 ]]; then
            echo "ERROR: PR #${PR_NUMBER} now has merge conflicts (mergeable: CONFLICTING) — resolve them before merging" >&2
            exit 1
        fi
        _merge_rc=0
        # --match-head-commit: GitHub itself refuses the retry if the head
        # moved between the check above and this call.
        _do_merge_once --match-head-commit "$HEAD_NOW" || _merge_rc=$?
        if [[ $_merge_rc -ne 0 ]] && [[ "$(_pr_state)" == "MERGED" ]]; then
            echo "  gh pr merge exited $_merge_rc, but GitHub reports PR #${PR_NUMBER} as merged"
            _merge_rc=0
        fi
    fi
fi
if [[ $_merge_rc -ne 0 ]]; then
    echo "ERROR: Merge failed for PR #${PR_NUMBER}" >&2
    exit 1
fi
echo "  ✅ PR merged"

if [[ "$IS_PACKAGE_PR" == true ]]; then
    # --- Step 4 (package PR): sibling-PR cleanup rule (ADR-0012) ---
    # Delete the merged branch and sync in its own repo; check every OTHER
    # manifest entry for an open PR on its branch; if any is open — OR if
    # the check itself could not be completed (gh failure: network, auth,
    # rate limit) — keep the worktree and name why, otherwise remove it via
    # worktree_remove.sh (which itself preflights every entry for
    # uncommitted changes). Failing the check open (treating "couldn't ask
    # gh" as "no open PR") would let an outage remove a worktree whose
    # sibling PR is still open — nothing would be lost (branches survive in
    # the origin repos), but it's a silent failure, so this fails closed
    # instead.
    echo "  Package PR merged — checking sibling package PRs before cleanup..."
    _entries="$(wt_read_manifest "$PKG_WT_DIR")"
    declare -a _SIBLING_BLOCKERS=()
    declare -a _SIBLING_CHECK_FAILURES=()
    _OWN_ORIGIN=""
    while IFS=$'\t' read -r _m_origin _m_rel _m_branch; do
        [[ -z "$_m_origin" ]] && continue
        _m_remote="$(git -C "$_m_origin" remote get-url origin 2>/dev/null || echo "")"
        _m_slug="$(extract_gh_slug "$_m_remote")"
        if [[ "$_m_slug" == "$PR_REPO_SLUG" ]] && [[ "$_m_branch" == "$PR_BRANCH" ]]; then
            _OWN_ORIGIN="$_m_origin"
            continue
        fi
        if [[ -z "$_m_slug" ]]; then
            # Unverifiable sibling: fail closed, same as a gh failure below.
            _SIBLING_CHECK_FAILURES+=("${_m_origin} (branch: ${_m_branch}): no resolvable GitHub remote (origin='${_m_remote:-unset}')")
            continue
        fi
        _pr_list_err_file="$(mktemp)"
        _pr_list_rc=0
        _open_count="$(gh pr list -R "$_m_slug" --head "$_m_branch" --state open --json number --jq 'length' 2>"$_pr_list_err_file")" || _pr_list_rc=$?
        _pr_list_err="$(<"$_pr_list_err_file")"
        rm -f "$_pr_list_err_file"
        if [[ $_pr_list_rc -ne 0 ]]; then
            _SIBLING_CHECK_FAILURES+=("${_m_slug} (branch: ${_m_branch}): ${_pr_list_err:-gh pr list failed with no output}")
            continue
        fi
        if [[ "${_open_count:-0}" -gt 0 ]]; then
            _SIBLING_BLOCKERS+=("${_m_slug} (branch: ${_m_branch})")
        fi
    done <<< "$_entries"
    unset _m_origin _m_rel _m_branch _m_remote _m_slug _open_count _pr_list_err_file _pr_list_rc _pr_list_err

    # Delete the REMOTE branch and fast-forward the own repo's main checkout
    # now — neither needs the branch to be free of a local checkout. The
    # LOCAL branch is still checked out in this (not-yet-removed) package
    # worktree entry, so `git branch -d` would just fail every time (git
    # refuses to delete a branch checked out in any worktree, linked or
    # main) — deferred to the post-removal sweep below, reached only when
    # no sibling PR blocks cleanup. If a sibling keeps the worktree around,
    # the local branch stays too, correctly, since that entry's checkout is
    # still live.
    # Neither step is allowed to fail silently: a network, permission, or
    # non-fast-forward failure is reported with git's own stderr and marks
    # the cleanup incomplete (final summary below), rather than letting the
    # script go on to report an unqualified success.
    _CLEANUP_INCOMPLETE=false
    _WORKTREE_KEPT=false
    if [[ -n "$_OWN_ORIGIN" ]]; then
        _git_err=""
        # An auto-deleted branch is not a failure; any other failure is
        # printed and marks the cleanup incomplete (delete_remote_branch).
        delete_remote_branch "$_OWN_ORIGIN" "$PR_BRANCH" "$PR_REPO_SLUG" || _CLEANUP_INCOMPLETE=true
        # Fast-forward the owning repository's own checkout (the layer's
        # src/<repo> the worktree was made from) only when it is clean and
        # on the branch this PR merged into; anywhere else a pull would
        # move some other branch, or fail on a detached HEAD (a pin at a
        # tag or a commit) or a dirty tree, for no problem of the merge's.
        # There it fetches only and says why (issue 429), the rule
        # adapter_sync follows. A failed pull or fetch marks the cleanup
        # incomplete. The workspace and project sync (Step 6) is unchanged.
        _own_branch="$(git -C "$_OWN_ORIGIN" symbolic-ref --short -q HEAD 2>/dev/null || true)"
        _own_dirty="$(git -C "$_OWN_ORIGIN" status --porcelain 2>/dev/null || echo "status failed")"
        _OWN_FETCH_ONLY=""
        if [[ -z "$PR_BASE_REF" ]]; then
            _OWN_FETCH_ONLY="no base known (the PR's base branch could not be read)"
        elif [[ -z "$_own_branch" ]]; then
            _OWN_FETCH_ONLY="detached HEAD, not the base $PR_BASE_REF"
        elif [[ "$_own_branch" != "$PR_BASE_REF" ]]; then
            _OWN_FETCH_ONLY="on $_own_branch, not the base $PR_BASE_REF"
        elif [[ -n "$_own_dirty" ]]; then
            _OWN_FETCH_ONLY="not clean"
        fi
        if [[ -z "$_OWN_FETCH_ONLY" ]]; then
            # origin's base, named: never the branch's configured upstream,
            # which can be another remote or branch, or missing.
            if _git_err="$(wt_bounded_git -C "$_OWN_ORIGIN" pull --ff-only --no-rebase origin "$PR_BASE_REF" 2>&1)"; then
                echo "  ✅ $PR_REPO_SLUG synced ($PR_BASE_REF fast-forwarded at $_OWN_ORIGIN)"
            else
                echo "  ⚠️  Could not fast-forward $PR_REPO_SLUG's checkout at $_OWN_ORIGIN:" >&2
                echo "     ${_git_err:-no output}" >&2
                _CLEANUP_INCOMPLETE=true
            fi
        else
            _own_frc=0
            _git_err="$(wt_bounded_git -C "$_OWN_ORIGIN" fetch --quiet origin 2>&1)" || _own_frc=$?
            if [[ "$_own_frc" -eq 0 ]]; then
                echo "  ℹ️  $PR_REPO_SLUG's checkout at $_OWN_ORIGIN fetched only: $_OWN_FETCH_ONLY"
            else
                echo "  ⚠️  Could not fetch origin in $PR_REPO_SLUG's checkout at $_OWN_ORIGIN ($_OWN_FETCH_ONLY, so no pull was due):" >&2
                echo "     $(wt_fetch_why "$_own_frc" "${_git_err:-}")" >&2
                _CLEANUP_INCOMPLETE=true
                _OWN_FETCH_ONLY=""
            fi
        fi
        unset _git_err _own_branch _own_dirty _own_frc
    else
        echo "  ⚠️  Could not resolve $PR_REPO_SLUG's own manifest entry — remote branch/sync left untouched" >&2
        _CLEANUP_INCOMPLETE=true
    fi

    if [[ "${#_SIBLING_BLOCKERS[@]}" -gt 0 ]] || [[ "${#_SIBLING_CHECK_FAILURES[@]}" -gt 0 ]]; then
        _WORKTREE_KEPT=true
        echo "  ⚠️  Keeping worktree $PKG_WT_DIR — sibling package PR(s) still open or unchecked:"
        for _b in "${_SIBLING_BLOCKERS[@]}"; do
            echo "     - $_b"
        done
        for _b in "${_SIBLING_CHECK_FAILURES[@]}"; do
            echo "     - $_b — COULD NOT CHECK for an open PR (gh failed)"
        done
        if [[ "${#_SIBLING_CHECK_FAILURES[@]}" -gt 0 ]]; then
            echo "  Once you've confirmed those repos have no open PR, rerun:"
            echo "    $SCRIPT_DIR/worktree_remove.sh --issue $PKG_WT_ISSUE --type project --project $PKG_WT_PROJECT${PKG_WT_BACKPORT:+ --backport $PKG_WT_BACKPORT}"
            echo "  then delete the local branches it lists (it prints one 'git -C <repo> branch -d' per repo)."
        fi
    else
        echo "  Removing worktree..."
        cd "$ROOT_DIR"
        # A backport PR's own package worktree (issue 520), never the
        # issue's ordinary one, which --issue alone would find.
        _PKG_WR_BP=()
        [[ -n "$PKG_WT_BACKPORT" ]] && _PKG_WR_BP=(--backport "$PKG_WT_BACKPORT")
        if "$SCRIPT_DIR/worktree_remove.sh" --issue "$PKG_WT_ISSUE" --type project --project "$PKG_WT_PROJECT" ${_PKG_WR_BP[@]+"${_PKG_WR_BP[@]}"}; then
            echo "  ✅ Worktree removed"
            # Sweep every manifest entry (not just the one just merged) for
            # a local branch whose remote counterpart is already gone. A PR
            # that merged earlier, while a sibling PR was still open, only
            # got its remote branch deleted at the time (the local one was
            # deferred, above) — now that the whole worktree is gone, every
            # entry's checkout is free, so finish deleting whichever local
            # branches the remote has already dropped. Anything still on
            # its origin is left alone and named.
            while IFS=$'\t' read -r _cm_origin _cm_rel _cm_branch; do
                [[ -z "$_cm_origin" ]] && continue
                [[ -z "$_cm_branch" ]] && continue
                git -C "$_cm_origin" show-ref --verify --quiet "refs/heads/$_cm_branch" || continue
                _cm_remote="$(git -C "$_cm_origin" remote get-url origin 2>/dev/null || echo "")"
                _cm_slug="$(extract_gh_slug "$_cm_remote")"
                _cm_lsremote_rc=0
                git -C "$_cm_origin" ls-remote --exit-code origin "refs/heads/$_cm_branch" >/dev/null 2>&1 || _cm_lsremote_rc=$?
                case $_cm_lsremote_rc in
                    0)
                        echo "  ℹ️  Branch '$_cm_branch' still exists on origin (${_cm_slug:-$_cm_origin}) — leaving the local branch in place"
                        ;;
                    2)
                        # Safe delete on purpose: a branch with unmerged work
                        # (a sibling PR closed without merging, say) is kept
                        # and the reason surfaced, never silently skipped.
                        if _cm_err="$(git -C "$_cm_origin" branch -d "$_cm_branch" 2>&1)"; then
                            echo "  ✅ Local branch deleted ($_cm_branch, ${_cm_slug:-$_cm_origin})"
                        else
                            echo "  ⚠️  Kept local branch '$_cm_branch' in ${_cm_slug:-$_cm_origin} — remote is gone but:" >&2
                            echo "     ${_cm_err:-git branch -d failed with no output}" >&2
                            echo "     Delete it with: git -C $_cm_origin branch -D $_cm_branch   (if that work is truly abandoned)" >&2
                        fi
                        ;;
                    *)
                        echo "  ⚠️  Could not check whether '$_cm_branch' still exists on origin (${_cm_slug:-$_cm_origin}) — leaving the local branch in place" >&2
                        ;;
                esac
            done <<< "$_entries"
            unset _cm_origin _cm_rel _cm_branch _cm_remote _cm_slug _cm_lsremote_rc
        else
            echo "  ⚠️  Worktree removal failed — check for uncommitted changes" >&2
            _CLEANUP_INCOMPLETE=true
        fi
    fi
    unset _entries
elif [[ "${REPO_KIND:-}" == "package" ]]; then
    # --- Step 4 (package repo, no matching package worktree) ---
    # An explicit --repo that is neither the workspace nor the project and has
    # no .worktree-repos entry on this branch: nothing local belongs to this
    # PR, so there is nothing to remove. Never fall through to the single-repo
    # path — worktree_remove.sh --issue N --type project would match some
    # OTHER repo's issue-N worktree.
    echo "  No local package worktree has $PR_REPO_SLUG on branch '$PR_BRANCH' — nothing local to clean up."
    echo "  (Remote branch left as-is; delete it on GitHub if the merge did not.)"
else
    # --- Step 4 (workspace / single-repo project PR) ---
    # From the workspace root before anything else: worktree removal must
    # not run from inside the worktree, and Step 6's `git pull` syncs the
    # current directory, which must be the workspace root on every branch
    # below, including a skill PR with no worktree to remove (issue 478).
    cd "$ROOT_DIR"
    if [[ "${PR_CROSS_REPO:-false}" == true ]]; then
        # A PR from a fork: its head branch is the fork's. A local worktree
        # or branch of the same name is someone's local work, not this PR's,
        # so none is removed (the local branch delete below skips it too).
        echo "  ℹ️  Local worktree left alone: PR #${PR_NUMBER} is from a fork, so '$PR_BRANCH' here is not its head branch"
    elif [[ "$SKILL_PR" == true || "$BACKPORT_PR" == true ]]; then
        # A backport PR (issue 520) is removed the same way: by its own
        # branch, so the issue's ordinary worktree, which --issue would
        # find, is left alone.
        # A skill PR (issue 478): the worktree that has the PR's head branch
        # checked out, found by git (the workspace root, or the project root
        # for a project PR, as Step 1 looks), and removed by its path, never
        # by skill name (worktree_remove.sh --skill takes the newest match,
        # #374). worktree_remove.sh refuses a main checkout and, without
        # --force, a worktree with uncommitted changes.
        _SK_REPO="$ROOT_DIR"
        [[ "$WORKTREE_TYPE" == "project" ]] && _SK_REPO="$PJ_REPO_ROOT"
        _SK_WT=$(find_worktree_for_branch "$_SK_REPO" "$PR_BRANCH" || true)
        # Its git dir, empty when git cannot read it: only a readable git
        # dir equal to the common dir is a main checkout (two empty outputs
        # are not). A stale entry whose folder is gone is pruned; anything
        # else goes to worktree_remove.sh, which says what it is.
        _SK_GITDIR=""
        [[ -n "$_SK_WT" ]] && _SK_GITDIR="$(git -C "$_SK_WT" rev-parse --path-format=absolute --git-dir 2>/dev/null || true)"
        if [[ -z "$_SK_WT" ]]; then
            echo "  No worktree has '$PR_BRANCH' checked out — nothing to remove"
        elif [[ ! -d "$_SK_WT" ]]; then
            echo "  Worktree $_SK_WT is gone already — pruning its stale entry"
            git -C "$_SK_REPO" worktree prune
        elif [[ -n "$_SK_GITDIR" && "$_SK_GITDIR" \
                == "$(git -C "$_SK_WT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" ]]; then
            # The main checkout itself is on the skill branch: it is never
            # removed (worktree_remove.sh --path refuses it), and Step 5's
            # local branch delete will report the branch kept.
            echo "  ⚠️  The main checkout $_SK_WT has '$PR_BRANCH' checked out — it is never removed;" >&2
            echo "     switch it to the default branch, then delete '$PR_BRANCH' there by hand" >&2
            _CLEANUP_INCOMPLETE=true
        else
            echo "  Removing worktree..."
            _WR_ARGS=(--path "$_SK_WT" --type "$WORKTREE_TYPE")
            [[ "$WORKTREE_TYPE" == "project" ]] && [[ -n "$PROJECT_ARG" ]] && _WR_ARGS+=(--project "$PROJECT_ARG")
            if "$SCRIPT_DIR/worktree_remove.sh" "${_WR_ARGS[@]}"; then
                echo "  ✅ Worktree removed"
            else
                echo "  ⚠️  Worktree removal failed — check for uncommitted changes" >&2
                _CLEANUP_INCOMPLETE=true
            fi
        fi
        unset _SK_REPO _SK_WT _SK_GITDIR _WR_ARGS
    elif [[ -n "$WORKTREE_TYPE" ]]; then
        echo "  Removing worktree..."
        _WR_ARGS=(--issue "$ISSUE_NUM" --type "$WORKTREE_TYPE")
        [[ "$WORKTREE_TYPE" == "project" ]] && [[ -n "$PROJECT_ARG" ]] && _WR_ARGS+=(--project "$PROJECT_ARG")
        if "$SCRIPT_DIR/worktree_remove.sh" "${_WR_ARGS[@]}"; then
            echo "  ✅ Worktree removed"
        else
            echo "  ⚠️  Worktree removal failed — check for uncommitted changes" >&2
            _CLEANUP_INCOMPLETE=true
        fi
        unset _WR_ARGS
    fi

    # --- Step 5: Delete branches (remote now, local after the sync) ---
    echo "  Cleaning up branches..."
    # The project's checkout root (#265): PJ_REPO_ROOT (the registered root
    # resolved above) when this is a project PR, else the
    # workspace root.
    if [[ "$WORKTREE_TYPE" == "project" ]] && [[ -n "$PJ_REPO_ROOT" ]]; then
        BRANCH_REPO="$PJ_REPO_ROOT"
    else
        BRANCH_REPO="$ROOT_DIR"
    fi
    # The same rule as the package path (issue 478): an auto-deleted branch
    # is not a failure; any other failure is printed with git's stderr,
    # naming the branch left behind, and marks the cleanup incomplete.
    delete_remote_branch "$BRANCH_REPO" "$PR_BRANCH" "${PR_REPO_SLUG:-origin}" || _CLEANUP_INCOMPLETE=true

    # --- Step 6: Sync ---
    if [[ "$(git branch --show-current 2>/dev/null)" == "$PR_BRANCH" ]]; then
        # The workspace's main checkout is still on the merged branch (named
        # above); its upstream was just deleted, so a pull has nothing to
        # follow. Nothing is synced until it is switched back.
        echo "  ⚠️  Workspace not synced: its checkout is on '$PR_BRANCH', not the default branch" >&2
        _CLEANUP_INCOMPLETE=true
    else
        echo "  Syncing main..."
        git pull --ff-only
        echo "  ✅ Workspace synced"
    fi

    # Also sync project repo for project-type merges
    if [[ "$WORKTREE_TYPE" == "project" ]] && [[ -n "$PJ_REPO_ROOT" ]] && [[ -e "$PJ_REPO_ROOT/.git" ]]; then
        echo "  Syncing project..."
        git -C "$PJ_REPO_ROOT" pull --ff-only 2>/dev/null && echo "  ✅ Project synced" || true
    fi

    # --- Step 5, local half: after the sync (issue 478) ---
    # `branch -d` asks whether the branch is merged into its upstream or
    # into HEAD. A skill branch has no upstream (worktree_create.sh makes it
    # --no-track) and a tracking ref may be pruned, so HEAD decides, and it
    # must be the default branch with the merge pulled in: before the sync
    # an ordinary merged branch would read as "not fully merged".
    # Safe delete (-d), as the package path does: a local branch that is
    # absent is nothing to do; one that git will not delete (unmerged work,
    # still checked out in a worktree) is reported with git's stderr and
    # marks the cleanup incomplete, never silently kept. A PR from a fork
    # has no local branch of its own here (Step 4).
    if [[ "${PR_CROSS_REPO:-false}" == true ]]; then
        echo "  ℹ️  Local branch left alone: PR #${PR_NUMBER} is from a fork"
    elif git -C "$BRANCH_REPO" show-ref --verify --quiet "refs/heads/$PR_BRANCH"; then
        if _git_err="$(git -C "$BRANCH_REPO" branch -d "$PR_BRANCH" 2>&1)"; then
            echo "  ✅ Local branch deleted"
        else
            echo "  ⚠️  Kept local branch '$PR_BRANCH' in $BRANCH_REPO:" >&2
            echo "     ${_git_err:-git branch -d failed with no output}" >&2
            echo "     Delete it with: git -C $BRANCH_REPO branch -D $PR_BRANCH   (if that work is truly abandoned)" >&2
            _CLEANUP_INCOMPLETE=true
        fi
        unset _git_err
    fi
fi

echo ""
echo "========================================"
if [[ "${_CLEANUP_INCOMPLETE:-false}" == true ]]; then
    echo "⚠️  Done: PR #${PR_NUMBER} merged, but cleanup incomplete — see warnings above"
elif [[ "${_WORKTREE_KEPT:-false}" == true ]]; then
    echo "✅ Done: PR #${PR_NUMBER} merged; worktree kept until the sibling package PR(s) above are resolved"
elif [[ -n "${_OWN_FETCH_ONLY:-}" ]]; then
    echo "✅ Done: PR #${PR_NUMBER} merged and cleaned up; $PR_REPO_SLUG's checkout was fetched only, not fast-forwarded ($_OWN_FETCH_ONLY)"
else
    echo "✅ Done: PR #${PR_NUMBER} merged, cleaned up, and synced"
fi
echo "========================================"

# Warn if the caller's shell may be in a deleted directory
if [[ -n "$WORKTREE_TYPE" ]]; then
    echo ""
    echo "NOTE: If you ran this from inside the worktree, run:"
    echo "  cd $ROOT_DIR"
fi
