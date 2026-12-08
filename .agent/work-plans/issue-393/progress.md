---
issue: 393
---

# Issue #393 — Records lookup: one place that says where a project's work plans and timelines live

## Issue Review
**Status**: complete
**When**: 2026-12-08 14:25 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #393

### Scope Assessment

**Well-scoped?** No. The issue has grown to three separable pieces (see Recommendations): the lookup and untracked-record handling (mechanisms 1 and 3 with the one rule), the merge gate and the "should the timeline live on the code branch" question (mechanism 2 and the 2026-11-23 comment, which is a design discussion, not a patch), and the 2026-12-08 home-repository decision. The first alone is one PR-sized change only if the second is decided first or kept out.
**Right repo?** Yes. Workspace scripts, `docs/design.md` and settings grammar.
**Serves**: Light touch on projects (records outside a project that wants no footprint) and Flexibility; `docs/design.md#worktrees` (Target) and `docs/design.md#registry-and-adapters` for the settings keys.
**Design picture?** Changes Worktrees (Target). Checked state on main today: #332 landed (closed). The three records keys (`location`, `location_path`, `tracking`) are validated in `_project_registry.sh` (`_project_records_combination`, `project_records_default`, `_PROJECT_RECORDS_KEYS`), only (project, project) is honoured, and every refusal cites `PROJECT_RECORDS_LOOKUP_ISSUE="#393"`. Nothing of mechanisms 1 to 3 exists; no script reads those keys, and no `home` or "which repository" key exists. The design text still lists the mechanism-1 line numbers from 2026-10; the issue body's numbers (e.g. `progress_append.sh:87`, `dispatch_phase.sh:362,...`) differ from the design's (`progress_append.sh` 107, `dispatch_phase.sh` 555, 601, ...), so both have drifted and must be re-found by search before planning, not copied. The new decision (one home repository per multi-repository project) changes the Target: today `location=project` means "in the project repository", which has no meaning for a project whose root is a plain folder holding several repositories.
**Dependencies**: Blocks #723 (research and inspiration tracking, open) for its public project records. Related: #551 (closed; where goals, design and roadmap live, which named a possible shared lookup), #462, #520, #521, #523, #529 (per-symptom fixes the 2026-11-23 comment suggests holding), #544 (GitHub-optional backends). #332 is closed, so the "until this lands" state is the live one.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Action needed | The Worktrees Target must gain the home-repository rule (owner decision on #393, 2026-12-08) and the owner's answer on whether the timeline stays on the code branch, in the same change that builds either. The home-repository decision is recorded, so no re-ask; the timeline question is open and goes to the owner. |
| Only what's needed | Watch | Mechanism 2 and the "off the code branch" question can reshape or remove the bookkeeping rules; building mechanism 1 first against the on-branch assumption risks a second pass. Decide the question before the merge-gate half. |
| Put each thing at the level it applies to | Action needed | The home-repository key is project-level and names a repository; its name, its values (`owner/repo` as `test_suite_repo` does, or a repository name from the project's own manifest) and how a project with one repository leaves it unset are not specified. |
| Ask about what matters, and show how much | Watch | The 2026-11-23 comment says "nothing here is decided". The default for everyone (not only projects that opt out) is the question that matters most and needs the owner. |
| A safeguard has to earn its cost | Watch | Mechanism 2 (same-reviewed-state rule) exists because the record moves the head after review; a records location off the branch would drop it. Avoid building a cross-repository walk before knowing if it is needed. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0013 (progress.md vocabulary) | Yes | The lookup changes where entries are written; entry vocabulary stays, and "write via `progress_append.sh`" must still hold. |
| 0014 (phase handoff) | Yes | `dispatch_phase.sh` reads the timeline from the worktree for the exit check and the resumed session; the handoff contract must carry the looked-up path. |
| 0016 (session roots) | Yes | The records location counts as the root's own (named bend of "a session works only under its root"); a home repository outside the session's start folder needs the same treatment. |
| 0011 / 0012 (adapter contract, worktree composition) | Watch | If the home repository is derived from the manifest, that knowledge belongs behind an adapter verb, not in generic scripts. |
| 0017 (design is the current picture) | Yes | Worktrees Target and Registry and adapters change in the same PR. |
| 0022 (a part owns its inside) | Watch | If the manifest tool's design is cited for the home-repository choice, cite it as `<path>/design.md#<section>`. |

### Consequences

- `_project_registry.sh`: stop refusing other combinations, drop `PROJECT_RECORDS_LOOKUP_ISSUE` citations and the "not yet honoured" flag in `project_setting.sh check`.
- Every reader and writer of `<worktree>/.agent/work-plans/issue-N/`: `progress_append.sh`, `review_progress.sh`, `dispatch_phase.sh`, `merge_pr.sh`, `_resolve_work_plans_dir.sh`, `cross_model_review.sh --work-plans-dir`, `worktree_create.sh --workflow` scaffold, and the skills that cite the path; found by search at plan time.
- `docs/design.md` Worktrees Target, Registry and adapters, the change log; `onboard-project` (accepts the other combinations; the zero-footprint roadmap rows, D6 on #332); `project_setting.sh` tests.
- #723 can proceed on its public project records once the home-repository key exists.

### Recommendations

- Split this issue into three. (1) Records lookup: mechanisms 1 and 3 and the one rule, honouring `location`, `location_path` and `tracking`, acceptance by the single-repository project shape; keep this issue for it. (2) The merge gate and "should the timeline live off the code branch" (mechanism 2 plus the 2026-11-23 comment): a design discussion first (`/design-discussion`), and hold #520, #529, #521, #523 as that comment suggests. (3) The home repository for a multi-repository project, as its own small issue that #723 depends on: one project key naming the repository, a default for project-wide records, targeted records allowed in another of the project's repositories, and the lookup reading it.
- Sequence: decide (2) before building the merge-gate half of (1); (3) can land first, since it only adds a key and a rule, and it unblocks #723.
- Ask the owner for the home-repository key's name and form (a name taken from the project's own manifest, or `owner/repo` as `test_suite_repo` is), whether it is optional for a single-repository project (inferred), and what a project with a non-git root does when the key is unset (refuse, or ask at onboarding).
- Ask the owner whether the default records location for projects with pull requests should move off the code branch (the 2026-11-23 question), since it decides what mechanism 2 becomes.
- Refresh the mechanism-1 caller list by search (the line numbers in the issue body and in `docs/design.md` have both drifted) before the plan is written.

### Actions
- [ ] The Worktrees Target must gain the home-repository rule (owner decision on #393, 2026-12-08) and the owner's answer on whether the timeline stays on the code branch, in the same change that builds either. The home-repository decision is recorded, so no re-ask; the timeline question is open and goes to the owner.
- [ ] The home-repository key is project-level and names a repository; its name, its values (`owner/repo` as `test_suite_repo` does, or a repository name from the project's own manifest) and how a project with one repository leaves it unset are not specified.
- [ ] Split this issue into three. (1) Records lookup: mechanisms 1 and 3 and the one rule, honouring `location`, `location_path` and `tracking`, acceptance by the single-repository project shape; keep this issue for it. (2) The merge gate and "should the timeline live off the code branch" (mechanism 2 plus the 2026-11-23 comment): a design discussion first (`/design-discussion`), and hold #520, #529, #521, #523 as that comment suggests. (3) The home repository for a multi-repository project, as its own small issue that #723 depends on: one project key naming the repository, a default for project-wide records, targeted records allowed in another of the project's repositories, and the lookup reading it.
- [ ] Sequence: decide (2) before building the merge-gate half of (1); (3) can land first, since it only adds a key and a rule, and it unblocks #723.
- [ ] Ask the owner for the home-repository key's name and form (a name taken from the project's own manifest, or `owner/repo` as `test_suite_repo` is), whether it is optional for a single-repository project (inferred), and what a project with a non-git root does when the key is unset (refuse, or ask at onboarding).
- [ ] Ask the owner whether the default records location for projects with pull requests should move off the code branch (the 2026-11-23 question), since it decides what mechanism 2 becomes.
- [ ] Refresh the mechanism-1 caller list by search (the line numbers in the issue body and in `docs/design.md` have both drifted) before the plan is written.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: issue-actions
**Decision**: proceed

Owner answered "Split as proposed": this issue keeps the records lookup (mechanisms 1 and 3, the one rule, honouring location, location_path and tracking; acceptance: a single-repository project). The merge gate's reading (mechanism 2) and the off-branch question moved to #727 (design discussion); the home repository moved to #726. The plan covers only what stays here, and builds nothing that assumes the answer #727 will give.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:23 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-393/plan.md` at `6e7e0293`

Two PRs: a pure refactor routing every reader and writer through one lookup (`records_root`/`records_dir` in `_resolve_work_plans_dir.sh`, fed by a new settings reader), then honouring location, location_path and tracking (untracked, repo, the one rule) with design and skills updated. Mechanism 2 (#727) and the home repository (#726) are out. Three open questions for the owner (tracking=repo push moment, where untracked project records live, outside layout).

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #393 — Records lookup: one place that says where a project's work plans and timelines live
**Plan**: `.agent/work-plans/issue-393/plan.md` at `6e7e0293`
**Branch**: `feature/issue-393`

Reviewed with the host's directions on the three open questions taken as given: `tracking=repo` commits on the records clone's current branch and never pushes; `location=project tracking=untracked` keeps records in the project root checkout; the default combination and outside layout stay provisional.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Narrowed to mechanisms 1 and 3 and the one rule as the checkpoint says; two pull requests (pure refactor, then the settings) is the right split. |
| Issue alignment | Needs work | Covers the narrowed issue. Serves: "Light touch on projects ... and Flexibility, under `docs/design.md#worktrees` (Target)" (both anchors exist: `## Worktrees` line 712, `## Registry and adapters` line 458). But mechanism 3 as planned cannot pass the merge gate or the plan-sha correlation (findings 1, 2). |
| File targeting | Needs work | Caller list misses `_bookkeeping.sh` (line 239 builds `.agent/work-plans/issue-${issue}/*`) and `progress_read.py`; the refusal tests are in `test_project_file.sh`, `test_register_project.sh` and `test_project_integration_audit.sh`, not `test_project_registry.sh` (0 matches). |
| Consequences | Needs work | The records write rule (#437) refuses the very places the plan writes to (finding 1). |
| Principle alignment | Needs work | "Verify before claiming": several claims do not match the code (findings 1, 3, 4, 5). |
| ADR compliance | Good | 0013, 0014, 0016, 0017 named; 0011/0012 rightly not triggered for single-repository. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences]** The write rule blocks both new write places. `records_path --write` → `_wpd_write_guard` → `_wpd_checkout_is_issue` (`_resolve_work_plans_dir.sh` 321-405) refuses any checkout on its default branch and any checkout whose branch is not `feature/issue-<N>` and whose folder is not `issue-*-<N>`. The project root checkout (direction 2, `location=project tracking=untracked`) is on its default branch, and the records clone (direction 1, `tracking=repo`, "commits on the clone's current branch") is on its own branch, so every append there is refused today. The plan says only that `records_path` "keeps its checkout guard for the in-checkout case and validates an outside path by shape". Resolution: state the new write rule for each combination (which checkout and branch a write may land in, for project/untracked and outside/repo), that `records_path` must recognise a looked-up records root as such, and test each refusal and each pass in `test_records_write_gate.sh`.
2. **[Issue alignment]** Untracked records break two committed-record dependencies the plan does not mention. (a) `review_progress.sh plan-sha` "refuses an uncommitted plan" (line 74-76, `cmd_plan_sha`), and the Plan Authored / Plan Review entries correlate by that SHA; with `tracking=untracked` there is no plan commit. (b) The merge gate needs a progress.md committed at origin's head (`merge_pr.sh` 1105-1200, "no progress.md ... committed at origin's branch"). The plan has `merge_pr.sh` refuse every non-(project, project) combination citing #727, yet also plans `test_merge_pr.sh` "worktree removal keeps untracked records", which a refused merge never reaches. Resolution: say what stands in for the plan SHA when records are untracked (or that `plan-sha` is skipped and why), state plainly that a project with untracked or outside records cannot merge through `merge_pr.sh` until #727, and drop or re-aim the contradictory merge test (prove survival through `worktree_remove.sh` instead).
3. **[File targeting]** `_bookkeeping.sh` (line 239, the bookkeeping pathspec `.agent/work-plans/issue-${issue}/*`) and `progress_read.py` are missing from the caller list, which the plan says was "found by search". Resolution: add them, and say for each whether it reads a path (route through the lookup) or only matches a pattern for in-branch bookkeeping (stays as is while #727 is open).
4. **[File targeting]** The tests that pin today's refusal and "not yet honoured" warning are `test_project_file.sh` (11 matches), `test_register_project.sh` (1) and `test_project_integration_audit.sh` (2); `test_project_registry.sh` has none. `project_setting.sh` also documents and returns exit 3 "records settings not yet honoured (#393)" (lines 63-87, 282). Resolution: list those tests and `project_setting.sh`'s exit-3 contract (and its callers) in Files to Change.
5. **[Consequences]** `records_root` needs to know which registered project a checkout belongs to, and the plan does not say how. Resolution: name the mapping (for example `session_root.sh`'s `root_of` or a registry match by git common dir) and what happens for an unregistered checkout.
6. **[Approach]** The outside layout ("`issue-N/` under the configured path") does not match `records_path`'s shape regex `(^|/).agent/work-plans/issue-<N>`; a path that does not match is printed unchanged with no check ("Neither matching: no timeline"). Resolution: either keep `.agent/work-plans/issue-N/` inside the records location so the existing gate applies, or state the new shape check and test that an outside path is not waved through.
7. **[Approach]** Step 3 has `project_setting.sh set` write `.git/info/exclude` in the project clone, a new side effect of a settings write. Minor: say it is idempotent, what it does when the clone is absent, and that `project_integration_audit.sh`'s existing `work-plans-not-ignored` check (line 897) is the verifier.

### Summary

The split, approach shape and test plan are sound, but the plan's two new write places are both refused by the existing #437 write rule, and untracked records cannot meet the plan-sha correlation or the merge gate; the plan must state the rule changes and the merge limitation before implementation. Several caller and test claims do not match the code.

### Recommended Actions

- [ ] State the write rule per combination (project root checkout for project/untracked, records clone's current branch for outside/repo) and how `records_path --write` admits a looked-up records root; test both pass and refusal.
- [ ] Say what replaces the plan SHA for untracked records, state that untracked or outside records cannot merge through `merge_pr.sh` until #727, and drop or re-aim the `test_merge_pr.sh` survival test to `worktree_remove.sh`.
- [ ] Add `_bookkeeping.sh` and `progress_read.py` to the callers, saying which stay pattern-only while #727 is open.
- [ ] Replace `test_project_registry.sh` with `test_project_file.sh`, `test_register_project.sh` and `test_project_integration_audit.sh`, and list `project_setting.sh`'s exit-3 contract.
- [ ] Name how `records_root` maps a checkout to its registered project.
- [ ] Pick the outside layout's shape so the records gate checks it, or state and test the new shape check.
- [ ] Say the `.git/info/exclude` write is idempotent and what happens when the clone is absent.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the plan review found must-fixes; revise is a host token at plan)
**After**: plan
**Decision**: revise

Revise the plan per the Plan Review's six must-fixes and its directions, and the minor point: state the write rule for each records combination and test each refusal and pass in test_records_write_gate.sh; say what stands in for the plan SHA for untracked records and state plainly that a project with untracked or outside records cannot merge through merge_pr.sh until #727, dropping or re-aiming the contradictory merge test; add _bookkeeping.sh and progress_read.py to the callers; name the right refusal suites and keep project_setting.sh's exit 3 contract; say how records_root finds a checkout's registered project; keep .agent/work-plans/issue-N/ inside the outside path or state and test a new shape check; say the .git/info/exclude write is idempotent and what it does with no clone. The host's three directions from the previous dispatch stand.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:27 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-393/plan.md` at `57ed8dd3`

Revision per the Plan Review: a write rule per records combination (the guard admits a looked-up records root), `plan-sha` for untracked records as a content hash, the stated limit that outside or untracked records cannot merge through `merge_pr.sh` until #727, `_bookkeeping.sh` and `progress_read.py` named as callers (no change), the right refusal test suites, project root mapping through `registry_resolve_session_dir`, the outside layout keeping `.agent/work-plans/issue-N/`, and an idempotent exclude write.
