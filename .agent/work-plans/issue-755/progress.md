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
