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
#   --dir <path>  the record folder (e.g. docs/design_record): a path from the
#                 repository's top, or an absolute path inside the repository,
#                 which is turned into one from the top (symbolic links
#                 resolved). An absolute path outside it is refused. The skill
#                 knows the level, and so the folder, before it asks; nothing
#                 is searched for.
#   -C <dir>      any folder of the repository to read; default the current
#                 directory's. The answer is the same from any subfolder.
#   --base <b>    the merge target, a branch name (a revision such as x~1 is
#                 refused): the branch the drafts' pull request targets.
#                 Default: origin's default branch (origin/HEAD); with
#                 neither, the script refuses. origin/<b> is read, or the
#                 local <b> when origin has no such branch. `--base origin/<b>`
#                 is taken as `--base <b>` unless a local branch is named
#                 origin/<b>.
#   --doc <path>  a document of the level, given as --dir is; repeatable. Used
#                 only for the behind list. Default: the record folder's
#                 parent folder (the whole repository for a folder at the top).
#   --no-fetch    skip `git fetch --prune origin`.
#
# What it does: fetches origin; on a failed fetch it goes on with the local
# refs and prints fetch=failed. It then looks at the local feature/issue-<N>,
# origin/feature/issue-<N> and the base. A branch copy whose tip is in the
# base (merged, or no commits of its own yet) is not read. A copy left is
# read only when it holds origin's copy's tip (when origin has one, merged or
# not) and every base commit that changed the state file; otherwise the
# answer is diverged (exit 3). Of two copies left, it reads the one that
# holds the other. With no copy left it reads the base.
#
# Output, one key=value per line, printed only once the script can answer:
# on exit 1 or 2 nothing is printed to stdout; exit 3 is an answer and
# prints up to status=diverged, then worktree= and uncommitted=.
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
#   status=ended       the state file was removed; ended_by=<sha>, the
#                      newest commit on the ref's first-parent line that
#                      removed it; with none there, the newest in its whole
#                      history (a merge counts only when its first parent
#                      had the file)
#   status=moved       the commit that removed it added a state-<N>.md in
#                      another folder, against its first parent; one
#                      moved_to=<folder> per folder
#   status=none        the state file was never on the ref
#   status=diverged    the copies differ (see What it does); the two are
#                      named on stderr (for a base change the copy lacks,
#                      the copy and that base commit)
#   worktree=<path>|none   the worktree feature/issue-<N> is checked out in
#                      (a worktree whose folder is gone counts as none)
#   uncommitted=<git status code> <path>   one per uncommitted change to the
#                      record folder in that worktree
#   behind=<short sha> <subject>   for in-flight read from the branch: each
#                      commit after the state file's last one that changes
#                      a --doc or the record folder (base commits and merge
#                      commits left out: a merge of the base would list the
#                      base's changes; an edit made while resolving a merge
#                      is missed)
#   branch_commits=<count>   for none read from the branch: its commits that
#                      change a --doc or the record folder (left out as for
#                      behind=)
#
# Exit codes:
#   0  answered (any status but diverged)
#   1  usage, a path outside the repository included
#   2  refused: no git repository, no base known or found, a broken ref, or
#      a git command failed (its message on stderr)
#   3  diverged
#
# Limits (none of these comes from the skill's own flow):
#   - A change to the state file made while resolving a merge on the base
#     is not seen by the diverged check.
#   - It assumes branches are merged with merge commits. After a squash or
#     rebase merge, a copy of the branch left behind, local or kept on
#     origin by the host, is not in the base and is read as live; delete
#     it, then run it again.
#   - A move of the record folder is found only when one commit removes the
#     state file and adds a state-<N>.md elsewhere. A move made in two
#     commits (added, later removed) and a move to the repository's top read
#     as ended. An ending merged together with another level's state-<N>.md
#     for the same issue (both in one merge commit) reads as moved to it.
#   - `git fetch --prune origin` removes every stale remote-tracking ref of
#     the repository, not only this branch's.
#   - A shallow clone (shallow=yes) may read an ended discussion as none.
#   - An ending made while resolving a merge of the branch into a base that
#     never had the file reads none (merges through merge_pr.sh edit nothing).
#   - A clone made with --single-branch fetches only its own branch, so
#     origin's copy of feature/issue-<N> is not fetched and reads missing.
#   - A folder or document name with a line break is refused.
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
if [[ -n "$BASE" ]]; then
    git check-ref-format "refs/heads/$BASE" \
        || usage "--base must be a branch name, not a revision (got '$BASE')"
fi

[[ "$CSET" -eq 1 ]] || CDIR=.
TOP="$(git -C "$CDIR" rev-parse --show-toplevel 2>/dev/null)" \
    || refuse "'$CDIR' is not in a git repository"
TOP_P="$(cd "$TOP" && pwd -P)" || refuse "cannot enter $TOP"

# relpath <option> <path>: prints the path from the repository's top with
# repeated and trailing slashes dropped, or stops with a usage error. An
# absolute path is resolved through its longest existing folder (symbolic
# links followed) and must lie inside the top.
relpath() {
    local p="$2" dir rest="" phys
    [[ "$p" != *$'\n'* ]] || usage "$1 must not hold a line break"
    while [[ "$p" == *//* ]]; do p="${p//\/\//\/}"; done
    [[ "$p" == / ]] || p="${p%/}"
    if [[ "$p" == /* ]]; then
        dir="$p"
        while [[ ! -d "$dir" ]]; do
            rest="/${dir##*/}$rest"
            dir="${dir%/*}"
            [[ -n "$dir" ]] || dir=/
        done
        phys="$(cd "$dir" && pwd -P)" || usage "$1: cannot enter '$dir'"
        phys="${phys%/}$rest"
        if [[ "$phys" == "$TOP_P" ]]; then
            p=""
        elif [[ "$phys" == "$TOP_P"/* ]]; then
            p="${phys#"$TOP_P"/}"
        else
            usage "$1 '$2' is outside the repository ($TOP)"
        fi
    fi
    case "/$p/" in
        //|*/../*|*/./*) usage "$1 must be a folder inside the repository, below its top, with no '.' or '..' parts (got '$2')" ;;
    esac
    printf '%s' "$p"
}
DIR="$(relpath --dir "$DIR")" || exit 1
for i in "${!DOCS[@]}"; do DOCS[i]="$(relpath --doc "${DOCS[i]}")" || exit 1; done

# Settings that could change the output are fixed here.
g() { git -c log.showSignature=false -c core.quotePath=false --no-optional-locks -C "$TOP" "$@"; }
# has_ref <full ref name>: 0 when it exists, 1 when not; a broken ref stops
# the script (for-each-ref warns on stderr and lists nothing for one).
has_ref() {
    local out err l
    err="$(g for-each-ref --format='%(refname)' "$1" 2>&1 >/dev/null)" \
        || refuse "git for-each-ref failed: $err"
    out="$(g for-each-ref --format='%(refname)' "$1" 2>/dev/null)" \
        || refuse "git for-each-ref failed"
    if grep -qxF -- "$1" <<< "$out"; then return 0; fi
    # a warning about a ref below this one (e.g. $1/x) is not about this ref
    while IFS= read -r l; do [[ -z "$l" || "$l" == *" $1/"* ]] || refuse "the ref $1 is broken: $err"; done <<< "$err"
    return 1
}
# ancestor <a> <b>: 0 when a is in b, 1 when not; a git failure stops the script
ancestor() {
    g merge-base --is-ancestor "$1" "$2"
    local rc=$?
    [[ $rc -le 1 ]] || refuse "git merge-base failed (above)"
    return $rc
}
lit() { printf ':(top,literal)%s' "$1"; }

# Output is kept until the script can answer, then printed in one go.
OUTL=()
say() { OUTL+=("$1"); }
flush() { [[ "${#OUTL[@]}" -eq 0 ]] || printf '%s\n' "${OUTL[@]}"; }

say "top=$TOP"

if [[ "$FETCH" -eq 0 ]]; then
    say "fetch=skipped"
elif ! g remote get-url origin >/dev/null 2>&1; then
    say "fetch=no-origin"
elif GIT_TERMINAL_PROMPT=0 g fetch --prune --quiet origin >/dev/null 2>&1; then
    say "fetch=ok"
else
    say "fetch=failed"
    echo "design_record: origin could not be checked; read the local refs" >&2
fi
[[ "$(g rev-parse --is-shallow-repository 2>/dev/null)" == true ]] && say "shallow=yes"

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
g rev-parse -q --verify "$BASE_FULL^{commit}" >/dev/null || refuse "the base $BASE_FULL does not name a commit"
say "base=$BASE_REF"

STATE="$DIR/state-$N.md"
REASONS="$DIR/reasons.md"
BR="feature/issue-$N"
LOCAL_FULL="refs/heads/$BR"
ORIGIN_FULL="refs/remotes/origin/$BR"
# copy <full ref>: sets C to "missing", "in-base" or the sha, and S to the
# sha ("" when missing)
copy() {
    S=""
    has_ref "$1" || { C=missing; return; }
    S="$(g rev-parse -q --verify "$1^{commit}")" || refuse "the ref $1 does not name a commit"
    C="$S"
    if ancestor "$S" "$BASE_FULL"; then C=in-base; fi
}
copy "$LOCAL_FULL"; L="$C"; LS="$S"
copy "$ORIGIN_FULL"; R="$C"; RS="$S"
say "branch_local=$L"
say "branch_origin=$R"

# Which copy is current. A copy whose tip is in the base is not read. A copy
# left is read only when it holds
#  (a) origin's copy's tip, live or already in the base: a local copy that
#      went on without origin's merged commits is diverged from them, and
#  (b) every base commit, merges left out, that changed the state file:
#      origin's copy may have been merged and pruned (so origin has no copy
#      now) with an ending or a newer state the copy left lacks. A merge
#      commit of the base only carries changes made in its parents, and the
#      merge of a part delivered earlier is not in the branch that goes on.
# Of two live copies, the one that holds the other is read.
# lacks_base_state <ref>: 0 when the base has such a commit the ref lacks;
# sets LACKED to it
lacks_base_state() {
    LACKED="$(g rev-list -1 --no-merges --full-history "$BASE_FULL" "^$1" -- "$(lit "$STATE")")" \
        || refuse "git rev-list failed (above)"
    [[ -n "$LACKED" ]]
}
# report_worktree: the worktree the branch is checked out in, read from any
# checkout of the repository, and the record's uncommitted changes there. A
# worktree whose folder is gone (git lists it as prunable) is no worktree.
report_worktree() {
    local wl cur="" curbr="" prn=0 line st skip=0 WT=""
    wl="$(g worktree list --porcelain)" || refuse "git worktree list failed (above)"
    pick() { [[ -n "$cur" && "$curbr" == "$LOCAL_FULL" && "$prn" -eq 0 && -d "$cur" ]] && WT="$cur"; return 0; }
    while IFS= read -r line; do
        case "$line" in
            "worktree "*) pick; cur="${line#worktree }"; curbr=""; prn=0 ;;
            "branch "*) curbr="${line#branch }" ;;
            prunable|"prunable "*) prn=1 ;;
        esac
    done <<< "$wl"
    pick
    say "worktree=${WT:-none}"
    [[ -n "$WT" ]] || return 0
    st="$(git -c core.quotePath=false --no-optional-locks -C "$WT" status --porcelain -z \
        --untracked-files=all -- "$(lit "$DIR")" | tr '\0' '\n')" \
        || refuse "git status failed in $WT (above)"
    while IFS= read -r line; do
        if [[ "$skip" -eq 1 ]]; then skip=0; continue; fi   # a rename's old path
        [[ -n "$line" ]] || continue
        say "uncommitted=$line"
        [[ "$line" == [RC]* ]] && skip=1
    done <<< "$st"
}
diverged() {
    say "status=diverged"
    report_worktree
    flush
    echo "design_record: $1; ask which to read" >&2
    exit 3
}
live() { [[ "$1" != missing && "$1" != in-base ]]; }
FROM_BRANCH=1
if live "$L" && live "$R"; then
    if [[ "$L" == "$R" ]] || ancestor "$R" "$L"; then
        REF_FULL="$LOCAL_FULL"
    elif ancestor "$L" "$R"; then
        REF_FULL="$ORIGIN_FULL"
    else
        diverged "$BR ($L) and origin/$BR ($R) have diverged"
    fi
elif live "$L"; then
    if [[ "$R" == in-base ]] && ! ancestor "$RS" "$LS"; then
        diverged "$BR ($LS) does not hold origin/$BR ($RS), which is merged into $BASE_REF"
    fi
    REF_FULL="$LOCAL_FULL"
elif live "$R"; then
    REF_FULL="$ORIGIN_FULL"
else
    REF_FULL="$BASE_FULL"
    FROM_BRANCH=0
fi
if [[ "$FROM_BRANCH" -eq 1 ]] && lacks_base_state "$REF_FULL"; then
    diverged "${REF_FULL#refs/*/} ($(g rev-parse "$REF_FULL")) lacks $LACKED, a change to $STATE in $BASE_REF (the branch was merged from another copy)"
fi
case "$REF_FULL" in
    "$LOCAL_FULL") say "ref=$BR" ;;
    "$ORIGIN_FULL") say "ref=origin/$BR" ;;
    *) say "ref=$BASE_REF" ;;
esac
[[ "$REF_FULL" == "$ORIGIN_FULL" && "$L" != missing ]] && say "local=behind"

# exists <rev> <path>: yes or no; a git failure stops the script
exists() {
    local out
    out="$(g ls-tree --full-tree "$1" -- "$2")" || refuse "git ls-tree failed (above)"
    [[ -n "$out" ]] && echo yes || echo no
}
STATE_EXISTS="$(exists "$REF_FULL" "$STATE")" || exit 2
REASONS_EXISTS="$(exists "$REF_FULL" "$REASONS")" || exit 2
say "state=$STATE"
say "state_exists=$STATE_EXISTS"
say "reasons=$REASONS"
say "reasons_exists=$REASONS_EXISTS"

MOVED=()
if [[ "$STATE_EXISTS" == yes ]]; then
    STATUS=in-flight
else
    # The ending is the newest commit on the ref's first-parent line that
    # removed the file against its first parent (a merge included): a merge
    # from a side branch, whatever that branch merged into itself, is not.
    # Only when that line has none (the file came in and went in one merge,
    # on a base that never had it) is the full history walked, children
    # before parents: there a merge counts only when its first parent had the
    # file, as a later merge of a branch forked while it existed removes it
    # only against that branch (its second parent).
    cands="$(g log --first-parent --diff-merges=first-parent --no-renames --diff-filter=D \
        --format='%H %P' "$REF_FULL" -- "$(lit "$STATE")")" || refuse "git log failed (above)"
    if [[ -z "$cands" ]]; then
        cands="$(g log -m --full-history --topo-order --no-renames --diff-filter=D \
            --format='%H %P' "$REF_FULL" -- "$(lit "$STATE")")" || refuse "git log failed (above)"
    fi
    ended_by=""
    while read -r c p1 p2; do
        [[ -n "$c" ]] || continue
        if [[ -n "$p2" ]]; then
            had="$(exists "$p1" "$STATE")" || exit 2
            [[ "$had" == yes ]] || continue
        fi
        ended_by="$c"; break
    done <<< "$cands"
    if [[ -z "$ended_by" ]]; then
        STATUS=none
    else
        STATUS=ended
        # A move: the removing commit added a state-<N>.md elsewhere, compared
        # with its first parent, which had the file.
        added_list="$(g diff-tree -z -r --no-renames --name-only --diff-filter=A "$ended_by^1" "$ended_by" | tr '\0' '\n')" \
            || refuse "git diff-tree failed (above)"
        while IFS= read -r added; do
            [[ "$added" == */"state-$N.md" ]] || continue
            [[ "$added" == "$STATE" ]] && continue
            d="$(dirname -- "$added")"
            seen=0
            for m in "${MOVED[@]+"${MOVED[@]}"}"; do [[ "$m" == "$d" ]] && seen=1; done
            [[ "$seen" -eq 1 ]] || MOVED+=("$d")
        done <<< "$added_list"
        [[ "${#MOVED[@]}" -gt 0 ]] && STATUS=moved
    fi
fi
say "status=$STATUS"
[[ "$STATUS" == ended ]] && say "ended_by=$ended_by"
for d in "${MOVED[@]+"${MOVED[@]}"}"; do say "moved_to=$d"; done

report_worktree

if [[ ( "$STATUS" == in-flight || "$STATUS" == none ) && "$FROM_BRANCH" -eq 1 ]]; then
    if [[ "${#DOCS[@]}" -eq 0 ]]; then
        parent="$(dirname -- "$DIR")"
        [[ "$parent" == . ]] && parent=""
        DOCS=("$parent")
    fi
    specs=()
    for d in "${DOCS[@]}"; do specs+=("$(lit "$d")"); done
    specs+=("$(lit "$DIR")" ":(top,literal,exclude)$STATE")
    if [[ "$STATUS" == none ]]; then
        n="$(g rev-list --count --no-merges "$REF_FULL" "^$BASE_FULL" -- "${specs[@]}")" \
            || refuse "git rev-list failed (above)"
        say "branch_commits=$n"
        flush
        exit 0
    fi
    s="$(g log -1 --format=%H "$REF_FULL" -- "$(lit "$STATE")")" || refuse "git log failed (above)"
    out="$(g log --format='behind=%h %s' --no-merges --topo-order "$s..$REF_FULL" "^$BASE_FULL" -- "${specs[@]}")" \
        || refuse "git log failed (above)"
    if [[ -n "$out" ]]; then
        while IFS= read -r line; do say "$line"; done <<< "$out"
    fi
fi
flush
exit 0
