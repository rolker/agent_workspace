#!/usr/bin/env bash
# .agent/scripts/tests/test_script_tests_hook_scope.sh
# Issue #354: the `validate-script-tests` pre-commit hook now runs only on
# commits matching a `files:`/`exclude:` regex, instead of `always_run: true`
# on every commit. This suite guards the regex against drift going forward:
# it does not re-confirm today's known-good path prefixes (that only proves
# today's suites read what today's suites read) — it detects, by shape,
# suites that derive a *real* repository root via a known idiom (as opposed
# to a `mktemp -d` sandbox root), and requires each one to declare in an
# allowlist here the out-of-tree path prefixes it actually reads from that
# root. Every declared
# prefix is then checked against the hook's real regex in
# .pre-commit-config.yaml. A suite that starts deriving a root without a
# matching allowlist entry fails this suite loudly, by name, rather than
# silently reading outside the hook's scope.
#
# Root-derivation idioms detected (confirmed against every suite in this
# directory, plan round 2 review; extended round 3 with the shell/Python
# forms a scratch suite could still hide behind):
#   - triple `../../..` (or more) in a path expression
#   - two-level `../../` with the slash repeated (e.g.
#     `$SCRIPT_DIR/../../project_types`) -- a same-depth `../..` *without*
#     the repeated slash (e.g. `$dir/../..`) does not match; that gap falls
#     under the heuristic-miss disclaimer below
#   - the nested `dirname "$(dirname "$(dirname ...` form
#   - `git ... rev-parse --show-toplevel` or `--show-cdup`
#   - Python `Path(__file__)....parent.parent` / `.parents[N]`
#   - Python nested `os.path.dirname(os.path.dirname(...))` chains
#   - shell suffix-stripping parameter expansion, shortest or longest
#     match, e.g. `${SCRIPT_DIR%/.agent/scripts/tests}`, `${common%/.git}`
#     or `${SCRIPT_DIR%%/.agent/*}`
#   - `$RS_REAL_ROOT` / `$RS_REAL_SCRIPTS`, the real root and scripts folder
#     the shared records sandbox helper (_records_sandbox.sh, issue 393)
#     derives for the suites that source it
#
# The scan reads every test_*.sh and test_*.py suite and every sourced
# helper (_*.sh) in this directory: a helper that derives the real root
# (_records_sandbox.sh) needs its own ROOT_READERS entry, checked through
# the suites that source it.
#
# This is a heuristic match on known idioms, not a semantic read-detector:
# it cannot see a root reached through a variable indirection, a pathspec,
# or a call into another script, and it only knows the forms listed above.
# A suite using an idiom not on this list will not be flagged. Widen the
# list (and re-run this suite) when a new one turns up, rather than
# treating today's list as closed.
#
# Three special allowlist value forms:
#   - "" (empty) — the suite derives a root but only ever reads from a
#     synthetic sandbox through it (e.g. its own `mktemp -d` tree), or reads
#     a real but git-ignored path that a commit can never change (e.g.
#     `.venv/`); either way nothing tracked is read, so there is nothing to
#     check against the regex. Presence in the array is tested with
#     `${ROOT_READERS[$s]+x}`, not `-n`, so an empty value still counts as
#     "declared".
#   - a token prefixed `git-history:` — the suite reads that path via
#     `git show <fixed-ref>:<path>` (or similar) against history, not the
#     working tree, so a branch commit cannot change what it sees. Exempt
#     from the regex check for the same reason `test_checkpoint_269.sh`'s
#     own gate is exempt from re-running on a work-plans-only commit. This
#     is a strong claim, so it is checked, not taken on faith: restricted to
#     an explicit allowlist of suites (below) and required to actually
#     appear as a `git ... show <ref>:<path>` read in that suite's own
#     source -- a suite cannot claim `git-history:` for a path it reads
#     straight off the working tree.
#   - a token prefixed `manifest:` — the suite's real reads are driven by a
#     manifest file rather than a fixed set of paths (see
#     test_user_tier_guard.sh below); coverage for those reads is asserted
#     separately, by parsing the manifest itself, not by a static prefix.
#     Also restricted to an explicit allowlist, and the value must name the
#     real manifest file the suite actually parses -- otherwise a suite
#     could claim `manifest:` to dodge coverage for reads that are not
#     manifest-driven at all.
#
# Issue #410 adds, at the end: the hook entry pin (`--files`,
# pass_filenames, require_serial), drift checks on the suite map that
# suites_for_files.sh derives (every suite maps to something; each
# ROOT_READERS prefix agrees with the derived map; every `# covers:` /
# `# scans:` path is tracked), and real-tree checks of the mapper itself
# (a hub guard on register_project.sh, the all-files list runs everything,
# every .agent/scripts/_*.sh helper runs everything, a script no code names
# runs everything, and a Markdown document no code names (issue #419) runs
# only the required, '# covers: ALL', scanning and unreferenced suites).
# Issue 775 adds the mapper's --no-full checks: a helper, an unmapped
# script and a deleted in-scope path each select the suites that reach
# them (derived from --dump), and without --no-full each still selects ALL.
#
# Hermetic: reads only the real .pre-commit-config.yaml, the real
# .agent/scripts/tests/ directory, .agent/user_tier_scripts.txt and the
# repository's tracked files (`git ls-files`, `git grep`, and
# suites_for_files.sh, which only reads); writes nothing.
# Run: bash .agent/scripts/tests/test_script_tests_hook_scope.sh
#
# Selection declaration for run_script_tests.sh --files (issue #410): every
# check here scans the whole suites directory, so any change under it must
# select this suite.
# scans: .agent/scripts/tests/

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
PASS=0
FAIL=0
pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

CONFIG="$REAL_ROOT/.pre-commit-config.yaml"
MANIFEST="$REAL_ROOT/.agent/user_tier_scripts.txt"

if [[ ! -f "$CONFIG" ]]; then
    fail "$CONFIG not found"
    echo ""
    echo "test_script_tests_hook_scope: ${PASS} passed, ${FAIL} failed"
    exit 1
fi

# --- Parse the validate-script-tests hook block out of the real config ---
BLOCK="$(awk '
    /- id: validate-script-tests/ { flag=1 }
    flag && /- id:/ && !/validate-script-tests/ { exit }
    flag { print }
' "$CONFIG")"

if [[ -z "$BLOCK" ]]; then
    fail "validate-script-tests hook block not found in .pre-commit-config.yaml"
    echo ""
    echo "test_script_tests_hook_scope: ${PASS} passed, ${FAIL} failed"
    exit 1
fi

FILES_REGEX="$(echo "$BLOCK" | grep -m1 -E '^\s*files:' | sed -E 's/^\s*files:\s*//')"
EXCLUDE_REGEX="$(echo "$BLOCK" | grep -m1 -E '^\s*exclude:' | sed -E 's/^\s*exclude:\s*//')"

if [[ -z "$FILES_REGEX" ]]; then
    fail "hook has no files: regex (always_run drift, or regex removed) -- expected a files: line"
else
    pass "parsed files: regex from .pre-commit-config.yaml: $FILES_REGEX"
fi
if echo "$BLOCK" | grep -qE '^\s*always_run:\s*true'; then
    fail "hook still has always_run: true -- mutually exclusive with files:, and defeats the scoping"
else
    pass "always_run: true is gone from the hook"
fi

path_matches_files() { [[ "$1" =~ $FILES_REGEX ]]; }
path_matches_exclude() { [[ -n "$EXCLUDE_REGEX" && "$1" =~ $EXCLUDE_REGEX ]]; }

assert_covered() {  # <label> <path>
    local label="$1" path="$2"
    if path_matches_exclude "$path"; then
        fail "$label: '$path' is excluded by the hook's exclude: regex"
    elif path_matches_files "$path"; then
        pass "$label: '$path' is covered by the hook's files: regex"
    else
        fail "$label: '$path' is NOT covered by the hook's files: regex"
    fi
}

# assert_not_covered <label> <path>
# The mirror of assert_covered: <path> must NOT run the hook, either
# because exclude: carves it out or because files: never matched it. Guards
# the skip side directly, so removing the work-plans exclude:, or widening
# files: onto plain docs, fails this suite instead of only being caught
# (or not) by whoever notices the hook running on every commit.
assert_not_covered() {  # <label> <path>
    local label="$1" path="$2"
    if path_matches_exclude "$path"; then
        pass "$label: '$path' is excluded by the hook's exclude: regex, as required"
    elif ! path_matches_files "$path"; then
        pass "$label: '$path' is not matched by the hook's files: regex, as required"
    else
        fail "$label: '$path' WOULD run the hook -- files:/exclude: no longer skips it"
    fi
}

# --- Detect every suite that derives a real repository root ---
IDIOM_REGEX='(\.\./){2,}|dirname "\$\(dirname "\$\(dirname|rev-parse --show-(toplevel|cdup)|\.parent\.parent|parents\[|\$\{[A-Za-z_]+%{1,2}/[^}]*\}|os\.path\.dirname\(os\.path\.dirname|RS_REAL_(ROOT|SCRIPTS)'

mapfile -t ROOT_DERIVING < <(
    cd "$SCRIPT_DIR" && grep -lE "$IDIOM_REGEX" test_*.sh test_*.py _*.sh 2>/dev/null \
        | grep -v '^test_script_tests_hook_scope\.sh$' \
        | sort
)

if [[ ${#ROOT_DERIVING[@]} -eq 0 ]]; then
    fail "root-derivation scan found no suites at all -- scan is almost certainly broken (expected 15+)"
fi

# --- Allowlist: suite -> space-separated out-of-tree read prefixes ---
#
# Issue #410: these prefixes say where a suite reads or copies from the
# real root. They do NOT select suites for run_script_tests.sh --files
# (`.agent/scripts` alone would pull in ten suites); they feed drift check
# (b) at the end of this file only, which requires each suite's derived map
# to include a tracked file under each of its prefixes. A suite that
# *scans* a whole prefix (a `git grep`, a directory walk) is a different
# kind: copying a file in is visible in the text of what runs, scanning is
# not. Such a suite carries a `# scans: <prefix>` line in its own header
# (test_skill_paths.sh, test_plugin_manifest.sh, this suite), which does
# select it. Check (b) does not cover scanning suites; their `# scans:`
# lines do.
declare -A ROOT_READERS=(
    [test_adapter.sh]=".agent/scripts .agent/project_types"
    # Copies the real scripts and both project types into its sandbox
    # workspace, and runs the committed fixture check under
    # .agent/scripts/tests/fixtures/ (issue #644).
    [test_background_checks.sh]=".agent/scripts .agent/project_types"
    # Copies the real scripts into its sandbox workspace and runs the copy
    # of background_checks_timer.sh; reads the real background_checks.sh's
    # GRACE and STOP_SNAPSHOT_CAP (issue #644 part (d)).
    [test_background_checks_timer.sh]=".agent/scripts"
    # Copies the real scripts, both project types and the real background
    # checks (the done_not_closed shim and its library) into its sandbox
    # workspace, and runs the committed fake chat server under
    # .agent/scripts/tests/fixtures/ (issue #644 part (b)).
    [test_done_not_closed.sh]=".agent/scripts .agent/project_types .agent/background_checks"
    # Imports the real done_not_closed library and runs the real
    # _roadmap_issue_rows.sh and sitrep_carried.sh (issue #644 part (b)).
    [test_done_not_closed.py]=".agent/scripts .agent/background_checks"
    # Runs the real test_suite check in place (issue #693).
    [test_test_suite_check.sh]=".agent/background_checks"
    # The real gate itself (GATED_FILES) diffs merge-base..HEAD over these
    # paths -- that's a HEAD-side read, not history the branch can't touch,
    # so only progress.md (read via `git show <base>:...`) is git-history:
    # exempt. Every other GATED_FILES entry is already under .agent/ or
    # .claude/ (covered); .github/PULL_REQUEST_TEMPLATE.md is the one path
    # outside those prefixes, so it is declared here as a real prefix.
    [test_checkpoint_269.sh]="git-history:.agent/work-plans .github/PULL_REQUEST_TEMPLATE.md"
    # Runs the real identity scripts, the shared helper and the
    # commit-identity hook in place against temp repos (issue #455).
    [test_commit_identity.sh]=".agent/scripts .agent/hooks"
    # Copies the ci_wait reader, ci_wait.sh and the registry helper and the
    # single_project type into its sandbox workspace, and reads the real
    # tracked .agent/workspace_settings in place: the workspace's own
    # ci_wait value is under test (issue 550).
    [test_ci_wait_setting.sh]=".agent/scripts .agent/project_types .agent/workspace_settings"
    # Real read is `git -C "$SCRIPT_DIR" rev-parse --git-common-dir` then
    # `${...%/.git}/.venv/bin/python3` -- a real repo root, but .venv/ is
    # git-ignored (never part of a commit diff), so there is nothing a
    # files:/exclude: regex could cover.
    [test_cross_model_review.sh]=""
    # Issue 775's drift check reads the hook's entry and three skills.
    [test_dispatch_phase.sh]=".agent/project_types .agent/scripts .pre-commit-config.yaml .claude/skills/address-findings/SKILL.md .claude/skills/run-issue/SKILL.md .claude/skills/run-issue-light/SKILL.md"
    # Exports the committed tree (`git archive HEAD`) into a scratch copy and
    # runs make validate/setup/dashboard/sync and the registration and PR
    # scripts there (issue #295): the Makefile and these two prefixes.
    [test_fresh_clone_no_project.sh]="Makefile .agent/scripts .agent/project_types"
    # Reads the real .pre-commit-config.yaml (`$SCRIPT_DIR/../../../`) to pin
    # the script-header-check stanza as always_run, and its case (h) runs
    # --check on this checkout: the scripts' headers and the staged
    # .agent/knowledge/script_reference.md (issue 711).
    [test_generate_script_reference.sh]=".pre-commit-config.yaml .agent/scripts .agent/knowledge"
    # Runs the real wrapper against the real worktree (its remote and repo
    # root); copies the wrapper and the registry helper into a sandbox.
    [test_gh_create_issue.sh]=".agent/scripts"
    # Runs the real issue_repo.sh, plan-task SKILL.md's steps 6 to 8 and
    # review-plan SKILL.md's file path block, read from the real files,
    # against its sandbox checkouts (issue 581).
    [test_issue_repo.sh]=".agent/scripts .claude/skills"
    [test_merge_pr_gate.sh]=".agent/scripts"
    [test_merge_pr_root_resolution.sh]=""
    [test_merge_pr_skill.sh]=".agent/scripts"
    [test_merge_pr.sh]=".agent/scripts"
    # Also installs the real .pre-commit-config.yaml into a sandbox repository
    # and reads its stages (issue 729).
    [test_precommit_hook_path.sh]="Makefile .agent/scripts .pre-commit-config.yaml"
    # Copy the real scripts (and the single_project type) into their sandbox
    # workspaces (issue 729).
    [test_private_folder.sh]=".agent/scripts .agent/project_types"
    [test_check_private_sources.sh]=".agent/scripts"
    # Copies the real scripts and the single_project type into its sandbox
    # workspace, and pins text in the real inspiration-tracker SKILL.md and
    # .agent/knowledge/private_research.md (issue 730). It also pins one
    # sentence of docs/design.md, which is not listed: the hook's files:
    # regex does not cover docs/, so an edit to it alone reaches this suite
    # through CI only.
    [test_inspiration_sources.sh]=".agent/scripts .agent/project_types .claude/skills .agent/knowledge"
    # Reads the real plugin manifests and every skill's frontmatter
    # (`claude plugin validate` runs on the checkout root too).
    [test_plugin_manifest.sh]=".claude-plugin .claude/skills"
    # Copies the real scripts, the ros2_colcon and single_project types and
    # the run-issue SKILL.md (whose `where` blocks it runs) into its sandbox
    # workspace; its rev-parse --show-toplevel calls are on sandbox checkouts.
    [test_package_issue_loop.sh]=".agent/scripts .agent/project_types .claude/skills"
    [test_progress_read.py]=".agent/scripts"
    # The shared records sandbox (issue 393): rs_make copies the real
    # scripts and project types into each sandbox workspace. Not a suite:
    # check (b) reads it through the suites that source it.
    [_records_sandbox.sh]=".agent/scripts .agent/project_types"
    # Reads the real scripts' text to find the records lookup's callers, and
    # scans every suite here; runs only its sandbox copies (issue 393).
    [test_records_sandbox.sh]=".agent/scripts"
    # Copies the real scripts into its sandbox workspace, from the real root
    # _records_sandbox.sh derives (issue 393).
    [test_records_write_gate.sh]=".agent/scripts"
    # Its sandbox workspace comes from rs_make, which copies the real scripts
    # and project types from the root _records_sandbox.sh derives (issue 520).
    [test_records_ref_fallback.sh]=".agent/scripts .agent/project_types"
    # Its sandbox workspace comes from rs_make (the real scripts and project
    # types), and it reads the real run-issue skill text (issue 520).
    [test_backport.sh]=".agent/scripts .agent/project_types .claude/skills"
    # Imports and runs the real review_viewer.py (issue #545).
    [test_review_viewer.py]=".agent/scripts"
    # Copies the real scripts, project types, user-tier list, .claude and
    # .claude-plugin into its sandbox workspace.
    [test_project_integration_audit.sh]=".agent/scripts .agent/project_types .agent/user_tier_scripts.txt .claude .claude-plugin"
    # Copies the real scripts and the project types into its sandbox
    # workspace (issue #551).
    [test_project_documents.sh]=".agent/scripts .agent/project_types"
    # Copies the real scripts and the two adapters into its sandbox workspace.
    [test_project_file.sh]=".agent/scripts .agent/project_types"
    [test_project_registry.sh]=".agent/scripts .agent/project_types"
    # Copies the real scripts, project types, user-tier list, .claude and
    # .claude-plugin into its sandbox workspace.
    [test_register_project.sh]=".agent/scripts .agent/project_types .agent/user_tier_scripts.txt .claude .claude-plugin"
    # The same copies, and it reads the real user-tier list to check that
    # register_session_root.sh is not promoted (#466).
    [test_register_session_root.sh]=".agent/scripts .agent/project_types .agent/user_tier_scripts.txt .claude .claude-plugin"
    # Copies the real Makefile into its sandbox, where it writes its own pin
    # file; reads the tracked pin and the ros2_colcon adapter's version
    # floor to check the one against the other (issue 675).
    [test_repos_manifest_install.sh]="Makefile .agent/repos-manifest.version .agent/project_types"
    [test_resolve_work_plans_dir.sh]=""
    # Text pin on the real review-code SKILL.md (issue 452: the round-3 and
    # cold-read handoff words, the cold-read metadata query); everything
    # else it reads is its own mktemp sandbox.
    [test_review_code_convergence.sh]=".claude/skills"
    [test_ros2_colcon.sh]=".agent/scripts .agent/project_types"
    # Copies the dispatcher, the registry library and the ros2_colcon type
    # into its sandbox, and runs the type's helper and pytest plugin in place.
    [test_ros2_colcon_test_limits.sh]=".agent/scripts .agent/project_types"
    # Whole-tree `cp -r $WS_ROOT/.agent` into its sandbox workspace.
    [test_session_root.sh]=".agent/"
    [test_session_start_layer.sh]=".claude/hooks AGENTS.md .agent/scripts .agent/project_types"
    # Runs the sit-rep skill's own shell steps, read from its SKILL.md.
    # The `../../` the scan matched (`ln -s ../../docs/roadmap.md ...`) is
    # a symlink target inside the suite's own mktemp sandbox repository,
    # committed there to test that a symlink is not read as the roadmap
    # (issue 632); nothing tracked is read through it.
    [test_sitrep_carried.sh]=""
    # Copies the real scripts and project types into its sandbox workspace
    # and runs the sit-rep skill's step 5 and step 6 blocks that call
    # sitrep_background.sh, read from its SKILL.md (issue #644 part (c)).
    [test_sitrep_background.sh]=".agent/scripts .agent/project_types .claude/skills"
    [test_sitrep_checks.sh]=".claude/skills"
    # SKILL.md scan, plus the #389 git grep for live pointers to the old
    # what-next skill over these hook-covered prefixes (docs/ and README.md
    # are deliberately not read: the hook's files: regex does not cover them).
    [test_skill_paths.sh]=".agent/ .claude/ AGENTS.md Makefile"
    # Reads the budget file and the SKILL.md and references/ of each skill it
    # lists, and runs the real suites_for_files.sh to check its own
    # selection (issue 258).
    [test_skill_size.sh]=".claude/skills .agent/scripts/tests"
    # Whole-tree `cp -r $WS_ROOT/.agent` into its sandbox workspace.
    [test_skill_prefix.sh]=".agent/"
    # Copies the registry library, the status line scripts and the project
    # types into its sandbox workspace (issue 649).
    [test_status_line.sh]=".agent/scripts .agent/project_types"
    [test_sync_gitbug.sh]=".agent/project_types"
    # Reads are manifest-driven (.agent/user_tier_scripts.txt), which
    # includes .claude/hooks/log-tool-use.sh -- a static prefix list can't
    # track manifest drift, so coverage for those is asserted separately
    # below by parsing the manifest itself. Also does a whole-tree
    # `cp -r $WS_ROOT/.agent` / `.claude` (same argument as
    # test_user_tier_install.sh below).
    [test_user_tier_guard.sh]="manifest:.agent/user_tier_scripts.txt .agent/ .claude/"
    [test_user_tier_install.sh]=".agent/ .claude/"
    # Copies the registry helper, the validator, the dispatcher, the lib and
    # both project types into its sandbox workspace (issue #265 part 4).
    [test_validate_workspace_stale.sh]=".agent/scripts .agent/project_types"
    # Reads the real tracked CI workflow file in place: its triggers, jobs
    # and matrix are what it pins (issue 550, part 3).
    [test_validate_workflow.sh]=".github/workflows"
    # Copies the real worktree scripts and the single_project type into its
    # sandbox workspace.
    [test_worktree_create.sh]=".agent/scripts .agent/project_types"
    # Copies the four worktree scripts, their helpers, the dispatcher and
    # the single_project type into its sandbox workspaces (issue 585).
    [test_worktree_main_root.sh]=".agent/scripts .agent/project_types"
    # Copies the real worktree_remove.sh and its helpers into its sandbox
    # workspace (issue 428).
    [test_worktree_remove.sh]=".agent/scripts"
)

for suite in "${ROOT_DERIVING[@]}"; do
    if [[ "${ROOT_READERS[$suite]+x}" != "x" ]]; then
        fail "'$suite' derives a real repo root (matched the root-derivation scan) but has no ROOT_READERS entry -- add one naming the out-of-tree prefixes it reads, or an empty entry if it only reads its own sandbox"
    else
        pass "'$suite' has a declared ROOT_READERS entry"
    fi
done

for suite in "${!ROOT_READERS[@]}"; do
    found=0
    for s in "${ROOT_DERIVING[@]}"; do
        [[ "$s" == "$suite" ]] && found=1 && break
    done
    if [[ $found -eq 0 ]]; then
        fail "'$suite' has a ROOT_READERS entry but the root-derivation scan no longer matches it -- stale allowlist entry (suite renamed/rewritten/removed?)"
    fi
done

# Prefixes naming a literal file (not a directory) are tested as-is;
# everything else is a directory-shaped prefix and gets a synthetic
# descendant appended before the regex check (see assert_prefix_covered).
LITERAL_FILE_PREFIXES=(
    "AGENTS.md" "Makefile" ".agent/user_tier_scripts.txt"
    ".github/PULL_REQUEST_TEMPLATE.md" ".agent/workspace_settings" ".agent/repos-manifest.version"
    ".pre-commit-config.yaml"
    ".claude/skills/address-findings/SKILL.md" ".claude/skills/run-issue/SKILL.md"
    ".claude/skills/run-issue-light/SKILL.md"
)
is_literal_file_prefix() {
    local p="$1" f
    for f in "${LITERAL_FILE_PREFIXES[@]}"; do
        [[ "$f" == "$p" ]] && return 0
    done
    return 1
}

# assert_prefix_covered <label> <prefix>
# Like assert_covered, but a directory-shaped prefix (e.g. ".claude/skills")
# is checked via a synthetic descendant ("<prefix>/coverage-probe.txt"),
# never the bare prefix string itself -- a files:/exclude: regex anchored
# with a trailing "/" (e.g. `^\.claude/skills/`) only matches a real path
# under it, and checking the bare prefix would silently stop proving
# coverage the moment such a regex replaced a looser one (round-N review).
#
# The synthetic probe proves coverage of the prefix as a whole (including
# files added later), but not of any one real file under it: an exclude:
# naming a single file (e.g. `^\.agent/scripts/_bookkeeping\.sh$`) leaves
# the probe covered. So a directory prefix also checks every file git
# tracks under it (`git ls-files`), reporting one pass line per prefix and
# one fail line per uncovered file. Files under TRACKED_FILE_EXEMPT are
# skipped: that is the hook's deliberate exclude: (work-plans), carried
# only by the whole-tree `.agent/` copies, and asserted on the skip side at
# the bottom of this suite.
TRACKED_FILE_EXEMPT_RE='^\.agent/work-plans/'
assert_prefix_covered() {  # <label> <prefix>
    local label="$1" prefix="$2" path="$2"
    is_literal_file_prefix "$prefix" || path="${prefix%/}/coverage-probe.txt"
    assert_covered "$label" "$path"
    is_literal_file_prefix "$prefix" && return 0
    local f checked=0 uncovered=0
    while IFS= read -r f; do
        [[ "$f" =~ $TRACKED_FILE_EXEMPT_RE ]] && continue
        checked=$((checked + 1))
        if path_matches_exclude "$f" || ! path_matches_files "$f"; then
            uncovered=$((uncovered + 1))
            fail "$label: tracked file '$f' under '$prefix' is NOT covered by the hook's files:/exclude: regex"
        fi
    done < <(git -C "$REAL_ROOT" ls-files -- "${prefix%/}/")
    if [[ $checked -eq 0 ]]; then
        fail "$label: no tracked files found under '$prefix' -- prefix is stale, or git ls-files failed"
    elif [[ $uncovered -eq 0 ]]; then
        pass "$label: all $checked tracked files under '$prefix' are covered"
    fi
}

# Only these suites may claim git-history:/manifest: -- see the header
# comment above ROOT_READERS's declaration for why each is restricted.
ALLOWED_GIT_HISTORY_SUITES=("test_checkpoint_269.sh")
ALLOWED_MANIFEST_SUITES=("test_user_tier_guard.sh")
in_list() { local needle="$1" x; shift; for x in "$@"; do [[ "$x" == "$needle" ]] && return 0; done; return 1; }

# strip_line_comments: strips comments from stdin -- both whole-line (`#...`)
# and trailing (`code  # ...`) -- from the first whitespace-or-line-start `#`
# onward. This is a simple heuristic, not a shell parser: it does not
# understand quoting, so a literal `#` inside a quoted string would also be
# stripped. No suite's real `git ... show <ref>:<path>` line contains a `#`,
# so this never clips a legitimate match.
strip_line_comments() { sed -E 's/(^|[[:space:]])#.*$//'; }

# git_history_shape_match <path_re>: reads candidate source lines from stdin
# (after strip_line_comments), and checks for the real
# `git ... show <ref>:<path>` shape -- literal `git`, then `show` as its own
# whitespace-delimited word (so `--show-toplevel` does not count), then the
# `<ref>:` token directly after it (no whitespace between `show` and the
# `:`), then the path -- not just the bare word "show" anywhere on the line,
# which a comment could satisfy on its own. POSIX ERE only (no `\b`), and
# every one of those parts is pinned by a direct case further down. This is the single
# source of truth for the shape check: both the real ROOT_READERS scan below
# and the direct comment-stripping test further down call this same
# function, so a regression in either the stripping or the match regex is
# caught by the test rather than silently passing a stale copy.
git_history_shape_match() {
    local path_re="$1"
    strip_line_comments \
        | grep -qE "git[^#]*[[:space:]]show[[:space:]]+[^[:space:]]*:.*${path_re}"
}

for suite in "${!ROOT_READERS[@]}"; do
    prefixes="${ROOT_READERS[$suite]}"
    [[ -z "$prefixes" ]] && continue  # sandbox-only or git-ignored: nothing to check
    for prefix in $prefixes; do
        case "$prefix" in
            git-history:*)
                path="${prefix#git-history:}"
                # Regex-quote the path (dots are the only metachar prefixes
                # here use) and require the real `git ... show <ref>:<path>`
                # shape via git_history_shape_match (see its definition
                # above for the comment-stripping and matching rules).
                path_re="${path//./\\.}"
                if ! in_list "$suite" "${ALLOWED_GIT_HISTORY_SUITES[@]}"; then
                    fail "$suite: 'git-history:' is restricted to ${ALLOWED_GIT_HISTORY_SUITES[*]} -- '$suite' may not claim it for '$path'"
                elif ! git_history_shape_match "$path_re" < "$SCRIPT_DIR/$suite" 2>/dev/null; then
                    fail "$suite: no 'git ... show <ref>:$path' read found in the suite's source -- 'git-history:$path' is unjustified"
                else
                    pass "$suite: '$path' read via git history ('git show') -- exempt from files: coverage"
                fi
                ;;
            manifest:*)
                path="${prefix#manifest:}"
                if ! in_list "$suite" "${ALLOWED_MANIFEST_SUITES[@]}"; then
                    fail "$suite: 'manifest:' is restricted to ${ALLOWED_MANIFEST_SUITES[*]} -- '$suite' may not claim it for '$path'"
                elif [[ "$REAL_ROOT/$path" != "$MANIFEST" ]]; then
                    fail "$suite: 'manifest:$path' does not name the real manifest ($MANIFEST) -- coverage for its entries would not actually be checked below"
                else
                    pass "$suite: '$path' coverage asserted via manifest scan below"
                fi
                ;;
            *)
                assert_prefix_covered "$suite" "$prefix"
                ;;
        esac
    done
done

# --- Direct check on the git-history comment-stripping logic itself: a
#     trailing comment on a code line (e.g. `foo  # git show main:...`)
#     must not satisfy the `git ... show <ref>:<path>` shape -- only real
#     code should. This calls the SAME git_history_shape_match function the
#     real ROOT_READERS scan above uses (not a private copy), so a
#     regression in the real check trips this test too. Synthetic input
#     strings only, no files written, so this stays within the suite's
#     hermetic contract. ---
if printf '%s\n' 'foo  # git show main:.agent/work-plans/x' \
        | git_history_shape_match '\.agent/work-plans/x'; then
    fail "git-history comment-stripping: a trailing comment ('foo  # git show ...') still satisfies the shape check"
else
    pass "git-history comment-stripping: a trailing comment ('foo  # git show ...') does not satisfy the shape check"
fi
if printf '%s\n' 'git -C "$repo" show "${base_ref}:.agent/work-plans/x"' \
        | git_history_shape_match '\.agent/work-plans/x'; then
    pass "git-history comment-stripping: the legitimate code line (no '#') still matches"
else
    fail "git-history comment-stripping: the legitimate code line (no '#') no longer matches -- stripping broke real code"
fi
# The match regex itself: a `git <ref>:<path>` line without `show` (here
# `git log`) must not match -- this pins the `show` requirement, which
# the two cases above do not depend on.
if printf '%s\n' 'git log main:.agent/work-plans/x' \
        | git_history_shape_match '\.agent/work-plans/x'; then
    fail "git-history shape: a 'git log <ref>:<path>' line (no 'show') still satisfies the shape check -- the 'show' requirement is gone"
else
    pass "git-history shape: a 'git log <ref>:<path>' line (no 'show') does not satisfy the shape check"
fi
# A real `git ... show <ref>:<path>` code line followed by a trailing
# comment must still match: stripping removes only the comment, not the code.
if printf '%s\n' 'git -C "$repo" show "${base_ref}:.agent/work-plans/x"  # read the base plan' \
        | git_history_shape_match '\.agent/work-plans/x'; then
    pass "git-history shape: a real 'git ... show <ref>:<path>' line with a trailing comment still matches"
else
    fail "git-history shape: a real 'git ... show <ref>:<path>' line with a trailing comment no longer matches -- stripping clipped the code"
fi

# Each remaining part of the shape regex, pinned by a line that only that
# part rejects (loosening any one of them makes exactly its case match):
#   - `git` required:            no `git` on the line at all
#   - space before `show`:       `show` as the tail of another word
#   - space after `show`:        a ref that merely starts with `show`
#   - `<ref>:` right after show: the `:<path>` is further along the line
#   - both spaces together:      `--show-toplevel`, which the old `\bshow\b`
#                                form wrongly accepted
while IFS='|' read -r shape_why shape_line; do
    if printf '%s\n' "$shape_line" | git_history_shape_match '\.agent/work-plans/x'; then
        fail "git-history shape: $shape_why still satisfies the shape check: $shape_line"
    else
        pass "git-history shape: $shape_why does not satisfy the shape check"
    fi
done <<'SHAPE_NEGATIVES'
a line without 'git'|echo show main:.agent/work-plans/x
'show' inside another word|git log --grep=reshow main:.agent/work-plans/x
a ref starting with 'show'|git log showcase:.agent/work-plans/x
'show' not followed by a '<ref>:' token|git show HEAD >/dev/null; cat "$root":.agent/work-plans/x
'--show-toplevel'|root="$(git rev-parse --show-toplevel)":.agent/work-plans/x
SHAPE_NEGATIVES

# --- Direct check on the root-derivation IDIOM_REGEX's suffix-stripping
#     form: both shortest (`%`) and longest (`%%`) match must be detected,
#     and a plain `${VAR}` must not. Synthetic strings only. ---
for idiom_case in 'ROOT="${SCRIPT_DIR%/.agent/scripts/tests}"' 'ROOT="${SCRIPT_DIR%%/.agent/*}"'; do
    if printf '%s\n' "$idiom_case" | grep -qE "$IDIOM_REGEX"; then
        pass "root-derivation scan: suffix-stripping idiom detected: $idiom_case"
    else
        fail "root-derivation scan: suffix-stripping idiom NOT detected: $idiom_case"
    fi
done
# The records sandbox helper's real root (issue 393) is an idiom too, so a
# suite that copies from $RS_REAL_ROOT still declares what it reads.
for idiom_case in 'REAL_ROOT="$RS_REAL_ROOT"' 'cp "$RS_REAL_SCRIPTS/x.sh" "$sb/"'; do
    if printf '%s\n' "$idiom_case" | grep -qE "$IDIOM_REGEX"; then
        pass "root-derivation scan: records sandbox idiom detected: $idiom_case"
    else
        fail "root-derivation scan: records sandbox idiom NOT detected: $idiom_case"
    fi
done
if printf '%s\n' 'cd "${SCRIPT_DIR}"' | grep -qE "$IDIOM_REGEX"; then
    fail "root-derivation scan: a plain '\${SCRIPT_DIR}' is flagged as a root-derivation idiom"
else
    pass "root-derivation scan: a plain '\${SCRIPT_DIR}' is not flagged"
fi

# --- Manifest-driven reads: test_user_tier_guard.sh reads every entry in
#     .agent/user_tier_scripts.txt (plus the manifest file itself). A static
#     prefix can't track this list, so check every real entry against the
#     hook's actual regex directly. ---
if [[ ! -f "$MANIFEST" ]]; then
    fail "$MANIFEST not found -- test_user_tier_guard.sh's real input is missing"
else
    assert_covered "user_tier_scripts.txt manifest itself" ".agent/user_tier_scripts.txt"
    manifest_entries=0
    while IFS= read -r line; do
        line="${line%%#*}"
        line="$(echo "$line" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
        [[ -z "$line" ]] && continue
        manifest_entries=$((manifest_entries + 1))
        assert_covered "user_tier_scripts.txt entry" "$line"
    done < "$MANIFEST"
    if [[ $manifest_entries -eq 0 ]]; then
        fail "no entries parsed from $MANIFEST -- manifest parser or file format drifted"
    else
        pass "checked $manifest_entries manifest entries against the hook's files:/exclude: regex"
    fi
fi

# --- The hook's own inputs: everything above checks paths ROOT_READERS (or
#     the manifest scan) declares. Nothing yet forces the hook's own
#     trigger set -- .pre-commit-config.yaml itself, the runner it invokes,
#     and the suites directory it runs -- to actually be covered. Dropping
#     .pre-commit-config.yaml from files:, or adding an exclude: for
#     .agent/scripts/tests/, would silently pass every assertion above while
#     leaving a config or suite change unable to trigger the hook locally.
#     Assert coverage of those inputs directly. ---
assert_covered "hook config itself" ".pre-commit-config.yaml"
assert_covered "hook runner script" ".agent/scripts/tests/run_script_tests.sh"
assert_covered "a suite under .agent/scripts/tests/" ".agent/scripts/tests/test_script_tests_hook_scope.sh"

# --- Negative assertions: the whole point of files:/exclude: is that most
#     commits skip the hook. Assert that directly, on the skip side, not
#     just on what happens to be covered. ---
assert_not_covered "plain docs file" "README.md"
assert_not_covered "docs tree" "docs/roadmap.md"
assert_not_covered "work-plans progress.md" ".agent/work-plans/issue-354/progress.md"

# ===================================================================
# Issue #410: scoped runs. The hook passes the changed files and
# run_script_tests.sh runs only the suites suites_for_files.sh selects.
# ===================================================================

# --- (e) The hook entry passes the files, in one process. ---
ENTRY="$(echo "$BLOCK" | grep -m1 -E '^\s*entry:' | sed -E 's/^\s*entry:\s*//; s/\s+$//')"
if [[ "$ENTRY" == *"run_script_tests.sh --files" ]]; then
    pass "hook entry ends in 'run_script_tests.sh --files': $ENTRY"
else
    fail "hook entry does not end in 'run_script_tests.sh --files' (scoped runs need the file list): $ENTRY"
fi
# Issue #444: the hook sets no job count of its own. -j would have to sit
# before --files (which takes every later argument as a file), and a count
# fixed here would also fix CI's; the runner's default, or
# RUN_SCRIPT_TESTS_JOBS, is the one place it is set.
if [[ " $ENTRY " =~ [[:space:]](-j[0-9]*|--jobs(=[^[:space:]]*)?)[[:space:]] ]]; then
    fail "hook entry passes a job count ('${BASH_REMATCH[1]}'): the runner's default or RUN_SCRIPT_TESTS_JOBS sets it: $ENTRY"
else
    pass "hook entry passes no job count (the runner's default or RUN_SCRIPT_TESTS_JOBS applies)"
fi
# The comment block directly above the hook's `- id:` line.
HOOK_COMMENT="$(awk '/^[[:space:]]*#/ { c = c $0 "\n"; next } /^[[:space:]]*- id: validate-script-tests[[:space:]]*$/ { printf "%s", c; exit } { c = "" }' "$CONFIG")"
if [[ "$HOOK_COMMENT" == *RUN_SCRIPT_TESTS_JOBS* ]]; then
    pass "the hook's comment names RUN_SCRIPT_TESTS_JOBS as the way to set the job count"
else
    fail "the comment above the validate-script-tests hook no longer names RUN_SCRIPT_TESTS_JOBS (the only way to set its job count)"
fi
if echo "$BLOCK" | grep -qE '^\s*pass_filenames:\s*true\s*$'; then
    pass "pass_filenames: true"
else
    fail "hook lacks pass_filenames: true -- the runner would get no files and run every suite"
fi
if echo "$BLOCK" | grep -qE '^\s*require_serial:\s*true\s*$'; then
    pass "require_serial: true"
else
    fail "hook lacks require_serial: true -- pre-commit could split the file list across parallel runner processes"
fi

MAPPER="$SCRIPT_DIR/suites_for_files.sh"
REL_TESTS=".agent/scripts/tests"
# map_once <file>...: one mapper run; sets map_out (its stdout: ALL or suite
# names) and map_err (its "suites_for_files: ..." reason lines).
map_once() {
    local both
    both="$(bash "$MAPPER" -- "$@" 2>&1)"
    map_out="$(grep -v '^suites_for_files: ' <<<"$both")"
    map_err="$(grep '^suites_for_files: ' <<<"$both")"
}
assert_covered "suite mapper" "$REL_TESTS/suites_for_files.sh"

# --- The derived map, for the drift checks. ---
DUMP="$(bash "$MAPPER" --dump 2>/dev/null)"
if [[ -z "$DUMP" || "$(head -n1 <<<"$DUMP")" == "ALL" ]]; then
    fail "suites_for_files.sh --dump produced no map (it errored): $(bash "$MAPPER" --dump 2>&1 | tail -n 3)"
    DUMP=""
fi

shopt -s nullglob
ALL_SUITES=("$SCRIPT_DIR"/test_*.sh)
shopt -u nullglob

# (a) every suite maps to something: a derived reference or a declaration.
#     A suite with neither would join every scoped run silently.
for sp in "${ALL_SUITES[@]}"; do
    sn="$(basename "$sp")"
    if grep -qP "^\Q$sn\E\t" <<<"$DUMP"; then
        pass "(a) $sn has a derived reference or a declaration"
    else
        fail "(a) $sn derives no reference and has no '# covers:' / '# scans:' line -- declare what it reads"
    fi
done

# map_paths <suite>...: the ref and covers paths of those suites.
map_paths() {
    local s
    for s in "$@"; do
        awk -F'\t' -v s="$s" '$1 == s && ($2 == "ref" || $2 == "covers") { print $3 }' <<<"$DUMP"
    done
}

# (b) real-root readers only: each declared prefix agrees with the derived
#     map. A ROOT_READERS key that is not a test_*.sh (test_progress_read.py)
#     is checked through the suites that map it (other than this suite, which
#     names every ROOT_READERS key by design).
for suite in "${!ROOT_READERS[@]}"; do
    owners=()
    if [[ "$suite" == test_*.sh ]]; then
        owners=("$suite")
    else
        mapfile -t owners < <(awk -F'\t' -v p="$REL_TESTS/$suite" -v self="$(basename "${BASH_SOURCE[0]}")" \
            '($2 == "ref" || $2 == "covers") && $3 == p && $1 != self { print $1 }' <<<"$DUMP" | sort -u)
        if [[ ${#owners[@]} -eq 0 ]]; then
            fail "(b) $suite: no suite maps it -- declare it with a '# covers:' line in the suite that runs it"
            continue
        fi
    fi
    paths="$(map_paths "${owners[@]}")"
    for prefix in ${ROOT_READERS[$suite]}; do
        case "$prefix" in git-history:*|manifest:*) continue ;; esac
        p="${prefix%/}"
        if awk -v p="$p" '$0 == p || index($0, p "/") == 1 { found = 1 } END { exit !found }' <<<"$paths"; then
            pass "(b) $suite: derived map includes a file under its declared prefix '$prefix'"
        else
            fail "(b) $suite: declares '$prefix' but its derived map has no file under it -- it reads paths text derivation cannot see; add a '# covers:' line naming them"
        fi
    done
done

# (c) every declared path is tracked: an exact '# covers:' file by name, a
#     '# scans:' prefix by having at least one tracked file under it.
while IFS=$'\t' read -r suite kind path; do
    case "$kind" in
        covers)
            if git -C "$REAL_ROOT" ls-files --error-unmatch -- "$path" >/dev/null 2>&1; then
                pass "(c) $suite: '# covers: $path' is a tracked file"
            else
                fail "(c) $suite: '# covers: $path' is not a tracked file (stale or misspelt declaration)"
            fi
            ;;
        scans)
            if [[ -n "$(git -C "$REAL_ROOT" ls-files -- "$path" | head -n1)" ]]; then
                pass "(c) $suite: '# scans: $path' has tracked files"
            else
                fail "(c) $suite: '# scans: $path' matches no tracked file (stale or misspelt declaration)"
            fi
            ;;
    esac
done <<<"$DUMP"

# --- Real-tree checks of the mapper. ---

# Hub guard: a single script change stays selective. No fixed count: the
# suites that read register_project.sh grow as other scripts come to name
# it (PR 413's project_integration_audit.sh took it from 4 to 6, and a
# fixed bound of 5 broke CI on the merge with main). Instead, three checks
# that do not drift: the selection includes test_register_project.sh; it
# excludes two suites with no relation to it (test_merge_pr.sh and
# test_cross_model_review.sh: neither suite nor the scripts they read name
# it); and, apart from the always-run test_checkpoint_269.sh, it is at most
# a third of the suites, counted from the glob. A file that starts naming
# everything turns this red instead of silently restoring the full run.
map_once .agent/scripts/register_project.sh
hub_out="$map_out"
hub_suites=("$REAL_ROOT"/.agent/scripts/tests/test_*.sh)
hub_max=$(( (${#hub_suites[@]} - 1) / 3 ))
hub_n="$(grep -vcx 'test_checkpoint_269.sh' <<<"$hub_out")"
hub_got="$(tr '\n' ' ' <<<"$hub_out")"
if [[ "$hub_out" != "ALL" ]] && grep -qx 'test_register_project.sh' <<<"$hub_out"; then
    pass "hub guard: register_project.sh selects test_register_project.sh"
else
    fail "hub guard: register_project.sh should select test_register_project.sh; got: $hub_got"
fi
for hub_unrelated in test_merge_pr.sh test_cross_model_review.sh; do
    if [[ "$hub_out" != "ALL" ]] && ! grep -qx "$hub_unrelated" <<<"$hub_out"; then
        pass "hub guard: register_project.sh does not select the unrelated $hub_unrelated"
    else
        fail "hub guard: register_project.sh should not select the unrelated $hub_unrelated; got: $hub_got"
    fi
done
if [[ "$hub_out" != "ALL" && "$hub_n" -le "$hub_max" ]]; then
    pass "hub guard: register_project.sh selects $hub_n suites besides test_checkpoint_269.sh (at most $hub_max, a third of ${#hub_suites[@]})"
else
    fail "hub guard: register_project.sh should select at most $hub_max suites besides test_checkpoint_269.sh (a third of ${#hub_suites[@]}); got $hub_n: $hub_got"
fi

# The all-files list (what CI's `pre-commit run --all-files` passes) runs
# every suite. Not by running them: this suite only asks the mapper.
mapfile -t all_in_scope < <(
    git -C "$REAL_ROOT" ls-files | while IFS= read -r f; do
        path_matches_files "$f" && ! path_matches_exclude "$f" && printf '%s\n' "$f"
    done
)
map_once "${all_in_scope[@]}"
pin_out="$map_out" pin_err="$map_err"
if [[ "$pin_out" == "ALL" && "$pin_err" != *"error:"* ]]; then
    pass "all ${#all_in_scope[@]} in-scope tracked files select ALL"
else
    fail "all ${#all_in_scope[@]} in-scope tracked files should select ALL (not by error); got: $(tr '\n' ' ' <<<"$pin_out") / $pin_err"
fi

# Every shared helper runs everything, matched by the same glob the mapper
# uses, so a new helper needs no edit here.
shopt -s nullglob
helpers=("$REAL_ROOT"/.agent/scripts/_*.sh)
shopt -u nullglob
if [[ ${#helpers[@]} -eq 0 ]]; then
    fail "no .agent/scripts/_*.sh helpers found -- the glob or the tree changed"
fi
for h in "${helpers[@]}"; do
    rel=".agent/scripts/$(basename "$h")"
    map_once "$rel"
    h_out="$map_out" h_err="$map_err"
    if [[ "$h_out" == "ALL" && "$h_err" == *"shared helper"* ]]; then
        pass "helper $rel selects ALL"
    else
        fail "helper $rel should select ALL as a shared helper; got: $(tr '\n' ' ' <<<"$h_out") / $h_err"
    fi
done

# Issue #419: a Markdown document no suite names is documentation. It
# does not run everything; it selects exactly the required suite, the
# '# covers: ALL' suites, the suites whose '# scans:' prefix covers it and
# the suites with no derived references (no reference, no '# covers:', no
# '# scans:': on disk but absent from the derived map). All are read from
# the derived map and the suites on disk, so no further suite is named
# here. The candidate is chosen without the mapper: a tracked
# .agent/knowledge/*.md whose basename appears in no tracked non-markdown
# file, so no suite or code file can name it.
unmapped=""
while IFS= read -r f; do
    base="$(basename "$f")"
    if [[ -z "$(git -C "$REAL_ROOT" grep -l -F -e "$base" -- ':(exclude)*.md' ':(exclude).agent/work-plans/' 2>/dev/null)" ]]; then
        unmapped="$f"
        break
    fi
done < <(git -C "$REAL_ROOT" ls-files -- '.agent/knowledge/*.md')
if [[ -z "$unmapped" ]]; then
    fail "no tracked .agent/knowledge/*.md is unnamed by every non-markdown file -- pick another candidate source for this check"
else
    map_once "$unmapped"
    u_out="$map_out" u_err="$map_err"
    doc_scanners="$(awk -F'\t' -v f="$unmapped" \
        '$2 == "scans" && (f == $3 || index(f, $3 "/") == 1) { print $1 }' <<<"$DUMP" | sort -u)"
    # Suites with no derived references have no --dump row; the selector
    # joins them to every scoped run, so they belong in the expected set.
    doc_unreferenced="$(for sp in "${ALL_SUITES[@]}"; do
        sn="$(basename "$sp")"
        grep -qP "^\Q$sn\E\t" <<<"$DUMP" || printf '%s\n' "$sn"
    done)"
    doc_want="$( { printf 'test_checkpoint_269.sh\n'; awk -F'\t' '$2 == "always" { print $1 }' <<<"$DUMP"
        [[ -n "$doc_scanners" ]] && printf '%s\n' "$doc_scanners"
        [[ -n "$doc_unreferenced" ]] && printf '%s\n' "$doc_unreferenced"; } | sort -u)"
    if [[ -z "$doc_scanners" ]]; then
        fail "no '# scans:' prefix covers $unmapped -- the check below would not show a scanning suite joining"
    fi
    if [[ "$u_out" != "ALL" && "$u_err" == *"is documentation and reaches no suite"* \
            && "$(sort -u <<<"$u_out")" == "$doc_want" ]]; then
        pass "unmapped document $unmapped selects only the required, '# covers: ALL', scanning and unreferenced suites ($(tr '\n' ' ' <<<"$doc_want" | sed 's/ $//')), not ALL"
    else
        fail "unmapped document $unmapped should select exactly $(tr '\n' ' ' <<<"$doc_want") as documentation (the required, '# covers: ALL', scanning and unreferenced suites); got: $(tr '\n' ' ' <<<"$u_out") / $u_err"
    fi
fi

# A non-Markdown in-scope file no suite maps still runs everything, despite
# the '# scans:' prefixes (which cover nearly the whole scope). The path is
# built at runtime: written literally here it would be a reference from
# this suite and map to it.
uncovered=".agent/scripts/new_uncovered_${$}.sh"
map_once "$uncovered"
n_out="$map_out" n_err="$map_err"
if [[ "$n_out" == "ALL" && "$n_err" == *"maps to no suite"* ]]; then
    pass "an unmapped in-scope script selects ALL (scan prefixes do not count as a mapping)"
else
    fail "an unmapped in-scope script ($uncovered) should select ALL as unmapped; got: $(tr '\n' ' ' <<<"$n_out") / $n_err"
fi

# --- Issue 775: --no-full, the selection for an agent's own run. ---
# A file that alone would mean every suite selects the suites that reach it:
# its closure suites (`ref` and `covers` rows of --dump), the suite itself
# for a suite file, and the suites whose `# scans:` prefix covers it. Every
# expected set is derived from --dump, so no suite is named here.

# map_no_full [--deleted <path>]... -- <file>...: as map_once, with --no-full.
map_no_full() {
    local both
    both="$(bash "$MAPPER" --no-full "$@" 2>&1)"
    map_out="$(grep -v '^suites_for_files: ' <<<"$both")"
    map_err="$(grep '^suites_for_files: ' <<<"$both")"
}
# want_no_full <path>...: the suites --no-full should select for those paths,
# sorted: what reaches each path, plus the suites that join every scoped run.
want_no_full() {
    local f
    {
        printf 'test_checkpoint_269.sh\n'
        awk -F'\t' '$2 == "always" { print $1 }' <<<"$DUMP"
        for sp in "${ALL_SUITES[@]}"; do
            sn="$(basename "$sp")"
            grep -qP "^\Q$sn\E\t" <<<"$DUMP" || printf '%s\n' "$sn"
        done
        for f in "$@"; do
            [[ "$f" == "$REL_TESTS"/test_*.sh && -f "$REAL_ROOT/$f" ]] && basename "$f"
            awk -F'\t' -v f="$f" '
                ($2 == "ref" || $2 == "covers") && $3 == f { print $1 }
                $2 == "scans" && (f == $3 || index(f, $3 "/") == 1) { print $1 }
            ' <<<"$DUMP"
        done
    } | sort -u
}
# scanners_of <path>: the suites whose '# scans:' prefix covers it.
scanners_of() {
    awk -F'\t' -v f="$1" '$2 == "scans" && (f == $3 || index(f, $3 "/") == 1) { print $1 }' <<<"$DUMP" | sort -u
}

nf_suite="$REL_TESTS/test_skill_paths.sh"
nf_helper=".agent/scripts/$(basename "${helpers[0]:-_none.sh}")"

# (i) a helper plus a suite file: the helper's closure suites, the suite,
#     and the suites that scan either.
map_no_full -- "$nf_helper" "$nf_suite"
nf_want="$(want_no_full "$nf_helper" "$nf_suite")"
if [[ "$map_out" != "ALL" && "$(sort -u <<<"$map_out")" == "$nf_want" \
        && "$map_err" == *"--no-full: '$nf_helper' is a shared helper"* ]]; then
    pass "(i) --no-full: helper $nf_helper plus $nf_suite selects their $(wc -l <<<"$nf_want") suites from --dump, not ALL"
else
    fail "(i) --no-full: helper $nf_helper plus $nf_suite should select exactly $(tr '\n' ' ' <<<"$nf_want"); got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
fi
nf_scan="$(scanners_of "$nf_helper")"
if [[ -n "$nf_scan" ]] && ! comm -23 <(printf '%s\n' "$nf_scan") <(sort -u <<<"$map_out") | grep -q .; then
    pass "(i) --no-full: the suites that scan $nf_helper are selected ($(tr '\n' ' ' <<<"$nf_scan" | sed 's/ $//'))"
else
    fail "(i) --no-full: the suites that scan $nf_helper ($(tr '\n' ' ' <<<"$nf_scan")) should all be selected; got: $(tr '\n' ' ' <<<"$map_out")"
fi

# (ii) a new script no suite maps: exactly the suites whose '# scans:'
#      prefix covers it, plus those that join every run. Built at runtime,
#      as above, so this suite does not name it.
map_no_full -- "$uncovered"
nf_want="$(want_no_full "$uncovered")"
nf_scan="$(scanners_of "$uncovered")"
if [[ -z "$nf_scan" ]]; then
    fail "(ii) no '# scans:' prefix covers $uncovered -- the check would not show a scanning suite joining"
fi
if [[ "$map_out" != "ALL" && "$(sort -u <<<"$map_out")" == "$nf_want" \
        && "$map_err" == *"--no-full: '$uncovered' maps to no suite"* ]]; then
    pass "(ii) --no-full: an unmapped new script selects its scanning suites ($(tr '\n' ' ' <<<"$nf_want" | sed 's/ $//')), not ALL"
else
    fail "(ii) --no-full: an unmapped new script ($uncovered) should select exactly $(tr '\n' ' ' <<<"$nf_want"); got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
fi

# (iii) a suite file plus a deleted path in the hook's scope: the suite and
#       its scanners, and the suites that name the deleted path or scan it.
#       The path is a tracked script chosen at runtime (not named here).
nf_deleted=""
for f in "${all_in_scope[@]}"; do
    if [[ "$f" == .agent/scripts/[a-z]*.sh && "$(dirname "$f")" == .agent/scripts ]] \
            && awk -F'\t' -v f="$f" '$2 == "ref" && $3 == f { found = 1 } END { exit !found }' <<<"$DUMP"; then
        nf_deleted="$f"
        break
    fi
done
if [[ -z "$nf_deleted" ]]; then
    fail "(iii) no tracked .agent/scripts/*.sh that a suite maps was found -- the tree changed"
else
    map_no_full --deleted "$nf_deleted" -- "$nf_suite"
    nf_want="$(want_no_full "$nf_deleted" "$nf_suite")"
    if [[ "$map_out" != "ALL" && "$(sort -u <<<"$map_out")" == "$nf_want" \
            && "$map_err" == *"--no-full: '$nf_deleted' is deleted or renamed away and in the hook's scope"* ]]; then
        pass "(iii) --no-full: $nf_suite plus deleted $nf_deleted selects their $(wc -l <<<"$nf_want") suites from --dump, not ALL"
    else
        fail "(iii) --no-full: $nf_suite plus deleted $nf_deleted should select exactly $(tr '\n' ' ' <<<"$nf_want"); got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
    fi
fi

# (v) a full-run trigger file: the suites that reach it, not every suite,
#     and the note names it as a trigger.
for nf_trigger in "$REL_TESTS/run_script_tests.sh" .pre-commit-config.yaml; do
    map_no_full -- "$nf_trigger"
    nf_want="$(want_no_full "$nf_trigger")"
    if [[ "$map_out" != "ALL" && "$(sort -u <<<"$map_out")" == "$nf_want" \
            && "$map_err" == *"--no-full: '$nf_trigger' is a full-run trigger"* ]]; then
        pass "(v) --no-full: trigger $nf_trigger selects its $(wc -l <<<"$nf_want") suites from --dump, not ALL"
    else
        fail "(v) --no-full: trigger $nf_trigger should select exactly $(tr '\n' ' ' <<<"$nf_want"); got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
    fi
done
# A file whose own reason is given (a new helper, a non-suite file under
# the tests folder) gets that note alone: no second note says it fell
# through to no suite. No suite maps either name, so before the mapper
# kept them out of that list both got the second note too. The names are
# built at runtime, as in (vi), and are no file in the tree.
for nf_own in ".agent/scripts/_zz_${$}.sh|is a shared helper (.agent/scripts/_*.sh)" \
        "$REL_TESTS/zz_${$}.sh|is under $REL_TESTS/ but is not a test_*.sh suite"; do
    nf_path="${nf_own%%|*}"
    map_no_full -- "$nf_path"
    [[ "$map_err" == *"--no-full: '$nf_path' ${nf_own#*|}"* ]] \
        && pass "(v) --no-full: $nf_path gets its own reason note" \
        || fail "(v) --no-full: $nf_path should get the note '${nf_own#*|}'; got: $map_err"
    [[ "$map_err" != *"'$nf_path' maps to no suite"* ]] \
        && pass "(v) --no-full: $nf_path gets no 'maps to no suite' note" \
        || fail "(v) --no-full: $nf_path should get no 'maps to no suite' note; got: $map_err"
done

# (vi) a deleted suite file plus a changed script: what reaches each, and
#      the note says the suite was deleted. A deleted suite is gone from
#      disk, so the name is built at runtime (as above, this suite does not
#      name it) and is no file in the tests directory. The script is chosen
#      at runtime from --dump: a mapped .agent/scripts/*.sh that at least one
#      scanner of the deleted path does not reach, so the selection with the
#      deleted suite must be strictly larger than the script's own.
nf_gone="$REL_TESTS/test_gone_${$}.sh"
nf_gone_scan="$(scanners_of "$nf_gone")"
nf_comp=""
for f in "${all_in_scope[@]}"; do
    if [[ "$f" == .agent/scripts/[a-z]*.sh && "$(dirname "$f")" == .agent/scripts ]] \
            && awk -F'\t' -v f="$f" '$2 == "ref" && $3 == f { found = 1 } END { exit !found }' <<<"$DUMP" \
            && comm -23 <(printf '%s\n' "$nf_gone_scan") <(want_no_full "$f") | grep -q .; then
        nf_comp="$f"
        break
    fi
done
if [[ -z "$nf_comp" ]]; then
    fail "(vi) no mapped .agent/scripts/*.sh outside the reach of $nf_gone's scanners ($(tr '\n' ' ' <<<"$nf_gone_scan")) was found -- the tree changed"
else
    map_no_full -- "$nf_comp"
    nf_comp_out="$(sort -u <<<"$map_out")"
    map_no_full --deleted "$nf_gone" -- "$nf_comp"
    nf_want="$(want_no_full "$nf_gone" "$nf_comp")"
    if [[ "$map_out" != "ALL" && "$(sort -u <<<"$map_out")" == "$nf_want" \
            && "$map_err" == *"--no-full: '$nf_gone' is a $REL_TESTS/ suite deleted or renamed away"* ]]; then
        pass "(vi) --no-full: $nf_comp plus deleted suite $nf_gone selects their $(wc -l <<<"$nf_want") suites from --dump, not ALL"
    else
        fail "(vi) --no-full: $nf_comp plus deleted suite $nf_gone should select exactly $(tr '\n' ' ' <<<"$nf_want"); got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
    fi
    nf_added="$(comm -13 <(printf '%s\n' "$nf_comp_out") <(sort -u <<<"$map_out"))"
    if [[ "$nf_comp_out" != "ALL" && -n "$nf_added" ]] \
            && ! comm -23 <(printf '%s\n' "$nf_comp_out") <(sort -u <<<"$map_out") | grep -q .; then
        pass "(vi) --no-full: deleted suite $nf_gone adds $(tr '\n' ' ' <<<"$nf_added" | sed 's/ $//') to $nf_comp's own selection"
    else
        fail "(vi) --no-full: with deleted suite $nf_gone the selection should be strictly larger than $nf_comp's own ($(tr '\n' ' ' <<<"$nf_comp_out")); got: $(tr '\n' ' ' <<<"$map_out")"
    fi
    [[ "$map_err" != *"'$nf_gone' maps to no suite"* ]] \
        && pass "(vi) --no-full: deleted suite $nf_gone gets no 'maps to no suite' note" \
        || fail "(vi) --no-full: deleted suite $nf_gone should get no 'maps to no suite' note; got: $map_err"
    both="$(bash "$MAPPER" --deleted "$nf_gone" -- "$nf_comp" 2>&1)"
    [[ "$(grep -v '^suites_for_files: ' <<<"$both")" == "ALL" && "$both" == *"'$nf_gone' is deleted or renamed away and in the hook's scope"* ]] \
        && pass "(vi) without --no-full: a deleted suite file still selects ALL" \
        || fail "(vi) without --no-full: a deleted suite file should select ALL; got: $(tr '\n' ' ' <<<"$both")"
fi

# (iv) without --no-full, each of the three still answers ALL: the hook's
#      selection is unchanged.
map_once "$nf_helper" "$nf_suite"
[[ "$map_out" == "ALL" && "$map_err" == *"shared helper"* ]] \
    && pass "(iv) without --no-full: helper plus suite file still selects ALL" \
    || fail "(iv) without --no-full: helper plus suite file should select ALL; got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
map_once "$uncovered"
[[ "$map_out" == "ALL" && "$map_err" == *"maps to no suite"* ]] \
    && pass "(iv) without --no-full: an unmapped new script still selects ALL" \
    || fail "(iv) without --no-full: an unmapped new script should select ALL; got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
if [[ -n "$nf_deleted" ]]; then
    both="$(bash "$MAPPER" --deleted "$nf_deleted" -- "$nf_suite" 2>&1)"
    [[ "$(grep -v '^suites_for_files: ' <<<"$both")" == "ALL" && "$both" == *"in the hook's scope"* ]] \
        && pass "(iv) without --no-full: a deleted in-scope path still selects ALL" \
        || fail "(iv) without --no-full: a deleted in-scope path should select ALL; got: $(tr '\n' ' ' <<<"$both")"
fi

# The whole-run reasons stay ALL under --no-full.
map_no_full --
[[ "$map_out" == "ALL" && "$map_err" == *"no files were passed"* ]] \
    && pass "--no-full with no files still selects ALL" \
    || fail "--no-full with no files should select ALL; got: $(tr '\n' ' ' <<<"$map_out") / $map_err"
map_no_full -- "/abs/$uncovered"
[[ "$map_out" == "ALL" && "$map_err" == *"not a path inside the repository"* ]] \
    && pass "--no-full with a path outside the repository still selects ALL" \
    || fail "--no-full with a path outside the repository should select ALL; got: $(tr '\n' ' ' <<<"$map_out") / $map_err"

echo ""
echo "test_script_tests_hook_scope: ${PASS} passed, ${FAIL} failed"
[[ $FAIL -eq 0 ]]
