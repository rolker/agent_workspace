#!/usr/bin/env bash
# Tests for the records fallback (issue 520): records_ref_file in
# _resolve_work_plans_dir.sh and its wrapper records_ref_file.sh.
#
# Fixture: a bare origin (under fake_remotes/github.com/, which
# extract_gh_slug reads as a GitHub repository, so issue_repo.sh answers
# with no gh call) with branches main (issue 10's records), rolling (issue
# 20's), stable (an older issue 20 timeline) and jazzy (no records); a clone
# checked out on jazzy; a stub gh on PATH that logs its calls. A second,
# plain origin names no GitHub repository.
#
# Run: bash .agent/scripts/tests/test_records_ref_fallback.sh
#
# Selection declaration for run_script_tests.sh --files (issue #465): rs_make
# copies the project types into the sandbox and no script run here names a
# file of them, so one file of each type stands for the copy.
# covers: .agent/project_types/ros2_colcon/registration.conf
# covers: .agent/project_types/single_project/registration.conf

# shellcheck disable=SC1090 # the helper is the sandbox copy, sourced in subshells

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/_records_sandbox.sh"
RS_WS="$(rs_make)" || exit 1
S="$RS_WS/.agent/scripts"
HELPER="$S/_resolve_work_plans_dir.sh"
WRAP="$S/records_ref_file.sh"

PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <command...>
    local label="$1"; shift
    if "$@"; then pass "$label"; else fail "$label"; fi
}

T="$(mktemp -d -p "$RS_ROOT")"
T="$(cd "$T" && pwd -P)"
unset GH_REPO GH_HOST
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export WT_FETCH_TIMEOUT=20

# ---- stub gh ----
mkdir -p "$T/bin"
cat > "$T/bin/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_STUB_LOG"
[ -n "${GH_STUB_SLEEP:-}" ] && sleep "$GH_STUB_SLEEP"
[ -n "${GH_STUB_ERR:-}" ] && { echo "$GH_STUB_ERR" >&2; exit 1; }
# gh repo view: the repository gh resolves here (GH_STUB_REPO).
[ "${1:-}" = repo ] && [ "${2:-}" = view ] && { echo "${GH_STUB_REPO:-}"; exit 0; }
cat "$GH_STUB_JSON"
# GH_STUB_EXIT: gh api graphql prints GitHub's body and exits 1 when the
# body carries errors.
exit "${GH_STUB_EXIT:-0}"
STUB
chmod +x "$T/bin/gh"
export PATH="$T/bin:$PATH"
export GH_STUB_LOG="$T/gh.log" GH_STUB_JSON="$T/gh.json"
: > "$GH_STUB_LOG"
echo '{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"pageInfo":{"hasNextPage":false},"nodes":[]}}}}}' > "$GH_STUB_JSON"

# ---- origin ----
ORIGIN="$T/fake_remotes/github.com/acme/lib.git"
mkdir -p "$(dirname "$ORIGIN")"
git init -q --bare -b main "$ORIGIN"
SEED="$T/seed"
git clone -q "$ORIGIN" "$SEED" 2>/dev/null
git -C "$SEED" checkout -q -b main
echo code > "$SEED/code.txt"
git -C "$SEED" add -A && git -C "$SEED" commit -q -m base
git -C "$SEED" branch jazzy
mkdir -p "$SEED/.agent/work-plans/issue-10"
printf '# Issue 10 timeline on main\n' > "$SEED/.agent/work-plans/issue-10/progress.md"
git -C "$SEED" add -A && git -C "$SEED" commit -q -m "issue 10 records"
git -C "$SEED" checkout -q -b rolling jazzy
mkdir -p "$SEED/.agent/work-plans/issue-20"
printf '# Issue 20 timeline on rolling v1\n' > "$SEED/.agent/work-plans/issue-20/progress.md"
git -C "$SEED" add -A && git -C "$SEED" commit -q -m "issue 20 records"
git -C "$SEED" checkout -q -b stable jazzy
mkdir -p "$SEED/.agent/work-plans/issue-20"
printf '# Issue 20 timeline on stable\n' > "$SEED/.agent/work-plans/issue-20/progress.md"
git -C "$SEED" add -A && git -C "$SEED" commit -q -m "issue 20 records, stable"
git -C "$SEED" push -q origin main jazzy rolling stable 2>/dev/null
git -C "$ORIGIN" symbolic-ref HEAD refs/heads/main

# The checkout a backport would run in: jazzy, no records folder.
WK="$T/wk"
git clone -q -b jazzy "$ORIGIN" "$WK" 2>/dev/null

# Stale origin/rolling: origin moves on after the clone fetched it.
git -C "$SEED" checkout -q rolling
printf '# Issue 20 timeline on rolling v2\n' > "$SEED/.agent/work-plans/issue-20/progress.md"
git -C "$SEED" commit -q -am "issue 20 records v2"
git -C "$SEED" push -q origin rolling 2>/dev/null
STALE_BEFORE=$(git -C "$WK" show refs/remotes/origin/rolling:.agent/work-plans/issue-20/progress.md)

pr_json() {  # the stub's answer, GitHub's closing pull requests of the issue:
    # lines "<number> <base> <mergedAt, or - when not merged> <owner/repo>";
    # PR_MORE=true says GitHub has a further page
    local first=1 n b m r merged
    {
        printf '{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"pageInfo":{"hasNextPage":%s},"nodes":[' "${PR_MORE:-false}"
        while read -r n b m r; do
            [ -z "$n" ] && continue
            [ "$first" = 1 ] || printf ','
            first=0
            merged=true
            [ "$m" = - ] && { merged=false; m=""; }
            printf '{"number":%s,"baseRefName":"%s","merged":%s,"mergedAt":"%s","repository":{"nameWithOwner":"%s"}}' "$n" "$b" "$merged" "$m" "$r"
        done
        printf ']}}}}}\n'
    } > "$GH_STUB_JSON"
}

run_rrf() {  # <into> <args...>: records_ref_file from $WK; sets OUT ERR RC
    local into="$1"; shift
    RC=0
    OUT=$(cd "$WK" && source "$HELPER" && records_ref_file "$@" --into "$into" 2>"$T/err") || RC=$?
    ERR=$(cat "$T/err")
}

newdir() { mktemp -d -p "$T"; }

echo "=== records_ref_file (issue 520) ==="

# ---- local hit: nothing fetched ----
echo "TEST: the checkout has the file"
D=$(newdir)
git -C "$SEED" checkout -q main
RC=0
OUT=$(cd "$SEED" && git remote set-url origin "$T/nowhere.git" && source "$HELPER" && records_ref_file 10 progress --into "$D" 2>"$T/err") || RC=$?
git -C "$SEED" remote set-url origin "$ORIGIN"
check "local hit exits 0 with origin unreachable (nothing fetched)" [ "$RC" = 0 ]
check "local hit prints local<TAB><path>" [ "$OUT" = "$(printf 'local\t%s' "$SEED/.agent/work-plans/issue-10/progress.md")" ]
check "local hit copies nothing" [ -z "$(ls -A "$D")" ]

# ---- found on the default branch ----
echo "TEST: found on origin's default branch"
D=$(newdir)
: > "$GH_STUB_LOG"
run_rrf "$D" 10 progress
COPY="$D/.agent/work-plans/issue-10/progress.md"
check "exit 0" [ "$RC" = 0 ]
check "prints origin/main<TAB><copy>" [ "$OUT" = "$(printf 'origin/main\t%s' "$COPY")" ]
check "copy has main's content" grep -q "Issue 10 timeline on main" "$COPY"
mode_of() { python3 -c 'import os, sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o777)[2:])' "$1"; }
check "copy is read-only (0444)" [ "$(mode_of "$COPY")" = 444 ]
check "marker is read-only (0444)" [ "$(mode_of "$D/.agent/records-ref")" = 444 ]
check "marker names the issue, repository and ref" grep -q "^issue=10 repo=acme/lib ref=origin/main commit=[0-9a-f]\{40\}$" "$D/.agent/records-ref"
check "gh not asked when the default branch has it" [ ! -s "$GH_STUB_LOG" ]

# ---- found via the merged pull request's base; stale ref refreshed ----
echo "TEST: found at the newest merged pull request's base"
D=$(newdir)
: > "$GH_STUB_LOG"
pr_json <<'EOF'
5 stable 2026-01-01T00:00:00Z acme/lib
6 rolling 2026-02-01T00:00:00Z acme/lib
7 other 2026-03-01T00:00:00Z acme/other
EOF
run_rrf "$D" 20 progress
COPY="$D/.agent/work-plans/issue-20/progress.md"
check "exit 0" [ "$RC" = 0 ]
check "prints origin/rolling (newest merged PR closing 20; a newer one of another repository ignored)" \
    [ "$OUT" = "$(printf 'origin/rolling\t%s' "$COPY")" ]
check "the clone's origin/rolling was stale (v1) before the lookup" grep -q "rolling v1" <<<"$STALE_BEFORE"
check "the stale origin/rolling was refreshed (v2 read)" grep -q "rolling v2" "$COPY"
check "gh asked for the repository issue_repo.sh names" grep -q -- "owner=acme -f name=lib -F number=20" "$GH_STUB_LOG"
check "gh asked the issue for its closing pull requests, not a text search" \
    bash -c 'grep -q "api graphql.*closedByPullRequestsReferences" "$1" && ! grep -q -- "--search" "$1"' _ "$GH_STUB_LOG"

D=$(newdir)
pr_json <<'EOF'
5 stable 2026-04-01T00:00:00Z acme/lib
6 rolling 2026-02-01T00:00:00Z acme/lib
EOF
run_rrf "$D" 20 progress
check "with stable merged later, stable wins" [ "${OUT%%$'\t'*}" = "origin/stable" ]

D=$(newdir)
pr_json <<'EOF'
7 rolling - acme/lib
EOF
run_rrf "$D" 20 progress
check "a closing pull request that was closed unmerged is ignored: exit 3" [ "$RC" = 3 ]
check "exit 3 says no merged pull request closes it" grep -q "no merged pull request" <<<"$ERR"

D=$(newdir)
PR_MORE=true pr_json <<'EOF'
6 rolling 2026-02-01T00:00:00Z acme/lib
EOF
run_rrf "$D" 20 progress
check "GitHub has a further page of closing pull requests: exit 4, not a guess" [ "$RC" = 4 ]
check "exit 4 says the list was not read whole" grep -q "more than 100 pull requests" <<<"$ERR"

# ---- only the branches needed are fetched, by name ----
echo "TEST: the fetch takes only the default branch and the base, by name"
SB="$T/wk-single"
git clone -q --single-branch -b jazzy "$ORIGIN" "$SB" 2>/dev/null
D=$(newdir)
pr_json <<'EOF'
6 rolling 2026-02-01T00:00:00Z acme/lib
EOF
RC=0
OUT=$(cd "$SB" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
check "single-branch clone: found at origin/rolling (exit 0)" [ "$RC:${OUT%%$'\t'*}" = "0:origin/rolling" ]
check "single-branch clone: the copy is rolling's newest (v2)" grep -q "rolling v2" "$D/.agent/work-plans/issue-20/progress.md"
check "single-branch clone: its refspec is kept (no origin/main, origin/rolling or origin/stable made)" \
    [ -z "$(git -C "$SB" for-each-ref --format='%(refname)' refs/remotes/origin/main refs/remotes/origin/rolling refs/remotes/origin/stable)" ]
SBT=$(git -C "$WK" for-each-ref --format='%(refname)' refs/remotes/origin/)
D=$(newdir)
run_rrf "$D" 10 progress
check "a default-branch hit leaves the clone's remote-tracking refs as they were" \
    [ "$(git -C "$WK" for-each-ref --format='%(refname)' refs/remotes/origin/)" = "$SBT" ]

echo "TEST: a base branch deleted on origin is gone, even with a stale origin/<base>"
git -C "$SEED" checkout -q -b doomed jazzy
mkdir -p "$SEED/.agent/work-plans/issue-30"
printf '# Issue 30 timeline on doomed\n' > "$SEED/.agent/work-plans/issue-30/progress.md"
git -C "$SEED" add -A && git -C "$SEED" commit -q -m "issue 30 records"
git -C "$SEED" push -q origin doomed 2>/dev/null
git -C "$WK" fetch -q origin 2>/dev/null
git -C "$SEED" push -q origin --delete doomed 2>/dev/null
check "the clone still holds a stale origin/doomed" git -C "$WK" show-ref --verify --quiet refs/remotes/origin/doomed
D=$(newdir)
pr_json <<'EOF'
8 doomed 2026-02-01T00:00:00Z acme/lib
EOF
run_rrf "$D" 30 progress
check "deleted base: exit 3, not a copy from the stale ref" [ "$RC" = 3 ]
check "deleted base: says origin has no such branch" grep -q "origin has no branch 'doomed'" <<<"$ERR"
check "deleted base: nothing copied" [ ! -e "$D/.agent" ]

echo "TEST: an origin with no default branch is refused before any fetch"
NOHEAD="$T/fake_remotes/github.com/acme/nohead.git"
git clone -q --bare "$ORIGIN" "$NOHEAD" 2>/dev/null
WK3="$T/wk3"
git clone -q -b jazzy "$NOHEAD" "$WK3" 2>/dev/null
git -C "$NOHEAD" symbolic-ref HEAD refs/heads/no-such-branch
D=$(newdir)
RC=0
OUT=$(cd "$WK3" && source "$HELPER" && records_ref_file 10 progress --into "$D" 2>"$T/err") || RC=$?
ERR=$(cat "$T/err")
check "no HEAD: exit 4" [ "$RC" = 4 ]
check "no HEAD: says origin names no default branch" grep -q "names no default branch" <<<"$ERR"
check "no HEAD: nothing was fetched (no FETCH_HEAD)" [ ! -e "$WK3/.git/FETCH_HEAD" ]

# ---- not on any ref: a normal outcome ----
echo "TEST: not on any ref"
D=$(newdir)
pr_json </dev/null
run_rrf "$D" 99 progress
check "exit 3" [ "$RC" = 3 ]
check "names the refs tried" grep -q "origin/main" <<<"$ERR"
check "prints nothing on stdout" [ -z "$OUT" ]
check "copies nothing" [ ! -e "$D/.agent" ]

# ---- no GitHub repository: exit 3, gh not asked ----
echo "TEST: an origin that names no GitHub repository"
PLAIN="$T/plain/lib.git"
mkdir -p "$T/plain"
git clone -q --bare "$ORIGIN" "$PLAIN" 2>/dev/null
WK2="$T/wk2"
git clone -q -b jazzy "$PLAIN" "$WK2" 2>/dev/null
D=$(newdir)
: > "$GH_STUB_LOG"
RC=0
OUT=$(cd "$WK2" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
ERR=$(cat "$T/err")
check "exit 3" [ "$RC" = 3 ]
check "says only the default branch was searched" grep -q "names no GitHub repository" <<<"$ERR"
check "gh not asked" [ ! -s "$GH_STUB_LOG" ]
D=$(newdir)
RC=0
OUT=$(cd "$WK2" && source "$HELPER" && records_ref_file 10 progress --into "$D" 2>/dev/null) || RC=$?
check "the default branch is still read with no GitHub repository" [ "$RC:${OUT%%$'\t'*}" = "0:origin/main" ]
PLAIN_BIND="origin-$(printf '%s' "$(git -C "$WK2" remote get-url origin)" | sha256sum | cut -d' ' -f1)"
check "no GitHub repository: the marker binds the copy to origin (repo=origin-<SHA-256 of its URL>)" grep -q "^issue=10 repo=$PLAIN_BIND ref=origin/main commit=" "$D/.agent/records-ref"
PLAIN_COPY="$D/.agent/work-plans/issue-10/progress.md"

echo "TEST: no SHA-256 tool: exit 4, nothing written (not a copy bound to none)"
# A PATH of links to every command on PATH but sha256sum and shasum.
NOSHA="$T/nosha-bin"
mkdir -p "$NOSHA"
IFS=: read -ra _pdirs <<< "$PATH"
for _pd in "${_pdirs[@]}"; do
    [ -d "$_pd" ] || continue
    for _f in "$_pd"/*; do
        _n="${_f##*/}"
        case "$_n" in sha256sum|shasum) continue ;; esac
        [ -x "$_f" ] && [ ! -e "$NOSHA/$_n" ] && ln -s "$_f" "$NOSHA/$_n"
    done
done
check "fixture: no SHA-256 tool on the reduced PATH" \
    bash -c 'PATH="$1"; ! command -v sha256sum && ! command -v shasum' _ "$NOSHA"
D=$(newdir)
RC=0
OUT=$(cd "$WK2" && PATH="$NOSHA" && source "$HELPER" && records_ref_file 10 progress --into "$D" 2>"$T/err") || RC=$?
ERR=$(cat "$T/err")
check "no SHA-256 tool: exit 4" [ "$RC" = 4 ]
check "no SHA-256 tool: names the missing tools" grep -q "sha256sum nor shasum" <<<"$ERR"
check "no SHA-256 tool: prints nothing on stdout" [ -z "$OUT" ]
check "no SHA-256 tool: writes nothing (no copy, no marker)" [ ! -e "$D/.agent" ]

# ---- a package worktree whose issue checkout's origin is a fork ----
echo "TEST: origin is a fork of the repository that owns the issue"
FORK="$T/fake_remotes/github.com/fork/lib.git"
git clone -q --bare "$ORIGIN" "$FORK" 2>/dev/null
PKGF="$T/pkgfork"
mkdir -p "$PKGF"
git clone -q -b jazzy "$FORK" "$PKGF/lib" 2>/dev/null
git -C "$PKGF/lib" checkout -q -b feature/issue-20
printf '# worktree-repos issue=acme/lib#20 base=main\norigin\tlib\tfeature/issue-20\n' > "$PKGF/.worktree-repos"
# gh resolves acme/lib there, as after `gh repo set-default acme/lib`.
export GH_STUB_REPO=acme/lib
check "fixture: issue_repo.sh names the manifest's acme/lib there" \
    [ "$(cd "$PKGF/lib" && bash "$S/issue_repo.sh" 20 2>/dev/null)" = "acme/lib" ]
pr_json <<'EOF'
6 rolling 2026-02-01T00:00:00Z acme/lib
EOF
: > "$GH_STUB_LOG"
D=$(newdir)
RC=0
OUT=$(cd "$PKGF/lib" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
ERR=$(cat "$T/err")
check "fork origin: refused (1), not a copy of the fork's branch" [ "$RC" = 1 ]
check "fork origin: names both repositories" bash -c 'grep -q "belongs to acme/lib" <<<"$1" && grep -q "is fork/lib" <<<"$1"' _ "$ERR"
check "fork origin: nothing copied" [ ! -e "$D/.agent" ]
check "fork origin: gh asked only which repository this is (no pull request lookup)" \
    bash -c '[ "$(cut -d" " -f1-2 "$1" | sort -u)" = "repo view" ]' _ "$GH_STUB_LOG"
check "fork origin: nothing fetched" [ ! -e "$PKGF/lib/.git/FETCH_HEAD" ]
D=$(newdir)
RC=0
(cd "$PKGF/lib" && source "$HELPER" && GH_STUB_REPO=fork/lib records_ref_file 20 progress --into "$D" >/dev/null 2>&1) || RC=$?
check "fork origin, gh resolving the fork: refused (1) through issue_repo.sh" [ "$RC" = 1 ]
unset GH_STUB_REPO

# ---- issue_repo.sh cannot ask gh (exit 5): nothing read, exit 4 ----
echo "TEST: gh must be asked for the repository and cannot answer"
WK5="$T/wk5"
git clone -q -b jazzy "$ORIGIN" "$WK5" 2>/dev/null
git -C "$WK5" remote add upstream "$T/fake_remotes/github.com/other/lib.git"
check "fixture: issue_repo.sh exits 5 there" \
    bash -c 'cd "$1" && GH_STUB_ERR="not logged in" bash "$2" 20 >/dev/null 2>&1; [ $? = 5 ]' _ "$WK5" "$S/issue_repo.sh"
D=$(newdir)
RC=0
OUT=$(cd "$WK5" && source "$HELPER" && GH_STUB_ERR="not logged in" records_ref_file 10 progress --into "$D" 2>"$T/err") || RC=$?
check "issue_repo.sh exit 5: exit 4 even for a file on the default branch (origin may be a fork)" [ "$RC" = 4 ]
check "issue_repo.sh exit 5: nothing copied" [ ! -e "$D/.agent" ]
check "issue_repo.sh exit 5: nothing fetched" [ ! -e "$WK5/.git/FETCH_HEAD" ]
check "issue_repo.sh exit 5: says GitHub could not be asked and origin may be a fork's" \
    bash -c 'grep -q "GitHub could not be asked which repository owns issue #10" "$1" && grep -q "may be a fork" "$1"' _ "$T/err"
D=$(newdir)
RC=0
(cd "$WK5" && source "$HELPER" && WT_FETCH_TIMEOUT=1 GH_STUB_SLEEP=8 records_ref_file 10 progress --into "$D" >/dev/null 2>"$T/err") || RC=$?
check "issue_repo.sh's gh hanging: bounded, exit 4" [ "$RC" = 4 ]
check "issue_repo.sh's gh hanging: says it timed out" grep -q "timed out" "$T/err"
check "issue_repo.sh's gh hanging: nothing fetched" [ ! -e "$WK5/.git/FETCH_HEAD" ]

# ---- the base is the default branch ----
echo "TEST: the newest merged pull request's base is the default branch"
pr_json <<'EOF'
6 main 2026-02-01T00:00:00Z acme/lib
EOF
D=$(newdir)
run_rrf "$D" 20 progress
check "base = default branch: exit 3" [ "$RC" = 3 ]
check "base = default branch: says it is the base of its newest merged pull request" grep -q "the base of its newest merged pull request" <<<"$ERR"

# ---- unreachable: loud, exit 4 ----
echo "TEST: origin or GitHub cannot be asked"
D=$(newdir)
git -C "$WK" remote set-url origin "$T/fake_remotes/github.com/acme/gone.git"
run_rrf "$D" 20 progress
git -C "$WK" remote set-url origin "$ORIGIN"
check "unreachable origin: exit 4" [ "$RC" = 4 ]
check "names the remote" grep -q "gone.git" <<<"$ERR"
D=$(newdir)
RC=0
GH_STUB_ERR="error connecting to api.github.com" run_rrf "$D" 20 progress
check "gh failing: exit 4, not 3" [ "$RC" = 4 ]
check "quotes gh's error" grep -q "error connecting" <<<"$ERR"
D=$(newdir)
echo 'not json' > "$GH_STUB_JSON"
run_rrf "$D" 20 progress
check "gh printing no JSON: exit 4" [ "$RC" = 4 ]
for shape in 'null' '[]' '{"message":"API rate limit exceeded"}' '"text"' '{"data":{"repository":{"issue":null}}}' \
    '{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"pageInfo":{"hasNextPage":false},"nodes":null}}}}}' \
    '{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"pageInfo":{"hasNextPage":false},"nodes":[{}]}}}}}' \
    '{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"pageInfo":{"hasNextPage":null},"nodes":[]}}}}}' \
    '{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"pageInfo":{"hasNextPage":"false"},"nodes":[]}}}}}' \
    '{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"pageInfo":{"hasNextPage":false},"nodes":[{"number":6,"baseRefName":"rolling","merged":"true","mergedAt":null,"repository":{"nameWithOwner":"acme/lib"}}]}}}}}'; do
    D=$(newdir)
    printf '%s\n' "$shape" > "$GH_STUB_JSON"
    run_rrf "$D" 20 progress
    check "gh answering JSON of another shape ($shape): exit 4, not 3" [ "$RC" = 4 ]
done
pr_json </dev/null

# ---- GitHub answers NOT_FOUND for the issue: a definite "no such issue" ----
echo "TEST: GitHub NOT_FOUND for the issue is exit 3; anything else stays exit 4"
nf_issue='{"data":{"repository":{"nameWithOwner":"acme/lib","issue":null}},"errors":[{"type":"NOT_FOUND","path":["repository","issue"],"locations":[{"line":1,"column":90}],"message":"Could not resolve to an Issue with the number of 20."}]}'
D=$(newdir)
printf '%s\n' "$nf_issue" > "$GH_STUB_JSON"
GH_STUB_EXIT=1 run_rrf "$D" 20 progress
check "issue-level NOT_FOUND (gh exit 1): exit 3" [ "$RC" = 3 ]
check "issue-level NOT_FOUND: says GitHub has no such issue" grep -q "GitHub has no issue #20 in acme/lib" <<<"$ERR"
check "issue-level NOT_FOUND: nothing copied" [ ! -e "$D/.agent" ]
D=$(newdir)
printf '%s\n' "${nf_issue/acme\/lib/ACME\/Lib}" > "$GH_STUB_JSON"
GH_STUB_EXIT=1 run_rrf "$D" 20 progress
check "issue-level NOT_FOUND, repository named in another case: exit 3" [ "$RC" = 3 ]
for gexit in 0 2; do
    D=$(newdir)
    printf '%s\n' "$nf_issue" > "$GH_STUB_JSON"
    GH_STUB_EXIT=$gexit run_rrf "$D" 20 progress
    check "the issue-level NOT_FOUND body with gh exit $gexit (not 1): exit 4, not 3" [ "$RC" = 4 ]
done
for shape in \
    '{"data":{"repository":null},"errors":[{"type":"NOT_FOUND","path":["repository"],"message":"Could not resolve to a Repository"}]}' \
    '{"data":{"repository":{"nameWithOwner":"acme/other","issue":null}},"errors":[{"type":"NOT_FOUND","path":["repository","issue"]}]}' \
    '{"data":{"repository":{"issue":null}},"errors":[{"type":"NOT_FOUND","path":["repository","issue"]}]}' \
    '{"data":{"repository":{"nameWithOwner":"acme/lib","issue":null}},"errors":[{"type":"NOT_FOUND","path":["repository","issue"]},{"type":"RATE_LIMITED","path":null}]}' \
    '{"data":{"repository":{"nameWithOwner":"acme/lib","issue":null}},"errors":[{"type":"FORBIDDEN","path":["repository","issue"]}]}' \
    '{"data":{"repository":{"nameWithOwner":"acme/lib","issue":null}},"errors":[]}' \
    '{"data":{"repository":{"nameWithOwner":"acme/lib"}},"errors":[{"type":"NOT_FOUND","path":["repository","issue"]}]}' \
    '' 'not json'; do
    D=$(newdir)
    printf '%s\n' "$shape" > "$GH_STUB_JSON"
    GH_STUB_EXIT=1 run_rrf "$D" 20 progress
    check "gh exit 1 with body (${shape:-empty}): exit 4, not 3" [ "$RC" = 4 ]
done
pr_json </dev/null

# ---- usage and --into ----
echo "TEST: usage and --into"
RC=0; (cd "$WK" && source "$HELPER" && records_ref_file 20 progress) >/dev/null 2>&1 || RC=$?
check "no --into: refused (1)" [ "$RC" = 1 ]
RC=0; (cd "$WK" && source "$HELPER" && records_ref_file 20 notes --into "$T") >/dev/null 2>&1 || RC=$?
check "unknown kind: refused (1)" [ "$RC" = 1 ]
mkdir -p "$WK/inside"
run_rrf "$WK/inside" 20 progress
check "--into inside a git checkout: refused (1)" [ "$RC" = 1 ]
D=$(newdir)
run_rrf "$D" 10 progress
run_rrf "$D" 10 progress
check "--into already holding a copy: refused (1)" [ "$RC" = 1 ]
git -C "$WK" remote set-url origin "$T/fake_remotes/github.com/acme/gone.git"
run_rrf "$D" 20 progress
git -C "$WK" remote set-url origin "$ORIGIN"
check "--into already holding a copy is refused before origin is asked (1, not 4)" [ "$RC" = 1 ]
mkdir -p "$PKGF/copyhere"
run_rrf "$PKGF/copyhere" 20 progress
check "--into inside a package worktree's root: refused (1) up front" [ "$RC" = 1 ]
check "--into inside a package worktree's root: says why" grep -q "inside the package worktree" <<<"$ERR"
check "--into inside a package worktree's root: nothing copied" [ ! -e "$PKGF/copyhere/.agent" ]
D=$(newdir)
RC=0
OUT=$(cd "$WK" && source "$HELPER" && records_ref_file 20 progress "$T" --into "$D" 2>"$T/err") || RC=$?
check "<from-dir> in no git checkout: refused (1) with a message" bash -c '[ "$1" = 1 ] && grep -qE "is in no git checkout|is not inside a git repository" "$2"' _ "$RC" "$T/err"
D=$(newdir)
run_rrf "$D" 10 plan
check "plan kind: not on any ref (exit 3)" [ "$RC" = 3 ]

# ---- records_file's default read is unchanged ----
# (dispatch_phase.sh next is run on fixtures in test_dispatch_phase.sh:
# without --read-from no gh call and no fetch, with it action=backport.)
echo "TEST: no default read goes through the fallback"
check "records_file still answers the missing local path, no fetch" \
    [ "$(cd "$WK" && source "$HELPER" && records_file 20 progress)" = "$WK/.agent/work-plans/issue-20/progress.md" ]

# ---- the copy through the records gate ----
echo "TEST: the records gate and the copy"
D=$(newdir)
run_rrf "$D" 10 progress
COPY="$D/.agent/work-plans/issue-10/progress.md"
RC=0; ERR=$(cd "$WK" && source "$HELPER" && records_path --write "$COPY" 2>&1 >/dev/null) || RC=$?
check "records_path --write refuses the copy" [ "$RC" = 1 ]
check "the refusal says it is in no git checkout" grep -q "in no git checkout" <<<"$ERR"
RC=0; (cd "$WK" && "$S/review_progress.sh" check --progress "$COPY" --index 0 >/dev/null 2>&1) || RC=$?
check "review_progress.sh check (a write) refuses the copy (4)" [ "$RC" = 4 ]
RC=0; OUT=$(cd "$WK" && "$S/review_progress.sh" round --branch feature/issue-10 --progress "$COPY" 2>&1) || RC=$?
check "review_progress.sh round reads the copy" [ "$RC:${OUT%%$'\n'*}" = "0:round=1" ]

# A package worktree: the caller's cwd in its issue checkout or a sibling.
PKG="$T/pkgwt"
mkdir -p "$PKG"
git init -q -b main "$PKG"
git init -q -b feature/issue-10 "$PKG/lib"
git init -q -b feature/lib-issue-10 "$PKG/sib"
printf '# worktree-repos issue=acme/lib#10 base=main\norigin\tlib\tfeature/issue-10\norigin\tsib\tfeature/lib-issue-10\n' > "$PKG/.worktree-repos"
for where in lib sib; do
    RC=0; (cd "$PKG/$where" && source "$HELPER" && records_path "$COPY" >/dev/null 2>&1) || RC=$?
    check "a read of the copy from the package worktree's $where checkout is allowed" [ "$RC" = 0 ]
done
STRAY="$(newdir)/.agent/work-plans/issue-10"
mkdir -p "$STRAY" && cp "$COPY" "$STRAY/progress.md"
RC=0; (cd "$PKG/sib" && source "$HELPER" && records_path "$STRAY/progress.md" >/dev/null 2>&1) || RC=$?
check "a stray copy with no marker is still refused from the package worktree" [ "$RC" = 1 ]
OTHER="$(newdir)"
mkdir -p "$OTHER/.agent/work-plans/issue-10"
cp "$COPY" "$OTHER/.agent/work-plans/issue-10/progress.md"
echo "issue=11 ref=origin/main commit=0" > "$OTHER/.agent/records-ref"
RC=0; (cd "$PKG/sib" && source "$HELPER" && records_path "$OTHER/.agent/work-plans/issue-10/progress.md" >/dev/null 2>&1) || RC=$?
check "a marker for another issue does not let the read through" [ "$RC" = 1 ]
mkdir -p "$D/nested/.agent/work-plans/issue-10"
echo stray > "$D/nested/.agent/work-plans/issue-10/progress.md"
RC=0; (cd "$PKG/sib" && source "$HELPER" && records_path "$D/nested/.agent/work-plans/issue-10/progress.md" >/dev/null 2>&1) || RC=$?
check "records nested elsewhere under the copy's root are refused from the package worktree" [ "$RC" = 1 ]

echo "TEST: from a package worktree, the copy's marker must name the manifest's repository"
mkcopy() {  # <marker line>: a copy of issue 10's progress.md with that marker; prints its path
    local root
    root=$(newdir)
    mkdir -p "$root/.agent/work-plans/issue-10"
    cp "$COPY" "$root/.agent/work-plans/issue-10/progress.md"
    printf '%s\n' "$1" > "$root/.agent/records-ref"
    echo "$root/.agent/work-plans/issue-10/progress.md"
}
C_OTHER=$(mkcopy "issue=10 repo=acme/other ref=origin/main commit=0")
C_CASE=$(mkcopy "issue=10 repo=ACME/Lib ref=origin/main commit=0")
C_OLD=$(mkcopy "issue=10 ref=origin/main commit=0")
C_NONE=$(mkcopy "issue=10 repo=none ref=origin/main commit=0")
RC=0; ERR=$(cd "$PKG/lib" && source "$HELPER" && records_path "$C_OTHER" 2>&1 >/dev/null) || RC=$?
check "another repository's copy of the same issue number: refused (1)" [ "$RC" = 1 ]
check "the refusal names both repositories" bash -c 'grep -q "acme/other" <<<"$1" && grep -q "acme/lib" <<<"$1"' _ "$ERR"
RC=0; (cd "$PKG/lib" && source "$HELPER" && records_path "$C_CASE" >/dev/null 2>&1) || RC=$?
check "the manifest's repository, named in another case: allowed" [ "$RC" = 0 ]
RC=0; (cd "$PKG/sib" && source "$HELPER" && records_path "$C_OLD" >/dev/null 2>&1) || RC=$?
check "an old-form marker (no repo=): refused from the package worktree" [ "$RC" = 1 ]
RC=0; (cd "$PKG/sib" && source "$HELPER" && records_path "$C_NONE" >/dev/null 2>&1) || RC=$?
check "a repo=none marker: refused from the package worktree" [ "$RC" = 1 ]
RC=0; (cd "$WK" && source "$HELPER" && records_path "$C_OLD" >/dev/null 2>&1) || RC=$?
check "outside a package worktree the records gate does not judge the marker's repository (old form read)" [ "$RC" = 0 ]

echo "TEST: records_ref_check (next --read-from's check)"
RC=0; OUT=$(cd "$WK" && source "$HELPER" && records_ref_check "$COPY" 10 "$WK" 2>"$T/err") || RC=$?
check "a copy made here for this issue and origin's repository: origin/main" [ "$RC:$OUT" = "0:origin/main" ]
RC=0; (cd "$WK" && source "$HELPER" && records_ref_check "$COPY" 11 "$WK" >/dev/null 2>&1) || RC=$?
check "the copy checked for another issue: refused" [ "$RC" = 1 ]
RC=0; ERR=$(cd "$WK" && source "$HELPER" && records_ref_check "$C_OTHER" 10 "$WK" 2>&1 >/dev/null) || RC=$?
check "a copy for another repository: refused, naming it" bash -c '[ "$1" = 1 ] && grep -q "acme/other" <<<"$2"' _ "$RC" "$ERR"
RC=0; (cd "$WK" && source "$HELPER" && records_ref_check "$C_OLD" 10 "$WK" >/dev/null 2>&1) || RC=$?
check "an old-form marker: refused by records_ref_check" [ "$RC" = 1 ]
RC=0; (cd "$WK" && source "$HELPER" && records_ref_check "$C_NONE" 10 "$WK" >/dev/null 2>&1) || RC=$?
check "repo=none from a checkout whose origin is a GitHub repository: refused" [ "$RC" = 1 ]
RC=0; (cd "$WK2" && source "$HELPER" && records_ref_check "$C_NONE" 10 "$WK2" >/dev/null 2>&1) || RC=$?
check "repo=none (bound to nothing) from a checkout whose origin names no GitHub repository: refused" [ "$RC" = 1 ]
RC=0; OUT=$(cd "$WK2" && source "$HELPER" && records_ref_check "$PLAIN_COPY" 10 "$WK2" 2>/dev/null) || RC=$?
check "a copy bound to this checkout's non-GitHub origin: origin/main" [ "$RC:$OUT" = "0:origin/main" ]
WK3="$T/wk3"
git clone -q "$PLAIN" "$WK3" 2>/dev/null
git -C "$WK3" remote set-url origin "$T/another-plain.git"
RC=0; ERR=$(cd "$WK3" && source "$HELPER" && records_ref_check "$PLAIN_COPY" 10 "$WK3" 2>&1 >/dev/null) || RC=$?
check "the same copy from a checkout with another non-GitHub origin (same issue number): refused" [ "$RC" = 1 ]
C_NOREF=$(mkcopy "issue=10 repo=acme/lib ref=origin/ commit=0")
RC=0; OUT=$(cd "$WK" && source "$HELPER" && records_ref_check "$C_NOREF" 10 "$WK" 2>/dev/null) || RC=$?
check "a marker with ref=origin/ (no branch): refused" [ "$RC:$OUT" = "1:" ]
RC=0; OUT=$(cd "$PKG/lib" && source "$HELPER" && records_ref_check "$COPY" 10 "$PKG/lib" 2>/dev/null) || RC=$?
check "from the package worktree, a copy for the manifest's repository: accepted" [ "$RC:$OUT" = "0:origin/main" ]
RC=0; (cd "$WK" && source "$HELPER" && records_ref_check "$STRAY/progress.md" 10 "$WK" >/dev/null 2>&1) || RC=$?
check "a stray folder with no marker: refused" [ "$RC" = 1 ]
RC=0; (cd "$WK" && source "$HELPER" && records_ref_check "$D/nested/.agent/work-plans/issue-10/progress.md" 10 "$WK" >/dev/null 2>&1) || RC=$?
check "records nested below the copy's root: refused" [ "$RC" = 1 ]

# review_progress.sh sources: the path shape keeps coverage checks working.
echo "TEST: review_progress.sh sources reads the copy's path shape"
REVIEWED=$(git -C "$WK" rev-parse HEAD)
mkdir -p "$WK/.agent/work-plans/issue-20"
echo bookkeeping > "$WK/.agent/work-plans/issue-20/notes.md"
git -C "$WK" add -A && git -C "$WK" commit -q -m "records only"
HEADSHA=$(git -C "$WK" rev-parse HEAD)
SRCD=$(newdir)
mkdir -p "$SRCD/.agent/work-plans/issue-20"
cat > "$SRCD/.agent/work-plans/issue-20/progress.md" <<EOF
# Issue #20

## Local Review
**Status**: complete
**When**: 2026-12-09 10:00 -05:00
**By**: t (m)
**Verdict**: changes-requested

**PR**: #70 at \`${REVIEWED:0:7}\`
**Depth**: Standard
**Must-fix**: 1 | **Suggestions**: 0

### Findings
- [ ] (must-fix) a finding — \`code.txt:1\`
EOF
echo "issue=20 ref=origin/rolling commit=0" > "$SRCD/.agent/records-ref"
echo "{\"pr\": 70, \"repo\": \"acme/lib\", \"head_sha\": \"$HEADSHA\", \"reviews\": [], \"ci_checks\": [], \"conversation_comments\": []}" > "$T/reviews.json"
RC=0
OUT=$(cd "$WK" && "$S/review_progress.sh" sources --progress "$SRCD/.agent/work-plans/issue-20/progress.md" \
    --head "$HEADSHA" --reviews "$T/reviews.json" 2>"$T/err") || RC=$?
check "sources exits 0" [ "$RC" = 0 ]
check "the review at an ancestor with only records changes counts (not unverifiable)" \
    python3 -c 'import json,sys; d=json.loads(sys.argv[1]); sys.exit(0 if len(d["local_findings"]) == 1 else 1)' "$OUT"
check "no 'only an exact head-SHA match' warning" bash -c '! grep -q "only an exact head-SHA match" "$1"' _ "$T/err"

# ---- the copy is a file, written whole ----
echo "TEST: a folder at the records path is not a copy"
git -C "$SEED" checkout -q main
mkdir -p "$SEED/.agent/work-plans/issue-40/progress.md"
echo x > "$SEED/.agent/work-plans/issue-40/progress.md/x"
git -C "$SEED" add -A && git -C "$SEED" commit -q -m "issue 40: a folder named progress.md"
git -C "$SEED" push -q origin main 2>/dev/null
pr_json </dev/null
D=$(newdir)
run_rrf "$D" 40 progress
check "a folder at the path on the default branch: not found (3)" [ "$RC" = 3 ]
check "a folder at the path: nothing copied" [ ! -e "$D/.agent" ]

echo "TEST: a symbolic link at the records path is refused, not followed"
mkdir -p "$SEED/.agent/work-plans/issue-41"
ln -s ../../../code.txt "$SEED/.agent/work-plans/issue-41/progress.md"
git -C "$SEED" add -A && git -C "$SEED" commit -q -m "issue 41: a link named progress.md"
git -C "$SEED" push -q origin main 2>/dev/null
D=$(newdir)
run_rrf "$D" 41 progress
check "a link at the path on the default branch: refused (1)" [ "$RC" = 1 ]
check "a link at the path: says it is not a regular file" grep -q "is not a regular file (mode 120000" <<<"$ERR"
check "a link at the path: nothing copied" [ ! -e "$D/.agent" ]

echo "TEST: a tree that cannot be read is exit 4, not \"no file\""
MAINSHA=$(git -C "$WK" rev-parse refs/remotes/origin/main)
RC=0; (cd "$WK" && source "$HELPER" && _wpd_rrf_has_file "$WK" "$MAINSHA" .agent/work-plans/issue-99/progress.md main 2>/dev/null) || RC=$?
check "fixture: a readable tree without the file answers 1" [ "$RC" = 1 ]
RC=0; ERR=$(cd "$WK" && source "$HELPER" && _wpd_rrf_has_file "$WK" "$(printf '0%.0s' {1..40})" .agent/work-plans/issue-10/progress.md main 2>&1) || RC=$?
check "git ls-tree failing (missing object): 4, not 1" [ "$RC" = 4 ]
check "git ls-tree failing: says the tree could not be read" grep -q "could not be read (git ls-tree exit" <<<"$ERR"
# End to end: the fetched commit's tree object goes missing after the fetch.
LTD=$(newdir)
mkdir -p "$LTD/bin"
REALGIT=$(command -v git)
cat > "$LTD/bin/git" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do [ "\$a" = ls-tree ] && { echo "fatal: bad tree object" >&2; exit 128; }; done
exec "$REALGIT" "\$@"
EOF
chmod +x "$LTD/bin/git"
D=$(newdir)
PATH="$LTD/bin:$PATH" run_rrf "$D" 10 progress
check "ls-tree failing in a lookup: exit 4, not 3" [ "$RC" = 4 ]
check "ls-tree failing in a lookup: nothing copied" [ ! -e "$D/.agent" ]

echo "TEST: a local replace ref does not change the copy"
ORIGBLOB=$(git -C "$WK" rev-parse "refs/remotes/origin/main:.agent/work-plans/issue-10/progress.md")
FAKEBLOB=$(printf 'replaced locally\n' | git -C "$WK" hash-object -w --stdin)
git -C "$WK" replace "$ORIGBLOB" "$FAKEBLOB"
check "fixture: git show reads the replacement" \
    [ "$(git -C "$WK" show "$ORIGBLOB")" = "replaced locally" ]
D=$(newdir)
run_rrf "$D" 10 progress
git -C "$WK" replace -d "$ORIGBLOB" >/dev/null
check "with a replace ref: exit 0" [ "$RC" = 0 ]
check "with a replace ref: the copy holds the commit's own content" \
    [ "$(cat "$D/.agent/work-plans/issue-10/progress.md")" = "# Issue 10 timeline on main" ]

echo "TEST: a failed write leaves no half copy"
# chmod failing stops the write after both part files exist.
FWB=$(newdir)
printf '#!/bin/sh\necho "chmod: stubbed failure" >&2\nexit 1\n' > "$FWB/chmod"
/bin/chmod +x "$FWB/chmod"
D=$(newdir)
PATH="$FWB:$PATH" run_rrf "$D" 10 progress
check "the write fails: exit 1" [ "$RC" = 1 ]
check "the write fails: says the write failed" grep -q "writing the copy of" <<<"$ERR"
check "the write fails: the folder is empty again (no copy, marker, part file or folder)" [ -z "$(ls -A "$D")" ]
run_rrf "$D" 10 progress
check "a retry into the same folder succeeds" [ "$RC:${OUT%%$'\t'*}" = "0:origin/main" ]

echo "TEST: --into must be empty"
D=$(newdir)
LINKED=$(newdir)
ln -s "$LINKED" "$D/.agent"
run_rrf "$D" 10 progress
check "an .agent symbolic link in --into: refused (1)" [ "$RC" = 1 ]
check "an .agent symbolic link in --into: says the folder is not empty" grep -q "is not an empty folder" <<<"$ERR"
check "an .agent symbolic link in --into: nothing written through it" [ -z "$(ls -A "$LINKED")" ]
D=$(newdir)
echo x > "$D/other"
run_rrf "$D" 10 progress
check "any other file in --into: refused (1)" [ "$RC" = 1 ]

echo "TEST: no credentials in messages"
D=$(newdir)
git -C "$WK" remote set-url origin "https://someone:s3cr3t-token@127.0.0.1:1/acme/lib.git"
GIT_TERMINAL_PROMPT=0 run_rrf "$D" 20 progress
git -C "$WK" remote set-url origin "$ORIGIN"
check "an unreachable HTTPS origin with a token: exit 4" [ "$RC" = 4 ]
check "the message names the host" grep -q "https://127.0.0.1:1/acme/lib.git" <<<"$ERR"
check "the message does not print the token" bash -c '! grep -q "s3cr3t" <<<"$1"' _ "$ERR"

# ---- a backport branch reads the source's folder on origin ----
echo "TEST: from a backport branch, the source timeline is read from the issue's own folder"
WKB="$T/wkb"
git clone -q -b jazzy "$ORIGIN" "$WKB" 2>/dev/null
git -C "$WKB" checkout -q -b feature/issue-20-backport-jazzy
printf '6 rolling 2026-02-01T00:00:00Z acme/lib\n' | pr_json
D=$(newdir)
RC=0
OUT=$(cd "$WKB" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
check "backport branch with no records: found at origin/rolling" [ "$RC:${OUT%%$'\t'*}" = "0:origin/rolling" ]
check "backport branch: the copy is the source's issue-20/progress.md" grep -q "rolling v2" "$D/.agent/work-plans/issue-20/progress.md"
# The source's folder merged into the backport branch is not this branch's
# own timeline: the lookup still goes to origin.
mkdir -p "$WKB/.agent/work-plans/issue-20"
echo "# merged-in source timeline" > "$WKB/.agent/work-plans/issue-20/progress.md"
D=$(newdir)
RC=0
OUT=$(cd "$WKB" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
check "backport branch holding issue-20/progress.md but no backport folder: not local, origin/rolling" [ "$RC:${OUT%%$'\t'*}" = "0:origin/rolling" ]
mkdir -p "$WKB/.agent/work-plans/issue-20/backport-jazzy"
echo "# backport timeline" > "$WKB/.agent/work-plans/issue-20/backport-jazzy/progress.md"
D=$(newdir)
RC=0
OUT=$(cd "$WKB" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
check "backport branch with its own backport folder: local, that file" \
    [ "$RC:$OUT" = "0:$(printf 'local\t%s' "$WKB/.agent/work-plans/issue-20/backport-jazzy/progress.md")" ]
# A backport folder that is a symbolic link to the issue's own folder would
# read the source timeline as this branch's own: refused, as the merge gate
# refuses it, and nothing is copied or fetched.
rm -rf "$WKB/.agent/work-plans/issue-20/backport-jazzy"
ln -s . "$WKB/.agent/work-plans/issue-20/backport-jazzy"
rm -f "$WKB/.git/FETCH_HEAD"
D=$(newdir)
RC=0
OUT=$(cd "$WKB" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
ERR=$(cat "$T/err")
check "backport folder that is a symlink to the issue's folder: refused (1), not local" [ "$RC:$OUT" = "1:" ]
check "... the message names the link" grep -q "backport-jazzy in $WKB is a symlink" <<<"$ERR"
check "... nothing copied or fetched" [ "$(ls -A "$D"):$([ -e "$WKB/.git/FETCH_HEAD" ] && echo fetched)" = ":" ]
# The file itself a symbolic link: refused the same way.
rm -f "$WKB/.agent/work-plans/issue-20/backport-jazzy"
mkdir -p "$WKB/.agent/work-plans/issue-20/backport-jazzy"
ln -s ../progress.md "$WKB/.agent/work-plans/issue-20/backport-jazzy/progress.md"
D=$(newdir)
RC=0
OUT=$(cd "$WKB" && source "$HELPER" && records_ref_file 20 progress --into "$D" 2>"$T/err") || RC=$?
ERR=$(cat "$T/err")
check "backport progress.md that is a symlink: refused (1)" [ "$RC" = 1 ]
check "... the message names the file" grep -q "backport-jazzy/progress.md in $WKB is a symlink" <<<"$ERR"
rm -rf "$WKB/.agent/work-plans/issue-20/backport-jazzy"
pr_json </dev/null

# ---- the wrapper ----
echo "TEST: records_ref_file.sh"
CALLER="$T/caller.sh"
cat > "$CALLER" <<'EOF'
#!/usr/bin/env bash
# A caller that owns its copy: makes the folder, removes it on exit.
d=$(mktemp -d) || exit 1
trap 'rm -rf "$d"' EXIT
echo "$d" > "$1"
"$2" 10 --into "$d"
EOF
chmod +x "$CALLER"
RC=0
OUT=$(cd "$WK" && TMPDIR="$T" "$CALLER" "$T/caller.dir" "$WRAP" 2>/dev/null) || RC=$?
CD=$(cat "$T/caller.dir")
check "wrapper exits 0, kind defaults to progress" [ "$RC" = 0 ]
check "wrapper prints one line origin/main<TAB><copy>" \
    [ "$OUT" = "$(printf 'origin/main\t%s' "$(cd "$(dirname "$CD")" && pwd -P)/$(basename "$CD")/.agent/work-plans/issue-10/progress.md")" ]
check "the caller's trap removed the copy" [ ! -e "$CD" ]
RC=0; (cd "$WK" && "$WRAP" 10 >/dev/null 2>&1) || RC=$?
check "wrapper without --into: usage (1)" [ "$RC" = 1 ]
D=$(newdir)
RC=0; (cd "$WK" && "$WRAP" 99 --into "$D" >/dev/null 2>&1) || RC=$?
check "wrapper passes exit 3 through" [ "$RC" = 3 ]

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
