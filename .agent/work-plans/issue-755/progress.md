---
issue: 755
---

# Issue #755 — merge_pr.sh refuses feature/ISSUE-<N>-<desc> branches that AGENTS.md allows

## Issue Review
**Status**: complete
**When**: 2026-12-10 12:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #755

### Scope Assessment

**Well-scoped?** Yes — one regex in `merge_pr.sh` (lines 889-893), one test, one sweep of sibling scripts. Single PR.
**Right repo?** Yes — workspace (`.agent/scripts/merge_pr.sh`).
**Serves**: A safeguard has to earn its cost (a gate that refuses a documented branch form costs trust without protecting anything) — `docs/design.md#the-design` (review-loop merge gate).
**Design picture?** No change.
**Dependencies**: none identified; follow-up to #520.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Verify before claiming / test with fix | OK | "Done when" already requires a test that fails on current code. |
| Fix it completely | Watch | The sweep for the same gap elsewhere is in scope; my grep found the other branch parsers (`capture.sh:123`, `backport.sh:229`, `_resolve_work_plans_dir.sh:569/629/631`, `_worktree_helpers.sh:397`) already case-insensitive. Only `merge_pr.sh:889-893` is case-sensitive. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0012 (package worktrees) | Yes | The `feature/<repo>-ISSUE-<N>` sibling form must keep the greedy-repo-part ordering comment true. |
| ADR-0013 | No | Timeline keyed by issue number, unaffected. |

### Consequences

- Update the comment block at `merge_pr.sh` lines 877-889 and header lines 19-20 to name the ISSUE forms.
- Test goes in `.agent/scripts/tests/test_merge_pr_gate.sh` (not `.agent/scripts/`).

### Recommendations

- Make both matches case-insensitive (`[Ii][Ss][Ss][Uu][Ee]` or lowercase the branch for matching), and keep `feature/issue-520-backport-jazzy-issue-42` resolving to 520 in a test beside the new cases.
- Add test cases for `feature/ISSUE-<N>-<desc>`, `feature/<repo>-ISSUE-<N>`, and a backport branch with an uppercase `ISSUE`.

### Actions
- [ ] Make both matches case-insensitive (`[Ii][Ss][Ss][Uu][Ee]` or lowercase the branch for matching), and keep `feature/issue-520-backport-jazzy-issue-42` resolving to 520 in a test beside the new cases.
- [ ] Add test cases for `feature/ISSUE-<N>-<desc>`, `feature/<repo>-ISSUE-<N>`, and a backport branch with an uppercase `ISSUE`.

## Checkpoint
**Status**: complete
**When**: 2026-12-10 22:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (actions are in the issue scope: case-insensitive match, tests, comments; no scope change)
**After**: issue-actions
**Decision**: proceed

The review found only merge_pr.sh with the gap; its actions go to the plan.

## Plan Authored
**Status**: complete
**When**: 2026-12-10 23:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-755/plan.md` at `491831101`

Make both merge_pr.sh classifier matches ignore the case of "issue" (owning first, backport still the first number), update header and comment, and add ISSUE-form cases to test_merge_pr_gate.sh.

## Plan Review
**Status**: complete
**When**: 2026-12-10 22:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #755 — merge_pr.sh refuses feature/ISSUE-<N>-<desc> branches that AGENTS.md allows
**Plan**: `.agent/work-plans/issue-755/plan.md` at `491831101`
**Branch**: `feature/issue-755`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Two files, one regex pair plus tests. |
| Issue alignment | Good | Covers both forms, comments and the three test cases the issue review asked for. Serves: "A safeguard has to earn its cost ...; `docs/design.md#the-design` (review-loop merge gate)". |
| File targeting | Good | `merge_pr.sh` and `tests/test_merge_pr_gate.sh`; the error text at merge_pr.sh:921-924 already names `feature/ISSUE-<N>-<desc>`, so it needs no change. |
| Consequences | Good | Header and classifier comment listed. |
| Principle alignment | Good | Test-first stated; prior art (case-folding parsers) named. |
| ADR compliance | Good | ADR-0012 ordering kept (owning form first). |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[File targeting]** — The step 3 hedge is answered: the plain `make_sandbox` carries the sibling form. Rename the worktree branch (`git checkout -b feature/agent_workspace-ISSUE-7` in `issue-workspace-7`, push) and the fixture's `headRefName`, as `make_bp_sandbox` does. The gate finds the worktree by exact branch (`find_worktree_for_branch`, merge_pr.sh:1383), `records_backport_sub 7 feature/agent_workspace-ISSUE-7` is empty (checked), so it reads `issue-7/progress.md`, and the record write is allowed by the folder name `issue-workspace-7` (`_wpd_checkout_is_issue`). No package worktree is needed; drop the muddled fallback sentence and test the sibling form as a positive gate pass (approved review at head), not by message text alone.
2. **[File targeting]** — `make_bp_sandbox` cannot carry `feature/ISSUE-7-backport-jazzy-ISSUE-42` as written: it hardcodes the `feature/issue-7-backport-` prefix and makes the folder `backport-$base` verbatim, while the gate reads `backport-jazzy-issue-42` (`records_backport_sub 7 feature/ISSUE-7-backport-jazzy-ISSUE-42` prints `/backport-jazzy-issue-42`, checked). The uppercase backport case needs the helper extended (an `ISSUE` prefix option and a lowercased folder) or a dedicated setup; the test should assert the gate passes from `issue-7/backport-jazzy-issue-42/`.

### Summary

Correct, minimal fix with the right tests. The two findings are test-setup detail for the implementer, not plan changes that block work.

### Recommended Actions

- [ ] Test the sibling form in the workspace sandbox with the branch and `headRefName` renamed, asserting the gate passes.
- [ ] Extend `make_bp_sandbox` (prefix case, lowercased folder) or set up the uppercase backport case directly, reading from `backport-jazzy-issue-42/`.

## Checkpoint
**Status**: complete
**When**: 2026-12-10 22:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review verdict ready; its two findings are test-setup guidance, passed to the implement handoff)
**After**: plan
**Decision**: proceed

The implementer follows the plan review: the plain sandbox carries the sibling form (assert the gate passes); the uppercase backport case needs the backport sandbox extended or its own setup.

## Implementation
**Status**: complete
**When**: 2026-12-10 23:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-755 at `d74a4bf3c`

- `merge_pr.sh` classifier: both forms match `issue` in any case (`[Ii][Ss][Ss][Uu][Ee]`, no sed I flag); owning form still first. Header and classifier comment name `feature/ISSUE-<N>-<description>`.
- `test_merge_pr_gate.sh`: `rename_sandbox_branch` helper; (uc) cases for `feature/ISSUE-7-fix-thing` and `feature/agent_workspace-ISSUE-7` assert the gate passes ("approved review at head", merge reached, no record); `make_bp_sandbox` takes `BP_PREFIX` and lower-cases the backport folder; (bp-6) `feature/ISSUE-7-backport-jazzy-ISSUE-42` passes from `issue-7/backport-jazzy-issue-42/`. bp-5 (lowercase) kept.
- Fail-first: the gate suite on the old script gave `test_merge_pr_gate: 298 passed, 3 failed` (the three new cases); with the fix `301 passed, 0 failed`.
- Rest of the merge path checked for the ISSUE form: workspace/project worktree lookup is by exact branch (`find_worktree_for_branch`), the records folder comes from `records_backport_sub` (case-folding), backport base from `wt_branch_backport_base` (case-folding), worktree removal by issue number. Not changed: in a package worktree the owning entry is matched against `owning_branch_of`'s lower-case `feature/issue-<N>`; worktree_create.sh always makes that name there, so no ISSUE-form owning branch arises in that path.

Suites run (each alone): test_merge_pr_gate 301 passed, 0 failed; test_dispatch_phase 295/0; test_merge_pr_root_resolution 6/0; test_user_tier_guard 72/0; test_merge_pr 187/0; test_records_sandbox 147/0; test_package_issue_loop 256/0; test_project_documents 204/0; test_skill_paths 321/0; test_checkpoint_269 43/0; test_merge_pr_skill 294/0; test_records_write_gate 74/0; test_project_registry 429/0; test_worktree_main_root 250/0.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 23:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-755 at `550688d68`
**Base**: main
**Depth**: Standard (reason: ~70 changed lines in scripts and tests, excluding work-plan records)
**Must-fix**: 0 | **Suggestions**: 4
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

### Findings
- [x] (suggestion) Rewrap the 126-char classifier comment line (flagged by Claude, gemini) — `.agent/scripts/merge_pr.sh:883`
- [x] (suggestion) Test hygiene: rename_sandbox_branch's comment says origin's copy is renamed but the old ref stays; bp-6's file-exists check is tautological and lacks the "would have refused" assertion (uc) has — `.agent/scripts/tests/test_merge_pr_gate.sh:456-463,553-561`
- [x] (suggestion) The (uc) `feature/agent_workspace-ISSUE-7` case runs in the workspace sandbox, so it proves only the sibling-form regex, not the package path; narrow its label — `.agent/scripts/tests/test_merge_pr_gate.sh:464-474`
- [ ] (suggestion) Out of scope, already true for lowercase too (consider a follow-up issue): no digit boundary after `<N>` (feature/issue-7x reads as 7), greedy sibling parse of a second issue-<M>, owning_branch_of returns only lowercase feature/issue-<N> for package worktrees — `.agent/scripts/merge_pr.sh:894-897,1047-1056`

## Checkpoint
**Status**: complete
**When**: 2026-12-10 23:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (three small suggestions before the push, one a test check that cannot fail)
**After**: publish
**Decision**: address

Address suggestions 1 to 3 of the pre-push review: rewrap the classifier comment; make bp-6 able to fail (a would-have-refused check like the (uc) cases) and correct rename_sandbox_branch's comment or behaviour about origin's old ref; narrow the sibling (uc) case's label to what it proves. Suggestion 4 (parse weaknesses that predate this change) goes to the inbox as a follow-up, not this pull request.

## Implementation
**Status**: complete
**When**: 2026-12-10 23:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-755 at `93b7b2127`
**Addressed**: Local Review (Pre-Push) at `550688d68` (2026-12-10 23:22 -05:00)
**Commits**: 2550d794b, db1616fce, 93b7b2127

### Actions
- [x] Rewrapped the long classifier comment line — `.agent/scripts/merge_pr.sh:883`
- [x] bp-6 asserts no "would have refused" (as the (uc) cases do) in place of the always-true file-exists check; rename_sandbox_branch now deletes origin's old feature/issue-7 ref, as its comment says — `.agent/scripts/tests/test_merge_pr_gate.sh`
- [x] The sibling-form (uc) case's label now says it proves the classifier's sibling-form regex in the workspace sandbox, not a package worktree — `.agent/scripts/tests/test_merge_pr_gate.sh`
- [ ] Suggestion 4 (no digit boundary after <N>, greedy sibling parse, owning_branch_of lowercase only) not acted on: parked as a follow-up by the Checkpoint (After: publish, Decision: address); box left open — `.agent/scripts/merge_pr.sh:894-897,1047-1056`

### Checks
- bp-6 can fail: with the classifier temporarily reverted to `[Ii]ssue`, test_merge_pr_gate.sh gave "298 passed, 3 failed" (bp-6 and both (uc) cases: Could not extract issue number); classifier restored before any commit.
- `bash .agent/scripts/tests/test_merge_pr_gate.sh`: "test_merge_pr_gate: 301 passed, 0 failed"
- `bash .agent/scripts/tests/test_merge_pr.sh`: "=== Results: 187 passed, 0 failed ==="
- The merge_pr.sh change is comment-only; the other suites `grep -lwF merge_pr.sh` lists were not run (left to CI on main and the nightly check).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 23:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-755 at `ad17a7de8`
**Base**: main
**Depth**: Standard (reason: ~87 changed lines in merge_pr.sh and its gate test, excluding work-plan records; whole-diff classification for a fix round)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 2 | **Ship**: recommended — no must-fix findings; round-1 suggestions 1-3 verified fixed

### Findings
- [ ] (suggestion) Follow-up, with round 1's parked suggestion 4: case-insensitive matching widens the greedy sibling parse (a lowercase sibling branch naming a later ISSUE-<M> now reads as M) and owning_branch_of stays lowercase-only for package worktrees (codex, gemini) — `.agent/scripts/merge_pr.sh:898,1057`
- [ ] (suggestion) Follow-up: post-merge cleanup removes by `--issue <N>`, not by the PR's head branch, for described branches (already so for lowercase feature/issue-<N>-<desc>); no enforcing-mode case exercises cleanup for them (codex, gemini) — `.agent/scripts/merge_pr.sh:3449`

## Checkpoint
**Status**: complete
**When**: 2026-12-10 23:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 2 approved, 0 must-fix; both suggestions belong to the parked follow-up)
**After**: publish
**Decision**: publish

Suggestion 1 (the greedy sibling parse, now also matching a later capital ISSUE-<M>) and suggestion 2 (cleanup by issue number) join the parked branch-parse follow-up.

## Integrated Review
**Status**: complete
**When**: 2026-12-10 23:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #756 at `cfae605`
**Sources**: 1 (Local Review (Pre-Push) @ `ad17a7d` (covers cfae605 via bookkeeping); no GitHub reviews or comments; no CI)
**Cross-source confirmations**: 0
**CI**: none

### Findings
None open.

### Deferred
- (suggestion, Local Review (Pre-Push) @ `ad17a7d`) Case-insensitive matching widens the greedy sibling parse; owning_branch_of stays lowercase-only — `.agent/scripts/merge_pr.sh`. Parked to the branch-parse follow-up by the Checkpoint at 2026-12-10 23:57 -05:00; predates this change in kind.
- (suggestion, Local Review (Pre-Push) @ `ad17a7d`) Post-merge cleanup removes by `--issue <N>`, not the head branch, for described branches — `.agent/scripts/merge_pr.sh`. Same parked follow-up (Checkpoint 2026-12-10 23:57 -05:00); already true for lowercase feature/issue-<N>-<desc>.
- (suggestion 4, Local Review (Pre-Push) @ `550688d`, stale entry) No digit boundary after <N>, greedy sibling parse, owning_branch_of lowercase only — `.agent/scripts/merge_pr.sh`. Parked by the Checkpoint at 2026-12-10 23:22 -05:00.

### False positives
None.

## Local Review
**Status**: complete
**When**: 2026-12-10 23:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #756 at `cfae6051`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 3

Codex ran (EXIT=0) on the PR's title, URL and diff only. It rated finding 1 must-fix. The lead downgraded it: cleanup by issue number already applies to lowercase `feature/issue-<N>-<desc>` branches, `worktree_remove.sh` refuses uncommitted work without --force, and the PR body defers it. All three findings predate this change.

### Findings
- [ ] (suggestion) Post-merge cleanup removes by issue number (`--issue`), not by the PR head branch; a described branch could take the plain `feature/issue-<N>` worktree — `.agent/scripts/merge_pr.sh:3449`
- [ ] (suggestion) Classifier accepts text right after the digits (`feature/ISSUE-7draft` reads as 7); require a hyphen or end boundary — `.agent/scripts/merge_pr.sh:895`
- [ ] (suggestion) Package path: `owning_branch_of` compares to the lowercase canonical name, so an owning entry on `feature/ISSUE-7-fix-thing` skips the recorded-base diagnostic; untested — `.agent/scripts/merge_pr.sh:1759`

## Integrated Review
**Status**: complete
**When**: 2026-12-11 00:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #756 at `cfae605`
**Sources**: 1 (Local Review @ `cfae605` (cold read, codex); no GitHub reviews or comments; no CI)
**Cross-source confirmations**: 0
**CI**: none

### Findings
None open.

### Deferred
- (suggestion, Local Review @ `cfae605`) Post-merge cleanup removes by `--issue <N>`, not the PR head branch — `.agent/scripts/merge_pr.sh:3449`. Unchanged by this PR (already so for lowercase feature/issue-<N>-<desc>); parked to the branch-parse follow-up by the Checkpoint at 2026-12-10 23:57 -05:00.
- (suggestion, Local Review @ `cfae605`) No digit boundary after <N> (`feature/ISSUE-7draft` reads as 7) — `.agent/scripts/merge_pr.sh:895`. The lowercase regex on main had the same gap; this PR only widens the case class. Parked by the Checkpoint at 2026-12-10 23:22 -05:00 (round 1 suggestion 4).
- (suggestion, Local Review @ `cfae605`) `owning_branch_of` compares to the lowercase canonical name, so a described capital branch skips the package recorded-base diagnostic (report-only) — `.agent/scripts/merge_pr.sh:1759`. Function untouched by this PR; same parked follow-up.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-11 08:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner: "yes" (merge #756, then #754).
