---
issue: 638
---

# Issue #638 — Sitrep reads a tag sharing the default branch name

## Issue Review
**Status**: complete
**When**: 2026-12-03 14:01 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)

**Issue**: #638

### Scope Assessment

**Well-scoped?** Yes. Qualify sitrep's local default-branch reads and add a collision fixture.
**Right repo?** Yes. The helper, skill, and tests are workspace-owned.
**Serves**: Trust, control and information — `docs/design.md#documentation-layers` (accurate default-branch facts).
**Design picture?** No change. The existing design already requires reads from the default branch.
**Dependencies**: None identified.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Verify before claiming | Aligned | The reviewer reproduced the collision with a tag and branch on different commits. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0013 | Yes | Record the drive on the issue timeline. |

### Consequences

- Preserve the short branch name for display and remote-tracking ref construction.
- Cover the local Git reads with a distinguishing regression fixture.

### Actions

None.

## Plan Authored
**Status**: complete
**When**: 2026-12-03 14:04 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)
**Plan**: `.agent/work-plans/issue-638/plan.md` at `a0f4eb32`

Use qualified local branch refs for sitrep reads and cover collisions with an older same-named tag.

## Plan Review
**Status**: complete
**When**: 2026-12-03 14:05 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)
**Verdict**: ready
**Plan**: `.agent/work-plans/issue-638/plan.md` at `a0f4eb32`

The independent plan reviewer found no blockers. The fixture must make a stale tag produce distinguishable history and roadmap results.

## Checkpoint
**After**: plan
**Decision**: proceed
**Decided-by**: host (independent plan review ready)
**When**: 2026-12-03 14:05 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)

## Implementation
**Status**: complete
**When**: 2026-12-03 14:11 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)
**Branch**: feature/issue-638 at `c51dce54`

Qualified local default-branch reads in the root helper and sitrep recipe. Regression fixtures cover history, origin distance, and carried-work reads when a same-named tag points elsewhere.

Targeted checks passed: test_sitrep_root.sh (94), test_sitrep_checks.sh (312), test_sitrep_carried.sh (78), test_skill_paths.sh (293), and git diff --check. The new root and recipe assertions failed before the fix.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 14:27 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)
**Verdict**: approved

**Branch**: feature/issue-638 at `8314530b`
**Base**: origin/main
**Depth**: Standard (skill recipe and regression tests)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 1 | **Ship**: recommended — no actionable findings remain

### Findings
- [ ] No issues found. LGTM.

### Review coverage
- Codex: independent source review and narrow recheck approved.
- Gemini (Antigravity): completed; the default branch contract and the guarded call sites were verified against source.
- Claude: completed; fixed the midnight-sensitive assertions and clarified the existing ref argument. The qualified ref is retained in diagnostics for precision.

## Checkpoint
**After**: publish
**Decision**: publish
**Decided-by**: host (pre-push review approved and full publish checks passed)
**When**: 2026-12-03 14:38 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)

## Local Review
**Status**: complete
**When**: 2026-12-03 15:20 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)
**Verdict**: approved

**PR**: #679 at `4ee2886e`
**Depth**: Standard (cold read, cross-model only: Codex source review)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 15:20 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)
**Reviews-read**: none

**PR**: #679 at `4ee2886e`
**Sources**: 3 (pre-push review, cold read, CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings.

Full pass: passed on 6818e2a48954a9c9d8488401f9d00e170a1fec48, contains main 08fe9ea642196522a6549893cbc6696764a41c3e

## Checkpoint
**After**: merge
**Decision**: merge
**Decided-by**: owner
**When**: 2026-12-03 15:24 -0500
**By**: Codex CLI Agent (gpt-6.2-sol)

Owner: merge it

Full pass: passed on 6818e2a48954a9c9d8488401f9d00e170a1fec48, contains main 08fe9ea642196522a6549893cbc6696764a41c3e
