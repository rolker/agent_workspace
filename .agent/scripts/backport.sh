#!/usr/bin/env bash
# .agent/scripts/backport.sh
# Summary: Carry an issue's merged fix to a second branch of the same repository: worktree, picks, ## Backport entry, pull request (issue 520)
#
# Usage:
#   backport.sh --issue <N|owner/repo#N> --pr <M> --base <branch>
#               --type workspace|project [--project <name>]
#               [--layer <l> --package-repos <repo>] [--no-push]
#
# Run by the host from the session's root (run-issue's backport step), after
# the owner named the merged pull request <M> and the second branch <base>.
# It is the one maker of a backport worktree (worktree_create.sh
# --backport <base>): branch feature/issue-<N>-backport-<base>, started
# from origin/<base>; records in issue-<N>/backport-<slug>/progress.md
# (records_backport_sub), never issue-<N>/progress.md.
#
# Refused, with nothing made or written (exit 1):
#   - a qualified --issue owner/repo#N whose repository is not origin's
#     (case aside) in the checkout the backport is made in;
#   - <M> is not merged, or not issue <N>'s (its head branch is not
#     feature/issue-<N>[-...]), or not of the issue's repository (gh reads
#     it with -R <the issue's repository>), or merged into <base> itself;
#   - <M> was not merged by --merge: its merge commit has one parent
#     (squash or rebase merges go through the normal review instead);
#   - its merge commit (or its whole head) is already in origin/<base>:
#     nothing to carry;
#   - its branch holds a merge commit of its own (a merge into it), or its
#     merge commit changed code itself (its tree differs, outside the
#     issue's records folder, from `git merge-tree --write-tree` of its two
#     parents: a local merge whose conflicts were resolved by hand): a
#     change made in a merge is not carried by picking the other commits,
#     so it goes through the normal review instead;
#   - <M> was backported to <base> already: origin/<base> holds
#     issue-<N>/backport-<slug>/progress.md with a `## Backport` whose
#     **Source-PR** is #<M> (git only; another pull request of the same
#     issue to the same base appends to that folder), or the backport
#     branch exists on origin (resume it with /run-issue <N> --backport
#     <base>), or exists locally without being a resumable failed backport
#     (below);
#   - the source timeline cannot be read (records_ref_file.sh exit 1, 3
#     or 4, from the new worktree, which is removed again).
#
# A fresh backport picks `git rev-list --reverse --no-merges <merge>^1..
# <merge>^2` with `git cherry-pick -x`, one commit at a time. Every path in
# the issue's own records folder (.agent/work-plans/issue-<N>/) is dropped
# from a pick (the backport folder keeps the backport's own timeline), and a
# commit that changes only that folder is skipped (paths are read
# NUL-delimited, so an unusual file name is matched as it is). A pick git
# finds empty (its change is in <base> already) is skipped and named. A
# conflict, or a pick git refuses without applying it (an untracked file in
# the way, an index.lock), aborts that pick (the picks before it stay
# committed) and writes a failed
# `## Backport` entry naming the conflicting commit (**Conflict**), the
# commits not yet picked (**Not-Picked**) and **Base** (the origin/<base>
# commit used); nothing is pushed (exit 3). On success it writes a complete
# `## Backport` entry, pushes the branch and opens the pull request into
# <base> with gh_create_pr.sh ("Part of #<N>", a `## Decision summary`
# naming the source pull request, the picks and CI as the check). With
# --no-push (tests) it stops after the entry.
#
# After a failed backport, the same command runs again (run-issue's retry
# or takeover answer; the arguments come from the failed entry's
# **Source-PR** and the branch's base). The local backport worktree is
# resumable when its branch is not on origin, it is clean (no change to a
# tracked file, no untracked file, no cherry-pick in progress), and its
# newest `## Backport` entry is failed for this Source-PR with only
# `## Checkpoint` entries after it. Then exactly one of:
#   (a) a commit after the failed entry names the conflicting commit in its
#       `(cherry picked from commit <sha>)` line (resolved by hand, `git
#       cherry-pick -x <sha>` then `git cherry-pick --continue`): the
#       commits still listed are picked, any issue-<N>/ records a hand pick
#       brought in (outside the backport folder) are removed again in one
#       commit, and a complete entry lists every hand-resolved commit of
#       the backport in **Hand-Resolved** (those of earlier failed entries
#       included): `next` sends it to review-code, not to the merge
#       question;
#   (b) origin/<base> has moved past the failed entry's **Base**, and the
#       branch holds no hand-resolved commit: it starts over in place (the
#       branch reset to the new origin/<base>, the backport folder carried
#       across and committed again, so the failed entry stays on the
#       timeline) and picks again;
#   (c) otherwise nothing is written, and it refuses: the same picks on the
#       same base conflict again; take over or stop (the message says how).
# A code commit after the failed entry that (a) does not account for (a
# merge commit, one that names no listed commit, or not the conflicting
# one) refuses before (b), so a reset never discards hand work; so does a
# hand-resolved commit from an earlier entry when the base has moved, and a
# branch that no longer holds the failed entry's **Branch** commit (it was
# rewritten by hand). A complete entry after (a) names the failed entry's
# **Base** as its own: the branch is built on it, wherever origin/<base>
# is now.
#
# A step that fails after this run changed the repository (the worktree
# made has no single checkout of the issue, the restart's or the records
# removal's commit, or the entry itself cannot be written) undoes what the
# run did: a fresh run removes its worktree and branch, a resume puts the
# branch back where it found it; the message says so, or says what is left
# when that cleanup fails (exit 1).
#
# Exit codes: 0 complete (and, without --no-push, pushed with its pull
# request open); 1 refused, nothing written; 2 usage; 3 a conflict, the
# failed entry written; 4 origin or GitHub could not be asked, nothing
# written; 5 the backport is complete but the push or the pull request
# failed (the entry is committed; rerunning is refused as the branch
# exists: push and open the pull request by hand, as the message says).
#
# user-tier: guarded -- registry_require_root, as the worktree scripts.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CALLER_DIR="$PWD"
# shellcheck source=_worktree_helpers.sh
source "$SCRIPT_DIR/_worktree_helpers.sh"
# shellcheck source=_issue_helpers.sh
source "$SCRIPT_DIR/_issue_helpers.sh"
# shellcheck source=_resolve_work_plans_dir.sh
source "$SCRIPT_DIR/_resolve_work_plans_dir.sh"

PYTHON="${PYTHON:-python3}"

usage() {
    {
        echo "usage: backport.sh --issue <N|owner/repo#N> --pr <M> --base <branch> --type workspace|project"
        echo "                   [--project <name>] [--layer <l> --package-repos <repo>] [--no-push]"
        [[ -n "${1:-}" ]] && echo "  $1"
    } >&2
    exit 2
}

# refuse <message...>: nothing was written; exit 1.
refuse() {
    echo "ERROR: backport.sh: $*" >&2
    exit 1
}

ISSUE_REF="" SRC_PR="" BASE="" TYPE="" PROJECT="" LAYER="" PACKAGE_REPOS="" NO_PUSH=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --issue) [[ $# -ge 2 ]] || usage "--issue needs a value"; ISSUE_REF="$2"; shift 2 ;;
        --pr) [[ $# -ge 2 ]] || usage "--pr needs a value"; SRC_PR="$2"; shift 2 ;;
        --base) [[ $# -ge 2 ]] || usage "--base needs a value"; BASE="$2"; shift 2 ;;
        --type) [[ $# -ge 2 ]] || usage "--type needs a value"; TYPE="$2"; shift 2 ;;
        --project) [[ $# -ge 2 ]] || usage "--project needs a value"; PROJECT="$2"; shift 2 ;;
        --layer) [[ $# -ge 2 ]] || usage "--layer needs a value"; LAYER="$2"; shift 2 ;;
        --package-repos) [[ $# -ge 2 ]] || usage "--package-repos needs a value"; PACKAGE_REPOS="$2"; shift 2 ;;
        --no-push) NO_PUSH=true; shift ;;
        -h|--help) usage ;;
        *) usage "unknown argument $1" ;;
    esac
done

if [[ "$ISSUE_REF" =~ ^[0-9]+$ ]]; then
    N="$ISSUE_REF"; QUAL_REPO=""
elif [[ "$ISSUE_REF" =~ ^([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)#([0-9]+)$ ]]; then
    QUAL_REPO="${BASH_REMATCH[1]}"; N="${BASH_REMATCH[2]}"
else
    usage "--issue <N> or <owner/repo#N> is required (got '$ISSUE_REF')"
fi
[[ "$SRC_PR" =~ ^[0-9]+$ ]] || usage "--pr <M> must be a pull request number (got '$SRC_PR')"
wt_valid_branch_name "$BASE" && [[ "$BASE" != *[[:space:]]* ]] || usage "--base '$BASE' is not a valid branch name"
[[ "$TYPE" == workspace || "$TYPE" == project ]] || usage "--type must be workspace or project"
if [[ -n "$LAYER" || -n "$PACKAGE_REPOS" ]]; then
    [[ -n "$LAYER" && -n "$PACKAGE_REPOS" ]] || usage "--layer and --package-repos go together"
    [[ "$TYPE" == project && -n "$QUAL_REPO" ]] || usage "--layer/--package-repos need --type project and --issue owner/repo#N"
fi
if [[ -z "${AGENT_NAME:-}" || -z "${AGENT_EMAIL:-}" ]]; then
    echo "ERROR: backport.sh: AGENT_NAME/AGENT_EMAIL are not set — source set_git_identity_env.sh first" >&2
    exit 2
fi

ROOT_DIR="$(wt_main_root "$SCRIPT_DIR" backport.sh)" || exit 1
registry_require_root "$ROOT_DIR" || exit 1

BP_BRANCH="$(wt_backport_branch "$N" "$BASE")"
SLUG="$(wt_backport_slug "$BASE")"
REC_DIR=".agent/work-plans/issue-$N"
BP_DIR="$REC_DIR/backport-$SLUG"

TMP="$(mktemp -d)" || { echo "ERROR: backport.sh: mktemp failed" >&2; exit 1; }
trap 'rm -rf -- "$TMP"' EXIT

WT_ARGS=(--issue "$ISSUE_REF" --type "$TYPE")
[[ -n "$PROJECT" ]] && WT_ARGS+=(--project "$PROJECT")

# --- The repository: the existing backport worktree's checkout, else the
# checkout the backport is made from (the workspace's main checkout; a
# project's owning repository from the adapter's worktree_repos).
WT_TOP="$(cd "$CALLER_DIR" && "$SCRIPT_DIR/worktree_enter.sh" "${WT_ARGS[@]}" --backport "$BASE" --print-path 2>/dev/null)" || WT_TOP=""
CHECKOUT=""
if [[ -n "$WT_TOP" ]]; then
    CHECKOUT="$(issue_checkout_of "$WT_TOP" "$N")" || exit 1
    REPO="$CHECKOUT"
elif [[ "$TYPE" == workspace ]]; then
    REPO="$ROOT_DIR"
else
    AD_ARGS=()
    [[ -n "$PROJECT" ]] && AD_ARGS+=(--project "$PROJECT")
    WR_ARGS=(--issue "$ISSUE_REF")
    [[ -n "$LAYER" ]] && WR_ARGS+=(--layer "$LAYER" --package-repos "$PACKAGE_REPOS")
    LINES="$(cd "$CALLER_DIR" && "$SCRIPT_DIR/adapter" "${AD_ARGS[@]}" worktree_repos "${WR_ARGS[@]}")" \
        || refuse "adapter worktree_repos failed for $ISSUE_REF (above); the repository to backport in is not known"
    REPO="$(awk -F'\t' -v b="feature/issue-$N" 'NF && $3 == b { print $1; exit }' <<< "$LINES")"
    [[ -n "$REPO" ]] || refuse "no repository of $ISSUE_REF is on feature/issue-$N in adapter worktree_repos; the repository to backport in is not known"
fi
git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || refuse "$REPO is not a git checkout"

# --- The source pull request, from GitHub, in the issue's repository.
ORIGIN_SLUG="$(extract_gh_slug "$(git -C "$REPO" remote get-url origin 2>/dev/null)")"
[[ -n "$ORIGIN_SLUG" ]] || refuse "origin of $REPO names no GitHub repository, and the source pull request is read from GitHub"
# The branch is pushed to origin of $REPO and its pull request opened in
# the issue's repository: the two must be one (a fork or a mirror as
# origin would push to one repository and open the pull request in another).
if [[ -n "$QUAL_REPO" && "${QUAL_REPO,,}" != "${ORIGIN_SLUG,,}" ]]; then
    refuse "--issue $ISSUE_REF names $QUAL_REPO, but origin of $REPO is $ORIGIN_SLUG; the backport is pushed to origin and its pull request opened in the issue's repository, so the two must be the same repository"
fi
GH_SLUG="${QUAL_REPO:-$ORIGIN_SLUG}"
PR_JSON="$(gh pr view "$SRC_PR" -R "$GH_SLUG" --json number,state,mergeCommit,baseRefName,headRefName,title,url 2>"$TMP/gh.err")" || {
    echo "ERROR: backport.sh: gh could not read pull request #$SRC_PR of $GH_SLUG: $(head -c 400 "$TMP/gh.err" | tr '\n' ' ')" >&2
    exit 4
}
pr_field() { jq -r "$1 // empty" <<< "$PR_JSON"; }
PR_STATE="$(pr_field .state)"
MERGE_SHA="$(pr_field .mergeCommit.oid)"
SRC_BASE="$(pr_field .baseRefName)"
SRC_HEAD="$(pr_field .headRefName)"
SRC_TITLE="$(pr_field .title)"
[[ "$PR_STATE" == MERGED ]] || refuse "pull request #$SRC_PR of $GH_SLUG is ${PR_STATE:-in no state gh named}, not merged; only a merged fix is backported"
[[ "${SRC_HEAD,,}" =~ ^feature/issue-${N}(-|$) ]] \
    || refuse "pull request #$SRC_PR's branch '$SRC_HEAD' is not issue #$N's (feature/issue-${N}[-...])"
[[ "$SRC_BASE" != "$BASE" ]] || refuse "pull request #$SRC_PR was merged into $BASE itself; there is nothing to carry to it"
[[ "$MERGE_SHA" =~ ^[0-9a-f]{40}$ ]] || refuse "gh named no merge commit for pull request #$SRC_PR"

# --- origin's two branches, fetched now.
if ! wt_bounded_git -C "$REPO" fetch --quiet origin -- \
        "+refs/heads/$SRC_BASE:refs/remotes/origin/$SRC_BASE" \
        "+refs/heads/$BASE:refs/remotes/origin/$BASE" 2>"$TMP/fetch.err"; then
    echo "ERROR: backport.sh: could not fetch $SRC_BASE and $BASE from origin in $REPO: $(head -c 400 "$TMP/fetch.err" | tr '\n' ' ')" >&2
    exit 4
fi
git -C "$REPO" cat-file -e "$MERGE_SHA^{commit}" 2>/dev/null \
    || refuse "the merge commit ${MERGE_SHA:0:12} of #$SRC_PR is not in origin/$SRC_BASE as fetched"
read -r -a _PARENTS <<< "$(git -C "$REPO" rev-list --parents -n1 "$MERGE_SHA")"
[[ "${#_PARENTS[@]}" -eq 3 ]] \
    || refuse "pull request #$SRC_PR was not merged by --merge (its merge commit ${MERGE_SHA:0:12} has $(( ${#_PARENTS[@]} - 1 )) parent(s)); only a two-parent merge is backported, a squash or rebase merge goes through the normal review"
if git -C "$REPO" merge-base --is-ancestor "$MERGE_SHA" "origin/$BASE" 2>/dev/null \
    || git -C "$REPO" merge-base --is-ancestor "$MERGE_SHA^2" "origin/$BASE" 2>/dev/null; then
    refuse "pull request #$SRC_PR is already in origin/$BASE; there is nothing to carry"
fi
BASE_SHA="$(git -C "$REPO" rev-parse "origin/$BASE")"

# The source commits: the merged branch's own commits, oldest first. Each
# is listed with its `git patch-id --stable` of the change outside the
# records folder (the evidence a later patch-id gate would check).
# A merge commit inside the merged branch (a merge of another branch into
# it) can carry a change of its own, a conflict resolution, that no pick of
# the non-merge commits reproduces: such a source is refused, never picked
# in part.
mapfile -t SRC_MERGES < <(git -C "$REPO" rev-list --merges "$MERGE_SHA^1..$MERGE_SHA^2")
if [[ "${#SRC_MERGES[@]}" -gt 0 ]]; then
    refuse "pull request #$SRC_PR's branch holds merge commit(s) of its own (${SRC_MERGES[*]:0:3}); a change made in a merge commit (a conflict resolution) is not carried by picking the other commits, so it is not backported here; it goes through the normal review instead"
fi
# The merge commit itself can carry a change of its own too (a merge made
# locally, its conflicts resolved or code added in it): the picks replay
# only its second parent's commits. Its tree is compared with the tree git
# merges the two parents to, outside the issue's records folder (a
# resolution there is dropped from every pick anyway); a difference is
# refused.
# (merge-tree exits 1 when the parents conflict; its first line is the
# tree all the same, conflict markers included, and those differ.)
_MT_TREE="$(git -C "$REPO" merge-tree --write-tree "$MERGE_SHA^1" "$MERGE_SHA^2" 2>"$TMP/mt.err" | head -n1)"
if [[ ! "$_MT_TREE" =~ ^[0-9a-f]{40,64}$ ]]; then
    refuse "git could not merge the parents of ${MERGE_SHA:0:12} to check it (git merge-tree --write-tree, git 2.38 or later: $(head -c 300 "$TMP/mt.err" | tr '\n' ' ')); nothing was made"
fi
if ! git -C "$REPO" diff --quiet "$_MT_TREE" "$MERGE_SHA" -- . ":(exclude)$REC_DIR"; then
    refuse "pull request #$SRC_PR's merge commit ${MERGE_SHA:0:12} changed code itself (a conflict resolution or a change made in the merge: its tree differs from the merge of its two parents outside $REC_DIR); picking the branch's commits would leave that change out, so it is not backported here; it goes through the normal review instead"
fi
mapfile -t SOURCE < <(git -C "$REPO" rev-list --reverse --no-merges "$MERGE_SHA^1..$MERGE_SHA^2")
[[ "${#SOURCE[@]}" -gt 0 ]] || refuse "pull request #$SRC_PR has no commits of its own to pick"

# rec_only <sha>: the commit changes only the issue's records folder.
# touches_rec <sha>: it changes something in it.
# Paths are read NUL-delimited (-z): git quotes an unusual name (a quote,
# a newline, a byte outside ASCII) in its line output, and a quoted name
# would not match the folder's prefix.
_changed() { git -C "$REPO" diff-tree -z --no-commit-id --name-only -r "$1"; }
rec_only() {
    local f any=false
    while IFS= read -r -d '' f; do
        [[ -z "$f" ]] && continue
        any=true
        [[ "$f" == "$REC_DIR/"* ]] || return 1
    done < <(_changed "$1")
    [[ "$any" == true ]]
}
touches_rec() {
    local f
    while IFS= read -r -d '' f; do
        [[ "$f" == "$REC_DIR/"* ]] && return 0
    done < <(_changed "$1")
    return 1
}
_n_code=0
for c in "${SOURCE[@]}"; do
    rec_only "$c" || _n_code=$((_n_code + 1))
done
[[ "$_n_code" -gt 0 ]] || refuse "pull request #$SRC_PR changes only issue #$N's records; there is no code to carry"

# --- A second backport of the same source to the same base (git only).
if git -C "$REPO" cat-file -e "origin/$BASE:$BP_DIR/progress.md" 2>/dev/null; then
    git -C "$REPO" show "origin/$BASE:$BP_DIR/progress.md" > "$TMP/base-progress.md"
    if "$PYTHON" "$SCRIPT_DIR/progress_read.py" "$TMP/base-progress.md" --type Backport \
        | jq -e --arg pr "$SRC_PR" '[.entries[] | (.fields["Source-PR"] // "") | gsub("[^0-9]"; "") | select(. == $pr)] | length > 0' >/dev/null 2>&1; then
        refuse "pull request #$SRC_PR was backported to $BASE already: origin/$BASE holds $BP_DIR/progress.md with a ## Backport for #$SRC_PR"
    fi
fi

# --- Is the backport branch there already?
BRANCH_LOCAL=false
git -C "$REPO" show-ref --verify --quiet "refs/heads/$BP_BRANCH" && BRANCH_LOCAL=true
_ls_rc=0
wt_bounded_git -C "$REPO" ls-remote --exit-code --heads origin "refs/heads/$BP_BRANCH" >/dev/null 2>&1 || _ls_rc=$?
case "$_ls_rc" in
    0) refuse "origin already has the backport branch $BP_BRANCH: the backport of #$SRC_PR to $BASE was pushed; resume it with /run-issue $N --backport $BASE" ;;
    2) ;;
    *) echo "ERROR: backport.sh: cannot tell whether origin has $BP_BRANCH (git ls-remote exited $_ls_rc); nothing was written" >&2; exit 4 ;;
esac

# The timeline as JSON, and the newest `## Backport` in it.
timeline_json() {
    local pf="$1"
    if [[ -f "$pf" ]]; then
        "$PYTHON" "$SCRIPT_DIR/progress_read.py" "$pf"
    else
        echo '{"entries": []}'
    fi
}

# resumable: sets FAILED_JSON (the newest failed ## Backport for this
# Source-PR) when the local backport worktree may be resumed, else sets
# WHY_NOT and returns 1.
FAILED_JSON="" WHY_NOT=""
resumable() {
    if [[ -z "$CHECKOUT" ]]; then
        WHY_NOT="no backport worktree of issue $ISSUE_REF for $BASE is open here"
        return 1
    fi
    # Untracked files count too (ignored ones do not): a restart's reset
    # would overwrite one that origin/<base> tracks, and its commit of the
    # backport folder would take in one left there.
    # A status git cannot give fails closed: an unread worktree is never
    # taken for a clean one (a restart would reset it).
    local st
    if ! st="$(git -C "$CHECKOUT" status --porcelain 2>&1)"; then
        WHY_NOT="git status failed in its worktree $CHECKOUT ($(head -c 300 <<< "$st" | tr '\n' ' ')), so it cannot be told clean"
        return 1
    fi
    if [[ -n "$st" ]] \
        || git -C "$CHECKOUT" rev-parse -q --verify CHERRY_PICK_HEAD >/dev/null 2>&1; then
        WHY_NOT="its worktree $CHECKOUT has uncommitted changes, untracked files or a cherry-pick in progress (commit or remove them, finish a pick with git cherry-pick --continue, or abort it)"
        return 1
    fi
    local pf json
    pf="$(records_file "$N" progress "$CHECKOUT")" || { WHY_NOT="the records lookup refused $CHECKOUT"; return 1; }
    json="$(timeline_json "$pf")" || { WHY_NOT="its timeline $pf could not be parsed"; return 1; }
    FAILED_JSON="$(jq -c --arg pr "$SRC_PR" '
        .entries as $e
        | ([range(0; $e | length) | select($e[.].base_type == "Backport")] | last) as $i
        | if $i == null then empty
          elif ([$e[($i + 1):][] | select(.base_type != "Checkpoint")] | length) > 0 then empty
          elif (($e[$i].status // "") | ascii_downcase) != "failed" then empty
          elif (($e[$i].fields["Source-PR"] // "") | gsub("[^0-9]"; "")) != $pr then empty
          else $e[$i] end' <<< "$json")"
    if [[ -z "$FAILED_JSON" ]]; then
        WHY_NOT="its newest ## Backport entry is not a failed one for #$SRC_PR with only ## Checkpoint entries after it"
        return 1
    fi
}

# undo_and_fail <message>: a step failed after this run changed the
# repository. A fresh run removes the worktree and the branch it made; a
# resume puts the branch back at START_HEAD, where this run found it (the
# hand work there included: the worktree was clean). Says plainly what is
# left when the cleanup itself fails. Exit 1: nothing was written.
START_HEAD=""
undo_and_fail() {
    echo "ERROR: backport.sh: $*" >&2
    if [[ "$MODE" == fresh ]]; then
        if [[ -n "$WT_TOP" && -d "$WT_TOP" ]]; then
            "$SCRIPT_DIR/worktree_remove.sh" "${WT_ARGS[@]}" --backport "$BASE" --force >/dev/null 2>&1 || true
        fi
        git -C "$REPO" branch -D "$BP_BRANCH" >/dev/null 2>&1 || true
        if [[ -n "$WT_TOP" && -d "$WT_TOP" ]] || git -C "$REPO" show-ref --verify --quiet "refs/heads/$BP_BRANCH"; then
            echo "  Left behind: the backport worktree ${WT_TOP:-(none)} and/or the branch $BP_BRANCH in $REPO could not be removed. Remove them ($SCRIPT_DIR/worktree_remove.sh ${WT_ARGS[*]} --backport $BASE --force, then git -C $REPO branch -D $BP_BRANCH) and run backport.sh again." >&2
        else
            echo "  The backport worktree and the branch $BP_BRANCH this run made were removed; nothing was written or pushed. Run backport.sh again once the cause is fixed." >&2
        fi
    else
        git -C "$CHECKOUT" cherry-pick --quit >/dev/null 2>&1 || true
        if git -C "$CHECKOUT" reset -q --hard "$START_HEAD" 2>/dev/null; then
            echo "  $BP_BRANCH in $CHECKOUT is back at ${START_HEAD:0:12}, where this run found it; nothing was written or pushed. Run backport.sh again once the cause is fixed." >&2
        else
            echo "  Left behind: $BP_BRANCH in $CHECKOUT could not be put back at ${START_HEAD:0:12} (where this run found it); this run's commits are on it, and no entry names them. Put it back by hand (git -C $CHECKOUT reset --hard ${START_HEAD:0:12}) before running backport.sh again." >&2
        fi
    fi
    exit 1
}

MODE=fresh
if [[ "$BRANCH_LOCAL" == true ]]; then
    if resumable; then
        MODE=resume
        START_HEAD="$(git -C "$CHECKOUT" rev-parse HEAD)"
    else
        refuse "the backport branch $BP_BRANCH exists in $REPO, and $WHY_NOT. To start over: $SCRIPT_DIR/worktree_remove.sh ${WT_ARGS[*]} --backport $BASE, then git -C $REPO branch -D $BP_BRANCH"
    fi
elif [[ -n "$WT_TOP" ]]; then
    refuse "a backport worktree $WT_TOP exists without the branch $BP_BRANCH; remove it ($SCRIPT_DIR/worktree_remove.sh ${WT_ARGS[*]} --backport $BASE) and run this again"
fi

# --- The picks ---------------------------------------------------------
PICKED=()        # backport commits this run made, in order
SKIPPED=()       # source commits skipped: records-only, or empty here
CONFLICT=""      # the source commit that conflicted (or whose pick git refused)
FAIL_WHY=""      # set when git refused a pick rather than conflicting
NOT_PICKED=()    # the source commits after it

# _drop_records: put every path of the issue's records folder the pick
# changed (staged or unmerged), outside the backport folder, back as HEAD
# has it.
_drop_records() {
    local p
    while IFS= read -r -d '' p; do
        [[ -z "$p" ]] && continue
        [[ "$p" == "$REC_DIR/"* ]] || continue
        [[ "$p" == "$BP_DIR/"* ]] && continue
        if git -C "$CHECKOUT" cat-file -e "HEAD:$p" 2>/dev/null; then
            git -C "$CHECKOUT" checkout -q HEAD -- "$p"
        else
            git -C "$CHECKOUT" update-index --force-remove -- "$p"
            rm -f -- "$CHECKOUT/$p"
        fi
    done < <({ git -C "$CHECKOUT" diff -z --cached --name-only; git -C "$CHECKOUT" diff -z --name-only --diff-filter=U; } | sort -zu)
}
_unmerged() { git -C "$CHECKOUT" diff --name-only --diff-filter=U | grep -q .; }
_abort_pick() {
    git -C "$CHECKOUT" cherry-pick --abort >/dev/null 2>&1 || {
        git -C "$CHECKOUT" reset -q --hard HEAD
        git -C "$CHECKOUT" cherry-pick --quit >/dev/null 2>&1 || true
    }
}

# pick_all <sha>...: picks each in order. Returns 0 when all are in, 1 at a
# conflict (CONFLICT and NOT_PICKED set).
pick_all() {
    local -a list=("$@")
    local i c msg rc
    for i in "${!list[@]}"; do
        c="${list[$i]}"
        if rec_only "$c"; then
            SKIPPED+=("${c:0:12} (records only)")
            continue
        fi
        if touches_rec "$c"; then
            rc=0
            git -C "$CHECKOUT" cherry-pick -x --no-commit "$c" >"$TMP/pick.out" 2>&1 || rc=$?
            # A nonzero exit is a conflict only when git left unmerged
            # paths; with none, git refused the pick (an untracked file in
            # the way, an index.lock) and applied nothing, which is never
            # "empty here".
            if [[ "$rc" -ne 0 ]] && ! _unmerged; then
                FAIL_WHY="git cherry-pick ${c:0:12} failed: $(head -c 400 "$TMP/pick.out" | tr '\n' ' ')"
                echo "ERROR: backport.sh: $FAIL_WHY" >&2
                _abort_pick
                CONFLICT="$c"; NOT_PICKED=("${list[@]:$((i + 1))}")
                return 1
            fi
            _drop_records
            if _unmerged; then
                _abort_pick
                CONFLICT="$c"; NOT_PICKED=("${list[@]:$((i + 1))}")
                return 1
            fi
            if git -C "$CHECKOUT" diff --cached --quiet; then
                git -C "$CHECKOUT" cherry-pick --quit >/dev/null 2>&1 || true
                SKIPPED+=("${c:0:12} (empty here)")
                continue
            fi
            msg="$TMP/msg"
            { git -C "$REPO" log -1 --format=%B "$c" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'
              printf '\n(cherry picked from commit %s)\n' "$c"; } > "$msg"
            if ! git -C "$CHECKOUT" commit -q --cleanup=verbatim -F "$msg" \
                    --author="$(git -C "$REPO" log -1 --format='%an <%ae>' "$c")" \
                    --date="$(git -C "$REPO" log -1 --format=%aD "$c")"; then
                FAIL_WHY="committing the pick of ${c:0:12} failed"
                echo "ERROR: backport.sh: $FAIL_WHY (above)" >&2
                _abort_pick
                CONFLICT="$c"; NOT_PICKED=("${list[@]:$((i + 1))}")
                return 1
            fi
            git -C "$CHECKOUT" cherry-pick --quit >/dev/null 2>&1 || true
        else
            rc=0
            git -C "$CHECKOUT" cherry-pick -x "$c" >"$TMP/pick.out" 2>&1 || rc=$?
            if [[ "$rc" -ne 0 ]]; then
                if _unmerged; then
                    _abort_pick
                    CONFLICT="$c"; NOT_PICKED=("${list[@]:$((i + 1))}")
                    return 1
                fi
                if git -C "$CHECKOUT" diff --cached --quiet && git -C "$CHECKOUT" rev-parse -q --verify CHERRY_PICK_HEAD >/dev/null 2>&1; then
                    git -C "$CHECKOUT" cherry-pick --skip >/dev/null 2>&1 || _abort_pick
                    SKIPPED+=("${c:0:12} (empty here)")
                    continue
                fi
                FAIL_WHY="git cherry-pick ${c:0:12} failed: $(head -c 400 "$TMP/pick.out" | tr '\n' ' ')"
                echo "ERROR: backport.sh: $FAIL_WHY" >&2
                _abort_pick
                CONFLICT="$c"; NOT_PICKED=("${list[@]:$((i + 1))}")
                return 1
            fi
        fi
        PICKED+=("$(git -C "$CHECKOUT" rev-parse HEAD)")
    done
    return 0
}

# picked_from <commit>: the source commit its last `(cherry picked from
# commit <sha>)` line names, or nothing.
picked_from() {
    git -C "$CHECKOUT" log -1 --format=%B "$1" \
        | sed -n 's/^(cherry picked from commit \([0-9a-f]\{7,40\}\))$/\1/p' | tail -n1
}
# full_of <sha prefix> <list...>: the member of <list> it names, or nothing.
full_of() {
    local want="$1" x
    shift
    for x in "$@"; do
        [[ -n "$want" && "$x" == "$want"* ]] && { echo "$x"; return 0; }
    done
    return 1
}
# The branch's non-records commits since <from> (oldest first). A merge
# commit is always listed: rec_only reads no change from it (diff-tree
# prints none for a merge), yet a merge can carry a resolution of its own.
code_commits_since() {
    local c
    while IFS= read -r c; do
        [[ -z "$c" ]] && continue
        if [[ -z "$(git -C "$CHECKOUT" rev-list --no-walk --merges "$c")" ]]; then
            rec_only "$c" && continue
        fi
        echo "$c"
    done < <(git -C "$CHECKOUT" rev-list --reverse "$1..HEAD")
}
# The records of a hand pick, outside the backport folder, on the branch.
stray_records() {
    local p
    while IFS= read -r -d '' p; do
        [[ "$p" == "$BP_DIR/"* ]] || printf '%s\0' "$p"
    done < <(git -C "$CHECKOUT" diff -z --name-only "$BUILT_ON" HEAD -- "$REC_DIR")
}

HAND=()          # hand-resolved commits of the backport (on the branch)
READ_FROM=""
# The origin/<base> commit the branch is built on: today's for a fresh
# start or a restart, the failed entry's **Base** when a takeover finishes
# on it (origin/<base> may have moved since; the branch has not).
BUILT_ON="$BASE_SHA"

if [[ "$MODE" == fresh ]]; then
    CR_ARGS=("${WT_ARGS[@]}")
    [[ -n "$LAYER" ]] && CR_ARGS+=(--layer "$LAYER" --package-repos "$PACKAGE_REPOS")
    WT_TOP="$(cd "$CALLER_DIR" && "$SCRIPT_DIR/worktree_create.sh" "${CR_ARGS[@]}" --backport "$BASE" --print-path-only)" \
        || refuse "worktree_create.sh --backport $BASE refused (above)"
    CHECKOUT="$(issue_checkout_of "$WT_TOP" "$N")" \
        || undo_and_fail "the new backport worktree $WT_TOP has no single checkout of issue $ISSUE_REF (above)"
    # The source timeline: the one the source pull request merged, at its
    # merge commit (git only). Where the repository keeps no records of its
    # own (a project whose records are in its home repository), the
    # records_ref_file.sh answer, read from the new worktree, an origin/*
    # copy only: a local answer there is a backport folder, not the source.
    if git -C "$REPO" cat-file -e "$MERGE_SHA:$REC_DIR/progress.md" 2>/dev/null; then
        READ_FROM="origin/$SRC_BASE at $MERGE_SHA"
    fi
    rrf_rc=0
    [[ -n "$READ_FROM" ]] || {
    mkdir -p "$TMP/ref"
    rrf_out="$(cd "$CHECKOUT" && "$SCRIPT_DIR/records_ref_file.sh" "$N" progress --into "$TMP/ref" 2>"$TMP/rrf.err")" || rrf_rc=$?
    if [[ "$rrf_rc" -ne 0 ]] || [[ "$rrf_out" != origin/* ]]; then
        cat "$TMP/rrf.err" >&2
        "$SCRIPT_DIR/worktree_remove.sh" "${WT_ARGS[@]}" --backport "$BASE" --force >/dev/null 2>&1 \
            || echo "WARNING: the new backport worktree $WT_TOP could not be removed; remove it with worktree_remove.sh --backport $BASE" >&2
        git -C "$REPO" branch -D "$BP_BRANCH" >/dev/null 2>&1 || true
        if [[ "$rrf_rc" -eq 4 ]]; then
            echo "ERROR: backport.sh: origin or GitHub could not be asked for issue #$N's timeline (records_ref_file.sh exit 4); the new worktree was removed, nothing written" >&2
            exit 4
        fi
        refuse "issue #$N's merged timeline could not be read from origin (records_ref_file.sh exit $rrf_rc${rrf_out:+, answered ${rrf_out%%$'\t'*}}); the new worktree was removed"
    fi
    READ_FROM="$(sed -n 's/.* ref=\([^ ]*\) commit=\([0-9a-f]*\).*/\1 at \2/p' "$TMP/ref/.agent/records-ref")"
    }
    TO_PICK=("${SOURCE[@]}")
else
    # Resume after a failed backport.
    ff() { jq -r --arg k "$1" '.fields[$k] // ""' <<< "$FAILED_JSON"; }
    FAIL_CONFLICT="$(ff Conflict | grep -o '[0-9a-f]\{40\}' | head -n1)"
    mapfile -t FAIL_REST < <(ff Not-Picked | grep -o '[0-9a-f]\{40\}')
    FAIL_BASE="$(ff Base | grep -o '[0-9a-f]\{40\}' | head -n1)"
    FAIL_AT="$(jq -r '.correlation.sha // ""' <<< "$FAILED_JSON")"
    mapfile -t HAND_PREV < <(ff Hand-Resolved | grep -o '[0-9a-f]\{40\}')
    READ_FROM="$(ff Read-from)"
    [[ -n "$FAIL_CONFLICT" && -n "$FAIL_BASE" && -n "$FAIL_AT" ]] \
        || refuse "the failed ## Backport entry in $CHECKOUT lacks its **Conflict**, **Base** or **Branch** commit; it was not written by backport.sh"
    git -C "$CHECKOUT" cat-file -e "$FAIL_AT^{commit}" 2>/dev/null \
        || refuse "the failed entry's **Branch** commit ${FAIL_AT:0:12} is not in $CHECKOUT"
    # The commits after the failed entry are read from its **Branch**
    # commit, so that commit must still be on the branch: a branch
    # rewritten by hand (a rebase, an amend before it, a reset) holds work
    # the check below would not see, and a restart would reset it away.
    git -C "$CHECKOUT" merge-base --is-ancestor "$FAIL_AT" HEAD 2>/dev/null \
        || refuse "the failed entry's **Branch** commit ${FAIL_AT:0:12} is no longer on $BP_BRANCH (the branch was rewritten by hand); its commits since then cannot be accounted for, so it is not reset or built on; nothing was written. Stop: $SCRIPT_DIR/worktree_remove.sh ${WT_ARGS[*]} --backport $BASE, then git -C $REPO branch -D $BP_BRANCH"
    PENDING=("$FAIL_CONFLICT" ${FAIL_REST[@]+"${FAIL_REST[@]}"})
    # **Conflict** and **Not-Picked** must be exactly what is left of the
    # source commits (read from git above): the source's commits from the
    # conflicting one on, less those the branch up to the failed entry
    # already picks by hand (a `(cherry picked from commit <sha>)` line in
    # FAIL_BASE..FAIL_AT). A hand-edited entry that drops, adds or reorders
    # a pick is refused before anything is reset or picked.
    _k=-1
    for i in "${!SOURCE[@]}"; do
        [[ "${SOURCE[$i]}" == "$FAIL_CONFLICT" ]] && { _k=$i; break; }
    done
    [[ "$_k" -ge 0 ]] \
        || refuse "the failed entry's **Conflict** ${FAIL_CONFLICT:0:12} is not one of #$SRC_PR's commits; the entry was not written by backport.sh for this source (hand-edited?); nothing was written"
    _DONE=()
    while IFS= read -r c; do
        [[ -z "$c" ]] && continue
        src="$(picked_from "$c")"
        [[ -n "$src" ]] && _DONE+=("$src")
    done < <(git -C "$CHECKOUT" rev-list "$FAIL_BASE..$FAIL_AT" 2>/dev/null)
    _EXPECT=()
    for c in "${SOURCE[@]:$_k}"; do
        _done=false
        for d in ${_DONE[@]+"${_DONE[@]}"}; do
            [[ "$c" != "$FAIL_CONFLICT" && "$c" == "$d"* ]] && { _done=true; break; }
        done
        [[ "$_done" == true ]] || _EXPECT+=("$c")
    done
    [[ "${PENDING[*]}" == "${_EXPECT[*]}" ]] \
        || refuse "the failed entry's **Conflict** and **Not-Picked** (${#PENDING[@]} commit(s)) are not the source commits still to pick (${#_EXPECT[@]}: ${_EXPECT[*]}); the entry was edited by hand or not written for this source, so nothing is reset or picked; nothing was written"
    # Code commits after the failed entry, each accounted for when its
    # cherry-picked-from line names a listed commit.
    HAND_NEW=() NAMED=() UNACCOUNTED=()
    while IFS= read -r c; do
        [[ -z "$c" ]] && continue
        src="$(picked_from "$c")"
        if [[ -n "$(git -C "$CHECKOUT" rev-list --no-walk --merges "$c")" ]]; then
            UNACCOUNTED+=("$c (a merge commit)")
        elif full="$(full_of "$src" "${PENDING[@]}")"; then
            HAND_NEW+=("$c"); NAMED+=("$full")
        else
            UNACCOUNTED+=("$c")
        fi
    done < <(code_commits_since "$FAIL_AT")
    TAKEOVER="in $CHECKOUT: git cherry-pick -x ${FAIL_CONFLICT}, resolve the conflict, unstage any $REC_DIR/ path outside $BP_DIR/ the pick brought in (git restore --staged --worktree, or git rm --cached for a new one), git cherry-pick --continue, then run backport.sh again"
    STOP="$SCRIPT_DIR/worktree_remove.sh ${WT_ARGS[*]} --backport $BASE, then git -C $REPO branch -D $BP_BRANCH"
    if [[ "${#UNACCOUNTED[@]}" -gt 0 ]]; then
        refuse "the backport branch holds a commit after the failed entry it cannot account for (a merge commit, or one that names none of the commits still to pick in a '(cherry picked from commit <sha>)' line): ${UNACCOUNTED[*]:0:3}. It is not reset or built on; nothing was written. Amend it to name the commit it picks (git cherry-pick --continue keeps the line; a merge is undone and its change picked or committed by hand), or stop: $STOP"
    fi
    if [[ "${#HAND_NEW[@]}" -gt 0 ]]; then
        full_of "$FAIL_CONFLICT" "${NAMED[@]}" >/dev/null \
            || refuse "the commits after the failed entry pick ${NAMED[*]} by hand but not the conflicting ${FAIL_CONFLICT:0:12}; pick it the same way ($TAKEOVER), or stop: $STOP"
        # (a) finish: the commits still listed, in order, without those
        # picked by hand.
        TO_PICK=()
        for c in "${PENDING[@]}"; do
            full_of "$c" "${NAMED[@]}" >/dev/null || TO_PICK+=("$c")
        done
        HAND=(${HAND_PREV[@]+"${HAND_PREV[@]}"} "${HAND_NEW[@]}")
        BUILT_ON="$FAIL_BASE"
        git -C "$CHECKOUT" merge-base --is-ancestor "$BUILT_ON" HEAD 2>/dev/null \
            || refuse "the failed entry's **Base** ${FAIL_BASE:0:12} is not on $BP_BRANCH; the branch was not built on it, so the picks cannot be told from the base; nothing was written. Stop: $STOP"
    elif [[ "$BASE_SHA" != "$FAIL_BASE" ]]; then
        # (b) the base moved: start over in place, keeping the timeline.
        if [[ "${#HAND_PREV[@]}" -gt 0 ]]; then
            refuse "origin/$BASE moved past ${FAIL_BASE:0:12}, but the branch holds hand-resolved commits (${HAND_PREV[*]}) a restart would discard; nothing was written. Take over on this base ($TAKEOVER), or stop: $STOP"
        fi
        # The backport folder is carried across whole, so origin/<base>
        # must not have changed it since the failed entry's base (another
        # backport of this issue merged meanwhile): its entries would be
        # overwritten.
        if [[ "$(git -C "$CHECKOUT" rev-parse -q --verify "$FAIL_BASE:$BP_DIR" 2>/dev/null)" \
                != "$(git -C "$CHECKOUT" rev-parse -q --verify "origin/$BASE:$BP_DIR" 2>/dev/null)" ]]; then
            refuse "origin/$BASE moved past ${FAIL_BASE:0:12} and changed $BP_DIR on the way, so a restart would overwrite its entries; nothing was written. Stop ($STOP) and run backport.sh again for a fresh start"
        fi
        { mkdir -p "$TMP/keep" && cp -a "$CHECKOUT/$BP_DIR/." "$TMP/keep/"; } \
            || refuse "could not copy $BP_DIR aside in $CHECKOUT before the restart (above); nothing was changed"
        git -C "$CHECKOUT" reset -q --hard "origin/$BASE" \
            || undo_and_fail "could not reset $BP_BRANCH to origin/$BASE for the restart in $CHECKOUT (above)"
        { mkdir -p "$CHECKOUT/$BP_DIR" && cp -a "$TMP/keep/." "$CHECKOUT/$BP_DIR/"; } \
            || undo_and_fail "could not carry $BP_DIR across the restart in $CHECKOUT (above)"
        records_path --write "$CHECKOUT/$BP_DIR/progress.md" "$CHECKOUT" >/dev/null \
            || undo_and_fail "the records gate refused $CHECKOUT/$BP_DIR/progress.md after the restart (above)"
        git -C "$CHECKOUT" add -- "$BP_DIR"
        git -C "$CHECKOUT" commit -q -m "progress: carry the backport timeline for #$N across a restart on origin/$BASE" -- "$BP_DIR" \
            || undo_and_fail "could not commit the backport timeline after the restart in $CHECKOUT (above)"
        TO_PICK=("${SOURCE[@]}")
        echo "origin/$BASE moved from ${FAIL_BASE:0:12} to ${BASE_SHA:0:12}: starting the picks over (the failed entry is kept)" >&2
    else
        # (c) the same picks on the same base would conflict again.
        refuse "the same picks on the same base (origin/$BASE at ${BASE_SHA:0:12}) conflict again at ${FAIL_CONFLICT:0:12}; nothing was written. Take over ($TAKEOVER) or stop ($STOP)"
    fi
fi

PICK_RC=0
if [[ "${#TO_PICK[@]}" -gt 0 ]]; then
    pick_all "${TO_PICK[@]}" || PICK_RC=$?
fi

# Records a hand pick brought onto the branch go again, in one commit.
if [[ "$PICK_RC" -eq 0 && "${#HAND[@]}" -gt 0 ]]; then
    mapfile -d '' -t STRAY < <(stray_records)
    if [[ "${#STRAY[@]}" -gt 0 ]]; then
        for p in "${STRAY[@]}"; do
            if git -C "$CHECKOUT" cat-file -e "$BUILT_ON:$p" 2>/dev/null; then
                git -C "$CHECKOUT" checkout -q "$BUILT_ON" -- "$p"
            else
                git -C "$CHECKOUT" rm -q --cached -- "$p"
                rm -f -- "$CHECKOUT/$p"
            fi
        done
        git -C "$CHECKOUT" commit -q -m "backport: drop issue #$N's source records a hand pick brought in" -- "${STRAY[@]}" \
            || undo_and_fail "could not commit the removal of the source records ${STRAY[*]} in $CHECKOUT (above)"
    fi
fi

# --- The entry ------------------------------------------------------------
join_sp() { local IFS=' '; echo "$*"; }
SRC_LIST=()
for c in "${SOURCE[@]}"; do
    rec_only "$c" && continue
    pid="$(git -C "$REPO" show "$c" -- . ":(exclude)$REC_DIR" | git patch-id --stable | cut -d' ' -f1)"
    SRC_LIST+=("$c (patch-id ${pid:-none})")
done
HEAD_SHA="$(git -C "$CHECKOUT" rev-parse HEAD)"
mapfile -t ALL_PICKS < <(code_commits_since "$BUILT_ON")
WHEN="$(date '+%Y-%m-%d %H:%M %:z')"
TITLE="$(gh issue view "$N" -R "$GH_SLUG" --json title --jq .title 2>/dev/null)" || TITLE=""
[[ -n "$TITLE" ]] || TITLE="Issue #$N"

if [[ "$PICK_RC" -eq 0 ]]; then
    STATUS=complete
else
    STATUS=failed
fi
{
    echo "## Backport"
    echo "**Status**: $STATUS"
    echo "**When**: $WHEN"
    echo "**By**: ${AGENT_NAME} (${AGENT_MODEL:-unknown model})"
    echo "**Branch**: $BP_BRANCH at $HEAD_SHA"
    echo "**Source-PR**: #$SRC_PR"
    _src_joined="$(printf '%s, ' "${SRC_LIST[@]}")"
    echo "**Source-Commits**: ${_src_joined%, }"
    echo "**Backport-Commits**: $(join_sp ${ALL_PICKS[@]+"${ALL_PICKS[@]}"})"
    echo "**Base**: origin/$BASE at $BUILT_ON"
    echo "**Read-from**: $READ_FROM"
    [[ "${#HAND[@]}" -gt 0 ]] && echo "**Hand-Resolved**: $(join_sp "${HAND[@]}")"
    if [[ "$STATUS" == failed ]]; then
        echo "**Conflict**: $CONFLICT"
        echo "**Not-Picked**: $(join_sp ${NOT_PICKED[@]+"${NOT_PICKED[@]}"})"
    fi
    echo
    if [[ "$STATUS" == complete ]]; then
        echo "Pull request #$SRC_PR (merged into $SRC_BASE as ${MERGE_SHA:0:12}) carried to $BASE: ${#ALL_PICKS[@]} commit(s) on $BP_BRANCH, the issue's source records dropped from each pick."
        [[ "${#SKIPPED[@]}" -gt 0 ]] && echo "Skipped: $(join_sp "${SKIPPED[@]}")."
        if [[ "${#HAND[@]}" -gt 0 ]]; then
            echo "A pick was resolved by hand: review-code reviews the backport before the merge question."
        else
            echo "Every pick applied cleanly: CI on the pull request is its check."
        fi
    else
        if [[ -n "$FAIL_WHY" ]]; then
            echo "Git refused the pick of $CONFLICT on origin/$BASE at ${BUILT_ON:0:12} ($FAIL_WHY); the picks before it are committed, nothing is pushed."
        else
            echo "The pick of $CONFLICT conflicts with origin/$BASE at ${BUILT_ON:0:12}; the picks before it are committed, nothing is pushed."
        fi
        echo "Retry reruns backport.sh (it starts over if origin/$BASE has moved); takeover resolves the pick by hand in $CHECKOUT (git cherry-pick -x $CONFLICT, resolve, unstage any $REC_DIR/ path outside $BP_DIR/, git cherry-pick --continue), then reruns backport.sh."
    fi
} > "$TMP/entry.md"

if ! "$SCRIPT_DIR/progress_append.sh" -C "$CHECKOUT" "$N" --title "$TITLE" < "$TMP/entry.md"; then
    undo_and_fail "the ## Backport entry could not be written in $CHECKOUT (above)"
fi

if [[ "$STATUS" == failed ]]; then
    echo "Backport of #$SRC_PR to $BASE stopped at a conflict: ${CONFLICT:0:12} (entry written in $CHECKOUT; nothing pushed)." >&2
    exit 3
fi

echo "Backport of #$SRC_PR to $BASE is complete in $CHECKOUT (${#ALL_PICKS[@]} commit(s))."
[[ "$NO_PUSH" == true ]] && exit 0

if ! git -C "$CHECKOUT" push -q -u origin "$BP_BRANCH"; then
    echo "ERROR: backport.sh: pushing $BP_BRANCH failed (above). Push it by hand (git -C $CHECKOUT push -u origin $BP_BRANCH) and open its pull request into $BASE with gh_create_pr.sh." >&2
    exit 5
fi
{
    echo "Part of #$N"
    echo
    echo "Backport of #$SRC_PR (merged into \`$SRC_BASE\` as \`${MERGE_SHA:0:12}\`) to \`$BASE\`."
    echo
    echo "## Decision summary"
    echo
    echo "- Source: #$SRC_PR, merged with a merge commit; its reviewed timeline is at ${READ_FROM:-origin/$SRC_BASE}."
    echo "- Picks (\`git cherry-pick -x\`, the issue's source records dropped): $(join_sp ${ALL_PICKS[@]+"${ALL_PICKS[@]}"})"
    [[ "${#SKIPPED[@]}" -gt 0 ]] && echo "- Skipped: $(join_sp "${SKIPPED[@]}")"
    if [[ "${#HAND[@]}" -gt 0 ]]; then
        echo "- Resolved by hand: $(join_sp "${HAND[@]}"); review-code reviews this pull request before the merge question."
    else
        echo "- Check: CI on this pull request (every pick applied cleanly)."
    fi
    echo "- Records: \`$BP_DIR/progress.md\`."
} > "$TMP/body.md"
if ! (cd "$CHECKOUT" && "$SCRIPT_DIR/gh_create_pr.sh" -R "$GH_SLUG" --base "$BASE" --head "$BP_BRANCH" \
        --title "Backport #$SRC_PR to $BASE: $SRC_TITLE" --body-file "$TMP/body.md"); then
    echo "ERROR: backport.sh: opening the pull request failed (above); $BP_BRANCH is pushed. Open it by hand into $BASE with gh_create_pr.sh." >&2
    exit 5
fi
