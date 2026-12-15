#!/usr/bin/env bash
# .agent/scripts/tests/test_package_issue_loop.sh
# The run-issue loop for an issue of a package repository in a
# multi-repository project (issue 429, ADR-0012 package worktrees).
#
# Synthetic and offline: a workspace repository made from this tree's
# scripts, one registered ros2_colcon project "demo" whose hosting folder
# lies inside the workspace tree (so a package worktree's top folder has
# the workspace's main checkout as its git toplevel), two package
# repositories pkg_a and pkg_b with scp-form origins served from local bare
# repositories through a GIT_SSH_COMMAND stub, and a stub `gh` that logs
# every call and resolves a checkout's repository the way real gh does: a
# remote marked by `gh repo set-default` first, then upstream, github,
# origin. pkg_b carries its own, merged, issue 7 records, so the sibling
# has the same issue number as the issue being driven.
#
# Directories: H the project's hosting folder (the session root); C the
# package worktree for owner/pkg_a#7; A its pkg_a checkout (the owning
# repository); B its pkg_b checkout (a sibling); C2 and A2/B2 the same for
# owner/pkg_b#7, where pkg_b owns.
#
# Run: bash .agent/scripts/tests/test_package_issue_loop.sh
#
# Selection declaration for run_script_tests.sh --files (issue #465): what
# this suite runs through other scripts, farther from it than
# suites_for_files.sh follows on its own.
# covers: .agent/project_types/ros2_colcon/adapter.sh
# covers: .agent/project_types/single_project/adapter.sh
# covers: .agent/scripts/check_private_sources.sh
# covers: .agent/scripts/private_folder.sh .agent/scripts/worktree_list.sh

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Issue 393: the real root and the one EXIT trap come from
# _records_sandbox.sh; the records scripts run from this suite's own sandbox
# copies, never in place.
source "$SCRIPT_DIR/_records_sandbox.sh"
REAL_AGENT="$RS_REAL_ROOT/.agent"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check() {  # <label> <condition-exit-status> [detail]
    if [[ "$2" -eq 0 ]]; then pass "$1"; else fail "$1${3:+ ($3)}"; fi
}

# One sandbox for the whole run, created at top level under $RS_ROOT so
# _records_sandbox.sh's trap removes it.
SANDBOX="$(mktemp -d -p "$RS_ROOT")"

unset WORKTREE_ISSUE WORK_PLANS_DIR_OVERRIDE PROGRESS_PERSISTENCE_STRICT
export GIT_CONFIG_GLOBAL="$SANDBOX/gitconfig" GIT_CONFIG_NOSYSTEM=1
printf '[init]\n\tdefaultBranch = main\n[user]\n\tname = t\n\temail = t@t\n' > "$GIT_CONFIG_GLOBAL"
export AGENT_NAME="Test Agent" AGENT_EMAIL="t@example.com"
export HOME="$SANDBOX/home"
mkdir -p "$HOME"

WS="$SANDBOX/ws"
S="$WS/.agent/scripts"
STUB="$SANDBOX/stubbin"
REM="$SANDBOX/remotes/github.com"
mkdir -p "$WS/.agent/projects.d" "$WS/.agent/project_types" "$STUB" "$REM/owner" "$SANDBOX/rosroot/fakefox"

# git@github.com:<owner>/<repo>.git is served from $REM/<owner>/<repo>.git.
printf '#!/usr/bin/env bash\ncd "%s" && eval "exec ${@: -1}"\n' "$REM" > "$STUB/fakessh"
export GIT_SSH_COMMAND="$STUB/fakessh"

cat > "$STUB/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s | cwd=%s\n' "$*" "$PWD" >> "${GH_LOG:?}"
cwd_repo() {  # the repository gh resolves in $PWD (see below), as owner/repo
    local pick="" r url nwo
    for r in $(git remote 2>/dev/null); do
        [ "$(git config --get "remote.$r.gh-resolved")" = base ] && pick="$r"
    done
    if [ -z "$pick" ]; then
        for r in upstream github origin; do
            git remote get-url "$r" >/dev/null 2>&1 && { pick="$r"; break; }
        done
    fi
    [ -n "$pick" ] || { echo "no git remotes found" >&2; return 1; }
    url=$(git remote get-url "$pick"); nwo="${url#*github.com[:/]}"; echo "${nwo%.git}"
}
# Pull-request reads and writes (case 14), only when GH_FIX names the
# fixture folder: pr_<owner>_<repo>_<M>.json answers `pr view`; `pr merge`
# exits GH_MERGE_EXIT (default 0); `pr comment` appends its body to
# comments_posted.md; `pr list` counts no open pull request; `api` answers
# empty lists. Without GH_FIX these exit 1, as before.
if [ -n "${GH_FIX:-}" ]; then
    case "$1 $2" in
        "pr view")
            num="$3"; shift 3; repo=""; fields=""; jqx=""
            while [ $# -gt 0 ]; do
                case "$1" in
                    -R|--repo) repo="$2"; shift 2 ;;
                    --json) fields="$2"; shift 2 ;;
                    --jq) jqx="$2"; shift 2 ;;
                    *) shift ;;
                esac
            done
            [ -n "$repo" ] || repo=$(cwd_repo) || exit 1
            if [ "$fields" = "mergeable,mergeStateStatus" ]; then
                echo '{"mergeable":"MERGEABLE","mergeStateStatus":"CLEAN"}'; exit 0
            fi
            f="$GH_FIX/pr_$(printf '%s' "$repo" | tr '/' '_')_${num}.json"
            [ -f "$f" ] || { echo "GraphQL: Could not resolve to a PullRequest with the number of '$num'." >&2; exit 1; }
            if [ -n "$jqx" ]; then jq -r "$jqx" "$f"; else cat "$f"; fi
            exit 0 ;;
        "pr merge") exit "${GH_MERGE_EXIT:-0}" ;;
        "pr comment")
            body=""
            while [ $# -gt 0 ]; do case "$1" in --body-file) body="$2"; shift 2 ;; *) shift ;; esac; done
            [ -n "$body" ] && cat "$body" >> "$GH_FIX/comments_posted.md"
            exit 0 ;;
        "pr list") echo 0; exit 0 ;;
        "api "*)
            case "$2" in
                --paginate) p="$3" ;;
                *) p="$2" ;;
            esac
            case "$p" in
                */check-runs) echo '{"check_runs":[]}' ;;
                */status) echo '{"state":"success","statuses":[]}' ;;
                */actions/workflows) echo '{"total_count":0,"workflows":[]}' ;;
                *) echo '[]' ;;
            esac
            exit 0 ;;
    esac
fi
case "$1 $2" in
    "issue view") echo '{"title":"Fix the thing","body":"b","comments":[]}'; exit 0 ;;
    "pr create") echo "https://github.com/owner/x/pull/1"; exit 0 ;;
    "repo view") ;;
    *) exit 1 ;;
esac
pick=""
for r in $(git remote 2>/dev/null); do
    [ "$(git config --get "remote.$r.gh-resolved")" = base ] && pick="$r"
done
if [ -z "$pick" ]; then
    for r in upstream github origin; do
        git remote get-url "$r" >/dev/null 2>&1 && { pick="$r"; break; }
    done
fi
[ -n "$pick" ] || { echo "no git remotes found" >&2; exit 1; }
url=$(git remote get-url "$pick"); nwo="${url#*github.com[:/]}"; nwo="${nwo%.git}"
if [[ " $* " == *" --jq "* ]]; then echo "$nwo"; else printf '{"nameWithOwner":"%s"}\n' "$nwo"; fi
EOF
printf '#!/usr/bin/env bash\nexit 1\n' > "$STUB/git-bug"
for t in colcon vcs; do printf '#!/usr/bin/env bash\nexit 0\n' > "$STUB/$t"; done
chmod +x "$STUB/"*
export PATH="$STUB:$PATH" GH_LOG="$SANDBOX/gh.log"
: > "$GH_LOG"

# The workspace: this tree's scripts and two project types, committed.
cp -r "$REAL_AGENT/scripts" "$S"
rm -rf "$S/tests"
cp -r "$REAL_AGENT/project_types/ros2_colcon" "$REAL_AGENT/project_types/single_project" "$WS/.agent/project_types/"
mkdir -p "$WS/.claude/skills/run-issue"
cp "$REAL_AGENT/../.claude/skills/run-issue/SKILL.md" "$WS/.claude/skills/run-issue/"
git -C "$WS" init -q
git -C "$WS" add -A
git -C "$WS" commit -q -m init

# The project "demo": hosting folder inside the workspace tree, no git of
# its own, one layer l1 holding pkg_a and pkg_b.
H="$WS/projects/demo"
M="$H/configs/manifest"
mkdir -p "$M/repos"
printf 'l1\n' > "$M/layers.txt"
printf 'git_url: file:///nonexistent/manifest.git\nbranch: fakefox\ndistro: fakefox\n' > "$M/bootstrap.yaml"
printf 'repositories:\n  pkg_a:\n    type: git\n    url: file:///x/pkg_a.git\n    version: main\n  pkg_b:\n    type: git\n    url: file:///x/pkg_b.git\n    version: main\n' > "$M/repos/l1.repos"
echo 'export SOURCED_LAYERS="base"' > "$SANDBOX/rosroot/fakefox/setup.bash"
echo "demo ros2_colcon $H" >> "$WS/.agent/projects.local"
# The underlay root comes from the environment (issue #265 part 4: no
# config file sets it), for every script this suite runs.
export ROS_ROOT_DIR="$SANDBOX/rosroot"
for r in pkg_a pkg_b; do
    git init -q --bare "$REM/owner/$r.git"
    seed="$SANDBOX/seed_$r"
    git init -q "$seed"
    echo "$r" > "$seed/README.md"
    if [[ "$r" == pkg_b ]]; then
        mkdir -p "$seed/.agent/work-plans/issue-7"
        printf -- '---\nissue: 7\n---\n\n# Issue #7 — pkg_b own issue 7\n\n## Plan Authored\n**Status**: complete\n**When**: 2026-11-01 10:00 -05:00\n**By**: x (y)\n**Plan**: `p` at `abc1234`\n' \
            > "$seed/.agent/work-plans/issue-7/progress.md"
    fi
    git -C "$seed" add -A
    git -C "$seed" commit -q -m init
    git -C "$seed" push -q "$REM/owner/$r.git" main
    rm -rf "$seed"
    git clone -q "git@github.com:owner/$r.git" "$H/layers/main/l1_ws/src/$r"
done

create() {  # worktree_create.sh from the session root H
    (cd "$H" && "$S/worktree_create.sh" "$@") > "$SANDBOX/create.log" 2>&1
}
create --issue owner/pkg_a#7 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b \
    || { cat "$SANDBOX/create.log"; echo "setup failed: package worktree owner/pkg_a#7"; exit 1; }
create --issue owner/pkg_b#7 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b \
    || { cat "$SANDBOX/create.log"; echo "setup failed: package worktree owner/pkg_b#7"; exit 1; }
create --issue owner/pkg_a#9 --type project --project demo --layer l1 --package-repos pkg_b \
    || { cat "$SANDBOX/create.log"; echo "setup failed: package worktree owner/pkg_a#9"; exit 1; }

C="$H/worktrees/issue-demo-owner-pkg_a-7"
A="$C/l1_ws/src/pkg_a"
B="$C/l1_ws/src/pkg_b"
C2="$H/worktrees/issue-demo-owner-pkg_b-7"
A2="$C2/l1_ws/src/pkg_b"
C9="$H/worktrees/issue-demo-owner-pkg_a-9"
B9="$C9/l1_ws/src/pkg_b"
PKG_B_HOSTED="$H/layers/main/l1_ws/src/pkg_b"

dp() {  # <cwd> <args...> -- dispatch_phase.sh; stdout+stderr, then rc= on the last line
    local cwd="$1"; shift
    local out rc
    out=$(cd "$cwd" && "$S/dispatch_phase.sh" "$@" 2>&1); rc=$?
    printf '%s\nrc=%s\n' "$out" "$rc"
}
heads() {  # every repository a misplaced write could land in
    local d
    for d in "$WS" "$A" "$B" "$PKG_B_HOSTED" "$A2" "$C2/l1_ws/src/pkg_a"; do
        printf '%s %s %s\n' "$d" "$(git -C "$d" rev-parse HEAD)" "$(git -C "$d" status --porcelain | tr '\n' ' ')"
    done
}
entry() {  # <type> [extra field lines...]
    local t="$1"; shift
    printf '## %s\n**Status**: complete\n**When**: 2026-11-10 10:00 -05:00\n**By**: t (m)\n' "$t"
    local l
    for l in "$@"; do printf '%s\n' "$l"; done
}
checkpoint_entry() {
    entry Checkpoint '**Decided-by**: owner' '**After**: plan' '**Decision**: proceed'
}

check "setup: a package worktree records a manifest; the owning entry is on feature/issue-7" \
    "$([[ -f "$C/.worktree-repos" && "$(git -C "$A" branch --show-current)" == feature/issue-7 \
          && "$(git -C "$B" branch --show-current)" == feature/pkg_a-issue-7 ]]; echo $?)"
# Creation without --base takes the pin of the owning repository (main for
# both here) as the base and records it (issue 429); a worktree with no
# owning entry (C9: pkg_b only, for an issue of pkg_a) has none.
check "setup: creation without --base records the owning repository's pin as base=" \
    "$([[ "$(head -n1 "$C/.worktree-repos")" == "# project=demo issue=owner/pkg_a#7 layer=l1 base=main" \
          && "$(head -n1 "$C2/.worktree-repos")" == "# project=demo issue=owner/pkg_b#7 layer=l1 base=main" \
          && "$(head -n1 "$C9/.worktree-repos")" == "# project=demo issue=owner/pkg_a#9 layer=l1" ]]; echo $?)" \
    "$(head -qn1 "$C/.worktree-repos" "$C2/.worktree-repos" "$C9/.worktree-repos")"
# C stands in for a worktree made before base= existed (pull request 445's
# worktrees): its header loses the field, and case 13 records it on resume.
strip_base() {  # <worktree>: the header without base=
    local m="$1/.worktree-repos"
    { head -n1 "$m" | sed 's/ base=[^ ]*//'; tail -n +2 "$m"; } > "$m.new" && mv "$m.new" "$m"
}
strip_base "$C"

# ------------------------------------------------------------------ case 1
echo "TEST: from the session root, owner/pkg_a#7 names the owning checkout A everywhere"
out=$(dp "$H" where --issue 'owner/pkg_a#7' --type project)
check "where prints A" "$([[ "$out" == "$A"$'\n'"rc=0" ]]; echo $?)" "$out"

out=$(dp "$H" next --issue 'owner/pkg_a#7' --type project --pr none)
check "next on an empty timeline: review-issue" "$([[ "$out" == "action=review-issue"* && "$out" == *"rc=0" ]]; echo $?)" "$out"

out=$(dp "$H" --issue 'owner/pkg_a#7' --skill review-issue --type project)
check "handoff: worktree=A, package_worktree=C, task line takes the number" \
    "$([[ "$out" == *"worktree=$A"$'\n'"package_worktree=$C"$'\n'"task=/review-issue 7"$'\n'* ]]; echo $?)" "$out"
check "handoff: the exit contract is A's timeline" \
    "$([[ "$out" == *"exit_contract=Append exactly one \`## Issue Review\` entry to $A/.agent/work-plans/issue-7/progress.md"* ]]; echo $?)" "$out"
check "handoff: conventions= says to cd into A at the head of every command chain" \
    "$([[ "$out" == *"conventions="*"Start every command chain with \`cd $A &&\`"* ]]; echo $?)" "$out"

# The implement handoff's exit contract names the writer and the run-issue
# skill by absolute path, so the printed command runs from inside A, which
# has no .agent/scripts of its own.
out=$(dp "$H" --issue 'owner/pkg_a#7' --skill implement --type project)
contract=$(sed -n 's/^exit_contract=//p' <<< "$out")
cmd=$(sed -n 's/.* via `\([^`]*\)` (entry on stdin).*/\1/p' <<< "$contract")
skill_doc=$(sed -n 's/.* in the shape `\([^`]*\)` step 4.*/\1/p' <<< "$contract")
check "implement handoff: the exit contract's command and skill are absolute paths that exist" \
    "$([[ "$cmd" == "$S/progress_append.sh 7 --title \"<issue title>\"" && -f "$skill_doc" && "$skill_doc" == /* ]]; echo $?)" "$contract"
cmd="${cmd//<issue title>/Fix the thing}"
a_before=$(git -C "$A" rev-parse HEAD)
out=$(cd "$A" && [[ ! -e .agent/scripts ]] && entry 'Issue Review' '**Issue**: #7' | eval "$cmd" 2>&1); rc=$?
check "the printed exit-contract command, run inside A (no .agent/scripts there), commits the entry in A" \
    "$([[ "$rc" -eq 0 && "$(git -C "$A" rev-parse HEAD)" != "$a_before" \
          && "$(git -C "$A" log -1 --format=%s)" == "progress: issue review for #7" ]]; echo $?)" "$out"
out=$(dp "$H" next --issue 'owner/pkg_a#7' --type project --pr none)
check "next reads A's timeline: an Issue Review there routes to plan-task" "$([[ "$out" == "action=plan-task"* ]]; echo $?)" "$out"
out=$(dp "$H" --check-exit --issue 'owner/pkg_a#7' --skill review-issue --type project --before 0)
check "check-exit counts A's entry and reports A's head" \
    "$([[ "$out" == "status=OK"$'\n'"sha=$(git -C "$A" rev-parse --short HEAD)"$'\n'"rc=0" ]]; echo $?)" "$out"

for _ in 1 2; do
    (cd "$A" && entry 'Local Review (Pre-Push)' '**Verdict**: needs-work' "**Branch**: feature/issue-7 at \`$(git -C "$A" rev-parse --short HEAD)\`" \
        | "$S/progress_append.sh" 7 >/dev/null 2>&1)
done
out=$(dp "$H" --issue 'owner/pkg_a#7' --skill review-code --type project)
check "review-code handoff counts rounds on A's branch (round 3 after two reviews); no recorded base: the bare --branch" \
    "$([[ "$out" == *"task=/review-code --branch --issue 7 (round 3:"* ]]; echo $?)" "$out"

gh_before=$(wc -l < "$GH_LOG")
dp "$H" next --issue 'owner/pkg_a#7' --type project --pr none >/dev/null
dp "$H" --check-exit --issue 'owner/pkg_a#7' --skill review-issue --type project --before 0 >/dev/null
check "next and check-exit call no gh" "$([[ "$(wc -l < "$GH_LOG")" -eq "$gh_before" ]]; echo $?)"

# ------------------------------------------------------------------ case 2
echo "TEST: the same number in the second repository, and a bare number"
out=$(dp "$H" where --issue 'owner/pkg_b#7' --type project)
check "owner/pkg_b#7 names the second worktree's pkg_b checkout" "$([[ "$out" == "$A2"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" --issue 'owner/pkg_b#7' --skill plan-task --type project)
check "its handoff: worktree= that checkout, package_worktree= the second worktree" \
    "$([[ "$out" == *"worktree=$A2"$'\n'"package_worktree=$C2"$'\n'* ]]; echo $?)" "$out"
out=$(dp "$H" where --issue 7 --type project)
check "bare 7 is refused with both qualified refs listed, not as 'no worktree found'" \
    "$([[ "$out" == *"--issue owner/pkg_a#7"* && "$out" == *"--issue owner/pkg_b#7"* \
          && "$out" != *"no project worktree found"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" next --issue 7 --type project --pr none)
check "next with bare 7 is refused the same way" \
    "$([[ "$out" == *"--issue owner/pkg_a#7"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" where --issue 'owner/pkg_c#7' --type project)
check "a qualified ref with no worktree: no project worktree found" \
    "$([[ "$out" == *"no project worktree found for issue owner/pkg_c#7"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" where --issue 'pkg_a#7' --type project)
check "a malformed ref is a usage error" "$([[ "$out" == *"--issue <owner/repo#N>"* && "$out" == *"rc=2" ]]; echo $?)" "$out"

# ------------------------------------------------------------------ case 3
echo "TEST: workspace and single-repository project issues are unchanged"
git -C "$WS" worktree add -q "$WS/worktrees/workspace/issue-workspace-7" -b feature/issue-7 >/dev/null 2>&1
WW="$WS/worktrees/workspace/issue-workspace-7"
# Every gh call (not only `repo view`) the dispatcher makes in this case,
# counted around each dispatcher call alone, so a gh call by setup
# (worktree_create.sh) is not mixed in.
# dp3 runs in a command substitution, so it records each call's count in
# a file rather than a variable.
: > "$SANDBOX/gh_by_dp"
dp3() {  # as dp, also appending the number of gh lines this call logged
    local n0 res
    n0=$(wc -l < "$GH_LOG")
    res=$(dp "$@")
    echo $(( $(wc -l < "$GH_LOG") - n0 )) >> "$SANDBOX/gh_by_dp"
    printf '%s\n' "$res"
}
out=$(dp3 "$WS" where --issue 7 --type workspace)
check "workspace issue: where prints its worktree" "$([[ "$out" == "$WW"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp3 "$WS" --issue 7 --skill implement --type workspace)
check "workspace issue: handoff worktree= its worktree, no package_worktree=" \
    "$([[ "$out" == *"worktree=$WW"$'\n'"task="* && "$out" != *"package_worktree="* ]]; echo $?)" "$out"
out=$(cd "$WW" && checkpoint_entry | "$S/progress_append.sh" 7 2>&1); rc=$?
check "workspace issue: progress_append.sh commits in its worktree" \
    "$([[ "$rc" -eq 0 && "$(git -C "$WW" log -1 --format=%s)" == "progress: checkpoint for #7" ]]; echo $?)" "$out"
out=$(cd "$WW" && source "$S/_resolve_work_plans_dir.sh" && resolve_work_plans_dir 7 2>&1); rc=$?
check "workspace issue: the resolver gives its worktree" \
    "$([[ "$rc" -eq 0 && "$out" == "$WW/.agent/work-plans/issue-7" ]]; echo $?)" "$out"

SOLO="$SANDBOX/solo"
git init -q "$SOLO"
git -C "$SOLO" commit -q --allow-empty -m init
git -C "$SOLO" remote add origin "git@github.com:owner/solo.git"
# worktree_create.sh asks origin whether the branch exists before it starts
# one (issue 323), so origin must answer: serve it like pkg_a and pkg_b.
git init -q --bare "$REM/owner/solo.git"
git -C "$SOLO" push -q origin main
echo "solo single_project $SOLO" >> "$WS/.agent/projects.local"
(cd "$SOLO" && "$S/worktree_create.sh" --issue 7 --type project --project solo) > "$SANDBOX/create.log" 2>&1 \
    || { cat "$SANDBOX/create.log"; fail "setup: single-repository project worktree"; }
SW="$SOLO/worktrees/issue-solo-7"
check "single-repository project worktree: no .worktree-repos written" "$([[ -d "$SW" && ! -e "$SW/.worktree-repos" ]]; echo $?)"
out=$(dp3 "$SOLO" where --issue 7 --type project --project solo)
check "single-repository project issue: where prints its worktree" "$([[ "$out" == "$SW"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(cd "$SW" && checkpoint_entry | "$S/progress_append.sh" 7 2>&1); rc=$?
check "single-repository project issue: progress_append.sh commits in its worktree" \
    "$([[ "$rc" -eq 0 && "$(git -C "$SW" log -1 --format=%s)" == "progress: checkpoint for #7" ]]; echo $?)" "$out"
# A legacy one-entry "." manifest still means the worktree itself.
printf '# project=solo issue=7 layer=\n%s\t.\tfeature/issue-7\n' "$SOLO" > "$SW/.worktree-repos"
out=$(dp3 "$SOLO" where --issue 7 --type project --project solo)
check "a legacy one-entry '.' manifest maps to the worktree itself" "$([[ "$out" == "$SW"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(cd "$SW" && entry Checkpoint '**Decided-by**: owner' '**After**: plan' '**Decision**: revise' | "$S/progress_append.sh" 7 2>&1); rc=$?
check "... and the guard lets that worktree commit" "$([[ "$rc" -eq 0 ]]; echo $?)" "$out"
rm -f "$SW/.worktree-repos"
ndp=$(wc -l < "$SANDBOX/gh_by_dp")
ngh=$(awk '{ n += $1 } END { print n + 0 }' "$SANDBOX/gh_by_dp")
check "workspace and single-repository issues: the $ndp dispatcher calls asked gh nothing at all" \
    "$([[ "$ndp" -eq 4 && "$ngh" -eq 0 ]]; echo $?)" "calls=$ndp gh_lines=$ngh"

# ------------------------------------------------------------------ case 4
echo "TEST: records writers commit in A and refuse B and C, writing nothing anywhere"
a_before=$(git -C "$A" rev-parse HEAD)
out=$(cd "$A" && entry Checkpoint '**Decided-by**: owner' '**After**: publish' '**Decision**: publish' | "$S/progress_append.sh" 7 2>&1); rc=$?
check "progress_append.sh from A commits in A" "$([[ "$rc" -eq 0 && "$(git -C "$A" rev-parse HEAD)" != "$a_before" ]]; echo $?)" "$out"
a_before=$(git -C "$A" rev-parse HEAD)
out=$(cd "$A" && entry 'Local Review (Pre-Push)' '**Verdict**: approved' '**Branch**: feature/issue-7 at `1111111`' \
    | "$S/review_progress.sh" persist --issue 7 2>&1); rc=$?
check "persist (compatibility) from A commits in A" \
    "$([[ "$rc" -eq 0 && "$out" != *"would have aborted"* && "$(git -C "$A" rev-parse HEAD)" != "$a_before" ]]; echo $?)" "$out"
a_before=$(git -C "$A" rev-parse HEAD)
out=$(cd "$A" && entry 'Local Review (Pre-Push)' '**Verdict**: approved' '**Branch**: feature/issue-7 at `2222222`' \
    | "$S/review_progress.sh" persist --issue 7 --strict 2>&1); rc=$?
check "persist (strict) from A commits in A" "$([[ "$rc" -eq 0 && "$(git -C "$A" rev-parse HEAD)" != "$a_before" ]]; echo $?)" "$out"

before=$(heads)
for where_ in B C; do
    dir="${!where_}"
    out=$(cd "$dir" && checkpoint_entry | "$S/progress_append.sh" 7 2>&1); rc=$?
    check "progress_append.sh from $where_ refuses (exit 4), naming A" \
        "$([[ "$rc" -eq 4 && "$out" == *"records go in $A"* ]]; echo $?)" "$out"
    for wi in "" 7; do
        out=$(cd "$dir" && checkpoint_entry | WORKTREE_ISSUE="$wi" "$S/review_progress.sh" persist --issue 7 2>&1); rc=$?
        check "persist (compatibility, WORKTREE_ISSUE='$wi') from $where_ refuses (exit 4), naming A" \
            "$([[ "$rc" -eq 4 && "$out" == *"records go in $A"* && "$out" != *"Progress persisted"* ]]; echo $?)" "$out"
    done
    out=$(cd "$dir" && checkpoint_entry | WORKTREE_ISSUE=7 "$S/review_progress.sh" persist --issue 7 --strict 2>&1); rc=$?
    check "persist (strict) from $where_ refuses (exit 4), naming A" \
        "$([[ "$rc" -eq 4 && "$out" == *"records go in $A"* ]]; echo $?)" "$out"
    out=$(cd "$H" && checkpoint_entry | "$S/progress_append.sh" -C "$dir" 7 2>&1); rc=$?
    check "progress_append.sh -C $where_ from the session root refuses" "$([[ "$rc" -eq 4 ]]; echo $?)" "$out"
done
after=$(heads)
check "the refusals committed and wrote nothing: workspace main, A, B, pkg_b's own checkout, the second worktree" \
    "$([[ "$before" == "$after" ]]; echo $?)" "$(diff <(echo "$before") <(echo "$after"))"
check "pkg_b's own issue 7 timeline still holds only its own entry" \
    "$([[ "$(grep -c '^## ' "$B/.agent/work-plans/issue-7/progress.md")" -eq 1 ]]; echo $?)"

out=$(cd "$H" && checkpoint_entry | "$S/progress_append.sh" -C "$A" 7 2>&1); rc=$?
check "progress_append.sh -C A from the session root commits in A" "$([[ "$rc" -eq 0 ]]; echo $?)" "$out"
out=$(cd "$A2" && checkpoint_entry | "$S/progress_append.sh" 7 2>&1); rc=$?
check "in the second worktree, its owning pkg_b checkout commits issue 7" "$([[ "$rc" -eq 0 ]]; echo $?)" "$out"
out=$(cd "$C2/l1_ws/src/pkg_a" && checkpoint_entry | "$S/progress_append.sh" 7 2>&1); rc=$?
check "... and its pkg_a sibling is refused, naming that pkg_b checkout" \
    "$([[ "$rc" -eq 4 && "$out" == *"records go in $A2"* ]]; echo $?)" "$out"

# ------------------------------------------------------------------ case 5
echo "TEST: resolve_work_plans_dir refuses B and C even with WORKTREE_ISSUE set"
for where_ in B C; do
    dir="${!where_}"
    out=$(cd "$dir" && export WORKTREE_ISSUE=7 && source "$S/_resolve_work_plans_dir.sh" && resolve_work_plans_dir 7 2>&1); rc=$?
    check "from $where_ with WORKTREE_ISSUE=7: refused, naming A" \
        "$([[ "$rc" -ne 0 && "$out" == *"records go in $A"* && "$out" != *"/.agent/work-plans/issue-7" ]]; echo $?)" "$out"
done
for wi in "" 7; do
    out=$(cd "$A" && unset WORKTREE_ISSUE && { [[ -z "$wi" ]] || export WORKTREE_ISSUE="$wi"; } \
        && source "$S/_resolve_work_plans_dir.sh" && resolve_work_plans_dir 7 2>&1); rc=$?
    check "from A (WORKTREE_ISSUE='$wi'): A's directory" \
        "$([[ "$rc" -eq 0 && "$out" == "$A/.agent/work-plans/issue-7" ]]; echo $?)" "$out"
done

# ------------------------------------------------------------------ case 6
echo "TEST: a package worktree with no entry on feature/issue-N refuses"
out=$(dp "$H" where --issue 'owner/pkg_a#9' --type project)
check "where refuses, listing the entries" \
    "$([[ "$out" == *"0 entries on feature/issue-9"* && "$out" == *"l1_ws/src/pkg_b (feature/pkg_a-issue-9)"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" next --issue 'owner/pkg_a#9' --type project --pr none)
check "next refuses too" "$([[ "$out" == *"0 entries on feature/issue-9"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
b9_before=$(git -C "$B9" rev-parse HEAD)
out=$(cd "$B9" && checkpoint_entry | "$S/progress_append.sh" 9 2>&1); rc=$?
check "progress_append.sh from its only (sibling) checkout refuses, committing nothing" \
    "$([[ "$rc" -eq 4 && "$(git -C "$B9" rev-parse HEAD)" == "$b9_before" ]]; echo $?)" "$out"

# ------------------------------------------------------------------ case 7
echo "TEST: gh must resolve the issue's own repository in the owning checkout"
git -C "$A" remote add upstream "git@github.com:other/pkg_a.git"
out=$(dp "$H" where --issue 'owner/pkg_a#7' --type project)
check "with an upstream remote, where refuses naming both repositories and the remedy" \
    "$([[ "$out" == *"gh resolves other/pkg_a"* && "$out" == *"owner/pkg_a#7"* \
          && "$out" == *"gh repo set-default owner/pkg_a"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" --issue 'owner/pkg_a#7' --skill review-plan --type project)
check "the handoff refuses the same way, printing no handoff" \
    "$([[ "$out" == *"gh resolves other/pkg_a"* && "$out" != *"worktree="* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" next --issue 'owner/pkg_a#7' --type project --pr none)
check "next still reads the timeline (it calls no gh)" "$([[ "$out" == "action="* && "$out" == *"rc=0" ]]; echo $?)" "$out"
git -C "$A" config remote.origin.gh-resolved base
out=$(dp "$H" where --issue 'owner/pkg_a#7' --type project)
check "after gh repo set-default owner/pkg_a, where prints A" "$([[ "$out" == "$A"$'\n'"rc=0" ]]; echo $?)" "$out"
git -C "$A" config --unset remote.origin.gh-resolved
git -C "$A" remote remove upstream
mv "$STUB/gh" "$STUB/gh.off"
printf '#!/usr/bin/env bash\necho "gh: not logged in" >&2\nexit 4\n' > "$STUB/gh"; chmod +x "$STUB/gh"
out=$(dp "$H" where --issue 'owner/pkg_a#7' --type project)
check "a failing gh refuses with its message, not a silent pass" \
    "$([[ "$out" == *"could not ask gh"*"not logged in"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
printf '#!/usr/bin/env bash\nexit 0\n' > "$STUB/gh"
out=$(dp "$H" where --issue 'owner/pkg_a#7' --type project)
check "a gh that succeeds with no answer refuses too" \
    "$([[ "$out" == *"could not ask gh"*"gh gave no answer"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
mv "$STUB/gh.off" "$STUB/gh"
# A notice on stderr from a gh that answers is not part of the answer.
mv "$STUB/gh" "$STUB/gh.real"
printf '#!/usr/bin/env bash\necho "A new release of gh is available" >&2\nexec "%s" "$@"\n' "$STUB/gh.real" > "$STUB/gh"; chmod +x "$STUB/gh"
out=$(dp "$H" where --issue 'owner/pkg_a#7' --type project)
check "a stderr notice from a gh that answers: where still prints A" "$([[ "$out" == "$A"$'\n'"rc=0" ]]; echo $?)" "$out"
mv "$STUB/gh.real" "$STUB/gh"

# ------------------------------------------------------------------ case 8
# The records gate, as a class (pre-push review round 1, must-fix 1): every
# records entry point, reads and writes alike, run from the top folder C and
# from the sibling B with the path the skills build
# ("$(git rev-parse --show-toplevel)/.agent/work-plans/issue-7/..."), is
# refused naming A and touches nothing. From C that path is the workspace
# main checkout's own issue-7 timeline; from B it is pkg_b's own. Both hold
# an open review finding, so a `check` that got through would tick it.
echo "TEST: every records entry point refuses B and C, reads and writes alike"
review_entry() {  # <branch>
    entry 'Local Review (Pre-Push)' '**Verdict**: changes-requested' "**Branch**: $1 at \`1234567\`" '' '### Findings' \
        '- [ ] (must-fix) open finding — `x.sh:1`'
}
mkdir -p "$WS/.agent/work-plans/issue-7"
printf -- '---\nissue: 7\n---\n\n# Issue #7 — workspace issue 7\n\n' > "$WS/.agent/work-plans/issue-7/progress.md"
review_entry feature/issue-7 >> "$WS/.agent/work-plans/issue-7/progress.md"
printf '# plan\n' > "$WS/.agent/work-plans/issue-7/plan.md"
git -C "$WS" add .agent/work-plans/issue-7 && git -C "$WS" commit -q -m "workspace issue 7 records"
{ echo; review_entry feature/pkg_a-issue-7; } >> "$B/.agent/work-plans/issue-7/progress.md"
printf '# pkg_b plan\n' > "$B/.agent/work-plans/issue-7/plan.md"
git -C "$B" add .agent/work-plans/issue-7 && git -C "$B" commit -q -m "pkg_b issue 7 review"
{ echo; review_entry feature/issue-7; } >> "$A/.agent/work-plans/issue-7/progress.md"
printf '# pkg_a plan\n' > "$A/.agent/work-plans/issue-7/plan.md"
git -C "$A" add .agent/work-plans/issue-7 && git -C "$A" commit -q -m "pkg_a issue 7 review"
printf '{"reviews": [], "comments": []}\n' > "$SANDBOX/reviews.json"

# One line per entry point: <name>%<command, run from the directory under
# test>[%<refusal text, when not the gate's>]. P is the literal path the
# skills build from that directory's toplevel. persist --strict with no
# WORKTREE_ISSUE is refused one step earlier, by the issue #147 rule (B's
# and C's toplevels encode no issue 7); the next row sets WORKTREE_ISSUE=7
# so the gate is what refuses.
# shellcheck disable=SC2016
EP_TABLE='
review_progress round%"$S/review_progress.sh" round --issue 7 --branch feature/issue-7
review_progress round --progress%"$S/review_progress.sh" round --progress "$P/progress.md" --branch feature/issue-7
review_progress persist%checkpoint_entry | "$S/review_progress.sh" persist --issue 7
review_progress persist --strict%checkpoint_entry | "$S/review_progress.sh" persist --issue 7 --strict%outside its worktree
review_progress persist (WORKTREE_ISSUE=7)%checkpoint_entry | WORKTREE_ISSUE=7 "$S/review_progress.sh" persist --issue 7 --strict
review_progress sources%"$S/review_progress.sh" sources --progress "$P/progress.md" --head 1234567 --reviews "$SANDBOX/reviews.json"
review_progress findings%"$S/review_progress.sh" findings --progress "$P/progress.md"
review_progress check%"$S/review_progress.sh" check --progress "$P/progress.md" --index 0
review_progress check --deferred%"$S/review_progress.sh" check --progress "$P/progress.md" --index 0 --deferred why
review_progress plan-sha%"$S/review_progress.sh" plan-sha --plan "$P/plan.md"
review_progress cold-read%"$S/review_progress.sh" cold-read --progress "$P/progress.md"
review_progress plan-sha --ref%"$S/review_progress.sh" plan-sha --plan ./.agent/work-plans/issue-7/plan.md --ref HEAD
progress_append%checkpoint_entry | "$S/progress_append.sh" 7
progress_append -C%checkpoint_entry | (cd "$H" && "$S/progress_append.sh" -C "$OLDPWD" 7)
resolve_work_plans_dir (WORKTREE_ISSUE=7)%(export WORKTREE_ISSUE=7; source "$S/_resolve_work_plans_dir.sh"; resolve_work_plans_dir 7)
resolve_work_plans_dir (override)%(export WORK_PLANS_DIR_OVERRIDE="$P"; source "$S/_resolve_work_plans_dir.sh"; resolve_work_plans_dir 7)
dispatch_phase next --progress%"$S/dispatch_phase.sh" next --progress "$P/progress.md" --pr none
'
# Every review_progress.sh subcommand has a row above, or is named here as
# taking no records path; a new subcommand fails this until it is placed.
NO_RECORDS_SUBS="verdict"
# Every label between `case "$SUB" in` and its `esac` counts, however the
# row is written; the help and catch-all rows are the only ones that are no
# subcommand. The labels must also be exactly the subcommands the usage
# text names, so a row this parse misreads fails one of the two.
table=$(awk '/^case "\$SUB" in$/ { on = 1; next } on && /^esac$/ { exit } on' "$S/review_progress.sh")
subs=""
unparsed=""
while IFS= read -r row; do
    [[ -z "${row//[[:space:]]/}" ]] && continue
    if [[ "$row" =~ ^[[:space:]]*([^\)[:space:]]+)\) ]]; then
        label="${BASH_REMATCH[1]}"
        case "$label" in
            '-h|--help|help'|'*') ;;
            *) subs+="$label"$'\n' ;;
        esac
    else
        unparsed+="$row"$'\n'
    fi
done <<< "$table"
usage_subs=$("$S/review_progress.sh" 2>&1 | sed -n 's/^  review_progress\.sh \([a-z-]*\) .*/\1/p' | sort -u)
check "review_progress.sh's dispatch table: every row has a label" "$([[ -n "$table" && -z "$unparsed" ]]; echo $?)" "unparsed: $unparsed"
check "the table's labels are exactly the subcommands its usage text names" \
    "$([[ -n "$usage_subs" && "$(sort <<< "${subs%$'\n'}")" == "$usage_subs" ]]; echo $?)" "table: $subs usage: $usage_subs"
check "review_progress.sh's dispatch table lists the eight known subcommands" \
    "$([[ "$(sort <<< "${subs%$'\n'}" | tr '\n' ' ')" == "check cold-read findings persist plan-sha round sources verdict " ]]; echo $?)" "$subs"
for sub in $subs; do
    if [[ " $NO_RECORDS_SUBS " == *" $sub "* ]]; then
        out=$(cd "$B" && "$S/review_progress.sh" "$sub" --must-fix 0 --round 1 2>&1); rc=$?
        check "review_progress $sub takes no records path (runs from B)" "$([[ "$rc" -eq 0 ]]; echo $?)" "$out"
        continue
    fi
    check "review_progress $sub has an entry-point row" \
        "$(grep -q "^review_progress ${sub}[ %]" <<< "$EP_TABLE"; echo $?)"
done

before=$(heads)
sums_before=$(md5sum "$WS/.agent/work-plans/issue-7/"* "$B/.agent/work-plans/issue-7/"* "$PKG_B_HOSTED/.agent/work-plans/issue-7/"*)
n=0
while IFS='%' read -r name cmd why; do
    [[ -n "$name" ]] || continue
    n=$((n + 1))
    for where_ in B C; do
        dir="${!where_}"
        P="$(git -C "$dir" rev-parse --show-toplevel)/.agent/work-plans/issue-7"
        errf="$SANDBOX/ep.err"
        out=$(cd "$dir" && P="$P" eval "$cmd" 2>"$errf"); rc=$?
        err=$(cat "$errf")
        want_rc=4
        [[ "$name" == resolve_work_plans_dir* ]] && want_rc=1
        [[ "$name" == dispatch_phase* ]] && want_rc=2
        check "$name from $where_: refused (exit $want_rc), ${why:+by the #147 rule}${why:-naming A}, nothing on stdout" \
            "$([[ "$rc" -eq "$want_rc" && "$err" == *"${why:-records go in $A}"* && -z "$out" ]]; echo $?)" "rc=$rc out=$out err=$err"
    done
done <<< "$EP_TABLE"
after=$(heads)
sums_after=$(md5sum "$WS/.agent/work-plans/issue-7/"* "$B/.agent/work-plans/issue-7/"* "$PKG_B_HOSTED/.agent/work-plans/issue-7/"*)
check "the $n entry points refused from B and C wrote and committed nothing anywhere" \
    "$([[ "$before" == "$after" && "$sums_before" == "$sums_after" ]]; echo $?)" "$(diff <(echo "$before$sums_before") <(echo "$after$sums_after"))"
check "the table covers at least 16 entry points" "$([[ "$n" -ge 16 ]]; echo $?)" "n=$n"

out=$(cd "$B" && "$S/dispatch_phase.sh" where --issue 'owner/pkg_a#7' --type project 2>&1); rc=$?
check "the dispatcher derives A from B too (it never resolves from the current directory)" \
    "$([[ "$rc" -eq 0 && "$out" == "$A" ]]; echo $?)" "$out"

# The same reads from A, and from the workspace main checkout for its own
# issue-7 timeline (no manifest there), go through as before. `check` is a
# write (issue 437): A, on feature/issue-7, ticks its box; the main checkout,
# on its default branch, is refused and its timeline left unchanged.
for where_ in A WS; do
    dir="${!where_}"
    P="$(git -C "$dir" rev-parse --show-toplevel)/.agent/work-plans/issue-7"
    out=$(cd "$dir" && "$S/review_progress.sh" round --issue 7 --branch feature/issue-7 2>&1); rc=$?
    check "round from $where_ reads its own timeline" "$([[ "$rc" -eq 0 && "$out" == "round="[2-9]* ]]; echo $?)" "$out"
    out=$(cd "$dir" && "$S/review_progress.sh" findings --progress "$P/progress.md" 2>&1); rc=$?
    check "findings from $where_ lists the open finding" "$([[ "$rc" -eq 0 && "$out" == *'"index": 0'* ]]; echo $?)" "$out"
    out=$(cd "$dir" && "$S/review_progress.sh" sources --progress "$P/progress.md" --head 1234567 --reviews "$SANDBOX/reviews.json" 2>&1); rc=$?
    check "sources from $where_ runs" "$([[ "$rc" -eq 0 ]]; echo $?)" "$out"
    out=$(cd "$dir" && "$S/review_progress.sh" cold-read --progress "$P/progress.md" 2>&1); rc=$?
    check "cold-read from $where_ reads its own timeline" "$([[ "$rc" -eq 0 && "$out" == "cold_read=no" ]]; echo $?)" "$out"
    out=$(cd "$dir" && "$S/review_progress.sh" plan-sha --plan "$P/plan.md" 2>&1); rc=$?
    check "plan-sha from $where_ prints the plan commit" "$([[ "$rc" -eq 0 && "$out" == "$(git -C "$dir" log -1 --format=%h -- .agent/work-plans/issue-7/plan.md)" ]]; echo $?)" "$out"
    sum_before=$(md5sum < "$P/progress.md")
    out=$(cd "$dir" && "$S/review_progress.sh" check --progress "$P/progress.md" --index 0 2>&1); rc=$?
    if [[ "$where_" == A ]]; then
        check "check from A ticks its own box" "$([[ "$rc" -eq 0 && "$out" == "- [x] (must-fix) open finding"* ]]; echo $?)" "$out"
    else
        check "check from WS (main checkout, default branch) is refused and ticks nothing" \
            "$([[ "$rc" -eq 4 && "$out" == *"refusing to write issue #7's records"* && "$(md5sum < "$P/progress.md")" == "$sum_before" ]]; echo $?)" "$out"
    fi
    git -C "$dir" checkout -q -- .agent/work-plans/issue-7/progress.md
done

# ------------------------------------------------------------------ case 9
# run-issue's own blocks that use `where` fail closed (pre-push review round
# 1, must-fix 2): each block is taken from the SKILL.md copied into the
# sandbox, its placeholders filled, and run from the session root H. When
# `where` refuses (a bare number that two repositories share) or gh fails,
# every block prints STOP, exits non-zero, and neither moves nor counts nor
# touches anything. A package issue with no timeline yet counts 0 and
# --check-exit reports MISSING, never OK.
echo "TEST: run-issue's where blocks stop when where refuses or gh fails; check-exit never OKs a missing timeline"
mkdir -p "$HOME/.claude"
printf '%s\n' "$WS" > "$HOME/.claude/agent-workspace-root"
create --issue owner/pkg_a#8 --type project --project demo --layer l1 --package-repos pkg_a \
    || { cat "$SANDBOX/create.log"; fail "setup: package worktree owner/pkg_a#8"; }
A8="$H/worktrees/issue-demo-owner-pkg_a-8/l1_ws/src/pkg_a"
BLOCKS="$SANDBOX/where_blocks"
mkdir -p "$BLOCKS"
python3 - "$WS/.claude/skills/run-issue/SKILL.md" "$BLOCKS" >/dev/null <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
blocks = [b for b in re.findall(r"```bash\n(.*?)```", text, re.S) if "dispatch_phase.sh where" in b]
for i, b in enumerate(blocks, 1):
    open("%s/%d.sh" % (sys.argv[2], i), "w", encoding="utf-8").write(b)
print(len(blocks))
PY
nblocks=$(find "$BLOCKS" -name '*.sh' | wc -l)
check "SKILL.md has five blocks that use where (step 1, step 3, step 4, step 6, step 9a)" "$([[ "$nblocks" -eq 5 ]]; echo $?)" "n=$nblocks"
run_block() {  # <block-file> <ref> -- prints the block's output, then rc= and cwd=
    local body
    body=$(sed -e "s|<ref>|$2|g" -e 's| \[--project <project>\]||g' -e 's| \[--backport <base>\]||g' -e 's|<type>|project|g' -e 's|<N>|7|g' \
        -e 's|<entry-type>|Issue Review|g' -e 's|<i>|0|g' -e "s|<the owner's reason, from the checkpoint entry's own text>|why|g" "$1")
    (cd "$H" && bash -c "$body"$'\n''echo "cwd=$PWD"' 2>&1; echo "rc=$?")
}
before=$(heads)
for b in "$BLOCKS"/*.sh; do
    out=$(run_block "$b" 7)
    check "block $(basename "$b" .sh) with a refused where (bare 7): STOP, non-zero, nothing run after" \
        "$([[ "$out" == *"STOP: dispatch_phase.sh where refused"* && "$out" != *"rc=0" && "$out" != *"cwd="* \
              && "$out" != *"BEFORE="* && "$out" != *'"source"'* ]]; echo $?)" "$out"
done
mv "$STUB/gh" "$STUB/gh.off"
printf '#!/usr/bin/env bash\necho "gh: not logged in" >&2\nexit 4\n' > "$STUB/gh"; chmod +x "$STUB/gh"
for b in "$BLOCKS"/*.sh; do
    out=$(run_block "$b" 'owner/pkg_a#7')
    check "block $(basename "$b" .sh) with a failing gh: STOP, non-zero, nothing run after" \
        "$([[ "$out" == *"not logged in"* && "$out" == *"STOP: dispatch_phase.sh where refused"* && "$out" != *"rc=0" \
              && "$out" != *"cwd="* && "$out" != *"BEFORE="* && "$out" != *'"source"'* ]]; echo $?)" "$out"
done
mv "$STUB/gh.off" "$STUB/gh"
after=$(heads)
check "the stopped blocks changed nothing" "$([[ "$before" == "$after" ]]; echo $?)" "$(diff <(echo "$before") <(echo "$after"))"

out=$(run_block "$BLOCKS/1.sh" 'owner/pkg_a#7')
check "step 1's block with where answering: moves into A" "$([[ "$out" == *"cwd=$A"$'\n'"rc=0" ]]; echo $?)" "$out"
# Step 3's block (issue 520): the issue checkout's own timeline is named
# through the records lookup; with none, records_ref_file is asked, and its
# exit is printed for the host to route on (never read as "no records").
out=$(run_block "$BLOCKS/2.sh" 'owner/pkg_a#7')
check "step 3's block with a timeline in A: names A's own progress.md, asks origin nothing" \
    "$([[ "$out" == *"own timeline: $A/.agent/work-plans/issue-7/progress.md"* && "$out" != *"records_ref_file exit="* && "$out" == *"rc=0" ]]; echo $?)" "$out"
out=$(sed -e 's|<ref>|owner/pkg_a#8|g' -e 's| \[--project <project>\]||g' -e 's| \[--backport <base>\]||g' -e 's|<type>|project|g' -e 's|<N>|8|g' \
    "$BLOCKS/2.sh" | (cd "$H" && bash 2>&1); echo "rc=$?")
rd=$(sed -n 's/^records_ref_file exit=.* dir=//p' <<< "$out")
check "step 3's block with no timeline: asks records_ref_file and prints its exit for routing" \
    "$([[ "$out" == *"records_ref_file exit="* && -n "$rd" && "$out" != *"own timeline"* ]]; echo $?)" "$out"
check "... and the copy folder is outside every checkout (removed here, as the host does)" \
    "$([[ -d "$rd" && "$rd" != "$SANDBOX"* ]]; echo $?)" "$rd"
[[ -n "$rd" && -d "$rd" ]] && rm -rf "$rd"
# With no user tier (WS_ROOT falls back to "."), run from the workspace:
# the block still reaches records_ref_file.sh, never a relative path looked
# up inside the issue checkout (exit 127).
mv "$HOME/.claude/agent-workspace-root" "$HOME/.claude/agent-workspace-root.off"
out=$(sed -e 's|<ref>|owner/pkg_a#8|g' -e 's|\[--project <project>\]|--project demo|g' -e 's| \[--backport <base>\]||g' -e 's|<type>|project|g' -e 's|<N>|8|g' \
    "$BLOCKS/2.sh" | (cd "$WS" && bash 2>&1); echo "rc=$?")
mv "$HOME/.claude/agent-workspace-root.off" "$HOME/.claude/agent-workspace-root"
rd=$(sed -n 's/^records_ref_file exit=.* dir=//p' <<< "$out")
check "step 3's block with WS_ROOT=. (no user tier): records_ref_file.sh is found (exit not 127)" \
    "$([[ "$out" == *"records_ref_file exit="* && "$out" != *"records_ref_file exit=127"* && "$out" != *"No such file"* ]]; echo $?)" "$out"
[[ -n "$rd" && -d "$rd" ]] && rm -rf "$rd"
# A WS_ROOT that cannot be entered stops the block before mktemp, so no
# copy folder is left behind (round 2's suggestion 6).
STEP3_TMP="$SANDBOX/step3_tmp"
mkdir -p "$STEP3_TMP"
cp "$HOME/.claude/agent-workspace-root" "$SANDBOX/ws_root.saved"
printf '%s\n' "$SANDBOX/no-such-workspace" > "$HOME/.claude/agent-workspace-root"
out=$(sed -e 's|<ref>|owner/pkg_a#8|g' -e 's| \[--project <project>\]||g' -e 's| \[--backport <base>\]||g' -e 's|<type>|project|g' -e 's|<N>|8|g' \
    "$BLOCKS/2.sh" | (cd "$H" && WS_ROOT_REAL="$WS" TMPDIR="$STEP3_TMP" bash -c \
        "$(sed 's|^D="\$(\$WS_ROOT/|D="$($WS_ROOT_REAL/|; s|^PF="\$(\$WS_ROOT/|PF="$($WS_ROOT_REAL/|' /dev/stdin)" 2>&1); echo "rc=$?")
cp "$SANDBOX/ws_root.saved" "$HOME/.claude/agent-workspace-root"
check "step 3's block with a WS_ROOT that cannot be entered: STOP, non-zero" \
    "$([[ "$out" == *"STOP: $SANDBOX/no-such-workspace cannot be entered"* && "$out" != *"rc=0" && "$out" != *"records_ref_file exit="* ]]; echo $?)" "$out"
check "... and no copy folder was made (mktemp runs after WS_ABS)" \
    "$([[ -z "$(ls -A "$STEP3_TMP")" ]]; echo $?)" "$(ls -A "$STEP3_TMP")"
out=$(sed -e 's|<ref>|owner/pkg_a#8|g' -e 's| \[--project <project>\]||g' -e 's| \[--backport <base>\]||g' -e 's|<type>|project|g' -e 's|<N>|8|g' \
    -e 's|<entry-type>|Issue Review|g' "$BLOCKS/3.sh" | (cd "$H" && bash 2>&1); echo "rc=$?")
check "step 4's block for a package issue with no timeline yet: BEFORE=0" "$([[ "$out" == *"BEFORE=0"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" --check-exit --issue 'owner/pkg_a#8' --skill review-issue --type project --before 0)
check "check-exit on that missing timeline: MISSING, not OK" "$([[ "$out" == "status=MISSING"$'\n'"rc=0" ]]; echo $?)" "$out"
check "... and A8 has no timeline (so nothing was counted elsewhere)" "$([[ ! -e "$A8/.agent/work-plans/issue-8/progress.md" ]]; echo $?)"
# Step 9a's cold-read block (issue 452) reads the timeline where `where`
# puts it and stops on a missing one, never a silent cold_read=no.
out=$(sed -e 's|<ref>|owner/pkg_a#8|g' -e 's| \[--project <project>\]||g' -e 's| \[--backport <base>\]||g' -e 's|<type>|project|g' -e 's|<N>|8|g' \
    -e 's|<M>|5|g' "$BLOCKS/5.sh" | (cd "$H" && bash 2>&1); echo "rc=$?")
check "step 9a's block for a package issue with no timeline: STOP, never cold_read=no" \
    "$([[ "$out" == *"STOP: no progress.md at "* && "$out" != *"cold_read="* && "$out" != *"rc=0" ]]; echo $?)" "$out"

# ----------------------------------------------------------------- case 10
# Pre-push review round 2. (1) The gate matches the records shape on the
# path as given as well as on where it resolves, so a sibling's records
# folder that is a symlink out of the records shape, and a relative path,
# are refused, with or without GNU `realpath -m`. (2) Only a current folder
# that shares the path's repository speaks for it: from inside a package
# checkout, a workspace issue's timeline reads and writes as before.
echo "TEST: symlinked and relative records paths are refused; a workspace timeline works from inside a package checkout"
OUT_DIR="$SANDBOX/outside_records"
mkdir -p "$OUT_DIR"
cp "$B/.agent/work-plans/issue-7/progress.md" "$OUT_DIR/progress.md"
{ echo; review_entry feature/pkg_a-issue-7; } >> "$OUT_DIR/progress.md"
b_before=$(git -C "$B" rev-parse HEAD)
mv "$B/.agent/work-plans/issue-7" "$SANDBOX/b_issue7_real"
ln -s "$OUT_DIR" "$B/.agent/work-plans/issue-7"
out_sum=$(md5sum < "$OUT_DIR/progress.md")
SL="$B/.agent/work-plans/issue-7/progress.md"
for where_ in B A; do
    dir="${!where_}"
    out=$(cd "$dir" && "$S/review_progress.sh" findings --progress "$SL" 2>&1); rc=$?
    check "symlinked records folder in B, findings from $where_: refused, naming A" "$([[ "$rc" -eq 4 && "$out" == *"records go in $A"* ]]; echo $?)" "$out"
    out=$(cd "$dir" && "$S/review_progress.sh" check --progress "$SL" --index 0 2>&1); rc=$?
    check "symlinked records folder in B, check from $where_: refused" "$([[ "$rc" -eq 4 && "$out" == *"records go in $A"* ]]; echo $?)" "$out"
done
out=$(cd "$B" && checkpoint_entry | "$S/progress_append.sh" 7 2>&1); rc=$?
check "symlinked records folder in B, progress_append.sh from B: refused" "$([[ "$rc" -eq 4 ]]; echo $?)" "$out"
check "the symlink's target and B are unchanged" \
    "$([[ "$(md5sum < "$OUT_DIR/progress.md")" == "$out_sum" && "$(git -C "$B" rev-parse HEAD)" == "$b_before" ]]; echo $?)"
rm "$B/.agent/work-plans/issue-7"
mv "$SANDBOX/b_issue7_real" "$B/.agent/work-plans/issue-7"
check "B restored (status clean)" "$([[ -z "$(git -C "$B" status --porcelain)" ]]; echo $?)" "$(git -C "$B" status --porcelain)"

# A realpath that refuses -m (BSD, macOS) changes nothing: the gate uses none.
mkdir -p "$SANDBOX/nogrealpath"
printf '#!/usr/bin/env bash\necho "realpath: illegal option" >&2\nexit 1\n' > "$SANDBOX/nogrealpath/realpath"
chmod +x "$SANDBOX/nogrealpath/realpath"
for rp in gnu stub; do
    pre=""
    [[ "$rp" == stub ]] && pre="$SANDBOX/nogrealpath:"
    out=$(cd "$B" && PATH="$pre$PATH" "$S/review_progress.sh" findings --progress .agent/work-plans/issue-7/progress.md 2>&1); rc=$?
    check "relative path from B ($rp realpath): findings refused" "$([[ "$rc" -eq 4 && "$out" == *"records go in $A"* ]]; echo $?)" "$out"
    out=$(cd "$B" && PATH="$pre$PATH" "$S/review_progress.sh" check --progress ./.agent/work-plans/issue-7/progress.md --index 0 2>&1); rc=$?
    check "relative path from B ($rp realpath): check refused" "$([[ "$rc" -eq 4 ]]; echo $?)" "$out"
    out=$(cd "$A" && PATH="$pre$PATH" "$S/review_progress.sh" findings --progress .agent/work-plans/issue-7/progress.md 2>&1); rc=$?
    check "relative path from A ($rp realpath): findings reads A's timeline" "$([[ "$rc" -eq 0 && "$out" == *'"source"'* ]]; echo $?)" "$out"
done
check "B unchanged by the relative-path attempts" "$([[ -z "$(git -C "$B" status --porcelain)" && "$(git -C "$B" rev-parse HEAD)" == "$b_before" ]]; echo $?)"

# A workspace issue's timeline, from inside the package checkout A, works
# exactly as from its own worktree WW.
{ echo; review_entry feature/issue-7; } >> "$WW/.agent/work-plans/issue-7/progress.md"
git -C "$WW" add .agent/work-plans/issue-7 && git -C "$WW" commit -q -m "workspace issue 7 review"
WP="$WW/.agent/work-plans/issue-7"
for c in "findings --progress $WP/progress.md" "round --progress $WP/progress.md --branch feature/issue-7" \
         "sources --progress $WP/progress.md --head 1234567 --reviews $SANDBOX/reviews.json"; do
    # shellcheck disable=SC2086
    own=$(cd "$WW" && "$S/review_progress.sh" $c 2>&1); rc_own=$?
    # shellcheck disable=SC2086
    out=$(cd "$A" && "$S/review_progress.sh" $c 2>&1); rc=$?
    check "workspace timeline from A: ${c%% *} gives what it gives from WW (rc $rc_own)" \
        "$([[ "$rc" -eq "$rc_own" && "$rc" -eq 0 && "$out" == "$own" ]]; echo $?)" "rc=$rc out=$out"
done
out=$(cd "$A" && "$S/review_progress.sh" check --progress "$WP/progress.md" --index 0 2>&1); rc=$?
check "workspace timeline from A: check ticks WW's box" "$([[ "$rc" -eq 0 && "$out" == "- [x]"* ]]; echo $?)" "$out"
git -C "$WW" checkout -q -- .agent/work-plans/issue-7/progress.md
ww_before=$(git -C "$WW" rev-parse HEAD)
out=$(cd "$A" && checkpoint_entry | "$S/progress_append.sh" -C "$WW" 7 2>&1); rc=$?
check "workspace timeline from A: progress_append.sh -C WW commits in WW" \
    "$([[ "$rc" -eq 0 && "$(git -C "$WW" rev-parse HEAD)" != "$ww_before" ]]; echo $?)" "$out"
out=$(cd "$A" && export WORK_PLANS_DIR_OVERRIDE="$WP" && source "$S/_resolve_work_plans_dir.sh" && resolve_work_plans_dir 7 2>&1); rc=$?
check "workspace timeline from A: the resolver's override passes" "$([[ "$rc" -eq 0 && "$out" == "$WP" ]]; echo $?)" "$out"
out=$(cd "$A" && "$S/dispatch_phase.sh" next --progress "$WP/progress.md" --pr none 2>&1); rc=$?
check "workspace timeline from A: next --progress reads it" "$([[ "$rc" -eq 0 && "$out" == "action="* ]]; echo $?)" "$out"

# ----------------------------------------------------------------- case 11
# The base branch (issue 429, pull request 2a): `dispatch_phase.sh base`
# before the worktree exists reads the owning repository's pin through
# the adapter's repo_pin, for every kind of pin the sandbox's real .repos
# file can hold. pkg_a's origin has main, a branch `pinned` one commit
# ahead of it, and a tag v1.
echo "TEST: base before creation: the pin of the owning repository, every kind"
PIN_SEED="$SANDBOX/pin_seed"
git clone -q "git@github.com:owner/pkg_a.git" "$PIN_SEED"
git -C "$PIN_SEED" checkout -q -b pinned
git -C "$PIN_SEED" commit -q --allow-empty -m "pinned work"
git -C "$PIN_SEED" push -q origin pinned
git -C "$PIN_SEED" tag v1
git -C "$PIN_SEED" push -q origin v1
PINNED_SHA=$(git -C "$PIN_SEED" rev-parse pinned)
PKG_A_HOSTED="$H/layers/main/l1_ws/src/pkg_a"
# The hosted checkout's own `pinned` carries a commit origin never got.
git -C "$PKG_A_HOSTED" branch pinned main
git -C "$PKG_A_HOSTED" checkout -q pinned
git -C "$PKG_A_HOSTED" commit -q --allow-empty -m "unpushed local work on pinned"
git -C "$PKG_A_HOSTED" checkout -q main
LOCAL_PINNED=$(git -C "$PKG_A_HOSTED" rev-parse pinned)
pin_a() {  # <version line value, or "" for no version: key>
    local v=""
    [[ -n "$1" ]] && v="    version: $1\n"
    printf "repositories:\n  pkg_a:\n    type: git\n    url: file:///x/pkg_a.git\n${v}  pkg_b:\n    type: git\n    url: file:///x/pkg_b.git\n    version: main\n" > "$M/repos/l1.repos"
}
PRE=(--type project --layer l1 --package-repos "pkg_a,pkg_b")
pin_a pinned
out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}")
check "pin at a branch: base=pinned" "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}" --base main)
check "--base overrides the pin" "$([[ "$out" == "base=main"$'\n'"rc=0" ]]; echo $?)" "$out"
for kind in "v1 tag" "$PINNED_SHA commit"; do
    ref="${kind% *}"; k="${kind#* }"
    pin_a "$ref"
    out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}")
    check "pin at a $k: refused, naming it and --base" \
        "$([[ "$out" == *"error: pkg_a is pinned at $ref ($k); only a branch can be a base. Pass --base <branch>."* \
              && "$out" != *"base="* && "$out" == *"rc=2" ]]; echo $?)" "$out"
done
# A pin of kind unknown: one message names both causes (origin not asked
# or not answering, or no branch or tag of that name), since which one it
# was is only in the adapter's NOTE, shown above it and never parsed
# (#691: our own message text is no contract either).
UNKNOWN_PIN_MSG="error: pkg_a is pinned at nosuch, which is not known to be a branch (and it is no commit id): either origin was not asked or did not answer (then the adapter's NOTE above says so), or origin has no branch or tag of that name (then there is no NOTE). Retry when origin answers, pass --base <branch>, or fix the pin."
pin_a nosuch
out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}")
check "pin unknown, origin answered: the one unknown-kind message" \
    "$([[ "$out" == *"$UNKNOWN_PIN_MSG"* \
          && "$out" != *"(unknown)"* && "$out" != *"NOTE:"* && "$out" != *"(the adapter's NOTE above says so)"* \
          && "$out" != *"base="* && "$out" == *"rc=2" ]]; echo $?)" "$out"
printf '#!/usr/bin/env bash\necho "ssh: connect to host github.com: Network is unreachable" >&2\nexit 255\n' > "$STUB/deadssh"
chmod +x "$STUB/deadssh"
out=$(GIT_SSH_COMMAND="$STUB/deadssh" dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}")
check "pin unknown, origin not answering: the adapter's NOTE, then the same one message" \
    "$([[ "$out" == *"(unverified)"*"$UNKNOWN_PIN_MSG"* \
          && "$out" != *"base="* && "$out" == *"rc=2" ]]; echo $?)" "$out"
pin_a "'bad..name'"
out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}")
check "pin unknown, a name no branch can have: said so" \
    "$([[ "$out" == *"error: pkg_a is pinned at bad..name, which no branch can be named (and it is no commit id), so it is no base."* \
          && "$out" != *"base="* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}" --base pinned)
check "a pin that is no branch, with --base: the override is the base" "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
pin_a ""
out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}")
check "no version: key: the adapter's own refusal, then no base guessed" \
    "$([[ "$out" == *"'pkg_a' has no version: key in layer 'l1'"* && "$out" == *"there is no base; none is guessed"* \
          && "$out" != *"base="* && "$out" == *"rc=2" ]]; echo $?)" "$out"
pin_a pinned
out=$(dp "$H" base --issue 'owner/pkg_a#11' --type project --layer l1 --package-repos pkg_b)
check "--package-repos without the owning repository: refused" \
    "$([[ "$out" == *"0 of --package-repos pkg_b would be on feature/issue-11"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#11' --type project)
check "a qualified ref with no worktree and no --layer: refused, not 'no base'" \
    "$([[ "$out" == *"has no worktree yet, and without --layer and --package-repos"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#11' "${PRE[@]}" --base 'bad..name')
check "an invalid --base: refused" "$([[ "$out" == *"--base 'bad..name' is not a valid branch name"* && "$out" == *"rc=2" ]]; echo $?)" "$out"

# The repository whose pin is read is the owning entry's directory, not the
# forge name: directory pkg_c, forge repository owner/forge_c.
git init -q --bare "$REM/owner/forge_c.git"
git clone -q "git@github.com:owner/forge_c.git" "$SANDBOX/seed_c" 2>/dev/null
git -C "$SANDBOX/seed_c" commit -q --allow-empty -m init
git -C "$SANDBOX/seed_c" push -q origin HEAD:main HEAD:cbranch
rm -rf "$SANDBOX/seed_c"
git clone -q "git@github.com:owner/forge_c.git" "$H/layers/main/l1_ws/src/pkg_c"
printf '  pkg_c:\n    type: git\n    url: file:///x/forge_c.git\n    version: cbranch\n' >> "$M/repos/l1.repos"
out=$(dp "$H" base --issue 'owner/forge_c#12' --type project --layer l1 --package-repos pkg_c)
check "the pin is read under the owning entry's directory name (pkg_c), not the forge name (forge_c)" \
    "$([[ "$out" == "base=cbranch"$'\n'"rc=0" ]]; echo $?)" "$out"

# ----------------------------------------------------------------- case 12
echo "TEST: creation with --base: the owning branch starts from origin's base, the header records it"
create --issue owner/pkg_a#11 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --base pinned \
    || { cat "$SANDBOX/create.log"; fail "setup: package worktree owner/pkg_a#11 with --base pinned"; }
C11="$H/worktrees/issue-demo-owner-pkg_a-11"
A11="$C11/l1_ws/src/pkg_a"
B11="$C11/l1_ws/src/pkg_b"
check "header: base=pinned after layer=" \
    "$([[ "$(head -n1 "$C11/.worktree-repos")" == "# project=demo issue=owner/pkg_a#11 layer=l1 base=pinned" ]]; echo $?)" "$(head -n1 "$C11/.worktree-repos")"
check "A's feature/issue-11 is origin's pinned, without the hosted checkout's unpushed commit, untracked" \
    "$([[ "$(git -C "$A11" rev-parse HEAD)" == "$PINNED_SHA" ]] && ! git -C "$A11" merge-base --is-ancestor "$LOCAL_PINNED" HEAD \
        && ! git -C "$A11" config branch.feature/issue-11.remote >/dev/null; echo $?)"
check "the sibling B starts from its own origin's main, as before" \
    "$([[ "$(git -C "$B11" rev-parse HEAD)" == "$(git -C "$REM/owner/pkg_b.git" rev-parse main)" ]]; echo $?)"
out=$(dp "$H" base --issue 'owner/pkg_a#11' --type project)
check "base after creation: the recorded base" "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 11 --type project)
check "a bare number that resolves to the package worktree: its base, not 'no base'" \
    "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
pin_a main
out=$(dp "$H" base --issue 'owner/pkg_a#11' --type project)
check "the recorded base wins over a pin changed since" "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#11' --type project --base main)
check "a --base that differs from the recorded base: refused" \
    "$([[ "$out" == *"records base=pinned for pkg_a"*"--base main differs"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" --issue 'owner/pkg_a#11' --skill implement --type project)
check "handoff: base= after package_worktree=" \
    "$([[ "$out" == *"worktree=$A11"$'\n'"package_worktree=$C11"$'\n'"base=pinned"$'\n'"task="* ]]; echo $?)" "$out"
out=$(dp "$H" --issue 'owner/pkg_a#7' --skill implement --type project)
check "handoff for a package worktree with no recorded base: no base= line" \
    "$([[ "$out" == *"package_worktree=$C"$'\n'"task="* && "$out" != *$'\n'"base="* ]]; echo $?)" "$out"

# Publish: run-issue step 7's own block, from the SKILL.md copy, in A.
PUB=$(python3 - "$WS/.claude/skills/run-issue/SKILL.md" <<'PY2'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
blocks = [b for b in re.findall(r"```bash\n(.*?)```", text, re.S) if "gh_create_pr.sh" in b and "git push" in b]
print(blocks[0] if len(blocks) == 1 else "")
PY2
)
check "SKILL.md has one publish block, and it passes --base <base> for a package issue" \
    "$([[ "$PUB" == *"[-R <owner/repo> --base <base>]"* ]]; echo $?)" "$PUB"
PUB="${PUB//\[-R <owner\/repo> --base <base>\]/-R owner/pkg_a --base pinned}"
PUB="${PUB//<title>/Fix the thing}"
gh_before=$(wc -l < "$GH_LOG")
out=$(cd "$A11" && AGENT_MODEL=m bash -c "$PUB" 2>&1); rc=$?
created=$(tail -n +"$((gh_before + 1))" "$GH_LOG" | grep '^pr create ')
check "publish: gh pr create --repo owner/pkg_a --base pinned (gh_create_pr.sh spells -R as --repo), from A" \
    "$([[ "$rc" -eq 0 && "$created" == "pr create --repo owner/pkg_a --base pinned "*"| cwd=$A11" ]]; echo $?)" "rc=$rc created=$created out=$out"

# The pin read while origin is down: repo_pin answers from local refs and
# says so (unverified); creation then asks origin itself and stops, having
# made nothing ("creation wins").
pin_a pinned
out=$(GIT_SSH_COMMAND="$STUB/deadssh" dp "$H" base --issue 'owner/pkg_a#16' "${PRE[@]}")
check "pin read with origin down: base=pinned from local refs, said to be unverified" \
    "$([[ "$out" == *"(unverified)"* && "$out" == *"base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
GIT_SSH_COMMAND="$STUB/deadssh" create --issue owner/pkg_a#16 --type project --project demo --layer l1 --package-repos pkg_b,pkg_a; rc=$?
check "creation with origin down, base from that pin: refused, nothing made" \
    "$([[ "$rc" -ne 0 && ! -e "$H/worktrees/issue-demo-owner-pkg_a-16" ]] \
        && ! git -C "$PKG_A_HOSTED" show-ref --verify --quiet refs/heads/feature/issue-16 \
        && ! git -C "$PKG_B_HOSTED" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-16 \
        && grep -q "(unverified)" "$SANDBOX/create.log" && grep -q "cannot tell whether origin has" "$SANDBOX/create.log"; echo $?)" "$(cat "$SANDBOX/create.log")"

# A base origin lacks stops creation and rolls back the sibling already added.
create --issue owner/pkg_a#13 --type project --project demo --layer l1 --package-repos pkg_b,pkg_a --base nosuch; rc=$?
check "creation with a base origin lacks: refused, the sibling added first rolled back, no worktree" \
    "$([[ "$rc" -ne 0 && ! -e "$H/worktrees/issue-demo-owner-pkg_a-13" ]] \
        && ! git -C "$PKG_B_HOSTED" show-ref --verify --quiet refs/heads/feature/pkg_a-issue-13 \
        && ! git -C "$PKG_A_HOSTED" show-ref --verify --quiet refs/heads/feature/issue-13 \
        && grep -q "origin does not have it" "$SANDBOX/create.log"; echo $?)" "$(cat "$SANDBOX/create.log")"

# ----------------------------------------------------------------- case 13
# A worktree made before base= existed (C, owner/pkg_a#7, its header
# stripped in setup): its branch's start cannot be known, so the pin is
# never recorded for it. Only a --base named by the owner is, after two
# checks: origin has it, and the branch shares history with it.
echo "TEST: resume of a worktree with no recorded base"
hdr_before=$(cat "$C/.worktree-repos")
pin_a v1
out=$(dp "$H" base --issue 'owner/pkg_a#7' --type project)
check "no --base: refused, saying the worktree predates base recording; the pin (a tag here) is not read; nothing recorded" \
    "$([[ "$out" == *"error: base: $C records no base: it was made before base recording, so this workspace cannot know which branch owner/pkg_a#7's feature/issue-7 in $A started from, and does not take the pin for it. Pass --base naming the branch it was started from, or recreate the worktree. Nothing was recorded."* \
          && "$out" != *"v1"* && "$out" != *"NOTE"* && "$out" == *"rc=2" && "$(cat "$C/.worktree-repos")" == "$hdr_before" ]]; echo $?)" "$out"
pin_a pinned
out=$(dp "$H" base --issue 'owner/pkg_a#7' --type project)
check "no --base with the pin a branch: still refused, nothing recorded" \
    "$([[ "$out" == *"records no base"* && "$out" == *"rc=2" && "$(cat "$C/.worktree-repos")" == "$hdr_before" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#7' --type project --base nosuch)
check "--base origin lacks: refused, nothing recorded" \
    "$([[ "$out" == *"--base nosuch cannot be the base of feature/issue-7 in $A: origin has no branch 'nosuch'. Nothing was recorded"* && "$out" == *"rc=2" \
          && "$(cat "$C/.worktree-repos")" == "$hdr_before" ]]; echo $?)" "$out"
for v in "" "-foo" "HEAD"; do
    out=$(dp "$H" base --issue 'owner/pkg_a#7' --type project --base "$v")
    check "--base '$v': refused as no valid branch name, nothing recorded" \
        "$([[ "$out" == *"error: base: --base '$v' is not a valid branch name"* && "$out" == *"rc=2" && "$(cat "$C/.worktree-repos")" == "$hdr_before" ]]; echo $?)" "$out"
done
GOOD_SSH="$GIT_SSH_COMMAND"
out=$(GIT_SSH_COMMAND="$STUB/deadssh" dp "$H" base --issue 'owner/pkg_a#7' --type project --base pinned)
check "origin unreachable: the check cannot be made, nothing recorded" \
    "$([[ "$out" == *"could not check --base pinned for feature/issue-7 in $A ("*"Network is unreachable"* \
          && "$out" == *"nothing was recorded"* && "$out" == *"rc=2" && "$(cat "$C/.worktree-repos")" == "$hdr_before" ]]; echo $?)" "$out"
export GIT_SSH_COMMAND="$GOOD_SSH"
out=$(dp "$H" base --issue 'owner/pkg_a#7' --type project --base pinned)
check "--base pinned, on origin and sharing history: base=pinned recorded, entries unchanged" \
    "$([[ "$out" == *"recorded base=pinned in $C/.worktree-repos (named by --base"* && "$out" == *"base=pinned"$'\n'"rc=0" \
          && "$(head -n1 "$C/.worktree-repos")" == "$(head -n1 <<< "$hdr_before") base=pinned" \
          && "$(tail -n +2 "$C/.worktree-repos")" == "$(tail -n +2 <<< "$hdr_before")" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#7' --type project --base main)
check "after that, a different --base is refused" "$([[ "$out" == *"records base=pinned"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#7' --type project)
check "after that, no --base gives the recorded base" "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"

# A legacy layout's header (project=project) records a named base too.
create --issue owner/pkg_a#14 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --base main \
    || { cat "$SANDBOX/create.log"; fail "setup: package worktree owner/pkg_a#14 with --base main"; }
C14="$H/worktrees/issue-demo-owner-pkg_a-14"
{ printf '# project=project issue=owner/pkg_a#14 layer=l1\n'; tail -n +2 "$C14/.worktree-repos"; } > "$C14/hdr.new" && mv "$C14/hdr.new" "$C14/.worktree-repos"
out=$(dp "$H" base --issue 'owner/pkg_a#14' --type project --base main)
check "a project=project header: --base main recorded" \
    "$([[ "$out" == *"base=main"$'\n'"rc=0" && "$(head -n1 "$C14/.worktree-repos")" == "# project=project issue=owner/pkg_a#14 layer=l1 base=main" ]]; echo $?)" "$out"

# An owning branch with no history in common with the named base (an
# orphan): refused, nothing recorded.
create --issue owner/pkg_a#15 --type project --project demo --layer l1 --package-repos pkg_a --base main \
    || { cat "$SANDBOX/create.log"; fail "setup: package worktree owner/pkg_a#15 with --base main"; }
C15="$H/worktrees/issue-demo-owner-pkg_a-15"
A15="$C15/l1_ws/src/pkg_a"
strip_base "$C15"
git -C "$A15" checkout -q --orphan orphan15
git -C "$A15" commit -q --allow-empty -m "orphan root"
git -C "$A15" branch -q -f feature/issue-15 orphan15
git -C "$A15" checkout -q feature/issue-15
git -C "$A15" branch -q -D orphan15
hdr15=$(cat "$C15/.worktree-repos")
out=$(dp "$H" base --issue 'owner/pkg_a#15' --type project --base main)
check "an orphan owning branch: refused, no history in common, nothing recorded" \
    "$([[ "$out" == *"--base main cannot be the base of feature/issue-15 in $A15: 'feature/issue-15' has no commit in common with origin's 'main'."* \
          && "$out" == *"rc=2" && "$(cat "$C15/.worktree-repos")" == "$hdr15" ]]; echo $?)" "$out"

# --package-repos on an existing package worktree must be the set it was
# made with (C11: pkg_a,pkg_b); a --layer, the header's layer.
out=$(dp "$H" base --issue 'owner/pkg_a#11' --type project --layer l1 --package-repos pkg_b,pkg_a)
check "--package-repos naming the manifest's repositories, in another order: the recorded base" \
    "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#11' --type project --layer l1 --package-repos pkg_a)
check "--package-repos that differs from the manifest: refused, naming both" \
    "$([[ "$out" == *"was made with the repositories pkg_a,pkg_b, not --package-repos pkg_a"* && "$out" != *"base="* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$(dp "$H" where --issue 'owner/pkg_a#7' --type project)
check "where still prints A with base= in the header" "$([[ "$out" == "$A"$'\n'"rc=0" ]]; echo $?)" "$out"

# Workspace and single-repository issues have no package base.
out=$(dp "$WS" base --issue 7 --type workspace)
check "workspace issue: base prints nothing, exit 0" "$([[ "$out" == $'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$SOLO" base --issue 7 --type project --project solo)
check "single-repository project issue: base prints nothing, exit 0" "$([[ "$out" == $'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$SOLO" base --issue 7 --type project --project solo --base main)
check "single-repository project issue with --base: refused" \
    "$([[ "$out" == *"no package worktree"* && "$out" == *"rc=2" ]]; echo $?)" "$out"

# ----------------------------------------------------------------- case 14
# The loop end to end for one package issue, owner/pkg_a#17, from the
# session root H, with its base at the pin `pinned` (not origin's default
# branch): creation, where, the implement and pre-push review handoffs,
# step 8's behind-check and merge of the base, publish, the review fetch, a
# review and a checkpoint in A's timeline, then merge_pr.sh --pr
# owner/pkg_a#31 up to its (stubbed) merge: the gate reads A's timeline,
# its record lands in A and nowhere else, and a sibling pkg_b pull request
# with the same number leaves A's timeline alone.
echo "TEST: one package issue end to end, with its base at the pin"
strip_ansi() { sed "s/$(printf '\033')\[[0-9;]*m//g"; }
pin_a pinned
create --issue owner/pkg_a#17 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --base pinned \
    || { cat "$SANDBOX/create.log"; fail "setup: package worktree owner/pkg_a#17 with --base pinned"; }
C17="$H/worktrees/issue-demo-owner-pkg_a-17"
A17="$C17/l1_ws/src/pkg_a"
B17="$C17/l1_ws/src/pkg_b"
out=$(dp "$H" base --issue 'owner/pkg_a#17' --type project)
check "e2e: base= is the recorded pin" "$([[ "$out" == "base=pinned"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" where --issue 'owner/pkg_a#17' --type project)
check "e2e: where prints A" "$([[ "$out" == "$A17"$'\n'"rc=0" ]]; echo $?)" "$out"

# implement: a commit in A, the Implementation entry, check-exit OK.
echo "fix" > "$A17/fix.txt"
git -C "$A17" add fix.txt
git -C "$A17" commit -q -m "Fix the thing"
(cd "$A17" && entry Implementation "**Branch**: feature/issue-17 at \`$(git -C "$A17" rev-parse --short HEAD)\`" \
    | "$S/progress_append.sh" 17 --title "Fix the thing" >/dev/null 2>&1)
out=$(dp "$H" --check-exit --issue 'owner/pkg_a#17' --skill implement --type project --before 0)
check "e2e: check-exit finds the Implementation entry in A" \
    "$([[ "$out" == "status=OK"$'\n'"sha=$(git -C "$A17" rev-parse --short HEAD)"$'\n'"rc=0" ]]; echo $?)" "$out"

# The pre-push review handoff diffs against origin/<base>, also at round 3.
out=$(dp "$H" --issue 'owner/pkg_a#17' --skill review-code --type project)
check "e2e: the pre-push review-code task line names origin/pinned" \
    "$([[ "$out" == *"base=pinned"$'\n'"task=/review-code --branch origin/pinned --issue 17"$'\n'* ]]; echo $?)" "$out"
out=$(dp "$H" --issue 'owner/pkg_a#17' --skill review-code --type project --skill-prefix agent-workspace:)
check "e2e: with a skill prefix the task line keeps it" \
    "$([[ "$out" == *$'\n'"task=/agent-workspace:review-code --branch origin/pinned --issue 17"$'\n'* ]]; echo $?)" "$out"
out=$(dp "$H" --issue 'owner/pkg_a#17' --skill review-code --type project --pr 31)
check "e2e: a PR-mode review-code task line is unchanged" \
    "$([[ "$out" == *$'\n'"task=/review-code 31"$'\n'* ]]; echo $?)" "$out"
for _ in 1 2; do
    (cd "$A17" && entry 'Local Review (Pre-Push)' '**Verdict**: needs-work' "**Branch**: feature/issue-17 at \`$(git -C "$A17" rev-parse --short HEAD)\`" \
        | "$S/progress_append.sh" 17 >/dev/null 2>&1)
done
out=$(dp "$H" --issue 'owner/pkg_a#17' --skill review-code --type project)
check "e2e: round 3 keeps origin/pinned and adds the convergence scope" \
    "$([[ "$out" == *"task=/review-code --branch origin/pinned --issue 17 (round 3:"*"no cross-model reviewers)"* ]]; echo $?)" "$out"

# Step 8: origin's pinned moves 2 commits ahead, its main 3 (main is the
# default branch). The block from SKILL.md, in A, with --base pinned.
git -C "$PIN_SEED" fetch -q origin
git -C "$PIN_SEED" checkout -q -B pinned origin/pinned
for i in 1 2; do git -C "$PIN_SEED" commit -q --allow-empty -m "pinned $i"; done
git -C "$PIN_SEED" push -q origin pinned
git -C "$PIN_SEED" checkout -q -B main origin/main
for i in 1 2 3; do git -C "$PIN_SEED" commit -q --allow-empty -m "main $i"; done
git -C "$PIN_SEED" push -q origin main
STEP8=$(python3 - "$WS/.claude/skills/run-issue/SKILL.md" <<'PY3'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
blocks = [b for b in re.findall(r"```bash\n(.*?)```", text, re.S) if "check_branch_updates.sh" in b]
print(blocks[0] if len(blocks) == 1 else "")
PY3
)
check "SKILL.md has one step 8 block, and it takes [--base <base>]" \
    "$([[ "$STEP8" == *"check_branch_updates.sh [--base <base>]"* ]]; echo $?)" "$STEP8"
STEP8_PKG="${STEP8//\[--base <base>\]/--base pinned}"
STEP8_BARE="${STEP8//\[--base <base>\]/}"
out=$(cd "$A17" && bash -c "$STEP8_PKG" 2>&1 | strip_ansi); rc=$?
check "step 8 for a package issue: behind origin/pinned by 2, recommends merging origin/pinned" \
    "$([[ "$rc" -eq 0 && "$out" == *"Checking for updates in base branch (pinned)"* && "$out" == *"Base branch:     origin/pinned"* \
          && "$out" == *"Commits behind:  2"* && "$out" == *"git merge origin/pinned"* && "$out" != *"main"* ]]; echo $?)" "$out"
out=$(cd "$A17" && bash -c "$STEP8_BARE" 2>&1 | strip_ansi)
check "a bare call still compares with the default branch: behind origin/main by 3" \
    "$([[ "$out" == *"Checking for updates in default branch (main)"* && "$out" == *"Default branch:  main"* \
          && "$out" == *"Commits behind:  3"* && "$out" == *"git merge origin/main"* ]]; echo $?)" "$out"
CBU="$S/check_branch_updates.sh"
out=$(cd "$A17" && "$CBU" --strict --base pinned 2>&1 | strip_ansi)
rc=$(cd "$A17" && "$CBU" --strict --base pinned >/dev/null 2>&1; echo $?)
check "--strict --base pinned while behind pinned: exit 1, counting against pinned" \
    "$([[ "$rc" -eq 1 && "$out" == *"Commits behind:  2"* && "$out" == *"Strict mode: Blocking"* ]]; echo $?)" "rc=$rc $out"
for bad in "--base" "--base bad..name" "--bogus"; do
    # shellcheck disable=SC2086
    rc=$(cd "$A17" && "$CBU" $bad >/dev/null 2>&1; echo $?)
    check "check_branch_updates.sh $bad: refused with exit 2" "$([[ "$rc" -eq 2 ]]; echo $?)" "rc=$rc"
done
git -C "$A17" merge -q --no-edit origin/pinned
out=$(cd "$A17" && bash -c "$STEP8_PKG" 2>&1 | strip_ansi)
check "after merging origin/pinned: up to date with pinned, and origin/main's commits did not come in" \
    "$([[ "$out" == *"up-to-date with pinned"* ]] && ! git -C "$A17" merge-base --is-ancestor origin/main HEAD; echo $?)" "$out"

# A single-branch clone of main has no origin/pinned and a configured refspec
# that does not cover it: the explicit refspec still fetches it, and the
# branch is judged behind pinned by the true count.
SBC="$SANDBOX/single-branch-a"
git clone -q --single-branch --branch main "$REM/owner/pkg_a.git" "$SBC"
git -C "$SBC" checkout -q -b feature/issue-18
want=$(git -C "$REM/owner/pkg_a.git" rev-list --count main..pinned)
out=$(cd "$SBC" && "$CBU" --base pinned 2>&1 | strip_ansi)
rc=$(cd "$SBC" && "$CBU" --strict --base pinned >/dev/null 2>&1; echo $?)
check "single-branch clone of main, origin's pinned $want ahead: behind pinned by $want, --strict exits 1" \
    "$([[ "$want" -gt 0 && "$rc" -eq 1 && "$out" == *"Commits behind:  $want"* && "$out" == *"git merge origin/pinned"* \
          && "$out" != *"up-to-date"* && "$(git -C "$SBC" rev-parse origin/pinned)" == "$(git -C "$REM/owner/pkg_a.git" rev-parse pinned)" ]]; echo $?)" \
    "rc=$rc want=$want $out"
# A base origin does not have: a true message and exit 2, with or without --strict.
out=$(cd "$SBC" && "$CBU" --base no-such-base 2>&1 | strip_ansi)
rc=$(cd "$SBC" && "$CBU" --base no-such-base >/dev/null 2>&1; echo $?)
rcs=$(cd "$SBC" && "$CBU" --strict --base no-such-base >/dev/null 2>&1; echo $?)
check "a base origin does not have: 'origin has no branch', exit 2 (also --strict)" \
    "$([[ "$rc" -eq 2 && "$rcs" -eq 2 && "$out" == *"origin has no branch 'no-such-base'"* && "$out" != *"up-to-date"* \
          && "$out" != *"Could not fetch"* ]]; echo $?)" "rc=$rc rcs=$rcs $out"
# An origin that cannot be reached: a warning saying so, exit 0 (never blocks).
git -C "$SBC" remote set-url origin "$SANDBOX/no-such-origin.git"
raw=$(cd "$SBC" && "$CBU" --strict --base pinned 2>&1; echo "RC=$?"); rc=${raw##*RC=}; out=$(strip_ansi <<< "${raw%RC=*}")
check "origin unreachable: 'Could not fetch', not compared, exit 0 even with --strict" \
    "$([[ "$rc" -eq 0 && "$out" == *"Could not fetch 'pinned' from origin; not compared"* && "$out" != *"origin has no branch"* \
          && "$out" != *"up-to-date"* ]]; echo $?)" "rc=$rc $out"
# An origin that does not answer: ended by the time limit, said so, exit 0.
if command -v timeout >/dev/null 2>&1; then
    HANG_PIDS="$SANDBOX/cbu-hang.pids"
    printf '#!/usr/bin/env bash\necho $$ >> "%s"\nexec sleep 300\n' "$HANG_PIDS" > "$SANDBOX/cbu-hang-ssh"
    chmod +x "$SANDBOX/cbu-hang-ssh"
    git -C "$SBC" remote set-url origin "ssh://git@example.invalid/owner/pkg_a.git"
    started=$SECONDS
    raw=$(cd "$SBC" && GIT_SSH_COMMAND="$SANDBOX/cbu-hang-ssh" CHECK_BRANCH_UPDATES_TIMEOUT=1 "$CBU" --strict --base pinned 2>&1; echo "RC=$?")
    rc=${raw##*RC=}; out=$(strip_ansi <<< "${raw%RC=*}")
    elapsed=$((SECONDS - started))
    reached=no; left=""
    if [[ -s "$HANG_PIDS" ]]; then
        reached=yes
        while read -r p; do kill "$p" 2>/dev/null || true; done < "$HANG_PIDS"
        while read -r p; do kill -0 "$p" 2>/dev/null && left="$left $p"; done < "$HANG_PIDS"
    fi
    check "origin hangs: ended by CHECK_BRANCH_UPDATES_TIMEOUT (${elapsed}s < 60s), said so, exit 0; no process left" \
        "$([[ "$reached" == yes && -z "$left" && "$rc" -eq 0 && "$elapsed" -lt 60 \
              && "$out" == *"origin did not answer within 1s; not compared with pinned"* ]]; echo $?)" "rc=$rc reached=$reached left=$left $out"
fi
# With no --base the name comes from origin/HEAD or `remote show`, and main's
# script warned and exited 0 when it could not compare ("Could not fetch from
# remote"); it still warns with exit 0, never an error, in both cases:
# a stale origin/HEAD naming a branch origin no longer has, and an origin
# that names no default branch ("(unknown)").
NB="$SANDBOX/no-base"
git init -q --bare -b main "$NB/o.git"
git clone -q "$NB/o.git" "$NB/c" 2>/dev/null
git -C "$NB/c" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$NB/c" push -q origin main
git -C "$NB/c" checkout -q -b feature/issue-19
git -C "$NB/c" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/master
raw=$(cd "$NB/c" && "$CBU" 2>&1; echo "RC=$?"); rc=${raw##*RC=}; out=$(strip_ansi <<< "${raw%RC=*}")
check "no --base, stale origin/HEAD (master gone): a warning naming it, exit 0, no error" \
    "$([[ "$rc" -eq 0 && "$out" == *"Warning: origin has no branch 'master' (the default branch origin/HEAD names here"* \
          && "$out" != *"Error"* ]]; echo $?)" "rc=$rc $out"
git init -q --bare -b main "$NB/empty.git"
git -C "$NB/c" remote set-url origin "$NB/empty.git"
git -C "$NB/c" symbolic-ref -d refs/remotes/origin/HEAD
raw=$(cd "$NB/c" && "$CBU" 2>&1; echo "RC=$?"); rc=${raw##*RC=}; out=$(strip_ansi <<< "${raw%RC=*}")
check "no --base, origin names no default branch: a warning, exit 0, no error and no '(unknown)' branch" \
    "$([[ "$rc" -eq 0 && "$out" == *"Warning: origin does not name its default branch; not compared"* \
          && "$out" != *"Error"* && "$out" != *"(unknown)"* ]]; echo $?)" "rc=$rc $out"

# The approved pre-push review, publish (step 7's block), the review fetch.
(cd "$A17" && entry 'Local Review (Pre-Push)' '**Verdict**: approved' "**Branch**: feature/issue-17 at \`$(git -C "$A17" rev-parse --short HEAD)\`" \
    | "$S/progress_append.sh" 17 >/dev/null 2>&1)
out=$(cd "$A17" && AGENT_MODEL=m bash -c "$PUB" 2>&1); rc=$?
check "e2e: publish from A pushes feature/issue-17 to pkg_a's origin" \
    "$([[ "$rc" -eq 0 && "$(git -C "$REM/owner/pkg_a.git" rev-parse feature/issue-17)" == "$(git -C "$A17" rev-parse HEAD)" ]]; echo $?)" "rc=$rc $out"
GHF="$SANDBOX/ghfix17"
mkdir -p "$GHF"
pr_fixture() {  # <repo> <M> <head branch> <head sha> <base>
    printf '{"state":"OPEN","headRefName":"%s","title":"Fix the thing","headRefOid":"%s","comments":[{"body":"## Decision summary\\n\\n**What changed**: x"}],"body":"","baseRefName":"%s","url":"https://github.com/owner/%s/pull/%s"}\n' \
        "$3" "$4" "$5" "$1" "$2" > "$GHF/pr_owner_${1}_${2}.json"
}
pr_fixture pkg_a 31 feature/issue-17 "$(git -C "$A17" rev-parse HEAD)" pinned
gh_before=$(wc -l < "$GH_LOG")
out=$(cd "$A17" && GH_FIX="$GHF" "$S/fetch_pr_reviews.sh" --pr 31 2>&1); rc=$?
reads=$(tail -n +"$((gh_before + 1))" "$GH_LOG")
check "e2e: fetch_pr_reviews.sh --pr 31 from A reads owner/pkg_a's pull request" \
    "$([[ "$rc" -eq 0 && "$reads" == *"api --paginate repos/owner/pkg_a/pulls/31/reviews | cwd=$A17"* \
          && "$reads" != *"repos/owner/pkg_b"* ]]; echo $?)" "rc=$rc $reads $out"

# The post-push review at the head, then a checkpoint (bookkeeping after it),
# both pushed by the host.
(cd "$A17" && entry 'Local Review' '**Verdict**: approved' "**PR**: #31 at \`$(git -C "$A17" rev-parse --short HEAD)\`" '' '### Findings' \
    | "$S/progress_append.sh" 17 >/dev/null 2>&1)
(cd "$A17" && entry Checkpoint '**Decided-by**: owner' '**After**: merge' '**Decision**: merge' | "$S/progress_append.sh" 17 >/dev/null 2>&1)
git -C "$A17" push -q origin feature/issue-17
pr_fixture pkg_a 31 feature/issue-17 "$(git -C "$A17" rev-parse HEAD)" main
# A sibling pull request with the same number, pkg_b#31, from B's branch.
pr_fixture pkg_b 31 feature/pkg_a-issue-17 "$(git -C "$B17" rev-parse HEAD)" main
heads17() {  # every repository a misplaced record could land in, but A
    local d
    for d in "$WS" "$B17" "$PKG_A_HOSTED" "$PKG_B_HOSTED" "$A" "$A11"; do
        printf '%s %s %s\n' "$d" "$(git -C "$d" rev-parse HEAD)" "$(git -C "$d" status --porcelain | tr '\n' ' ')"
    done
    git -C "$REM/owner/pkg_b.git" for-each-ref --format='%(refname) %(objectname)'
}
merge17() {  # <owner/repo#M> [env...]: merge_pr.sh from the session root
    local ref="$1"; shift
    (cd "$H" && env GH_FIX="$GHF" "$@" "$S/merge_pr.sh" --pr "$ref" --no-wait 2>&1)
}
others_before=$(heads17)
a_before=$(git -C "$A17" rev-parse HEAD)
rc=0; out=$(merge17 owner/pkg_b#31 GH_MERGE_EXIT=1) || rc=$?
check "e2e: the sibling pkg_b#31 reads no timeline in A, records on its own pull request, and leaves A alone" \
    "$([[ "$out" == *"a sibling repository's pull request: this issue's records are in $A17, and a sibling's gate is not read there"* \
          && "$out" == *"posted as a comment on owner/pkg_b#31"* && "$out" != *"approved review at head"* \
          && "$(git -C "$A17" rev-parse HEAD)" == "$a_before" && -z "$(git -C "$A17" status --porcelain)" \
          && "$(git -C "$REM/owner/pkg_a.git" rev-parse feature/issue-17)" == "$a_before" && "$(heads17)" == "$others_before" \
          && -d "$C17" && ! -e "$C17/.agent/work-plans" ]]; echo $?)" "rc=$rc $out $(diff <(echo "$others_before") <(heads17))"
: > "$GHF/comments_posted.md"

# The owning pull request with a base other than the recorded one: one gate
# reason, report-only, the record committed and pushed in A only.
rc=0; out=$(merge17 owner/pkg_a#31 GH_MERGE_EXIT=1) || rc=$?
reasons=$(grep 'would have refused' <<< "$out")
check "e2e: owning PR targeting main: one reason (the base), report-only, recorded in A and pushed, nowhere else" \
    "$([[ "$reasons" == *"would have refused — targets main; this worktree's recorded base is pinned" \
          && "$out" == *"review at \`"*"covers head"* \
          && "$out" == *"Merge (report-only) entry recorded in $A17/.agent/work-plans/issue-17/progress.md and pushed"* \
          && "$(git -C "$A17" log -1 --format=%s)" == "progress: merge (report-only) for #17" \
          && "$(git -C "$REM/owner/pkg_a.git" rev-parse feature/issue-17)" == "$(git -C "$A17" rev-parse HEAD)" \
          && "$(heads17)" == "$others_before" && ! -e "$C17/.agent/work-plans" && ! -s "$GHF/comments_posted.md" ]]; echo $?)" \
    "rc=$rc $out $(diff <(echo "$others_before") <(heads17))"

# GitHub's head follows the record push; the base now matches: the gate
# passes on the review two bookkeeping commits back, nothing is recorded,
# the merge goes through and the cleanup removes the worktree.
pr_fixture pkg_a 31 feature/issue-17 "$(git -C "$A17" rev-parse HEAD)" pinned
a_before=$(git -C "$A17" rev-parse HEAD)
rc=0; out=$(merge17 owner/pkg_a#31) || rc=$?
check "e2e: owning PR on its base: the gate passes on A's timeline, nothing recorded, merged, worktree removed" \
    "$([[ "$rc" -eq 0 && "$out" == *"Review gate: approved review at head"* && "$out" != *"would have refused"* \
          && "$out" != *"entry recorded"* && "$(git -C "$REM/owner/pkg_a.git" rev-parse --verify -q feature/issue-17)" != "$a_before" \
          && ! -e "$C17" && "$out" == *"Done: PR #31 merged"* ]]; echo $?)" "rc=$rc $out"

# ------------------------------------------------------------------ case 18
echo "TEST: --workflow in a package worktree: progress.md in the owning checkout, an existing timeline kept, a symlink or a file at the records folder refused, sibling-only refused before anything is made"
mkdir -p "$WS/.agent/workflows"
printf '# standard\n' > "$WS/.agent/workflows/standard.md"
# Origin gains the records a resumed branch would carry on its base:
# pkg_b's main a timeline for issue 42, pkg_a's pinned (its pin by now) a
# progress.md for issue 43 that is a symlink to the repository's README.md.
seed18="$SANDBOX/seed18"
git clone -q "git@github.com:owner/pkg_b.git" "$seed18"
mkdir -p "$seed18/.agent/work-plans/issue-42"
printf -- '---\nissue: 42\n---\n\n# Issue #42 — kept\n\n## Plan Authored\n**Status**: complete\n' \
    > "$seed18/.agent/work-plans/issue-42/progress.md"
git -C "$seed18" add -A && git -C "$seed18" commit -q -m "issue 42 timeline" && git -C "$seed18" push -q origin main
rm -rf "$seed18"
git clone -q -b pinned "git@github.com:owner/pkg_a.git" "$seed18"
mkdir -p "$seed18/.agent/work-plans/issue-43"
ln -s ../../../README.md "$seed18/.agent/work-plans/issue-43/progress.md"
git -C "$seed18" add -A && git -C "$seed18" commit -q -m "issue 43 symlinked timeline" && git -C "$seed18" push -q origin pinned
# ... and for issue 45 a progress.md that is a directory.
mkdir -p "$seed18/.agent/work-plans/issue-45/progress.md"
printf 'x\n' > "$seed18/.agent/work-plans/issue-45/progress.md/note"
git -C "$seed18" add -A && git -C "$seed18" commit -q -m "issue 45 progress.md directory" && git -C "$seed18" push -q origin pinned
# ... and for issue 46 a regular file where its records folder belongs.
printf 'not a folder\n' > "$seed18/.agent/work-plans/issue-46"
git -C "$seed18" add -A && git -C "$seed18" commit -q -m "issue 46 records folder a file" && git -C "$seed18" push -q origin pinned
rm -rf "$seed18"

rc=0; create --issue owner/pkg_a#40 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --workflow standard || rc=$?
C40="$H/worktrees/issue-demo-owner-pkg_a-40"
P40="$C40/l1_ws/src/pkg_a/.agent/work-plans/issue-40/progress.md"
check "workflow: progress.md is made in the owning checkout, not the worktree's top folder or the sibling" \
    "$([[ "$rc" -eq 0 && -f "$P40" && "$(sed -n 2p "$P40")" == "workflow: standard" && "$(sed -n 3p "$P40")" == "issue: 40" \
          && ! -e "$C40/.agent/work-plans" && ! -e "$C40/l1_ws/src/pkg_b/.agent/work-plans/issue-40" ]]; echo $?)" \
    "rc=$rc $(cat "$SANDBOX/create.log")"

rc=0; create --issue owner/pkg_b#42 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --workflow standard || rc=$?
P42="$H/worktrees/issue-demo-owner-pkg_b-42/l1_ws/src/pkg_b/.agent/work-plans/issue-42/progress.md"
check "workflow: an existing timeline on the owning branch is kept, not overwritten" \
    "$([[ "$rc" -eq 0 && "$(sed -n 5p "$P42")" == "# Issue #42 — kept" && "$(tail -n1 "$P42")" == "**Status**: complete" \
          && -z "$(git -C "$(dirname "$(dirname "$(dirname "$(dirname "$P42")")")")" status --porcelain)" \
          && "$(cat "$SANDBOX/create.log")" == *"Kept the existing progress.md"* ]]; echo $?)" \
    "rc=$rc $(cat "$P42" 2>&1) $(cat "$SANDBOX/create.log")"

rc=0; create --issue owner/pkg_a#43 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --workflow standard || rc=$?
check "workflow: a symlinked progress.md is refused by the write gate, and the worktree and its new branches are rolled back" \
    "$([[ "$rc" -ne 0 && ! -e "$H/worktrees/issue-demo-owner-pkg_a-43" \
          && -z "$(git -C "$PKG_A_HOSTED" branch --list 'feature/issue-43')" \
          && -z "$(git -C "$PKG_B_HOSTED" branch --list 'feature/pkg_a-issue-43')" \
          && -z "$(git -C "$PKG_A_HOSTED" status --porcelain)" \
          && "$(cat "$SANDBOX/create.log")" == *"cannot be initialized: the records lookup refused"*"rolling back"* ]]; echo $?)" \
    "rc=$rc $(cat "$SANDBOX/create.log")"
rc=0; create --issue owner/pkg_a#43 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --workflow standard || rc=$?
check "workflow: a retry after that refusal reaches the same gate, not \"Worktree already exists\"" \
    "$([[ "$rc" -ne 0 && ! -e "$H/worktrees/issue-demo-owner-pkg_a-43" \
          && "$(cat "$SANDBOX/create.log")" != *"Worktree already exists"* \
          && "$(cat "$SANDBOX/create.log")" == *"cannot be initialized: the records lookup refused"* ]]; echo $?)" \
    "rc=$rc $(cat "$SANDBOX/create.log")"

rc=0; create --issue owner/pkg_a#45 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --workflow standard || rc=$?
check "workflow: a progress.md that is a directory is refused, not kept as a timeline, and the worktree is rolled back" \
    "$([[ "$rc" -ne 0 && ! -e "$H/worktrees/issue-demo-owner-pkg_a-45" \
          && "$(cat "$SANDBOX/create.log")" == *"progress.md exists and is not a regular file"*"rolling back"* \
          && "$(cat "$SANDBOX/create.log")" != *"Kept the existing progress.md"* ]]; echo $?)" \
    "rc=$rc $(cat "$SANDBOX/create.log")"

rc=0; create --issue owner/pkg_a#46 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --workflow standard || rc=$?
check "workflow: a regular file at issue-46 is refused by the gate, and the worktree is rolled back" \
    "$([[ "$rc" -ne 0 && ! -e "$H/worktrees/issue-demo-owner-pkg_a-46" \
          && -z "$(git -C "$PKG_A_HOSTED" branch --list 'feature/issue-46')" \
          && "$(cat "$SANDBOX/create.log")" == *"issue-46 exists and is not a directory"*"rolling back"* ]]; echo $?)" \
    "rc=$rc $(cat "$SANDBOX/create.log")"

rc=0; create --issue owner/pkg_a#44 --type project --project demo --layer l1 --package-repos pkg_b --workflow standard || rc=$?
check "workflow: sibling-only package worktree refused before anything is made (no worktree, no sibling branch)" \
    "$([[ "$rc" -ne 0 && ! -e "$H/worktrees/issue-demo-owner-pkg_a-44" \
          && -z "$(git -C "$PKG_B_HOSTED" branch --list 'feature/pkg_a-issue-44')" \
          && "$(cat "$SANDBOX/create.log")" == *"Error: --workflow standard writes progress.md into the issue's own checkout"*"Nothing was made"* ]]; echo $?)" \
    "rc=$rc $(cat "$SANDBOX/create.log")"
rc=0; create --issue owner/pkg_a#44 --type project --project demo --layer l1 --package-repos pkg_b || rc=$?
check "workflow: the same sibling-only worktree without --workflow is still made" \
    "$([[ "$rc" -eq 0 && -d "$H/worktrees/issue-demo-owner-pkg_a-44" ]]; echo $?)" "rc=$rc $(cat "$SANDBOX/create.log")"

# ------------------------------------------------------------------ case 19
echo "TEST: a handoff whose exit-contract timeline the records lookup refuses prints nothing on stdout"
# issue-40's progress.md, a symlink to issue 41's: the folder passes the
# records lookup (resolve_issue_dir), the file does not (records_file
# refuses a timeline reached through a symlink, issue 520).
A40="$C40/l1_ws/src/pkg_a"
mkdir -p "$A40/.agent/work-plans/issue-41"
mv "$P40" "$A40/.agent/work-plans/issue-41/progress.md"
ln -s ../issue-41/progress.md "$P40"
rc=0; stdout=$(cd "$H" && "$S/dispatch_phase.sh" --issue 'owner/pkg_a#40' --skill review-plan --type project 2>"$SANDBOX/handoff.err") || rc=$?
check "handoff: the lookup's refusal exits 2 with an empty stdout (no partial handoff)" \
    "$([[ "$rc" -eq 2 && -z "$stdout" && "$(cat "$SANDBOX/handoff.err")" == *"progress.md in "*" is a symlink"* ]]; echo $?)" \
    "rc=$rc stdout=[$stdout] stderr=$(cat "$SANDBOX/handoff.err")"
rm "$P40"
mv "$A40/.agent/work-plans/issue-41/progress.md" "$P40"
rmdir "$A40/.agent/work-plans/issue-41"
rc=0; stdout=$(cd "$H" && "$S/dispatch_phase.sh" --issue 'owner/pkg_a#40' --skill review-plan --type project 2>/dev/null) || rc=$?
check "handoff: with the timeline restored, the same handoff prints, naming it in the exit contract" \
    "$([[ "$rc" -eq 0 && "$stdout" == "worktree=$A40"$'\n'* && "$stdout" == *"entry to $P40 via"* ]]; echo $?)" "rc=$rc $stdout"

# ----------------------------------------------------------------- case 20
# A package backport worktree (issue 520): owner/pkg_a#52 backported to
# pkg_a's second branch `rel`, beside the issue's ordinary package
# worktree. Its header records base=rel and backport=rel, it holds the
# owning repository only, every lookup with --backport names it and
# without names the ordinary one, and merging its pull request removes it
# and keeps the ordinary worktree.
echo "TEST: a package backport worktree beside the ordinary one"
git -C "$REM/owner/pkg_a.git" branch rel main
create --issue owner/pkg_a#52 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b \
    || { cat "$SANDBOX/create.log"; fail "setup: ordinary package worktree owner/pkg_a#52"; }
C52="$H/worktrees/issue-demo-owner-pkg_a-52"
A52="$C52/l1_ws/src/pkg_a"
rc=0; (cd "$H" && "$S/worktree_create.sh" --issue owner/pkg_a#52 --type project --project demo --layer l1 --package-repos pkg_a,pkg_b --backport rel) \
    > "$SANDBOX/create.log" 2>&1 || rc=$?
check "backport: --package-repos naming a sibling is refused, nothing made" \
    "$([[ "$rc" -ne 0 && ! -d "$C52-backport-rel" ]]; echo $?)" "$(tail -3 "$SANDBOX/create.log")"
create --issue owner/pkg_a#52 --type project --project demo --layer l1 --package-repos pkg_a --backport rel \
    || { cat "$SANDBOX/create.log"; fail "setup: package backport worktree owner/pkg_a#52 --backport rel"; }
CB="$C52-backport-rel"
AB="$CB/l1_ws/src/pkg_a"
hdr=$(head -n1 "$CB/.worktree-repos" 2>/dev/null)
check "backport: the header records base=rel and backport=rel; one entry, the owning repository" \
    "$([[ "$hdr" == "# project=demo issue=owner/pkg_a#52 layer=l1"*" base=rel"*" backport=rel"* \
          && "$(tail -n +2 "$CB/.worktree-repos" | grep -c .)" -eq 1 && ! -d "$CB/l1_ws/src/pkg_b" ]]; echo $?)" "$(cat "$CB/.worktree-repos" 2>/dev/null)"
check "backport: its branch feature/issue-52-backport-rel starts at origin's rel" \
    "$([[ "$(git -C "$AB" branch --show-current)" == feature/issue-52-backport-rel \
          && "$(git -C "$AB" rev-parse HEAD)" == "$(git -C "$REM/owner/pkg_a.git" rev-parse rel)" ]]; echo $?)"
out=$(dp "$H" where --issue 'owner/pkg_a#52' --type project --backport rel)
check "backport: where --backport rel names the backport's owning checkout" "$([[ "$out" == "$AB"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" where --issue 'owner/pkg_a#52' --type project)
check "backport: where without --backport names the ordinary one" "$([[ "$out" == "$A52"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#52' --type project --backport rel)
check "backport: base --backport rel prints base=rel from the header" "$([[ "$out" == "base=rel"$'\n'"rc=0" ]]; echo $?)" "$out"
out=$(dp "$H" base --issue 'owner/pkg_a#52' --type project --backport rel --base main)
check "backport: base --backport with --base is refused" "$([[ "$out" == *"--backport fixes the base"* && "$out" == *"rc=2" ]]; echo $?)" "$out"
out=$("$S/records_file.sh" 52 progress "$AB" 2>&1)
check "backport: the records lookup in its checkout names issue-52/backport-rel/" \
    "$([[ "$out" == "$AB/.agent/work-plans/issue-52/backport-rel/progress.md" ]]; echo $?)" "$out"
out=$(bash -c 'source "$1/_resolve_work_plans_dir.sh"; owning_branch_of "$2" 52; owning_branch_of "$3" 52' _ "$S" "$CB" "$C52" 2>&1)
check "backport: owning_branch_of names the backport branch for it and feature/issue-52 for the ordinary one" \
    "$([[ "$out" == "feature/issue-52-backport-rel"$'\n'"feature/issue-52" ]]; echo $?)" "$out"
# The backport's pull request #53, reviewed at its head, merged.
echo "carried" > "$AB/carried.txt"
git -C "$AB" add carried.txt
git -C "$AB" commit -q -m "carried fix"
(cd "$AB" && entry 'Local Review' '**Verdict**: approved' "**PR**: #53 at \`$(git -C "$AB" rev-parse --short HEAD)\`" '' '### Findings' \
    | "$S/progress_append.sh" 52 >/dev/null 2>&1)
git -C "$AB" push -q origin feature/issue-52-backport-rel
pr_fixture pkg_a 53 feature/issue-52-backport-rel "$(git -C "$AB" rev-parse HEAD)" rel
rc=0; out=$(merge17 owner/pkg_a#53) || rc=$?
check "backport: merging its pull request passes the gate on the backport folder, removes the backport worktree, keeps the ordinary one" \
    "$([[ "$rc" -eq 0 && "$out" == *"Review gate: approved review at head"* && ! -e "$CB" && -d "$C52" && -d "$A52" ]]; echo $?)" "rc=$rc $out"

echo
echo "test_package_issue_loop: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
