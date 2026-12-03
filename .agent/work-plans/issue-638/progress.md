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
