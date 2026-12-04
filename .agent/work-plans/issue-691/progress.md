---
issue: 691
---

# Issue #691 — Decide from exit codes and structured output, not a tool's message text

## Issue Review
**Status**: complete
**When**: 2026-12-04 13:45 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #691

### Scope Assessment

**Well-scoped?** Mostly. Three behaviour-deciding fixes, two firm-ups, one rule and tests fit one PR, but the PR is wide (Python check, three shell scripts, an adapter protocol, a doc). Land the CI fix (`evidence.py`) as the first commit so main goes green early; the rest can follow in the same PR as separate atomic commits.
**Right repo?** Yes. Everything named is workspace infrastructure (`.agent/`).
**Serves**: Trust, control and information; Easy to use; "A safeguard has to earn its cost" (a check that silently misfires on a reworded message does not earn it) — `docs/design.md#rules` (checks and safeguards; the implementer should pick the exact anchor from the section list)
**Design picture?** No change. This is a coding rule plus fixes, not a change to how the parts fit.
**Dependencies**: none identified. Main's red CI is the trigger, not a blocker.

Verified against source in this worktree: each cited site exists at roughly the stated line: `evidence.py:180` (`"unable to read" in res.err`), `worktree_remove.sh:602` (`grep -q 'Permission denied'`, together with `_status_rc`), `merge_pr.sh:2499` (`grep -qi "not mergeable"`), `_pr_base.sh:102` (`grep -q '(unverified)'`), `sitrep_background.sh:205` (`*"No such file or directory"*`).

Findings that sharpen scope:
- `worktree_remove.sh:602` is not message-only: it is `rc != 0 OR grep`. The text match is what catches the case where the status command exits 0 but stderr says denied. A readability test must cover that case (a git status that exits 0 with some paths unreadable), or the fix drops a protection. Name that case in the plan and test it with an unreadable directory.
- `merge_pr.sh:2499`: the issue says to read `mergeable` with `--json` after any merge failure. `mergeable` is `UNKNOWN` while GitHub computes it, so the retry must keep its existing re-poll; only the trigger changes (failure plus `CONFLICTING` or `UNKNOWN`, not a phrase). Retrying on any failure risks retrying a non-transient failure, so decide which states retry.
- `_pr_base.sh` and its adapter are two of our own scripts (rule 4). The header comment at lines 34 and 41 also documents the "(unverified)" passthrough, so the contract change must update that header and any tests that fake the adapter, and the adapter's human-readable message may keep the word.
- The "sweep again" instruction matters: my pattern search of `grep -q` on a message variable found only the `merge_pr.sh` case outside tests, so the issue's list looks complete for that pattern, but `case`/`[[ == *text* ]]` and Python `in err` forms need their own sweep (as `sitrep_background.sh` and `evidence.py` show). Tests that grep script output (many in `tests/`) are fine: they check our own messages.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Enforce what matters, as simply as possible | OK | Exit codes and direct state checks are the simplest checks that fail when the rule is broken. The fixes replace text interpretation with yes/no tests. |
| Test what breaks | Watch | The issue asks for a failing-first test for each fix and a different-wording test where wording was the trigger. Keep that for the three behaviour sites; for the `worktree_remove.sh` case a test with a real unreadable path is the right one, not a faked message. |
| A change includes its consequences | Watch | Updating `_pr_base.sh`'s contract changes its header and the adapter tests; the rule's new text in the guide changes what reviews apply (see the home recommendation). Count these as in scope, not follow-ups. |
| Only what's needed | OK | Message-only cases are explicitly left alone unless a fact is as cheap. Keep that boundary; record in the plan which were left and why. |
| Keep one current design | OK | No design change. |
| Put each thing at the level it applies to | OK | All workspace code; the rule is general across projects and belongs in workspace knowledge. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0004 / ADR-0005 (where to enforce) | Watch | Only relevant if the rule is also given an automated check; the issue proposes review-time enforcement only, which is the simplest and enough for now. |
| ADR-0013 (progress timeline) | Yes | This review entry follows it. |
| Others | No | No ADR is changed. |

### Consequences

- `_pr_base.sh` header comment (lines ~34, ~41) and its adapter tests change with the contract.
- `.agent/knowledge/principles_review_guide.md` changes (see the home recommendation); `docs/principles.md` does not.
- `script_reference.md` only if a script's interface changes (the adapter exit code or `key=value` line may).
- A plan should say, per site, which fact replaces the text, so review-plan can check it.

### Recommendations

- Home for the rule: no single "CLI best-practices" file exists (`.agent/knowledge/` holds `agent_cli_compatibility.md`, `github_cli_patterns.md`, `script_reference.md`). Put the rule in `.agent/knowledge/principles_review_guide.md` as added text in the existing "Enforce what matters, as simply as possible" row (Adherence: a check decides from exit status, structured output or a direct state check; Watch for: a script that branches on the wording of another tool's message). That guide is what review-issue, review-plan and review-code (and its static-analysis sub-review) read, so it reaches reviewers; the table is "one row per principle", so extend that row rather than adding one. Add a two-line pointer in `github_cli_patterns.md` for `gh` (prefer `--json`, read state after a failure), since script authors read that file when writing `gh` calls. No new principle and no AGENTS.md change (AGENTS.md is Ask-First and at its line budget).
- Split the fixes into atomic commits, with the `evidence.py` fix first so main's CI turns green before the rest is reviewed.
- For `worktree_remove.sh`, keep the "exit 0 but unreadable" case covered; test it with a real chmod-000 path, and run the test where root does not bypass permissions (skip with a stated reason if running as root).
- For `merge_pr.sh`, keep the existing mergeability re-poll; decide in the plan which `mergeable` values (`UNKNOWN`, `CONFLICTING`) trigger the retry.
- In the plan, list the message-only cases (`main.py` "dubious ownership", `sync.py` "Already up to date.", `update.py`) with a keep or fix decision each, and say what the final sweep covered (shell `grep`/`case`/`==` patterns and Python `in`/`re` on stderr), so the sweep is checkable.

### Actions
- [ ] Home for the rule: no single "CLI best-practices" file exists (`.agent/knowledge/` holds `agent_cli_compatibility.md`, `github_cli_patterns.md`, `script_reference.md`). Put the rule in `.agent/knowledge/principles_review_guide.md` as added text in the existing "Enforce what matters, as simply as possible" row (Adherence: a check decides from exit status, structured output or a direct state check; Watch for: a script that branches on the wording of another tool's message). That guide is what review-issue, review-plan and review-code (and its static-analysis sub-review) read, so it reaches reviewers; the table is "one row per principle", so extend that row rather than adding one. Add a two-line pointer in `github_cli_patterns.md` for `gh` (prefer `--json`, read state after a failure), since script authors read that file when writing `gh` calls. No new principle and no AGENTS.md change (AGENTS.md is Ask-First and at its line budget).
- [ ] Split the fixes into atomic commits, with the `evidence.py` fix first so main's CI turns green before the rest is reviewed.
- [ ] For `worktree_remove.sh`, keep the "exit 0 but unreadable" case covered; test it with a real chmod-000 path, and run the test where root does not bypass permissions (skip with a stated reason if running as root).
- [ ] For `merge_pr.sh`, keep the existing mergeability re-poll; decide in the plan which `mergeable` values (`UNKNOWN`, `CONFLICTING`) trigger the retry.
- [ ] In the plan, list the message-only cases (`main.py` "dubious ownership", `sync.py` "Already up to date.", `update.py`) with a keep or fix decision each, and say what the final sweep covered (shell `grep`/`case`/`==` patterns and Python `in`/`re` on stderr), so the sweep is checkable.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 13:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review's actions change no scope; they are directions for the plan)
**After**: issue-actions
**Decision**: proceed

The plan takes the review's four points: worktree_remove keeps the exit-0-but-unreadable case (tested with a chmod-000 path, skipped as root); merge_pr keeps its re-poll and names the mergeable states that trigger the retry; _pr_base's header and adapter tests are in scope; the sweep also covers case/== patterns and Python in/re checks on stderr. The evidence.py fix is the first commit. The rule goes in principles_review_guide.md, in the "Enforce what matters, as simply as possible" row, with a short pointer in github_cli_patterns.md; AGENTS.md is not touched. The owner said "sounds good" to the rule's home (2026-12-04).

## Plan Authored
**Status**: complete
**When**: 2026-12-04 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-691/plan.md` at `1334674a`

Six atomic commits, evidence.py (CI fix) first: partial-clone and rc-based decision, direct readability check in worktree_remove (chmod-000 test, skipped as root), merge_pr retries once after any failure via the mergeable poll, repo_pin gets a third `unverified` field, sitrep_background uses a state check; then the rule in the review guide row with a github_cli_patterns pointer. Sweep and keep decisions for message-only cases are in the plan.

## Plan Review
**Status**: complete
**When**: 2026-12-04 13:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #691 — Decide from exit codes and structured output, not a tool's message text
**Plan**: `.agent/work-plans/issue-691/plan.md` at `1334674a`
**Branch**: `feature/issue-691`
**Serves**: Trust, control and information; Easy to use. `docs/design.md#rules` (both goal sections and the anchor exist)

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, six atomic commits, CI fix first, as review-issue asked |
| Issue alignment | Good | All five sites, the rule's home, the keep/fix table for message-only cases and a repeatable sweep are present; every review-issue action is taken |
| File targeting | Needs work | Site 4 misses ADR-0019, `docs/design.md:543`, the ADR-0019 row of `principles_review_guide.md:54` and the `adapter` dispatcher header (line 26), all of which state the `repo_pin` output |
| Consequences | Needs work | See findings 1 and 2: a contract change to an ADR'd verb, and the already-merged case in the retry |
| Principle alignment | Needs work | "Test what breaks"/no regressions: sites 2 and 5 as planned can each lose or gain a refusal (findings 3, 4) |
| ADR compliance | Concern | ADR-0019 is triggered and missing from the table: its Decision says `repo_pin` "prints one line `<ref><TAB><kind>`" and that "a note on stderr says the answer is unverified"; changing that is a decision change (ADR-0001/0008: supersede, not edit) |
| ROS conventions | N/A | Workspace plan |

### Findings

1. **[ADR compliance]** Site 4's third `unverified` field changes ADR-0019's decision text (Decision, lines 36 and 74), so it needs a new ADR, plus updates to `docs/design.md:543`, `principles_review_guide.md:54` (row 0019, "marked unverified on stderr"), `.agent/scripts/adapter:26`, `script_reference.md:26`. Note also that in `_pr_base.sh` the `(unverified)` match only picks which of three `unknown` refusal messages is shown; every branch returns 2, so no behaviour hangs on it. Choose: (a) treat it as message-only (the plan's own keep criterion) and remove the branch: one `unknown` message that covers both causes and points at any NOTE above, with no stdout or ADR change; or (b) the third field with a new ADR superseding that part of ADR-0019. Default to (a) unless the owner wants (b).
2. **[Consequences]** Site 3, retry on any failure: accepted, with one addition. After a failed `gh pr merge`, read `--json state` first. If the PR is `MERGED` (merged by a race, or gh exited non-zero after the server merged), treat it as merged. As planned, `mergeable` on a merged PR reads `UNKNOWN`, so the script would wait the full `MERGE_PR_CI_GRACE_SECONDS`, retry, and report "Merge failed" for a merged PR. Say in the plan that a network or auth failure now waits the grace period before the single retry. Add a test: first merge fails, state `MERGED`, so no second merge and success.
3. **[Principle alignment]** Site 2: a `find` exit-status check refuses worktrees that hold unreadable ignored folders, for example root-owned `build/`, `install/` or `log/` left by a container in a ros2 worktree. git never opens those folders, so removal works today. The planned fallback, `git ls-files --others`, reports an unreadable folder the same way `git status` does: a warning and exit 0. So it gives no exit-status fact either. (I could not run the experiment here: the command was denied.) Direction: use the same fact as site 1, so "git status exited 0 but wrote anything on stderr" counts as cannot tell, with git's first line shown. The experiment should confirm that an unreadable ignored folder writes nothing to stderr and that an unreadable untracked one does. If stderr turns out to be noisy, use `find -type d ! -readable -o ! -executable` printing paths and filter them through `git check-ignore`, never find's exit code.
4. **[Principle alignment]** Site 5: the planned state check regresses when an ancestor of `$STORE` cannot be searched. `-e "$STORE"` is then false, the loop's `! -e` passes and the script says `background=none`. Today `stat` reports "Permission denied" there and the script says unknown. Direction: walk up from `$FILE` to the first path that exists. The file is missing only if that path is a searchable directory (`-d` and `-x`); otherwise the answer is unknown. Test it with `chmod 000` on the store's parent.

### Summary

Sites 1 and 3 and the rule's home are sound, and the sweep holds: I also checked `.claude/skills`, `.github`, `.githooks` and the `Makefile` and found nothing new. Four items need settling before implementation: the ADR-0019 contract issue at site 4, the already-merged case at site 3, and a readability fact that neither over- nor under-refuses at sites 2 and 5.

### Recommended Actions

- [ ] Site 4: pick (a), message-only with no stdout change, or (b), the new ADR plus design.md, the review-guide row 0019, the adapter header and script_reference; add ADR-0019 to the ADR table
- [ ] Site 3: after any merge failure read `--json state`; `MERGED` means success. Note the grace-period wait on network or auth failure; add the MERGED test
- [ ] Site 2: decide from git status stderr presence (or find's printed paths filtered by `git check-ignore`), not find's exit code or `ls-files`; test an unreadable ignored folder (removal allowed) and an unreadable untracked one (refused)
- [ ] Site 5: prove "missing" from the first existing ancestor being a searchable directory; test an unsearchable store parent, which must give unknown

## Checkpoint
**Status**: complete
**When**: 2026-12-04 13:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the plan review raised 4 must-fix items, all mechanism; revise is the host's answer at plan)
**After**: plan
**Decision**: revise

Revise the plan to take the Plan Review's four must-fix items. For site 4 the host picks option (a): the "(unverified)" match only chooses a message, so drop the branch and use one refusal message for an unknown kind that points at the adapter's NOTE; no change to the adapter's output and no ADR change (ADR-0019 stands). For site 2, take the review's recommended fact (git status exited 0 but wrote to stderr reads as cannot-tell), with its fallback if stderr proves noisy. For site 3, read the pull request's state first and report a merge that already landed as success, with a test. For site 5, walk up to the first existing path and call the file missing only when that is a searchable directory, with a chmod-000 test.

### Decisions made (owner may veto)
- Site 4: drop the message match instead of changing the adapter's output, so ADR-0019 stays as it is. Undoing it: a new ADR and the third field, in a follow-up.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 14:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-691/plan.md` at `fb5a43e1`

Revision 1, taking the plan review's four must-fix items. Site 4 is message-only (the unverified branch is dropped, one unknown message, no adapter or ADR-0019 change). Site 2 refuses when git status exits 0 but writes to stderr, with a find plus check-ignore fallback. Site 3 reads `--json state` first (MERGED is success), then retries once, and the plan states the grace-period wait on network or auth failure. Site 5 walks up to the first existing path and calls the file missing only when that is a searchable directory.

## Plan Review
**Status**: complete
**When**: 2026-12-04 13:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #691 — Decide from exit codes and structured output, not a tool's message text
**Plan**: `.agent/work-plans/issue-691/plan.md` at `fb5a43e1`
**Branch**: `feature/issue-691`
**Serves**: Trust, control and information; Easy to use. `docs/design.md#rules` (unchanged, checked before)

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Smaller than before: site 4 no longer touches the adapter or its tests |
| Issue alignment | Good | All five sites, the rule's home and the sweep remain |
| File targeting | Good | The adapter, `test_ros2_colcon.sh` and `script_reference.md` correctly dropped; minor: the worktree_remove test row still says "locale case", which step 2 no longer plans |
| Consequences | Good | `_pr_base.sh` header and `test_package_issue_loop.sh` 817/910/916 listed; merge_pr comments and tests listed |
| Principle alignment | Needs work | Site 5's new "and is `$FILE`'s parent" condition turns two current "none" cases into "unknown" (finding 1) |
| ADR compliance | Good | ADR-0019 now in the table, output unchanged |
| ROS conventions | N/A | Workspace plan |

Earlier must-fix items, all taken: site 4 is now option (a): message-only, with no change to the `repo_pin` output or ADR-0019. Site 2 now decides from stderr on an exit-0 `git status`: an experiment comes first, the `find` + `git check-ignore` fallback comes after it, and it tests both an ignored and an untracked `chmod 000` folder. Site 3 now reads `--json state` first, counts `MERGED` as success, tests that case and states the grace-period cost. Site 5 now walks up to the first path that exists and tests a `chmod 000` store parent.

### Findings

1. **[Principle alignment]** Site 5 regresses in a new way. The revision says a file is missing only when the first existing path "is a searchable directory ... and is `$FILE`'s parent". Before a check's first run, `$STORE/$NAME` does not exist, and before any run `$STORE` may not exist either. In both cases the first existing path is a searchable folder higher up, and today the answer is `background=none`. `test_sitrep_background.sh:229-238` asserts exactly this ("switched on with no file is none", "no store yet: none"). Drop the parent condition. The first existing path being a searchable directory (`-d` and `-x`) is enough: nothing below it exists. Do not treat a not-found answer as proof of anything unless the folder holding it is searchable.
2. **[File targeting]** Minor: the Files table's worktree_remove test row still names a "locale case". Either keep a locale-changed run in step 2's tests or drop the words from the row.

### Summary

All four earlier must-fix items are taken as the host chose. One new must-fix item: the parent condition at site 5 would turn the existing "none" cases into "unknown" and break two current tests. It is a one-line plan fix.

### Recommended Actions

- [ ] Site 5: missing means the first existing path is a searchable directory; drop "and is `$FILE`'s parent"; keep the two existing `none` tests passing alongside the new store-parent `chmod 000` test
- [ ] Reconcile the worktree_remove test row's "locale case" with step 2

## Checkpoint
**Status**: complete
**When**: 2026-12-04 13:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the one must-fix is a single condition the review states exactly; it goes to the implementer as a direction rather than a third plan round)
**After**: plan
**Decision**: proceed

Directions for the implementer, from the Plan Review at 3bc767bf:
- Site 5: drop the "is $FILE's parent" condition. The file is missing when the first existing path walking up is a searchable directory. Keep the chmod-000 test on the store's parent (expects unknown) and keep test_sitrep_background.sh's two existing "none" cases (a check folder not yet made, a store not yet made) passing. Correct plan.md to say so in the same commit.
- Plan's Files table: drop "locale case" from the worktree_remove test row, or keep a test under another locale.
- Site 2: run the experiment first (an unreadable ignored folder leaves stderr empty, an unreadable untracked one does not); the find + git check-ignore fallback only if stderr is noisy.
- Site 3: on a merge failure, read --json state first; MERGED is success.

### Decisions made (owner may veto)
- Proceeding with the one plan must-fix sent as a direction instead of a third plan review. Undoing it: answer revise and the plan goes round again (about 10 minutes).

## Implementation
**Status**: complete
**When**: 2026-12-04 14:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Commits**: b9bb3412, 4e0000f8, 3c6be22c, 7549a8bf, 68f7fbb3, 6d1aa886

All six plan steps done, one commit each, the CI fix first; each test was run against the old code and failed there, except the regression guards named below.

1. `evidence.py` `_search` (b9bb3412): decides from `r.partial`, git's exit code and whether stderr is empty; git's first line is only shown. A partial clone that fails or warns says "some files could not be read (a partial clone ...), so this search may be short" and counts in `short_answers`; a non-partial repo that warns says "git warned (...), so this search may be short". New `test_search_decides_without_git_wording` (invented wordings, rc 0/128/1, partial and not). `test_one_repo_failing_keeps_the_others_matches` now expects the "git warned" line (the non-partial missing-object case; its message changed on purpose).
2. `worktree_remove.sh` (4e0000f8): experiment run first (git 2.53): an unreadable ignored folder leaves stderr empty; an unreadable untracked or tracked folder warns; exit 0 in every case. So the fact is "status exited 0 but wrote on stderr", no fallback needed; `LC_ALL=C` dropped. Tests: a git wrapper adding a warning in other words is refused (failed before); a chmod-000 ignored folder is still removed (regression guard, passed before too). Plan's Files row now names these instead of a locale case.
3. `merge_pr.sh` (3c6be22c): after any failed `gh pr merge`, `--json state` first (MERGED is success, no second merge); else re-poll mergeability, CONFLICTING stops, else retry once; a failed retry is checked for MERGED too. `_do_merge_once` no longer captures stderr. Header and Step 3 comments updated, grace-period cost stated. Four new cases mr-1..mr-4 in `test_merge_pr_gate.sh` (fake gh answers `--json state` from a fixture); all four failed before.
4. `_pr_base.sh` (7549a8bf): adapter stderr passes through unparsed; the check-ref-format branch stays; one unknown-kind message names both causes and points at the NOTE. Header updated. `test_package_issue_loop.sh` 811/817 expect the one message (both failed before); 910/916 unchanged and passing. Adapter output and ADR-0019 untouched.
5. `sitrep_background.sh` (68f7fbb3): walks up to the nearest existing path; missing only when that is a searchable folder. No "is $FILE's parent" condition (plan corrected in the same commit). The fake stat that matched the old wording is replaced by one answering in other words (still none; failed before); chmod-000 run folder and chmod-000 store parent are unknown (skipped as root); both existing none cases pass.
6. Rule (6d1aa886): extended the "Enforce what matters" row in `principles_review_guide.md`; new short section in `github_cli_patterns.md`.

### Suites run (scripts in .agent/scripts/tests/)
- test_done_not_closed.py: 118 passed
- test_worktree_remove.sh: 142 passed, 0 failed
- test_worktree_main_root.sh: 250 passed, 0 failed
- test_project_registry.sh: 423 passed, 0 failed
- test_merge_pr_gate.sh: 254 passed, 0 failed
- test_merge_pr.sh: 187 passed; test_merge_pr_skill.sh: 138 passed; test_merge_pr_root_resolution.sh: 6 passed
- test_package_issue_loop.sh: 228 passed, 0 failed
- test_sitrep_background.sh: 107 passed, 0 failed
Not run: test_ros2_colcon.sh (its `_pr_base` assertion at 422 is the tag refusal, unchanged) and the full pass (host runs it). Not verified here: git 2.56's partial-clone wording (CI has it; the new code does not depend on it).

### Sweep repeated before the last commit
Commands (excluding tests/): `grep -rnE 'grep -[a-zA-Z]*q[a-zA-Z]* .*(denied|not found|No such|unable|failed|error|refused|mergeable|unverified|exist|already)'`, `grep -rnE '(==|=~) \*?"?[^"]*(denied|No such|...)'`, `grep -rnE 'grep [^|]*(\$_?[a-z_]*err|\$out|errf|stderr)'`, `grep -rnE 'case "?\$\{?[a-z_]*(err|msg|out)'`, `grep -rnE '2>&1[^|]*\| *grep -[a-zA-Z]*q'`, `grep -rnE '\*"[A-Za-z][^"]*"\*\)'` over `.agent/scripts .agent/background_checks .agent/project_types .claude/hooks`, and Python `" in <err|out>` over `tools/repos-manifest/src` plus those folders.
- New find, not fixed: `merge_pr.sh:463` `query_pr` matches gh's wording ("Could not resolve to", "not found", "404", ...) to tell a missing PR from an auth or network failure. It fails closed (an unmatched not-found asks for `--type`), and its comment says so. A fact-based fix (GraphQL `errors[].type == NOT_FOUND`, or `gh api -i` status) needs every merge_pr test's fake gh reworked and a check against real GitHub, so it is left for the host to decide: fold in or follow-up.
- Keep: `cross_model_review.sh:786` (`flock --version | grep util-linux`, a feature probe on version output, not an error message); `project_integration_audit.sh:1004` (`^FAIL:` from our own script, a key line); `main.py:163`, `sync.py:95` (message-only, as the plan decided).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 14:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-691 at `c008ad63`
**Base**: main
**Depth**: Standard (reason: touches principles_review_guide.md (governance) and merge_pr.sh / worktree_remove.sh; ~300 code lines across 12 files)
**Must-fix**: 0 | **Suggestions**: 6
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Specialists: static (shellcheck clean on 8 changed .sh; flake8 only pre-existing E203 on untouched lines), governance, plan drift (none beyond the plan's own corrections), Claude adversarial (ran 6 suites, all pass; new tests fail on old code), cross-model gemini + codex (both completed). Seventh site `merge_pr.sh:463` query_pr (gh wording decides not-found vs auth/network): fails closed; leaving it is acceptable only with a follow-up issue opened before merge, since it breaks the rule this PR writes down. Not counted as a defect.

### Findings
- [x] (suggestion) Partial-clone branch catches every failed search: a bad model regex (git exits 128) reads as "partial clone, may be short" and counts in short_answers; search_changes (git log --grep) never needs blobs, so the label is never right there. Limit it to search_files, or test the pattern first — `.agent/background_checks/done_not_closed_lib/evidence.py:180`
- [x] (suggestion) The single unknown-kind message always says "the adapter's NOTE above says so", but origin answering with no such ref prints no NOTE; make it conditional ("if a NOTE is above") — `.agent/scripts/_pr_base.sh:132`
- [x] (suggestion) Any failed merge now waits up to MERGE_PR_CI_GRACE_SECONDS and retries: stop at once when `_pr_state` is CLOSED, and say the wait in the PR body. The retry is not bound to the gated head (no `--match-head-commit`; pre-existing, window now wider): open a follow-up — `.agent/scripts/merge_pr.sh:2509`
- [x] (suggestion) The walk-up turns non-ENOENT lookup errors into "none" (Codex reproduced ENAMETOOLONG reaching searchable /tmp); the old stat check said unknown. Treat only a not-found as missing, e.g. via an errno-reporting lookup — `.agent/scripts/sitrep_background.sh:209`
- [x] (suggestion) mr-1/mr-2 do not assert rc 0, and the MERGED-after-retry branch has no case — `.agent/scripts/tests/test_merge_pr_gate.sh:2786`
- [x] (suggestion) The chmod-000 ignored-folder case has no root skip and no restore if removal fails — `.agent/scripts/tests/test_worktree_remove.sh:326`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 14:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (six small suggestions, mostly test gaps; fixed before the push rather than after it)
**After**: publish
**Decision**: address

Fix the six suggestions of the Local Review (Pre-Push), round 1. Of them: the retry tied to the reviewed head is an older race this change widens; fix it here if it is small (re-check the head SHA before the retry), otherwise defer it with a reason. The seventh site (merge_pr.sh query_pr) is not in this pass; it waits for the owner's answer.

## Implementation
**Status**: complete
**When**: 2026-12-04 14:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-691 at `e78cf1be`
**Addressed**: Local Review (Pre-Push) at `c008ad63` (2026-12-04 14:15 -05:00)
**Commits**: fb28aa7d, 2d17141e, 9fba4951, d0148e3b, e78cf1be

### Actions
- [x] A bad pattern read as "partial clone, may be short": the partial-clone label now applies only to search_files, and only when a probe that compiles the same pattern and reads no file (git log --max-count=0, same -i -E --grep) succeeds; a refused probe means "the search failed". search_changes never gets the label. Tests: invented probe results, plus a real blobless clone searched with "frob(" (both failed before) — `.agent/background_checks/done_not_closed_lib/evidence.py:180`
- [x] The unknown-kind message claimed a NOTE when none is printed: it now says "(then the adapter's NOTE above says so)" and "(then there is no NOTE)". The test's origin-answered case asserts no NOTE and no claim of one (failed before) — `.agent/scripts/_pr_base.sh:132`
- [x] Merge retry: CLOSED now stops at once, with no wait and no retry. The retry is now tied to the checked head. The head is read again the way HEAD_NOW was (`_current_head`, factored out of Step 2). A moved head is refused ("run merge_pr.sh again"), and the retry passes `--match-head-commit HEAD_NOW`. This was small, so I fixed it here rather than deferring it. The first merge is still not bound to the head, as before this PR. The grace-period wait on a network or auth failure is for the host to state in the PR body. Tests mr-1 (the retry carries --match-head-commit), mr-6 (CLOSED) and mr-7 (a push during the first merge) failed before — `.agent/scripts/merge_pr.sh:2509`
- [x] The walk-up read ENAMETOOLONG as missing. Missing is now os.lstat failing with ENOENT (FileNotFoundError, read as an exception type through python3, not as a message). Any other failure is unknown; with no python3 the reason says so. The header and the plan's site 5 are updated. A test with a name past NAME_MAX failed before — `.agent/scripts/sitrep_background.sh:209`
- [x] mr-1 and mr-2 now assert rc 0. New mr-5 covers the MERGED-after-retry branch. The fake gh gains per-call state fixtures and a merge hook. Same commit as the item above, since both touch the same hunks — `.agent/scripts/tests/test_merge_pr_gate.sh:2786`
- [x] The chmod-000 ignored-folder case now gets its mode back after the run. The root skip already exists for the whole file (line 40). This is test hygiene, with nothing to fail before — `.agent/scripts/tests/test_worktree_remove.sh:326`

Not in this pass: the seventh site (`merge_pr.sh:463` query_pr), which waits for the owner.

### Suites run (this worktree's copies)
- test_done_not_closed.py: 119 passed
- test_package_issue_loop.sh: 228 passed, 0 failed
- test_merge_pr_gate.sh: 257 passed, 0 failed; test_merge_pr.sh: 187 passed; test_merge_pr_skill.sh: 138 passed; test_merge_pr_root_resolution.sh: 6 passed
- test_sitrep_background.sh: 108 passed, 0 failed; test_script_tests_hook_scope.sh: 464 passed, 0 failed
- test_worktree_remove.sh: 142 passed, 0 failed
Full pass left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 14:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-691 at `3de0be14`
**Base**: main
**Depth**: Standard (reason: fix round classified on the whole diff, governance file plus merge_pr.sh; focus on the fix diff since 7dccd327)
**Must-fix**: 0 | **Suggestions**: 4
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

All six round-1 suggestions are addressed. Lead checked: the git log probe with --max-count=0 still rejects a bad ERE (rc 128 on git 2.53); the run's own pushes (line 1482) come before HEAD_NOW is read (1810), so the head re-read cannot refuse the run's own commits. Suites run: test_merge_pr_gate.sh 257 passed (mr-1..mr-7), test_sitrep_background.sh 108, test_done_not_closed.py 119, test_worktree_remove.sh 142, test_package_issue_loop.sh 228; all 0 failed. Cross-model: gemini and codex completed. Codex rated findings 1-2 below must-fix; downgraded because the first merge was already unbound before this branch and an empty HEAD_NOW needs both the fetch and the gh read to fail. Dropped: Gemini's no-op negative check (it is not a no-op: the old wording is not a substring of the new), empty `_first` (it returns "no message"), and Codex's grep.threads config failure (contrived). The seventh site (merge_pr.sh query_pr) still needs its follow-up issue before merge.

### Findings
- [ ] (suggestion) With HEAD_NOW empty, the retry skips the head check and runs without --match-head-commit; bind it to CI_TARGET_SHA or refuse. A head unreadable after the failure exits with the "head moved" message, which the header's "network failure waits ... before its single retry" contradicts: give it its own message and align the comment — `.agent/scripts/merge_pr.sh:2535`
- [ ] (suggestion) The first merge is still unbound; pass --match-head-commit "$HEAD_NOW" there too, or open a follow-up issue (this gap predates the branch) — `.agent/scripts/merge_pr.sh:2521`
- [ ] (suggestion) For a cross-repository PR, _current_head reads origin/$PR_BRANCH, which can be a same-named upstream branch; now that it feeds --match-head-commit, use headRefOid when PR_CROSS_REPO is true (fails safe: a valid retry is refused) — `.agent/scripts/merge_pr.sh:1797`
- [ ] (suggestion) Stale test comment "only the walk up finds it": the walk-up is gone, replaced by lstat's errno — `.agent/scripts/tests/test_sitrep_background.sh:273`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 14:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 2 approved with suggestions only; the full pre-commit pass passed)
**After**: publish
**Decision**: publish

Full pre-commit pass on the head: passed (exit 0); main has not moved. Round 2's four suggestions go to the merge question.

## Integrated Review
**Status**: complete
**When**: 2026-12-04 14:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #695 at `16b04c3`
**Sources**: 1 (Local Review (Pre-Push) @ `3de0be1` (covers 16b04c3 via bookkeeping); no PR reviews or conversation comments; no Copilot review requested)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [ ] (suggestion, Local Review (Pre-Push) @ 3de0be1) With HEAD_NOW empty the retry skips the head check and runs without --match-head-commit (CI then targeted HEAD_REVIEWED, line 1817); bind the retry to CI_TARGET_SHA or refuse. A network failure that also makes the head unreadable exits before the retry, contradicting the header's "waits ... before its single retry": give that case its own message and align the comment. Not a regression (the retry was unbound before this branch) — `.agent/scripts/merge_pr.sh:2535`
- [ ] (suggestion, Local Review (Pre-Push) @ 3de0be1) The first merge is still unbound; pass --match-head-commit "$HEAD_NOW" there too, or open a follow-up issue (gap predates the branch) — `.agent/scripts/merge_pr.sh:2521`
- [ ] (suggestion, Local Review (Pre-Push) @ 3de0be1) For a cross-repository PR, _current_head reads origin/$PR_BRANCH, possibly a same-named upstream branch; now that it feeds --match-head-commit, use headRefOid when PR_CROSS_REPO is true (fails safe: a valid retry is refused) — `.agent/scripts/merge_pr.sh:1797`
- [ ] (suggestion, Local Review (Pre-Push) @ 3de0be1) Stale test comment "only the walk up finds it": the walk-up is gone, replaced by lstat's errno — `.agent/scripts/tests/test_sitrep_background.sh:273`

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-04 14:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #695 at `143899b`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 4

### Findings
- [x] (must-fix) Merge retry runs unbound (no --match-head-commit, no head comparison) when HEAD_NOW could not be read; the CI step then checked HEAD_REVIEWED, so a retry after any failure can merge an unchecked head. Refuse the retry, or bind it to the head CI checked, when HEAD_NOW is empty; add a test — `.agent/scripts/merge_pr.sh:2535`
- [x] (suggestion) First merge attempt is not bound to the checked head (pre-existing, not introduced here); binding it with --match-head-commit closes the push-after-check window — `.agent/scripts/merge_pr.sh:2521`
- [x] (suggestion) After a MERGED recovery (or any success), remote-branch cleanup deletes the branch unconditionally; a lease on the merged head would keep a newer tip (pre-existing on the normal path) — `.agent/scripts/merge_pr.sh:2524` (deferred: older than this branch and more than a line or two: delete_remote_branch has two call sites (own repo and package path), the lease needs the merged head, which a MERGED recovery does not know (only HEAD_NOW for a bound merge; else GitHub's headRefOid at merge), and a lease refusal needs its own outcome and tests; for a follow-up issue)
- [x] (suggestion) Any stderr from git status blocks removal; GIT_TRACE=1 (verified by Codex) makes a clean worktree unremovable. Fails safe, but a test or a GIT_TRACE*-cleared env for that call would avoid the false refusal — `.agent/scripts/worktree_remove.sh:604`
- [x] (suggestion) Partial-clone "may be short" handling applies to file searches only (probe given); a commit-message search failing on a missing object in a partial clone reads "the search failed". Cover it or note the narrower scope — `.agent/background_checks/done_not_closed_lib/evidence.py:188` (deferred: does not apply: git log --grep reads only commits, which no partial-clone filter leaves out (blob:none and tree:0 clones searched with lazy fetch off: rc 0, nothing on stderr); the narrower scope is now written in _search's docstring)

## Implementation
**Status**: complete
**When**: 2026-12-04 14:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #695 at `6617fc99`
**Addressed**: Local Review at `143899b` (2026-12-04 14:43 -05:00)
**Commits**: 9a219ce9, 06dc3c85, ee09b94c, 6c09fd79, 6617fc99

### Actions
- [x] (must-fix) When HEAD_NOW could not be read, the retry was bound to no checked head. It is now refused with its own message ("the head the checks passed could not be read before the merge ... not retried"), separate from the moved-head message, and the header and Step 3 comments say so. New test mr-8 makes the fetch fail through a git wrapper and has gh's headRefOid read answer nothing; it failed before — `.agent/scripts/merge_pr.sh:2535`
- [x] The first merge attempt is now bound to HEAD_NOW with --match-head-commit as well. With no HEAD_NOW it stays unbound, as before, and no retry follows. mr-1 now checks that both attempts are bound; it failed before. Same commit as the must-fix, since they share hunks — `.agent/scripts/merge_pr.sh:2521`
- [x] Remote-branch cleanup ignores the branch's tip — `.agent/scripts/merge_pr.sh:2524` (deferred: older than this branch and more than a line or two. It has two call sites, a lease needs the merged head, which a MERGED recovery does not know, and a lease refusal needs its own outcome and tests; for a follow-up issue)
- [x] GIT_TRACE made a clean worktree unremovable. The status call now runs with every GIT_TRACE* variable unset and the trace2 targets switched off by -c. Tests: tracing set in the environment (failed before) and trace2 set in the repository's config, both removing a clean worktree — `.agent/scripts/worktree_remove.sh:604`
- [x] Commit-message searches get no partial-clone note — `.agent/background_checks/done_not_closed_lib/evidence.py:188` (deferred: does not apply. git log --grep reads only commits, and no partial-clone filter leaves a commit out. Checked on blob:none and tree:0 clones with lazy fetch off: rc 0, nothing on stderr. _search's docstring now says so, in 6c09fd79)
- [x] Stale comment in test_sitrep_background.sh (round-2 review): it now describes the ENOENT lookup, not the walk-up (6617fc99)

Not in this pass: the seventh site (merge_pr.sh query_pr), which waits for the owner.

### Suites run (this worktree's copies)
- test_merge_pr_gate.sh: 258 passed, 0 failed; test_merge_pr.sh: 187 passed; test_merge_pr_skill.sh: 138 passed; test_merge_pr_root_resolution.sh: 6 passed
- test_worktree_remove.sh: 147 passed, 0 failed; test_worktree_main_root.sh: 250 passed; test_project_registry.sh: 423 passed
- test_done_not_closed.py: 119 passed
- test_sitrep_background.sh: 108 passed, 0 failed
Full pass left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-04 15:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #695 at `985457ba`
**Depth**: Standard (reason: fix round classified on the whole PR diff: governance file plus merge_pr.sh / worktree_remove.sh; focus on the fix diff since the cold read, 9a219ce9..985457ba)
**Must-fix**: 2 | **Suggestions**: 3

Specialists: static (shellcheck clean), governance, plan drift, cross-model gemini and codex (both completed; ordinary PR-mode reviewers, not a second cold read). Suites run: test_merge_pr_gate.sh 258 passed (mr-8 included), test_worktree_remove.sh 147 passed. The PR shows no CI checks and no review comments; the Decision summary is in the PR body. Lead reproduced on git 2.53: with trace2.normalTarget=2 in a GIT_CONFIG_GLOBAL file, `git -c trace2.normalTarget=false status` still traces to stderr, and GIT_TRACE2=0 silences it; trace2 in repo-local config never traces. A core.fsmonitor hook that writes to stderr leaves status at exit 0 with that text on stderr. Dropped: Gemini's test_package_issue_loop.sh 910/916 (verified in round 1), search_changes "path filter" (its second argument is `since`), rx.run tracing (it only makes a note say "may be short"), whitespace-only stderr and the unreadable-head wording (minor, repeats). The deferral of the branch-delete lease, and the seventh site (query_pr), each still need a follow-up issue.

### Findings
- [x] (must-fix) The trace2 switch-off does not work for the usual setup: `-c trace2.*Target=false` is read too late to override trace2 targets in global or system config, so with GIT_TRACE* unset a ~/.gitconfig trace2 target still writes to stderr and refuses a clean removal. Export GIT_TRACE2=0, GIT_TRACE2_PERF=0 and GIT_TRACE2_EVENT=0 for the call. The new test is vacuous (trace2 ignores repo-local config): set the target through GIT_CONFIG_GLOBAL — `.agent/scripts/worktree_remove.sh:611`, `.agent/scripts/tests/test_worktree_remove.sh:348`
- [x] (must-fix) For a fork PR, _current_head reads origin/$PR_BRANCH, which can be a same-named branch of the base repository. Both merge attempts are now bound to it with --match-head-commit, so such a PR can no longer be merged by this script (round-2 suggestion, unaddressed). When PR_CROSS_REPO is true, read headRefOid from gh; add a case — `.agent/scripts/merge_pr.sh:1799`
- [x] (suggestion) A core.fsmonitor hook's stderr also refuses a clean removal, and the --force offered also skips the dirty check; add `-c core.fsmonitor=false` to the status call, with a test — `.agent/scripts/worktree_remove.sh:611`
- [x] (suggestion) With no head read (HEAD_NOW empty), the first merge still runs unbound while CI was checked on the HEAD_REVIEWED fallback; bind it to CI_TARGET_SHA or stop before merging (this behaviour predates the branch) — `.agent/scripts/merge_pr.sh:2529` (deferred: older than this branch: with no head read the first merge ran unbound before #691 too; binding it to CI_TARGET_SHA (HEAD_REVIEWED there) would refuse every run whose own record push moved the head, so it needs its own decision; this branch only stops the retry in that case)
- [x] (suggestion) The deferred branch-delete lease after a MERGED recovery (Codex): open the follow-up issue the deferral names before merge, and the query_pr one too — `.agent/scripts/merge_pr.sh:2533` (deferred: query_pr is issue #692; the branch-delete lease: follow-up issue, opened by the host)

## Implementation
**Status**: complete
**When**: 2026-12-04 15:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #695 at `0cf4f392`
**Addressed**: Local Review at `985457ba` (2026-12-04 15:10 -05:00)
**Commits**: 8f782508, aa58b1ed, 0cf4f392

### Actions
- [x] (must-fix) The trace2 switch-off did not work for a target in the global config. The status call now exports GIT_TRACE2=0, GIT_TRACE2_PERF=0 and GIT_TRACE2_EVENT=0, and the -c trace2 switches that had no effect are gone. The test now sets the target through GIT_CONFIG_GLOBAL (a temp file, never the real one), with a fixture check that the target really writes. It failed before — `.agent/scripts/worktree_remove.sh:611`, `.agent/scripts/tests/test_worktree_remove.sh:348`
- [x] (must-fix) A fork PR's head was read from origin/$PR_BRANCH. When PR_CROSS_REPO is true, _current_head now reads gh's headRefOid and skips the local fetch. New test mr-9: a fork PR whose headRefOid differs from origin's same-named branch is bound to the headRefOid. It failed before — `.agent/scripts/merge_pr.sh:1799`
- [x] A core.fsmonitor hook's stderr refused a clean removal. The status call now passes -c core.fsmonitor=false. The test uses a hook that writes to stderr, with a fixture check; it failed before. Same commit as the trace2 fix, since both change the same call — `.agent/scripts/worktree_remove.sh:611`
- [x] No-head first merge — `.agent/scripts/merge_pr.sh:2529` (deferred: older than this branch. Binding it to CI_TARGET_SHA would refuse every run whose own record push moved the head, so it needs its own decision. This branch only stops the retry in that case)
- [x] Follow-up issues — `.agent/scripts/merge_pr.sh:2533` (deferred: query_pr is issue #692; the branch-delete lease is a follow-up issue, opened by the host)

Not changed: the gate's own fetches of origin/$PR_BRANCH (merge_pr.sh ~1040, ~1206, ~1503). They are older than this branch.

### Suites run (this worktree's copies)
- test_worktree_remove.sh: 151 passed, 0 failed; test_worktree_main_root.sh: 250 passed; test_project_registry.sh: 423 passed
- test_merge_pr_gate.sh: 259 passed, 0 failed; test_merge_pr.sh: 187 passed; test_merge_pr_skill.sh: 138 passed; test_merge_pr_root_resolution.sh: 6 passed
Full pass left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-04 15:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #695 at `09c90c17`
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the prior Local Review's two must-fixes and one suggestion, fix diff 8f782508, aa58b1ed (0cf4f392 and 09c90c17 are progress entries). Cross-model: skipped (round-3 convergence check, per handoff); no cold read, no Copilot. worktree_remove.sh: the status call now exports GIT_TRACE2=0, GIT_TRACE2_PERF=0, GIT_TRACE2_EVENT=0 inside the command-substitution subshell and passes -c core.fsmonitor=false; the trace2 test now sets the target through GIT_CONFIG_GLOBAL with a fixture check that it writes, and the fsmonitor test has its own fixture check. merge_pr.sh: _current_head skips the origin fetch when PR_CROSS_REPO is true (set from query_pr on every path before line 1814), so a fork PR and the retry's re-read both bind to gh's headRefOid; mr-9 covers it. Static: shellcheck --severity=warning clean on the four changed scripts. Suites run: test_worktree_remove.sh 151 passed, 0 failed; test_merge_pr_gate.sh 259 passed, 0 failed (mr-9 included); test_merge_pr.sh 187 passed, 0 failed. Deferred items tracked elsewhere: #692 (query_pr wording), #697 (branch-delete lease).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-04 15:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #695 at `8247f69`
**Sources**: 1 (Local Review @ `8247f69` round-3 convergence check, approved with 0 findings; no PR reviews or conversation comments; no Copilot review requested)
**Cross-source confirmations**: 0
**CI**: none

No CI runs on this branch, and no full local test pass ran on this head: the owner dropped the host's full pass on 2026-12-04. The suites the round-3 review ran are named in that entry (test_worktree_remove.sh 151, test_merge_pr_gate.sh 259, test_merge_pr.sh 187, all passing).

The earlier open items are closed. The 4 suggestions in the Integrated Review at `16b04c3` were fixed: 9a219ce9 binds both merges and refuses the retry when no head was read; aa58b1ed reads a fork PR's head from headRefOid; 6617fc99 fixes the test comment. I read the code at this head to confirm them. The cold read's must-fix and the 2 PR-mode must-fixes (the trace2 switch-off, the fork PR's head) are fixed with tests, and the round-3 check confirmed them. Deferred with reasons in the fix entries: the no-head first merge (it predates this branch and needs its own decision), the branch-delete lease (#697, open) and query_pr's wording (#692, open).

### Findings

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 15:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner answered "Merge". No full local pass ran on this head, by his decision of 2026-12-04; the cold read ran (Codex) and its findings were fixed.
