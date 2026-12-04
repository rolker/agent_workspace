---
issue: 696
---

# Issue #696 — Drop the host's full local test pass from the issue loop

## Issue Review
**Status**: complete
**When**: 2026-12-04 12:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #696

### Scope Assessment

**Well-scoped?** Yes, with a wider file list than the issue names. The issue lists its files and says "and the other files that describe it (`grep -rn "full pass"`)". That grep finds more: `.claude/skills/sitrep/SKILL.md` (a "full local" mention), `.claude/skills/onboard-project/SKILL.md:114`, `.agent/scripts/ci_wait.sh:32`, `.agent/scripts/_project_registry.sh:156`, `.agent/projects.local.example:120` (all three say the workspace's `ci_wait=never` leans on "its local full pass before the merge"), `.agent/scripts/tests/test_dispatch_phase.sh` (5 hits), `.agent/knowledge/research_digest.md`, and the 2026-12 note in `docs/decisions/0005-layered-enforcement-strategy.md:43`. `test_skill_paths.sh` has 27 hits. One pull request can hold all of it; it is wording work plus tests.
**Right repo?** Yes: workspace skills, scripts, rules file and design document.
**Serves**: A safeguard has to earn its cost (README workspace goals) — `docs/design.md#the-design` (the issue-loop section, whichever the plan finds names the host's full pass; `docs/design.md` has 2 hits).
**Design picture?** Changes the issue-loop description in `docs/design.md` (the host stops running the full pass; GitHub CI on main and the nightly check carry it). The owner's decision is quoted in the issue, so no re-ask; the design update is already in scope (ADR-0017).
**Dependencies**: #693 (nightly check, merged, not yet switched on here) is the stated stand-in once on; until then only GitHub CI on main covers the full set. #700 (nightly clone from public repo) is orchestrated alongside; no file overlap expected beyond possibly the rules file.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| A safeguard has to earn its cost | OK | The owner weighed the 5 to 10 minute wait and chose to drop it; the dispatched passes' per-suite runs and all hooks stay. |
| Keep one current design | OK | The `docs/design.md` update is listed and the owner's decision is recorded. |
| Verify before claiming | Action needed | A workspace root with `ci_wait=never` has the host's full pass as its only pre-merge check (`host_standing_rules.md:32`, ADR-0005 note, `ci_wait.sh:32`). Dropping it leaves that case with no merge check at all. The plan must say what the workspace's own `ci_wait` is (read `project_setting.sh`/`ci_wait.sh`, do not assume) and, if it is `never`, either state that the merge then rests on post-merge CI and the nightly check, with the owner's veto, or keep the workspace on `wait`. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0005 (layered enforcement) | Yes | Its 2026-12 note names the local full pass as the check under `ci_wait=never`; needs a cross-reference addendum per ADR-0008, not a rewrite. |
| ADR-0013 (progress.md entry types) | Maybe | Step 9 "The record" of run-issue defines full-pass record entries; check the entry vocabulary and `review_progress.sh` readers still hold when the entry stops being written. |
| ADR-0017 (design document is current picture) | Yes | Update `docs/design.md` in the same change. |
| ADR-0014 (in-process phase handoff) | Watch | `dispatch_phase.sh` Hook-rule text changes; the handoff behaviour does not. |

### Consequences

- `host_standing_rules.md` rows that cite step 7 and step 9 by name (the full-pass row, its source column, the manifest-work section lines 56 and 59 mentioning "failed full pass" and "full-pass fix, no second round") need consistent edits, including the `address` route for a failed host pass, which disappears.
- `run-issue` routing that reads a host-written failure (`merge` and `findings` entries, "It fails again") loses a producer; check `review_progress.sh` and `next` for code that expects it.
- `test_skill_paths.sh` and `test_dispatch_phase.sh` assert the wording and need updating with the text.
- `onboard-project/SKILL.md`, `_project_registry.sh` and `projects.local.example` describe `ci_wait=never` by contrast with the workspace's full pass; reword.

### Recommendations

- Widen the checklist to the files the grep finds beyond the issue's list (sitrep, onboard-project, ci_wait.sh, _project_registry.sh, projects.local.example, test_dispatch_phase.sh, research_digest.md, ADR-0005 addendum).
- Settle the workspace `ci_wait=never` case in the plan and bring it to the owner for veto: with the full pass gone, merges there depend on GitHub CI after merge and the nightly check, so a bad merge to main is caught afterward, not before.
- Keep the manifest tool's pre-merge suite out with the rest, as the issue proposes, and name that in the plan for his veto; the issue asks for this.
- Make the post-merge failure path concrete: check that the sit-rep actually reports a failing GitHub CI run on main (and the nightly result once on), since the issue relies on "a failure shows in the sit-rep".

### Actions
- [ ] A workspace root with `ci_wait=never` has the host's full pass as its only pre-merge check (`host_standing_rules.md:32`, ADR-0005 note, `ci_wait.sh:32`). Dropping it leaves that case with no merge check at all. The plan must say what the workspace's own `ci_wait` is (read `project_setting.sh`/`ci_wait.sh`, do not assume) and, if it is `never`, either state that the merge then rests on post-merge CI and the nightly check, with the owner's veto, or keep the workspace on `wait`.
- [ ] Widen the checklist to the files the grep finds beyond the issue's list (sitrep, onboard-project, ci_wait.sh, _project_registry.sh, projects.local.example, test_dispatch_phase.sh, research_digest.md, ADR-0005 addendum).
- [ ] Settle the workspace `ci_wait=never` case in the plan and bring it to the owner for veto: with the full pass gone, merges there depend on GitHub CI after merge and the nightly check, so a bad merge to main is caught afterward, not before.
- [ ] Keep the manifest tool's pre-merge suite out with the rest, as the issue proposes, and name that in the plan for his veto; the issue asks for this.
- [ ] Make the post-merge failure path concrete: check that the sit-rep actually reports a failing GitHub CI run on main (and the nightly result once on), since the issue relies on "a failure shows in the sit-rep".

## Checkpoint
**Status**: complete
**When**: 2026-12-04 16:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the wider file list is mechanism; the ci_wait point is already the owner's decision)
**After**: issue-actions
**Decision**: proceed

The review's point 2 is settled, not open: the workspace's ci_wait is never, and the owner chose "Drop it now" knowing that GitHub CI runs on main after the merge ("This is the kind of test I don't want to have to wait on, especially if we run it nightly"). The plan states it as his decision and does not keep the workspace on wait. The wider file list is in scope.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 16:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-696/plan.md` at `53f4bcdb`

Remove the host's full pass (at publish, before the merge question and on the merge answer, with its trial merge and manifest suite) from run-issue, orchestrator, address-findings, dispatch_phase.sh, the rules file, the ci_wait comments, design.md (Review loop, Merge gate) and an ADR-0005 note, as the owner's 2026-12-04 "Drop it now"; no script reads the full-pass records, so next and review_progress.sh are unchanged. The manifest suite's pre-merge run goes too, listed for his veto (CI on main runs it).
