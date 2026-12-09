#!/usr/bin/env bash
# .agent/scripts/tests/test_merge_pr_skill.sh
# Tests for merge_pr.sh on skill-branch pull requests (issue 478) and for
# the remote-branch delete every PR now shares (delete_remote_branch):
#   - a workspace skill PR (research) merges with a report-only gate (owner's
#     G1): roadmap no-op line, `## Merge (report-only)` record posted on the
#     PR with "skill pull request: no issue timeline", nothing committed or
#     pushed on the skill branch, no progress.md written; a second run with
#     the record on the PR records nothing new; worktree, local and remote
#     branch removed, main synced
#   - a decision summary on the PR still leaves condition (a) unmet
#   - --force-unreviewed on a skill PR records `## Merge (unreviewed)`
#   - two worktrees of the same skill: only the PR's branch worktree goes
#   - a project-repo skill PR (onboard-project): project worktree removed,
#     project synced
#   - a branch that is neither an issue nor a skill branch is refused
#   - remote delete: a refused delete names the branch and ends "cleanup
#     incomplete" (exit 0, merged); an already-gone branch is no warning
#   - a project checkout with no `origin` is refused early
#   - worktree_remove.sh --path refuses a main checkout, a sub-folder, a
#     package worktree's entry and a worktree of another repository than
#     --type names
# Everything runs in sandboxes (mktemp) with the real scripts copied in; gh
# is a fixture stub (no network): `pr view` answers from files, `pr comment`
# appends to comments_posted.md, every call is logged.
# Run: bash .agent/scripts/tests/test_merge_pr_skill.sh

set -u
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
check() {  # <label> <command...>: pass when the command succeeds
    local label="$1"; shift
    if "$@"; then pass "$label"; else fail "$label"; fi
}
# One sandbox for the whole run, created at top level under $RS_ROOT so
# _records_sandbox.sh's trap removes it (issue #297); helpers carve per-test
# directories out of it.
SANDBOX="$(mktemp -d -p "$RS_ROOT")"
export AGENT_NAME="Test Agent"
export AGENT_EMAIL="test+agent@example.com"
unset WORKTREE_ISSUE WORK_PLANS_DIR_OVERRIDE PROGRESS_PERSISTENCE_STRICT

HEAD_SHA="abc1234abc1234abc1234abc1234abc1234abc12"
PR=81
SKILL_BR="skill/research-20261115-101010-123456789"

write_gh_stub() {
    cat > "$1/stubbin/gh" <<'EOF'
#!/usr/bin/env bash
: "${GH_FIXTURES_DIR:?}"
printf '%s\n' "$*" >> "${GH_CALL_LOG:-/dev/null}"
sanitize() { printf '%s' "$1" | tr '/' '_'; }
if [ "$1" = "pr" ] && [ "$2" = "view" ]; then
    num="$3"; shift 3; repo=""; jf=""
    while [ $# -gt 0 ]; do
        case "$1" in -R) repo="$2"; shift 2 ;; --json) jf="$2"; shift 2 ;; *) shift ;; esac
    done
    if [ "$jf" = "mergeable,mergeStateStatus" ]; then
        echo '{"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}'; exit 0
    fi
    # A repository gh cannot ask (an auth failure): fail_<repo> marks it.
    [ -f "$GH_FIXTURES_DIR/fail_$(sanitize "$repo")" ] && { echo "HTTP 401: Bad credentials" >&2; exit 1; }
    f="$GH_FIXTURES_DIR/pr_view_$(sanitize "$repo")_${num}.json"
    [ -f "$f" ] && { cat "$f"; exit 0; }
    echo "GraphQL: Could not resolve to a PullRequest with the number of '$num'." >&2
    exit 1
elif [ "$1" = "pr" ] && [ "$2" = "merge" ]; then
    exit "${GH_MERGE_EXIT:-0}"
elif [ "$1" = "pr" ] && [ "$2" = "comment" ]; then
    shift 3; body=""
    while [ $# -gt 0 ]; do case "$1" in --body-file) body="$2"; shift 2 ;; *) shift ;; esac; done
    [ -n "$body" ] && cat "$body" >> "$GH_FIXTURES_DIR/comments_posted.md"
    exit 0
elif [ "$1" = "pr" ] && [ "$2" = "list" ]; then echo 0; exit 0
elif [ "$1" = "api" ]; then
    # Only the ci_wait=never case reaches `gh api` (every other case passes
    # --no-wait): the review commit's check-runs, none running. The never
    # path reads no commit status.
    echo '{"check_runs":[]}'; exit 0
else exit 1; fi
EOF
    chmod +x "$1/stubbin/gh"
}

# <dir> <name>: a repo at <dir> on main with a bare origin "<dir>.<name>.git"
make_repo_with_origin() {
    local dir="$1" bare="$1.$2.git"
    mkdir -p "$dir"
    git -C "$dir" init --quiet -b main
    git -C "$dir" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m init
    git init --bare --quiet "$bare"; git -C "$bare" symbolic-ref HEAD refs/heads/main
    git -C "$dir" remote add origin "$bare"
    git -C "$dir" push --quiet -u origin main
}

# The project repository of a project skill PR: a checkout at
# $sb/projects/proj with an origin at $sb/projects/proj.premote.git,
# registered (issue #265 part 4: only a registered project is read).
make_registered_proj() {
    make_repo_with_origin "$1/projects/proj" premote
    echo "proj single_project $1/projects/proj" >> "$1/.agent/projects.local"
}

# A workspace sandbox ($sb is ROOT_DIR) with the real scripts and gh stub.
make_sandbox() {
    local sb f
    sb="$(mktemp -d -p "$SANDBOX")"
    mkdir -p "$sb/.agent/scripts" "$sb/stubbin" "$sb/gh_fixtures"
    for f in _bookkeeping.sh merge_pr.sh _ci_wait_setting.sh ci_wait.sh worktree_remove.sh worktree_enter.sh worktree_list.sh _worktree_helpers.sh _issue_helpers.sh _project_registry.sh _resolve_default_branch.sh progress_read.py progress_append.sh _progress_entry.sh _resolve_work_plans_dir.sh update_roadmap.sh _real_case_path.sh; do
        cp "$REAL_ROOT/.agent/scripts/$f" "$sb/.agent/scripts/"
    done
    printf '#!/usr/bin/env bash\nexit 1\n' > "$sb/stubbin/git-bug"; chmod +x "$sb/stubbin/git-bug"
    write_gh_stub "$sb"
    make_repo_with_origin "$sb" remote
    # The sandbox's own fixtures and logs stay out of its git status.
    printf 'gh_fixtures/\ngh_calls.log\nstubbin/\nworktrees/\n.agent/\nproject/\n' > "$sb/.git/info/exclude"
    echo "$sb"
}

# <sb> <remote> <branch> [comments-json]
write_pr_fixture() {
    printf '{"state":"OPEN","headRefName":"%s","title":"Skill PR","headRefOid":"%s","comments":%s,"body":"## Summary\\n\\nplain","baseRefName":"main"}\n' \
        "$3" "$HEAD_SHA" "${4:-[]}" > "$1/gh_fixtures/pr_view_$(printf '%s' "$2" | tr '/' '_')_${PR}.json"
}

# <repo> <worktree> <branch> [push]: a worktree on a new branch at main
# (same commit as main, so the safe `branch -d` after the stubbed merge works)
add_worktree() {
    mkdir -p "$(dirname "$2")"
    git -C "$1" worktree add --quiet -b "$3" "$2" main >/dev/null 2>&1
    [[ "${4:-}" == push ]] && git -C "$2" push --quiet -u origin "$3"
    return 0
}

run_merge() {  # <sb> [args...]
    local sb="$1"; shift
    (cd "$sb" && PATH="$sb/stubbin:$PATH" GH_FIXTURES_DIR="$sb/gh_fixtures" GH_CALL_LOG="$sb/gh_calls.log" \
        GH_MERGE_EXIT="${GH_MERGE_EXIT:-0}" MERGE_PR_CI_POLL_SECONDS=0 MERGE_PR_CI_GRACE_SECONDS=5 \
        "$sb/.agent/scripts/merge_pr.sh" --pr "$PR" --no-wait "$@")
}
has_ref() { git -C "$1" show-ref --verify --quiet "refs/heads/$2"; }
record_count() { grep -c "^## Merge ($2)\$" "$1/gh_fixtures/comments_posted.md" 2>/dev/null || true; }

# ===================================================== workspace skill PR ===
echo "TEST: a workspace skill PR whose merge fails stops after a report-only gate: record on the PR, nothing on the branch"
sb="$(make_sandbox)"
remote="${sb}.remote.git"
wt="$sb/worktrees/workspace/skill-workspace-research-20261115-101010-123456789"
add_worktree "$sb" "$wt" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
before_local=$(git -C "$wt" rev-parse HEAD)
before_remote=$(git -C "$remote" rev-parse "refs/heads/$SKILL_BR")
rc=0; out="$(GH_MERGE_EXIT=1 run_merge "$sb" 2>&1)" || rc=$?
check "banner names the skill" grep -q "Merging PR #$PR (skill research)" <<<"$out"
check "a workspace skill PR reads the workspace's ci_wait (issue 550)" grep -qF "ci_wait=wait (default: no .agent/workspace_settings in the main checkout)" <<<"$out"
check "roadmap step is a stated no-op" grep -q "Skill PR — no issue to mark done, skipping roadmap update" <<<"$out"
check "enforce default stays report-only for a skill PR" grep -q "Review gate (report-only: a skill pull request has no issue timeline" <<<"$out"
check "one Merge (report-only) comment posted" test "$(record_count "$sb" report-only)" -eq 1
check "its conditions name the skill reason first" grep -q '^\*\*Conditions\*\*: skill pull request: no issue timeline;no "## Decision summary"' "$sb/gh_fixtures/comments_posted.md"
check "the comment says why it is on the PR" grep -q "a skill pull request has no issue timeline, so its record goes on the PR — Merge (report-only) record posted as a comment" <<<"$out"
check "skill branch HEAD unchanged locally" test "$(git -C "$wt" rev-parse HEAD)" = "$before_local"
check "skill branch unchanged on origin" test "$(git -C "$remote" rev-parse "refs/heads/$SKILL_BR")" = "$before_remote"
check "no progress.md written anywhere" test -z "$(find "$sb" "$wt" -name progress.md 2>/dev/null)"
check "the merge was attempted (gate did not refuse)" grep -q '^pr merge' "$sb/gh_calls.log"

echo "TEST: a second run with the record already on the PR records nothing new"
cp "$sb/gh_fixtures/comments_posted.md" "$SANDBOX/prev_comment.md"
write_pr_fixture "$sb" "$remote" "$SKILL_BR" "$(jq -Rs '[{body: .}]' "$SANDBOX/prev_comment.md")"
: > "$sb/gh_fixtures/comments_posted.md"
rc=0; out="$(run_merge "$sb" 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "duplicate skipped" grep -q "already recorded (as a PR comment), same conditions" <<<"$out"
check "no second comment" test "$(record_count "$sb" report-only)" -eq 0
check "worktree removed" test ! -e "$wt"
check "local skill branch deleted" bash -c "! git -C '$sb' show-ref --verify --quiet 'refs/heads/$SKILL_BR'"
check "remote skill branch deleted" bash -c "! git -C '$remote' show-ref --verify --quiet 'refs/heads/$SKILL_BR'"
check "remote delete reported" grep -q "Remote branch deleted" <<<"$out"
check "main synced" grep -q "Workspace synced" <<<"$out"
check "banner: merged, cleaned up, and synced" grep -q "merged, cleaned up, and synced" <<<"$out"

echo "TEST: a decision summary does not satisfy a skill PR's gate: condition (a) stays unmet"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR" '[{"body":"## Decision summary\n\n**What changed**: x"}]'
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "conditions are the skill reason alone" grep -qx '\*\*Conditions\*\*: skill pull request: no issue timeline' "$sb/gh_fixtures/comments_posted.md"
check "record posted" test "$(record_count "$sb" report-only)" -eq 1

echo "TEST: --force-unreviewed on a skill PR records Merge (unreviewed)"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update --force-unreviewed 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "bypass banner" grep -q "force-unreviewed: bypassing the review gate" <<<"$out"
check "one Merge (unreviewed) comment" test "$(record_count "$sb" unreviewed)" -eq 1
check "no report-only comment" test "$(record_count "$sb" report-only)" -eq 0

echo "TEST: two worktrees of the same skill: only the PR's branch worktree is removed"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
other_br="skill/research-20261115-121212-987654321"
wt1="$sb/worktrees/workspace/skill-workspace-research-20261115-101010-123456789"
wt2="$sb/worktrees/workspace/skill-workspace-research-20261115-121212-987654321"
add_worktree "$sb" "$wt1" "$SKILL_BR" push
add_worktree "$sb" "$wt2" "$other_br" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "the PR's worktree removed" test ! -e "$wt1"
check "the newer worktree of the same skill survives" test -d "$wt2"
check "its branch survives locally" has_ref "$sb" "$other_br"
check "its branch survives on origin" has_ref "$remote" "$other_br"

echo "TEST: a skill PR with no worktree open says so and still deletes its branches"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR" push
git -C "$sb" worktree remove "$sb/worktrees/workspace/skill-a"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "says no worktree" grep -q "No worktree has '$SKILL_BR' checked out — nothing to remove" <<<"$out"
check "remote branch deleted" bash -c "! git -C '$remote' show-ref --verify --quiet 'refs/heads/$SKILL_BR'"

echo "TEST: a skill PR with no worktree, run from another checkout, syncs the workspace root, not the caller's checkout"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR" push
git -C "$sb" worktree remove "$sb/worktrees/workspace/skill-a"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
# A new commit on origin's main, for the workspace root's pull to bring in.
upd="$(mktemp -d -p "$SANDBOX")"
git clone --quiet "$remote" "$upd/c"
git -C "$upd/c" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m upstream
git -C "$upd/c" push --quiet origin main
upstream_sha=$(git -C "$upd/c" rev-parse HEAD)
# The caller's directory: another (issue) worktree whose branch has no
# upstream, where a bare `git pull --ff-only` fails.
elsewhere="$sb/worktrees/workspace/issue-workspace-7"
add_worktree "$sb" "$elsewhere" feature/issue-7
elsewhere_sha=$(git -C "$elsewhere" rev-parse HEAD)
rc=0; out="$(cd "$elsewhere" && PATH="$sb/stubbin:$PATH" GH_FIXTURES_DIR="$sb/gh_fixtures" GH_CALL_LOG="$sb/gh_calls.log" \
    MERGE_PR_CI_POLL_SECONDS=0 MERGE_PR_CI_GRACE_SECONDS=5 \
    "$sb/.agent/scripts/merge_pr.sh" --pr "$PR" --no-wait --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "workspace root's main fast-forwarded to origin" test "$(git -C "$sb" rev-parse main)" = "$upstream_sha"
check "the caller's checkout untouched" test "$(git -C "$elsewhere" rev-parse HEAD)" = "$elsewhere_sha"
check "main synced" grep -q "Workspace synced" <<<"$out"

echo "TEST: the main checkout on the skill branch is named as such, never removed, cleanup incomplete"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
git -C "$sb" switch --quiet -c "$SKILL_BR"
git -C "$sb" push --quiet -u origin "$SKILL_BR"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (merged)" test "$rc" -eq 0
check "names the main checkout" grep -q "The main checkout .* has '$SKILL_BR' checked out — it is never removed" <<<"$out"
check "no pull on the merged branch" grep -q "Workspace not synced: its checkout is on '$SKILL_BR'" <<<"$out"
check "no uncommitted-changes hint" bash -c "! grep -q 'check for uncommitted changes' <<<\"\$1\"" _ "$out"
check "banner says cleanup incomplete" grep -q "merged, but cleanup incomplete" <<<"$out"
check "main checkout still there" test -d "$sb/.git"

echo "TEST: a stale worktree entry (folder gone) is pruned, not taken for the main checkout"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR" push
rm -rf "$sb/worktrees/workspace/skill-a"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "not called the main checkout" bash -c "! grep -q 'The main checkout' <<<\"\$1\"" _ "$out"
check "stale entry pruned" grep -q "is gone already — pruning its stale entry" <<<"$out"
check "local branch deleted" bash -c "! git -C '$sb' show-ref --verify --quiet 'refs/heads/$SKILL_BR'"
check "banner: merged, cleaned up, and synced" grep -q "merged, cleaned up, and synced" <<<"$out"

# ======================================================= project skill PR ===
echo "TEST: a project-repo skill PR (onboard-project) is merged, its project worktree removed, the project synced"
sb="$(make_sandbox)"
make_registered_proj "$sb"
pj_remote="$sb/projects/proj.premote.git"
pbr="skill/onboard-project-20261115-090000-1"
pwt="$sb/projects/proj/worktrees/skill-proj-onboard-project-20261115-090000-1"
add_worktree "$sb/projects/proj" "$pwt" "$pbr" push
write_pr_fixture "$sb" "$pj_remote" "$pbr"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "banner names the skill" grep -q "Merging PR #$PR (skill onboard-project)" <<<"$out"
check "record posted on the project PR" test "$(record_count "$sb" report-only)" -eq 1
check "project worktree removed" test ! -e "$pwt"
check "local branch deleted in the project repo" bash -c "! git -C '$sb/projects/proj' show-ref --verify --quiet 'refs/heads/$pbr'"
check "remote branch deleted in the project repo" bash -c "! git -C '$pj_remote' show-ref --verify --quiet 'refs/heads/$pbr'"
check "project synced" grep -q "Project synced" <<<"$out"
check "a project skill PR reads its project's ci_wait (issue 550)" grep -qF "ci_wait=wait (default: no .agent/projects.d/proj)" <<<"$out"

echo "TEST: a project-repo skill PR takes its project's ci_wait=never (issue 550)"
sb="$(make_sandbox)"
make_registered_proj "$sb"
mkdir -p "$sb/.agent/projects.d"
printf 'ci_wait=never\n' > "$sb/.agent/projects.d/proj"
printf 'ci_wait=wait\n' > "$sb/.agent/workspace_settings"
pj_remote="$sb/projects/proj.premote.git"
pwt="$sb/projects/proj/worktrees/skill-proj-onboard-project-20261115-090000-1"
add_worktree "$sb/projects/proj" "$pwt" "$pbr" push
write_pr_fixture "$sb" "$pj_remote" "$pbr"
rc=0; out="$(cd "$sb" && PATH="$sb/stubbin:$PATH" GH_FIXTURES_DIR="$sb/gh_fixtures" GH_CALL_LOG="$sb/gh_calls.log" \
    GH_MERGE_EXIT=0 MERGE_PR_CI_POLL_SECONDS=0 MERGE_PR_CI_GRACE_SECONDS=0 MERGE_PR_CI_TIMEOUT_SECONDS=0 \
    "$sb/.agent/scripts/merge_pr.sh" --pr "$PR" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "the project's value, not the workspace's" grep -qF "ci_wait=never (.agent/projects.d/proj)" <<<"$out"
check "no CI wait" bash -c "! grep -q 'actions/workflows' '$sb/gh_calls.log'"
check "the review hold still read" grep -qF "checking only for a review still in progress on" <<<"$out"

echo "TEST: a project checkout with no origin is refused early"
sb="$(make_sandbox)"
mkdir -p "$sb/projects/proj"; git -C "$sb/projects/proj" init --quiet -b main; echo "proj single_project $sb/projects/proj" >> "$sb/.agent/projects.local"
git -C "$sb/projects/proj" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m init
rc=0; out="$(run_merge "$sb" --type project --no-roadmap-update 2>&1)" || rc=$?
check "exit 1" test "$rc" -eq 1
check "names the missing origin" grep -q "has no 'origin' remote configured" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

# ============================================ project home repository (728) ===
# research and inspiration-tracker make a project's skill worktree in the
# project's home repository (records_home_root). <sb>/projects/fam is a
# root that is not a git repository, of a type of its own whose adapter is
# a stub answering `repos` (all the home lookup asks); its home repository
# famhome is under it, with an origin, named by home_repo.
make_home_proj() {  # <sb> [home_repo value, "" for unset]
    local sb="$1" hr="${2-famhome}"
    mkdir -p "$sb/projects/fam" "$sb/.agent/project_types/hometype" "$sb/.agent/projects.d"
    : > "$sb/.agent/project_types/hometype/adapter.sh"
    make_repo_with_origin "$sb/projects/fam/famhome" hremote
    echo "fam hometype $sb/projects/fam" >> "$sb/.agent/projects.local"
    [[ -n "$hr" ]] && printf 'home_repo=%s\n' "$hr" > "$sb/.agent/projects.d/fam"
    printf '#!/usr/bin/env bash\ncase " $* " in *" repos "*) echo "famhome:%s"; exit 0 ;; esac\nexit 1\n' \
        "$sb/projects/fam/famhome" > "$sb/.agent/scripts/adapter"
    chmod +x "$sb/.agent/scripts/adapter"
    return 0
}

for hsk in research inspiration-tracker; do
    echo "TEST: a $hsk skill PR in a non-git root's home repository is found without --repo, merged, and its worktree removed from the home repository"
    sb="$(make_sandbox)"
    make_home_proj "$sb"
    home="$sb/projects/fam/famhome"; hm_remote="$home.hremote.git"
    hbr="skill/$hsk-20261209-101010-1"
    hwt="$sb/projects/fam/worktrees/skill-fam-$hsk-20261209-101010-1"
    add_worktree "$home" "$hwt" "$hbr" push
    write_pr_fixture "$sb" "$hm_remote" "$hbr"
    rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
    check "$hsk: exit 0" test "$rc" -eq 0
    check "$hsk: banner names the skill" grep -q "Merging PR #$PR (skill $hsk)" <<<"$out"
    check "$hsk: looked up in the home repository" grep -qF -- "pr view $PR -R $hm_remote" "$sb/gh_calls.log"
    check "$hsk: merged there" grep -qF -- "pr merge $PR" "$sb/gh_calls.log"
    check "$hsk: reads the project's ci_wait (the registered root)" grep -qF "ci_wait=wait (default: no ci_wait key in .agent/projects.d/fam)" <<<"$out"
    check "$hsk: the skill worktree removed" test ! -e "$hwt"
    check "$hsk: local branch deleted in the home repository" bash -c "! git -C '$home' show-ref --verify --quiet 'refs/heads/$hbr'"
    check "$hsk: remote branch deleted in the home repository" bash -c "! git -C '$hm_remote' show-ref --verify --quiet 'refs/heads/$hbr'"
    check "$hsk: the home checkout synced" grep -q "Project synced" <<<"$out"
    check "$hsk: banner: merged, cleaned up, and synced" grep -q "merged, cleaned up, and synced" <<<"$out"
done

echo "TEST: an issue PR in a non-git root's home repository keeps its behaviour: refused without --repo, naming it, nothing merged"
sb="$(make_sandbox)"
make_home_proj "$sb"
home="$sb/projects/fam/famhome"; hm_remote="$home.hremote.git"
pkg_wt="$sb/projects/fam/worktrees/issue-fam-5"
add_worktree "$home" "$pkg_wt" feature/issue-5 push
write_pr_fixture "$sb" "$hm_remote" feature/issue-5
rc=0; out="$(run_merge "$sb" --no-roadmap-update --report-only 2>&1)" || rc=$?
check "exit 1" test "$rc" -eq 1
check "says only a research or inspiration-tracker PR is merged from there" grep -q "only a research or inspiration-tracker" <<<"$out"
check "names --repo" grep -q "Pass --repo .* to merge it as a" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"
check "its worktree untouched" test -d "$pkg_wt"
check "its branch untouched on origin" has_ref "$hm_remote" feature/issue-5
# With --repo the home lookup is not made: the PR is the package PR it was.
rc=0; out="$(run_merge "$sb" --repo "$hm_remote" --no-roadmap-update --report-only 2>&1)" || rc=$?
check "with --repo: exit 0 (rc=$rc)" test "$rc" -eq 0
check "with --repo: not refused as a home-repository PR" bash -c "! grep -q 'only a research or inspiration-tracker' <<<\"\$1\"" _ "$out"
check "with --repo: merged" grep -q '^pr merge' "$sb/gh_calls.log"
: > "$sb/gh_calls.log"
write_pr_fixture "$sb" "$hm_remote" skill/onboard-project-20261209-101010-1
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "an onboard-project branch there: exit 1 (its worktrees are of the root's own repository)" test "$rc" -eq 1
check "an onboard-project branch there: refused the same way" grep -q "only a research or inspiration-tracker" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: the same PR number open in the workspace and the home repository asks for --type"
write_pr_fixture "$sb" "${sb}.remote.git" "$SKILL_BR"
write_pr_fixture "$sb" "$hm_remote" "skill/research-20261209-101010-1"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 2" test "$rc" -eq 2
check "says both" grep -q "is open in BOTH repos" <<<"$out"
check "names the home repository" grep -q "(the project's home repository)" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: home_repo unset on a non-git root: a research PR there is not found, and the message names home_repo"
sb="$(make_sandbox)"
make_home_proj "$sb" ""
home="$sb/projects/fam/famhome"; hm_remote="$home.hremote.git"
add_worktree "$home" "$sb/projects/fam/worktrees/skill-fam-research-20261209-101010-1" "skill/research-20261209-101010-1" push
write_pr_fixture "$sb" "$hm_remote" "skill/research-20261209-101010-1"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1" test "$rc" -eq 1
check "not found" grep -q "not open in either workspace or project" <<<"$out"
check "says the home repository was not asked" grep -q "The project's home repository, where a research or inspiration-tracker" <<<"$out"
check "names home_repo" grep -q "project_setting.sh set fam home_repo=<repo>" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a workspace skill PR merges as before with a non-git project registered (its home repository has no such PR)"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
make_home_proj "$sb"
wt="$sb/worktrees/workspace/skill-workspace-research-20261115-101010-123456789"
add_worktree "$sb" "$wt" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "banner names the skill" grep -q "Merging PR #$PR (skill research)" <<<"$out"
check "the workspace worktree removed" test ! -e "$wt"
check "main synced" grep -q "Workspace synced" <<<"$out"

echo "TEST: worktree_remove.sh --path --type project takes a worktree of a non-git root's home repository"
sb="$(make_sandbox)"
make_home_proj "$sb"
home="$sb/projects/fam/famhome"
add_worktree "$home" "$sb/projects/fam/worktrees/skill-h" "skill/research-20261209-101010-1"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/projects/fam/worktrees/skill-h" --type project --project fam 2>&1)" || rc=$?
check "removed (rc=$rc)" test "$rc" -eq 0 -a ! -e "$sb/projects/fam/worktrees/skill-h"
add_worktree "$sb" "$sb/worktrees/workspace/skill-w" "$SKILL_BR"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/worktrees/workspace/skill-w" --type project --project fam 2>&1)" || rc=$?
check "a workspace worktree as --type project: still refused" test "$rc" -eq 1
check "the workspace worktree still there" test -d "$sb/worktrees/workspace/skill-w"

# A root of several distros: the adapter's `repos` answers from inside a
# distro's folder and refuses from the root itself, so the home lookup
# answers only when asked from the distro (records_home_root).
make_distro_proj() {  # <sb>
    local sb="$1" d
    mkdir -p "$sb/projects/fam" "$sb/.agent/project_types/hometype" "$sb/.agent/projects.d"
    : > "$sb/.agent/project_types/hometype/adapter.sh"
    for d in dA dB; do
        make_repo_with_origin "$sb/projects/fam/$d/famhome" hremote
    done
    echo "fam hometype $sb/projects/fam" >> "$sb/.agent/projects.local"
    printf 'home_repo=famhome\n' > "$sb/.agent/projects.d/fam"
    cat > "$sb/.agent/scripts/adapter" <<'DISTROADAPTER'
#!/usr/bin/env bash
from=""; prev=""
for a in "$@"; do [[ "$prev" == --from ]] && from="$a"; prev="$a"; done
case " $* " in *" repos "*) ;; *) exit 1 ;; esac
case "$(cd "$from" 2>/dev/null && pwd -P)/" in
    */projects/fam/dA/*) echo "famhome:${from%%/projects/fam/*}/projects/fam/dA/famhome" ;;
    */projects/fam/dB/*) echo "famhome:${from%%/projects/fam/*}/projects/fam/dB/famhome" ;;
    *) echo "ERROR: this root holds several distros; run from inside one" >&2; exit 1 ;;
esac
DISTROADAPTER
    chmod +x "$sb/.agent/scripts/adapter"
    return 0
}

echo "TEST: a root of several distros: worktree_remove.sh --path --type project takes a worktree of a distro's home repository"
sb="$(make_sandbox)"
make_distro_proj "$sb"
homeA="$sb/projects/fam/dA/famhome"
add_worktree "$homeA" "$sb/projects/fam/worktrees/skill-dA" "skill/research-20261209-101010-1"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/projects/fam/worktrees/skill-dA" --type project --project fam 2>&1)" || rc=$?
check "removed from the workspace root (rc=$rc)" test "$rc" -eq 0 -a ! -e "$sb/projects/fam/worktrees/skill-dA"

echo "TEST: a root of several distros: a research PR of a distro's home repository, merged from inside the distro, has its worktree removed"
sb="$(make_sandbox)"
make_distro_proj "$sb"
homeA="$sb/projects/fam/dA/famhome"; hm_remote="$homeA.hremote.git"
hbr="skill/research-20261209-101010-1"
hwt="$sb/projects/fam/worktrees/skill-fam-research-20261209-101010-1"
add_worktree "$homeA" "$hwt" "$hbr" push
write_pr_fixture "$sb" "$hm_remote" "$hbr"
rc=0; out="$(cd "$homeA" && PATH="$sb/stubbin:$PATH" GH_FIXTURES_DIR="$sb/gh_fixtures" GH_CALL_LOG="$sb/gh_calls.log" \
    GH_MERGE_EXIT=0 MERGE_PR_CI_POLL_SECONDS=0 MERGE_PR_CI_GRACE_SECONDS=5 \
    "$sb/.agent/scripts/merge_pr.sh" --pr "$PR" --no-wait --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (rc=$rc)" test "$rc" -eq 0
check "merged" grep -qF -- "pr merge $PR" "$sb/gh_calls.log"
check "the skill worktree removed" test ! -e "$hwt"
check "no cleanup warning" bash -c "! grep -q 'Worktree removal failed' <<<\"\$1\"" _ "$out"
check "local branch deleted in the distro's home repository" bash -c "! git -C '$homeA' show-ref --verify --quiet 'refs/heads/$hbr'"

echo "TEST: a root of several distros: worktree_enter.sh and worktree_remove.sh --skill take the caller's distro's worktree, never another distro's newer one"
sb="$(make_sandbox)"
make_distro_proj "$sb"
homeA="$sb/projects/fam/dA/famhome"; homeB="$sb/projects/fam/dB/famhome"
wtA="$sb/projects/fam/worktrees/skill-fam-research-20261209-101010-1"
wtB="$sb/projects/fam/worktrees/skill-fam-research-20261209-202020-1"
add_worktree "$homeA" "$wtA" "skill/research-20261209-101010-1"
add_worktree "$homeB" "$wtB" "skill/research-20261209-202020-1"
rc=0; out="$(cd "$homeA" && "$sb/.agent/scripts/worktree_enter.sh" --skill research --type project --project fam --print-path 2>&1)" || rc=$?
check "enter from distro A: exit 0 (rc=$rc)" test "$rc" -eq 0
check "enter from distro A: distro A's worktree" test "$(tail -n 1 <<<"$out")" = "$wtA"
rc=0; out="$(cd "$homeB" && "$sb/.agent/scripts/worktree_enter.sh" --skill research --type project --project fam --print-path 2>&1)" || rc=$?
check "enter from distro B: distro B's worktree" test "$(tail -n 1 <<<"$out")" = "$wtB"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_enter.sh" --skill research --type project --project fam --print-path 2>&1)" || rc=$?
check "enter where the lookup refuses: exit 1 (rc=$rc)" test "$rc" -eq 1
check "enter where the lookup refuses: says which cannot be told" grep -q "of 2 repositories" <<<"$out"
check "enter where the lookup refuses: shows the lookup's error" grep -q "this root holds several distros" <<<"$out"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --skill research --type project --project fam 2>&1)" || rc=$?
check "remove where the lookup refuses: exit 1 (rc=$rc)" test "$rc" -eq 1
check "remove where the lookup refuses: both kept" test -d "$wtA" -a -d "$wtB"
rc=0; out="$(cd "$homeA" && "$sb/.agent/scripts/worktree_remove.sh" --skill research --type project --project fam 2>&1)" || rc=$?
check "remove from distro A: exit 0 (rc=$rc)" test "$rc" -eq 0
check "remove from distro A: distro A's removed" test ! -e "$wtA"
check "remove from distro A: distro B's newer one kept" test -d "$wtB"
rc=0; out="$(cd "$homeA" && "$sb/.agent/scripts/worktree_remove.sh" --skill research --type project --project fam 2>&1)" || rc=$?
check "remove from distro A again: none found, exit 1 (rc=$rc)" test "$rc" -eq 1
check "remove from distro A again: distro B's kept" test -d "$wtB"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_enter.sh" --skill research --type project --project fam --print-path 2>&1)" || rc=$?
check "one repository's worktrees left: taken even where the lookup refuses (rc=$rc)" test "$(tail -n 1 <<<"$out")" = "$wtB"
# A newer candidate git cannot read (a worktree whose admin folder is gone:
# no repository identity, and git does not look above it) counts as a
# repository of its own: the refusal stands, and neither is taken.
wtX="$sb/projects/fam/worktrees/skill-fam-research-20261209-303030-1"
mkdir -p "$wtX"
printf 'gitdir: %s\n' "$sb/pruned-admin-dir" > "$wtX/.git"
check "the unreadable candidate has no repository identity" bash -c "! git -C '$wtX' rev-parse --git-common-dir >/dev/null 2>&1"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_enter.sh" --skill research --type project --project fam --print-path 2>&1)" || rc=$?
check "an unreadable candidate beside one repository's: refused, exit 1 (rc=$rc)" test "$rc" -eq 1
check "an unreadable candidate: counted as a repository" grep -q "of 2 repositories" <<<"$out"
check "an unreadable candidate: listed as repository unknown" grep -qF "$wtX (repository unknown)" <<<"$out"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --skill research --type project --project fam 2>&1)" || rc=$?
check "remove with an unreadable candidate: exit 1 (rc=$rc)" test "$rc" -eq 1
check "remove with an unreadable candidate: both kept" test -d "$wtX" -a -d "$wtB"

# A git root with its own origin whose home_repo names another repository
# under it (famhome, a nested repository with an origin of its own).
make_git_root_with_home() {  # <sb>
    local sb="$1"
    make_home_proj "$sb"
    make_repo_with_origin "$sb/projects/fam" premote
    printf 'famhome/\nworktrees/\n' > "$sb/projects/fam/.git/info/exclude"
    return 0
}

echo "TEST: a PR number open in the root's repository and in the home repository: refused, and --repo <home> merges the research PR as the project's"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
home="$sb/projects/fam/famhome"; hm_remote="$home.hremote.git"; pj_remote="$sb/projects/fam.premote.git"
hbr="skill/research-20261209-101010-1"
hwt="$sb/projects/fam/worktrees/skill-fam-research-20261209-101010-1"
add_worktree "$home" "$hwt" "$hbr" push
write_pr_fixture "$sb" "$hm_remote" "$hbr"
write_pr_fixture "$sb" "$pj_remote" feature/issue-9
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 2" test "$rc" -eq 2
check "says both project repositories" grep -q "is open in the project's repository and in its home repository" <<<"$out"
check "names --repo" grep -q "Pass --repo <owner/repo>" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"
rc=0; out="$(run_merge "$sb" --repo "$hm_remote" --no-roadmap-update 2>&1)" || rc=$?
check "--repo <home>: exit 0 (rc=$rc)" test "$rc" -eq 0
check "--repo <home>: banner names the skill" grep -q "Merging PR #$PR (skill research)" <<<"$out"
check "--repo <home>: merged" grep -qF -- "pr merge $PR -R $hm_remote" "$sb/gh_calls.log"
check "--repo <home>: reads the project's ci_wait" grep -qF "ci_wait=wait (default: no ci_wait key in .agent/projects.d/fam)" <<<"$out"
check "--repo <home>: the skill worktree removed" test ! -e "$hwt"
check "--repo <home>: local branch deleted in the home repository" bash -c "! git -C '$home' show-ref --verify --quiet 'refs/heads/$hbr'"
: > "$sb/gh_calls.log"
write_pr_fixture "$sb" "$pj_remote" "$hbr"
rc=0; out="$(run_merge "$sb" --repo "$pj_remote" --no-roadmap-update 2>&1)" || rc=$?
check "--repo <the root's own> for a research branch while the home is another: still refused" test "$rc" -eq 1
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: without --repo, a research PR in the root's own repository while the home is another: refused, nothing merged"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
pj_remote="$sb/projects/fam.premote.git"
hbr="skill/research-20261209-101010-1"
add_worktree "$sb/projects/fam" "$sb/projects/fam/worktrees/skill-root-r" "$hbr" push
write_pr_fixture "$sb" "$pj_remote" "$hbr"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "says such worktrees are made only in the home" grep -q "made only in its home repository" <<<"$out"
check "names the home" grep -qF "The project's home repository: $sb/projects/fam/famhome" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"
check "the worktree kept" test -d "$sb/projects/fam/worktrees/skill-root-r"
echo "TEST: without --repo, a research PR in the root's own repository while the home lookup refused: refused, showing why"
printf '#!/usr/bin/env bash\necho "ERROR: repos failed" >&2\nexit 1\n' > "$sb/.agent/scripts/adapter"
: > "$sb/gh_calls.log"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "says the home could not be asked" grep -q "could not be asked" <<<"$out"
check "shows the lookup's error" grep -q "repos failed" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a git root with no origin: a research PR of its home repository is still found and merged"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
git -C "$sb/projects/fam" remote remove origin
home="$sb/projects/fam/famhome"; hm_remote="$home.hremote.git"
hbr="skill/inspiration-tracker-20261209-101010-1"
hwt="$sb/projects/fam/worktrees/skill-fam-inspiration-tracker-20261209-101010-1"
add_worktree "$home" "$hwt" "$hbr" push
write_pr_fixture "$sb" "$hm_remote" "$hbr"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (rc=$rc)" test "$rc" -eq 0
check "merged" grep -qF -- "pr merge $PR -R $hm_remote" "$sb/gh_calls.log"
check "the skill worktree removed" test ! -e "$hwt"
echo "TEST: a git root with no origin and no home of its own: still refused naming the missing origin"
sb="$(make_sandbox)"
make_repo_with_origin "$sb/projects/fam" premote
git -C "$sb/projects/fam" remote remove origin
echo "fam single_project $sb/projects/fam" >> "$sb/.agent/projects.local"
write_pr_fixture "$sb" "${sb}.remote.git" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1" test "$rc" -eq 1
check "names the missing origin" grep -q "has no 'origin' remote configured" <<<"$out"

echo "TEST: a git root with no origin whose home lookup refused: the refusal names the missing origin and shows the lookup's error"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
git -C "$sb/projects/fam" remote remove origin
printf '#!/usr/bin/env bash\necho "ERROR: repos failed" >&2\nexit 1\n' > "$sb/.agent/scripts/adapter"
write_pr_fixture "$sb" "${sb}.remote.git" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "names the missing origin" grep -q "has no 'origin' remote configured" <<<"$out"
check "shows the home lookup's error" grep -q "repos failed" <<<"$out"

echo "TEST: --repo names the home repository by its GitHub slug in another case: still merged as the project's research PR"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
home="$sb/projects/fam/famhome"
gh_home="$sb/fake_remotes/github.com/Org/FamHome.git"
mkdir -p "$(dirname "$gh_home")"; mv "$home.hremote.git" "$gh_home"
git -C "$home" remote set-url origin "$gh_home"
hbr="skill/research-20261209-101010-1"
hwt="$sb/projects/fam/worktrees/skill-fam-research-20261209-101010-1"
add_worktree "$home" "$hwt" "$hbr" push
write_pr_fixture "$sb" "org/famhome" "$hbr"
rc=0; out="$(run_merge "$sb" --repo org/famhome --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (rc=$rc)" test "$rc" -eq 0
check "banner names the skill" grep -q "Merging PR #$PR (skill research)" <<<"$out"
check "the skill worktree removed" test ! -e "$hwt"

echo "TEST: a home repository gh cannot ask stops a workspace PR of the number (issue #173), and --type workspace merges it"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
make_home_proj "$sb"
hm_remote="$sb/projects/fam/famhome.hremote.git"
: > "$sb/gh_fixtures/fail_$(printf '%s' "$hm_remote" | tr '/' '_')"
wt="$sb/worktrees/workspace/skill-workspace-research-20261115-101010-123456789"
add_worktree "$sb" "$wt" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "says the home repository could not be asked" grep -q "could not be asked" <<<"$out"
check "shows gh's error" grep -q "Bad credentials" <<<"$out"
check "names --type workspace" grep -q "Pass --type workspace" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"
check "the workspace worktree kept" test -d "$wt"
rc=0; out="$(run_merge "$sb" --type workspace --no-roadmap-update 2>&1)" || rc=$?
check "--type workspace: exit 0 (rc=$rc)" test "$rc" -eq 0
check "--type workspace: merged" grep -qF -- "pr merge $PR -R $remote" "$sb/gh_calls.log"
check "--type workspace: the workspace worktree removed" test ! -e "$wt"
: > "$sb/gh_calls.log"
write_pr_fixture "$sb" "$remote" feature/issue-1
rm -f "$sb/gh_fixtures/pr_view_$(printf '%s' "$remote" | tr '/' '_')_${PR}.json"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "found nowhere: exit 1" test "$rc" -eq 1
check "found nowhere: shows gh's error for the home repository" grep -q "Bad credentials" <<<"$out"

echo "TEST: a home repository gh cannot ask stops a PR of the number in the root's own repository, naming --repo"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
hm_remote="$sb/projects/fam/famhome.hremote.git"; pj_remote="$sb/projects/fam.premote.git"
: > "$sb/gh_fixtures/fail_$(printf '%s' "$hm_remote" | tr '/' '_')"
write_pr_fixture "$sb" "$pj_remote" feature/issue-9
rc=0; out="$(run_merge "$sb" --no-roadmap-update --report-only 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "says the home repository could not be asked" grep -q "could not be asked" <<<"$out"
check "names --repo and the package-PR cleanup" grep -q "merged as a package pull request" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a refused home lookup (a root of several distros asked from outside a distro) stops a workspace PR of the number, and --type workspace merges it"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
make_distro_proj "$sb"
wt="$sb/worktrees/workspace/skill-workspace-research-20261115-101010-123456789"
add_worktree "$sb" "$wt" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "says the home repository could not be asked" grep -q "could not be asked" <<<"$out"
check "shows the lookup's refusal" grep -q "this root holds several distros" <<<"$out"
check "names --type workspace" grep -q "Pass --type workspace" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"
check "the workspace worktree kept" test -d "$wt"
rc=0; out="$(run_merge "$sb" --type workspace --no-roadmap-update 2>&1)" || rc=$?
check "--type workspace: exit 0 (rc=$rc)" test "$rc" -eq 0
check "--type workspace: merged" grep -qF -- "pr merge $PR -R $remote" "$sb/gh_calls.log"

echo "TEST: a refused home lookup stops a PR of the number in the root's own repository, naming --repo"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
pj_remote="$sb/projects/fam.premote.git"
printf '#!/usr/bin/env bash\necho "ERROR: repos failed" >&2\nexit 1\n' > "$sb/.agent/scripts/adapter"
write_pr_fixture "$sb" "$pj_remote" feature/issue-9
rc=0; out="$(run_merge "$sb" --no-roadmap-update --report-only 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "says the home repository could not be asked" grep -q "could not be asked" <<<"$out"
check "names --repo" grep -q "Pass --repo <owner/repo>" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a home repository with no origin stops a workspace PR of the number"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
make_home_proj "$sb"
git -C "$sb/projects/fam/famhome" remote remove origin
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1 (rc=$rc)" test "$rc" -eq 1
check "names the home's missing origin" grep -q "has no 'origin' remote configured" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a project with no home repository at all (home_repo unset on a non-git root): a workspace PR still merges"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
make_home_proj "$sb" ""
wt="$sb/worktrees/workspace/skill-workspace-research-20261115-101010-123456789"
add_worktree "$sb" "$wt" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (rc=$rc)" test "$rc" -eq 0
check "merged" grep -qF -- "pr merge $PR -R $remote" "$sb/gh_calls.log"

echo "TEST: a malformed project settings file stops a workspace PR only as a refused home lookup, naming --type workspace, which merges it"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
make_home_proj "$sb"
printf 'home_repo=famhome\nci_wait=sometimes\n' > "$sb/.agent/projects.d/fam"
wt="$sb/worktrees/workspace/skill-workspace-research-20261115-101010-123456789"
add_worktree "$sb" "$wt" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 1, not the settings stop's 2 (rc=$rc)" test "$rc" -eq 1
check "says the home repository could not be asked" grep -q "could not be asked" <<<"$out"
check "shows the settings error" grep -q "is invalid (run: project_setting.sh check fam)" <<<"$out"
check "names --type workspace" grep -q "Pass --type workspace" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"
rc=0; out="$(run_merge "$sb" --type workspace --no-roadmap-update 2>&1)" || rc=$?
check "--type workspace: exit 0 (rc=$rc)" test "$rc" -eq 0
check "--type workspace: merged" grep -qF -- "pr merge $PR -R $remote" "$sb/gh_calls.log"
check "--type workspace: the workspace worktree removed" test ! -e "$wt"

echo "TEST: a malformed project settings file stops a PR of the root's own repository with exit 2 (its merge reads that file)"
sb="$(make_sandbox)"
make_git_root_with_home "$sb"
pj_remote="$sb/projects/fam.premote.git"
printf 'home_repo=famhome\nci_wait=sometimes\n' > "$sb/.agent/projects.d/fam"
write_pr_fixture "$sb" "$pj_remote" feature/issue-9
rc=0; out="$(run_merge "$sb" --no-roadmap-update --report-only 2>&1)" || rc=$?
check "exit 2 (rc=$rc)" test "$rc" -eq 2
check "shows the settings error" grep -q "is invalid (run: project_setting.sh check fam)" <<<"$out"
check "nothing pushed or merged" grep -q "Nothing was pushed or merged." <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a home clone whose origin is the root's own: a research PR is found once and its worktree removed from the home clone"
sb="$(make_sandbox)"
make_repo_with_origin "$sb/projects/fam" premote
pj_remote="$sb/projects/fam.premote.git"
git clone --quiet "$pj_remote" "$sb/projects/fam/famhome"
printf 'famhome/\nworktrees/\n' > "$sb/projects/fam/.git/info/exclude"
mkdir -p "$sb/.agent/project_types/hometype" "$sb/.agent/projects.d"
: > "$sb/.agent/project_types/hometype/adapter.sh"
echo "fam hometype $sb/projects/fam" >> "$sb/.agent/projects.local"
printf 'home_repo=famhome\n' > "$sb/.agent/projects.d/fam"
printf '#!/usr/bin/env bash\ncase " $* " in *" repos "*) echo "famhome:%s"; exit 0 ;; esac\nexit 1\n' \
    "$sb/projects/fam/famhome" > "$sb/.agent/scripts/adapter"
chmod +x "$sb/.agent/scripts/adapter"
home="$sb/projects/fam/famhome"
hbr="skill/research-20261209-101010-1"
hwt="$sb/projects/fam/worktrees/skill-fam-research-20261209-101010-1"
add_worktree "$home" "$hwt" "$hbr" push
write_pr_fixture "$sb" "$pj_remote" "$hbr"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (rc=$rc)" test "$rc" -eq 0
check "no collision" bash -c "! grep -q 'is open in the project' <<<\"\$1\"" _ "$out"
check "asked once" test "$(grep -c "^pr view $PR -R $pj_remote --json state," "$sb/gh_calls.log")" -eq 1
check "the skill worktree removed" test ! -e "$hwt"
check "local branch deleted in the home clone" bash -c "! git -C '$home' show-ref --verify --quiet 'refs/heads/$hbr'"

echo "TEST: wt_home_lookup_dir: the caller's directory only when it is of the root's own project"
sb="$(make_sandbox)"
make_home_proj "$sb"
make_repo_with_origin "$sb/projects/fam/kid" kremote
echo "kid single_project $sb/projects/fam/kid" >> "$sb/.agent/projects.local"
lookup_dir() {  # <sb> <root> <caller>
    (cd "$3" && source "$1/.agent/scripts/_worktree_helpers.sh" && source "$1/.agent/scripts/_resolve_work_plans_dir.sh" \
        && wt_home_lookup_dir "$2" "$3")
}
check "a caller in the root's own home repository: the caller" \
    test "$(lookup_dir "$sb" "$sb/projects/fam" "$sb/projects/fam/famhome")" = "$sb/projects/fam/famhome"
check "a caller in a separately registered project under the root: the root" \
    test "$(lookup_dir "$sb" "$sb/projects/fam" "$sb/projects/fam/kid")" = "$sb/projects/fam"
check "a caller outside the root: the root" \
    test "$(lookup_dir "$sb" "$sb/projects/fam" "$sb")" = "$sb/projects/fam"

# ======================================================== other branches ===
echo "TEST: a branch that is neither an issue nor a skill branch is refused"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
for br in feature/something skill/research skill/research-2026-1010; do
    write_pr_fixture "$sb" "$remote" "$br"
    rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
    check "$br: exit 1" test "$rc" -eq 1
    check "$br: names the skill pattern" grep -q 'skill/<name>-<YYYYMMDD>-<HHMMSS>\[-<n>\] (skill worktree)' <<<"$out"
done
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a skill-shaped branch for a skill not on the allowlist is refused (it would skip the enforced gate)"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
for br in skill/handmade-20261115-101010 skill/research-x-20261115-101010-1; do
    write_pr_fixture "$sb" "$remote" "$br"
    rc=0; out="$(run_merge "$sb" --no-roadmap-update --report-only 2>&1)" || rc=$?
    check "$br: exit 1" test "$rc" -eq 1
    check "$br: not taken as a skill PR" bash -c "! grep -q 'Merging PR' <<<\"\$1\"" _ "$out"
    check "$br: names the allowlist" grep -q "one of the skill worktree allowlist: research inspiration-tracker onboard-project" <<<"$out"
done
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

echo "TEST: a skill branch in the other repository type, or from a fork, is not merged as a skill PR"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
make_registered_proj "$sb"
pj_remote="$sb/projects/proj.premote.git"
write_pr_fixture "$sb" "$remote" "skill/onboard-project-20261115-090000-1"
rc=0; out="$(run_merge "$sb" --type workspace --no-roadmap-update 2>&1)" || rc=$?
check "onboard-project on the workspace: exit 1" test "$rc" -eq 1
check "onboard-project on the workspace: says why" grep -q "'onboard-project' makes project worktrees only" <<<"$out"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
fx="$sb/gh_fixtures/pr_view_$(printf '%s' "$remote" | tr '/' '_')_${PR}.json"
jq -c '. + {isCrossRepository: true}' "$fx" > "$fx.new" && mv "$fx.new" "$fx"
rc=0; out="$(run_merge "$sb" --type workspace --no-roadmap-update 2>&1)" || rc=$?
check "fork skill PR: exit 1" test "$rc" -eq 1
check "fork skill PR: says why" grep -q "is from a fork; a skill pull request is merged only" <<<"$out"
check "nothing merged" bash -c "! grep -q '^pr merge' '$sb/gh_calls.log' 2>/dev/null"

# =================================================== remote branch delete ===
echo "TEST: a refused remote delete names the branch and ends 'cleanup incomplete', merged, exit 0"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR" push
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
printf '#!/bin/sh\nwhile read -r old new ref; do\n  case "$new" in 0000000000000000000000000000000000000000) echo "deletes are refused here" >&2; exit 1 ;; esac\ndone\n' > "$remote/hooks/pre-receive"
chmod +x "$remote/hooks/pre-receive"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (merged)" test "$rc" -eq 0
check "warning names the branch" grep -q "Could not delete remote branch '$SKILL_BR'" <<<"$out"
check "git's own stderr shown" grep -q "deletes are refused here" <<<"$out"
check "banner says cleanup incomplete" grep -q "merged, but cleanup incomplete" <<<"$out"
check "branch still on origin" has_ref "$remote" "$SKILL_BR"

echo "TEST: a remote branch that only tail-matches (x/<branch>) is not taken for the PR's branch"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR"
git -C "$sb" push --quiet origin "$SKILL_BR:refs/heads/x/$SKILL_BR"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "already gone reported" grep -q "Remote branch already gone" <<<"$out"
check "no incomplete banner" bash -c "! grep -q 'cleanup incomplete' <<<\"\$1\"" _ "$out"
check "the other branch untouched" has_ref "$remote" "x/$SKILL_BR"

echo "TEST: a push --delete that finds the ref already gone (auto-delete race) counts as gone"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
# The first ls-remote answers "present" (rc 0), as it would just before
# GitHub's auto-delete lands; push --delete then fails with a localized
# message (no English "remote ref does not exist" to match on); every
# other git call, the second ls-remote included, is the real git.
real_git="$(command -v git)"
cat > "$sb/stubbin/git" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do
    if [ "\$a" = ls-remote ] && [ ! -e "$sb/lsr.seen" ]; then : > "$sb/lsr.seen"; exit 0; fi
    if [ "\$a" = --delete ]; then echo "erreur : impossible de supprimer la référence distante" >&2; exit 1; fi
done
exec $(printf '%q' "$real_git") "\$@"
EOF
chmod +x "$sb/stubbin/git"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
rm -f "$sb/stubbin/git"
check "exit 0" test "$rc" -eq 0
check "already gone reported" grep -q "Remote branch already gone" <<<"$out"
check "no warning" bash -c "! grep -q 'Could not delete remote branch' <<<\"\$1\"" _ "$out"
check "no incomplete banner" bash -c "! grep -q 'cleanup incomplete' <<<\"\$1\"" _ "$out"

echo "TEST: a PR from a fork leaves origin's same-named branch, and the local worktree and branch, alone"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
fork_br="feature/issue-9"
add_worktree "$sb" "$sb/worktrees/workspace/issue-workspace-9" "$fork_br" push
write_pr_fixture "$sb" "$remote" "$fork_br"
fx="$sb/gh_fixtures/pr_view_$(printf '%s' "$remote" | tr '/' '_')_${PR}.json"
jq -c '. + {isCrossRepository: true}' "$fx" > "$fx.new" && mv "$fx.new" "$fx"
rc=0; out="$(run_merge "$sb" --no-roadmap-update --report-only 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "says it is a fork PR" grep -q "Remote branch left alone: PR #$PR is from a fork" <<<"$out"
check "origin's branch survives" has_ref "$remote" "$fork_br"
check "says the local worktree is left alone" grep -q "Local worktree left alone: PR #$PR is from a fork" <<<"$out"
check "the local worktree survives" test -d "$sb/worktrees/workspace/issue-workspace-9"
check "the local branch survives" has_ref "$sb" "$fork_br"
check "no incomplete banner" bash -c "! grep -q 'cleanup incomplete' <<<\"\$1\"" _ "$out"

echo "TEST: a merged branch with its own commit and no upstream is deleted after main is synced"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
wt="$sb/worktrees/workspace/skill-a"
add_worktree "$sb" "$wt" "$SKILL_BR"
git -C "$wt" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m "skill work"
# Pushed without -u, as worktree_create.sh's --no-track branch is: no upstream.
git -C "$wt" push --quiet origin "$SKILL_BR"
check "the branch has no upstream" bash -c "! git -C '$wt' rev-parse --abbrev-ref '@{upstream}' >/dev/null 2>&1"
git -C "$sb" worktree remove "$wt"
# GitHub's merge (the gh stub merges nothing): a merge commit on origin's main.
upd="$(mktemp -d -p "$SANDBOX")"
git clone --quiet "$remote" "$upd/c"
git -C "$upd/c" -c user.name=t -c user.email=t@t merge --quiet --no-ff -m "Merge PR" "origin/$SKILL_BR"
git -C "$upd/c" push --quiet origin main
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "local branch deleted" bash -c "! git -C '$sb' show-ref --verify --quiet 'refs/heads/$SKILL_BR'"
check "no kept-branch warning" bash -c "! grep -q 'Kept local branch' <<<\"\$1\"" _ "$out"
check "banner: merged, cleaned up, and synced" grep -q "merged, cleaned up, and synced" <<<"$out"

echo "TEST: a local branch git will not delete is reported with git's stderr and ends 'cleanup incomplete'"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR" push
git -C "$sb/worktrees/workspace/skill-a" -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m unpushed
git -C "$sb" worktree remove "$sb/worktrees/workspace/skill-a"
write_pr_fixture "$sb" "$remote" "$SKILL_BR"
rc=0; out="$(run_merge "$sb" --no-roadmap-update 2>&1)" || rc=$?
check "exit 0 (merged)" test "$rc" -eq 0
check "warning names the kept branch" grep -q "Kept local branch '$SKILL_BR'" <<<"$out"
check "git's own stderr shown" grep -q "not fully merged" <<<"$out"
check "banner says cleanup incomplete" grep -q "merged, but cleanup incomplete" <<<"$out"
check "local branch still there" has_ref "$sb" "$SKILL_BR"

echo "TEST: an issue branch's remote delete uses the same rule: an already-gone branch is no warning"
sb="$(make_sandbox)"; remote="${sb}.remote.git"
add_worktree "$sb" "$sb/worktrees/workspace/issue-workspace-9" feature/issue-9
write_pr_fixture "$sb" "$remote" feature/issue-9
rc=0; out="$(run_merge "$sb" --no-roadmap-update --report-only 2>&1)" || rc=$?
check "exit 0" test "$rc" -eq 0
check "already gone reported" grep -q "Remote branch already gone" <<<"$out"
check "no incomplete banner" bash -c "! grep -q 'cleanup incomplete' <<<\"\$1\"" _ "$out"
check "banner: cleaned up" grep -q "merged, cleaned up, and synced" <<<"$out"

# ================================================= worktree_remove --path ===
echo "TEST: worktree_remove.sh --path refuses a main checkout and a sub-folder of a worktree"
sb="$(make_sandbox)"
add_worktree "$sb" "$sb/worktrees/workspace/skill-a" "$SKILL_BR"
mkdir -p "$sb/worktrees/workspace/skill-a/sub"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb" --type workspace 2>&1)" || rc=$?
check "main checkout: exit 1" test "$rc" -eq 1
check "main checkout: says why" grep -q "is a main checkout, not a linked worktree" <<<"$out"
check "main checkout still there" test -d "$sb/.git"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/worktrees/workspace/skill-a/sub" --type workspace 2>&1)" || rc=$?
check "sub-folder: exit 1" test "$rc" -eq 1
check "sub-folder: says why" grep -q "is not a git worktree's top folder" <<<"$out"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/worktrees/workspace/skill-a" --skill research --type workspace 2>&1)" || rc=$?
check "--path with --skill: exit 1" test "$rc" -eq 1
check "--path with --skill: mutually exclusive" grep -q "mutually exclusive" <<<"$out"
check "worktree still there" test -d "$sb/worktrees/workspace/skill-a"

echo "TEST: worktree_remove.sh --path refuses a package worktree's entry and a worktree of another repository than --type names"
sb="$(make_sandbox)"
pkg="$sb/worktrees/workspace/issue-workspace-5"
mkdir -p "$pkg"
printf 'x\t.\tfeature/issue-5\nx\tsrc/a\tfeature/a-issue-5\n' > "$pkg/.worktree-repos"
add_worktree "$sb" "$pkg/src/a" feature/a-issue-5
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$pkg/src/a" --type workspace 2>&1)" || rc=$?
check "package entry: exit 1" test "$rc" -eq 1
check "package entry: says why" grep -q "is an entry of the package worktree" <<<"$out"
check "package entry still there" test -d "$pkg/src/a"
make_registered_proj "$sb"
add_worktree "$sb/projects/proj" "$sb/projects/proj/worktrees/skill-p" "skill/onboard-project-20261115-090000-1"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/projects/proj/worktrees/skill-p" --type workspace 2>&1)" || rc=$?
check "project worktree as --type workspace: exit 1" test "$rc" -eq 1
check "project worktree as --type workspace: says why" grep -q "is not a worktree of the workspace repository" <<<"$out"
check "project worktree still there" test -d "$sb/projects/proj/worktrees/skill-p"
add_worktree "$sb" "$sb/worktrees/workspace/skill-w" "$SKILL_BR"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/worktrees/workspace/skill-w" --type project 2>&1)" || rc=$?
check "workspace worktree as --type project: exit 1" test "$rc" -eq 1
check "workspace worktree as --type project: says why" grep -q "is not a worktree of the project repository" <<<"$out"
check "workspace worktree still there" test -d "$sb/worktrees/workspace/skill-w"
rc=0; out="$(cd "$sb" && "$sb/.agent/scripts/worktree_remove.sh" --path "$sb/projects/proj/worktrees/skill-p" --type project 2>&1)" || rc=$?
check "project worktree as --type project: removed" test "$rc" -eq 0 -a ! -e "$sb/projects/proj/worktrees/skill-p"

echo ""
echo "test_merge_pr_skill: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
