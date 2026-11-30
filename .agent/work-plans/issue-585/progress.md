---
issue: 585
---

# Issue #585 — worktree_create/enter/list.sh share the ROOT-resolution bug

## Issue Review
**Status**: complete
**When**: 2026-11-24 13:20 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #585

### Scope Assessment

**Well-scoped?** Yes, once its text is brought up to date. The defect is real and the same one line sits in all four scripts. As written the issue still describes the fork (it speaks of a "correction to worktree_remove.sh" that does not exist here), and it does not say what the fix should be.
**Right repo?** Yes. Workspace plumbing (`.agent/scripts/`).
**Serves**: Easy to use — `docs/design.md#worktrees`
**Design picture?** No change. `docs/design.md#worktrees` already says work happens in a worktree and the scripts are called from anywhere; the fix makes the scripts do that. No design update needed.
**Dependencies**: none identified. Separate from #239 here (the Makefile root detection), which is open and covers only the Makefile; the same root rule could be shared, but neither blocks the other.

What was checked (all four scripts, read in this worktree):

| Script | How it decides the root | What goes wrong when run as a copy inside a feature worktree |
|---|---|---|
| `worktree_create.sh:35` | `ROOT_DIR=$(dirname $(dirname $SCRIPT_DIR))` | `ROOT_DIR` is the worktree. New worktrees go to `<worktree>/worktrees/workspace/...` (line 55 `wt_workspace_base` = `$1/worktrees/workspace`), nested inside the feature worktree; `registry_*` lookups (project type, `--project`) read `<worktree>/.agent/projects.local`, which does not exist (it is gitignored, so only the main checkout has it); workflows, remote URL and branch cleanup (`git -C "$ROOT_DIR"`) act on the worktree. |
| `worktree_enter.sh:25` | same line | same: base dir nested, registry empty, `issue_lookup --root`, the printed `worktree_remove.sh` path and `check_branch_updates.sh` all point into the worktree. |
| `worktree_list.sh:21` | same line, then `cd "$ROOT_DIR"` (line 100) | Partly masked: `git worktree list --porcelain` lists every worktree from any of them, so the workspace section looks right. The project section reads the registry from `ROOT_DIR` and finds none, so registered projects' worktrees go missing from the listing. Shown here: `registry_entries` on this worktree's root returns nothing while the main checkout's `.agent/projects.local` has `gz4d`. |
| `worktree_remove.sh:131` | same line (its comment at 127-130 says "regardless of CWD", which is true of the cwd and false of the script's own location) | Does not have the fix. Same nested base, empty registry; line 343 `cd "$ROOT_DIR"` and the line-372 hint point at the worktree. |

Shown without changing anything: `bash -c 'source _worktree_helpers.sh; source _project_registry.sh; ...'` with the root computed the scripts' way from this worktree printed `ROOT=.../worktrees/workspace/issue-workspace-585`, `wt_workspace_base` = `.../issue-workspace-585/worktrees/workspace`, and `registry_entries` empty; `registry_main_checkout` on the same root printed `/home/roland/agent_workspace`. `.agent/projects.local` exists only in the main checkout (`ls` from the worktree: no such file).

How other scripts find the main checkout: `registry_main_checkout "$root"` in `_project_registry.sh:766` (first entry of `git worktree list --porcelain`, checked to share the common dir, falls back to `<root>`); `registry_main_checkout_fallback` says when it fell back; `~/.claude/agent-workspace-root` (written by `user_tier_install.sh`) is what skills use and is optional; several scripts use `--git-common-dir`. `registry_require_root` already accepts a worktree path as "inside the workspace" only by prefix, so it does not catch this.

What no longer applies: the fork's "fix to `worktree_remove.sh`" and its #508/#509 are not in this repository (its `#508`/`#509` are unrelated issues here); `worktree_remove.sh` is not the one with a fix, it is the fourth with the bug. The triage note's "one of the first three to do" is wrong in this repository: all four have it, so the smallest correct scope is all four.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Fix completely (Quality Standard) | Action needed | Fix all four scripts with one shared helper (for example `wt_main_root` in `_worktree_helpers.sh`, built on `registry_main_checkout`), not four copies of a new line. Decide the helper's behaviour when the main checkout cannot be found (`registry_main_checkout_fallback` true): refuse with a clear message rather than quietly use the worktree. |
| Tests with the fix | Action needed | Add a case to `test_worktree_create.sh`, `test_worktree_remove.sh` (and a new or extended case for enter and list) that runs the script as the copy inside a linked worktree of a sandbox repository and checks the root, the new worktree's base directory, and that a registered project is found. |
| Verify before claiming | Watch | The issue's line numbers are the fork's (`worktree_remove.sh:130` is now 131); the plan should re-read the scripts rather than trust them. |
| Only what's needed | Watch | `dispatch_phase.sh` and other scripts may carry the same line; check with a grep (`dirname "$(dirname "$SCRIPT_DIR")"`) and list hits as follow-ups unless they run from a worktree copy too. #239 (Makefile) stays its own issue. |
| Keep one current design | OK | `docs/design.md#worktrees` is already what the fix implements. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0002 (worktree isolation) | Yes | The fix makes the scripts honour its layout when run from a worktree. |
| ADR-0016 (user tier) | Watch | A user-tier copy of the script (promoted, invoked from any cwd) must still resolve the workspace correctly; the `registry_require_root` guard runs on `ROOT_DIR`, so check the helper in that mode too. |
| ADR-0003/0004/0006 | No | Not touched. |

### Consequences

- `.agent/knowledge/script_reference.md` and `.agent/WORKTREE_GUIDE.md` need a line only if the scripts' documented behaviour changes (a new refusal message does).
- Correct the comment at `worktree_remove.sh:127-130`.

### Recommendations

- Retitle or amend the plan's scope to "all four scripts (create, enter, list, remove)"; drop the fork's `worktree_remove.sh` fix and its #508/#509 references as not applying here.
- Put the root rule in one helper used by all four scripts, built on `registry_main_checkout`, with a clear refusal when the main checkout cannot be found.
- Add tests that run each script as the copy inside a linked worktree and check the resolved root, the base directory for the new worktree, and a registered project.
- Grep the other scripts for the same `dirname "$(dirname "$SCRIPT_DIR")"` line and list any that run from worktree copies as follow-ups; leave #239 (Makefile) separate.

### Actions
- [ ] Fix all four scripts with one shared helper (for example `wt_main_root` in `_worktree_helpers.sh`, built on `registry_main_checkout`), not four copies of a new line. Decide the helper's behaviour when the main checkout cannot be found (`registry_main_checkout_fallback` true): refuse with a clear message rather than quietly use the worktree.
- [ ] Add a case to `test_worktree_create.sh`, `test_worktree_remove.sh` (and a new or extended case for enter and list) that runs the script as the copy inside a linked worktree of a sandbox repository and checks the root, the new worktree's base directory, and that a registered project is found.
- [ ] Retitle or amend the plan's scope to "all four scripts (create, enter, list, remove)"; drop the fork's `worktree_remove.sh` fix and its #508/#509 references as not applying here.
- [ ] Put the root rule in one helper used by all four scripts, built on `registry_main_checkout`, with a clear refusal when the main checkout cannot be found.
- [ ] Add tests that run each script as the copy inside a linked worktree and check the resolved root, the base directory for the new worktree, and a registered project.
- [ ] Grep the other scripts for the same `dirname "$(dirname "$SCRIPT_DIR")"` line and list any that run from worktree copies as follow-ups; leave #239 (Makefile) separate.

## Checkpoint
**Status**: complete
**When**: 2026-11-24 13:13 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review confirms the defect in all four worktree scripts, which is the scope the owner accepted at the triage: "four worktree scripts find the wrong root when run from a worktree copy"; its actions are directions for the plan)
**After**: issue-actions
**Decision**: proceed

The owner started this drive with "start those 3" (2026-11-24). Instructions for the plan (host decisions, listed for the owner's veto):
- Scope: all four scripts (worktree_create.sh, worktree_enter.sh, worktree_list.sh, worktree_remove.sh). The issue's text about a fix already made to worktree_remove.sh, and its #508 and #509, belong to the old repository; here that script has the same defect.
- One shared helper for the main checkout, built on what the repository already has (registry_main_checkout in _project_registry.sh), used by all four; when the main checkout cannot be found, a clear refusal, never a guess. Check it with and without the user tier (ADR-0016).
- Tests that run each script as the copy inside a linked worktree of a sandbox repository: the resolved root, where a new worktree would be made, and that a registered project is found. A destructive path (remove) is tested in the sandbox only.
- The misleading comment in worktree_remove.sh ("regardless of CWD") is corrected with the fix.
- Other scripts with the same root line are listed in the plan as follow-ups, not fixed here. The Makefile case (issue 239) stays separate.
- worktree_remove.sh is live-path code that deletes: the full standard applies to it, including what it does when the helper refuses.

## Plan Authored
**Status**: complete
**When**: 2026-11-24 13:16 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-585/plan.md` at `1e8602b7`

One helper, wt_main_root in _worktree_helpers.sh (built on registry_main_checkout and its fallback; reads no user-tier file), sets ROOT_DIR in all four worktree scripts and refuses with exit 1 before any action when the main checkout is not found. A new sandbox suite runs each script as the copy in a linked worktree, committed red before the fix; other scripts with the same root line are listed as follow-ups.

## Plan Review
**Status**: complete
**When**: 2026-11-24 13:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #585 — worktree_create/enter/list.sh share the ROOT-resolution bug fixed in #508
**Plan**: `.agent/work-plans/issue-585/plan.md` at `1e8602b7`
**Branch**: `feature/issue-585`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One helper, four one-line call sites, one new suite, three doc clauses: one PR. Other scripts with the root line are follow-ups, as the checkpoint said. |
| Issue alignment | Good | Covers every checkpoint direction: all four scripts, one helper on `registry_main_checkout`, refusal (never the worktree as fallback, no override on remove), tests as the copy in a linked worktree, with and without the user-tier file, comment at `worktree_remove.sh:127-130` corrected, follow-ups listed, issue 239 separate. The issue's own "location-based fallback" is rightly replaced by the checkpoint's refusal. Serves: "Easy to use: `docs/design.md#worktrees`" (README `### Easy to use` and design `## Worktrees` both exist). |
| File targeting | Needs work | Two existing suites encode the old root and fail after the fix but are not in Files to Change (finding 1). Line numbers checked: create 35, enter 25 (idiom on 38), list 21, remove 131 / comment 127-130 / `cd` 343 / hint 372, enter hints 461-463, `merge_pr.sh` 2411/2511/2523: all true on this branch. |
| Consequences | Needs work | The design.md edit needs a Change log row (finding 5); the remove-its-own-tree case that the fix newly enables is claimed as a benefit but not reasoned or tested (finding 3); the data files the copy now reads from the main checkout are not mentioned (finding 8). Callers checked: `/start-task`, `onboard-project`, `research` call `$WS_ROOT/.agent/scripts/...` (unaffected); `merge_pr.sh` calls `$SCRIPT_DIR/worktree_remove.sh` after `cd "$ROOT_DIR"` (main, via `git worktree list`); `dispatch_phase.sh` calls none of the four; `sitrep_root.sh` prefers `$WS_ROOT`'s `worktree_list.sh`; `dashboard.sh` uses its own `$SCRIPT_DIR`. |
| Principle alignment | Good | Never act on a guess (refusal before any git/rm), Test what breaks (red first), Only what's needed, prior art (`registry_main_checkout` taken; `git worktree list \| head -n1` rejected with reason). Keep one current design: one sentence made exact, see finding 5. |
| ADR compliance | Good | ADR-0016 decision 7 (scripts take their root from their location, never the user-tier file) is what the helper does; ADR-0002 layout kept; ADR-0013 records via `progress_append.sh`. |
| ROS conventions | N/A | Workspace plan. |

What was checked against the code, for the invocations the host asked about:

- Relative path from the main checkout: `own` = main, git dir = common dir, prints main. Unchanged.
- Relative path from inside a workspace worktree (the defect, and the normal state after `/start-task` `cd`s the session into a worktree when the user-tier file is absent so `$WS_ROOT` is `.`): prints main; `registry_require_root main` then accepts the cwd by prefix, since workspace worktrees live under `main/worktrees/workspace/`.
- Absolute `$WS_ROOT/.agent/scripts/...` from a project session or a project worktree: the script's location is the workspace main checkout, so `ROOT_DIR` is unchanged. Nothing used `ROOT_DIR` for the project side: the project root comes from the registry (`registry_lookup`, `registry_resolve_session_dir "$ROOT_DIR" "$PWD"`, `wt_project_base`, `wt_resolve_project_repo_root`), and the caller's directory from `CALLER_DIR`/`$PWD`. So the fix only makes the registry readable from a copy.
- Symlinked path: the plan's `cd -P "<script_dir>/../.."` is wrong for one shape (finding 4); a symlinked checkout is fine either way.
- Behaviour that works today and keeps working: `worktree_list.sh` from a worktree copy (git lists every worktree; now the project section appears too); `worktree_enter.sh` sourced from a worktree (now finds the target instead of looking under `<worktree>/worktrees/`); the hints now name the main checkout's scripts, which are the right ones.
- Refusal cases are the unusual ones: a `--separate-git-dir` main checkout passes (git dir = common dir), only its linked worktrees refuse; a bare-plus-worktrees layout has no main checkout to hold the registry and refuses (clearly); the main checkout on a feature branch changes nothing; a second clone resolves to its own main checkout, as today. This machine's workspace has a plain `.git` directory.
- `worktree_remove.sh`: every path it deletes is still derived after the root (manifest entries from the worktree, owners from each entry's own common dir, read-only and manifest-path guards unchanged); a refusal exits before the registry parse, the `cd` at 343 and every delete.
- Red-first commit: fits the hooks. Dispatched implement passes commit with `SKIP=validate-script-tests` (`.pre-commit-config.yaml` comment, issue 465), the host's publish run and CI (`make lint`) run on the pushed head only. The cost is one red commit for anyone bisecting; record the red run's output (command, failing case names) in the implementation entry.

### Findings

1. **[File targeting]** (medium) Two existing suites assert the old root and will fail after the fix; add both to Files to Change and update their fixtures, never loosen the helper. (a) `test_worktree_create.sh:392-394`, the race case: "Run from $FEAT, the script's root is that worktree", with `RACE_MSG` naming `$FEAT` and `RACE_DEST="$FEAT/worktrees/workspace/issue-origin-38"`; after the fix the root is `$SB`, so the message says `$SB` and the destination is under `$SB/worktrees/workspace/`. (b) `test_worktree_enter_stderr.sh:215-222`, the must-be-sourced case: it copies `worktree_enter.sh` into `$SANDBOX/.agent/scripts`, and `$SANDBOX` is a plain `mktemp -d` (only the worktree beneath it is `git init`ed), so `wt_main_root` refuses "not a git checkout" on line 25 before the must-be-sourced message the case asserts; `git init` the sandbox root (and commit the copied scripts so the marker check holds).
2. **[Consequences / tests]** (medium) The remove refusal tests prove "deletes nothing" only where something could be deleted. For the non-git directory and the plain directory inside another repository there is no worktree on the path the script would act on, so the assertion is vacuous. In each refusal fixture put a real linked worktree at the path the script would have targeted from `own` (for example `<own>/worktrees/workspace/issue-workspace-3`, and for the `--separate-git-dir` case a linked worktree of that clone named by `--issue`), then assert directory, branch and `git worktree list` entry survive and stdout is empty. That makes the test fail if a later edit lets the script proceed.
3. **[Consequences]** (low-medium) The fix newly enables a script removing the worktree its own copy runs from: `merge_pr.sh` run as a worktree's copy `cd`s to the main checkout and calls `$SCRIPT_DIR/worktree_remove.sh`, the copy inside the worktree being removed (today it fails "No workspace worktree found", so cleanup is reported incomplete). It works on Linux (bash holds the script open; nothing is sourced after the delete; line 719's `"$SCRIPT_DIR/worktree_list.sh" 2>/dev/null \|\| git worktree list` falls back), but the plan should say it is intended, and the case "copy inside worktree 3 removes worktree 3" should name its cwd (the main checkout: a cwd inside the target is refused at line 369) and assert exit 0, the tree gone, and the closing listing printed.
4. **[Approach]** (low) `own = cd -P "<script_dir>/../.."` does not do what the plan says for a symlinked `.agent/scripts`: `cd -P` resolves `..` after the link, so it lands on the link target's grandparent, not the checkout (checked in the scratchpad: `ws/.agent/scripts -> elsewhere/deep/scripts` gives `elsewhere`). Use the logical parent first, then resolve: `own="$(cd "$(dirname "$(dirname "$script_dir")")" && pwd -P)"`, which keeps today's location rule and only makes the checkout's path physical. No such link exists in this repository today, so this is correctness of the stated contract, not a live bug.
5. **[Consequences / design]** (low) The new `docs/design.md#sessions-and-roots` sentence over-reaches: "Workspace scripts ... resolve their own root from their location (the main checkout, when the copy is in a linked worktree: `wt_main_root`)" is true only of the four worktree scripts; the other scripts with the `dirname`/`../..` line still take the copy's own checkout, and `merge_pr.sh`, `dispatch_phase.sh`, `session_root.sh` use `git worktree list \| head -n1`. Scope it to "the worktree scripts (`wt_main_root`)". The design document's own Change log rule ("One row per change to this file, appended in the same change that alters a section", with the line count) asks for a row; add it. Also, neither `docs/design.md#worktrees` nor `.agent/WORKTREE_GUIDE.md` contains the "called from anywhere" sentence the plan cites, so step 5's WORKTREE_GUIDE edit needs a chosen place (the Worktree Entry or script-usage part).
6. **[Tests]** (low) The implement pass's named suites leave out suites that run these scripts from sandbox copies and will be reached by `_worktree_helpers.sh` changing: `test_project_registry.sh`, `test_ros2_colcon.sh`, `test_precommit_hook_path.sh`, `test_merge_pr.sh`, `test_merge_pr_skill.sh`, `test_package_issue_loop.sh`, `test_sitrep_root.sh`. Run `run_script_tests.sh --files <changed files>` (what the hook would select) rather than a hand list, so a fixture like finding 1's is found in the implement pass, not at the host's publish run.
7. **[Follow-ups]** (low) The hand list of scripts with the root line is incomplete: a grep for `dirname "$(dirname "$SCRIPT_DIR")"` / `SCRIPT_DIR/../..` also hits `check_agents_md_budget.sh`, `register_project.sh`, `register_session_root.sh`, `sitrep_checks.sh`, `sitrep_root.sh`, `skill_prefix.sh`, `user_tier_install.sh` (several only locate their own files). Build the follow-up issue's list from the grep.
8. **[Consequences]** (low) With the root now the main checkout, a worktree's copy reads two things from the main checkout rather than its own branch: `--workflow` files (`worktree_create.sh:475`, `$ROOT_DIR/.agent/workflows/`) and `check_branch_updates.sh` (`worktree_enter.sh:450`). That is right for normal use, but a branch adding a workflow cannot try it through its own copy; say so in the `script_reference.md` clause.
9. **[Accuracy]** (low) Step 3 says `registry_require_root` stays "in the three scripts that have it": all four have it (create 52, enter 38, list 31, remove 143).
10. **[Approach]** (low, optional) A git failure that is not "no repository" (for example a `safe.directory` / dubious-ownership refusal) would be reported as "not a git checkout"; carry git's own stderr line into the `ERROR:` so the refusal says what actually failed.

**Open question (a project carrying its own `.agent/scripts`)**: a real but harmless case; fine to leave, no owner decision needed. Projects get the workspace's scripts through `$WS_ROOT` (the user-tier file) and the plugin, never as a copy; `.agent/user_tier_scripts.txt` promotes by absolute-path permission rules, not by copying. On this machine `/home/roland/project11` holds its own `.agent/scripts/_worktree_helpers.sh` (an older workspace-shaped checkout, not registered): its scripts resolve to its own main checkout, which is what they already do when run from that checkout, so this is the same location rule, not a guess. The plugin cache (`~/.claude/plugins/cache/agent-workspace/agent-workspace/<sha>/`) is a full copy of `.agent/scripts` but not a git checkout, so the helper refuses there, which is the right outcome if anything ever ran a script from it (the skills do not: they use `$WS_ROOT`).

### Summary

The helper's contract is right for every way the four scripts are really invoked, the refusals are the unusual layouts, and `worktree_remove.sh` keeps every derivation and guard after the new root. The gaps are in the test and documentation details, chiefly two existing suites that encode the old root and a remove-refusal test that cannot yet fail; each can be taken in implementation without a new plan.

### Recommended Actions

- [ ] Add `test_worktree_create.sh` (race case, lines 392-394) and `test_worktree_enter_stderr.sh` (must-be-sourced sandbox, lines 215-222) to Files to Change and update their fixtures to the main-checkout root.
- [ ] Give each remove-refusal fixture a real worktree on the path the script would act on, and assert it survives.
- [ ] State the remove-its-own-copy case as intended and test it with cwd = main checkout, exit 0, tree gone, listing printed.
- [ ] Compute `own` as the logical grandparent made physical (`cd "$(dirname "$(dirname "$script_dir")")" && pwd -P`), not `cd -P "<dir>/../.."`.
- [ ] Scope the design.md sentence to the worktree scripts, add the Change log row, and pick the WORKTREE_GUIDE place for the new sentence.
- [ ] Select the implement pass's suites with `run_script_tests.sh --files <changed files>`; record the red run's output in the implementation entry.
- [ ] Build the follow-up issue's script list from a grep; mention the main-checkout workflow and `check_branch_updates.sh` reads in `script_reference.md`; correct "three scripts" to four.

## Checkpoint
**Status**: complete
**When**: 2026-11-24 13:23 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's verdict is ready; every finding is one the reviewer says can be handled during implementation)
**After**: plan
**Decision**: proceed

Implement the plan at 1e8602b7 with these instructions, which answer the Plan Review at e770230e and bind the implementer (host decisions, listed for the owner's veto):
- Finding 1: the two existing tests that assume the old root are updated with the fix (test_worktree_create.sh, the race case; test_worktree_enter_stderr.sh, which runs a copied script from a folder that is not a git repository): each keeps testing what it tested, in a fixture the new helper accepts.
- Finding 2: every refusal test for worktree_remove.sh has a real worktree on the path the script would act on, so "nothing was deleted" proves something.
- Finding 3: merge_pr.sh run as a worktree's copy can, after the fix, remove the worktree its own scripts are running from. That is intended (it is what the merge is asked to do, and it fails today only by accident); say so in the script reference and test it with the working directory in the main checkout.
- Finding 4: resolve the root with cd "$(dirname "$(dirname "$script_dir")")" && pwd -P, which is right when .agent/scripts is a symbolic link.
- Finding 5: the sentence added to docs/design.md says what is true of the four worktree scripts only, with the Change log row the document's rule asks for; the worktree guide gets its sentence where it describes running the scripts from inside a worktree.
- Finding 6: choose the suites to run with run_script_tests.sh --files <changed files> -j 4 (check the flags in its help first), so the suites that run these scripts from sandbox copies are included; name each with its result line.
- Finding 7: the follow-up list of other scripts with the same root line is built from a grep and goes in the pull request text; none is fixed here.
- Finding 8: the script reference says that, run from a worktree, these scripts now read --workflow files and check_branch_updates.sh from the main checkout.
- Finding 9: registry_require_root is in all four scripts; the text says so.
- Finding 10: when git itself fails (a safe.directory refusal, for example), the refusal includes git's own error line.
- The plan's open question (a project that carries its own copy of the workspace's scripts takes its own main checkout as root) is left as it is: the reviewer found it real but harmless, since projects get the scripts through the plugin and the workspace root, never by copy.
- worktree_remove.sh deletes: it must never act on a root it did not verify. No flag overrides a refusal.

## Implementation
**Status**: complete
**When**: 2026-11-24 13:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-585 at `d59c03c6`

Commits (red first, then the fix):
- `d423a01c` (the red commit): new suite `test_worktree_main_root.sh` and a `test_merge_pr.sh` case (`merge_pr.sh` run as the copy inside the PR's worktree, cwd the main checkout, removes that worktree). Red run against the four scripts as on `main`: `bash .agent/scripts/tests/test_worktree_main_root.sh` gave `test_worktree_main_root: 31 passed, 100 failed` (every `wt_main_root` case: "command not found"; create from worktree 3's copy made `issue-workspace-9` nested under worktree 3; create/remove `--type project` from the copy: "project 'demo' is not registered (registered: none)"; the copy could not remove its own worktree from the main checkout: "refusing to run: <main> is neither inside the workspace (<worktree>)"; each refusal fixture: create made a branch, enter printed the target and the sourced enter returned 0, list printed, and remove from the non-git copy deleted the worktree on its path). `bash .agent/scripts/tests/test_merge_pr.sh` gave `Results: 177 passed, 4 failed` (the new case: "Worktree removal failed").
- `cae735d5` the fix: `wt_main_root <script_dir> [<name>]` in `_worktree_helpers.sh`; the root line of `worktree_create.sh`, `worktree_enter.sh` (sourced idiom), `worktree_list.sh`, `worktree_remove.sh` (comment corrected) moved below the `source` lines and replaced. `worktree_create.sh` calls the main checkout's adapter and sources the main checkout's `_pr_base.sh` (see Decisions). Updated: `test_worktree_create.sh` (race case and the eight stop messages now name the main checkout `$SB`, the race destination is under `$SB/worktrees/workspace/`), `test_worktree_enter_stderr.sh` (must-be-sourced case: `git init` of the sandbox, so it is a main checkout holding the scripts).
- `42e242b6` the new suite's `ROOT_READERS` entry in `test_script_tests_hook_scope.sh` (the selection run asked for it).
- `d59c03c6` docs: `script_reference.md` (four rows, `merge_pr.sh` row), `WORKTREE_GUIDE.md` (Worktree Entry bullet), `docs/design.md` Sessions and roots (one sentence on the four worktree scripts) and its Change log row (1288 lines).

Helper contract: prints the physical main checkout git names for the logical grandparent of `<script_dir>` made physical; never reads the cwd or `~/.claude/agent-workspace-root`. Refuses (exit 1, nothing on stdout, one `ERROR: <name>: ...` line naming the directory, with "run the copy in the workspace's main checkout") when that directory is not the top level of its own git checkout (git's own first error line quoted), is inside another checkout, is a linked worktree whose main checkout git does not name (`registry_main_checkout_fallback`), or has a main checkout without `.agent/scripts/_worktree_helpers.sh`. `registry_require_root` follows in all four scripts.

Checkpoint instructions:
- F1: both suites updated, each still tests what it tested.
- F2: every remove refusal case has a real linked worktree on the path the script would act on (`<own>/worktrees/workspace/issue-workspace-3` for the non-git and plain-directory copies, `issue-workspace-4` under the `--separate-git-dir` worktree) and asserts directory, branch and `git worktree list` entry survive, plain and `--force`.
- F3: tested in both suites with the cwd in the main checkout; stated as intended in `script_reference.md` (`worktree_remove.sh` and `merge_pr.sh` rows) and `WORKTREE_GUIDE.md`.
- F4: `cd "$(dirname "$(dirname "$script_dir")")" && pwd -P`; tested with a symlinked `.agent/scripts` and a symlinked checkout path.
- F5: the design sentence is scoped to the four worktree scripts; Change log row added; `test_design_anchors.sh` run.
- F6: suites selected with `run_script_tests.sh -j 4 --files <changed files>` (the runner is at `.agent/scripts/tests/run_script_tests.sh`; no `--help`, its usage line lists `-j N` and `--files`).
- F7: follow-up list below, from a grep; none fixed.
- F8: `script_reference.md` names the `--workflow` files, `check_branch_updates.sh` and the adapter as read from the main checkout.
- F9: the reference says all four run `registry_require_root` after the root.
- F10: git's own error line is in the refusal; tested with a `.git` file naming a missing git dir.

Decisions not in the plan or checkpoint:
- `worktree_create.sh` called `$SCRIPT_DIR/adapter`, and the adapter takes its root from its own location, so from a worktree copy `create --type project` still read the worktree's empty registry (the new suite caught it). Its two adapter calls now use `$ROOT_DIR/.agent/scripts/adapter`, and `_pr_base.sh` (whose `pr_base_for` calls the adapter beside it) is sourced from `$ROOT_DIR/.agent/scripts/`. From the main checkout these are the same files. The adapter itself is unchanged (it is on the follow-up list). The package-worktree path through `_pr_base.sh` from a worktree copy has no test of its own here; `test_package_issue_loop.sh` and `test_ros2_colcon.sh` cover it from the main checkout and pass.
- The marker check is file existence in the main checkout, not a committed file (the existing suites keep the scripts untracked in their main checkout).

Follow-up list for the pull request text (from `grep -nE 'dirname "\$\(dirname "\$[A-Z_]*(SCRIPT_DIR|_DIR)"\)"|SCRIPT_DIR/\.\./\.\.'` and a grep for `worktree list --porcelain ... head -n1`; none fixed here; several only locate their own files):
- Same location root: `adapter:77`, `capture.sh:45`, `check_agents_md_budget.sh:19`, `dashboard.sh:28`, `discover_governance.sh:17`, `dispatch_phase.sh:603`, `fetch_pr_reviews.sh:21`, `generate_make_skills.sh:17`, `gh_create_issue.sh:93,128,195`, `gh_create_pr.sh:87,139`, `git_bug_setup.sh:21`, `lock.sh:15`, `unlock.sh:5`, `pr_status.sh:11`, `project_integration_audit.sh:209`, `project_setting.sh:81`, `register_project.sh:154`, `registration_verify.sh:74`, `update_roadmap.sh:97`, `user_tier_install.sh:159`; as a fallback after `git worktree list`: `register_session_root.sh:78`, `session_root.sh:77`, `sitrep_root.sh:200`, `skill_prefix.sh:57`, `sitrep_checks.sh:490`.
- `git worktree list --porcelain | head -n1` with no checks of its own: `merge_pr.sh:236`, `dispatch_phase.sh:162`, `register_session_root.sh:77`, `session_root.sh:76`, `sitrep_root.sh:199`, `skill_prefix.sh:56`.
- `dispatch_phase.sh:808` sources its own `_pr_base.sh` (adapter beside it).

Suites run (each on its own, final run after the last change to it):
- `test_worktree_main_root.sh`: `test_worktree_main_root: 131 passed, 0 failed`
- `test_worktree_create.sh`: `PASS: 112` / `FAIL: 0`
- `test_worktree_enter_stderr.sh`: `=== Results: 35 passed, 0 failed ===`
- `test_merge_pr.sh`: `=== Results: 181 passed, 0 failed ===`
- `test_script_tests_hook_scope.sh`: `test_script_tests_hook_scope: 374 passed, 0 failed`
- `test_design_anchors.sh`: `test_design_anchors: 82 passed, 0 failed`
- `test_skill_paths.sh`: `test_skill_paths: 212 passed, 0 failed`
- `run_script_tests.sh -j 4 --files <the 12 changed files>`: 57 suites selected, 56 passed (among them `test_worktree_remove.sh`, `test_project_registry.sh`, `test_user_tier_guard.sh`, `test_ros2_colcon.sh`, `test_precommit_hook_path.sh`, `test_merge_pr_skill.sh`, `test_package_issue_loop.sh`, `test_sitrep_root.sh`, `test_merge_pr_root_resolution.sh`, `test_adapter.sh`); `test_script_tests_hook_scope.sh` failed for the missing `ROOT_READERS` entry, fixed in `42e242b6` and rerun on its own (above). Every suite that names one of the five changed scripts was in the selection.
- The full pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-24 13:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-585 at `00a0130c`
**Base**: origin/main
**Depth**: Deep (reason: 969 changed lines in 15 files, including worktree_remove.sh, which deletes)
**Must-fix**: 1 | **Suggestions**: 4
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

Specialists: static analysis (shellcheck --severity=warning on the 10 changed scripts: clean), governance, plan drift, Claude adversarial (all five touched suites re-run: 131/0, 112/0, 35/0, 181/0, 374/0), cross-model Gemini (ran, complete) and Codex (ran, complete).

### Findings
- [x] (must-fix) `wt_main_root` silently returns the linked worktree itself when git's `--path-format=absolute --git-dir`/`--git-common-dir` calls fail (git older than 2.31, or any failure after `--show-toplevel` succeeded): `_registry_main_checkout_status` then prints `<own>\t0`, the same answer as a real main checkout, and the marker file exists in the copy, so the old wrong root comes back with no ERROR line (nested create; remove against the worktree). Refuse instead: when the answer is `$own`, confirm with git that `$own`'s git dir equals its common dir and refuse on any failure; add a case with a git shim that fails those calls. Found by the Claude adversarial pass and Codex, each reproduced with a shim — `.agent/scripts/_worktree_helpers.sh:101` (via `_project_registry.sh:788`)
- [x] (suggestion) The rewritten call sites `source "$ROOT_DIR/.agent/scripts/_pr_base.sh"` and the `worktree_env` adapter call (the `--layer` path) have no test as a worktree's copy; only the main checkout's run covers them (`test_package_issue_loop.sh`, `test_ros2_colcon.sh`) — `.agent/scripts/worktree_create.sh:845,1087`
- [x] (suggestion) The `merge_pr.sh` self-removal case starts in the main checkout; the usual call is from inside the worktree (merge_pr.sh `cd`s out itself). Start it from `$wt` too — `.agent/scripts/tests/test_merge_pr.sh:901`
- [x] (suggestion) The sourced `worktree_enter.sh` refusal check drops stderr and reads only the last stdout line; assert stdout is exactly `survived rc=1` and stderr has `ERROR:` — `.agent/scripts/tests/test_worktree_main_root.sh:369`
- [x] (suggestion) design.md Table 1 cites `worktree_enter.sh` 142-176 for the `--type` derivation, true on main and now 146-180 after this change; refresh (the create, remove and list citations there were already off on main) — `docs/design.md:552`

## Implementation
**Status**: complete
**When**: 2026-11-24 14:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-585 at `363b07b8`
**Addressed**: Local Review (Pre-Push) at `00a0130c` (2026-11-24 13:51 -05:00)
**Commits**: `eb6d309f` (F1), `d2d8cea9` (F4), `5106434f` (F3), `8a2b817d` (F5), `ab6e0871` (F2), `363b07b8` (F1 doc)

### Actions
- [x] F1 (must-fix): `wt_main_root` no longer takes the registry helper's "the folder itself" as "this is the main checkout". When that answer equals the folder, it asks git again with plain `rev-parse --git-dir` and `--git-common-dir` (git 2.5 on, relative answers made absolute from the folder, so CDPATH plays no part) and refuses, exit 1, nothing on stdout, one ERROR line, when a call fails ("cannot confirm that <own> is the main checkout of its repository (git: <git's first line>)"), when an answer is not a directory, or when the two differ ("<own> is a linked worktree (git dir X, common dir Y) whose main checkout could not be confirmed"). Could not tell is never yes. Plain calls rather than `--path-format=absolute`, so a git older than 2.31 still confirms a real main checkout. `_project_registry.sh` unchanged. Header comment and `script_reference.md` name the new refusal — `.agent/scripts/_worktree_helpers.sh:63`
  - Tests (`test_worktree_main_root.sh`): a git shim first on the sandbox PATH for these runs only, two modes: "old" fails `rev-parse --git-dir/--git-common-dir` only with `--path-format=absolute`, "all" fails every such call (the fixture checks each mode fails exactly those calls). Red run before the fix: `194 tests, 45 failed` (helper printed the worktree; create made a worktree nested under the copy's worktree; enter printed the nested path and the sourced enter returned 0; list and remove ran). After: the helper refuses for the linked worktree's copy in both modes with the expected message (git's shim line quoted in "all"); the main checkout's copy is still accepted in "old" and refused in "all". Each of the four scripts as the worktree's copy refuses in both modes (`refusal_case`): create makes no worktree and no branch; enter `--print-path` and sourced refuse; list refuses; remove and `remove --force` refuse with a real linked worktree on the path the defect would act on (`<worktree>/worktrees/workspace/issue-workspace-8`), whose folder, branch and git entry survive.
- [x] F2 (suggestion): new case in `test_ros2_colcon.sh` (`test_worktree_create_package_from_worktree_copy`): the existing package-worktree fixture with the scripts committed, `worktree_create.sh --layer l1 --package-repos pkg_a` run as a linked worktree's copy with that copy's own `_pr_base.sh` and `adapter` removed; asserts the package worktree lands under the registered project, `base=fakefox` from the pin (the main checkout's `_pr_base.sh`), `env.sh` written (the main checkout's adapter, `worktree_env`), and nothing made under the copy's worktree. A mutation check (pointing the source back at the copy's `_pr_base.sh`) was refused by the permission system and not run — `.agent/scripts/tests/test_ros2_colcon.sh`
- [x] F3 (suggestion): the `merge_pr.sh` self-removal case runs twice, cwd the main checkout and cwd inside the worktree; both pass — `.agent/scripts/tests/test_merge_pr.sh:881`
- [x] F4 (suggestion): the sourced `worktree_enter.sh` refusal asserts stdout is exactly `survived rc=1` and stderr has `ERROR:` — `.agent/scripts/tests/test_worktree_main_root.sh:369`
- [x] F5 (suggestion): Table 1 citations this change moved: `worktree_enter.sh` 142-176 to 146-180, and `worktree_list.sh` 171 to 175 (171 was right on main, contrary to the review's note, and this change moved it); Change log row added (1289 lines) — `docs/design.md:552`

Host directions followed (listed for the owner's veto): F1 fixed in `wt_main_root` only, `_project_registry.sh` untouched; F2 added as a short case because the existing fixture covered it; F5 corrects only citations this change moved.

For the pull request text:
- Table 1 citations already wrong on main, not fixed here: `worktree_create.sh` (`370-386` for the `--type` derivation, which on main is at 381-410; `427-431` for the `--layer`/`--package-repos` gating, on main at 419-452; `600-605`, `689-718`, `768-773`, `1294-1302` point at other code on main) and `worktree_remove.sh` `155-185` (on main the derivation and check are at 172-202). The `merge_pr.sh`, `dispatch_phase.sh`, `gh_create_pr.sh` and `_project_registry.sh` citations were not checked (this change does not touch those files).
- Follow-up, not done here: `_registry_main_checkout_status` (`_project_registry.sh`) reports a failed git call as `<root>\t0`, the same as a main checkout; its other callers may want that failure reported as such (a third status) rather than each caller confirming it.

Suites run (each on its own, after the last change):
- `test_worktree_main_root.sh`: `test_worktree_main_root: 199 passed, 0 failed`
- `test_merge_pr.sh`: `=== Results: 187 passed, 0 failed ===`
- `test_worktree_create.sh`: `PASS: 112` / `FAIL: 0`
- `test_worktree_remove.sh`: `test_worktree_remove: 138 passed, 0 failed`
- `test_worktree_enter_stderr.sh`: `=== Results: 35 passed, 0 failed ===`
- `test_project_registry.sh`: `=== Results: 425 passed, 0 failed ===`
- `test_design_anchors.sh`: `test_design_anchors: 82 passed, 0 failed`
- `test_skill_paths.sh`: `test_skill_paths: 212 passed, 0 failed`
- `test_script_tests_hook_scope.sh`: `test_script_tests_hook_scope: 374 passed, 0 failed`
- `test_ros2_colcon.sh`: `=== Results: 1209 passed, 0 failed, 0 skipped ===`
- `run_script_tests.sh -j 4 --files <the 6 changed files>`: `run_script_tests: all 57 suites passed in 300s` (among them `test_ros2_colcon.sh`, `test_package_issue_loop.sh`, `test_worktree_create.sh`)
- The full pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-24 14:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a5a07de4e76c3aa52, resume 1 of 3)
**Verdict**: changes-requested

**Branch**: feature/issue-585 at `3e739e87`
**Base**: origin/main
**Depth**: Deep (reason: whole-branch diff, 1240 changed lines in 16 files, including worktree_remove.sh, which deletes; fix round classified on the whole diff)
**Must-fix**: 1 | **Suggestions**: 0
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 1), not rising — fix and ship rather than another full round

Round 1 findings, all closed: F1 (`wt_main_root` confirms a folder that answers as its own main checkout with plain `rev-parse --git-dir`/`--git-common-dir` and refuses on any failure or difference; the shim tests prove the refusal for all four scripts, remove plain and `--force` with a real worktree on the defect's path, and that a real main checkout still passes with an old git); F2 (`--layer` case as a worktree's copy in `test_ros2_colcon.sh`); F3 (self-removal from inside the worktree); F4 (sourced-enter exact stdout and ERROR); F5 (Table 1 enter 146-180 and list 175, both checked; Change log row, 1289 lines).

Checked this round: shellcheck --severity=warning on the four changed scripts: clean; `test_merge_pr.sh`: 187 passed, 0 failed (both self-removal cases); `test_worktree_main_root.sh`: 199 passed, 0 failed (fresh adversarial run). Follow-up on `_registry_main_checkout_status` (a failed git call reported as the folder with the not-a-fallback flag): right to leave for a follow-up in the pull request text; `wt_main_root` no longer depends on it, and its other callers only read the registry for messages and lookups and delete nothing.

### Findings
- [x] (must-fix) An exported `GIT_DIR` (with or without `GIT_WORK_TREE`/`GIT_COMMON_DIR`) still gives a silent wrong root: `git -C "$own"` answers for `GIT_DIR`'s repository, so with `GIT_DIR=<main>/.git` or another repository's git dir, the copy in a linked worktree passes `--show-toplevel` (the cwd), `_registry_main_checkout_status` and the new confirm step (git dir equals common dir), and `wt_main_root` prints the worktree with exit 0, which is the original defect, silently. Reproduced in a sandbox by the adversarial pass; raised by Gemini in both rounds (dropped in round 1, reversed now). Run the helper's git calls, including the `registry_main_checkout*` calls, without `GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE` and `GIT_COMMON_DIR` (prior art: `_project_document_git` in `_project_registry.sh:1546`, `_bookkeeping.sh:58`), and add a case with `GIT_DIR` exported — `.agent/scripts/_worktree_helpers.sh:66`

## Implementation
**Status**: complete
**When**: 2026-11-24 14:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7f64e2a2e21cf19f, resume 1 of 3)

**Branch**: feature/issue-585 at `b0aa259d`
**Addressed**: Local Review (Pre-Push) at `3e739e87` (2026-11-24 14:15 -05:00)
**Commits**: `6dde7c80` (the fix and its tests), `b0aa259d` (Table 1 citation)

### Actions
- [x] (must-fix) An exported `GIT_DIR` gave a silent wrong root — `.agent/scripts/_worktree_helpers.sh:66`
  - Helper: every git call in `wt_main_root` runs through `_wt_git`, which is `env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_COMMON_DIR git "$@"`, the same body as `_project_document_git`. That covers `--show-toplevel`, its error re-run, and the confirm step's `--git-dir`/`--git-common-dir` and their error re-run. The `registry_main_checkout_fallback` and `registry_main_checkout` calls run in a subshell that unsets the same four (a test plus a command substitution), because `env -u` cannot run a shell function. The caller's environment is unchanged after the helper returns (tested). `_project_registry.sh` is not edited.
  - The four scripts' own git calls: with the helper fixed, a rerun showed `worktree_create.sh` still followed an exported `GIT_DIR` to an unrelated repository. It made a worktree of that repository (`worktrees/workspace/issue-unrelated-12`, its branch in that repository). `worktree_list.sh` listed that repository's worktrees, and `worktree_remove.sh` would act through the same calls. So `worktree_create.sh`, `worktree_list.sh` and `worktree_remove.sh` now `unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR` before the root line. Each runs as its own process, so this changes nothing outside it, and it is one line per script against a call-by-call `env -u` in dozens of places. I chose this over refusing when `GIT_DIR` names another repository: a refusal would still let a `GIT_DIR` naming the root's own repository steer the `git -C <project repo>` calls of a project worktree to the workspace. `worktree_enter.sh` is sourced, so unsetting there would change the caller's shell, and it is left as is: its own git calls (`rev-parse --show-toplevel` as a fallback when the issue's worktree is not found, the `origin` slug for the title, the branch name after the cd) only read, and none creates or removes anything.
  - Red run (both fixes absent): `test_worktree_main_root: 222 passed, 23 failed`. For both GIT_DIR values the helper printed `<ws>/worktrees/workspace/issue-workspace-7`. Create made its worktree nested under the copy's worktree. Enter printed the nested path. With the main checkout's GIT_DIR, remove exited 0 having deleted the nested worktree `issue-workspace-8`. The unrelated repository's refs and worktrees changed. With the helper fixed and the scripts not yet: 6 failed, all in the unrelated-repository case (as above). After both: `245 passed, 0 failed`.
  - Tests (`test_worktree_main_root.sh`): GIT_DIR is exported inside each run's own subshell only (`use_test_git_dir`, which refuses a path outside the sandbox), set first to the main checkout's git dir and then to an unrelated sandbox repository's. Checked for each: the helper from a linked worktree's copy prints the main checkout, exit 0, empty stderr, and the caller's GIT_DIR is kept. Create from the copy puts the worktree under the main checkout, listed in its repository, with nothing nested. Enter `--print-path` finds it. List shows it and nothing of the unrelated repository. Remove for the nested path's issue, plain and `--force`, does not act: the nested worktree's folder, its branch and git's entry for it survive. Remove from the copy deletes the main checkout's worktree. The unrelated repository's branches and worktrees are unchanged.
- Consequence: the new `unset` block moved `worktree_list.sh`'s workspace-path check from line 175 to 182. Table 1 and this change's Change log row now say 182 (still 1289 lines). The create and remove citations were already off on main and stay on the pull-request list.

Host direction followed (listed for the owner's veto): the helper's own calls, including the `registry_main_checkout*` calls, run with the four unset, through the `_project_document_git` / `_bookkeeping.sh` `env -u` idiom; `_project_registry.sh` is not edited.

Suites run (each on its own, after the last change):
- `test_worktree_main_root.sh`: `test_worktree_main_root: 245 passed, 0 failed`
- `test_worktree_create.sh`: `PASS: 112` / `FAIL: 0`
- `test_worktree_remove.sh`: `test_worktree_remove: 138 passed, 0 failed`
- `test_worktree_enter_stderr.sh`: `=== Results: 35 passed, 0 failed ===`
- `test_merge_pr.sh`: `=== Results: 187 passed, 0 failed ===`
- `test_design_anchors.sh`: `test_design_anchors: 82 passed, 0 failed`
- `run_script_tests.sh -j 4 --files <the 6 changed files>`: `run_script_tests: all 57 suites passed in 349s`
- The full pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-24 14:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a5a07de4e76c3aa52, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-585 at `a4c3cea7`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Cross-model: skipped (round-3 convergence check, per handoff). Scope: the round 2 finding and the fix diff 41e5965b..a4c3cea7.

Round 2 finding closed: every git call in `wt_main_root` runs through `_wt_git` (the four variables unset, as `_project_document_git` does) and the two registry calls in a subshell with them unset; the caller's `GIT_DIR` is unchanged on return (tested). `worktree_create.sh`, `worktree_list.sh` and `worktree_remove.sh` unset the four before their root line; no git call precedes it in any of the three (checked), so every later git call, the sourced helpers' and the adapter's included, acts on the directory it names. Right for a git hook: a hook's `GIT_DIR` names the hook's repository, and these scripts act on the workspace found from their location; a commit hook's `GIT_INDEX_FILE` reaching `git worktree add` would be worse than ignored. No caller in the repository sets one of the four for these scripts (grep; the two suites that set one run other tools). `worktree_enter.sh` left alone is safe: it is sourced, so an `unset` would change the caller's shell; its root comes from the helper, and its own git calls only read. Tests: with `GIT_DIR` exported to the main checkout's git dir and to an unrelated repository's, the copy makes, finds, lists and removes in the main checkout only, the unrelated repository's refs and worktrees are unchanged, and remove plain and `--force` of the nested path's issue exits non-zero with the real worktree there kept (folder, branch, git's entry). Design Table 1 `worktree_list.sh` 182 checked; design.md 1289 lines, as the row says.

Run this round: shellcheck --severity=warning on the four changed scripts: clean; `test_worktree_main_root.sh` 245 passed, 0 failed; `test_worktree_remove.sh` 138 passed, 0 failed; `test_worktree_create.sh` PASS 112, FAIL 0.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-11-24 14:34 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 3 of the pre-push review approved with nothing open, Ship: recommended; the host's full pre-commit pass over the changed files passed, every hook, no SKIP, on the code at a4c3cea7, run beside the round 3 review, which added a record commit only)
**After**: publish
**Decision**: publish

Three pre-push rounds: round 1 found 1 must-fix (a failed git call read as "is the main checkout") and 4 suggestions; round 2 found 1 must-fix (an exported GIT_DIR); round 3 (a convergence check, no cross-model reviewers) found both closed and nothing new. Gemini and Codex ran in rounds 1 and 2. Main was merged in twice (pull requests 603 and 604), with no conflict.

## Local Review
**Status**: complete
**When**: 2026-11-24 14:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #609 at `95cc260`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 1

Codex ran (EXIT=0, review complete) on the title, URL and diff only, work-plan files left out. It returned one must-fix: a workspace worktree made outside the main checkout's folder is refused by the `registry_require_root` guard when its copies are run from inside it. Judged by the lead: this refusal is deliberate and named in the pull request text. A sandbox run confirmed it is a clear refusal: `worktree_list.sh` and `worktree_remove.sh` each print one `ERROR: refusing to run: ...` line and exit 1, and the worktree and its git entry survive. By the owner's rule (a clear refusal of an unusual input is fine) it is not a must-fix. Kept as a suggestion only the test gap Codex named: the suite runs only the helper from that worktree, not the scripts.

### Findings
- [ ] (suggestion) Add a check that the four scripts, run from inside a workspace worktree outside the main checkout, refuse with the guard's message, and that remove deletes nothing (the suite runs only `wt_main_root` there) — `.agent/scripts/tests/test_worktree_main_root.sh:194`

## Integrated Review
**Status**: complete
**When**: 2026-11-24 14:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #609 at `95cc260`
**Sources**: 3 (Local Review (Pre-Push) round 3 @ `a4c3cea7` (covers 95cc260 via bookkeeping), Local Review (Codex cold read) @ `95cc260`, CI rollup); no hosted review and no comment on the pull request; no Copilot review requested
**Cross-source confirmations**: 0
**CI**: pending (Validate Documentation: pass x2; Validate Adapter Contract: pass x2; Lint (pre-commit): pending x2; repos-manifest tests Python 3.10: pending x2; repos-manifest tests Python 3.14: pending x2)

Pre-push rounds 1 and 2 (`00a0130c`, `3e739e87`) are stale for this head and every finding in them is ticked (fixed); round 3 approved with nothing open. The only open finding at this head is the cold read's suggestion.

Ruling on the cold read's suggestion: valid, not a must-fix. The refusal it wants tested is the existing `registry_require_root` guard (`_project_registry.sh:727`), which each of the four scripts runs right after `wt_main_root` and before any registry read, cd, git call or delete (`worktree_remove.sh:145,153`). Both halves are already tested: `test_worktree_main_root.sh:194` checks the helper prints the main checkout for a worktree outside the worktrees folder, and `test_user_tier_guard.sh` runs all four scripts (remove with `--force`) with a cwd outside the workspace and checks each refuses with "refusing to run". The reviewer also ran the end-to-end case by hand: clear refusal, nothing deleted. Missing is only the end-to-end pin of a behaviour this pull request changes (before it, the copy took the outside worktree as root and acted there). The test is short (the fixture at line 194 exists), so it may go in a short fix round or a follow-up; the box stays open for the owner's merge question.

Rulings on "Not fixed here, by decision", each may stay a listed limit:
- Other scripts that take their root from their location, and `merge_pr.sh`, `dispatch_phase.sh` and four others reading the first `git worktree list` line: outside issue 585's scope (its four worktree scripts); the first-line reads are right in an ordinary linked worktree and wrong only for a `--separate-git-dir` layout. No open issue tracks the list, so it is lost at merge unless one is opened (the owner's call at the merge question).
- `_registry_main_checkout_status` reporting a failed git call as a main checkout: `wt_main_root` no longer depends on it; its other callers only read for messages and lookups and delete nothing.
- A project repository carrying its own copy of the scripts: not a supported way to get them; acting on that copy's own main checkout is consistent.
- A workspace worktree made by hand outside the worktrees folder: a clear refusal of an unusual layout, by the owner's rule fine; the scripts never make one (a Claude Code native worktree under `.claude/worktrees/` is inside the main checkout and passes the guard).
- Table 1 citations already wrong on main: documentation drift that predates this change and is named; like the first item, no issue tracks it.
- The Makefile case: issue 239 is open and is that case.

Pull request text checked against the branch (counts, the 100-failure red run, 245 checks, the six first-line readers, the script list, the remove-script ordering, the design.md citations): right, except
- "its history row": this change adds two Change log rows (`docs/design.md`, the 1288 and 1289 rows), not one.
- The Review section predates the Codex cold read after publishing (approved, no must-fix after the lead's ruling, one suggestion); add it before the merge question.
- The Tests bullet names only the new suite; five existing suites changed too (`test_merge_pr.sh`, `test_ros2_colcon.sh`, `test_worktree_create.sh`, `test_worktree_enter_stderr.sh`, `test_script_tests_hook_scope.sh`). An omission, not a wrong statement.

### Findings
- [x] (suggestion, Local Review (Codex cold read) @ `95cc260`) Add a check that the four scripts, run as the copy inside a workspace worktree outside the main checkout's worktrees folder with the cwd there, refuse with the guard's "refusing to run" message, and that `worktree_remove.sh` plain and `--force` deletes nothing (a real worktree on the path it would act on survives, folder, branch and git entry); the suite now runs only `wt_main_root` there. Not a merge blocker: the guard and the helper's answer are each tested and the reviewer verified the composition by hand; fix now or defer at the owner's merge question — `.agent/scripts/tests/test_worktree_main_root.sh:194` (deferred: deferred by the owner at the findings checkpoint 2026-11-24 ("Merge when CI is green", with F1 carried to a follow-up))

### False positives
- (Codex cold read, raised as must-fix, already ruled by the lead) A workspace worktree outside the main checkout's worktrees folder is refused when its copies run from inside it — a deliberate, clear refusal by the existing guard (one ERROR line, exit 1, nothing deleted), named in the pull request text; not an ordinary layout, since `worktree_create.sh` never makes one.

## Checkpoint
**Status**: complete
**When**: 2026-11-24 14:39 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner's answer in the dialog, to "How do you want pull request 609 merged, with F1 carried to a follow-up?": "Merge when CI is green (Recommended)". The option read: merge as soon as all checks pass, carrying F1; if CI is not green by about 14:55 nothing merges and it stays parked for the next session. He did not choose "Merge now, skip the CI wait", so no relaxing flag is passed to merge_pr.sh. F1 is the open suggestion of the Integrated Review at 610bdd96: no automated test runs the four scripts themselves from a workspace worktree made by hand outside the main checkout's worktrees folder; deferred to a follow-up. The dialog showed: the plan reviewed first; three pre-push rounds with two must-fix, both fixed; the Codex cold read approved with no must-fix; Gemini and Codex in rounds 1 and 2, Copilot not requested; the new suite of 245 checks committed failing first, and the green local full pass; CI with 2 of 5 checks passed and 3 running; about 25 other scripts with the same root line listed in the pull request text with no issue yet. The cold read ran for this pull request, so step 9a has nothing to route.

## Checkpoint
**Status**: complete
**When**: 2026-11-24 14:51 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the owner's merge answer was "Merge when CI is green", with "if CI is not green by about 14:55, nothing merges and it stays parked"; CI is not green, so nothing merges, and address is the one answer the host may give at findings)
**After**: findings
**Decision**: address

CI failed on the pushed head 95cc2606: the check "Lint (pre-commit)" failed in both runs, in the script test hook, 1 suite of 57:

    --- run_script_tests: test_worktree_main_root.sh FAILED, exit 1
    FAIL: git fails: carries git's own line, naming the missing git dir: want [<sandbox>/no-such-gitdir] in [ERROR: test.sh: <sandbox>/...

Every other case of that suite passed there, and the other four checks passed. The same suite passes on this machine (245 passed, 0 failed) and passed in the host's full pre-commit pass, so the case depends on the wording of git's own error line, which differs with the git version on the CI runner. The finding for the fix pass: the case "git fails: carries git's own line" must not depend on one git version's wording. Read the failing job's log for the line git printed there (gh run view 45471664824 --job 138720936298 --log-failed), then assert what holds on every version (the refusal quotes a non-empty line from git; exit 1; nothing on stdout), or make the helper's message carry what the test needs without relying on git's text. Then check the rest of the suite for other assertions on git's wording. The owner's deferred box (the missing end-to-end test of the outside-worktree refusal) stays deferred. After the fix: push, the PR-mode re-review, triage, CI, and the merge question to the owner again; his answer of today does not carry over.

## Implementation
**Status**: complete
**When**: 2026-11-30 12:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #609 at `2ca52a7a`
**Addressed**: CI "Lint (pre-commit)" failure at `95cc2606` (Checkpoint 2026-11-24 14:51 -05:00); Integrated Review at `95cc260` (2026-11-24 14:38 -05:00), its one box already deferred by the owner
**Commits**: 4f0601d7 (merge of origin/main), c0ff385b, 2ca52a7a

### Actions
- [x] Merged origin/main (177 commits) into the branch. Two conflicts, both sides kept: `.agent/knowledge/script_reference.md` (the four worktree-script rows: main's text, with its `distro=`/`session_distro` clauses, then this branch's root sentences; the enter row joins main's distro refusal and this branch's root clause) and `docs/design.md` (Change log: main's #498 and #503 rows first, then this branch's two #585 rows, then one "Main merged" row as the file's earlier merges did, count 1330). The Table 1 citations this branch refreshed (enter 146-180, list 182) still hold in the merged scripts — `4f0601d7`
- [x] CI failure in `test_worktree_main_root.sh`, "git fails: carries git's own line": the runner's git printed `fatal: gitfile does not point to a valid repository: <sandbox>/broken/.git` (it names the .git file; git 2.43 here names the missing git dir). The case, and "not a git checkout: carries git's own line" (which asserted `fatal: not a git repository`, git's wording and locale-dependent), now ask the same git for its line for that folder and check the refusal quotes it as `(git: <line>)`, failing if git prints none; each also checks the helper's own "is not a git checkout". No other assertion in the suite, or in the five other suites this branch changed, rests on git's wording (the `fatal:` texts there are the tests' own stubs and shims) — `.agent/scripts/tests/test_worktree_main_root.sh:310` — `c0ff385b`
- [x] After the merge, `test_ros2_colcon.sh`'s issue 585 case (create as a linked worktree's copy, --layer) failed, 5 checks: main's new `resolve_session_distro` called the copy's own `$SCRIPT_DIR/adapter`, against this branch's rule that every adapter call in create goes to the main checkout's. Now `$ROOT_DIR/.agent/scripts/adapter` — `.agent/scripts/worktree_create.sh:592` — `2ca52a7a`
- [x] (suggestion) End-to-end test of the four scripts refusing from a workspace worktree outside the main checkout's worktrees folder — `.agent/scripts/tests/test_worktree_main_root.sh:194` (deferred: by the owner at the findings checkpoint 2026-11-24; not done here)

### Noticed on main, left
- `worktree_enter.sh:327,329` (main's distro comparison, ADR-0024) call the copy's own `$SCRIPT_DIR/adapter`. Run as a linked worktree's copy, that adapter reads the worktree's registry, which is empty, so for a package worktree the comparison is skipped with a "could not be read" note instead of being made. No suite covers it, so it is left by the handoff's rule; the same one-line change as in create would fix it.

### Tests
Each run on its own, on the final tree `2ca52a7a`: test_worktree_main_root: 246 passed, 0 failed; test_ros2_colcon: 1333 passed, 0 failed, 0 skipped (5 failed before `2ca52a7a`); test_worktree_create: PASS 113, FAIL 0; test_worktree_remove: 138 passed, 0 failed; test_worktree_enter_stderr: 35 passed, 0 failed; test_merge_pr: 187 passed, 0 failed; test_merge_pr_gate: 213 passed, 0 failed; test_merge_pr_root_resolution: 6 passed, 0 failed; test_merge_pr_skill: 132 passed, 0 failed; test_script_tests_hook_scope: 382 passed, 0 failed; test_skill_paths: 261 passed, 0 failed; test_dispatch_phase: 244 passed, 0 failed; test_issue_review_entry: 6 passed, 0 failed; test_package_issue_loop: 228 passed, 0 failed; test_plan_correlation: 18 passed, 0 failed; test_precommit_hook_path: 19 passed, 0 failed; test_project_registry: 423 passed, 0 failed; test_records_write_gate: 68 passed, 0 failed; test_review_code_convergence: 54 passed, 0 failed; test_sitrep_checks: 301 passed, 0 failed; test_sitrep_root: 82 passed, 0 failed; test_triage_reviews_integration: 70 passed, 0 failed; test_user_tier_guard: 64 passed, 0 failed; test_user_tier_install: 276 passed, 0 failed; test_validate_workspace_stale: 126 passed, 0 failed. Commits made with SKIP=validate-script-tests; the full pre-commit pass is left to the host. Not pushed.

## Local Review
**Status**: complete
**When**: 2026-11-30 12:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #609 at `d9c0d5c`
**Depth**: Deep (reason: whole diff 16 files, +1523 -35, the four worktree scripts; PR-mode round 2, the fix pass after the CI failure and the merge of main, full specialists with cross-model)
**Must-fix**: 1 | **Suggestions**: 1

Scope: the fix pass since `95cc260` (merge 4f0601d7, c0ff385b, 2ca52a7a) and the merge's seams in the four scripts and `_worktree_helpers.sh`. Checked: c0ff385b is sound (the expected line comes from the same git, same path, GIT_* unset as `_wt_git` does; an empty line fails the case; holds on any git version and locale); 2ca52a7a is right (`--from "$CALLER_DIR"` passes the main checkout's adapter guard for every caller create's own guard lets through); the merged manifest `distro=` field in the helpers is consistent; the Table 1 citations (enter 146-180, list 182) still hold; the merged `script_reference.md` rows read right except the enter row, which with the must-fix below describes a check the copy does not make. Main's merge brought exactly one other `$SCRIPT_DIR`-relative call into the four scripts besides create's (fixed): enter 327 and 329. The create hints and the `framework_config.sh`/`detect_cli_env.sh` sourcing on `$SCRIPT_DIR` predate the merge, read no registry and are untouched by this PR.

Ruling on enter 327/329: must-fix for this pull request. It is the defect class the PR exists to remove (a copy's call reading the copy's empty `.agent/projects.local`), newly reachable after the merge, in one of the four scripts the PR names; `script_reference.md:20` now promises the comparison and the root rule for enter as a copy. Confirmed by a run: from this worktree the copy's adapter answers `session_distro --project gz4d` with "project 'gz4d' is not registered in <worktree>/.agent/projects.local", exit 1; when `$PWD` is outside the worktree the copy's adapter guard refuses first. So entering a `distro=` package worktree from a linked worktree's copy always prints the "could not be read" note quoting that misleading message, and the exit-3 refusal of a distro mismatch can never fire: the safety check ADR-0024 adds is lost, not just noisy. The fix is the same one-line change as create's on both lines, plus a test (no suite enters a `distro=` worktree as a linked copy; `test_ros2_colcon.sh:4224` runs the main sandbox copy only). Found independently by the Claude adversarial pass, Codex and Gemini.

Cross-model: Gemini ran (EXIT=0, complete), Codex ran (EXIT=0, complete). Dropped by the lead: Codex's "external worktree rejected by the guard" (ruled a deliberate refusal at the cold read; the owner deferred its test box on 2026-11-24); Gemini's GIT_* inheritance in sourced enter (ruled at pre-push round 3; enter's calls only read); Gemini's `set -e`/pipefail note (no caller runs it unguarded); Gemini's plan-order note (reviewed in earlier rounds). Kept from Gemini, as a suggestion: the empty-`main` `cd ""` case. Not reachable today (`registry_main_checkout` always prints a non-empty path), but bash's `cd ""` succeeds in the cwd, so the existing `[ -z "$main" ]` refusal at line 128 can never fire.

Run this round: shellcheck --severity=warning on the five changed scripts and the new suite: clean; `test_worktree_main_root.sh` 246 passed, 0 failed; `test_ros2_colcon.sh` 1333 passed, 0 failed, 0 skipped. CI on `d9c0d5c`: Validate Documentation passed x2, the other checks pending at review time.

### Findings
- [x] (must-fix) Enter's distro comparison calls the copy's own adapter; as a linked worktree's copy it reads the worktree's empty registry, prints a misleading "could not be read" note and never refuses a distro mismatch (exit 3). Use `$ROOT_DIR/.agent/scripts/adapter` on both lines, add a case entering a `distro=` package worktree with a conflicting distro through a linked worktree's copy (expects exit 3), and name the main checkout's adapter in the enter row of `script_reference.md:20` — `.agent/scripts/worktree_enter.sh:327`
- [x] (suggestion) Guard the empty case before resolving: `main="$(cd "$main" ...)"` turns an empty `main` into the cwd (bash `cd ""` succeeds), so the `[ -z "$main" ]` refusal below can never fire; `[ -n "$main" ] &&` before the `cd` keeps the fail-closed intent — `.agent/scripts/_worktree_helpers.sh:98`

## Implementation
**Status**: complete
**When**: 2026-11-30 13:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a2ce32be228241fca, resume 1 of 3)

**PR**: #609 at `e7255952`
**Addressed**: Local Review at `d9c0d5c` (2026-11-30 12:59 -05:00)
**Commits**: 7e5ba6f1, e7255952

### Actions
- [x] (must-fix) Enter's distro comparison called the copy's own adapter: both calls now use `$ROOT_DIR/.agent/scripts/adapter`, as create does. New case in `test_ros2_colcon.sh` ("worktree_enter.sh as a linked worktree's copy refuses another distro (exit 3) and enters from the recorded one, through the main checkout's adapter", in `test_tool_worktree_create_records_distro`): through a linked worktree's copy, entering the `distro=fakefox2` worktree from `<root>/fakefox` is refused with exit 3 and no "could not be read" note, and from `<root>/fakefox2` it is entered with nothing on stderr. Before the fix it failed, 4 checks (exit 0 and the note). The enter row of `script_reference.md` now names the main checkout's adapter for `session_distro` — `.agent/scripts/worktree_enter.sh:330` — `7e5ba6f1`
- [x] (suggestion) `wt_main_root` now runs `cd` only on a non-empty `registry_main_checkout` answer, so the "(unknown) holds no _worktree_helpers.sh" refusal can fire. New case in `test_worktree_main_root.sh`, "main checkout answered empty": `registry_main_checkout` is stubbed to print nothing and the run starts from another workspace's main checkout; it is refused with exit 1 and nothing on stdout. Before the guard it printed the other workspace (4 failed). The same `cd "$x"` shape at line 88 (`top`, from a `rev-parse --show-toplevel` that succeeded) is left alone, since git prints a path there — `.agent/scripts/_worktree_helpers.sh:98` — `e7255952`
- [x] (owner-deferred, earlier review) End-to-end test of the four scripts refusing from a workspace worktree outside the main checkout's worktrees folder: still deferred, not done here

### Tests
Each run on its own, on `e7255952`: test_worktree_main_root: 250 passed, 0 failed; test_ros2_colcon: 1338 passed, 0 failed, 0 skipped; test_worktree_enter_stderr: 35 passed, 0 failed; test_worktree_create: PASS 113, FAIL 0; test_worktree_remove: 138 passed, 0 failed; test_skill_paths: 261 passed, 0 failed; test_dispatch_phase: 244 passed, 0 failed; test_issue_review_entry: 6 passed, 0 failed; test_merge_pr: 187 passed, 0 failed; test_merge_pr_gate: 213 passed, 0 failed; test_merge_pr_skill: 132 passed, 0 failed; test_plan_correlation: 18 passed, 0 failed; test_precommit_hook_path: 19 passed, 0 failed; test_project_registry: 423 passed, 0 failed; test_review_code_convergence: 54 passed, 0 failed; test_sitrep_checks: 301 passed, 0 failed; test_triage_reviews_integration: 70 passed, 0 failed; test_user_tier_guard: 64 passed, 0 failed. Commits made with SKIP=validate-script-tests; the full pre-commit pass is left to the host. Not pushed.

## Local Review
**Status**: complete
**When**: 2026-11-30 13:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ad2ae3753e89fcfbc, resume 1 of 3)
**Verdict**: approved

**PR**: #609 at `7435374` (code head `e725595`)
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Cross-model: skipped (round-3 convergence check, per handoff). Scope: the round 2 findings (Local Review at `d9c0d5c`) and the fix diff d9c0d5c1..e7255952 (7e5ba6f1, e7255952).

Round 2 must-fix closed: both `session_distro` calls in `worktree_enter.sh` (330, 332) now go to `$ROOT_DIR/.agent/scripts/adapter`, and `ROOT_DIR` is the `wt_main_root` answer set at line 34, before them. No `$SCRIPT_DIR`-relative adapter call is left in the four scripts (grep). The new `test_ros2_colcon.sh` case runs the copy inside a real linked worktree of the sandbox. Its fixture checks that the copy has its own adapter and no `.agent/projects.local`, so only the main checkout's registry can answer. It checks a mismatch is refused (exit 3, the recorded distro named, no "could not be read" note) and that the recorded distro is entered with nothing on stderr. The `script_reference.md` enter row names the main checkout's adapter, as the code does.

Round 2 suggestion closed: `wt_main_root:99` runs `cd` only on a non-empty answer, so an empty `registry_main_checkout` answer reaches the "(unknown) holds no _worktree_helpers.sh" refusal. The new case stubs the function to print nothing and runs it from another workspace's main checkout. It is refused, exit 1, nothing on stdout. Before the guard, the cwd would have been printed.

Ruling on line 88 (`top`, same `cd` shape, left): leaving it is right, no finding. `top` comes from a `rev-parse --show-toplevel` that exited 0. Current git refuses outside a work tree, and in a work tree it prints the top level. If an old git printed nothing there, the empty answer becomes the cwd, and the very next check refuses unless the cwd is `<own>` itself. So the only way through is a bare repository that holds the workspace scripts and is also the cwd, which is not a layout anyone has.

Run this round: shellcheck --severity=warning on `worktree_enter.sh`, `_worktree_helpers.sh` and the two changed suites: clean; `test_worktree_main_root.sh` 250 passed, 0 failed; `test_ros2_colcon.sh` 1338 passed, 0 failed, 0 skipped (the new issue 585 enter case among them). CI on `7435374` at 13:13: Validate Documentation pass, Validate Adapter Contract pass; Lint (pre-commit) and the two repos-manifest runs pending.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-11-30 13:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #609 at `7435374`
**Sources**: 4 (Local Review round 3 convergence @ `7435374` (code head `e725595`); Local Review PR-mode round 2 @ `d9c0d5c` (stale for this head, both findings fixed and verified by round 3); the Checkpoint of 2026-11-24 14:51 (CI failure at `95cc2606`, sent back as a finding); CI rollup); no hosted review and no comment on the pull request; no Copilot review requested
**Cross-source confirmations**: 0
**CI**: pending (Validate Documentation: pass; Validate Adapter Contract: pass; Lint (pre-commit): pending; repos-manifest tests Python 3.10: pending; repos-manifest tests Python 3.14: pending; read 13:14)

Since the Integrated Review at `95cc260` (2026-11-24 14:38): CI's "Lint (pre-commit)" failed at `95cc2606` on one case of `test_worktree_main_root.sh` that asserted git's own error wording, which differs by git version. Fixed in `c0ff385b`: the two cases now ask the same git for its line and check the refusal quotes it. The fix pass also merged main (`4f0601d7`, two conflicts, both sides kept) and, in `2ca52a7a`, pointed main's new `resolve_session_distro` call in `worktree_create.sh` at the main checkout's adapter. PR-mode round 2 at `d9c0d5c` (Claude specialists, Gemini and Codex) found one must-fix, raised by all three: `worktree_enter.sh`'s distro comparison, brought in by the merge, called the copy's own adapter, so from a linked worktree's copy a distro mismatch was never refused (exit 3). It also found one suggestion: an empty `registry_main_checkout` answer became the cwd, so the empty-answer refusal could not fire. Both fixed (`7e5ba6f1`, `e7255952`) with a test each that failed first; round 3 confirmed both closed and found nothing new (`test_worktree_main_root.sh` 250 passed, `test_ros2_colcon.sh` 1338 passed, shellcheck clean).

The `sources` helper lists the cold-read Local Review at `95cc260` as stale with 1 open box: that is the end-to-end outside-worktree refusal test, which the owner deferred to a follow-up on 2026-11-24. It stays deferred and is not reopened (recorded ticked below with its deferral). No issue tracks that follow-up yet; `gh issue list` shows none.

Pull request text checked against the branch at `7435374` (the body was revised after the previous triage: the Review section now has the cold read, and the Tests bullet names the five existing suites). It still needs:
- "with its two history rows": the `docs/design.md` Change log now has three rows for issue 585 (1288, 1289, and the 2026-11-30 merge row, 1330).
- "a new suite, `test_worktree_main_root.sh` (245 checks)": it has 250 now (the git-wording rewrite and the empty-answer case).
- "From a worktree's copy, `worktree_create.sh` now runs the main checkout's project adapter": `worktree_enter.sh` now does too, for the `session_distro` comparison (`worktree_enter.sh:330,332`). The create bullet should also mention main's `resolve_session_distro` call it now routes there.
- The Review section stops at the cold read. Missing: the CI failure on git's wording and its fix, the merge of main, PR-mode round 2 (1 must-fix found by Claude, Gemini and Codex, 1 suggestion, both fixed with tests that failed first) and round 3 (approved, nothing open).
- "Open, small" should say the owner deferred the end-to-end refusal test to a follow-up (2026-11-24), and name the issue once one is opened.
Checked and still right: the Table 1 citations (enter 146-180, list 182) hold at `7435374`; no `$SCRIPT_DIR`-relative adapter call is left in the four scripts (round 3 grep); the refusal list, the remove-script ordering and the "Not fixed here" list match the code. The "Not fixed here" items (the other scripts and first-line readers, the Table 1 citations already wrong on main) still have no tracking issue, as at the previous triage.

### Findings
- [x] (suggestion, Local Review (Codex cold read) @ `95cc260`) End-to-end test of the four scripts refusing from a workspace worktree outside the main checkout's worktrees folder, with `worktree_remove.sh` deleting nothing — `.agent/scripts/tests/test_worktree_main_root.sh:194` (deferred: by the owner at the findings checkpoint 2026-11-24, carried to a follow-up; not reopened)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:32 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: address

The owner's answer in the dialog, to "How should pull request 609 get merged?": "Update, local pass, merge (Recommended)". The option read: "An agent merges main in and resolves the conflict; a narrow review checks only that merge; I run the full local test pass on the result (about 4 minutes); if all clean I merge at once, skipping the CI wait for this merge on your word. This is the route you chose for issue 550. Undo: revert the merge commit on main."

So: the finding for this fix pass is that pull request 609 conflicts with main (GitHub: CONFLICTING; the branch is 22 commits behind origin/main), with reviews clean and CI green on 7435374f (all five jobs passed). The pass merges origin/main and resolves the conflict keeping both sides. Then a narrow PR-mode review of that merge only, triage, and the host's full pre-commit pass on the merged head. If all of that is clean, his answer here is his merge answer for that head, with the CI wait skipped on his word for this merge (merge_pr.sh --no-wait); if anything is not clean, or main conflicts again before the merge, it returns to him. The dialog showed: today's two rounds (1 must-fix found by Claude, Gemini and Codex, 1 suggestion, both fixed with tests that failed first; round 3 approved, nothing open); CI all passed; the deferred end-to-end refusal test of 2026-11-24 with no issue yet; Gemini and Codex ran, Copilot not requested.

## Implementation
**Status**: complete
**When**: 2026-11-30 13:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a2ce32be228241fca, resume 2 of 3)

**PR**: #609 at `a001d481`
**Addressed**: merge conflict with main at `7435374f` (Checkpoint 2026-11-30 13:32 -05:00, After: merge, Decision: address)
**Commits**: a001d481 (merge of origin/main, 22 commits)

### Actions
- [x] Merged origin/main (`f1d007d4`). One file conflicted, `docs/design.md` (Change log). Both sides kept with no rewording: main's two rows (#615 at 1300 and 1328) as they are, then this branch's three rows. Rows 1288 and 1289 keep their counts, which are the branch file's length after each change, as the file's rule says. The branch's own merge row says "this row's count is the merged file's", so its count moves from 1330 to 1333, the length of the file as now merged. No new merge row was added. No other file conflicted — `docs/design.md:1279`
- [x] Seams: main changed none of the four worktree scripts or `_worktree_helpers.sh` (`git diff` merge-base..origin/main), so it brought no new call to the copy's own `$SCRIPT_DIR` adapter and no copy-relative registry read; no test or fix was needed. Main's one change to `_project_registry.sh`, which the helper sources, is the `registration.conf` `manifest` grammar (`git-repo` added), and the helper calls nothing of it. The Table 1 citations (enter 146-180, list 182) still hold, since the scripts are unchanged

### Noticed on main, left
- Nothing new in scope. Main's changes are in `register_project.sh`, `register_session_root.sh` and their suites, `test_adapter.sh`, `test_ros2_colcon.sh` (+60, the git-form manifest cases) and `test_skill_paths.sh`.

### Tests
Each run on its own, on `a001d481`: test_worktree_main_root: 250 passed, 0 failed; test_ros2_colcon: 1360 passed, 0 failed, 0 skipped; test_worktree_create: PASS 113, FAIL 0; test_worktree_remove: 138 passed, 0 failed; test_worktree_enter_stderr: 35 passed, 0 failed; test_skill_paths: 263 passed, 0 failed; test_project_registry: 423 passed, 0 failed; test_user_tier_guard: 64 passed, 0 failed; plus the suites naming `design.md`: test_design_anchors: 82 passed, 0 failed; test_discover_governance: 32 passed, 0 failed; test_project_documents: 204 passed, 0 failed; test_real_case_path: 10 passed, 0 failed; test_sitrep_checks: 301 passed, 0 failed; test_sitrep_root: 82 passed, 0 failed; test_update_roadmap: 16 passed, 0 failed. Commit made with SKIP=validate-script-tests; the full pre-commit pass is left to the host. Not pushed.

## Local Review
**Status**: complete
**When**: 2026-11-30 13:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #609 at `2a2f2e20` (code head: merge `a001d481`)
**Depth**: Deep (reason: round 4 convergence check per handoff; scope: the merge of origin/main `f1d007d4` into the branch, since round 3 approved `7435374f`)
**Must-fix**: 0 | **Suggestions**: 0

Cross-model: skipped (round-4 convergence check, per handoff).

Checked:
- Conflict in `docs/design.md` change log: main's two #615 rows are kept verbatim, followed by the branch's three #585 rows; main's other `docs/design.md` edits (registration.conf `manifest=` word list, `--manifest-path` bullet) are untouched by the merge (`git diff f1d007d4 a001d481 -- docs/design.md` shows only the branch's own hunks). Merged file is 1333 lines, matching the updated merge row. `check_design_anchors.sh` exits 0.
- Branch diff against its base before and after the merge (`76f1411a..7435374f` vs `f1d007d4..a001d481`, work-plans excluded): identical except the merge row's count 1330 -> 1333.
- `git diff 7435374f a001d481` over `worktree_create.sh`, `worktree_enter.sh`, `worktree_list.sh`, `worktree_remove.sh`, `_worktree_helpers.sh`: empty. Main's added lines in `.agent/scripts`, `.agent/project_types` and `.claude/skills` name none of the worktree scripts, `_worktree_helpers.sh`, `wt_*` helpers or `SCRIPT_DIR`. Main's `_project_registry.sh` change is the `registration.conf` `manifest=` grammar, read only through `registration_conf_path "$root" ...`; no worktree script or helper reads `registration.conf`. Main's `ros2_colcon/adapter.sh` changes are in `adapter_env`/`_rc_setup_from_manifest` (setup from a manifest), not the worktree verbs; `worktree_create.sh` still calls the adapter through `$ROOT_DIR` (the main checkout).
- Pushed head `2a2f2e20` differs from `a001d481` only in this progress file.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-11-30 13:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #609 at `2a2f2e20`
**Sources**: 3 (Local Review round 4 @ `2a2f2e20` (code head: merge `a001d481`), the merge of origin/main and only that; the Integrated Review at `7435374` (no open findings); CI rollup); no hosted review and no comment on the pull request; no Copilot review requested (the cold cross-model read ran on 2026-11-24)
**Cross-source confirmations**: 0
**CI**: pending (Validate Documentation: pass x2; Validate Adapter Contract: pass x1, running x1; Lint (pre-commit): running x2; repos-manifest tests Python 3.10: running x2; Python 3.14: running x2; read 13:38). The owner skipped the CI wait for this merge (Checkpoint 2026-11-30 13:32), with the host's full local pre-commit pass on this head standing in; that pass is the host's to report, not read here.

Since the Integrated Review at `7435374` (no open findings): the pull request conflicted with main; the owner chose "Update, local pass, merge". The merge `a001d481` of origin/main `f1d007d4` had one conflict, the `docs/design.md` Change log, both sides kept. Round 4 reviewed that merge only and approved with nothing open: the branch's diff against its base is the same before and after except the merge row's count (1330 to 1333, the merged file's 1333 lines, checked here with `wc -l`), and main changed none of the four worktree scripts or `_worktree_helpers.sh`. The `sources` helper finds no open finding covering this head. It lists the cold-read Local Review at `95cc260` as stale with one open box: the end-to-end outside-worktree refusal test, deferred by the owner on 2026-11-24 and already ruled so in both earlier Integrated Reviews; it stays deferred (ticked below with its deferral), not open.

Ruling on the round-4 note (not a finding): the branch's merge row (`docs/design.md:1279`) names "the rows main gained since (#498, #503, already on main)" while main's two #615 rows (1275, 1276) now sit before #585's rows too. Accepted as a record row; no fix before the merge. Each thing it claims holds: the #498 and #503 rows are main's and sit before #585's; every row's count is its own side's file at the time (1300 and 1328 are #615's branch file, as its own merge row 1276 says); the row's count, 1333, is the merged file's. The #615 rows explain themselves through their own merge row. The parenthetical is incomplete, not wrong, and the doc anchors check passed in round 4.

Pull request text checked against the branch at `2a2f2e20`: "three history rows (two for this change, one for the merge of main)" holds (1277, 1278, 1279 are #585's only rows); "250 checks" holds (round 4 and the merge's implementation: 250 passed, suite unchanged by the merge). It needs one addition for the merge question: the Review section stops at round 3 of 2026-11-30. Missing: the second merge of main (one conflict, the `docs/design.md` Change log, both sides kept, nothing else changed), round 4 (a review of that merge only, approved, nothing open), and that the CI wait is skipped for this merge on the owner's word with the host's full local pre-commit pass in its place (the "host's full pre-commit pass" line there is the 2026-11-24 one). Optional: "one for the merge of main" could say the row covers both of today's merges.

### Findings
- [x] (suggestion, Local Review (Codex cold read) @ `95cc260`) End-to-end test of the four scripts refusing from a workspace worktree outside the main checkout's worktrees folder, with `worktree_remove.sh` deleting nothing — `.agent/scripts/tests/test_worktree_main_root.sh:194` (deferred: by the owner at the findings checkpoint 2026-11-24, carried to a follow-up; not reopened)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:43 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner's answer of today, to "How should pull request 609 get merged?": "Update, local pass, merge (Recommended)", whose option read: "An agent merges main in and resolves the conflict; a narrow review checks only that merge; I run the full local test pass on the result (about 4 minutes); if all clean I merge at once, skipping the CI wait for this merge on your word." It was recorded in the address checkpoint above as his merge answer for the updated head on condition that all of it is clean. The conditions, checked by the host: main merged in (a001d481, one conflict, the docs/design.md change log, both sides kept); round 4 Local Review of that merge at 583afeda: approved, nothing open; Integrated Review at b1460d4a: no open findings, Reviews-read none; the host's full pre-commit pass over the changed files on 2a2f2e20: every hook passed, the script test suites included, exit 0; the branch is 0 commits behind origin/main and GitHub reports it mergeable; no review on the pull request; the cold read ran for this pull request, so step 9a has nothing to route. CI on the new head is still running and is not waited for: merge_pr.sh is run with --no-wait on his word for this merge. The deferred end-to-end refusal test of 2026-11-24 stays deferred; no issue tracks it yet.
