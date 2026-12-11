#!/usr/bin/env bash
# Tests for .agent/scripts/_resolve_work_plans_dir.sh
#
# Run: bash .agent/scripts/tests/test_resolve_work_plans_dir.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Issue 393: the records scripts run from a sandbox workspace's copy, never
# in place, so they read the sandbox's registry (see _records_sandbox.sh).
source "$SCRIPT_DIR/_records_sandbox.sh"
RS_WS="$(rs_make)" || exit 1
HELPER="${RS_WS}/.agent/scripts/_resolve_work_plans_dir.sh"

PASS=0
FAIL=0

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    expected: ${expected}"
        echo "    actual:   ${actual}"
        FAIL=$((FAIL + 1))
    fi
}

assert_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    needle:   ${needle}"
        echo "    haystack: ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

assert_not_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        echo "  PASS: $label"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $label"
        echo "    unexpected needle: ${needle}"
        echo "    haystack:          ${haystack}"
        FAIL=$((FAIL + 1))
    fi
}

# ---- Test: rule-3 error output is clean (issue #151 bug 1) ----
#
# Before the fix, line 59 had two echo statements concatenated:
#   echo "ERROR: ..."        echo ""
# …which parses as one echo command with multiple arguments and leaks
# the literal word "echo" into the error output. Regression test pins
# the error message shape.
test_rule3_output_is_clean() {
    echo "TEST: rule-3 output has no literal 'echo' leaked"

    local out
    out=$(
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 999 2>&1 || true
    )

    assert_contains "error header present" \
        "ERROR: refusing to resolve work-plans dir for issue #999 outside its worktree." \
        "$out"
    assert_not_contains "no literal 'echo' leaked into output" \
        "worktree. echo" "$out"
    # First line should end at "worktree." followed by newline, not " echo".
    local first_line
    first_line=$(printf '%s\n' "$out" | head -n1)
    assert_eq "first line ends cleanly at 'worktree.'" \
        "ERROR: refusing to resolve work-plans dir for issue #999 outside its worktree." \
        "$first_line"
}

# ---- Test: no-args call under set -u returns 1 cleanly (issue #151 bug 2) ----
#
# cross_model_review.sh runs under `set -euo pipefail`. Before the fix,
# `local issue="$1"` triggered bash's unbound-variable error before the
# explicit check on line 35 could run. Regression test exercises the
# same set-u context as the real caller.
test_no_args_under_set_u() {
    echo "TEST: resolve_work_plans_dir with no args under set -u"

    local out rc
    out=$(
        set -u
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 2>&1 || echo "__RC__=$?"
    )
    # `|| true` so a missing __RC__ match (regression: function stopped
    # returning non-zero) doesn't crash the whole test run via pipefail.
    rc=$(printf '%s\n' "$out" | grep -oE '__RC__=[0-9]+$' | tail -n1 | cut -d= -f2 || true)

    assert_eq "returns 1" "1" "$rc"
    assert_contains "intended error surfaced" \
        "issue number required" "$out"
    assert_not_contains "no bash unbound-variable leak" \
        "unbound variable" "$out"
}

# ---- Test: rule-1 override returned verbatim ----
test_rule1_override() {
    echo "TEST: WORK_PLANS_DIR_OVERRIDE returned verbatim"

    local out
    out=$(
        WORK_PLANS_DIR_OVERRIDE=/tmp/custom/path
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 42
    )
    assert_eq "override echoed as-is" "/tmp/custom/path" "$out"

    # Even a relative path is returned verbatim — that's the documented
    # contract post-#148.
    out=$(
        export WORK_PLANS_DIR_OVERRIDE=./relative/path
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 42
    )
    assert_eq "relative override echoed verbatim" "./relative/path" "$out"
}

# ---- Test: rule-2 WORKTREE_ISSUE match returns toplevel-anchored path ----
test_rule2_worktree_match() {
    echo "TEST: WORKTREE_ISSUE match returns toplevel-anchored path"

    local out toplevel
    toplevel=$(git rev-parse --show-toplevel 2>/dev/null || true)
    [[ -z "$toplevel" ]] && { echo "  SKIP: not in a git repo"; return; }

    out=$(
        unset WORK_PLANS_DIR_OVERRIDE
        WORKTREE_ISSUE=42
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 42
    )
    assert_eq "path under toplevel" \
        "${toplevel}/.agent/work-plans/issue-42" "$out"
}

# ---- Test: rule-3 mismatch message names both issues ----
test_rule3_mismatch_message() {
    echo "TEST: mismatch message names both WORKTREE_ISSUE and requested issue"

    local out
    out=$(
        unset WORK_PLANS_DIR_OVERRIDE
        export WORKTREE_ISSUE=100
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 42 2>&1 || true
    )
    assert_contains "mentions current WORKTREE_ISSUE" "'100', not '42'" "$out"
}

# ---- Rule 2b helpers: temp git repos with controlled dir/branch names ----
#
# make_temp_repo <basename> <branch> — creates an empty git repo whose
# toplevel basename and initial branch are controlled, echoes its path.
# No commits needed: `git branch --show-current` reports unborn branches.
# TMP_ROOT is created eagerly in the parent shell: make_temp_repo runs
# inside $(...) subshells, so any assignment there would not persist and
# the EXIT trap (_records_sandbox.sh's) would miss it.
TMP_ROOT=$(mktemp -d -p "$RS_ROOT")
make_temp_repo() {
    local base="$1" branch="$2"
    local repo="${TMP_ROOT}/$base"
    git init -q -b "$branch" "$repo"
    echo "$repo"
}

# ---- Test: rule-2b resolves from worktree dir name when env unset (issue #224) ----
test_rule2b_dir_name_match() {
    echo "TEST: unset WORKTREE_ISSUE resolves via issue-<slug>-<N> dir name"

    local repo out
    repo=$(make_temp_repo "issue-workspace-55" "some-branch")
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 55
    )
    assert_eq "path under matching worktree toplevel" \
        "${repo}/.agent/work-plans/issue-55" "$out"
}

# ---- Test: rule-2b resolves from branch name when env unset (issue #224) ----
test_rule2b_branch_name_match() {
    echo "TEST: unset WORKTREE_ISSUE resolves via feature/issue-<N> branch"

    local repo out
    repo=$(make_temp_repo "plain-checkout" "feature/issue-56")
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 56
    )
    assert_eq "path under branch-matched toplevel" \
        "${repo}/.agent/work-plans/issue-56" "$out"

    # Described branch variant: feature/ISSUE-<N>-<description> (case-insensitive).
    repo=$(make_temp_repo "plain-checkout-2" "feature/ISSUE-57-fix-thing")
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 57
    )
    assert_eq "described branch variant resolves" \
        "${repo}/.agent/work-plans/issue-57" "$out"
}

# ---- Test: rule-2b still refuses outside any matching worktree ----
test_rule2b_refuses_outside_worktree() {
    echo "TEST: unset WORKTREE_ISSUE outside any matching worktree still refuses"

    local repo out rc
    repo=$(make_temp_repo "main-checkout" "main")
    rc=0
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 58 2>&1
    ) || rc=$?
    assert_eq "returns 1" "1" "$rc"
    assert_contains "refusal message present" \
        "refusing to resolve work-plans dir for issue #58" "$out"
}

# ---- Test: rule-2b number boundaries are exact ----
test_rule2b_number_boundary() {
    echo "TEST: issue number match is exact (no prefix/suffix bleed)"

    local repo out rc
    # Dir encodes 2244; requesting 224 must refuse.
    repo=$(make_temp_repo "issue-workspace-2244" "feature/issue-2244")
    rc=0
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 224 2>&1
    ) || rc=$?
    assert_eq "issue-x-2244 does not satisfy 224" "1" "$rc"
    assert_contains "refusal message present" \
        "refusing to resolve work-plans dir for issue #224" "$out"
}

# ---- Test: set-but-mismatched WORKTREE_ISSUE never takes the fallback ----
test_mismatched_env_still_refuses_in_matching_dir() {
    echo "TEST: mismatched WORKTREE_ISSUE refuses even inside a matching worktree"

    local repo out rc
    # Dir and branch both encode 59, but the env var asserts 100 —
    # the #147 guard must win over the #224 fallback.
    repo=$(make_temp_repo "issue-workspace-59" "feature/issue-59")
    rc=0
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE
        export WORKTREE_ISSUE=100
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 59 2>&1
    ) || rc=$?
    assert_eq "returns 1" "1" "$rc"
    assert_contains "mismatch message names both issues" "'100', not '59'" "$out"
}

# ---- Test: the records lookup (issue 393) ----
# records_root names the base whose .agent/work-plans/issue-<N>/ holds the
# records (today the checkout's top, from any folder inside it); records_dir
# and records_file build on it; bad input is refused, not guessed.
# shellcheck disable=SC1090 # HELPER is fixed above; each case sources it in a subshell
test_records_lookup() {
    echo "TEST: records_root / records_dir / records_file (issue 393)"

    local repo out rc
    repo=$(make_temp_repo "issue-workspace-77" "feature/issue-77")
    mkdir -p "$repo/sub/deeper"
    out=$( cd "$repo/sub/deeper" && source "${HELPER}" && records_root 77 )
    assert_eq "records_root from a subfolder is the checkout top" "$repo" "$out"
    out=$( source "${HELPER}" && records_root 77 "$repo/sub" )
    assert_eq "records_root <N> <dir> judges <dir>, not \$PWD" "$repo" "$out"
    out=$( source "${HELPER}" && records_dir 77 "$repo/sub" )
    assert_eq "records_dir is the base + .agent/work-plans/issue-<N>" \
        "$repo/.agent/work-plans/issue-77" "$out"
    out=$( source "${HELPER}" && records_file 77 plan "$repo" )
    assert_eq "records_file plan" "$repo/.agent/work-plans/issue-77/plan.md" "$out"
    out=$( source "${HELPER}" && records_file 77 progress "$repo" )
    assert_eq "records_file progress" "$repo/.agent/work-plans/issue-77/progress.md" "$out"

    rc=0; out=$( source "${HELPER}" && records_file 77 notes "$repo" 2>&1 ) || rc=$?
    assert_eq "records_file refuses an unknown kind (rc)" "1" "$rc"
    assert_contains "records_file names the kinds" "plan or progress" "$out"
    rc=0; out=$( source "${HELPER}" && records_root abc "$repo" 2>&1 ) || rc=$?
    assert_eq "records_root refuses a non-numeric issue (rc)" "1" "$rc"
    local plain="${TMP_ROOT}/not-a-repo"
    mkdir -p "$plain"
    rc=0; out=$( source "${HELPER}" && records_root 77 "$plain" 2>&1 ) || rc=$?
    assert_eq "records_root refuses a folder in no git checkout (rc)" "1" "$rc"
    assert_contains "records_root says why" "is not inside a git repository" "$out"
    rc=0; out=$( source "${HELPER}" && records_file 77 progress "$plain" 2>&1 ) || rc=$?
    assert_eq "records_file passes the refusal on (rc)" "1" "$rc"

    # A package worktree's top folder is refused by the records gate, through
    # the lookup as before it (issue 429).
    local pkg="${TMP_ROOT}/pkgwt"
    mkdir -p "$pkg"
    git init -q -b main "$pkg"
    git init -q -b feature/issue-77 "$pkg/lib"
    printf '# worktree-repos issue=acme/lib#77 base=main\norigin\tlib\tfeature/issue-77\n' > "$pkg/.worktree-repos"
    rc=0; out=$( source "${HELPER}" && records_dir 77 "$pkg" 2>&1 ) || rc=$?
    assert_eq "records_dir refuses a package worktree's top folder (rc)" "1" "$rc"
    assert_contains "the refusal names the issue's checkout" "$pkg/lib" "$out"
    out=$( source "${HELPER}" && records_dir 77 "$pkg/lib" )
    assert_eq "records_dir in the package's issue checkout" \
        "$pkg/lib/.agent/work-plans/issue-77" "$out"
}

# ---- Test: a backport branch's records folder (issue 520) ----
# records_dir answers issue-<N>/backport-<slug>/ on
# feature/issue-<N>-backport-<base> (prefix case ignored; <slug> is <base>
# in lower case with every / as ~, so no two bases share a folder), and
# issue-<N>/ on every other branch; records_issue_dir is the issue's own
# folder on any branch; progress_append.sh writes into the backport folder
# and never creates issue-<N>/progress.md there; _bookkeeping.sh's
# issue-<N>/* pattern covers the subfolder.
# shellcheck disable=SC1090 # HELPER is fixed above; each case sources it in a subshell
test_records_backport_dir() {
    echo "TEST: records_dir on a backport branch (issue 520)"

    local repo out rc
    repo=$(make_temp_repo "issue-workspace-88-bp" "feature/issue-88-backport-jazzy")
    out=$( source "${HELPER}" && records_dir 88 "$repo" )
    assert_eq "records_dir on feature/issue-N-backport-jazzy is issue-N/backport-jazzy" \
        "$repo/.agent/work-plans/issue-88/backport-jazzy" "$out"
    out=$( source "${HELPER}" && records_file 88 progress "$repo" )
    assert_eq "records_file follows it" \
        "$repo/.agent/work-plans/issue-88/backport-jazzy/progress.md" "$out"
    out=$( source "${HELPER}" && records_issue_dir 88 "$repo" )
    assert_eq "records_issue_dir is the issue's own folder on a backport branch" \
        "$repo/.agent/work-plans/issue-88" "$out"

    git -C "$repo" checkout -q -b Feature/Issue-88-Backport-release/Jazzy
    out=$( source "${HELPER}" && records_dir 88 "$repo" )
    assert_eq "case ignored in the branch form, base in lower case, / as ~" \
        "$repo/.agent/work-plans/issue-88/backport-release~jazzy" "$out"
    git -C "$repo" checkout -q -b feature/issue-88-backport-release-jazzy
    out=$( source "${HELPER}" && records_dir 88 "$repo" )
    assert_eq "release-jazzy and release/jazzy get different folders" \
        "$repo/.agent/work-plans/issue-88/backport-release-jazzy" "$out"
    out=$( source "${HELPER}" && records_backport_sub 88 "FEATURE/ISSUE-88-BACKPORT-Release/JAZZY" )
    assert_eq "records_backport_sub from the name alone: prefix at its fixed length, base lowered" \
        "/backport-release~jazzy" "$out"
    out=$( source "${HELPER}" && records_backport_sub 88 "feature/issue-88-fix" )
    assert_eq "records_backport_sub on an ordinary branch prints nothing" "" "$out"

    git -C "$repo" checkout -q -b feature/issue-88-backport-
    out=$( source "${HELPER}" && records_dir 88 "$repo" )
    assert_eq "an empty base is no backport branch" "$repo/.agent/work-plans/issue-88" "$out"
    git -C "$repo" checkout -q -b feature/issue-88-backports-fix
    out=$( source "${HELPER}" && records_dir 88 "$repo" )
    assert_eq "feature/issue-N-backports-... is no backport branch" "$repo/.agent/work-plans/issue-88" "$out"
    git -C "$repo" checkout -q -b feature/issue-888-backport-jazzy
    rc=0; out=$( source "${HELPER}" && records_dir 88 "$repo" 2>&1 ) || rc=$?
    assert_eq "another issue's backport branch: the issue's folder, not a backport folder" \
        "0:$repo/.agent/work-plans/issue-88" "$rc:$out"
    git -C "$repo" checkout -q -b feature/issue-88
    out=$( source "${HELPER}" && records_dir 88 "$repo" )
    assert_eq "an ordinary issue branch is unchanged" "$repo/.agent/work-plans/issue-88" "$out"

    # The write rule accepts the backport branch, and progress_append.sh
    # lands in the backport folder.
    git -C "$repo" checkout -q -b feature/issue-88-backport-jazzy-2
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
    rc=0; out=$( source "${HELPER}" && records_path --write "$repo/.agent/work-plans/issue-88/backport-jazzy-2/progress.md" "$repo" 2>&1 ) || rc=$?
    assert_eq "records_path --write accepts the backport folder on its branch" "0" "$rc"
    rc=0
    out=$(cd "$repo" && printf '## Checkpoint\n**Status**: complete\n**When**: 2026-12-10 10:00 -05:00\n**By**: t (m)\n**Decided-by**: owner\n**After**: merge\n**Decision**: proceed\n' \
        | AGENT_NAME=t AGENT_EMAIL=t@t GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t \
          bash "${RS_WS}/.agent/scripts/progress_append.sh" 88 2>&1) || rc=$?
    assert_eq "progress_append.sh on a backport branch (rc)" "0" "$rc"
    assert_eq "the entry lands in issue-N/backport-<base>/progress.md" "yes" \
        "$([[ -f "$repo/.agent/work-plans/issue-88/backport-jazzy-2/progress.md" ]] && echo yes || echo no)"
    assert_eq "issue-N/progress.md is not created on the backport branch" "no" \
        "$([[ -e "$repo/.agent/work-plans/issue-88/progress.md" ]] && echo yes || echo no)"
    assert_eq "the commit holds only the backport folder's file" \
        ".agent/work-plans/issue-88/backport-jazzy-2/progress.md" \
        "$(git -C "$repo" show --name-only --format= HEAD)"

    # The merge gate's bookkeeping pattern covers the subfolder.
    local from to
    from=$(git -C "$repo" rev-parse HEAD~1)
    to=$(git -C "$repo" rev-parse HEAD)
    rc=0; out=$( source "${RS_WS}/.agent/scripts/_bookkeeping.sh" && _review_bookkeeping_between "$repo" "$from" "$to" 88 2>&1 ) || rc=$?
    assert_eq "_bookkeeping.sh's issue-N/* covers issue-N/backport-<base>/progress.md" "0" "$rc"
}

# ---- Test: the ownership step and the home lookup (issue 726) ----
# A sandbox workspace (a git repository holding copies of the helper, the
# registry helpers and the project types, with its own projects.local),
# a linked worktree of it, and a linked worktree of a --separate-git-dir
# clone of it (git names no main checkout for that one; the fixture of
# test_worktree_main_root.sh).
# shellcheck disable=SC1090 # the helpers are sandbox copies, sourced in subshells
test_records_owner() {
    echo "TEST: records_owner / records_home_root (issue 726)"

    local t ws wt sep sepwt reg out rc
    t=$(cd "$TMP_ROOT" && pwd -P)/own
    ws="$t/ws"
    mkdir -p "$ws/.agent/scripts"
    git init -q -b main "$ws"
    cp "$HELPER" "${SCRIPT_DIR}/../_project_registry.sh" "$ws/.agent/scripts/"
    cp -R "${SCRIPT_DIR}/../../project_types" "$ws/.agent/"
    git -C "$ws" add -A
    git -C "$ws" -c user.name=t -c user.email=t@example.invalid commit -q -m init
    wt="$ws/worktrees/workspace/issue-workspace-5"
    git -C "$ws" worktree add -q -b feature/issue-5 "$wt" main
    sep="$t/sepclone"
    git clone -q --separate-git-dir="$t/sep.git" "$ws" "$sep"
    sepwt="$sep/wt"
    git -C "$sep" worktree add -q -b feature/issue-6 "$sepwt" main

    # Registered: a single_project git root; a parent root with one
    # non-git instance; a non-git root inside the workspace tree.
    git init -q -b main "$t/sp"
    mkdir -p "$t/sp/sub" "$t/fam/a/deep" "$ws/inner/x"
    git init -q -b main "$t/other"
    mkdir -p "$t/other/sub" "$t/plain"
    reg="$ws/.agent/projects.local"
    {
        printf 'sp single_project %s\n' "$t/sp"
        printf 'fam project %s\n' "$t/fam"
        printf 'fam-a ros2_colcon %s parent=fam\n' "$t/fam/a"
        printf 'inws ros2_colcon %s\n' "$ws/inner"
    } > "$reg"
    local H="$ws/.agent/scripts/_resolve_work_plans_dir.sh"
    local HW="$wt/.agent/scripts/_resolve_work_plans_dir.sh"
    local HS="$sepwt/.agent/scripts/_resolve_work_plans_dir.sh"

    out=$( source "$H" && records_owner "$ws/.agent" )
    assert_eq "a workspace folder is the workspace's" "$(printf 'workspace\t%s' "$ws")" "$out"
    out=$( source "$H" && records_owner "$wt" )
    assert_eq "a linked worktree of the workspace is the workspace's" "$(printf 'workspace\t%s' "$wt")" "$out"
    out=$( source "$H" && records_owner "$t/sp/sub" )
    assert_eq "a registered root's subfolder is the project's" \
        "$(printf 'project\tsp\tsingle_project\t%s' "$t/sp")" "$out"
    out=$( source "$HW" && records_owner "$t/sp" )
    assert_eq "from a linked worktree's scripts the main checkout's registry is read" \
        "$(printf 'project\tsp\tsingle_project\t%s' "$t/sp")" "$out"
    out=$( source "$H" && records_owner "$t/fam/a/deep" )
    assert_eq "an instance under a parent root is the instance's" \
        "$(printf 'project\tfam-a\tros2_colcon\t%s' "$t/fam/a")" "$out"
    out=$( source "$H" && records_owner "$t/fam" )
    assert_eq "the parent root itself is the parent's" \
        "$(printf 'project\tfam\tproject\t%s' "$t/fam")" "$out"
    out=$( source "$H" && records_owner "$ws/inner/x" )
    assert_eq "a registered non-git root inside the workspace tree is the project's" \
        "$(printf 'project\tinws\tros2_colcon\t%s' "$ws/inner")" "$out"
    out=$( source "$H" && records_owner "$t/other/sub" )
    assert_eq "an unregistered git repository is none, with its top" "$(printf 'none\t%s' "$t/other")" "$out"
    rc=0; out=$( source "$H" && records_owner "$t/plain" 2>&1 ) || rc=$?
    assert_eq "a folder in no repository and no root is refused (rc)" "1" "$rc"
    assert_contains "the refusal says why" "in no git repository" "$out"
    rc=0; out=$( source "$H" && records_owner "$t/nope" 2>&1 ) || rc=$?
    assert_eq "a missing folder is refused (rc)" "1" "$rc"
    rc=0; out=$( source "$HS" && records_owner "$t/other" 2>&1 ) || rc=$?
    assert_eq "from a separate-git-dir clone's linked worktree, outside it, refused (rc)" "1" "$rc"
    assert_contains "the refusal names the missing registry" "no registry was found from this linked worktree" "$out"
    out=$( source "$HS" && records_owner "$sepwt" )
    assert_eq "that worktree itself is still the workspace's" "$(printf 'workspace\t%s' "$sepwt")" "$out"

    # Home lookup.
    out=$( source "$H" && records_home_root "$ws/.agent" )
    assert_eq "records_home_root of a workspace folder is its top" "$ws" "$out"
    out=$( source "$H" && records_home_root "$t/other/sub" )
    assert_eq "records_home_root of an unregistered repository is its top" "$t/other" "$out"
    out=$( source "$H" && records_home_root "$t/sp/sub" )
    assert_eq "a single_project root with home_repo unset is its own home" "$t/sp" "$out"
    rc=0; out=$( source "$H" && records_home_root "$t/fam" 2>&1 ) || rc=$?
    assert_eq "a parent root goes to its instance, non-git and unset: refused (rc)" "1" "$rc"
    assert_contains "the refusal names the instance's setting" "project_setting.sh set fam-a home_repo=<repo>" "$out"
    assert_contains "the refusal names home_repo" "sets no home_repo" "$out"

    # onboard-project question d's command: with WS_ROOT's "." fallback
    # (run from the workspace), the helper is sourced before the cd, so
    # the relative path still finds it, and the lookup answers for the
    # folder the cd went to.
    out=$( cd "$ws" && WS_ROOT=. && source "$WS_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" \
        && cd "$t/sp/sub" && records_home_root 2>&1 ) || true
    assert_eq "sourced with a relative path, then cd: the lookup answers for the new folder" "$t/sp" "$out"
    local skill="${SCRIPT_DIR}/../../../.claude/skills/onboard-project/SKILL.md"
    assert_contains "onboard-project sources the helper before the cd" \
        '(source "$WS_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" && cd <distro-folder> && records_home_root)' \
        "$(cat "$skill")"
    assert_not_contains "onboard-project no longer cds before sourcing" \
        '(cd <distro-folder> && source "$WS_ROOT/' "$(cat "$skill")"
    # Its offer of home_repo names compares physical paths, as
    # _wpd_is_git_top does, so a path through a link is not left out.
    assert_contains "onboard-project compares the top check's paths physically" \
        '`(cd "$(git -C <path> rev-parse --show-toplevel)" && pwd -P)`' "$(cat "$skill")"
    ln -s "$t/other" "$t/otherlink"
    assert_eq "that check holds for a repository's top reached through a link" \
        "$(cd "$t/otherlink" && pwd -P)" "$(cd "$(git -C "$t/otherlink" rev-parse --show-toplevel)" && pwd -P)"

    # An inherited GIT_DIR / GIT_WORK_TREE (the workspace's) does not
    # redirect the lookups' git calls, and stays set for the caller.
    out=$( export GIT_DIR="$ws/.git" GIT_WORK_TREE="$ws"; source "$H" && records_owner "$t/other/sub" )
    assert_eq "with GIT_DIR set: an unregistered repository is still none, with its top" \
        "$(printf 'none\t%s' "$t/other")" "$out"
    rc=0; out=$( export GIT_DIR="$ws/.git" GIT_WORK_TREE="$ws"; source "$H" && records_owner "$t/plain" 2>&1 ) || rc=$?
    assert_eq "with GIT_DIR set: a folder in no repository is still refused (rc)" "1" "$rc"
    out=$( export GIT_DIR="$ws/.git" GIT_WORK_TREE="$ws"; source "$H" && records_home_root "$t/other/sub" )
    assert_eq "with GIT_DIR set: records_home_root of an unregistered repository is its top" "$t/other" "$out"
    out=$( export GIT_DIR="$ws/.git" GIT_WORK_TREE="$ws"; source "$H" && records_owner "$t/other" >/dev/null; printf '%s' "$GIT_DIR" )
    assert_eq "the caller's GIT_DIR is left as it was" "$ws/.git" "$out"

    # An exported CDPATH naming a folder that also holds "sub" does not
    # send a relative <dir> there (cd would also print the path it took).
    out=$( cd "$t/sp" && export CDPATH="$t/other"; source "$H" && records_owner sub 2>/dev/null ) || true
    assert_eq "with CDPATH set: a relative folder is still the current directory's" \
        "$(printf 'project\tsp\tsingle_project\t%s' "$t/sp")" "$out"
    out=$( cd "$t/sp" && export CDPATH="$t/other"; source "$H" && records_home_root sub 2>/dev/null ) || true
    assert_eq "with CDPATH set: records_home_root of a relative folder is still its root's" "$t/sp" "$out"
    # Sourced by a relative path with CDPATH exported, naming a decoy that
    # also holds .agent/scripts: the helper still finds its own folder.
    mkdir -p "$t/decoy/.agent/scripts"
    out=$( cd "$ws" && export CDPATH="$t/decoy"; source .agent/scripts/_resolve_work_plans_dir.sh \
        && records_owner "$t/sp" 2>&1 ) || true
    assert_eq "sourced by a relative path with CDPATH set: the registry is still found" \
        "$(printf 'project\tsp\tsingle_project\t%s' "$t/sp")" "$out"

    # A root registered at a linked worktree with home_repo unset is refused,
    # as a home_repo naming a linked worktree is: the home is a main checkout.
    git -C "$t/other" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m init
    git -C "$t/other" worktree add -q -b wt-sp "$t/spwt"
    git -C "$t/other" worktree add -q -b wt-rc "$t/rcwt"
    {
        printf 'spwt single_project %s\n' "$t/spwt"
        printf 'rcwt ros2_colcon %s\n' "$t/rcwt"
    } >> "$reg"
    rc=0; out=$( source "$H" && records_home_root "$t/spwt" 2>&1 ) || rc=$?
    assert_eq "a single_project root at a linked worktree: refused (rc)" "1" "$rc"
    assert_contains "the refusal says it is a linked worktree" "a linked worktree" "$out"
    assert_contains "the refusal says to register the main checkout" "register the project at its main checkout" "$out"
    rc=0; out=$( source "$H" && records_home_root "$t/rcwt" 2>&1 ) || rc=$?
    assert_eq "a ros2_colcon root at a linked worktree, home_repo unset: refused (rc)" "1" "$rc"
    assert_contains "the refusal names home_repo" "'rcwt' sets no home_repo, and its root $t/rcwt is a linked worktree" "$out"
    assert_contains "the refusal says how to set it" "project_setting.sh set rcwt home_repo=<repo>" "$out"
    out=$( source "$H" && records_home_root "$t/sp/sub" )
    assert_eq "a main checkout root is still its own home" "$t/sp" "$out"

    # A git without --path-format (older than 2.31) still tells a linked
    # worktree; a git that cannot answer at all is a refusal, never "not
    # linked". Two wrappers on PATH stand in for those gits.
    local realgit
    realgit=$(command -v git)
    mkdir -p "$t/oldgit" "$t/failgit"
    printf '#!/bin/bash\nfor a; do [ "$a" = --path-format=absolute ] && { echo "fatal: unknown option" >&2; exit 128; }; done\nexec %q "$@"\n' \
        "$realgit" > "$t/oldgit/git"
    printf '#!/bin/bash\nfor a; do [ "$a" = --git-common-dir ] && { echo "fatal: failed" >&2; exit 128; }; done\nexec %q "$@"\n' \
        "$realgit" > "$t/failgit/git"
    chmod +x "$t/oldgit/git" "$t/failgit/git"
    rc=0; out=$( export PATH="$t/oldgit:$PATH"; source "$H" && records_home_root "$t/rcwt" 2>&1 ) || rc=$?
    assert_eq "git without --path-format: a linked-worktree root is still refused (rc)" "1" "$rc"
    assert_contains "that refusal says it is a linked worktree" "its root $t/rcwt is a linked worktree" "$out"
    rc=0; out=$( export PATH="$t/oldgit:$PATH"; source "$H" && records_home_root "$t/spwt" 2>&1 ) || rc=$?
    assert_eq "git without --path-format: a single_project linked worktree is still refused (rc)" "1" "$rc"
    out=$( export PATH="$t/oldgit:$PATH"; source "$H" && records_home_root "$t/sp/sub" )
    assert_eq "git without --path-format: a main checkout root is still its own home" "$t/sp" "$out"
    rc=0; out=$( export PATH="$t/failgit:$PATH"; source "$H" && records_home_root "$t/sp/sub" 2>&1 ) || rc=$?
    assert_eq "git failing on --git-common-dir: the root is refused, not taken (rc)" "1" "$rc"
    assert_contains "that refusal says git could not tell" "git could not tell whether the root $t/sp of 'sp' is a linked worktree" "$out"
    # records_owner: a git failing on --git-common-dir gives no common dir,
    # never `cd ""`, which stays put. From the helper's own folder both
    # sides would then be that folder and match, so the workspace check
    # would pass on no answer; it must fall through to none with the top.
    # A bash that refuses `cd ""` (5.3 says "null directory") passes this
    # without the guard too; the guard is for one that accepts it.
    rc=0; out=$( export PATH="$t/failgit:$PATH"; source "$H" && records_owner "$ws/.agent/scripts" 2>&1 ) || rc=$?
    assert_eq "git failing on --git-common-dir: records_owner exit 0" "0" "$rc"
    assert_eq "git failing on --git-common-dir: none with the top, not the workspace" "$(printf 'none\t%s' "$ws")" "$out"
    rc=0; out=$( export PATH="$t/failgit:$PATH"; source "$H" && records_home_root "$ws/.agent/scripts" 2>&1 ) || rc=$?
    assert_eq "git failing on --git-common-dir: records_home_root exit 0" "0" "$rc"
    assert_eq "git failing on --git-common-dir: the home is that top" "$ws" "$out"

    # A single_project root that is not a repository's top (a plain folder,
    # or a subfolder of a repository) is told what it can do: never to set
    # home_repo, which set refuses for single_project.
    mkdir -p "$t/spplain" "$t/other/spsub" "$t/rcsub"
    git init -q -b main "$t/rcsub"
    mkdir -p "$t/rcsub/in"
    {
        printf 'spplain single_project %s\n' "$t/spplain"
        printf 'spsub single_project %s\n' "$t/other/spsub"
        printf 'rcin ros2_colcon %s\n' "$t/rcsub/in"
    } >> "$reg"
    rc=0; out=$( source "$H" && records_home_root "$t/spplain" 2>&1 ) || rc=$?
    assert_eq "a single_project root at a plain folder: refused (rc)" "1" "$rc"
    assert_contains "the refusal says it is not a repository's top" \
        "'spplain' is registered at $t/spplain, which is not the top of a git repository" "$out"
    assert_contains "the refusal says to register the repository's top" "register the project at the top of its git repository" "$out"
    assert_not_contains "no home_repo hint for single_project" "home_repo=<repo>" "$out"
    rc=0; out=$( source "$H" && records_home_root "$t/other/spsub" 2>&1 ) || rc=$?
    assert_eq "a single_project root at a repository's subfolder: refused (rc)" "1" "$rc"
    assert_contains "the refusal names the root" "'spsub' is registered at $t/other/spsub, which is not the top of a git repository" "$out"
    assert_not_contains "no home_repo hint there either" "home_repo=<repo>" "$out"
    rc=0; out=$( source "$H" && records_home_root "$t/rcsub/in" 2>&1 ) || rc=$?
    assert_eq "a ros2_colcon root at a repository's subfolder, unset: refused (rc)" "1" "$rc"
    assert_contains "that refusal says it is not a repository's top" "its root $t/rcsub/in is not the top of a git repository" "$out"
    assert_contains "and how to set home_repo" "project_setting.sh set rcin home_repo=<repo>" "$out"

    # A root that cannot be resolved by the time the path is compared with
    # it is refused: an empty root would make the containment pattern "/*",
    # which a checkout outside the root matches. A stub adapter removes the
    # root as it runs and lists a repository outside it.
    mkdir -p "$t/gone" "$ws/.agent/projects.d"
    git init -q -b main "$t/ext"
    printf 'gone ros2_colcon %s\n' "$t/gone" >> "$reg"
    printf 'home_repo=ext\n' > "$ws/.agent/projects.d/gone"
    printf '#!/bin/bash\nrmdir %q\necho "ext:%s"\n' "$t/gone" "$t/ext" > "$ws/.agent/scripts/adapter"
    chmod +x "$ws/.agent/scripts/adapter"
    rc=0; out=$( cd "$t" && source "$H" && records_home_root "$t/gone" 2>&1 ) || rc=$?
    assert_eq "a root gone before the comparison: refused (rc)" "1" "$rc"
    assert_contains "the refusal says the root cannot be resolved" "the root $t/gone cannot be resolved" "$out"
    assert_not_contains "the outside checkout is not the answer" "$(printf '\n%s' "$t/ext")" "$(printf '\n%s' "$out")"
    rm -f "$ws/.agent/scripts/adapter" "$ws/.agent/projects.d/gone"

    # home_repo set: a git that cannot tell whether the named checkout is a
    # linked worktree is a refusal, never "not linked". A stub adapter
    # lists the one repository.
    mkdir -p "$t/hrroot"
    git init -q -b main "$t/hrroot/hrrepo"
    printf 'hr ros2_colcon %s\n' "$t/hrroot" >> "$reg"
    printf 'home_repo=hrrepo\n' > "$ws/.agent/projects.d/hr"
    printf '#!/bin/bash\necho "hrrepo:%s"\n' "$t/hrroot/hrrepo" > "$ws/.agent/scripts/adapter"
    chmod +x "$ws/.agent/scripts/adapter"
    out=$( source "$H" && records_home_root "$t/hrroot" )
    assert_eq "home_repo set: the named checkout is the home" "$t/hrroot/hrrepo" "$out"
    rc=0; out=$( export PATH="$t/failgit:$PATH"; source "$H" && records_home_root "$t/hrroot" 2>&1 ) || rc=$?
    assert_eq "home_repo set, git failing on --git-common-dir: refused (rc)" "1" "$rc"
    assert_contains "that refusal says git could not tell" \
        "home_repo=hrrepo resolves to $t/hrroot/hrrepo, but git could not tell whether it is a linked worktree" "$out"
    # A malformed adapter line of that name, with no path, is refused,
    # never checked as the current directory (run from inside a repository
    # top, which an empty path would have passed as).
    for bad in 'hrrepo:' 'hrrepo'; do
        printf '#!/bin/bash\necho %q\n' "$bad" > "$ws/.agent/scripts/adapter"
        rc=0; out=$( cd "$t/hrroot/hrrepo" && source "$H" && records_home_root "$t/hrroot" 2>&1 ) || rc=$?
        assert_eq "adapter line '$bad' (no path): refused (rc)" "1" "$rc"
        assert_contains "adapter line '$bad': the refusal says it gives no path" \
            "printed the line '$bad', which gives no path for it" "$out"
    done
    rm -f "$ws/.agent/scripts/adapter" "$ws/.agent/projects.d/hr"

    # From a parent root's own folder, home_repo set on its instance: the
    # adapter runs for the instance with --from the instance's root, not
    # the parent's folder; from inside the instance, --from is that folder.
    # The stub adapter records its arguments.
    git init -q -b main "$t/fam/a/famrepo"
    printf 'home_repo=famrepo\n' > "$ws/.agent/projects.d/fam-a"
    printf '#!/bin/bash\nprintf "%%s\\n" "$*" > %q\necho "famrepo:%s"\n' \
        "$t/adapter-args" "$t/fam/a/famrepo" > "$ws/.agent/scripts/adapter"
    chmod +x "$ws/.agent/scripts/adapter"
    out=$( source "$H" && records_home_root "$t/fam" )
    assert_eq "from the parent root: the instance's home_repo is the home" "$t/fam/a/famrepo" "$out"
    assert_eq "from the parent root: --from is the instance's root" \
        "--project fam-a --from $t/fam/a repos" "$(cat "$t/adapter-args")"
    out=$( source "$H" && records_home_root "$t/fam/a/deep" )
    assert_eq "from inside the instance: the same home" "$t/fam/a/famrepo" "$out"
    assert_eq "from inside the instance: --from is the calling folder" \
        "--project fam-a --from $t/fam/a/deep repos" "$(cat "$t/adapter-args")"
    # From the parent's worktrees= folder outside its path (under the
    # workspace, which the real adapter's guard accepts): it belongs to the
    # parent root, so --from is the instance's root, as from the parent's
    # own folder, and the answer is the same.
    cp "$reg" "$reg.bak"
    mkdir -p "$ws/famwt/w1"
    sed -i "s|^fam project $t/fam\$|fam project $t/fam worktrees=$ws/famwt|" "$reg"
    grep -qx "fam project $t/fam worktrees=$ws/famwt" "$reg" || { echo "  FAIL: setup: the fam line did not take worktrees="; FAIL=$((FAIL + 1)); }
    out=$( source "$H" && records_owner "$ws/famwt/w1" )
    assert_eq "the parent's worktrees= folder is the parent's" \
        "$(printf 'project\tfam\tproject\t%s' "$t/fam")" "$out"
    out=$( source "$H" && records_home_root "$ws/famwt/w1" )
    assert_eq "from the parent's worktrees= folder: the instance's home_repo is the home" "$t/fam/a/famrepo" "$out"
    assert_eq "from the parent's worktrees= folder: --from is the instance's root" \
        "--project fam-a --from $t/fam/a repos" "$(cat "$t/adapter-args")"
    mv "$reg.bak" "$reg"
    rm -rf "$ws/famwt"
    rm -f "$ws/.agent/scripts/adapter" "$ws/.agent/projects.d/fam-a" "$t/adapter-args"

    # A malformed registry is 2, never a guess.
    cp "$reg" "$reg.bak"
    printf 'bad line with too many = tokens x\n' >> "$reg"
    rc=0; out=$( source "$H" && records_owner "$t/sp" 2>&1 ) || rc=$?
    assert_eq "a malformed registry returns 2" "2" "$rc"
    rc=0; out=$( source "$H" && records_home_root "$t/sp" 2>&1 ) || rc=$?
    assert_eq "records_home_root passes the 2 on" "2" "$rc"
    mv "$reg.bak" "$reg"
}

# ---- Test: direct execution errors out ----
test_direct_execution_refused() {
    echo "TEST: running the helper directly errors out"

    local rc=0
    local stderr
    stderr=$(bash "${HELPER}" 2>&1) || rc=$?
    assert_eq "exits 1" "1" "$rc"
    assert_contains "error mentions 'must be sourced'" "must be sourced" "$stderr"
}

# ---- Test: a copy's origin binding (issue 520, round 2) ----
# The binding hashes origin's URL with a token dropped and a relative path
# made absolute against the checkout, with SHA-256 whatever the
# repository's object format.
binding_of() {  # <dir>: _wpd_origin_binding there, in this subshell
    # shellcheck source=../_resolve_work_plans_dir.sh
    source "${HELPER}" && _wpd_origin_binding "$1"
}

test_origin_binding() {
    echo "TEST: _wpd_origin_binding normalizes origin's URL and hashes it with SHA-256"
    local a b c d e bind_a bind_b bind_sub bind_tok bind_plain bind_s1 bind_s256 key
    a=$(make_temp_repo "bind-a/clone" "main")
    b=$(make_temp_repo "bind-b/clone" "main")
    mkdir -p "$a/sub"
    git -C "$a" remote add origin ../x.git
    git -C "$b" remote add origin ../x.git
    bind_a=$(binding_of "$a")
    bind_b=$(binding_of "$b")
    bind_sub=$(binding_of "$a/sub")
    key="$(cd "$a" && pwd -P)/../x.git"
    assert_eq "a relative origin hashes the path made absolute against the checkout" \
        "origin-$(printf '%s' "$key" | sha256sum | cut -d' ' -f1)" "$bind_a"
    assert_eq "the same relative origin from a subfolder of the checkout: the same binding" "$bind_a" "$bind_sub"
    if [[ "$bind_a" != "$bind_b" ]]; then
        echo "  PASS: the same relative origin in clones at different places: different bindings"; PASS=$((PASS + 1))
    else
        echo "  FAIL: the same relative origin in clones at different places: different bindings ($bind_a)"; FAIL=$((FAIL + 1))
    fi
    c=$(make_temp_repo "bind-c" "main")
    git -C "$c" remote add origin "https://user:s3cr3t@git.example.org/acme/x.git"
    bind_tok=$(binding_of "$c")
    git -C "$c" remote set-url origin "https://git.example.org/acme/x.git"
    bind_plain=$(binding_of "$c")
    assert_eq "an https origin with a token: the same binding as without it" "$bind_plain" "$bind_tok"
    git -C "$c" remote set-url origin "git@git.example.org:acme/x.git"
    assert_eq "an scp-form origin is hashed as written" \
        "origin-$(printf '%s' "git@git.example.org:acme/x.git" | sha256sum | cut -d' ' -f1)" \
        "$(binding_of "$c")"
    d=$(make_temp_repo "bind-s1" "main")
    git -C "$d" remote add origin "/srv/git/x.git"
    bind_s1=$(binding_of "$d")
    e="${TMP_ROOT}/bind-s256"
    if git init -q --object-format=sha256 -b main "$e" 2>/dev/null; then
        git -C "$e" remote add origin "/srv/git/x.git"
        bind_s256=$(binding_of "$e")
        assert_eq "a SHA-256 repository gives the same binding as a SHA-1 one" "$bind_s1" "$bind_s256"
    fi
    git -C "$a" remote remove origin
    assert_eq "no origin: none" "none" "$(binding_of "$a")"
}

# ---- Test: the folder fallback refuses a backport folder (issue 520, sweep row 17) ----
# A checkout in a folder named issue-<slug>-<N>-backport-<base> on a branch
# that names no issue (or a detached HEAD) is not taken for issue N's
# ordinary checkout by its folder name; and the rule-3 hint names the
# --backport form.
test_backport_folder_fallback() {
    echo "TEST: the folder fallback refuses an issue-*-<N>-backport-* folder; the hint names --backport"
    local repo out rc
    repo=$(make_temp_repo "issue-workspace-61-backport-jazzy" "some-branch")
    rc=0
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 61 2>&1
    ) || rc=$?
    assert_eq "a backport folder on a non-issue branch: refused" "1" "$rc"
    assert_contains "the refusal names the backport form" "add --backport <base>" "$out"
    # A folder whose last number is the issue and whose name only ends like
    # a backport base (issue-12-backport-v1-12 for issue 12) is refused too.
    repo=$(make_temp_repo "issue-workspace-12-backport-v1-12" "other-branch")
    rc=0
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 12 2>&1
    ) || rc=$?
    assert_eq "issue-workspace-12-backport-v1-12 is not issue 12's ordinary folder" "1" "$rc"
    # The ordinary folder still resolves.
    repo=$(make_temp_repo "issue-workspace-62" "some-branch")
    out=$(
        cd "$repo"
        unset WORK_PLANS_DIR_OVERRIDE WORKTREE_ISSUE
        # shellcheck source=../_resolve_work_plans_dir.sh
        source "${HELPER}"
        resolve_work_plans_dir 62
    )
    assert_eq "an ordinary issue folder still resolves" "${repo}/.agent/work-plans/issue-62" "$out"
}

# ---- Run all tests ----
echo "=== _resolve_work_plans_dir.sh tests ==="
echo ""

test_rule3_output_is_clean
test_no_args_under_set_u
test_rule1_override
test_rule2_worktree_match
test_rule3_mismatch_message
test_rule2b_dir_name_match
test_rule2b_branch_name_match
test_rule2b_refuses_outside_worktree
test_rule2b_number_boundary
test_mismatched_env_still_refuses_in_matching_dir
test_records_lookup
test_records_backport_dir
test_backport_folder_fallback
test_records_owner
test_origin_binding
test_direct_execution_refused

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[[ $FAIL -eq 0 ]]
