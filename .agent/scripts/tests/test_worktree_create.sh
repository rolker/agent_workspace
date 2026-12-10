#!/usr/bin/env bash
# Tests for .agent/scripts/worktree_create.sh's start point for a new
# branch (issue #323): a skill or issue worktree starts from the repo's
# default branch as origin has it (origin/<default>), never from the
# invoking checkout's HEAD, unless --parent-issue names a parent branch.
#
# Run: bash .agent/scripts/tests/test_worktree_create.sh
#
# Sandbox: a workspace-shaped repo (the worktree scripts committed into it,
# so a feature worktree carries its own copy, as a real one does) with a
# bare origin whose main is one commit ahead of the local main, and a
# feature worktree two commits ahead of main. gh and git-bug are stubbed
# to fail, so issue lookups degrade offline (as test_project_registry.sh
# does).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Issue 393: the real root and the one EXIT trap come from
# _records_sandbox.sh; the records scripts run from this suite's own sandbox
# copies, never in place.
source "$SCRIPT_DIR/_records_sandbox.sh"
REAL_ROOT="$RS_REAL_ROOT"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d -p "$RS_ROOT")"

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
unset WORKTREE_ISSUE

gitq() { git "$@" >/dev/null 2>&1; }

# A workspace-shaped repo at <dir> on branch main with the worktree scripts
# committed, plus the gh/git-bug stubs (untracked).
make_ws_repo() {
    local sb="$1" f
    mkdir -p "$sb/.agent/scripts" "$sb/.agent/project_types" "$sb/stubbin"
    for f in worktree_create.sh worktree_enter.sh _worktree_helpers.sh _resolve_default_branch.sh \
             _issue_helpers.sh _project_registry.sh _resolve_work_plans_dir.sh adapter; do
        cp "$REAL_ROOT/.agent/scripts/$f" "$sb/.agent/scripts/"
    done
    cp -r "$REAL_ROOT/.agent/project_types/single_project" "$sb/.agent/project_types/"
    printf 'worktrees/\nstubbin/\n' > "$sb/.gitignore"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$sb/stubbin/gh"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$sb/stubbin/git-bug"
    chmod +x "$sb/stubbin/gh" "$sb/stubbin/git-bug"
    gitq -C "$sb" init -q -b main
    gitq -C "$sb" add -A
    gitq -C "$sb" commit -q -m "workspace scripts"
}

# A bare origin for <repo> holding its current main, with origin/HEAD set,
# then one more commit pushed to origin only (from a scratch clone), so
# origin/main is ahead of the local main.
add_origin_ahead() {
    local repo="$1" bare="$2" scratch="$3"
    gitq init -q --bare -b main "$bare"
    gitq -C "$repo" remote add origin "$bare"
    gitq -C "$repo" push -q origin main
    gitq -C "$repo" remote set-head origin main
    gitq clone -q "$bare" "$scratch"
    gitq -C "$scratch" commit -q --allow-empty -m "landed on origin"
    gitq -C "$scratch" push -q origin main
}

run_create() {  # <cwd> <script> <args...>; sets OUT, RC
    local cwd="$1" script="$2"
    shift 2
    OUT="$(cd "$cwd" && PATH="$SB/stubbin:$PATH" "$script" "$@" 2>&1)"
    RC=$?
}

newest_branch() {  # <repo> <ref pattern>
    git -C "$1" for-each-ref --sort=-creatordate --format='%(refname:short)' "$2" | head -n1
}

# A git test double first on PATH: it passes everything through to the
# real git except what the STUB_* variables ask for. STUB_LOG records each
# fetch's last argument (its refspec); STUB_FETCH=fail fails every fetch
# fast, STUB_FETCH=noop exits 0 having fetched nothing; STUB_LS_HANG,
# STUB_LS_OK and STUB_LS_FAIL make `ls-remote` for that ref hang, say
# found, or fail fast. STUB_PUSH=silent-fail makes every push fail with
# nothing on stderr; STUB_FD_LOG records the file descriptors a push
# starts with (from /proc, Linux). STUB_RACE_BRANCH plays a second run for the same
# issue: at the first fetch or ls-remote (the origin lookup) it creates
# that branch in STUB_RACE_REPO from main, with a worktree on it at
# STUB_RACE_DEST.
REAL_GIT="$(command -v git)"
GITSTUB="$SANDBOX/gitstub"
mkdir -p "$GITSTUB"
cat > "$GITSTUB/git" <<STUB_EOF
#!/usr/bin/env bash
args=("\$@"); i=0
while [ "\$i" -lt "\${#args[@]}" ]; do
    case "\${args[\$i]}" in -C|-c) i=\$((i + 2)) ;; *) break ;; esac
done
sub="\${args[\$i]:-}"; last="\${args[\${#args[@]}-1]}"
if [ -n "\${STUB_RACE_BRANCH:-}" ] && { [ "\$sub" = fetch ] || [ "\$sub" = ls-remote ]; } \
   && ! "$REAL_GIT" -C "\$STUB_RACE_REPO" show-ref --verify --quiet "refs/heads/\$STUB_RACE_BRANCH"; then
    "$REAL_GIT" -C "\$STUB_RACE_REPO" worktree add -q -b "\$STUB_RACE_BRANCH" "\$STUB_RACE_DEST" main >/dev/null 2>&1
fi
if [ "\$sub" = fetch ]; then
    [ -n "\${STUB_LOG:-}" ] && echo "fetch \$last" >> "\$STUB_LOG"
    case "\${STUB_FETCH:-}" in
        fail) echo "fatal: stub fetch failed" >&2; exit 128 ;;
        noop) exit 0 ;;
    esac
elif [ "\$sub" = push ] && [ "\${STUB_PUSH:-}" = silent-fail ]; then
    exit 1
elif [ "\$sub" = push ] && [ -n "\${STUB_FD_LOG:-}" ]; then
    ls /proc/\$\$/fd > "\$STUB_FD_LOG" 2>/dev/null
elif [ "\$sub" = ls-remote ]; then
    [ "\$last" = "\${STUB_LS_HANG:-}" ] && exec sleep 30
    [ "\$last" = "\${STUB_LS_OK:-}" ] && exit 0
    if [ "\$last" = "\${STUB_LS_FAIL:-}" ]; then echo "fatal: stub ls-remote failed" >&2; exit 128; fi
fi
exec "$REAL_GIT" "\$@"
STUB_EOF
chmod +x "$GITSTUB/git"

run_stubbed() {  # [VAR=value...] <worktree_create.sh args...>; from $FEAT, git stubbed; sets OUT, RC
    local envs=()
    while [[ "${1:-}" == [A-Z]*=* ]]; do envs+=("$1"); shift; done
    OUT="$(cd "$FEAT" && env PATH="$GITSTUB:$SB/stubbin:$PATH" ${envs[@]+"${envs[@]}"} "$FEAT_SCRIPT" "$@" 2>&1)"
    RC=$?
}

add_repo() {  # [VAR=value...] <repo> <dest> <branch> [<parent>] [<base>]; sets OUT (ADDED or REFUSED), RC
    local envs=()
    while [[ "${1:-}" == [A-Z]*=* ]]; do envs+=("$1"); shift; done
    OUT="$(env PATH="$GITSTUB:$PATH" ${envs[@]+"${envs[@]}"} bash -c '
        set -euo pipefail
        source "$1/.agent/scripts/_worktree_helpers.sh"
        # As worktree_create.sh calls it: inside an `if`, so set -e is off.
        if _wt_add_repo "$2" "$3" "$4" "${5:-}" "${6:-}"; then echo "ADDED"; else echo "REFUSED"; fi' _ "$SB" "$@" 2>&1)"
    RC=$?
}

has_branch() {  # <repo> <branch>
    git -C "$1" rev-parse --verify --quiet "refs/heads/$2" >/dev/null
}

# The whole stop message each new-branch caller prints when origin cannot
# tell (wt_lookup_for_new_branch): for the branch itself, and for a
# sub-issue branch whose parent it cannot tell about.
msg_target() {  # <repo> <branch> <reason> [<limit>]
    printf "ERROR: cannot tell whether origin has '%s' (in %s): %s; a new '%s' is not started, since it would diverge from one origin may have. Retry when origin answers (for a slow origin, raise WT_FETCH_TIMEOUT, now %ss), or pass --allow-unverified-branch to start it anyway." \
        "$2" "$1" "$3" "$2" "${4:-60}"
}
msg_parent() {  # <repo> <parent> <new> <reason> [<limit>]
    printf "ERROR: cannot tell whether origin has the parent branch '%s' of '%s' (in %s): %s; '%s' is not started from the default branch in its place, since origin may have the parent. Retry when origin answers (for a slow origin, raise WT_FETCH_TIMEOUT, now %ss), or pass --allow-unverified-branch to start it anyway." \
        "$2" "$3" "$1" "$4" "$3" "${5:-60}"
}
# The existing-branch caller's warning for a parent origin cannot tell about.
msg_existing_unknown() {  # <parent> <reason>
    printf "WARNING: cannot tell whether origin has parent branch '%s': %s. A draft PR that --plan-file opens here targets the default branch; if origin has '%s', retarget it with: gh pr edit --base %s" \
        "$1" "$2" "$1" "$1"
}

# A stop: the exit status, the whole message, and no branch made.
check_stop() {  # <label> <want-rc: nonzero|0> <repo> <branch> <message> [<dest>]
    local label="$1" want="$2" repo="$3" br="$4" msg="$5" dest="${6:-}"
    if [[ "$OUT" == *"$msg"* ]] \
       && { [[ "$want" = nonzero && "$RC" -ne 0 ]] || [[ "$want" = refused && "$RC" -eq 0 && "$OUT" == *"REFUSED"* ]]; } \
       && ! has_branch "$repo" "$br" && { [[ -z "$dest" ]] || [[ ! -e "$dest" ]]; }; then
        pass "$label"
    else
        fail "$label: rc=$RC branch=$(has_branch "$repo" "$br" && echo made || echo none): want [$msg] in: ${OUT:0:800}"
    fi
}

# A branch at <sha> whose upstream is origin/<branch> (its own
# branch.<b>.remote and .merge, as `--track` writes them), made without
# changing origin's fetch refspecs (<refspecs-before>).
check_tracks() {  # <label> <repo> <branch> <sha> <refspecs-before>
    local label="$1" repo="$2" br="$3" want="$4" before="$5" remote merge after
    remote="$(git -C "$repo" config "branch.$br.remote" 2>/dev/null)"
    merge="$(git -C "$repo" config "branch.$br.merge" 2>/dev/null)"
    after="$(git -C "$repo" config --get-all remote.origin.fetch 2>/dev/null)"
    if [[ "$(git -C "$repo" rev-parse --verify --quiet "refs/heads/$br" 2>/dev/null)" = "$want" \
          && "$remote" = origin && "$merge" = "refs/heads/$br" && "$after" = "$before" ]]; then
        pass "$label"
    else
        fail "$label: rc=$RC $br at $(git -C "$repo" rev-parse --short --verify --quiet "refs/heads/$br" || echo none), upstream ${remote:-none} ${merge:-none}, refspecs [$before] -> [$after], want origin's $want: ${OUT:0:600}"
    fi
}

# Sets origin's fetch refspec in <repo> to exactly <spec>, and fails the
# run if it did not take (a second value would make a plain set refuse).
set_refspec() {  # <repo> <spec>
    git -C "$1" config --replace-all remote.origin.fetch "$2" \
        && [[ "$(git -C "$1" config --get-all remote.origin.fetch)" = "$2" ]] \
        || { echo "FATAL: could not set remote.origin.fetch in $1 to $2"; exit 1; }
}

# --------------------------------------------------------------- sandbox ---
SB="$SANDBOX/ws"
make_ws_repo "$SB"
add_origin_ahead "$SB" "$SANDBOX/origin.git" "$SANDBOX/scratch"
gitq -C "$SB" fetch -q origin
ORIGIN_MAIN="$(git -C "$SB" rev-parse origin/main)"
LOCAL_MAIN="$(git -C "$SB" rev-parse main)"
# Not fetched into local main: the fix must use origin's tip.
gitq -C "$SB" update-ref refs/remotes/origin/main "$LOCAL_MAIN"

FEAT="$SB/worktrees/workspace/issue-workspace-5"
mkdir -p "$SB/worktrees/workspace"
gitq -C "$SB" worktree add -q "$FEAT" -b feature/issue-5 main
gitq -C "$FEAT" commit -q --allow-empty -m "feature commit 1"
gitq -C "$FEAT" commit -q --allow-empty -m "feature commit 2"
FEAT_TIP="$(git -C "$FEAT" rev-parse HEAD)"
FEAT_SCRIPT="$FEAT/.agent/scripts/worktree_create.sh"

if [[ "$ORIGIN_MAIN" = "$LOCAL_MAIN" || ! -x "$FEAT_SCRIPT" ]]; then
    echo "FATAL: sandbox setup failed"
    exit 1
fi

# Checks a new branch: its base is <want> and it has no upstream.
check_base() {  # <label> <branch> <want-sha> <want-label>
    local label="$1" br="$2" want="$3" wl="$4" mb
    if [[ -z "$br" ]]; then
        fail "$label: no branch was created (rc=$RC): ${OUT:0:400}"
        return
    fi
    mb="$(git -C "$SB" merge-base "$br" "$want" 2>/dev/null)"
    if [[ "$(git -C "$SB" rev-parse "$br")" = "$want" && "$mb" = "$want" ]]; then
        pass "$label: $br starts at $wl"
    else
        fail "$label: $br starts at $(git -C "$SB" rev-parse --short "$br"), want $wl"
    fi
    if git -C "$SB" merge-base --is-ancestor "$FEAT_TIP" "$br" 2>/dev/null \
       || [[ "$(git -C "$SB" rev-list --count "$want..$br")" -ne 0 ]]; then
        fail "$label: $br carries commits that are not on $wl"
    else
        pass "$label: $br has none of the feature commits"
    fi
    if git -C "$SB" rev-parse --abbrev-ref "$br@{upstream}" >/dev/null 2>&1; then
        fail "$label: $br has an upstream ($(git -C "$SB" rev-parse --abbrev-ref "$br@{upstream}"))"
    else
        pass "$label: $br has no upstream (--no-track)"
    fi
}

echo
echo "=== Invoked from inside a feature worktree ahead of main ==="
run_create "$FEAT" "$FEAT_SCRIPT" --skill research --type workspace
check_base "--skill research" "$(newest_branch "$SB" 'refs/heads/skill/research-*')" "$ORIGIN_MAIN" "origin/main"

run_create "$FEAT" "$FEAT_SCRIPT" --issue 6 --type workspace
check_base "--issue 6" "$(git -C "$SB" rev-parse --verify --quiet feature/issue-6 >/dev/null && echo feature/issue-6)" \
    "$ORIGIN_MAIN" "origin/main"

echo
echo "=== --parent-issue still branches from the parent feature branch ==="
run_create "$FEAT" "$FEAT_SCRIPT" --issue 9 --type workspace --parent-issue 5
if [[ "$RC" -eq 0 ]] && [[ "$(git -C "$SB" rev-parse feature/issue-9 2>/dev/null)" = "$FEAT_TIP" ]]; then
    pass "--parent-issue 5: feature/issue-9 starts at feature/issue-5's tip"
else
    fail "--parent-issue 5: rc=$RC base=$(git -C "$SB" rev-parse --short feature/issue-9 2>/dev/null): ${OUT:0:300}"
fi

echo
echo "=== A missing parent branch falls back to the default branch, not HEAD ==="
# Through the git double with a fetch log: the parent is asked about once,
# not a second time by the existing-branch block.
FETCH_LOG="$SANDBOX/fetch-log-10"
run_stubbed STUB_LOG="$FETCH_LOG" --issue 10 --type workspace --parent-issue 404
if [[ "$OUT" == *"⚠️  Parent branch 'feature/issue-404' not found (origin has no branch 'feature/issue-404'); falling back to the default branch"* ]]; then
    pass "missing parent: warned with the reason"
else
    fail "missing parent: no warning: ${OUT:0:400}"
fi
check_base "--parent-issue 404" "$(git -C "$SB" rev-parse --verify --quiet feature/issue-10 >/dev/null && echo feature/issue-10)" \
    "$ORIGIN_MAIN" "origin/main"
PARENT_FETCHES="$(grep -cE '^fetch (\+refs/heads/)?feature/issue-404(:|$)' "$FETCH_LOG" 2>/dev/null)"
if [[ "$PARENT_FETCHES" = 1 ]]; then
    pass "missing parent: origin asked about the parent once"
else
    fail "missing parent: origin asked about the parent ${PARENT_FETCHES:-0} times: $(cat "$FETCH_LOG" 2>/dev/null)"
fi
# _wt_add_repo, the package-worktree path, does the same.
add_repo "$SB" "$SANDBOX/pkg-wt-25" feature/issue-25 feature/issue-404
if [[ "$OUT" == *"ADDED"* && "$OUT" == *"WARNING: parent branch 'feature/issue-404' is not in $SB (origin has no branch 'feature/issue-404'); starting 'feature/issue-25' from the default branch"* \
      && "$(git -C "$SB" rev-parse --verify --quiet feature/issue-25)" = "$ORIGIN_MAIN" ]]; then
    pass "missing parent, _wt_add_repo: warned with the reason, started from origin/main"
else
    fail "missing parent, _wt_add_repo: rc=$RC: ${OUT:0:400}"
fi
# An existing branch whose parent is not on origin: only the draft PR's
# base depends on it, so creation goes on, with a warning.
gitq -C "$SB" branch feature/issue-33 "$LOCAL_MAIN"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 33 --type workspace --parent-issue 408
if [[ "$RC" -eq 0 && "$OUT" == *"WARNING: parent branch 'feature/issue-408' is neither local nor on origin (origin has no branch 'feature/issue-408'); a draft PR that --plan-file opens here targets the default branch. Once 'feature/issue-408' is on origin, retarget it with: gh pr edit --base feature/issue-408"* ]]; then
    pass "existing branch, parent not on origin: created, the draft PR base warned with the reason"
else
    fail "existing branch, parent not on origin: rc=$RC: ${OUT:0:600}"
fi

echo
echo "=== A branch only on origin is checked out, also in a narrowed clone ==="
# Branches pushed to origin from the scratch clone, never fetched here.
for b in feature/issue-20 feature/issue-21; do
    gitq -C "$SANDBOX/scratch" checkout -q -b "$b" main
    gitq -C "$SANDBOX/scratch" commit -q --allow-empty -m "$b on origin"
    gitq -C "$SANDBOX/scratch" push -q origin "$b"
done
gitq -C "$SANDBOX/scratch" checkout -q main
REMOTE_20="$(git -C "$SANDBOX/scratch" rev-parse feature/issue-20)"
REMOTE_21="$(git -C "$SANDBOX/scratch" rev-parse feature/issue-21)"
# The fetch refspec a --single-branch clone has: a plain `git fetch origin
# <b>` would write FETCH_HEAD only.
NARROW="+refs/heads/main:refs/remotes/origin/main"
set_refspec "$SB" "$NARROW"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 20 --type workspace
check_tracks "narrowed refspec, worktree_create.sh: feature/issue-20 tracks origin's, refspec unchanged" \
    "$SB" feature/issue-20 "$REMOTE_20" "$NARROW"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 22 --type workspace --parent-issue 21
if [[ "$RC" -eq 0 && "$(git -C "$SB" rev-parse --verify --quiet feature/issue-22)" = "$REMOTE_21" ]]; then
    pass "narrowed refspec, worktree_create.sh: feature/issue-22 starts at origin's parent feature/issue-21"
else
    fail "narrowed refspec, parent only on origin: rc=$RC: ${OUT:0:400}"
fi
set_refspec "$SB" "+refs/heads/*:refs/remotes/origin/*"
# _wt_add_repo in a --single-branch clone and in a --depth clone.
gitq clone -q --single-branch "file://$SANDBOX/origin.git" "$SANDBOX/clone-single"
gitq clone -q --depth 1 "file://$SANDBOX/origin.git" "$SANDBOX/clone-depth"
for kind in single depth; do
    before="$(git -C "$SANDBOX/clone-$kind" config --get-all remote.origin.fetch)"
    add_repo "$SANDBOX/clone-$kind" "$SANDBOX/clone-$kind-wt" feature/issue-20
    check_tracks "--$kind clone, _wt_add_repo: feature/issue-20 tracks origin's, refspec unchanged" \
        "$SANDBOX/clone-$kind" feature/issue-20 "$REMOTE_20" "$before"
done
# Origin deletes the branch, as a merge does: a plain `git fetch` in each
# clone still works (a refspec added for the branch would fail it).
gitq -C "$SANDBOX/scratch" push -q origin --delete feature/issue-20
for kind in single depth; do
    if fout="$(git -C "$SANDBOX/clone-$kind" fetch 2>&1)"; then
        pass "--$kind clone: a plain git fetch works after origin deletes feature/issue-20"
    else
        fail "--$kind clone: a plain git fetch fails after origin deletes feature/issue-20: $fout"
    fi
done

echo
echo "=== A checkout that fails leaves no branch behind ==="
# A post-checkout hook that fails makes `git worktree add` fail after it
# has made the branch and the worktree.
gitq -C "$SANDBOX/scratch" checkout -q -b feature/issue-36 main
gitq -C "$SANDBOX/scratch" commit -q --allow-empty -m "feature/issue-36 on origin"
gitq -C "$SANDBOX/scratch" push -q origin feature/issue-36
gitq -C "$SANDBOX/scratch" checkout -q main
HOOK="$SB/.git/hooks/post-checkout"
mkdir -p "$(dirname "$HOOK")"
printf '#!/bin/sh\nexit 1\n' > "$HOOK"
chmod +x "$HOOK"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 36 --type workspace
if [[ "$RC" -ne 0 && "$OUT" == *"ERROR: could not check out a new 'feature/issue-36' from origin/feature/issue-36 at "* \
      && "$OUT" == *"The branch 'feature/issue-36' made for it was removed again."* ]] \
   && ! has_branch "$SB" feature/issue-36 && ! compgen -G "$SB/worktrees/workspace/*-36" >/dev/null \
   && ! git -C "$SB" worktree list --porcelain | grep -q -- '-36$'; then
    pass "failed checkout, worktree_create.sh: stops, no branch or worktree left"
else
    fail "failed checkout, worktree_create.sh: rc=$RC branch=$(has_branch "$SB" feature/issue-36 && echo left || echo none): ${OUT:0:600}"
fi
add_repo "$SB" "$SANDBOX/pkg-wt-36" feature/issue-36
if [[ "$OUT" == *"REFUSED"* && "$OUT" == *"ERROR: could not create a worktree for $SB at $SANDBOX/pkg-wt-36 (branch 'feature/issue-36')"* \
      && "$OUT" == *"The branch 'feature/issue-36' made for it was removed again."* ]] \
   && ! has_branch "$SB" feature/issue-36 && [[ ! -e "$SANDBOX/pkg-wt-36" ]]; then
    pass "failed checkout, _wt_add_repo: refuses, the branch and worktree it made are removed"
else
    fail "failed checkout, _wt_add_repo: rc=$RC branch=$(has_branch "$SB" feature/issue-36 && echo left || echo none): ${OUT:0:600}"
fi
# The workspace path cleans up the same way when the branch starts from
# the default branch (feature/issue-37 is not on origin).
run_create "$FEAT" "$FEAT_SCRIPT" --issue 37 --type workspace
if [[ "$RC" -ne 0 && "$OUT" == *"ERROR: could not check out a new 'feature/issue-37' from origin/main at "* \
      && "$OUT" == *"The branch 'feature/issue-37' made for it was removed again."* ]] \
   && ! has_branch "$SB" feature/issue-37 && ! git -C "$SB" worktree list --porcelain | grep -q -- '-37$'; then
    pass "failed checkout from the default, worktree_create.sh: stops, no branch or worktree left"
else
    fail "failed checkout from the default, worktree_create.sh: rc=$RC branch=$(has_branch "$SB" feature/issue-37 && echo left || echo none): ${OUT:0:600}"
fi
rm -f "$HOOK"

echo
echo "=== A branch another run creates during the lookup is left alone ==="
# The git double plays a second run for the same issue: during this run's
# origin lookup it creates the branch and its worktree at the same path.
# This run stops and says so; the other run's branch and worktree stay.
# Run as the copy in $FEAT, the script's root is still the main checkout
# $SB (issue 585), so the other run's worktree is where this run's would
# have gone.
RACE_MSG="ERROR: another run created the branch 'feature/issue-38' in $SB while this run was asking origin about it; this run made nothing and removes nothing."
RACE_DEST="$SB/worktrees/workspace/issue-origin-38"
run_stubbed STUB_RACE_BRANCH=feature/issue-38 STUB_RACE_REPO="$SB" STUB_RACE_DEST="$RACE_DEST" \
    --issue 38 --type workspace
if [[ "$RC" -ne 0 && "$OUT" == *"$RACE_MSG"* && "$OUT" != *"removed again"* ]] \
   && has_branch "$SB" feature/issue-38 \
   && [ "$(git -C "$RACE_DEST" symbolic-ref -q HEAD 2>/dev/null)" = refs/heads/feature/issue-38 ] \
   && git -C "$SB" worktree list --porcelain | grep -qx "worktree $RACE_DEST"; then
    pass "branch created during the lookup, worktree_create.sh: stops, the other run's branch and worktree intact"
else
    fail "branch created during the lookup, worktree_create.sh: rc=$RC branch=$(has_branch "$SB" feature/issue-38 && echo kept || echo gone): ${OUT:0:600}"
fi
RACE_MSG="ERROR: another run created the branch 'feature/issue-39' in $SB while this run was asking origin about it; this run made nothing and removes nothing."
RACE_DEST="$SANDBOX/pkg-wt-39"
add_repo STUB_RACE_BRANCH=feature/issue-39 STUB_RACE_REPO="$SB" STUB_RACE_DEST="$RACE_DEST" \
    "$SB" "$RACE_DEST" feature/issue-39
if [[ "$OUT" == *"REFUSED"* && "$OUT" == *"$RACE_MSG"* && "$OUT" != *"removed again"* ]] \
   && has_branch "$SB" feature/issue-39 \
   && [ "$(git -C "$RACE_DEST" symbolic-ref -q HEAD 2>/dev/null)" = refs/heads/feature/issue-39 ] \
   && git -C "$SB" worktree list --porcelain | grep -qx "worktree $RACE_DEST"; then
    pass "branch created during the lookup, _wt_add_repo: refuses, the other run's branch and worktree intact"
else
    fail "branch created during the lookup, _wt_add_repo: rc=$RC branch=$(has_branch "$SB" feature/issue-39 && echo kept || echo gone): ${OUT:0:600}"
fi

echo
echo "=== A fetch that fails fast: origin is asked, and any doubt stops ==="
# The git double fails every fetch; ls-remote answers as the case needs.
run_stubbed STUB_FETCH=fail STUB_LS_OK=refs/heads/feature/issue-28 --issue 28 --type workspace
check_stop "fetch failed, origin has the branch: worktree_create.sh stops" nonzero "$SB" feature/issue-28 \
    "$(msg_target "$SB" feature/issue-28 "origin has 'feature/issue-28', but fetching it failed (fatal: stub fetch failed)")"
add_repo STUB_FETCH=fail STUB_LS_OK=refs/heads/feature/issue-410 "$SB" "$SANDBOX/pkg-wt-29" feature/issue-29 feature/issue-410
check_stop "fetch failed, origin has the parent: _wt_add_repo refuses, naming the sub-issue branch" refused "$SB" feature/issue-29 \
    "$(msg_parent "$SB" feature/issue-410 feature/issue-29 "origin has 'feature/issue-410', but fetching it failed (fatal: stub fetch failed)")" \
    "$SANDBOX/pkg-wt-29"
run_stubbed STUB_FETCH=noop --issue 34 --type workspace
check_stop "fetch exited 0 without the ref: worktree_create.sh stops" nonzero "$SB" feature/issue-34 \
    "$(msg_target "$SB" feature/issue-34 "the fetch exited 0 but wrote no origin/feature/issue-34")"
# ls-remote fails too, and an earlier fetch left origin/<parent>.
gitq -C "$SB" update-ref refs/remotes/origin/feature/issue-405 "$LOCAL_MAIN"
run_stubbed STUB_FETCH=fail STUB_LS_FAIL=refs/heads/feature/issue-405 --issue 16 --type workspace --parent-issue 405
check_stop "origin unasked, it had the parent: worktree_create.sh stops, naming the sub-issue branch" nonzero "$SB" feature/issue-16 \
    "$(msg_parent "$SB" feature/issue-405 feature/issue-16 "fetching 'feature/issue-405' failed (fatal: stub fetch failed), and origin could not be asked; it had 'feature/issue-405' at the last fetch (origin/feature/issue-405)")"
add_repo STUB_FETCH=fail STUB_LS_FAIL=refs/heads/feature/issue-405 "$SB" "$SANDBOX/pkg-wt-17" feature/issue-17 feature/issue-405
check_stop "origin unasked, it had the parent: _wt_add_repo refuses, naming the sub-issue branch" refused "$SB" feature/issue-17 \
    "$(msg_parent "$SB" feature/issue-405 feature/issue-17 "fetching 'feature/issue-405' failed (fatal: stub fetch failed), and origin could not be asked; it had 'feature/issue-405' at the last fetch (origin/feature/issue-405)")" \
    "$SANDBOX/pkg-wt-17"
gitq -C "$SB" update-ref -d refs/remotes/origin/feature/issue-405
if command -v timeout >/dev/null 2>&1; then
    run_stubbed STUB_FETCH=fail STUB_LS_HANG=refs/heads/feature/issue-24 WT_FETCH_TIMEOUT=2 --issue 24 --type workspace
    check_stop "fetch failed, then ls-remote timed out: worktree_create.sh stops" nonzero "$SB" feature/issue-24 \
        "$(msg_target "$SB" feature/issue-24 "fetching 'feature/issue-24' failed (fatal: stub fetch failed), and asking origin for it timed out after 2s" 2)"
    add_repo STUB_FETCH=fail STUB_LS_HANG=refs/heads/feature/issue-26 WT_FETCH_TIMEOUT=2 "$SB" "$SANDBOX/pkg-wt-26" feature/issue-26
    check_stop "fetch failed, then ls-remote timed out: _wt_add_repo refuses" refused "$SB" feature/issue-26 \
        "$(msg_target "$SB" feature/issue-26 "fetching 'feature/issue-26' failed (fatal: stub fetch failed), and asking origin for it timed out after 2s" 2)" \
        "$SANDBOX/pkg-wt-26"
    run_stubbed STUB_FETCH=fail STUB_LS_HANG=refs/heads/feature/issue-409 WT_FETCH_TIMEOUT=2 --issue 27 --type workspace --parent-issue 409
    check_stop "parent fetch failed, then ls-remote timed out: worktree_create.sh stops" nonzero "$SB" feature/issue-27 \
        "$(msg_parent "$SB" feature/issue-409 feature/issue-27 "fetching 'feature/issue-409' failed (fatal: stub fetch failed), and asking origin for it timed out after 2s" 2)"
else
    echo "  SKIP: ls-remote timeouts (no timeout command on this machine)"
fi

echo
echo "=== Origin unreachable: stop, unless --allow-unverified-branch ==="
gitq -C "$SB" remote set-url origin "file:///nonexistent/origin.git"
gitq -C "$SB" update-ref refs/remotes/origin/main "$LOCAL_MAIN"
GIT_LINE="$(git -C "$SB" fetch --quiet origin 2>&1 | head -n1)"
UNREACH_7="fetching 'feature/issue-7' failed ($GIT_LINE), and origin could not be asked whether it has 'feature/issue-7'"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 7 --type workspace
check_stop "unreachable origin, no tracking ref: worktree_create.sh stops" nonzero "$SB" feature/issue-7 \
    "$(msg_target "$SB" feature/issue-7 "$UNREACH_7")"
add_repo "$SB" "$SANDBOX/pkg-wt-31" feature/issue-31
check_stop "unreachable origin, no tracking ref: _wt_add_repo refuses" refused "$SB" feature/issue-31 \
    "$(msg_target "$SB" feature/issue-31 "fetching 'feature/issue-31' failed ($GIT_LINE), and origin could not be asked whether it has 'feature/issue-31'")" \
    "$SANDBOX/pkg-wt-31"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 7 --type workspace --allow-unverified-branch
if [[ "$RC" -eq 0 && "$OUT" == *"WARNING: cannot tell whether origin has 'feature/issue-7' (in $SB): $UNREACH_7. --allow-unverified-branch was given, so 'feature/issue-7' is started afresh; if origin has it, its first push is rejected."* \
      && "$OUT" == *"WARNING: could not fetch 'main' from origin"*"local 'main'"* ]]; then
    pass "unreachable origin, --allow-unverified-branch: created, both warnings name their reason"
else
    fail "unreachable origin, --allow-unverified-branch: rc=$RC: ${OUT:0:600}"
fi
check_base "unreachable origin" "$(git -C "$SB" rev-parse --verify --quiet feature/issue-7 >/dev/null && echo feature/issue-7)" \
    "$LOCAL_MAIN" "local main"
if [[ "$OUT" == *"WARNING: could not fetch 'main' from origin in "*"(fatal: "*"does not appear to be a git repository)"* ]]; then
    pass "unreachable origin: the warning carries git's first error line"
else
    fail "unreachable origin: the warning does not name git's error: ${OUT:0:400}"
fi
add_repo WT_ALLOW_UNVERIFIED_BRANCH=true "$SB" "$SANDBOX/pkg-wt-35" feature/issue-35
if [[ "$OUT" == *"ADDED"* && "$OUT" == *"WARNING: cannot tell whether origin has 'feature/issue-35' (in $SB): fetching 'feature/issue-35' failed ($GIT_LINE), and origin could not be asked whether it has 'feature/issue-35'. --allow-unverified-branch was given, so 'feature/issue-35' is started afresh; if origin has it, its first push is rejected."* ]] \
   && has_branch "$SB" feature/issue-35; then
    pass "unreachable origin, opt-out, _wt_add_repo: created with the warning"
else
    fail "unreachable origin, opt-out, _wt_add_repo: rc=$RC: ${OUT:0:600}"
fi
# A skill worktree's branch is minted this run, so origin is not asked:
# offline, it is created from the local default without the flag.
SKILLS_BEFORE="$(git -C "$SB" for-each-ref --format='%(refname:short)' 'refs/heads/skill/research-*')"
run_create "$FEAT" "$FEAT_SCRIPT" --skill research --type workspace
SKILL_NEW="$(comm -13 <(printf '%s\n' "$SKILLS_BEFORE" | sort) \
    <(git -C "$SB" for-each-ref --format='%(refname:short)' 'refs/heads/skill/research-*' | sort))"
if [[ "$RC" -eq 0 && "$OUT" != *"cannot tell whether origin has"* && -n "$SKILL_NEW" \
      && "$(git -C "$SB" rev-parse --verify --quiet "$SKILL_NEW")" = "$LOCAL_MAIN" ]]; then
    pass "unreachable origin, skill worktree: created from local main without the flag, origin not asked"
else
    fail "unreachable origin, skill worktree: rc=$RC new=${SKILL_NEW:-none}: ${OUT:0:600}"
fi
# origin is unreachable, but an earlier fetch left origin/feature/issue-15:
# the branch exists there, so creation stops rather than start a new one.
gitq -C "$SB" update-ref refs/remotes/origin/feature/issue-15 "$LOCAL_MAIN"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 15 --type workspace
check_stop "unreachable origin that had the branch: stops, no new branch started" nonzero "$SB" feature/issue-15 \
    "$(msg_target "$SB" feature/issue-15 "fetching 'feature/issue-15' failed ($GIT_LINE), and origin could not be asked; it had 'feature/issue-15' at the last fetch (origin/feature/issue-15)")"
gitq -C "$SB" update-ref -d refs/remotes/origin/feature/issue-15
# An existing branch whose parent origin cannot be asked about: warned.
gitq -C "$SB" branch feature/issue-32 "$LOCAL_MAIN"
run_create "$FEAT" "$FEAT_SCRIPT" --issue 32 --type workspace --parent-issue 407
if [[ "$RC" -eq 0 && "$OUT" == *"$(msg_existing_unknown feature/issue-407 "fetching 'feature/issue-407' failed ($GIT_LINE), and origin could not be asked whether it has 'feature/issue-407'")"* ]]; then
    pass "existing branch, unreachable origin: created, the draft PR base warned with the reason"
else
    fail "existing branch, unreachable origin: rc=$RC: ${OUT:0:600}"
fi

echo
echo "=== A fetch that would prompt or hang is bounded ==="
# An ssh origin whose "ssh" records GIT_TERMINAL_PROMPT and then hangs,
# as a passphrase or host-key prompt would. WT_FETCH_TIMEOUT=2 must end
# the fetch and fall back to the local default with the timeout named.
# The start-point helper is called directly, under set -euo pipefail as
# worktree_create.sh runs it: the script's other origin calls (the
# target-branch fetch in _wt_add_repo) are not what this case is about.
if command -v timeout >/dev/null 2>&1; then
    SSH_SHIM="$SB/stubbin/hang-ssh"
    PROMPT_SEEN="$SANDBOX/prompt-seen"
    printf '#!/usr/bin/env bash\nprintf "%%s" "${GIT_TERMINAL_PROMPT-unset}" > "%s"\nexec sleep 30\n' \
        "$PROMPT_SEEN" > "$SSH_SHIM"
    chmod +x "$SSH_SHIM"
    gitq -C "$SB" remote set-url origin "ssh://git@example.invalid/origin.git"
    started=$SECONDS
    OUT="$(GIT_SSH_COMMAND="$SSH_SHIM" WT_FETCH_TIMEOUT=2 bash -c '
        set -euo pipefail
        source "$1/.agent/scripts/_worktree_helpers.sh"
        start=$(_wt_default_start_point "$1")
        echo "START=$start"' _ "$SB" 2>&1)"
    RC=$?
    elapsed=$((SECONDS - started))
    if [[ "$RC" -eq 0 && "$OUT" == *"could not fetch 'main' from origin in "*"(timed out after 2s)"*"local 'main'"* \
          && "$OUT" == *"START=main"* && "$elapsed" -lt 20 ]]; then
        pass "hanging fetch: ended by WT_FETCH_TIMEOUT (${elapsed}s), local 'main' with the timeout named"
    else
        fail "hanging fetch: rc=$RC elapsed=${elapsed}s: ${OUT:0:400}"
    fi
    if [[ "$(cat "$PROMPT_SEEN" 2>/dev/null)" = "0" ]]; then
        pass "hanging fetch: git ran with GIT_TERMINAL_PROMPT=0"
    else
        fail "hanging fetch: GIT_TERMINAL_PROMPT was '$(cat "$PROMPT_SEEN" 2>/dev/null || echo 'not recorded')'"
    fi

    # The other origin calls are bounded the same way: worktree_create.sh's
    # fetch_remote_branch (the issue branch on origin) end to end, and
    # _wt_add_repo's target fetch (the package-worktree path). A named
    # branch whose fetch timed out may exist on origin, so creation stops
    # instead of starting a branch that would diverge from it.
    : > "$PROMPT_SEEN"
    started=$SECONDS
    OUT="$(cd "$FEAT" && PATH="$SB/stubbin:$PATH" GIT_SSH_COMMAND="$SSH_SHIM" WT_FETCH_TIMEOUT=2 \
        "$FEAT_SCRIPT" --issue 13 --type workspace 2>&1)"
    RC=$?
    elapsed=$((SECONDS - started))
    check_stop "hanging fetch: worktree_create.sh stops, no branch started" nonzero "$SB" feature/issue-13 \
        "$(msg_target "$SB" feature/issue-13 "fetching 'feature/issue-13' timed out after 2s" 2)"
    if [[ "$elapsed" -lt 20 ]]; then
        pass "hanging fetch: worktree_create.sh's branch fetch is bounded (${elapsed}s)"
    else
        fail "hanging fetch: worktree_create.sh took ${elapsed}s"
    fi
    if [[ "$(cat "$PROMPT_SEEN" 2>/dev/null)" = "0" ]]; then
        pass "hanging fetch: worktree_create.sh's fetch ran with GIT_TERMINAL_PROMPT=0"
    else
        fail "hanging fetch: worktree_create.sh's fetch GIT_TERMINAL_PROMPT was '$(cat "$PROMPT_SEEN" 2>/dev/null)'"
    fi
    started=$SECONDS
    add_repo GIT_SSH_COMMAND="$SSH_SHIM" WT_FETCH_TIMEOUT=2 "$SB" "$SANDBOX/pkg-wt-14" feature/issue-14 feature/issue-404
    elapsed=$((SECONDS - started))
    check_stop "hanging fetch: _wt_add_repo refuses, no branch or worktree" refused "$SB" feature/issue-14 \
        "$(msg_target "$SB" feature/issue-14 "fetching 'feature/issue-14' timed out after 2s" 2)" "$SANDBOX/pkg-wt-14"
    if [[ "$elapsed" -lt 20 ]]; then
        pass "hanging fetch: _wt_add_repo's target fetch is bounded (${elapsed}s)"
    else
        fail "hanging fetch: _wt_add_repo took ${elapsed}s"
    fi
    # The issue branch already exists, so the parent only sets the draft
    # PR's base: a parent fetch that timed out is said, not taken in
    # silence as "no parent".
    gitq -C "$SB" branch feature/issue-18 "$LOCAL_MAIN"
    started=$SECONDS
    OUT="$(cd "$FEAT" && PATH="$SB/stubbin:$PATH" GIT_SSH_COMMAND="$SSH_SHIM" WT_FETCH_TIMEOUT=2 \
        "$FEAT_SCRIPT" --issue 18 --type workspace --parent-issue 406 2>&1)"
    RC=$?
    elapsed=$((SECONDS - started))
    if [[ "$RC" -eq 0 && "$OUT" == *"$(msg_existing_unknown feature/issue-406 "fetching 'feature/issue-406' timed out after 2s")"* \
          && "$elapsed" -lt 20 ]]; then
        pass "hanging fetch: an existing branch's parent fetch is bounded (${elapsed}s) and the draft PR base warned"
    else
        fail "hanging fetch, existing branch's parent: rc=$RC elapsed=${elapsed}s: ${OUT:0:600}"
    fi
    gitq -C "$SB" remote set-url origin "file:///nonexistent/origin.git"
else
    echo "  SKIP: hanging fetch (no timeout command on this machine)"
fi
echo
echo "=== A package worktree's base: the owning branch starts from origin's base, strictly (issue 429) ==="
# A package repository PK whose origin has main and a branch 'pinned' one
# commit ahead of main. PK's own local 'pinned' carries a commit never
# pushed (a vcs-imported checkout's local work), which must not enter a
# branch started from the base.
PK="$SANDBOX/pk"
PKO="$SANDBOX/pk-origin.git"
gitq init -q -b main "$PK"
gitq -C "$PK" commit -q --allow-empty -m "pk init"
gitq init -q --bare -b main "$PKO"
gitq -C "$PK" remote add origin "$PKO"
gitq -C "$PK" push -q origin main
gitq -C "$PK" remote set-head origin main
gitq clone -q "$PKO" "$SANDBOX/pk-scratch"
gitq -C "$SANDBOX/pk-scratch" checkout -q -b pinned
gitq -C "$SANDBOX/pk-scratch" commit -q --allow-empty -m "pinned on origin"
gitq -C "$SANDBOX/pk-scratch" push -q origin pinned
gitq -C "$SANDBOX/pk-scratch" checkout -q -b feature/issue-64 main
gitq -C "$SANDBOX/pk-scratch" commit -q --allow-empty -m "issue 64 already on origin"
gitq -C "$SANDBOX/pk-scratch" push -q origin feature/issue-64
PK_PINNED="$(git -C "$PKO" rev-parse pinned)"
PK_MAIN="$(git -C "$PKO" rev-parse main)"
PK_64="$(git -C "$PKO" rev-parse feature/issue-64)"
gitq -C "$PK" branch pinned main
gitq -C "$PK" checkout -q pinned
gitq -C "$PK" commit -q --allow-empty -m "unpushed local commit on pinned"
PK_LOCAL_PINNED="$(git -C "$PK" rev-parse pinned)"
gitq -C "$PK" checkout -q main
no_upstream() {  # <repo> <branch>
    ! git -C "$1" config "branch.$2.remote" >/dev/null 2>&1 \
        && ! git -C "$1" rev-parse --abbrev-ref "$2@{upstream}" >/dev/null 2>&1
}

# (iii) the base as origin has it, never the local copy, and no upstream.
add_repo "$PK" "$SANDBOX/pk-wt-60" feature/issue-60 "" pinned
if [[ "$OUT" == *"ADDED"* && "$(git -C "$PK" rev-parse --verify --quiet feature/issue-60)" = "$PK_PINNED" ]] \
   && ! git -C "$PK" merge-base --is-ancestor "$PK_LOCAL_PINNED" feature/issue-60 \
   && no_upstream "$PK" feature/issue-60 \
   && [[ "$(git -C "$SANDBOX/pk-wt-60" branch --show-current)" = feature/issue-60 ]]; then
    pass "base: the new branch starts at origin/pinned, without the local unpushed commit, with no upstream"
else
    fail "base: rc=$RC feature/issue-60 at $(git -C "$PK" rev-parse --short --verify --quiet feature/issue-60 || echo none), want origin's pinned: ${OUT:0:600}"
fi

# (i) a base origin does not have: refused, nothing made.
add_repo "$PK" "$SANDBOX/pk-wt-61" feature/issue-61 "" nosuch
check_stop "base absent on origin: refused, no branch or worktree" refused "$PK" feature/issue-61 \
    "ERROR: 'feature/issue-61' starts from its base branch 'nosuch' as origin has it, and origin does not have it (in $PK): origin has no branch 'nosuch'. Nothing was made here; 'feature/issue-61' is not started from the local 'nosuch' or the default branch in its place." \
    "$SANDBOX/pk-wt-61"
# ... also when a local branch of that name exists (it is never used).
gitq -C "$PK" branch nosuch main
add_repo "$PK" "$SANDBOX/pk-wt-61" feature/issue-61 "" nosuch
check_stop "base absent on origin but local: still refused" refused "$PK" feature/issue-61 \
    "origin does not have it (in $PK): origin has no branch 'nosuch'" "$SANDBOX/pk-wt-61"
gitq -C "$PK" branch -D nosuch

# (ii) origin unreachable: refused, also with --allow-unverified-branch.
gitq -C "$PK" remote set-url origin "file:///nonexistent/pk-origin.git"
add_repo "$PK" "$SANDBOX/pk-wt-62" feature/issue-62 "" pinned
check_stop "base, origin unreachable: refused (the branch's own lookup stops first)" refused "$PK" feature/issue-62 \
    "cannot tell whether origin has 'feature/issue-62' (in $PK)" "$SANDBOX/pk-wt-62"
add_repo WT_ALLOW_UNVERIFIED_BRANCH=true "$PK" "$SANDBOX/pk-wt-62" feature/issue-62 "" pinned
check_stop "base, origin unreachable, --allow-unverified-branch: still refused, naming the base" refused "$PK" feature/issue-62 \
    "ERROR: cannot tell whether origin has the base branch 'pinned' of 'feature/issue-62' (in $PK): fetching 'pinned' failed" \
    "$SANDBOX/pk-wt-62"
if [[ "$OUT" == *"--allow-unverified-branch does not apply to a base"* ]]; then
    pass "base, origin unreachable: the message says --allow-unverified-branch does not apply"
else
    fail "base, origin unreachable: ${OUT:0:600}"
fi
gitq -C "$PK" remote set-url origin "$PKO"

# A branch origin already has (a resume): checked out as it is, base unused.
add_repo "$PK" "$SANDBOX/pk-wt-64" feature/issue-64 "" pinned
if [[ "$OUT" == *"ADDED"* && "$(git -C "$PK" rev-parse --verify --quiet feature/issue-64)" = "$PK_64" \
      && "$(git -C "$PK" config branch.feature/issue-64.merge)" = refs/heads/feature/issue-64 ]]; then
    pass "base: a branch origin already has is checked out with its upstream, not restarted at the base"
else
    fail "base, existing branch on origin: rc=$RC: ${OUT:0:600}"
fi

# (vi) no base: the default branch, as before.
add_repo "$PK" "$SANDBOX/pk-wt-63" feature/issue-63
if [[ "$OUT" == *"ADDED"* && "$(git -C "$PK" rev-parse --verify --quiet feature/issue-63)" = "$PK_MAIN" ]] \
   && no_upstream "$PK" feature/issue-63; then
    pass "no base: the new branch starts at origin/main as before"
else
    fail "no base: rc=$RC: ${OUT:0:600}"
fi

# (v) worktree_create.sh refuses --base with --parent-issue, and outside a
# package worktree, before anything is made.
run_create "$FEAT" "$FEAT_SCRIPT" --issue 65 --type workspace --base main --parent-issue 5
if [[ "$RC" -ne 0 && "$OUT" == *"Error: --base cannot be used with --parent-issue"* ]] && ! has_branch "$SB" feature/issue-65; then
    pass "--base with --parent-issue: refused, nothing made"
else
    fail "--base with --parent-issue: rc=$RC: ${OUT:0:400}"
fi
run_create "$FEAT" "$FEAT_SCRIPT" --issue 65 --type workspace --base main
if [[ "$RC" -ne 0 && "$OUT" == *"Error: --base is only valid for a package worktree"* ]] && ! has_branch "$SB" feature/issue-65; then
    pass "--base without --layer: refused, nothing made"
else
    fail "--base without --layer: rc=$RC: ${OUT:0:400}"
fi
run_create "$FEAT" "$FEAT_SCRIPT" --issue 65 --type workspace --base 'bad..name'
if [[ "$RC" -ne 0 && "$OUT" == *"Error: --base 'bad..name' is not a valid branch name"* ]]; then
    pass "--base with an invalid branch name: refused"
else
    fail "--base invalid name: rc=$RC: ${OUT:0:400}"
fi

echo
echo "=== The manifest header: base= is written, read, and leaves layer= readable ==="
MF="$SANDBOX/manifest-wt"
mkdir -p "$MF"
OUT="$(bash -c '
    set -euo pipefail
    source "$1/.agent/scripts/_worktree_helpers.sh"
    printf "o\tl1_ws/src/a\tfeature/issue-1\n" | wt_write_manifest "$2" demo "owner/a#1" l1
    wt_read_manifest "$2" >/dev/null
    echo "noBase layer=[$WT_MANIFEST_LAYER] base=[$WT_MANIFEST_BASE] header=[$(head -n1 "$2/.worktree-repos")]"
    wt_set_manifest_base "$2" pinned
    entries=$(wt_read_manifest "$2"); wt_read_manifest "$2" >/dev/null
    echo "set layer=[$WT_MANIFEST_LAYER] base=[$WT_MANIFEST_BASE] project=[$WT_MANIFEST_PROJECT] issue=[$WT_MANIFEST_ISSUE] header=[$(head -n1 "$2/.worktree-repos")] entries=[$entries]"
    wt_set_manifest_base "$2" pinned && echo "same: ok"
    if wt_set_manifest_base "$2" other; then echo "other: changed"; else echo "other: refused"; fi
    echo "after [$(head -n1 "$2/.worktree-repos")]"
    printf "o\tl1_ws/src/a\tfeature/issue-1\n" | wt_write_manifest "$2" demo "owner/a#1" l1 rel
    wt_read_manifest "$2" >/dev/null
    echo "write layer=[$WT_MANIFEST_LAYER] base=[$WT_MANIFEST_BASE]"
    ls -A "$2" | tr "\n" " "' _ "$SB" "$MF" 2>&1)"
TAB=$'\t'
if [[ "$OUT" == *"noBase layer=[l1] base=[] header=[# project=demo issue=owner/a#1 layer=l1]"* \
      && "$OUT" == *"set layer=[l1] base=[pinned] project=[demo] issue=[owner/a#1] header=[# project=demo issue=owner/a#1 layer=l1 base=pinned] entries=[o${TAB}l1_ws/src/a${TAB}feature/issue-1]"* \
      && "$OUT" == *"same: ok"* && "$OUT" == *"other: refused"* && "$OUT" == *"already records base=pinned; not changed to other"* \
      && "$OUT" == *"after [# project=demo issue=owner/a#1 layer=l1 base=pinned]"* \
      && "$OUT" == *"write layer=[l1] base=[rel]"* && "$OUT" == *".worktree-repos "* && "$OUT" != *".worktree-repos."* ]]; then
    pass "manifest header: base= written and set once, layer= and the entries read back with and without it, no temp file left"
else
    fail "manifest header: ${OUT:0:900}"
fi
echo
echo "=== The manifest header: distro= is written, read, kept by wt_set_manifest_base (issue 503 part 3) ==="
MD="$SANDBOX/manifest-distro-wt"
mkdir -p "$MD"
OUT="$(bash -c '
    set -euo pipefail
    source "$1/.agent/scripts/_worktree_helpers.sh"
    printf "o\tl1_ws/src/a\tfeature/issue-1\n" | wt_write_manifest "$2" demo "owner/a#1" l1 pinned rolling
    wt_read_manifest "$2" >/dev/null
    echo "both header=[$(head -n1 "$2/.worktree-repos")] base=[$WT_MANIFEST_BASE] distro=[$WT_MANIFEST_DISTRO] layer=[$WT_MANIFEST_LAYER]"
    printf "o\tl1_ws/src/a\tfeature/issue-1\n" | wt_write_manifest "$2" demo "owner/a#1" l1 "" rolling
    wt_read_manifest "$2" >/dev/null
    echo "noBase header=[$(head -n1 "$2/.worktree-repos")] base=[$WT_MANIFEST_BASE] distro=[$WT_MANIFEST_DISTRO]"
    wt_set_manifest_base "$2" pinned
    wt_read_manifest "$2" >/dev/null
    echo "setBase header=[$(head -n1 "$2/.worktree-repos")] base=[$WT_MANIFEST_BASE] distro=[$WT_MANIFEST_DISTRO] layer=[$WT_MANIFEST_LAYER]"
    printf "o\tl1_ws/src/a\tfeature/issue-1\n" | wt_write_manifest "$2" demo "owner/a#1" l1 pinned
    wt_read_manifest "$2" >/dev/null
    echo "old header=[$(head -n1 "$2/.worktree-repos")] distro=[$WT_MANIFEST_DISTRO]"
    rm -f "$2/.worktree-repos"
    WT_MANIFEST_DISTRO=stale; wt_read_manifest "$2" >/dev/null || true
    echo "none distro=[$WT_MANIFEST_DISTRO]"' _ "$SB" "$MD" 2>&1)"
if [[ "$OUT" == *"both header=[# project=demo issue=owner/a#1 layer=l1 base=pinned distro=rolling] base=[pinned] distro=[rolling] layer=[l1]"* \
      && "$OUT" == *"noBase header=[# project=demo issue=owner/a#1 layer=l1 distro=rolling] base=[] distro=[rolling]"* \
      && "$OUT" == *"setBase header=[# project=demo issue=owner/a#1 layer=l1 distro=rolling base=pinned] base=[pinned] distro=[rolling] layer=[l1]"* \
      && "$OUT" == *"old header=[# project=demo issue=owner/a#1 layer=l1 base=pinned] distro=[]"* \
      && "$OUT" == *"none distro=[]"* ]]; then
    pass "manifest header: distro= written after base=, read in either order, kept when base= is set later; an old header and no manifest read an empty distro"
else
    fail "manifest header distro=: ${OUT:0:900}"
fi
echo
echo "=== A named base for an existing branch: wt_check_named_base, every input (issue 429) ==="
# NB's origin: main = M0 M1; rel = M0 R1. NB is a clone with branches:
# fromrel (rel plus its own commit), frommain (main plus its own), and an
# orphan with no history in common with anything on origin.
NBO="$SANDBOX/nb-origin.git"
NB="$SANDBOX/nb"
NBS="$SANDBOX/nb-seed"
gitq init -q --bare -b main "$NBO"
gitq init -q -b main "$NBS"
gitq -C "$NBS" commit -q --allow-empty -m M0
gitq -C "$NBS" checkout -q -b rel
gitq -C "$NBS" commit -q --allow-empty -m R1
gitq -C "$NBS" checkout -q main
gitq -C "$NBS" commit -q --allow-empty -m M1
gitq -C "$NBS" push -q "$NBO" main rel
gitq clone -q "$NBO" "$NB"
gitq -C "$NB" checkout -q -b fromrel origin/rel
gitq -C "$NB" commit -q --allow-empty -m "own on fromrel"
gitq -C "$NB" checkout -q -b frommain origin/main
gitq -C "$NB" commit -q --allow-empty -m "own on frommain"
gitq -C "$NB" checkout -q --orphan orphan
gitq -C "$NB" commit -q --allow-empty -m "orphan root"
gitq -C "$NB" checkout -q main
nb() {  # <branch> <base> [VAR=value...]: prints "rc [reason]"
    local b="$1" base="$2"; shift 2
    env ${@+"$@"} bash -c '
        source "$1/.agent/scripts/_worktree_helpers.sh"
        rc=0; wt_check_named_base "$2" "$3" "$4" || rc=$?
        echo "$rc [$WT_BASE_CHECK_REASON]"' _ "$SB" "$NB" "$b" "$base" 2>&1
}
nb_case() {  # <label> <want> <branch> <base> [VAR=value...]
    local label="$1" want="$2" got; shift 2
    got="$(nb "$@")"
    if [[ "$got" == "$want" ]]; then pass "named base: $label"; else fail "named base: $label: got [$got], want [$want]"; fi
}
nb_case "started from the named base, own commits: accepted" "0 []" fromrel rel
nb_case "started from main, named main: accepted" "0 []" frommain main
nb_case "started from main, named rel: accepted too (history in common; where it started is the owner's word)" "0 []" frommain rel
nb_case "an orphan branch: refused, no history in common" "4 ['orphan' has no commit in common with origin's 'rel']" orphan rel
nb_case "a base origin does not have: refused" "2 [origin has no branch 'nosuch']" fromrel nosuch
nb_case "no local branch of that name: refused" "1 [$NB has no branch 'nobranch']" nobranch rel
gitq -C "$NB" remote set-url origin "file:///nonexistent/nb-origin.git"
got="$(nb fromrel rel)"
if [[ "$got" == "3 [fetching 'rel' failed ("*"nonexistent"*"), and origin could not be asked; it had 'rel' at the last fetch (origin/rel)]" ]]; then
    pass "named base: origin unreachable: not decided (3), the whole reason"
else
    fail "named base: origin unreachable: got [$got]"
fi
gitq -C "$NB" remote set-url origin "$NBO"
OUT="$(bash -c '
    source "$1/.agent/scripts/_worktree_helpers.sh"
    for b in main feature/x "" -foo HEAD "a..b" "@{-1}" "x y"; do
        if wt_valid_branch_name "$b"; then echo "[$b] ok"; else echo "[$b] no"; fi
    done' _ "$SB" 2>&1)"
if [[ "$OUT" == "[main] ok"$'\n'"[feature/x] ok"$'\n'"[] no"$'\n'"[-foo] no"$'\n'"[HEAD] no"$'\n'"[a..b] no"$'\n'"[@{-1}] no"$'\n'"[x y] no" ]]; then
    pass "wt_valid_branch_name: empty, -foo, HEAD, a..b, @{-1} and a space refused"
else
    fail "wt_valid_branch_name: $OUT"
fi

echo
echo "=== No resolvable default: refuse with the set-head hint, never HEAD ==="
SB2="$SANDBOX/ws2"
make_ws_repo "$SB2"
gitq -C "$SB2" branch -m main trunk
FEAT2="$SB2/worktrees/workspace/issue-workspace-5"
mkdir -p "$SB2/worktrees/workspace"
gitq -C "$SB2" worktree add -q "$FEAT2" -b feature/issue-5 trunk
gitq -C "$FEAT2" commit -q --allow-empty -m "feature commit"
OUT="$(cd "$FEAT2" && PATH="$SB2/stubbin:$PATH" "$FEAT2/.agent/scripts/worktree_create.sh" --issue 11 --type workspace 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"git"*"remote set-head origin -a"* ]] \
   && ! git -C "$SB2" rev-parse --verify --quiet feature/issue-11 >/dev/null; then
    pass "no default branch: exit $RC with the set-head hint, no branch created"
else
    fail "no default branch: rc=$RC branch=$(git -C "$SB2" rev-parse --verify --quiet feature/issue-11 || echo none): ${OUT:0:400}"
fi

echo
echo "=== A project worktree starts from its own repo's default ==="
# A registered single-repository project at $SB3/demo (issue #265 part 4:
# only a registered project is read): its default is `develop`, its origin
# is ahead of the local develop, and its HEAD is a feature branch ahead of
# develop.
SB3="$SANDBOX/ws3"
make_ws_repo "$SB3"
P="$SB3/demo"
gitq init -q -b develop "$P"
printf 'demo single_project %s\n' "$P" >> "$SB3/.agent/projects.local"
gitq -C "$P" commit -q --allow-empty -m "project init"
gitq init -q --bare -b develop "$SANDBOX/project-origin.git"
gitq -C "$P" remote add origin "$SANDBOX/project-origin.git"
gitq -C "$P" push -q origin develop
gitq -C "$P" remote set-head origin develop
gitq clone -q "$SANDBOX/project-origin.git" "$SANDBOX/project-scratch"
gitq -C "$SANDBOX/project-scratch" commit -q --allow-empty -m "landed on project origin"
gitq -C "$SANDBOX/project-scratch" push -q origin develop
P_ORIGIN="$(git -C "$SANDBOX/project-origin.git" rev-parse develop)"
gitq -C "$P" checkout -q -b feature/local-work
gitq -C "$P" commit -q --allow-empty -m "project feature commit"
P_HEAD="$(git -C "$P" rev-parse HEAD)"
OUT="$(cd "$SB3" && PATH="$SB3/stubbin:$PATH" "$SB3/.agent/scripts/worktree_create.sh" --issue 8 --type project 2>&1)"
RC=$?
P_BR="$(git -C "$P" rev-parse --verify --quiet feature/issue-8 2>/dev/null)"
if [[ "$RC" -eq 0 && "$P_BR" = "$P_ORIGIN" ]]; then
    pass "project: feature/issue-8 starts at the project's origin/develop"
else
    fail "project: rc=$RC base=${P_BR:-none} want origin/develop $P_ORIGIN (HEAD $P_HEAD): ${OUT:0:400}"
fi
if git -C "$P" rev-parse --abbrev-ref "feature/issue-8@{upstream}" >/dev/null 2>&1; then
    fail "project: feature/issue-8 has an upstream"
else
    pass "project: feature/issue-8 has no upstream (--no-track)"
fi
# A new sub-issue branch on the project path whose parent origin has
# deleted, with origin/<parent> still here from an earlier fetch: the
# lookup says absent, so the draft PR does not target the parent.
gitq clone -q "$SANDBOX/project-origin.git" "$SANDBOX/project-scratch-9"
gitq -C "$SANDBOX/project-scratch-9" push -q origin develop:refs/heads/feature/issue-9
gitq -C "$P" fetch -q origin
gitq -C "$SANDBOX/project-scratch-9" push -q origin --delete feature/issue-9
GH_LOG="$SANDBOX/gh-args-49"
cp "$SB3/stubbin/gh" "$SANDBOX/gh-failing"
# shellcheck disable=SC2016  # the stub expands its own variables
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s"\nif [ "$1 $2" = "pr create" ]; then echo https://example.invalid/pull/1; exit 0; fi\nif [ "$1 $2" = "pr list" ]; then exit 0; fi\nexit 1\n' \
    "$GH_LOG" > "$SB3/stubbin/gh"
printf '# plan\n' > "$SANDBOX/plan-49.md"
OUT="$(cd "$SB3" && PATH="$SB3/stubbin:$PATH" "$SB3/.agent/scripts/worktree_create.sh" --issue 49 --type project \
    --parent-issue 9 --plan-file "$SANDBOX/plan-49.md" 2>&1)"
RC=$?
cp "$SANDBOX/gh-failing" "$SB3/stubbin/gh"
PR_CREATE="$(grep '^pr create' "$GH_LOG" 2>/dev/null)"
if [[ "$RC" -eq 0 && "$OUT" == *"WARNING: parent branch 'feature/issue-9' is not in $P (origin has no branch 'feature/issue-9'); starting 'feature/issue-49' from the default branch"* \
      && -n "$PR_CREATE" && "$PR_CREATE" != *"--base feature/issue-9"* ]] \
   && git -C "$P" rev-parse --verify --quiet refs/remotes/origin/feature/issue-9 >/dev/null; then
    pass "project, parent deleted on origin, stale origin/<parent>: the draft PR does not target the parent"
else
    fail "project, parent deleted on origin: rc=$RC pr create: [${PR_CREATE:-none}]: ${OUT:0:600}"
fi
gitq -C "$P" update-ref -d refs/remotes/origin/feature/issue-9
# An existing branch's parent on the project path is warned as on the
# workspace path: not on origin, then origin unreachable.
gitq -C "$P" branch feature/issue-47 develop
OUT="$(cd "$SB3" && PATH="$SB3/stubbin:$PATH" "$SB3/.agent/scripts/worktree_create.sh" --issue 47 --type project --parent-issue 9 2>&1)"
RC=$?
if [[ "$RC" -eq 0 && "$OUT" == *"WARNING: parent branch 'feature/issue-9' is neither local nor on origin (origin has no branch 'feature/issue-9'); a draft PR that --plan-file opens here targets the default branch. Once 'feature/issue-9' is on origin, retarget it with: gh pr edit --base feature/issue-9"* ]]; then
    pass "project, existing branch, parent not on origin: created, the draft PR base warned with the reason"
else
    fail "project, existing branch, parent not on origin: rc=$RC: ${OUT:0:600}"
fi
gitq -C "$P" remote set-url origin "file:///nonexistent/project-origin.git"
P_LINE="$(git -C "$P" fetch --quiet origin 2>&1 | head -n1)"
gitq -C "$P" branch feature/issue-48 develop
OUT="$(cd "$SB3" && PATH="$SB3/stubbin:$PATH" "$SB3/.agent/scripts/worktree_create.sh" --issue 48 --type project --parent-issue 9 2>&1)"
RC=$?
if [[ "$RC" -eq 0 && "$OUT" == *"$(msg_existing_unknown feature/issue-9 "fetching 'feature/issue-9' failed ($P_LINE), and origin could not be asked whether it has 'feature/issue-9'")"* ]]; then
    pass "project, existing branch, origin unreachable: created, the draft PR base warned with the reason"
else
    fail "project, existing branch, origin unreachable: rc=$RC: ${OUT:0:600}"
fi

echo
echo "=== --type project with nothing registered: points at register_project.sh, a project/ checkout is ignored ==="
SB4="$SANDBOX/ws4"
make_ws_repo "$SB4"
OUT="$(cd "$SB4" && PATH="$SB4/stubbin:$PATH" "$SB4/.agent/scripts/worktree_create.sh" --issue 12 --type project 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"no registered project here (cwd $SB4), and none is registered"* \
      && "$OUT" == *"Register one: .agent/scripts/register_project.sh <path>"* && "$OUT" != *"make setup"* ]]; then
    pass "no project: exit $RC, names the cwd and register_project.sh, not make setup"
else
    fail "no project: rc=$RC: ${OUT:0:600}"
fi
# The retired project/ shape: a checkout there is not used (issue #265 part 4).
gitq init -q -b main "$SB4/project"
gitq -C "$SB4/project" commit -q --allow-empty -m "project init"
OUT="$(cd "$SB4" && PATH="$SB4/stubbin:$PATH" "$SB4/.agent/scripts/worktree_create.sh" --issue 12 --type project 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"none is registered. Register one: .agent/scripts/register_project.sh <path>"* \
      && ! -e "$SB4/worktrees/project" ]] && ! git -C "$SB4/project" show-ref --verify --quiet refs/heads/feature/issue-12; then
    pass "project/ present, nothing registered: exit $RC, the checkout is not used"
else
    fail "project/ present: rc=$RC: ${OUT:0:600}"
fi

echo
echo "=== A single-repository project whose root is no git repository: refused as before, nothing made (issue 503) ==="
# The root is a sibling of the workspace sandbox, in no git repository; its
# one repository is the root itself, so the check of each repository the
# worktree is made of refuses it with today's message.
SB5="$SANDBOX/ws5"
make_ws_repo "$SB5"
P5="$(mktemp -d -p "$SANDBOX")/plain"
mkdir -p "$P5"
echo "a file" > "$P5/README"
printf 'plain single_project %s\n' "$P5" >> "$SB5/.agent/projects.local"
if git -C "$P5" rev-parse --git-dir >/dev/null 2>&1; then
    fail "single-repository root outside git: precondition failed, $P5 is in a git repository"
fi
OUT="$(cd "$SB5" && PATH="$SB5/stubbin:$PATH" "$SB5/.agent/scripts/worktree_create.sh" --issue 51 --type project --project plain 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"Error: project checkout is not a git repository: $P5"$'\n'"Clone the project there or fix .agent/projects.local"* ]]; then
    pass "single-repository root outside git: exit $RC, today's message"
else
    fail "single-repository root outside git: rc=$RC: ${OUT:0:600}"
fi
if [[ "$(ls -A "$P5")" = "README" && ! -e "$SB5/worktrees/project" ]]; then
    pass "single-repository root outside git: nothing made under the root or the workspace's worktrees/"
else
    fail "single-repository root outside git: made [$(ls -A "$P5" | tr '\n' ' ')], workspace worktrees/project: $([ -e "$SB5/worktrees/project" ] && echo present || echo absent)"
fi

echo
echo "=== A multi-repository root in no git repository: one repository that is no git repository refuses before anything is made (issue 503) ==="
# A test-only project type whose worktree_repos names two repositories under
# the root, the first a git repository, the second a plain directory, and
# checks neither itself: worktree_create.sh's own check must refuse, before
# the first repository's worktree or branch is made.
SB6="$SANDBOX/ws6"
make_ws_repo "$SB6"
mkdir -p "$SB6/.agent/project_types/twofold"
cat > "$SB6/.agent/project_types/twofold/adapter.sh" <<'TWOFOLD_EOF'
adapter_project_root() { printf '%s\n' "$ACTIVE_PROJECT_ROOT"; }
adapter_worktree_repos() {
    local num="${2##*#}"
    printf '%s\ta\tfeature/issue-%s\n%s\tb\tfeature/issue-%s\n' \
        "$ACTIVE_PROJECT_ROOT/a" "$num" "$ACTIVE_PROJECT_ROOT/b" "$num"
}
TWOFOLD_EOF
P6="$(mktemp -d -p "$SANDBOX")/multi"
mkdir -p "$P6/a" "$P6/b"
gitq -C "$P6/a" init -q -b main
gitq -C "$P6/a" commit -q --allow-empty -m "a init"
printf 'multi twofold %s\n' "$P6" >> "$SB6/.agent/projects.local"
if git -C "$P6" rev-parse --git-dir >/dev/null 2>&1; then
    fail "multi-repository root outside git: precondition failed, $P6 is in a git repository"
fi
OUT="$(cd "$SB6" && PATH="$SB6/stubbin:$PATH" "$SB6/.agent/scripts/worktree_create.sh" --issue 52 --type project --project multi 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"ERROR: manifest entry is not a git repository: $P6/b"* \
      && "$OUT" != *"project checkout is not a git repository"* ]]; then
    pass "multi-repository root outside git, one repository not git: exit $RC, names that repository"
else
    fail "multi-repository root outside git, one repository not git: rc=$RC: ${OUT:0:600}"
fi
if [[ ! -e "$P6/worktrees" ]] && ! has_branch "$P6/a" feature/issue-52 \
   && [[ "$(git -C "$P6/a" worktree list --porcelain | grep -c '^worktree ')" = 1 ]]; then
    pass "multi-repository root outside git, one repository not git: no worktrees/, no branch, no worktree made"
else
    fail "multi-repository root outside git, one repository not git: worktrees/ $([ -e "$P6/worktrees" ] && echo made || echo absent), branch $(has_branch "$P6/a" feature/issue-52 && echo made || echo none)"
fi

echo
echo "=== A project root that does not exist is reported as not existing (issue 503) ==="
SB7="$SANDBOX/ws7"
make_ws_repo "$SB7"
P7="$(mktemp -d -p "$SANDBOX")/gone"
printf 'gone single_project %s\n' "$P7" >> "$SB7/.agent/projects.local"
OUT="$(cd "$SB7" && PATH="$SB7/stubbin:$PATH" "$SB7/.agent/scripts/worktree_create.sh" --issue 53 --type project --project gone 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"Error: project root does not exist: $P7"* \
      && "$OUT" != *"not a git repository"* && ! -e "$P7" && ! -e "$SB7/worktrees/project" ]]; then
    pass "missing project root: exit $RC, says it does not exist, with the path; nothing made"
else
    fail "missing project root: rc=$RC: ${OUT:0:600}"
fi

echo
echo "=== A repository the worktree is made of must be the top of its own git repository, not a directory inside an enclosing one (issue 503) ==="
# A single-repository root that is a plain directory inside an enclosing
# git repository: refused with today's message, and no worktree or branch
# of the enclosing repository is made.
SB8="$SANDBOX/ws8"
make_ws_repo "$SB8"
E8="$(mktemp -d -p "$SANDBOX")/enclosing"
mkdir -p "$E8/inner"
gitq -C "$E8" init -q -b main
gitq -C "$E8" commit -q --allow-empty -m "enclosing init"
printf 'inner single_project %s\n' "$E8/inner" >> "$SB8/.agent/projects.local"
OUT="$(cd "$SB8" && PATH="$SB8/stubbin:$PATH" "$SB8/.agent/scripts/worktree_create.sh" --issue 54 --type project --project inner 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"Error: project checkout is not a git repository: $E8/inner"$'\n'"Clone the project there or fix .agent/projects.local"* ]] \
   && ! has_branch "$E8" feature/issue-54 \
   && [[ "$(git -C "$E8" worktree list --porcelain | grep -c '^worktree ')" = 1 && ! -e "$E8/inner/worktrees" ]]; then
    pass "single-repository root inside an enclosing repository: refused with today's message, nothing made in the enclosing one"
else
    fail "single-repository root inside an enclosing repository: rc=$RC: ${OUT:0:600}"
fi
# A multi-repository root inside an enclosing repository whose second entry
# is a plain directory: refused, naming it, before anything is made.
SB9="$SANDBOX/ws9"
make_ws_repo "$SB9"
mkdir -p "$SB9/.agent/project_types/twofold"
cp "$SB6/.agent/project_types/twofold/adapter.sh" "$SB9/.agent/project_types/twofold/"
E9="$(mktemp -d -p "$SANDBOX")/enclosing"
mkdir -p "$E9/multi/a" "$E9/multi/b"
gitq -C "$E9" init -q -b main
gitq -C "$E9" commit -q --allow-empty -m "enclosing init"
gitq -C "$E9/multi/a" init -q -b main
gitq -C "$E9/multi/a" commit -q --allow-empty -m "a init"
printf 'multi twofold %s\n' "$E9/multi" >> "$SB9/.agent/projects.local"
OUT="$(cd "$SB9" && PATH="$SB9/stubbin:$PATH" "$SB9/.agent/scripts/worktree_create.sh" --issue 55 --type project --project multi 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$OUT" == *"ERROR: manifest entry is not a git repository: $E9/multi/b"* ]] \
   && ! has_branch "$E9" feature/issue-55 && ! has_branch "$E9/multi/a" feature/issue-55 \
   && [[ ! -e "$E9/multi/worktrees" ]]; then
    pass "multi-repository root inside an enclosing repository, a plain directory entry: refused, naming it, nothing made"
else
    fail "multi-repository root inside an enclosing repository: rc=$RC: ${OUT:0:600}"
fi

echo
echo "=== A root outside git: a bare --issue is not looked up in the workspace's repository (issue 503) ==="
# The workspace has a GitHub origin and gh, stubbed, records every call and
# would answer for the workspace's repository (a title, and "a pull
# request"). A single-repository root outside git is refused with today's
# message as the first line, before any gh call; a multi-repository one
# makes no gh call for a bare --issue and says why it was not looked up.
SB10="$SANDBOX/ws10"
make_ws_repo "$SB10"
gitq -C "$SB10" remote add origin https://github.com/ws-owner/ws.git
GH_LOG10="$SANDBOX/gh10.log"
cat > "$SB10/stubbin/gh" <<GH10_EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$GH_LOG10"
case "\$1 \$2" in
    "issue view") echo "A workspace issue"; exit 0 ;;
    "pr view") echo "OPEN"; exit 0 ;;
esac
exit 1
GH10_EOF
chmod +x "$SB10/stubbin/gh"
P10="$(mktemp -d -p "$SANDBOX")/plain"
mkdir -p "$P10"
printf 'plain10 single_project %s\n' "$P10" >> "$SB10/.agent/projects.local"
rm -f "$GH_LOG10"
OUT="$(cd "$SB10" && PATH="$SB10/stubbin:$PATH" "$SB10/.agent/scripts/worktree_create.sh" --issue 61 --type project --project plain10 2>&1)"
RC=$?
if [[ "$RC" -ne 0 && "$(head -n1 <<< "$OUT")" == "Error: project checkout is not a git repository: $P10" \
      && "$OUT" == *$'\n'"Clone the project there or fix .agent/projects.local"* && ! -s "$GH_LOG10" ]]; then
    pass "single-repository root outside git, bare --issue: today's refusal first, gh not called"
else
    fail "single-repository root outside git, bare --issue: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG10" 2>/dev/null)] out=${OUT:0:600}"
fi
mkdir -p "$SB10/.agent/project_types/twofold"
cp "$SB6/.agent/project_types/twofold/adapter.sh" "$SB10/.agent/project_types/twofold/"
P10M="$(mktemp -d -p "$SANDBOX")/multi"
for r in a b; do
    mkdir -p "$P10M/$r"
    gitq -C "$P10M/$r" init -q -b main
    gitq -C "$P10M/$r" commit -q --allow-empty -m "$r init"
done
printf 'multi10 twofold %s\n' "$P10M" >> "$SB10/.agent/projects.local"
rm -f "$GH_LOG10"
OUT="$(cd "$SB10" && PATH="$SB10/stubbin:$PATH" "$SB10/.agent/scripts/worktree_create.sh" --issue 62 --type project --project multi10 2>&1)"
RC=$?
if [[ ! -s "$GH_LOG10" && "$OUT" == *"Issue #62 not looked up: the project root is not a git repository"* \
      && "$OUT" != *"A workspace issue"* && "$OUT" != *"is a pull request"* ]]; then
    pass "multi-repository root outside git, bare --issue: not looked up, gh not called"
else
    fail "multi-repository root outside git, bare --issue: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG10" 2>/dev/null)] out=${OUT:0:600}"
fi
# The same run (issue 503 part 1B, from part 1A's review): it exits 0 and
# makes the worktree, a worktree of each repository on the issue's branch.
W10="$P10M/worktrees/issue-multi10-62"
if [[ "$RC" -eq 0 && -d "$W10/a" && -d "$W10/b" ]] \
   && [[ "$(git -C "$W10/a" branch --show-current 2>/dev/null)" == feature/issue-62 ]] \
   && [[ "$(git -C "$W10/b" branch --show-current 2>/dev/null)" == feature/issue-62 ]]; then
    pass "multi-repository root outside git, bare --issue: exit 0, the worktree made on feature/issue-62"
else
    fail "multi-repository root outside git, bare --issue: rc=$RC, worktree [$(ls -A "$W10" 2>/dev/null | tr '\n' ' ')] out=${OUT:0:600}"
fi

echo
echo "=== A project with no GitHub origin: a bare --issue is not looked up, not even in the workspace's repository (issue 428) ==="
# From the workspace folder, whose origin is on GitHub. gh, stubbed, records
# every call and answers any repository or number: an issue with a title,
# and "a pull request" for any number (as a workspace pull request with the
# same number would). The project's origin is on another host (scp form,
# which once gave a garbage slug), or it has none. Neither is looked up: no
# `issue view`, no `pr view`, the worktree is made and a note says why.
# GIT_SSH_COMMAND=false fails the other host's fetch at once (no network);
# --allow-unverified-branch lets creation go on without origin's answer.
SB428="$SANDBOX/ws428"
make_ws_repo "$SB428"
gitq -C "$SB428" remote add origin https://github.com/ws-owner/ws.git
GH_LOG428="$SANDBOX/gh428.log"
cat > "$SB428/stubbin/gh" <<GH428_EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$GH_LOG428"
case "\$1 \$2" in
    "issue view") echo "A workspace issue||GH_SEP||OPEN"; exit 0 ;;
    "pr view") echo "OPEN"; exit 0 ;;
esac
exit 1
GH428_EOF
chmod +x "$SB428/stubbin/gh"
for kind in elsewhere no-origin; do
    P428="$(mktemp -d -p "$SANDBOX")/proj"
    gitq init -q -b main "$P428"
    gitq -C "$P428" commit -q --allow-empty -m "init"
    if [[ "$kind" == elsewhere ]]; then
        gitq -C "$P428" remote add origin git@gitlab.com:acme/w.git
        note="Issue #81 not looked up: issue titles are read from GitHub, and this project's origin is hosted elsewhere."
    else
        note="Issue #81 not looked up: issue titles are read from GitHub, and this project has no origin."
    fi
    printf 'p428%s single_project %s\n' "${kind//-/_}" "$P428" >> "$SB428/.agent/projects.local"
    rm -f "$GH_LOG428"
    OUT="$(cd "$SB428" && PATH="$SB428/stubbin:$PATH" GIT_SSH_COMMAND=false "$SB428/.agent/scripts/worktree_create.sh" \
        --issue 81 --type project --project "p428${kind//-/_}" --allow-unverified-branch 2>&1)"
    RC=$?
    if [[ "$RC" -eq 0 ]] && ! grep -qE '^(issue|pr) view' "$GH_LOG428" 2>/dev/null \
          && [[ "$OUT" == *"$note"* && "$OUT" != *"offline or issue does not exist"* \
          && "$OUT" != *"A workspace issue"* && "$OUT" != *"is a pull request"* ]] \
          && git -C "$P428" show-ref --verify --quiet refs/heads/feature/issue-81; then
        pass "project origin $kind, bare --issue from the workspace folder: not looked up, no issue or pr view, made, the note printed"
    else
        fail "project origin $kind, bare --issue: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG428" 2>/dev/null)] out=${OUT:0:800}"
    fi
done
# Unchanged for the workspace type: the workspace's own repository is looked
# up and checked (the stub says the number is a pull request, so creation
# is refused: the check ran).
rm -f "$GH_LOG428"
OUT="$(cd "$SB428" && PATH="$SB428/stubbin:$PATH" "$SB428/.agent/scripts/worktree_create.sh" --issue 82 --type workspace 2>&1)"
RC=$?
if [[ "$RC" -ne 0 ]] && grep -q '^issue view 82 --repo ws-owner/ws' "$GH_LOG428" \
      && grep -q '^pr view 82 --repo ws-owner/ws' "$GH_LOG428" && [[ "$OUT" == *"#82 is a pull request, not an issue."* ]]; then
    pass "workspace type, bare --issue: looked up and checked in the workspace's repository, as before"
else
    fail "workspace type, bare --issue: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG428" 2>/dev/null)] out=${OUT:0:800}"
fi

# A gh stub that records each call in <log> and fails `issue view` (so
# the title is the generic "Issue #<N>"). `pr list` finds no PR, `pr
# create` prints a URL and saves its --body-file to <log>.body, and `pr
# comment` records whether its --body-file can be read from where it runs.
make_recording_gh() {  # <stubbin> <log>
    cat > "$1/gh" <<GHREC_EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$2"
case "\$1 \$2" in
    "pr list") exit 0 ;;
    "pr create")
        while [ \$# -gt 0 ]; do
            [ "\$1" = --body-file ] && cp "\$2" "$2.body"
            shift
        done
        echo "https://github.com/o/r/pull/1"; exit 0 ;;
    "pr comment")
        while [ \$# -gt 0 ]; do
            if [ "\$1" = --body-file ]; then
                if [ -r "\$2" ]; then echo "comment-file readable" >> "$2"; else echo "comment-file missing: \$2" >> "$2"; fi
            fi
            shift
        done
        exit 0 ;;
esac
exit 1
GHREC_EOF
    chmod +x "$1/gh"
}

# Issue 516: with --plan-file, a refused push skips the draft PR and is
# non-fatal: the script exits 0, the worktree exists, and the warning
# prints lines to push and open the PR by hand. The origin's pre-receive
# hook is written only after the set-up push (it would refuse that too)
# and made executable (git skips a hook that is not). The worktree's
# directory name takes the repository slug detected from the origin's
# name (origin11 -> issue-origin11-71).
make_refusing_origin() {  # <repo> <bare> [<branch> pushed before the hook]
    local repo="$1" bare="$2"
    gitq init -q --bare -b main "$bare"
    gitq -C "$repo" remote add origin "$bare"
    gitq -C "$repo" push -q origin main ${3:+"$3"}
    gitq -C "$repo" remote set-head origin main
    printf '#!/bin/sh\necho refused-by-test >&2\nexit 1\n' > "$bare/hooks/pre-receive"
    chmod +x "$bare/hooks/pre-receive"
}
SB11="$SANDBOX/ws11"
make_ws_repo "$SB11"
make_refusing_origin "$SB11" "$SANDBOX/origin11.git"
PLAN11="$SANDBOX/plan11.md"
printf '# Plan\n' > "$PLAN11"
GH_LOG11="$SANDBOX/gh11.log"
make_recording_gh "$SB11/stubbin" "$GH_LOG11"
OUT="$(cd "$SB11" && PATH="$SB11/stubbin:$PATH" "$SB11/.agent/scripts/worktree_create.sh" \
    --issue 71 --type workspace --plan-file "$PLAN11" 2>&1)"
RC=$?
W11="$SB11/worktrees/workspace/issue-origin11-71"
if [[ "$RC" -eq 0 && -d "$W11" \
      && "$(git -C "$W11" branch --show-current 2>/dev/null)" == feature/issue-71 ]]; then
    pass "refused push with --plan-file: exit 0, the worktree made on feature/issue-71"
else
    fail "refused push with --plan-file: rc=$RC, branch [$(git -C "$W11" branch --show-current 2>/dev/null)] out=${OUT:0:800}"
fi
# The hint's --body is the draft PR's body, built once (review suggestion
# 6): the Summary heading and the title, then Closes.
BODY11="$(printf '%q' $'## Summary\n\nIssue #71\n\nCloses #71')"
if [[ "$OUT" == *"Push failed"* \
      && "$OUT" == *"cd $(printf '%q' "$W11")"* \
      && "$OUT" == *"git push -u origin feature/issue-71"* \
      && "$OUT" == *"$SB11/.agent/scripts/gh_create_pr.sh --draft --title "*" --body $BODY11"* \
      && "$OUT" == *"set_git_identity_env.sh"* \
      && "$OUT" == *"The plan was not posted"* \
      && "$OUT" == *"gh pr comment feature/issue-71 --body-file $(printf '%q' "$PLAN11")"* \
      && "$OUT" == *"To enter this worktree"* ]]; then
    pass "refused push with --plan-file: the warning prints the cd, push, gh_create_pr.sh and plan lines, then the next steps"
else
    fail "refused push with --plan-file: hint lines missing: out=${OUT:0:1500}"
fi
# Review suggestion 1: the warning shows git's own error, indented (the
# remote's lines without git's trailing padding), and
# does not claim the branch is absent from origin (a rejection can come
# from a branch origin already has).
if [[ "$OUT" == *"git push -u origin feature/issue-71 said:"* \
      && "$OUT" == *$'\n'"       "*"pre-receive hook declined"* \
      && "$OUT" == *$'\n'"       remote: refused-by-test"$'\n'* \
      && "$OUT" != *"is not on origin"* ]]; then
    pass "refused push: the warning shows git's error, indented, and no claim about origin"
else
    fail "refused push: git's error not shown, or the origin claim is there: out=${OUT:0:1500}"
fi
# Review suggestion 5: a PR the branch already has (a re-run) makes the
# create line fail, so the hint says when to skip it.
if [[ "$OUT" == *"Skip the gh_create_pr.sh line if \`gh pr list --head feature/issue-71\` already shows a pull request."* ]]; then
    pass "refused push: the hint says to skip the create line when gh pr list shows a PR"
else
    fail "refused push: no skip line for an existing PR: out=${OUT:0:1500}"
fi
# Review suggestion 3: the title carries the [PLAN] prefix, and after the
# refused push no PR is created and no plan is posted.
if [[ "$OUT" == *"gh_create_pr.sh --draft --title $(printf '%q' '[PLAN] Issue #71') --body"* ]] \
   && [[ -s "$GH_LOG11" ]] && ! grep -qE '^pr (create|comment|list)' "$GH_LOG11"; then
    pass "refused push: the hint's title is [PLAN] Issue #71, and gh ran no pr create, list or comment"
else
    fail "refused push: title or gh calls wrong: gh calls=[$(tr '\n' ';' < "$GH_LOG11" 2>/dev/null)] out=${OUT:0:1500}"
fi
# The same refused push through --print-path-only (the start-task call):
# stdout is the worktree path alone, the exit status is 0, and the warning
# and the hint went to stderr.
SB12="$SANDBOX/ws12"
make_ws_repo "$SB12"
make_refusing_origin "$SB12" "$SANDBOX/origin12.git"
ERR12="$SANDBOX/stderr12"
STDOUT12="$(cd "$SB12" && PATH="$SB12/stubbin:$PATH" "$SB12/.agent/scripts/worktree_create.sh" \
    --issue 72 --type workspace --plan-file "$PLAN11" --print-path-only 2>"$ERR12")"
RC=$?
STDERR12="$(cat "$ERR12" 2>/dev/null)"
if [[ "$RC" -eq 0 && "$STDOUT12" == "$SB12/worktrees/workspace/issue-origin12-72" \
      && "$STDERR12" == *"Push failed — skipping draft PR (non-fatal)"* \
      && "$STDERR12" == *"git push -u origin feature/issue-72"* \
      && "$STDERR12" == *"gh_create_pr.sh --draft"* ]]; then
    pass "refused push with --plan-file --print-path-only: exit 0, stdout is the worktree path, the warning on stderr"
else
    fail "refused push with --plan-file --print-path-only: rc=$RC stdout=[$STDOUT12] stderr=[${STDERR12:0:1200}]"
fi

# Issue 516 (review suggestion 2): a relative --plan-file is relative to
# the directory the script is run from (here the workspace root); on the
# success path the plan comment runs after a cd into the worktree, so the
# path must have been made absolute by then.
SB13="$SANDBOX/ws13"
make_ws_repo "$SB13"
gitq init -q --bare -b main "$SANDBOX/origin13.git"
gitq -C "$SB13" remote add origin "$SANDBOX/origin13.git"
gitq -C "$SB13" push -q origin main
gitq -C "$SB13" remote set-head origin main
GH_LOG13="$SANDBOX/gh13.log"
make_recording_gh "$SB13/stubbin" "$GH_LOG13"
mkdir -p "$SB13/notes"
printf '# Plan 73\n' > "$SB13/notes/plan 73.md"
OUT="$(cd "$SB13" && PATH="$SB13/stubbin:$PATH" "$SB13/.agent/scripts/worktree_create.sh" \
    --issue 73 --type workspace --plan-file "notes/plan 73.md" 2>&1)"
RC=$?
if [[ "$RC" -eq 0 && "$OUT" == *"Draft PR created"* && "$OUT" == *"Plan posted as PR comment"* ]] \
   && grep -qx 'comment-file readable' "$GH_LOG13" 2>/dev/null \
   && grep -qxF "pr comment https://github.com/o/r/pull/1 --body-file $SB13/notes/plan 73.md" "$GH_LOG13"; then
    pass "relative --plan-file, push succeeds: the plan comment reads the plan by its absolute path"
else
    fail "relative --plan-file, push succeeds: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG13" 2>/dev/null)] out=${OUT:0:1200}"
fi
# Git's own stdout on a successful push is shown, as it was before issue
# 516 (the push's stderr is kept only for the failure warning).
if [[ "$OUT" == *"branch 'feature/issue-73' set up to track 'origin/feature/issue-73'."* ]]; then
    pass "push succeeds: git's set-up-to-track line is shown"
else
    fail "push succeeds: git's set-up-to-track line is missing: out=${OUT:0:1200}"
fi
# The body file the draft PR got is that same body plus the signature.
if [[ "$(cat "$GH_LOG13.body" 2>/dev/null)" == $'## Summary\n\nIssue #73\n\nCloses #73\n\n---\n**Authored-By**: `'*$'`\n**Model**: `'*'`' ]]; then
    pass "push succeeds: the draft PR's body file is the Summary, the title, Closes and the signature"
else
    fail "push succeeds: the draft PR's body file is wrong: [$(cat "$GH_LOG13.body" 2>/dev/null || echo 'not saved')]"
fi

# Integrated review, PR 526: a push that fails with nothing on stderr
# gets a warning without a dangling "said:".
SB16="$SANDBOX/ws16"
make_ws_repo "$SB16"
gitq init -q --bare -b main "$SANDBOX/origin16.git"
gitq -C "$SB16" remote add origin "$SANDBOX/origin16.git"
gitq -C "$SB16" push -q origin main
gitq -C "$SB16" remote set-head origin main
OUT="$(cd "$SB16" && env PATH="$GITSTUB:$SB16/stubbin:$PATH" STUB_PUSH=silent-fail "$SB16/.agent/scripts/worktree_create.sh" \
    --issue 76 --type workspace --plan-file "$PLAN11" 2>&1)"
RC=$?
if [[ "$RC" -eq 0 && "$OUT" == *"  ⚠️  Push failed — skipping draft PR (non-fatal)."$'\n'"     Once the cause is fixed"* \
      && "$OUT" != *"said:"* ]]; then
    pass "silent push failure: the warning says the push failed, with no dangling said:"
else
    fail "silent push failure: rc=$RC out=${OUT:0:1200}"
fi

# PR 526 review: a successful push under --print-path-only (the
# start-task call): stdout is exactly the worktree path and git's tracking
# line went to stderr. The push does not inherit fd 3 (the caller's
# stdout, which --print-path-only keeps for the path), so an ssh it starts
# and leaves running cannot hold a caller's $(...) open.
ERR13="$SANDBOX/stderr13"
FDLOG13="$SANDBOX/fds13"
STDOUT13="$(cd "$SB13" && env PATH="$GITSTUB:$SB13/stubbin:$PATH" STUB_FD_LOG="$FDLOG13" \
    "$SB13/.agent/scripts/worktree_create.sh" --issue 75 --type workspace --plan-file "$PLAN11" \
    --print-path-only 2>"$ERR13")"
RC=$?
if [[ "$RC" -eq 0 && "$STDOUT13" == "$SB13/worktrees/workspace/issue-origin13-75" ]] \
   && grep -qxF "branch 'feature/issue-75' set up to track 'origin/feature/issue-75'." "$ERR13"; then
    pass "push succeeds under --print-path-only: stdout is the worktree path, git's tracking line on stderr"
else
    fail "push succeeds under --print-path-only: rc=$RC stdout=[$STDOUT13] stderr=[$(head -c 1200 "$ERR13")]"
fi
if [[ ! -d /proc/self/fd ]]; then
    echo "  SKIP: push file descriptors (no /proc)"
elif [[ -s "$FDLOG13" ]] && ! grep -qx 3 "$FDLOG13"; then
    pass "push under --print-path-only: fd 3 is not passed to git push"
else
    fail "push under --print-path-only: git push started with fds [$(tr '\n' ' ' < "$FDLOG13" 2>/dev/null)]"
fi

# PR 526 review: a remote hook that prints terminal escape sequences and
# a carriage return; the warning keeps the text without the control
# characters, and colour sequences are removed whole (no "[31m" left).
SB17="$SANDBOX/ws17"
make_ws_repo "$SB17"
make_refusing_origin "$SB17" "$SANDBOX/origin17.git"
printf '#!/bin/sh\nprintf "\\033[31mred\\033[0m alert\\r\\n" >&2\nexit 1\n' > "$SANDBOX/origin17.git/hooks/pre-receive"
OUT="$(cd "$SB17" && PATH="$SB17/stubbin:$PATH" "$SB17/.agent/scripts/worktree_create.sh" \
    --issue 78 --type workspace --plan-file "$PLAN11" 2>&1)"
RC=$?
WARN17="$(awk '/Push failed/{f=1} /Once the cause is fixed/{f=0} f' <<< "$OUT")"
if [[ "$RC" -eq 0 && "$WARN17" == *$'\n'"       remote: red alert"$'\n'* && "$WARN17" != *"[31m"* && "$WARN17" != *"[0m"* \
      && "$WARN17" != *$'\e'* && "$WARN17" != *$'\r'* ]]; then
    pass "remote hook output with control characters: shown without them, colour codes removed whole"
else
    fail "remote hook output with control characters: rc=$RC warning=[$(cat -v <<< "$WARN17")]"
fi

# PR 526 review: a remote hook that prints an invalid UTF-8 byte. GNU sed
# passes it, so a sed double plays BSD sed on the warning's last filter
# (the indent): STUB_SED=locale fails on the byte unless LC_ALL=C, as BSD
# sed does under a UTF-8 locale; STUB_SED=always fails on it in any
# locale. Either way the script reaches the hint and exits 0.
REAL_SED="$(command -v sed)"
SEDSTUB="$SANDBOX/sedstub"
mkdir -p "$SEDSTUB"
cat > "$SEDSTUB/sed" <<SED_EOF
#!/usr/bin/env bash
if [[ "\$*" == *'s/^/       /'* ]]; then
    input="\$(cat; echo x)"; input="\${input%x}"
    if printf '%s' "\$input" | LC_ALL=C grep -q \$'\\377' \
       && { [ "\${STUB_SED:-}" = always ] || [ "\${LC_ALL:-}" != C ]; }; then
        echo "sed: RE error: illegal byte sequence" >&2; exit 1
    fi
    printf '%s' "\$input" | exec "$REAL_SED" "\$@"
fi
exec "$REAL_SED" "\$@"
SED_EOF
chmod +x "$SEDSTUB/sed"
SB18="$SANDBOX/ws18"
make_ws_repo "$SB18"
make_refusing_origin "$SB18" "$SANDBOX/origin18.git"
printf '#!/bin/sh\nprintf "bad \\377 byte\\n" >&2\nexit 1\n' > "$SANDBOX/origin18.git/hooks/pre-receive"
n=0
for mode in locale always; do
    n=$((n + 1))
    OUT="$(cd "$SB18" && env PATH="$SEDSTUB:$SB18/stubbin:$PATH" STUB_SED="$mode" LANG=C.UTF-8 \
        "$SB18/.agent/scripts/worktree_create.sh" --issue "8$n" --type workspace --plan-file "$PLAN11" 2>&1)"
    RC=$?
    if [[ "$RC" -eq 0 && "$OUT" == *"Push failed"* && "$OUT" == *"gh_create_pr.sh --draft"* \
          && "$OUT" == *"To enter this worktree"* ]] \
       && { [[ "$mode" = always ]] || [[ "$OUT" == *"remote: bad "$'\377'" byte"* ]]; }; then
        pass "invalid UTF-8 byte from the remote, sed failing ($mode): the warning and hint print, exit 0"
    else
        fail "invalid UTF-8 byte from the remote, sed failing ($mode): rc=$RC out=$(cat -v <<< "${OUT:0:1200}")"
    fi
done

# Integrated review, PR 526: a relative --plan-file given from a directory
# other than the workspace root is relative to that directory (a project
# session passes the path as typed): it is found, the PR is titled [PLAN],
# and the plan comment gets the absolute path.
CALLER13="$SB13/drafts"  # in the workspace: the user-tier guard refuses a folder outside it
mkdir -p "$CALLER13/sub"
printf '# Plan 74\n' > "$CALLER13/sub/plan 74.md"
: > "$GH_LOG13"
OUT="$(cd "$CALLER13" && PATH="$SB13/stubbin:$PATH" "$SB13/.agent/scripts/worktree_create.sh" \
    --issue 74 --type workspace --plan-file "sub/plan 74.md" 2>&1)"
RC=$?
if [[ "$RC" -eq 0 && "$OUT" != *"Plan file not found"* && "$OUT" == *"Plan posted as PR comment"* ]] \
   && grep -q '^pr create --draft --title \[PLAN\] Issue #74 --body-file ' "$GH_LOG13" \
   && grep -qxF "pr comment https://github.com/o/r/pull/1 --body-file $CALLER13/sub/plan 74.md" "$GH_LOG13" \
   && grep -qx 'comment-file readable' "$GH_LOG13"; then
    pass "relative --plan-file from another directory: found there, PR titled [PLAN], comment given the absolute path"
else
    fail "relative --plan-file from another directory: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG13" 2>/dev/null)] out=${OUT:0:1200}"
fi

# Review suggestion 3: the hint's other branches. A sub-issue (its parent
# branch on origin, pushed before the hook) with a relative plan path gets
# --base and Part of, and the plan's absolute path; a skill worktree gets
# the skill body.
SB14="$SANDBOX/ws14"
make_ws_repo "$SB14"
gitq -C "$SB14" branch feature/issue-80 main
make_refusing_origin "$SB14" "$SANDBOX/origin14.git" feature/issue-80
GH_LOG14="$SANDBOX/gh14.log"
make_recording_gh "$SB14/stubbin" "$GH_LOG14"
mkdir -p "$SB14/notes"
printf '# Plan 81\n' > "$SB14/notes/plan 81.md"
OUT="$(cd "$SB14" && PATH="$SB14/stubbin:$PATH" "$SB14/.agent/scripts/worktree_create.sh" \
    --issue 81 --type workspace --parent-issue 80 --plan-file "notes/plan 81.md" 2>&1)"
RC=$?
BODY14="$(printf '%q' $'## Summary\n\nIssue #81\n\nCloses #81\nPart of #80')"
if [[ "$RC" -eq 0 \
      && "$OUT" == *"gh_create_pr.sh --draft --base feature/issue-80 --title $(printf '%q' '[PLAN] Issue #81') --body $BODY14"* \
      && "$OUT" == *"gh pr comment feature/issue-81 --body-file $(printf '%q' "$SB14/notes/plan 81.md")"* ]] \
   && ! grep -qE '^pr (create|comment)' "$GH_LOG14"; then
    pass "refused push, --parent-issue and relative plan: --base, Part of and the plan's absolute path"
else
    fail "refused push, --parent-issue and relative plan: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG14" 2>/dev/null)] out=${OUT:0:1500}"
fi
: > "$GH_LOG14"
OUT="$(cd "$SB14" && PATH="$SB14/stubbin:$PATH" "$SB14/.agent/scripts/worktree_create.sh" \
    --skill research --type workspace --plan-file "$PLAN11" 2>&1)"
RC=$?
BODY14S="$(printf '%q' $'## Summary\n\nSkill update: research\n\nAutomated update from the `research` skill.')"
if [[ "$RC" -eq 0 \
      && "$OUT" == *"git push -u origin skill/research-"* \
      && "$OUT" == *"gh_create_pr.sh --draft --title $(printf '%q' '[PLAN] Skill update: research') --body $BODY14S"* \
      && "$OUT" == *"gh pr comment skill/research-"*" --body-file $(printf '%q' "$PLAN11")"* ]] \
   && ! grep -qE '^pr (create|comment)' "$GH_LOG14"; then
    pass "refused push, --skill research: the skill title and body"
else
    fail "refused push, --skill research: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG14" 2>/dev/null)] out=${OUT:0:1500}"
fi

# Review suggestion 3: a single-repository project worktree gets -R on the
# create, list and comment lines. The project's origin is a local bare repo
# whose path ends fake_remotes/github.com/acme/demo15.git, so the slug reads
# acme/demo15.
SB15="$SANDBOX/ws15"
make_ws_repo "$SB15"
GH_LOG15="$SANDBOX/gh15.log"
make_recording_gh "$SB15/stubbin" "$GH_LOG15"
P15="$SANDBOX/proj15"
gitq init -q -b main "$P15"
gitq -C "$P15" commit -q --allow-empty -m "project init"
mkdir -p "$SANDBOX/fake_remotes/github.com/acme"
make_refusing_origin "$P15" "$SANDBOX/fake_remotes/github.com/acme/demo15.git"
printf 'demo15 single_project %s\n' "$P15" >> "$SB15/.agent/projects.local"
OUT="$(cd "$SB15" && PATH="$SB15/stubbin:$PATH" "$SB15/.agent/scripts/worktree_create.sh" \
    --issue 91 --type project --project demo15 --plan-file "$PLAN11" 2>&1)"
RC=$?
if [[ "$RC" -eq 0 \
      && "$OUT" == *"gh_create_pr.sh --draft -R acme/demo15 --title $(printf '%q' '[PLAN] Issue #91') --body "* \
      && "$OUT" == *"\`gh pr list --head feature/issue-91 -R acme/demo15\`"* \
      && "$OUT" == *"gh pr comment feature/issue-91 -R acme/demo15 --body-file $(printf '%q' "$PLAN11")"* ]] \
   && ! grep -qE '^pr (create|comment)' "$GH_LOG15"; then
    pass "refused push, single-repository project: -R on the create, list and comment lines"
else
    fail "refused push, single-repository project: rc=$RC gh calls=[$(tr '\n' ';' < "$GH_LOG15" 2>/dev/null)] out=${OUT:0:1500}"
fi

# Issue 393 review: a workspace worktree whose --workflow scaffold the
# records gate refuses is rolled back (the worktree, and the branch when the
# run made it), so a retry meets the same gate, not "Worktree already
# exists"; and a regular file where a folder above progress.md belongs is
# refused by the gate, not left for the scaffold's mkdir to fail on.
SB16="$SANDBOX/ws16"
make_ws_repo "$SB16"
mkdir -p "$SB16/.agent/workflows"
printf '# standard\n' > "$SB16/.agent/workflows/standard.md"
# main carries a regular file where issue 63's records folder belongs.
mkdir -p "$SB16/.agent/work-plans"
printf 'not a folder\n' > "$SB16/.agent/work-plans/issue-63"
gitq -C "$SB16" add -A
gitq -C "$SB16" commit -q -m "workflow template; a file at issue-63"
gitq init -q --bare -b main "$SANDBOX/origin16.git"
gitq -C "$SB16" remote add origin "$SANDBOX/origin16.git"
gitq -C "$SB16" push -q origin main
gitq -C "$SB16" remote set-head origin main
# Existing local branches: issue 61's progress.md a symlink, issue 62's
# records folder a regular file.
gitq -C "$SB16" branch feature/issue-61 main
gitq -C "$SB16" branch feature/issue-62 main
S16="$SANDBOX/seed16"
gitq -C "$SB16" worktree add -q "$S16" feature/issue-61
mkdir -p "$S16/.agent/work-plans/issue-61"
ln -s ../../../.gitignore "$S16/.agent/work-plans/issue-61/progress.md"
gitq -C "$S16" add -A
gitq -C "$S16" commit -q -m "issue 61 symlinked timeline"
gitq -C "$SB16" worktree remove --force "$S16"
gitq -C "$SB16" worktree add -q "$S16" feature/issue-62
printf 'not a folder\n' > "$S16/.agent/work-plans/issue-62"
gitq -C "$S16" add -A
gitq -C "$S16" commit -q -m "a file at issue-62"
gitq -C "$SB16" worktree remove --force "$S16"
WT16="$SB16/worktrees/workspace"
ws16_left() {  # <issue>: prints what a refused run left behind, empty when nothing
    [ -e "$WT16/issue-origin16-$1" ] && echo "dir"
    git -C "$SB16" worktree list --porcelain | grep -q "issue-origin16-$1\$" && echo "registered"
}

for attempt in first retry; do
    run_create "$SB16" "$SB16/.agent/scripts/worktree_create.sh" --issue 61 --type workspace --workflow standard
    if [[ "$RC" -ne 0 && -z "$(ws16_left 61)" && "$OUT" != *"Worktree already exists"* \
          && "$OUT" == *"issue-61/progress.md in "*" is a symlink"*"cannot be initialized: the records lookup refused"*"The worktree is rolled back."* ]] \
       && has_branch "$SB16" feature/issue-61; then
        pass "workspace --workflow, symlinked progress.md on an existing branch ($attempt): refused, worktree rolled back, branch kept"
    else
        fail "workspace --workflow, symlinked progress.md ($attempt): rc=$RC left=[$(ws16_left 61)] out=${OUT:0:1500}"
    fi
done

run_create "$SB16" "$SB16/.agent/scripts/worktree_create.sh" --issue 62 --type workspace --workflow standard
if [[ "$RC" -ne 0 && -z "$(ws16_left 62)" \
      && "$OUT" == *"issue-62 exists and is not a directory"*"The worktree is rolled back."* ]] \
   && has_branch "$SB16" feature/issue-62; then
    pass "workspace --workflow, a regular file at issue-62 on an existing branch: refused by the gate, worktree rolled back"
else
    fail "workspace --workflow, a regular file at issue-62: rc=$RC left=[$(ws16_left 62)] out=${OUT:0:1500}"
fi

run_create "$SB16" "$SB16/.agent/scripts/worktree_create.sh" --issue 63 --type workspace --workflow standard
if [[ "$RC" -ne 0 && -z "$(ws16_left 63)" \
      && "$OUT" == *"issue-63 exists and is not a directory"*"the branch 'feature/issue-63' made for it are rolled back"* ]] \
   && ! has_branch "$SB16" feature/issue-63; then
    pass "workspace --workflow, a new branch whose start carries a file at issue-63: refused, worktree and new branch rolled back"
else
    fail "workspace --workflow, a new branch with a file at issue-63: rc=$RC left=[$(ws16_left 63)] out=${OUT:0:1500}"
fi

# Remote-tracking path: feature/issue-65 exists only on origin (a file at
# issue-65 on it). The run creates the local branch from it; the gate
# refuses; the local branch the run made is deleted, origin's is left
# alone, and a retry meets the same refusal.
S16R="$SANDBOX/seed16r"
gitq -C "$SB16" worktree add -q -b feature/issue-65 "$S16R" main
printf 'not a folder\n' > "$S16R/.agent/work-plans/issue-65" 2>/dev/null \
    || { mkdir -p "$S16R/.agent/work-plans"; printf 'not a folder\n' > "$S16R/.agent/work-plans/issue-65"; }
gitq -C "$S16R" add -A
gitq -C "$S16R" commit -q -m "a file at issue-65"
gitq -C "$S16R" push -q origin feature/issue-65
REMOTE_65="$(git -C "$SB16" rev-parse feature/issue-65)"
gitq -C "$SB16" worktree remove --force "$S16R"
gitq -C "$SB16" branch -q -D feature/issue-65
gitq -C "$SB16" update-ref -d refs/remotes/origin/feature/issue-65
for attempt in first retry; do
    run_create "$SB16" "$SB16/.agent/scripts/worktree_create.sh" --issue 65 --type workspace --workflow standard
    if [[ "$RC" -ne 0 && -z "$(ws16_left 65)" && "$OUT" != *"Worktree already exists"* \
          && "$OUT" == *"Tracking remote branch 'origin/feature/issue-65'"*"issue-65 exists and is not a directory"*"the branch 'feature/issue-65' made for it are rolled back"* ]] \
       && ! has_branch "$SB16" feature/issue-65 \
       && [[ "$(git --git-dir="$SANDBOX/origin16.git" rev-parse --verify --quiet refs/heads/feature/issue-65)" = "$REMOTE_65" ]]; then
        pass "workspace --workflow, a branch only on origin ($attempt): refused, local branch deleted, origin's left alone"
    else
        fail "workspace --workflow, a branch only on origin ($attempt): rc=$RC left=[$(ws16_left 65)] out=${OUT:0:1500}"
    fi
done

run_create "$SB16" "$SB16/.agent/scripts/worktree_create.sh" --issue 64 --type workspace --workflow standard
P64="$WT16/issue-origin16-64/.agent/work-plans/issue-64/progress.md"
if [[ "$RC" -eq 0 && -f "$P64" && "$(sed -n 2p "$P64")" == "workflow: standard" ]]; then
    pass "workspace --workflow, no records on the branch: progress.md is initialized"
else
    fail "workspace --workflow, no records on the branch: rc=$RC out=${OUT:0:1500}"
fi

# Issue 728: research and inspiration-tracker take --type project, and their
# worktree is of the project's home repository (records_home_root): the
# root's own repository for a root that is one (home_repo unset), the
# repository home_repo names for a root that is not a git repository. The
# workspace repository gains no branch; the draft PR's slug (-R) is the home
# repository's. A non-git root with home_repo unset is refused naming
# home_repo, with nothing made.
SB728="$SANDBOX/ws728"
make_ws_repo "$SB728"
cp "$REAL_ROOT/.agent/scripts/worktree_remove.sh" "$SB728/.agent/scripts/"
GH_LOG728="$SANDBOX/gh728.log"
make_recording_gh "$SB728/stubbin" "$GH_LOG728"
mkdir -p "$SANDBOX/fake_remotes/github.com/acme"
# A git root (single_project), home_repo unset.
P728="$SANDBOX/proj728"
gitq init -q -b main "$P728"
gitq -C "$P728" commit -q --allow-empty -m "project init"
make_refusing_origin "$P728" "$SANDBOX/fake_remotes/github.com/acme/alpha728.git"
printf 'alpha728 single_project %s\n' "$P728" >> "$SB728/.agent/projects.local"
# A root that is not a git repository, its home repository under it, named
# by home_repo; a type of its own, whose adapter is a stub answering
# `repos` (all the home lookup asks).
R728="$SANDBOX/root728"
mkdir -p "$R728" "$SB728/.agent/project_types/hometype" "$SB728/.agent/projects.d"
: > "$SB728/.agent/project_types/hometype/adapter.sh"
gitq init -q -b main "$R728/famhome"
gitq -C "$R728/famhome" commit -q --allow-empty -m "home init"
make_refusing_origin "$R728/famhome" "$SANDBOX/fake_remotes/github.com/acme/famhome728.git"
printf 'fam728 hometype %s\n' "$R728" >> "$SB728/.agent/projects.local"
printf 'home_repo=famhome\n' > "$SB728/.agent/projects.d/fam728"
mv "$SB728/.agent/scripts/adapter" "$SB728/.agent/scripts/adapter.real"
cat > "$SB728/.agent/scripts/adapter" <<ADAPTER728
#!/usr/bin/env bash
case " \$* " in *" repos "*) echo "famhome:$R728/famhome"; exit 0 ;; esac
exec "$SB728/.agent/scripts/adapter.real" "\$@"
ADAPTER728
chmod +x "$SB728/.agent/scripts/adapter"
common_of() { (cd "$1" && cd "$(git rev-parse --git-common-dir)" && pwd -P); }

for SK728 in research inspiration-tracker; do
    run_create "$SB728" "$SB728/.agent/scripts/worktree_create.sh" \
        --skill "$SK728" --type project --project alpha728 --plan-file "$PLAN11"
    WT728="$(find "$P728/worktrees" -maxdepth 1 -type d -name "skill-alpha728-$SK728-*" 2>/dev/null | head -n1)"
    if [[ "$RC" -eq 0 && -n "$WT728" \
          && "$(common_of "$WT728")" == "$(cd "$P728/.git" && pwd -P)" \
          && "$(git -C "$WT728" branch --show-current)" == skill/"$SK728"-* \
          && "$OUT" == *"--draft -R acme/alpha728 "* ]]; then
        pass "--skill $SK728 --type project, a git root: a worktree of the root's repository, draft PR slug acme/alpha728"
    else
        fail "--skill $SK728 --type project, a git root: rc=$RC wt=${WT728:-none} out=${OUT:0:1500}"
    fi

    run_create "$SB728" "$SB728/.agent/scripts/worktree_create.sh" \
        --skill "$SK728" --type project --project fam728 --plan-file "$PLAN11"
    WT728="$(find "$R728/worktrees" -maxdepth 1 -type d -name "skill-fam728-$SK728-*" 2>/dev/null | head -n1)"
    if [[ "$RC" -eq 0 && -n "$WT728" \
          && "$(common_of "$WT728")" == "$(cd "$R728/famhome/.git" && pwd -P)" \
          && "$(git -C "$WT728" branch --show-current)" == skill/"$SK728"-* \
          && "$OUT" == *"Auto-detected repository slug: fam728"* \
          && "$OUT" == *"--draft -R acme/famhome728 "* \
          && "$OUT" == *"gh pr list --head skill/$SK728-"*" -R acme/famhome728"* \
          && ! -e "$WT728/.worktree-repos" ]]; then
        pass "--skill $SK728 --type project, a root that is not a git repository: a worktree of the home repository under the root's worktrees/, draft PR slug acme/famhome728"
    else
        fail "--skill $SK728 --type project, a non-git root: rc=$RC wt=${WT728:-none} out=${OUT:0:1500}"
    fi
    # Acceptance (issue 728): a digest committed through the worktree lands
    # in the home repository; the workspace repository gains no commit.
    WS_HEAD728="$(git -C "$SB728" rev-parse HEAD)"
    if [[ -n "$WT728" ]]; then
        mkdir -p "$WT728/.agents/workspace-context"
        printf '# Research Digest: fam728\n' > "$WT728/.agents/workspace-context/research_digest.md"
        gitq -C "$WT728" add .agents/workspace-context/research_digest.md
        gitq -C "$WT728" commit -q -m "research: a topic"
    fi
    SKB728="$(git -C "${WT728:-$SANDBOX}" branch --show-current 2>/dev/null)"
    if [[ -n "$WT728" && -n "$SKB728" \
          && "$(git -C "$R728/famhome" log -1 --format=%s "refs/heads/$SKB728" 2>/dev/null)" == "research: a topic" \
          && "$(git -C "$R728/famhome" show "refs/heads/$SKB728:.agents/workspace-context/research_digest.md" 2>/dev/null)" == "# Research Digest: fam728" \
          && "$(git -C "$SB728" rev-parse HEAD)" == "$WS_HEAD728" ]]; then
        pass "--skill $SK728, a non-git root: a digest committed in the worktree is in the home repository, not the workspace's"
    else
        fail "--skill $SK728, a non-git root: digest commit not where expected (branch ${SKB728:-none})"
    fi
    OUT="$(cd "$SB728" && PATH="$SB728/stubbin:$PATH" "$SB728/.agent/scripts/worktree_enter.sh" \
        --skill "$SK728" --type project --project fam728 --print-path 2>&1)"
    if [[ -n "$WT728" && "$OUT" == "$WT728" ]]; then
        pass "--skill $SK728, a non-git root: worktree_enter.sh --skill finds it"
    else
        fail "--skill $SK728, a non-git root: worktree_enter.sh printed ${OUT:0:600} (want ${WT728:-none})"
    fi
    OUT="$(cd "$SB728" && PATH="$SB728/stubbin:$PATH" "$SB728/.agent/scripts/worktree_remove.sh" \
        --skill "$SK728" --type project --project fam728 --force 2>&1)"; RC=$?
    if [[ "$RC" -eq 0 && -n "$WT728" && ! -e "$WT728" ]]; then
        pass "--skill $SK728, a non-git root: worktree_remove.sh --skill removes it"
    else
        fail "--skill $SK728, a non-git root: worktree_remove.sh rc=$RC out=${OUT:0:1000}"
    fi
done
if [[ -z "$(git -C "$SB728" for-each-ref --format='%(refname)' 'refs/heads/skill/')" ]]; then
    pass "project skill worktrees: the workspace repository gains no skill branch"
else
    fail "project skill worktrees: the workspace repository has $(git -C "$SB728" for-each-ref --format='%(refname:short)' 'refs/heads/skill/' | tr '\n' ' ')"
fi
# home_repo unset on a root that is not a git repository: refused naming
# home_repo, before anything is made (no worktree, no branch in the home).
rm -f "$SB728/.agent/projects.d/fam728"
HOME_BRANCHES_BEFORE="$(git -C "$R728/famhome" for-each-ref --format='%(refname)' 'refs/heads/')"
run_create "$SB728" "$SB728/.agent/scripts/worktree_create.sh" --skill research --type project --project fam728
if [[ "$RC" -ne 0 && "$OUT" == *"sets no home_repo"* && "$OUT" == *"project_setting.sh set fam728 home_repo=<repo>"* \
      && "$OUT" == *"Nothing was made."* \
      && -z "$(find "$R728/worktrees" -mindepth 1 -maxdepth 1 2>/dev/null)" \
      && "$(git -C "$R728/famhome" for-each-ref --format='%(refname)' 'refs/heads/')" == "$HOME_BRANCHES_BEFORE" ]]; then
    pass "--skill research --type project, a non-git root with home_repo unset: refused naming home_repo, nothing made"
else
    fail "--skill research --type project, home_repo unset: rc=$RC out=${OUT:0:1500}"
fi
# onboard-project stays project-only, and keeps the root's own repository:
# a non-git root is refused even with home_repo set.
printf 'home_repo=famhome\n' > "$SB728/.agent/projects.d/fam728"
run_create "$SB728" "$SB728/.agent/scripts/worktree_create.sh" --skill onboard-project --type workspace
if [[ "$RC" -ne 0 && "$OUT" == *"--skill onboard-project is for --type project worktrees, not --type workspace"* ]]; then
    pass "--skill onboard-project --type workspace: still refused"
else
    fail "--skill onboard-project --type workspace: rc=$RC out=${OUT:0:800}"
fi
run_create "$SB728" "$SB728/.agent/scripts/worktree_create.sh" --skill onboard-project --type project --project fam728
if [[ "$RC" -ne 0 && "$OUT" == *"is not the top of one"* \
      && -z "$(find "$R728/worktrees" -mindepth 1 -maxdepth 1 2>/dev/null)" ]]; then
    pass "--skill onboard-project, a non-git root with home_repo set: refused (the root's own repository only)"
else
    fail "--skill onboard-project, a non-git root: rc=$RC out=${OUT:0:800}"
fi
# A git root with its own origin whose home_repo names another repository
# (famhome, nested under it with an origin of its own): the research
# worktree is of the home repository, not the root's, and its draft PR
# targets the home's slug.
G728="$SANDBOX/gitroot728"
gitq init -q -b main "$G728"
gitq -C "$G728" commit -q --allow-empty -m "root init"
make_refusing_origin "$G728" "$SANDBOX/fake_remotes/github.com/acme/gitroot728.git"
gitq init -q -b main "$G728/famhome"
gitq -C "$G728/famhome" commit -q --allow-empty -m "home init"
make_refusing_origin "$G728/famhome" "$SANDBOX/fake_remotes/github.com/acme/gitroothome728.git"
printf 'famhome/\nworktrees/\n' > "$G728/.git/info/exclude"
printf 'gfam728 hometype %s\n' "$G728" >> "$SB728/.agent/projects.local"
printf 'home_repo=famhome\n' > "$SB728/.agent/projects.d/gfam728"
cat > "$SB728/.agent/scripts/adapter" <<ADAPTER728G
#!/usr/bin/env bash
case " \$* " in
    *" --project gfam728 "*" repos "*) echo "famhome:$G728/famhome"; exit 0 ;;
    *" repos "*) echo "famhome:$R728/famhome"; exit 0 ;;
esac
exec "$SB728/.agent/scripts/adapter.real" "\$@"
ADAPTER728G
chmod +x "$SB728/.agent/scripts/adapter"
run_create "$SB728" "$SB728/.agent/scripts/worktree_create.sh" \
    --skill research --type project --project gfam728 --plan-file "$PLAN11"
WT728="$(find "$G728/worktrees" -maxdepth 1 -type d -name "skill-gfam728-research-*" 2>/dev/null | head -n1)"
if [[ "$RC" -eq 0 && -n "$WT728" \
      && "$(common_of "$WT728")" == "$(cd "$G728/famhome/.git" && pwd -P)" \
      && "$OUT" == *"--draft -R acme/gitroothome728 "* \
      && -z "$(git -C "$G728" for-each-ref --format='%(refname)' 'refs/heads/skill/')" ]]; then
    pass "--skill research --type project, a git root whose home_repo names another repository: a worktree of the home repository, draft PR slug acme/gitroothome728"
else
    fail "--skill research, a git root with another home: rc=$RC wt=${WT728:-none} out=${OUT:0:1500}"
fi

echo
echo "=== Backport worktrees are skipped by every lookup by issue number (issue 520, lookup sweep rows 1-4) ==="
# A synthetic repository with worktrees under worktrees/workspace: issue 12's
# ordinary one, issue 12's backport to base v1-12 (its directory name ends
# in -12 too), and issue 5's backport to v1-12. The lookups decide by state
# (branch or manifest header), never by name.
BPW="$SANDBOX/bpw"
gitq init -q -b main "$BPW"
gitq -C "$BPW" commit -q --allow-empty -m init
mkdir -p "$BPW/worktrees/workspace"
bp_lookup() {  # <fn> <args...> -- run a helper from _worktree_helpers.sh in a subshell
    (
        # shellcheck source=/dev/null
        source "$SB/.agent/scripts/_worktree_helpers.sh" >/dev/null 2>&1
        "$@" 2>/dev/null
    )
}
gitq -C "$BPW" worktree add -q -b feature/issue-12-backport-v1-12 "$BPW/worktrees/workspace/issue-bpw-12-backport-v1-12"
gitq -C "$BPW" worktree add -q -b feature/issue-5-backport-v1-12 "$BPW/worktrees/workspace/issue-bpw-5-backport-v1-12"
out="$(bp_lookup find_worktree_by_issue "$BPW/worktrees/workspace" 12 bpw)"
[[ -z "$out" ]] \
    && pass "lookup: issue 12 with only its backport (base v1-12) open finds no worktree" \
    || fail "lookup: issue 12, backport only, found '$out'"
gitq -C "$BPW" worktree add -q -b feature/issue-12 "$BPW/worktrees/workspace/issue-bpw-12"
out="$(bp_lookup find_worktree_by_issue "$BPW/worktrees/workspace" 12 bpw)"
[[ "$out" == "$BPW/worktrees/workspace/issue-bpw-12" ]] \
    && pass "lookup: issue 12 with its backport open beside it finds the ordinary worktree" \
    || fail "lookup: issue 12 beside its backport found '$out'"
out="$(bp_lookup find_worktree "$BPW/worktrees/workspace" 12 "")"
[[ "$out" == "$BPW/worktrees/workspace/issue-bpw-12" ]] \
    && pass "lookup: find_worktree 12 skips the backport worktree too" \
    || fail "lookup: find_worktree 12 found '$out'"
out="$(bp_lookup find_backport_worktree "$BPW/worktrees/workspace" 12 v1-12)"
[[ "$out" == "$BPW/worktrees/workspace/issue-bpw-12-backport-v1-12" ]] \
    && pass "lookup: find_backport_worktree 12 v1-12 finds issue 12's backport, not issue 5's" \
    || fail "lookup: find_backport_worktree found '$out'"
out="$(bp_lookup find_backport_worktree "$BPW/worktrees/workspace" 5 v1-12)"
[[ "$out" == "$BPW/worktrees/workspace/issue-bpw-5-backport-v1-12" ]] \
    && pass "lookup: issue 5's backport to v1-12 is issue 5's" \
    || fail "lookup: issue 5's backport found '$out'"
# A repository slug that contains "backport" is not taken for a backport:
# the state decides, not the name.
gitq -C "$BPW" worktree add -q -b feature/issue-31 "$BPW/worktrees/workspace/issue-my-backport-tool-31"
out="$(bp_lookup find_worktree_by_issue "$BPW/worktrees/workspace" 31 my-backport-tool)"
[[ "$out" == "$BPW/worktrees/workspace/issue-my-backport-tool-31" ]] \
    && pass "lookup: an ordinary worktree whose slug holds 'backport' is found (decided by its branch)" \
    || fail "lookup: slug with backport found '$out'"
# Two repositories' backports of the same issue number, to bases that
# differ only in case: the qualified issue is matched before the case, so
# the other repository's Release worktree is no clash for release.
CFB="$SANDBOX/casefold"
mkdir -p "$CFB/issue-pkg_a-12-backport-release" "$CFB/issue-pkg_b-12-backport-release"
printf '# project=demo issue=owner/pkg_a#12 layer=l1 base=Release backport=Release\n' > "$CFB/issue-pkg_a-12-backport-release/.worktree-repos"
printf '# project=demo issue=owner/pkg_b#12 layer=l1 base=release backport=release\n' > "$CFB/issue-pkg_b-12-backport-release/.worktree-repos"
out="$(bp_lookup find_backport_worktree "$CFB" 'owner/pkg_b#12' release; echo "rc=$?")"
[[ "$out" == "$CFB/issue-pkg_b-12-backport-release"$'\n'"rc=0" ]] \
    && pass "lookup: owner/pkg_b#12 release is found beside owner/pkg_a#12's Release backport (issue matched before case)" \
    || fail "lookup: qualified backport beside another repository's case-folded base: '$out'"
out="$( (source "$SB/.agent/scripts/_worktree_helpers.sh" >/dev/null 2>&1; find_backport_worktree "$CFB" 'owner/pkg_a#12' release 2>&1); echo "rc=$?")"
[[ "$out" == *"for base 'Release'"*"only in case"*"rc=1" ]] \
    && pass "lookup: owner/pkg_a#12 release beside its own Release backport is still refused, naming Release" \
    || fail "lookup: same-repository case clash: '$out'"
# worktree_enter's current-top fallback is tested in test_backport.sh (it
# needs a registered workspace).
# Package header: backport= marks the backport; a mismatch with base= is refused.
mkdir -p "$SANDBOX/pkghdr/a" "$SANDBOX/pkghdr/b" "$SANDBOX/pkghdr/c"
printf '# project=demo issue=owner/pkg_a#12 layer=l1 base=jazzy backport=jazzy\n' > "$SANDBOX/pkghdr/a/.worktree-repos"
printf '# project=demo issue=owner/pkg_a#12 layer=l1 base=jazzy\n' > "$SANDBOX/pkghdr/b/.worktree-repos"
printf '# project=demo issue=owner/pkg_a#12 layer=l1 base=humble backport=jazzy\n' > "$SANDBOX/pkghdr/c/.worktree-repos"
ra="$(bp_lookup wt_backport_base_of "$SANDBOX/pkghdr/a"; echo "rc=$?")"
rb="$(bp_lookup wt_backport_base_of "$SANDBOX/pkghdr/b"; echo "rc=$?")"
rc_="$(bp_lookup wt_backport_base_of "$SANDBOX/pkghdr/c"; echo "rc=$?")"
[[ "$ra" == $'jazzy\nrc=0' && "$rb" == "rc=1" && "$rc_" == "rc=2" ]] \
    && pass "header: backport= marks a package backport (base=jazzy alone does not); backport= differing from base= is refused" \
    || fail "header: a='$ra' b='$rb' c='$rc_'"

echo
echo "=== Summary ==="
echo "  PASS: $PASS"
echo "  FAIL: $FAIL"
[[ "$FAIL" -gt 0 ]] && exit 1
exit 0
