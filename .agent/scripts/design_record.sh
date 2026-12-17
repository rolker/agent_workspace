#!/usr/bin/env bash
# .agent/scripts/design_record.sh
# Summary: Find a design discussion's record from git alone: which copy of its branch to read, and whether it is in flight, ended or not started (issue 370)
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
#                 the local <b> when origin has no such branch.
#   --doc <path>  a document of the level, from the repository's top;
#                 repeatable. Used only for the behind list. Default: the
#                 record folder's parent folder.
#   --no-fetch    skip `git fetch --prune origin`.
#
# What it does: fetches origin (with --prune, so a branch deleted on origin
# leaves no stale origin/feature/issue-<N>); on a failed fetch it goes on
# with the local refs and prints fetch=failed. It then looks at the local
# feature/issue-<N>, origin/feature/issue-<N> and the base. A branch copy
# whose tip is in the base (merged, or no commits of its own yet) is not
# read as current. Of the copies left, it reads the one that is ahead; when
# they have diverged it says so and stops (exit 3). With no copy left it
# reads the base.
#
# Output, one key=value per line:
#   top=<the repository's top folder>
#   fetch=ok|failed|skipped|no-origin
#   base=<the base ref read, e.g. origin/main>
#   branch_local=<sha>|missing|in-base
#   branch_origin=<sha>|missing|in-base
#   ref=<the ref read>   (absent when diverged)
#   state=<path>  state_exists=yes|no
#   reasons=<path>  reasons_exists=yes|no
#   status=in-flight   the state file is on the ref read
#   status=ended       the state file was there and was removed (its last
#                      change on the ref is a deletion); ended_by=<sha>
#   status=none        the state file was never on the ref
#   status=diverged    the local and origin copies have diverged
#   uncommitted=<git status code> <path>   one per uncommitted change to the
#                      record folder, only when the checkout is on
#                      feature/issue-<N>; uncommitted=not-checked when it is
#                      on another branch
#   behind=<short sha> <subject>   for in-flight read from the branch: each
#                      commit after the state file's last one that changes
#                      a --doc or the record folder (base commits left out)
#
# Exit codes:
#   0  answered (any status but diverged)
#   1  usage
#   2  refused: no git repository, or no base known or found
#   3  diverged: the two copies of the branch have diverged; both named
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
BASE=""
FETCH=1
DOCS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --issue) [[ $# -ge 2 ]] || usage "--issue needs a number"; N="$2"; shift 2 ;;
        --dir) [[ $# -ge 2 ]] || usage "--dir needs a path"; DIR="$2"; shift 2 ;;
        -C) [[ $# -ge 2 ]] || usage "-C needs a folder"; CDIR="$2"; shift 2 ;;
        --base) [[ $# -ge 2 && -n "$2" ]] || usage "--base needs a branch"; BASE="$2"; shift 2 ;;
        --doc) [[ $# -ge 2 && -n "$2" ]] || usage "--doc needs a path"; DOCS+=("$2"); shift 2 ;;
        --no-fetch) FETCH=0; shift ;;
        -h|--help) usage ;;
        *) usage "unknown argument $1" ;;
    esac
done
[[ "$N" =~ ^[0-9]+$ ]] || usage "a numeric --issue is required (got '$N')"
[[ -n "$DIR" ]] || usage "--dir is required"
DIR="${DIR%/}"
case "/$DIR/" in
    //*|*/../*|*/./*) usage "--dir must be a path from the repository's top, with no '.' or '..' parts (got '$DIR')" ;;
esac
for d in "${DOCS[@]+"${DOCS[@]}"}"; do
    case "/$d/" in //*|*/../*) usage "--doc must be a path from the repository's top (got '$d')" ;; esac
done

TOP="$(git -C "${CDIR:-.}" rev-parse --show-toplevel 2>/dev/null)" \
    || refuse "'${CDIR:-$PWD}' is not in a git repository"
g() { git -C "$TOP" "$@"; }
has_ref() { g rev-parse -q --verify "$1^{commit}" >/dev/null 2>&1; }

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

if [[ -z "$BASE" ]]; then
    head_ref="$(g symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)"
    [[ -n "$head_ref" ]] || refuse "no --base given and origin/HEAD is not set; pass --base <branch>"
    BASE="${head_ref#origin/}"
fi
if has_ref "refs/remotes/origin/$BASE"; then
    BASE_REF="origin/$BASE"
elif has_ref "refs/heads/$BASE"; then
    BASE_REF="$BASE"
else
    refuse "the base '$BASE' is neither origin/$BASE nor a local branch"
fi
echo "base=$BASE_REF"

BR="feature/issue-$N"
# copy <full ref> -> prints the sha, "missing" or "in-base"
copy() {
    has_ref "$1" || { echo missing; return; }
    local sha; sha="$(g rev-parse "$1^{commit}")"
    if g merge-base --is-ancestor "$sha" "$BASE_REF"; then echo in-base; else echo "$sha"; fi
}
L="$(copy "refs/heads/$BR")"
R="$(copy "refs/remotes/origin/$BR")"
echo "branch_local=$L"
echo "branch_origin=$R"

live() { [[ "$1" != missing && "$1" != in-base ]]; }
REF=""
FROM_BRANCH=1
if live "$L" && live "$R"; then
    if [[ "$L" == "$R" ]] || g merge-base --is-ancestor "$R" "$L"; then
        REF="$BR"
    elif g merge-base --is-ancestor "$L" "$R"; then
        REF="origin/$BR"
    else
        echo "status=diverged"
        echo "design_record: $BR ($L) and origin/$BR ($R) have diverged; ask which to read" >&2
        exit 3
    fi
elif live "$L"; then
    REF="$BR"
elif live "$R"; then
    REF="origin/$BR"
else
    REF="$BASE_REF"
    FROM_BRANCH=0
fi
echo "ref=$REF"

STATE="$DIR/state-$N.md"
REASONS="$DIR/reasons.md"
exists() { g cat-file -e "$REF:$1" 2>/dev/null && echo yes || echo no; }
STATE_EXISTS="$(exists "$STATE")"
echo "state=$STATE"
echo "state_exists=$STATE_EXISTS"
echo "reasons=$REASONS"
echo "reasons_exists=$(exists "$REASONS")"

if [[ "$STATE_EXISTS" == yes ]]; then
    STATUS=in-flight
else
    # --full-history: a merge whose first parent never had the file would
    # otherwise hide the side branch that added and removed it.
    ended_by="$(g log -1 --full-history --diff-filter=D --format=%H "$REF" -- "$STATE")"
    if [[ -n "$ended_by" ]]; then STATUS=ended; else STATUS=none; fi
fi
echo "status=$STATUS"
[[ "$STATUS" == ended ]] && echo "ended_by=$ended_by"

current="$(g symbolic-ref -q --short HEAD 2>/dev/null)"
if [[ "$current" == "$BR" ]]; then
    while IFS= read -r line; do
        [[ -n "$line" ]] && echo "uncommitted=$line"
    done < <(g status --porcelain --untracked-files=all -- ":(top)$DIR")
else
    echo "uncommitted=not-checked"
fi

if [[ "$STATUS" == in-flight && "$FROM_BRANCH" -eq 1 ]]; then
    s="$(g log -1 --format=%H "$REF" -- "$STATE")"
    if [[ "${#DOCS[@]}" -eq 0 ]]; then
        parent="$(dirname "$DIR")"
        DOCS=("$parent")
    fi
    specs=()
    for d in "${DOCS[@]}"; do specs+=(":(top)$d"); done
    specs+=(":(top)$DIR" ":(top,exclude)$STATE")
    g log --format='behind=%h %s' --no-merges "$s..$REF" "^$BASE_REF" -- "${specs[@]}"
fi
exit 0
