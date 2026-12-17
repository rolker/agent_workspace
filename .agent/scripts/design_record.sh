#!/usr/bin/env bash
# .agent/scripts/design_record.sh
# Summary: Find a design discussion's record from git alone: which copy of its branch to read, and whether it is in flight, ended, moved or not started (issue 370)
#
# Usage:
#   design_record.sh --issue <N> --dir <record folder> [-C <dir>]
#                    [--base <branch>] [--doc <path>]... [--no-fetch]
#
# The design-discussion skill keeps a discussion's record in tracked files:
# <record folder>/reasons.md (one per level) and <record folder>/state-<N>.md
# (one per discussion, N its anchor issue), written on the branch
# feature/issue-<N>. On resuming, the skill runs this script and acts on its
# answer (its Step 1). No gh call is made.
#
#   --issue <N>   the anchor issue's number.
#   --dir <path>  the record folder, a path from the repository's top
#                 (e.g. docs/design_record). The skill knows the level, and
#                 so the folder, before it asks; nothing is searched for.
#   -C <dir>      any folder of the repository to read; default the current
#                 directory's. The answer is the same from any subfolder.
#   --base <b>    the merge target: the branch the drafts' pull request
#                 targets. Default: origin's default branch (origin/HEAD);
#                 with neither, the script refuses. origin/<b> is read, or
#                 the local <b> when origin has no such branch; origin/<b>
#                 given as <b> is read as <b>.
#   --doc <path>  a document of the level, from the repository's top;
#                 repeatable. Used only for the behind list. Default: the
#                 record folder's parent folder (the whole repository for a
#                 folder at the top).
#   --no-fetch    skip `git fetch --prune origin`.
#
# What it does: fetches origin; on a failed fetch it goes on with the local
# refs and prints fetch=failed. It then looks at the local feature/issue-<N>,
# origin/feature/issue-<N> and the base. A branch copy whose tip is in the
# base (merged, or no commits of its own yet) is not read as current. Of the
# copies left, it reads the one that is ahead; when they have diverged it
# says so and stops (exit 3). With no copy left it reads the base.
#
# Output, one key=value per line:
#   top=<the repository's top folder>
#   fetch=ok|failed|skipped|no-origin
#   shallow=yes        only in a shallow clone: its history may hide the
#                      commit that ended a discussion, so none may be ended
#   base=<the base ref read, e.g. origin/main>
#   branch_local=<sha>|missing|in-base
#   branch_origin=<sha>|missing|in-base
#   ref=<the ref read>   (absent when diverged)
#   local=behind       ref is origin's copy and a local branch exists: bring
#                      it up to date before writing on it
#   state=<path>  state_exists=yes|no
#   reasons=<path>  reasons_exists=yes|no
#   status=in-flight   the state file is on the ref read
#   status=ended       the state file was removed; ended_by=<sha>
#   status=moved       the commit that removed it added a state-<N>.md in
#                      another folder; one moved_to=<folder> per such file
#   status=none        the state file was never on the ref
#   status=diverged    the local and origin copies have diverged
#   worktree=<path>|none   the worktree feature/issue-<N> is checked out in
#   uncommitted=<git status code> <path>   one per uncommitted change to the
#                      record folder in that worktree
#   behind=<short sha> <subject>   for in-flight read from the branch: each
#                      commit after the state file's last one that changes
#                      a --doc or the record folder (base commits and merge
#                      commits left out: a merge of the base would list the
#                      base's changes; an edit made while resolving a merge
#                      is missed)
#
# Exit codes:
#   0  answered (any status but diverged)
#   1  usage
#   2  refused: no git repository, no base known or found, or a git command
#      failed (its message above)
#   3  diverged: the two copies of the branch have diverged; both named
#
# Limits:
#   - It assumes branches are merged with merge commits. After a squash or
#     rebase merge, a local branch left behind is not in the base and is read
#     as live; delete that local branch, then run it again.
#   - `git fetch --prune origin` removes every stale remote-tracking ref of
#     the repository, not only this branch's.
#   - A shallow clone (shallow=yes) may read an ended discussion as none.
#
# Tested by .agent/scripts/tests/test_design_record.sh.

set -uo pipefail

usage() {
    echo "usage: design_record.sh --issue <N> --dir <record folder> [-C <dir>] [--base <branch>] [--doc <path>]... [--no-fetch]" >&2
    [[ -n "${1:-}" ]] && echo "  $1" >&2
    exit 1
}
refuse() { echo "design_record: $1" >&2; exit 2; }

N=""
DIR=""
CDIR=""
CSET=0
BASE=""
FETCH=1
DOCS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --issue) [[ $# -ge 2 ]] || usage "--issue needs a number"; N="$2"; shift 2 ;;
        --dir) [[ $# -ge 2 ]] || usage "--dir needs a path"; DIR="$2"; shift 2 ;;
        -C) [[ $# -ge 2 && -n "$2" ]] || usage "-C needs a folder"; CDIR="$2"; CSET=1; shift 2 ;;
        --base) [[ $# -ge 2 && -n "$2" ]] || usage "--base needs a branch"; BASE="$2"; shift 2 ;;
        --doc) [[ $# -ge 2 && -n "$2" ]] || usage "--doc needs a path"; DOCS+=("$2"); shift 2 ;;
        --no-fetch) FETCH=0; shift ;;
        -h|--help) usage ;;
        *) usage "unknown argument $1" ;;
    esac
done
[[ "$N" =~ ^[0-9]+$ ]] || usage "a numeric --issue is required (got '$N')"
[[ -n "$DIR" ]] || usage "--dir is required"

# relpath <option> <path>: prints the path from the repository's top with
# repeated and trailing slashes dropped, or stops with a usage error.
relpath() {
    local p="$2"
    [[ "$p" != *$'\n'* ]] || usage "$1 must not hold a line break"
    [[ "$p" != /* ]] || usage "$1 must be a path from the repository's top, not absolute (got '$p')"
    while [[ "$p" == *//* ]]; do p="${p//\/\//\/}"; done
    p="${p%/}"
    case "/$p/" in
        //|*/../*|*/./*) usage "$1 must be a path from the repository's top, with no '.' or '..' parts (got '$2')" ;;
    esac
    printf '%s' "$p"
}
DIR="$(relpath --dir "$DIR")" || exit 1
for i in "${!DOCS[@]}"; do DOCS[i]="$(relpath --doc "${DOCS[i]}")" || exit 1; done

[[ "$CSET" -eq 1 ]] || CDIR=.
TOP="$(git -C "$CDIR" rev-parse --show-toplevel 2>/dev/null)" \
    || refuse "'$CDIR' is not in a git repository"
# Settings that could change the output are fixed here.
g() { git -c log.showSignature=false -c core.quotePath=false --no-optional-locks -C "$TOP" "$@"; }
has_ref() { g rev-parse -q --verify "$1^{commit}" >/dev/null 2>&1; }
# ancestor <a> <b>: 0 when a is in b, 1 when not; a git failure stops the script
ancestor() {
    g merge-base --is-ancestor "$1" "$2"
    local rc=$?
    [[ $rc -le 1 ]] || refuse "git merge-base failed (above)"
    return $rc
}
lit() { printf ':(top,literal)%s' "$1"; }

echo "top=$TOP"

if [[ "$FETCH" -eq 0 ]]; then
    echo "fetch=skipped"
elif ! g remote get-url origin >/dev/null 2>&1; then
    echo "fetch=no-origin"
elif GIT_TERMINAL_PROMPT=0 g fetch --prune --quiet origin >/dev/null 2>&1; then
    echo "fetch=ok"
else
    echo "fetch=failed"
    echo "design_record: origin could not be checked; read the local refs" >&2
fi
[[ "$(g rev-parse --is-shallow-repository 2>/dev/null)" == true ]] && echo "shallow=yes"

if [[ -z "$BASE" ]]; then
    head_ref="$(g symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null)"
    [[ -n "$head_ref" ]] || refuse "no --base given and origin/HEAD is not set; pass --base <branch>"
    BASE="${head_ref#refs/remotes/origin/}"
fi
if [[ "$BASE" == origin/* ]] && ! has_ref "refs/heads/$BASE"; then
    BASE="${BASE#origin/}"
fi
if has_ref "refs/remotes/origin/$BASE"; then
    BASE_FULL="refs/remotes/origin/$BASE"; BASE_REF="origin/$BASE"
elif has_ref "refs/heads/$BASE"; then
    BASE_FULL="refs/heads/$BASE"; BASE_REF="$BASE"
else
    refuse "the base '$BASE' is neither origin/$BASE nor a local branch; pass --base <branch>, the branch's name without origin/"
fi
echo "base=$BASE_REF"

BR="feature/issue-$N"
LOCAL_FULL="refs/heads/$BR"
ORIGIN_FULL="refs/remotes/origin/$BR"
# copy <full ref>: sets C to the sha, "missing" or "in-base"
copy() {
    has_ref "$1" || { C=missing; return; }
    C="$(g rev-parse --verify "$1^{commit}")" || refuse "git rev-parse failed (above)"
    if ancestor "$C" "$BASE_FULL"; then C=in-base; fi
}
copy "$LOCAL_FULL"; L="$C"
copy "$ORIGIN_FULL"; R="$C"
echo "branch_local=$L"
echo "branch_origin=$R"

live() { [[ "$1" != missing && "$1" != in-base ]]; }
FROM_BRANCH=1
if live "$L" && live "$R"; then
    if [[ "$L" == "$R" ]] || ancestor "$R" "$L"; then
        REF_FULL="$LOCAL_FULL"
    elif ancestor "$L" "$R"; then
        REF_FULL="$ORIGIN_FULL"
    else
        echo "status=diverged"
        echo "design_record: $BR ($L) and origin/$BR ($R) have diverged; ask which to read" >&2
        exit 3
    fi
elif live "$L"; then
    REF_FULL="$LOCAL_FULL"
elif live "$R"; then
    REF_FULL="$ORIGIN_FULL"
else
    REF_FULL="$BASE_FULL"
    FROM_BRANCH=0
fi
case "$REF_FULL" in
    "$LOCAL_FULL") echo "ref=$BR" ;;
    "$ORIGIN_FULL") echo "ref=origin/$BR" ;;
    *) echo "ref=$BASE_REF" ;;
esac
[[ "$REF_FULL" == "$ORIGIN_FULL" && "$L" != missing ]] && echo "local=behind"

STATE="$DIR/state-$N.md"
REASONS="$DIR/reasons.md"
# exists <rev> <path>: yes or no; a git failure stops the script
exists() {
    local out
    out="$(g ls-tree --full-tree "$1" -- "$2")" || refuse "git ls-tree failed (above)"
    [[ -n "$out" ]] && echo yes || echo no
}
STATE_EXISTS="$(exists "$REF_FULL" "$STATE")" || exit 2
REASONS_EXISTS="$(exists "$REF_FULL" "$REASONS")" || exit 2
echo "state=$STATE"
echo "state_exists=$STATE_EXISTS"
echo "reasons=$REASONS"
echo "reasons_exists=$REASONS_EXISTS"

MOVED=()
if [[ "$STATE_EXISTS" == yes ]]; then
    STATUS=in-flight
else
    # -m and --full-history: a deletion made in a merge commit, or on a side
    # branch whose merge's first parent never had the file, is still found.
    ended_by="$(g log -1 -m --full-history --no-renames --diff-filter=D \
        --format=%H "$REF_FULL" -- "$(lit "$STATE")")" || refuse "git log failed (above)"
    ended_by="${ended_by%%$'\n'*}"
    if [[ -z "$ended_by" ]]; then
        STATUS=none
    else
        STATUS=ended
        # A move: the removing commit added a state-<N>.md elsewhere, compared
        # with each parent that had the file.
        parents="$(g rev-parse "$ended_by^@")" || refuse "git rev-parse failed (above)"
        for p in $parents; do
            had="$(exists "$p" "$STATE")" || exit 2
            [[ "$had" == yes ]] || continue
            added_list="$(g diff-tree -r --no-renames --name-only --diff-filter=A "$p" "$ended_by")" \
                || refuse "git diff-tree failed (above)"
            while IFS= read -r added; do
                [[ "$added" == */"state-$N.md" ]] || continue
                [[ "$added" == "$STATE" ]] && continue
                d="$(dirname "$added")"
                [[ " ${MOVED[*]+${MOVED[*]}} " == *" $d "* ]] || MOVED+=("$d")
            done <<< "$added_list"
        done
        [[ "${#MOVED[@]}" -gt 0 ]] && STATUS=moved
    fi
fi
echo "status=$STATUS"
[[ "$STATUS" == ended ]] && echo "ended_by=$ended_by"
for d in "${MOVED[@]+"${MOVED[@]}"}"; do echo "moved_to=$d"; done

# The worktree the branch is checked out in, read from any checkout of the
# repository, and the record's uncommitted changes there.
WT=""
wl="$(g worktree list --porcelain)" || refuse "git worktree list failed (above)"
while IFS= read -r line; do
    case "$line" in
        "worktree "*) cur="${line#worktree }" ;;
        "branch $LOCAL_FULL") WT="$cur" ;;
    esac
done <<< "$wl"
echo "worktree=${WT:-none}"
if [[ -n "$WT" ]]; then
    st="$(git --no-optional-locks -C "$WT" status --porcelain --untracked-files=all -- "$(lit "$DIR")")" \
        || refuse "git status failed in $WT (above)"
    while IFS= read -r line; do
        [[ -n "$line" ]] && echo "uncommitted=$line"
    done <<< "$st"
fi

if [[ "$STATUS" == in-flight && "$FROM_BRANCH" -eq 1 ]]; then
    s="$(g log -1 --format=%H "$REF_FULL" -- "$(lit "$STATE")")" || refuse "git log failed (above)"
    if [[ "${#DOCS[@]}" -eq 0 ]]; then
        parent="$(dirname "$DIR")"
        [[ "$parent" == . ]] && parent=""
        DOCS=("$parent")
    fi
    specs=()
    for d in "${DOCS[@]}"; do specs+=("$(lit "$d")"); done
    specs+=("$(lit "$DIR")" ":(top,literal,exclude)$STATE")
    out="$(g log --format='behind=%h %s' --no-merges "$s..$REF_FULL" "^$BASE_FULL" -- "${specs[@]}")" \
        || refuse "git log failed (above)"
    [[ -n "$out" ]] && echo "$out"
fi
exit 0
