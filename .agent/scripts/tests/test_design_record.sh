#!/usr/bin/env bash
# Tests for .agent/scripts/design_record.sh (issue 370): where a design
# discussion's record is, read from git alone, and whether the discussion is
# in flight, ended or not started.
#
# Every case builds scratch repositories under one private temp folder: a
# local bare `origin` and one or more clones standing in for machines. Git's
# global and system config are not read. Cases:
#   only a local branch (before the first push); only origin's branch (a new
#   machine); local behind origin (and --no-fetch reading the stale copy);
#   local ahead; diverged (exit 3); no network (a fetch that fails, and
#   --no-fetch); the state file removed on purpose on the branch (ended);
#   the branch merged and deleted on origin with a stale remote-tracking ref
#   (pruned by the fetch; ended read from the base through a --no-ff merge);
#   the branch merged but still on origin; a discussion delivered in several
#   pull requests (the base holds the state file while the branch goes on);
#   a discussion reopened after it ended; a session cut off after a push and
#   before any state file (none); run from a subfolder, with -C from outside
#   any repository, and outside any repository without -C (refused); the base
#   merged into the branch (its commits are not "behind"); --doc limiting the
#   behind list; an uncommitted and an untracked state file, and a checkout
#   on another branch; a base that does not exist and no origin/HEAD
#   (refused); a repository with no origin; two levels each with a state
#   file for the same issue; usage errors. Since round 3: a record folder
#   moved (git mv, and a move with an edit), a removal followed later by an
#   unrelated state file elsewhere (ended), a removal made in a merge
#   commit; the branch checked out in a second worktree while the script
#   runs from the main checkout (its uncommitted and untracked state file
#   reported), on a branch with no commits; local=behind; --base
#   origin/<b>; a shallow clone; a branch commit to the same document is
#   behind where the base's is not; a record folder at the top; --dir with
#   a line break, repeated slashes, and an empty -C. Since round 4: two
#   machines, one merging origin's copy while the other has an unpushed
#   draft (origin's copy kept, and pruned), and the mirror (the local copy
#   merged, origin's copy ahead, with and without the local tip); absolute
#   and symbolically linked --dir and --doc, and one outside the
#   repository; a worktree whose folder was moved away; --base main~1; a
#   broken ref; a missing tree object (a failing git command); folder names
#   with spaces and a move seen from both parents of a merge. Since round 5:
#   diverged with the worktree's lines and both copies named; the local copy
#   merged with a draft only; a side branch forked before an ending (or a
#   move) and merged after it; branch_commits= on none; a broken ref below
#   the branch's name. Since round 6: a branch forked while the state file
#   existed that merges the base after the ending (and after a move then an
#   ending), and an ending back-dated by another machine's clock. Fixture
#   steps go through x(), so a broken fixture fails the suite.
#
# Run: bash .agent/scripts/tests/test_design_record.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DR="${SCRIPT_DIR}/../design_record.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

T="$(mktemp -d)" && [[ -d "$T" ]] || { echo "mktemp -d failed"; exit 1; }
T="$(cd "$T" && pwd -P)" || exit 1
# rm -r, not rm -rf: git's object files are read-only, which rm -r removes
# without asking when stdin is not a terminal.
trap 'rm -r "$T" </dev/null' EXIT

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
unset GIT_DIR GIT_WORK_TREE

OUT=""
RC=0
# run <args...>: runs the script, keeps stdout in OUT and the exit code in RC
run() { RC=0; OUT="$("$DR" "$@" 2>/dev/null)" || RC=$?; }
# err <args...>: the script's stderr only
err() { { "$DR" "$@" >/dev/null; } 2>&1; }
val() { grep -m1 "^$1=" <<< "$OUT" | cut -d= -f2-; }
lines() { grep -c "^$1=" <<< "$OUT"; }
is() {  # <label> <key> <expected>
    local got; got="$(val "$2")"
    if [[ "$got" == "$3" ]]; then pass "$1"; else fail "$1 ($2: got '$got', want '$3')"; fi
}
ok() { if "${@:2}"; then pass "$1"; else fail "$1"; fi; }
# x <command...>: a fixture step; a failure is a test failure, so a broken
# fixture cannot pass a negative assertion.
x() { "$@" || fail "fixture step failed: $*"; }

RD=docs/design_record
S=$RD/state-5.md

# world <name>: a bare origin and a clone `a` with main, docs/design.md and
# src/code.txt; sets W to the world's folder.
world() {
    W="$T/$1"
    x mkdir -p "$W"
    x git init -q --bare -b main "$W/origin.git"
    x git init -q -b main "$W/a"
    x mkdir -p "$W/a/docs" "$W/a/src"
    echo design > "$W/a/docs/design.md"
    echo code > "$W/a/src/code.txt"
    x git -C "$W/a" add -A
    x git -C "$W/a" commit -q -m init
    x git -C "$W/a" remote add origin "$W/origin.git"
    x git -C "$W/a" push -q -u origin main 2>/dev/null
    x git -C "$W/a" remote set-head origin main
}
# commit <repo> <message> <path=text>... ; an empty text removes the path
commit() {
    local repo="$1" msg="$2"; shift 2
    local kv p t
    for kv in "$@"; do
        p="${kv%%=*}"; t="${kv#*=}"
        if [[ -z "$t" ]]; then x git -C "$repo" rm -q "$p"
        else x mkdir -p "$repo/$(dirname "$p")"; echo "$t" > "$repo/$p"; x git -C "$repo" add "$p"; fi
    done
    x git -C "$repo" commit -q -m "$msg"
}
start() { x git -C "$1" checkout -q -b feature/issue-5 "${2:-main}"; }
push() { x git -C "$1" push -q "${@:2}" 2>/dev/null; }

echo "=== design_record.sh (issue 370) ==="

echo "TEST: only a local branch (before the first push)"
world local
start "$W/a"
commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
run --issue 5 --dir "$RD" -C "$W/a"
ok "exit 0" [ "$RC" = 0 ]
is "fetch ran" fetch ok
is "base is origin's main" base origin/main
is "origin's copy missing" branch_origin missing
is "reads the local branch" ref feature/issue-5
is "state file found" state_exists yes
is "reasons found" reasons_exists yes
is "in flight" status in-flight
ok "no uncommitted change" [ "$(lines uncommitted)" = 0 ]
ok "no behind lines when the state file is newest" [ "$(lines behind)" = 0 ]

echo "TEST: only origin's branch (a new machine)"
push "$W/a" -u origin feature/issue-5
x git clone -q "$W/origin.git" "$W/b"
run --issue 5 --dir "$RD" -C "$W/b"
is "local copy missing" branch_local missing
is "reads origin's copy" ref origin/feature/issue-5
is "in flight" status in-flight
is "the branch is checked out nowhere" worktree none
ok "no uncommitted line" [ "$(lines uncommitted)" = 0 ]
ok "no local copy: no local=behind" [ "$(lines local)" = 0 ]

echo "TEST: local behind origin"
x git -C "$W/b" checkout -q feature/issue-5
commit "$W/a" "draft 2" "docs/design.md=d2"
push "$W/a"
run --issue 5 --dir "$RD" -C "$W/b" --no-fetch
is "--no-fetch: the stale copies agree, local read" ref feature/issue-5
is "--no-fetch reported" fetch skipped
ok "the copies agree: no local=behind" [ "$(lines local)" = 0 ]
run --issue 5 --dir "$RD" -C "$W/b"
is "after the fetch: origin's copy is ahead and read" ref origin/feature/issue-5
is "the local branch is behind" local behind
is "b's own checkout is the branch's worktree" worktree "$W/b"
is "behind lists the draft after the state file" behind "$(git -C "$W/a" log -1 --format='%h %s')"

echo "TEST: local ahead"
commit "$W/a" "draft 3" "docs/design.md=d3"
run --issue 5 --dir "$RD" -C "$W/a"
is "local is ahead and read" ref feature/issue-5
ok "two behind lines (draft 2 and draft 3)" [ "$(lines behind)" = 2 ]

echo "TEST: diverged"
x git -C "$W/b" merge -q --ff-only origin/feature/issue-5
commit "$W/b" "other machine" "docs/design.md=b"
push "$W/a"
run --issue 5 --dir "$RD" -C "$W/b"
ok "exit 3" [ "$RC" = 3 ]
is "status diverged" status diverged
is "no ref chosen" ref ""
ok "both copies named" bash -c '[[ "$1" =~ ^[0-9a-f]{40}$ && "$2" =~ ^[0-9a-f]{40}$ ]]' _ "$(val branch_local)" "$(val branch_origin)"
is "diverged still names the worktree" worktree "$W/b"
echo changed > "$W/b/$S"
run --issue 5 --dir "$RD" -C "$W/b" --no-fetch
ok "diverged: exit 3" [ "$RC" = 3 ]
is "and the uncommitted state file there" uncommitted " M $S"

echo "TEST: no network"
x git clone -q "$W/origin.git" "$W/c"
x git -C "$W/c" remote set-url origin "$T/no-such-origin.git"
run --issue 5 --dir "$RD" -C "$W/c"
ok "a failed fetch still answers (exit 0)" [ "$RC" = 0 ]
is "fetch failed reported" fetch failed
is "reads the local refs" ref origin/feature/issue-5
is "in flight" status in-flight

echo "TEST: state removed on purpose on the branch (ended, not merged)"
world endbranch
start "$W/a"
commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
commit "$W/a" "end" "$S="
push "$W/a" -u origin feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
is "reads the branch, not the base" ref feature/issue-5
is "ended" status ended
is "ended_by is the removing commit" ended_by "$(git -C "$W/a" rev-parse HEAD)"
is "reasons still there" reasons_exists yes
ok "a removal is not a move" [ "$(lines moved_to)" = 0 ]
commit "$W/a" "unrelated later" "other/design_record/state-5.md=x"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "a state file added elsewhere later: still ended" status ended

echo "TEST: merged and deleted on origin, stale remote-tracking ref"
x git clone -q "$W/origin.git" "$W/b"   # b sees origin/feature/issue-5
x git -C "$W/a" checkout -q main
x git -C "$W/a" merge -q --no-ff -m "merge 5" feature/issue-5
push "$W/a" origin main
push "$W/a" origin --delete feature/issue-5
x git -C "$W/a" branch -q -D feature/issue-5
run --issue 5 --dir "$RD" -C "$W/b" --no-fetch
is "--no-fetch: the stale copy is not in b's stale main, so read" ref origin/feature/issue-5
run --issue 5 --dir "$RD" -C "$W/b"
is "fetch --prune drops the stale copy" branch_origin missing
ok "the stale ref is gone" bash -c '! git -C "$1" rev-parse -q --verify refs/remotes/origin/feature/issue-5 >/dev/null' _ "$W/b"
is "reads the base" ref origin/main
is "ended, read through the --no-ff merge" status ended
is "reasons on the base" reasons_exists yes

echo "TEST: reopened after it ended"
start "$W/a"
commit "$W/a" "reopen" "$S=again"
run --issue 5 --dir "$RD" -C "$W/a"
is "a new state file: in flight" status in-flight
x git -C "$W/a" checkout -q main
x git -C "$W/a" merge -q --no-ff -m "merge reopen" feature/issue-5
push "$W/a" origin main
x git -C "$W/a" branch -q -D feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
is "merged, on the base: in flight" status in-flight
is "read from the base" ref origin/main

echo "TEST: merged but still on origin; then several pull requests"
world multi
start "$W/a"
commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
push "$W/a" -u origin feature/issue-5
x git -C "$W/a" checkout -q main
x git -C "$W/a" merge -q --no-ff -m "merge part 1" feature/issue-5
push "$W/a" origin main
x git -C "$W/a" checkout -q feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
is "merged branch kept on origin is in the base" branch_origin in-base
is "local copy too" branch_local in-base
is "the base is read" ref origin/main
is "in flight from the base" status in-flight
ok "no behind list for the base" [ "$(lines behind)" = 0 ]
commit "$W/a" "part 2 draft" "docs/design.md=p2"
run --issue 5 --dir "$RD" -C "$W/a"
is "the branch goes on: read again" ref feature/issue-5
is "in flight" status in-flight
is "behind: the part 2 draft only" behind "$(git -C "$W/a" log -1 --format='%h %s')"

echo "TEST: base merged into the branch; --doc"
x git clone -q "$W/origin.git" "$W/m"
commit "$W/m" "main design change" "docs/other.md=main" "src/code.txt=main"
push "$W/m" origin main
commit "$W/a" "state again" "$S=s2"
x git -C "$W/a" fetch -q origin
x git -C "$W/a" merge -q --no-edit origin/main
run --issue 5 --dir "$RD" -C "$W/a"
ok "base commits are not behind" [ "$(lines behind)" = 0 ]
commit "$W/a" "branch other" "docs/other.md=branch"
run --issue 5 --dir "$RD" -C "$W/a"
is "the same document changed on the branch is behind" behind "$(git -C "$W/a" log -1 --format='%h %s')"
ok "and only that commit" [ "$(lines behind)" = 1 ]
commit "$W/a" "state again 2" "$S=s3"
commit "$W/a" "code only" "src/code.txt=b"
run --issue 5 --dir "$RD" -C "$W/a"
ok "a code-only commit is not behind (default: the folder's parent)" [ "$(lines behind)" = 0 ]
commit "$W/a" "draft after" "docs/design.md=after"
run --issue 5 --dir "$RD" -C "$W/a"
is "a draft after the state file is behind" behind "$(git -C "$W/a" log -1 --format='%h %s')"
run --issue 5 --dir "$RD" -C "$W/a" --doc docs/other.md
ok "--doc other.md: the design draft is not listed" [ "$(lines behind)" = 0 ]

echo "TEST: cut off after a push, before any state file"
world cutoff
start "$W/a"
commit "$W/a" "first draft" "docs/design.md=d1"
push "$W/a" -u origin feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
is "reads the branch" ref feature/issue-5
is "none, not ended" status none
is "no state file" state_exists no
is "one branch commit changes the level's documents" branch_commits 1
commit "$W/a" "code only" "src/code.txt=c2"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "a code commit is not counted" branch_commits 1
x git -C "$W/a" checkout -q -b feature/issue-6 main
run --issue 6 --dir "$RD" -C "$W/a" --no-fetch
ok "none read from the base: no branch_commits line" [ "$(lines branch_commits)" = 0 ]

echo "TEST: subfolder, -C from outside, outside without -C"
world where
start "$W/a"
commit "$W/a" "state" "$S=s1"
commit "$W/a" "draft" "docs/design.md=d"
REF_OUT="$("$DR" --issue 5 --dir "$RD" -C "$W/a" --no-fetch 2>/dev/null)"
SUB_OUT="$(cd "$W/a/src" && "$DR" --issue 5 --dir "$RD" --no-fetch 2>/dev/null)"
OUTSIDE="$(cd "$T" && "$DR" --issue 5 --dir "$RD" -C "$W/a/docs" --no-fetch 2>/dev/null)"
ok "from a subfolder: the same answer" [ "$SUB_OUT" = "$REF_OUT" ]
ok "with -C from outside any repository: the same answer" [ "$OUTSIDE" = "$REF_OUT" ]
OUT="$REF_OUT"
ok "the answer lists the draft as behind" [ "$(lines behind)" = 1 ]
RC=0; (cd "$T" && "$DR" --issue 5 --dir "$RD" --no-fetch >/dev/null 2>&1) || RC=$?
ok "outside any repository without -C: refused (2)" [ "$RC" = 2 ]

echo "TEST: uncommitted and untracked state files"
echo changed > "$W/a/$S"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "a modified state file is reported" uncommitted " M $S"
world untracked
start "$W/a"
x mkdir -p "$W/a/$RD"
echo new > "$W/a/$S"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "an untracked state file is not committed: none" status none
is "and is reported" uncommitted "?? $S"

echo "TEST: base refusals; a repository with no origin"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch --base nope
ok "a base that does not exist: refused (2)" [ "$RC" = 2 ]
x git -C "$W/a" remote set-head origin -d
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
ok "no --base and no origin/HEAD: refused (2)" [ "$RC" = 2 ]
x git init -q -b main "$T/noorigin"
commit "$T/noorigin" init "docs/design.md=x"
start "$T/noorigin"
commit "$T/noorigin" state "$S=s"
run --issue 5 --dir "$RD" -C "$T/noorigin" --base main
is "no origin: fetch=no-origin" fetch no-origin
is "the local base is read" base main
is "the local branch is read" ref feature/issue-5
is "in flight" status in-flight

echo "TEST: two levels with a state file for the same issue"
world levels
start "$W/a"
commit "$W/a" "both" "$S=top" "parts/x/design_record/state-5.md=part"
commit "$W/a" "part ends" "parts/x/design_record/state-5.md="
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "the top level is in flight" status in-flight
is "its own path" state "$S"
run --issue 5 --dir parts/x/design_record/ -C "$W/a" --no-fetch
is "the part's level ended" status ended
is "its own path (trailing slash dropped)" state parts/x/design_record/state-5.md

echo "TEST: a moved record folder"
world moved
start "$W/a"
commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
x git -C "$W/a" mv docs/design_record docs/new_record
x git -C "$W/a" commit -q -m "move the folder"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "git mv of the folder: moved, not ended" status moved
is "moved_to names the new folder" moved_to docs/new_record
ok "no ended_by on a move" [ "$(lines ended_by)" = 0 ]
run --issue 5 --dir docs/new_record -C "$W/a" --no-fetch
is "run again with that folder: in flight" status in-flight
x mkdir -p "$W/a/parts/p"
x git -C "$W/a" mv docs/new_record parts/p/design_record
echo "edited in the move" > "$W/a/parts/p/design_record/state-5.md"
x git -C "$W/a" add -A
x git -C "$W/a" commit -q -m "move and edit"
run --issue 5 --dir docs/new_record -C "$W/a" --no-fetch
is "a move with an edit: moved" status moved
is "to the new folder" moved_to parts/p/design_record

echo "TEST: a removal made in a merge commit"
world evil
start "$W/a"
commit "$W/a" "state" "$S=s1"
x git -C "$W/a" checkout -q -b side main
commit "$W/a" "side" "src/side.txt=x"
x git -C "$W/a" checkout -q feature/issue-5
x git -C "$W/a" merge -q --no-commit side 2>/dev/null
x git -C "$W/a" rm -q "$S"
x git -C "$W/a" commit -q -m "merge with the removal"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "ended" status ended
is "ended_by is the merge" ended_by "$(git -C "$W/a" rev-parse HEAD)"

echo "TEST: a side branch forked before the ending and merged after it"
world sidemerge
start "$W/a"
commit "$W/a" "state" "$S=s1"
x git -C "$W/a" branch -q other
commit "$W/a" "end" "$S="
end="$(git -C "$W/a" rev-parse HEAD)"
commit "$W/a" "another level, later" "parts/x/design_record/state-5.md=x"
x git -C "$W/a" checkout -q other
commit "$W/a" "other work" "src/other.txt=o"
x git -C "$W/a" checkout -q feature/issue-5
x git -C "$W/a" merge -q --no-ff --no-edit other
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "ended" status ended
is "ended_by is the ending, not the later merge" ended_by "$end"
ok "no false move to the later level" [ "$(lines moved_to)" = 0 ]
commit "$W/a" "reopen" "$S=again"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "reopened after that merge: in flight" status in-flight
world sidemove
start "$W/a"
commit "$W/a" "state" "$S=s1"
x git -C "$W/a" branch -q other
x git -C "$W/a" mv docs/design_record docs/new_record
x git -C "$W/a" commit -q -m "move the folder"
x git -C "$W/a" checkout -q other
commit "$W/a" "other work" "src/other.txt=o"
x git -C "$W/a" checkout -q feature/issue-5
x git -C "$W/a" merge -q --no-ff --no-edit other
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "a move, then a merge of a branch forked before it: moved" status moved
is "to the new folder" moved_to docs/new_record
ok "named once" [ "$(lines moved_to)" = 1 ]

echo "TEST: a branch forked while the state file existed merges the base after the ending"
# at <seconds>: the next commits' dates, so the order is not left to the clock
at() { export GIT_AUTHOR_DATE="@$((1700000000 + $1)) +0000"; export GIT_COMMITTER_DATE="$GIT_AUTHOR_DATE"; }
mergeto() { x git -C "$1" checkout -q "$2"; x git -C "$1" merge -q --no-ff --no-edit "$3"; }
world forkmerge
start "$W/a"
at 100; commit "$W/a" "state" "$S=s1"
at 110; mergeto "$W/a" main feature/issue-5
x git -C "$W/a" checkout -q -b X main
at 120; commit "$W/a" "x work" "src/x.txt=x"
x git -C "$W/a" checkout -q feature/issue-5
at 130; commit "$W/a" "end" "$S="
at 140; mergeto "$W/a" main feature/issue-5
end="$(git -C "$W/a" rev-parse HEAD)"
at 150; mergeto "$W/a" X main
at 160; mergeto "$W/a" main X
push "$W/a" origin main
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "the base is read" ref origin/main
is "ended" status ended
is "ended_by is the ending's merge, not the side branch's merge of the base" ended_by "$end"
world forkmove
G=docs/new_record
start "$W/a"
at 100; commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
at 110; mergeto "$W/a" main feature/issue-5
x git -C "$W/a" checkout -q -b Z main
at 120; commit "$W/a" "z work" "src/z.txt=z"
x git -C "$W/a" checkout -q feature/issue-5
x git -C "$W/a" mv "$RD" "$G"
at 130; x git -C "$W/a" commit -q -m "move the folder"
at 140; mergeto "$W/a" main feature/issue-5
x git -C "$W/a" checkout -q feature/issue-5
at 150; commit "$W/a" "end" "$G/state-5.md="
at 160; mergeto "$W/a" main feature/issue-5
end="$(git -C "$W/a" rev-parse HEAD)"
at 170; mergeto "$W/a" Z main
at 180; mergeto "$W/a" main Z
push "$W/a" origin main
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "the old folder: moved" status moved
is "to the new folder" moved_to "$G"
run --issue 5 --dir "$G" -C "$W/a" --no-fetch
is "the new folder: ended" status ended
is "by the ending's merge" ended_by "$end"
echo "TEST: an ending back-dated by another machine's clock"
world clock
start "$W/a"
at 100; commit "$W/a" "state" "$S=s1"
at 110; commit "$W/a" "end" "$S="
x git -C "$W/a" branch -q Y
at 120; commit "$W/a" "reopen" "$S=again"
at 50; commit "$W/a" "end again" "$S="
end="$(git -C "$W/a" rev-parse HEAD)"
x git -C "$W/a" checkout -q Y
at 130; commit "$W/a" "y work" "src/y.txt=y"
at 140; mergeto "$W/a" feature/issue-5 Y
at 150; mergeto "$W/a" main feature/issue-5
push "$W/a" origin main
unset GIT_AUTHOR_DATE GIT_COMMITTER_DATE
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "read from a base that never had the file: ended" status ended
is "ended_by is the last ending, whatever its date" ended_by "$end"

echo "TEST: the branch checked out in a second worktree"
world wt
x git -C "$W/a" worktree add -q -b feature/issue-5 "$W/wt5" main
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "no commits on the branch: the base is read" ref origin/main
is "the branch's worktree is found from the main checkout" worktree "$W/wt5"
x mkdir -p "$W/wt5/$RD"
echo new > "$W/wt5/$S"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "an untracked state file there: none" status none
is "and reported from the main checkout" uncommitted "?? $S"
commit "$W/wt5" "state" "$S=s1"
echo changed > "$W/wt5/$S"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
is "in flight" status in-flight
is "the uncommitted edit there is reported" uncommitted " M $S"

echo "TEST: --base origin/<b>; a shallow clone"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch --base origin/main
ok "--base origin/main answers" [ "$RC" = 0 ]
is "and reads origin's main" base origin/main
ok "not shallow: no shallow line" [ "$(lines shallow)" = 0 ]
x git -C "$W/wt5" push -q origin feature/issue-5 2>/dev/null
x git clone -q --depth 1 "file://$W/origin.git" "$W/shallow"
run --issue 5 --dir "$RD" -C "$W/shallow" --no-fetch --base main
is "a shallow clone is reported" shallow yes

echo "TEST: a record folder at the top"
world top
start "$W/a"
commit "$W/a" "state" "design_record/state-5.md=s1"
commit "$W/a" "code" "src/code.txt=c2"
run --issue 5 --dir design_record -C "$W/a" --no-fetch
is "in flight" status in-flight
is "default --doc is the whole repository: the code commit is behind" behind "$(git -C "$W/a" log -1 --format='%h %s')"

echo "TEST: two machines: origin's copy merged by one while the other has an unpushed draft"
world twomach
start "$W/a"
commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
push "$W/a" -u origin feature/issue-5
x git clone -q "$W/origin.git" "$W/b"
x git -C "$W/b" checkout -q feature/issue-5
commit "$W/b" "end" "$S="
push "$W/b" origin feature/issue-5
x git -C "$W/b" checkout -q main
x git -C "$W/b" merge -q --no-ff -m "merge 5" feature/issue-5
push "$W/b" origin main
commit "$W/a" "unpushed draft" "docs/design.md=a2"
run --issue 5 --dir "$RD" -C "$W/a"
ok "origin's copy kept and merged, not in the local one: exit 3" [ "$RC" = 3 ]
is "diverged" status diverged
is "origin's copy is in the base" branch_origin in-base
is "no ref chosen" ref ""
push "$W/b" origin --delete feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
is "origin's copy deleted and pruned" branch_origin missing
ok "the base holds an ending the local copy lacks: exit 3" [ "$RC" = 3 ]
is "diverged" status diverged
e="$(err --issue 5 --dir "$RD" -C "$W/a" --no-fetch)"
ok "stderr names both: the local copy and the base's ending" bash -c '[[ "$1" == *"$2"* && "$1" == *"$3"* ]]' _ "$e" \
    "$(git -C "$W/a" rev-parse feature/issue-5)" "$(git -C "$W/b" rev-parse 'feature/issue-5')"

echo "TEST: the mirror: the local copy merged, origin's copy ahead"
world mirror
start "$W/a"
commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
push "$W/a" -u origin feature/issue-5
x git clone -q "$W/origin.git" "$W/b"
x git -C "$W/b" checkout -q feature/issue-5
commit "$W/a" "state 2" "$S=s2"
x git -C "$W/a" checkout -q main
x git -C "$W/a" merge -q --no-ff -m "merge 5" feature/issue-5
push "$W/a" origin main
commit "$W/b" "draft on the old copy" "docs/design.md=b2"
push "$W/b" origin feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
is "the local copy is in the base" branch_local in-base
ok "origin's copy lacks the merged state: exit 3" [ "$RC" = 3 ]
is "diverged" status diverged
x git -C "$W/b" pull -q --no-rebase --no-edit origin main
push "$W/b" origin feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
ok "origin's copy now holds the local tip: exit 0" [ "$RC" = 0 ]
is "origin's copy is read" ref origin/feature/issue-5
is "in flight" status in-flight
is "the local branch is behind" local behind

echo "TEST: the mirror with a draft only: the local copy merged, origin's copy ahead"
world mirror2
start "$W/a"
commit "$W/a" "state" "$S=s1" "$RD/reasons.md=r1"
push "$W/a" -u origin feature/issue-5
x git clone -q "$W/origin.git" "$W/b"
x git -C "$W/b" checkout -q feature/issue-5
commit "$W/a" "draft 2" "docs/design.md=a2"
x git -C "$W/a" checkout -q main
x git -C "$W/a" merge -q --no-ff -m "merge 5" feature/issue-5
push "$W/a" origin main
commit "$W/b" "draft on the old copy" "docs/design.md=b2"
push "$W/b" origin feature/issue-5
run --issue 5 --dir "$RD" -C "$W/a"
is "the local copy is in the base" branch_local in-base
ok "no state change lacked: exit 0" [ "$RC" = 0 ]
is "origin's copy is read" ref origin/feature/issue-5
is "in flight" status in-flight

echo "TEST: absolute --dir and --doc"
world abs
start "$W/a"
commit "$W/a" "state" "$S=s1"
commit "$W/a" "draft" "docs/design.md=d"
run --issue 5 --dir "$W/a/$RD" --doc "$W/a/docs/design.md" -C "$W/a" --no-fetch
ok "an absolute path inside: exit 0" [ "$RC" = 0 ]
is "turned into a path from the top" state "$S"
is "in flight" status in-flight
is "an absolute --doc works too" behind "$(git -C "$W/a" log -1 --format='%h %s')"
x ln -s "$W/a" "$T/link"
run --issue 5 --dir "$T/link/$RD/" -C "$W/a" --no-fetch
is "through a symbolic link, trailing slash" state "$S"
run --issue 5 --dir "$T/link/$RD" -C "$T/link" --no-fetch
is "-C through the link too" state "$S"
run --issue 5 --dir "$T/elsewhere/design_record" -C "$W/a" --no-fetch
ok "an absolute path outside the repository: usage (1)" [ "$RC" = 1 ]
ok "and nothing on stdout" [ -z "$OUT" ]
run --issue 5 --dir "$W/a" -C "$W/a" --no-fetch
ok "the top itself as --dir: usage (1)" [ "$RC" = 1 ]

echo "TEST: a worktree whose folder was removed by hand"
world prune
x git -C "$W/a" worktree add -q -b feature/issue-5 "$W/wt5" main
commit "$W/wt5" "state" "$S=s1"
x mv "$W/wt5" "$T/prune-moved-away"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
ok "exit 0" [ "$RC" = 0 ]
is "no worktree" worktree none
is "in flight" status in-flight

echo "TEST: a bad --base, a broken ref, a failing git command"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch --base 'main~1'
ok "--base main~1: usage (1)" [ "$RC" = 1 ]
world broken
start "$W/a"
commit "$W/a" "state" "$S=s1"
x git -C "$W/a" checkout -q main
echo garbage > "$W/a/.git/refs/heads/feature/issue-5"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
ok "a broken ref: refused (2)" [ "$RC" = 2 ]
ok "and nothing on stdout" [ -z "$OUT" ]
x mkdir -p "$W/a/.git/refs/heads/feature/issue-7"
echo garbage > "$W/a/.git/refs/heads/feature/issue-7/x"
run --issue 7 --dir "$RD" -C "$W/a" --no-fetch
ok "a broken ref below the branch's name is not the branch: exit 0" [ "$RC" = 0 ]
is "and the branch reads missing" branch_local missing
world gitfail
start "$W/a"
commit "$W/a" "state" "$S=s1"
tree="$(git -C "$W/a" rev-parse 'HEAD^{tree}')"
x mv "$W/a/.git/objects/${tree:0:2}/${tree:2}" "$T/gitfail-tree"
run --issue 5 --dir "$RD" -C "$W/a" --no-fetch
ok "a missing tree object: refused (2)" [ "$RC" = 2 ]
ok "and nothing on stdout" [ -z "$OUT" ]

echo "TEST: folder names with spaces; a move seen from both parents of a merge"
world spaces
start "$W/a"
commit "$W/a" "state" "my record/state-5.md=s1"
x git -C "$W/a" checkout -q -b side2 feature/issue-5
commit "$W/a" "side" "src/side.txt=x"
x git -C "$W/a" checkout -q feature/issue-5
commit "$W/a" "draft" "docs/design.md=d"
x git -C "$W/a" merge -q --no-commit side2 >/dev/null
x git -C "$W/a" mv "my record" "new record"
x git -C "$W/a" commit -q -m "merge and move"
run --issue 5 --dir "my record" -C "$W/a" --no-fetch
is "the state path keeps its space" state "my record/state-5.md"
is "moved" status moved
is "to the folder with a space" moved_to "new record"
ok "named once, though both parents had the file" [ "$(lines moved_to)" = 1 ]
echo changed > "$W/a/new record/state-5.md"
run --issue 5 --dir "new record" -C "$W/a" --no-fetch
is "in flight there" status in-flight
is "the uncommitted edit, its path unquoted" uncommitted " M new record/state-5.md"

echo "TEST: usage"
run --issue 5 --dir "$RD"$'\n'"x" -C "$W/a"
ok "a --dir with a line break: usage (1)" [ "$RC" = 1 ]
run --issue 5 --dir "$RD" -C ""
ok "an empty -C: usage (1)" [ "$RC" = 1 ]
run --issue 5 --dir "design_record//" -C "$W/a" --no-fetch
is "repeated and trailing slashes dropped" state design_record/state-5.md
run --dir "$RD" -C "$W/a"
ok "no --issue: usage (1)" [ "$RC" = 1 ]
run --issue x --dir "$RD" -C "$W/a"
ok "a non-numeric issue: usage (1)" [ "$RC" = 1 ]
run --issue 5 -C "$W/a"
ok "no --dir: usage (1)" [ "$RC" = 1 ]
run --issue 5 --dir ../x -C "$W/a"
ok "a --dir with '..': usage (1)" [ "$RC" = 1 ]

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
