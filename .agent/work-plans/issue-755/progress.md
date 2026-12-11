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
