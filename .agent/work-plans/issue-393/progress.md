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

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #393 — Records lookup: one place that says where a project's work plans and timelines live
**Plan**: `.agent/work-plans/issue-393/plan.md` at `57ed8dd3`
**Branch**: `feature/issue-393`

Second review, of the revision. Scope as narrowed by the owner (records lookup only; #727 and #726 out). Host decision taken as given, for the owner's veto: for untracked records `plan-sha` prints a content hash of plan.md, with a note saying which kind it printed.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Mechanisms 1 and 3 and the one rule, single-repository shape; two pull requests (refactor, then settings). |
| Issue alignment | Needs work | Serves: "Light touch on projects (records outside a project that wants no footprint) and Flexibility, under `docs/design.md#worktrees` (Target)" (anchor exists). The earlier six must-fixes are addressed in text, but the write rule does not cover (outside, untracked), the zero-footprint default (finding 1). |
| File targeting | Needs work | `plan-task`'s own commit of plan.md is missing (finding 2); three scripts that cite `PROJECT_RECORDS_LOOKUP_ISSUE` or test exit 3 are missing (finding 4). |
| Consequences | Needs work | Findings 1 to 3. |
| Principle alignment | Needs work | "Verify before claiming": the `wt_ensure_exclusion` and `plan-sha` shape claims do not quite match the code (minor points); a registry read failure falls back silently (finding 3). |
| ADR compliance | Good | 0013, 0014, 0016, 0017 named; 0011/0012 rightly not triggered. |
| ROS conventions | N/A | Workspace plan. |

Checked and confirmed: `registry_resolve_session_dir` (`_project_registry.sh` 724) exists, and the default worktrees directory is `<project>/worktrees` (`registry_worktree_dir` 665-686), so an issue worktree maps to its project; `_bookkeeping.sh` 239; `cmd_plan_sha` refuses an uncommitted or untracked plan (`review_progress.sh` 766-771); `project_setting.sh` exit 3 (63-87, 282); `work-plans-not-ignored` (`project_integration_audit.sh` 897); `--git-path info/exclude` is the common dir, so the line is shared by the clone's worktrees; `merge_pr.sh` builds the literal path at 1105, 1304-1312, 1386, 1515 and 1537.

### Findings

1. **[Consequences]** The write rule does not cover (outside, untracked). The plan calls its location "the records clone ... (on its current branch)", but an untracked outside location need not be a git checkout: the provisional default is the sibling `<clone>-records` (`project_records_default`), and the design allows untracked records under the workspace's ignored scratchpad, which sits inside the workspace checkout on its default branch. `_wpd_write_guard` refuses a path in no git checkout as its first check, `records_path --write`'s named-versus-physical check needs a git top, and `records_dir` refuses a non-git dir; for a folder inside another checkout, "the checkout holding the path" is the workspace, not the records root. Resolution: define the records root for (outside, untracked) as a directory (git or not), have `records_dir` and the write guard admit the looked-up root by its physical path rather than by checkout top, and test a non-git folder and a folder inside another checkout in `test_records_write_gate.sh`.
2. **[File targeting]** `plan-task` commits the plan itself: `.claude/skills/plan-task/SKILL.md` 350-353 runs `git add "$WORK_PLANS_DIR/plan.md"` and `git commit` in the worktree. With (project, untracked) the path is ignored (`git add` refuses it); with (outside, *) it is outside the worktree's repository. The same text says `plan-sha` "never a blob SHA" and "refuses an uncommitted plan". The plan names only `progress_append.sh` and `persist` for skipping the commit, and its acceptance scenario runs "plan" against an outside project. Resolution: name plan-task's commit step (and any other skill that commits records, found by search) with its behaviour per tracking (no commit for untracked, commit in the records clone for repo), and update its `plan-sha` text.
3. **[Consequences]** The project lookup can fall back silently. The plan has `records_root` call `registry_resolve_session_dir "$WS_ROOT" <checkout>` and give "today's answer" when no entry owns the checkout. The registry is per machine and lives only in the main workspace checkout (`project_setting.sh` 112-121 and `session_root.sh` 105-107 both read it from there); run from a workspace worktree, `$WS_ROOT` has no registry, every project looks unregistered, and records go into the issue worktree against the settings. The function also returns 2 on a registry parse error. Resolution: say the registry is read from the main checkout, and that a parse error (2) refuses rather than falling back; test both.
4. **[File targeting]** Removing `PROJECT_RECORDS_LOOKUP_ISSUE` and the exit-3 meaning reaches three scripts the plan does not list: `dashboard.sh` 204-209 (tests rc 3, cites the variable), `registration_verify.sh` 126-133 (same), and `register_project.sh` 1203 (its refusal cites the variable). Resolution: list them in Files to Change with what each becomes, rather than leaving them to a build-time grep.

Minor:
- `wt_ensure_exclusion` is defined in `_worktree_helpers.sh` 267-287 (worktree_create.sh 986 calls it). It is idempotent (`grep -qxF` before appending) but silently does nothing for a non-git root, an unregistered name or a parent; the plan's notice, and adding the line "when the records are first written", are new behaviour. Name which script adds the line at first write (it is not in Files to Change).
- `merge_pr.sh`: the Files row says "cleanup keeps untracked records", which contradicts the refusal up front; and "(project, project, tracked)" is not a combination name (the pair is location, tracking = project, project). The refusal must leave workspace PRs (no registry entry) passing; test that.
- `plan-sha` prints `%h` (abbreviated), so a 40-hex `git hash-object` is not "the same shape"; say what length is printed and check that `round`, `persist` and dispatch compare it as they do a commit SHA.
- `progress_append.sh`'s replay guard (121-147) treats "nothing staged" as "already committed"; for untracked records say how a re-run behaves (no duplicate entry, exit 0).
- `records-two-places` checks the project root only (`project_integration_audit.sh` 904, 908), not issue worktrees; say where step 5's stray copy is planted.

### Summary

The revision answers the earlier six must-fixes, and what it says about `merge_pr.sh` holds against the code. Four gaps remain. The zero-footprint default (outside, untracked) is still refused by the write guard. plan-task commits the plan by hand. The registry lookup can fall back silently to the worktree path. And three scripts that cite the constant being removed are not listed.

### Recommended Actions

- [ ] Define the (outside, untracked) records root as a directory, git or not, and admit it by physical path in `records_dir` and the write guard; test a non-git folder and a folder inside another checkout.
- [ ] Name plan-task's `git add`/`git commit` of plan.md (and any other records committer) with per-tracking behaviour, and update its `plan-sha` text.
- [ ] Read the registry from the main workspace checkout and refuse on a registry parse error; test both.
- [ ] Add `dashboard.sh`, `registration_verify.sh` and `register_project.sh` to Files to Change.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the second plan review found four must-fixes; second host revise in a row, so the next plan answer is the owner's)
**After**: plan
**Decision**: revise

Revise the plan per the second Plan Review's four must-fixes and five minor points: admit the looked-up (outside, untracked) root by its physical path, including a non-git folder and a folder inside another checkout, with tests; name each records committer (plan-task's own git add/commit of plan.md included) and how it behaves per tracking, and fix the plan-sha text; read the registry from the main checkout as session_root.sh does, refuse on rc 2, with tests; add dashboard.sh, registration_verify.sh and register_project.sh to Files to Change. Minor: name the script that writes the exclude line on first write; drop the contradictory merge_pr.sh cleanup row and use real combination names; say plan-sha's abbreviated form for the content hash; state progress_append.sh's replay guard for untracked records; make records-two-places check every configured place.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-393/plan.md` at `213ba074`

Second revision per the Plan Review: the write rule admits the looked-up records root by its physical path (a non-git folder and a folder inside another checkout included) and refuses the worktree copy when the root is elsewhere; every records committer (plan-task's own commit, the run-issue host's and address-findings' commits, progress_append.sh, persist) behaves per tracking; the registry is read from the main workspace checkout and a parse error or missing main checkout refuses; dashboard.sh, registration_verify.sh and register_project.sh are listed. Minor points: a new exclusion helper called by project_setting.sh set and worktree_create.sh, real combination names and no cleanup row for merge_pr.sh, plan-sha's 12-character content hash, the untracked replay guard, and records-two-places checking the project's worktrees.

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #393 — Records lookup: one place that says where a project's work plans and timelines live
**Plan**: `.agent/work-plans/issue-393/plan.md` at `213ba074`
**Branch**: `feature/issue-393`

Third review, of the second revision. Scope as narrowed by the owner (records lookup only; #727 and #726 out). Host directions taken as given, including the content hash for untracked records' plan-sha.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Mechanisms 1 and 3 and the one rule, single-repository shape; two pull requests. |
| Issue alignment | Good | Serves: "Light touch on projects (records outside a project that wants no footprint) and Flexibility, under `docs/design.md#worktrees` (Target)". Both goals exist (README `### Flexibility`, `### Light touch on projects`); `## Worktrees` (712) and `## Registry and adapters` (458) exist. All four earlier must-fixes and the five minor points are answered. |
| File targeting | Good | Every user of `PROJECT_RECORDS_LOOKUP_ISSUE` / exit 3 is listed (grep: `project_setting.sh`, `dashboard.sh`, `registration_verify.sh`, `register_project.sh`, `_project_registry.sh`). Committers (plan-task 350-353, run-issue 716, address-findings) named. |
| Consequences | Needs work | The new write rule drops the "caller is the issue's own checkout" test when B is elsewhere (finding 1). |
| Principle alignment | Good | Registry read failures refuse; one function holds the location. |
| ADR compliance | Good | 0013, 0014, 0016, 0017 named; 0011/0012 rightly not triggered. |
| ROS conventions | N/A | Workspace plan. |

Checked against the code and confirmed: `_project_registry.sh` 909, 1224, 1240, 2807, 2817, 3058, 724 (rc 1 no entry, rc 2 parse error), 824 and `registry_main_checkout_fallback`; `_resolve_work_plans_dir.sh` 209, 358-368, 414, 453-470 (git top in the named-versus-physical test), 474 (refuses a non-git dir), 499-534; `progress_append.sh` 94, replay guard 121-147; `cmd_plan_sha` 742 (`%h` at 760, 773); `progress_read.py` `[0-9a-fA-F]+` (172); plan ids are compared only as strings (`run-issue` 1320-1323, `merge_pr.sh` compares only PR/branch head SHAs); `wt_ensure_exclusion` 267-287 (`grep -qxF`), called at `worktree_create.sh` 986; `project_integration_audit.sh` 891-909 (`records-two-places` checks only `$PROOT_ABS`); `dashboard.sh` 204-210, `registration_verify.sh` 126-136, `register_project.sh` 1197-1205; `_bookkeeping.sh` 239; `session_root.sh` 105 and `project_setting.sh` 115-121 read the main checkout's registry.

### Findings

1. **[Consequences]** The new write rule (step 2) admits a write "exactly when the physical path is under `phys(B)/.agent/work-plans/issue-N` and the named path ... resolves to `phys(B)`" whenever B is not the caller's checkout top. That drops the half of the #437 rule that a timeline write happens only from issue N's own checkout (`_wpd_checkout_is_issue` on the caller's top: `feature/issue-N` or folder `issue-*-N`, never the default branch). With records outside, a session in issue M's worktree or in the project root checkout could append to issue N's timeline, which today is refused. Resolution: when B is elsewhere, keep `_wpd_checkout_is_issue` on the caller's (`from`) checkout top in addition to the path test, and add to `test_records_write_gate.sh` a refusal for a write to issue N's outside records from issue M's worktree and from the project root checkout.

Suggestions and directions for the implementer (not must-fixes):
- Test isolation: the lookup reads the registry of the scripts' main checkout. Existing suites that source the resolver or run `progress_append.sh` / `review_progress.sh` in temporary repositories will then read the machine's real `projects.local` (and a parse error there would fail them). Give the lookup a seam the tests set (as `test_session_root.sh` does by copying scripts into a sandbox, or an environment override of the registry root), and use it in every suite that touches records.
- Pull request 1 is called a pure refactor with "no behaviour change", but the registry read and its new refusals (parse error, main checkout not found) would land there if `records_root` does. Say which pull request brings the refusals, or note them as the one behaviour change of pull request 1.
- `tracking=repo`: `set_git_identity_env.sh` derives the email from the current directory's git email; commits made with `git -C <records clone>` use the identity already exported, which is the intended behaviour, but say so in the plan-task and address-findings text.
- `records-two-places` across worktrees: name the stray-copy test for (project, untracked), where the issue worktree's `.agent/work-plans/` is ignored by the same shared exclude line and so not visible to `git status`.

### Summary

The second revision answers every earlier must-fix, and its claims about the code hold line by line. One gap remains: the extended write rule no longer checks that the caller is the issue's own checkout when records are elsewhere, which loosens the #437 safeguard; keep that test and cover it.

### Recommended Actions

- [ ] When B is not the caller's checkout top, keep `_wpd_checkout_is_issue` on the caller's checkout in the write rule, and test refusals from another issue's worktree and from the project root checkout.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

Owner answered "Proceed, F1 as direction": implementation starts with the third Plan Review's must-fix and four directions in its handoff. F1: when the records root is not the caller's checkout top, keep _wpd_checkout_is_issue on the caller's checkout in the write rule, and test refusals from another issue's worktree and from the project root checkout. F2: a test seam so suites do not read this machine's real projects.local. F3: say which pull request brings the new registry refusals. F4: tracking=repo commits use the identity already exported. F5: a stray-copy test for (project, untracked).

## Implementation
**Status**: complete
**When**: 2026-12-08 14:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-393 at `371bd657`

Pull request 1 of the plan (the one lookup, every caller going through it); pull request 2 is left for a later pass.

- `_resolve_work_plans_dir.sh`: new `records_root <N> [<dir>]` (the one lookup) and `records_file <N> plan|progress [<dir>]`; `records_dir` and `resolve_work_plans_dir` rules 2 and 2b go through it. Its answer is still the checkout's top for every project, so paths are unchanged.
- Callers through the lookup: `progress_append.sh` (path and commit root), `review_progress.sh` (`round`, `persist` and its strict-mode target check), `dispatch_phase.sh` (`resolve_issue_dir`, the implement task, the exit contract, the review-code round count, `--check-exit`, `next`), `worktree_create.sh --workflow` (the scaffold now goes in the issue's own checkout via `issue_checkout_of`, so a package worktree's scaffold no longer lands in the top folder the gate refuses).
- Left as named: `merge_pr.sh` reads the committed copy by its repository-relative path inside the PR's checkout, valid only for (project, project); its up-front refusal of other combinations is pull request 2 (step 9). `cross_model_review.sh --work-dir` / `--work-plans-dir` stay explicit overrides (step 8) and reach the lookup through `resolve_work_plans_dir`. `project_integration_audit.sh` probes the project root, not an issue's records; its changes are pull request 2.
- F3: the registry read, with its refusals (parse error, main checkout not found), comes with pull request 2; pull request 1 changes no behaviour for any stored combination. F2 (the test seam) therefore goes to pull request 2 with it. F1, F4 and F5 belong to pull request 2 (write rule, `tracking=repo`, stray copy).
- `test_records_write_gate.sh`: the static writer detector also counts a pathspec derived from `records_dir` / `records_file` (it had stopped seeing the two writers); a planted case covers it.
- `test_resolve_work_plans_dir.sh`: new `test_records_lookup` (subfolder, `<dir>` argument, `records_dir` / `records_file`, bad kind, non-numeric issue, non-git folder, package top folder refused, package issue checkout passes).
- `docs/design.md`: Worktrees Target mechanism 1 built in part; the Records bullet lists the `--workflow` scaffold among the gated paths; change log row.

Suites run, each on its own:
- test_resolve_work_plans_dir.sh: 35 passed, 0 failed
- test_records_write_gate.sh: 68 passed, 0 failed (first run 66 passed, 2 failed: the static detector; fixed and rerun)
- test_progress_append.sh: 23 passed, 0 failed
- test_dispatch_phase.sh: 244 passed, 0 failed
- test_plan_correlation.sh: 18 passed, 0 failed
- test_address_findings.sh: 24 passed, 0 failed
- test_review_code_convergence.sh: 54 passed, 0 failed
- test_triage_reviews_integration.sh: 70 passed, 0 failed
- test_issue_review_entry.sh: 6 passed, 0 failed
- test_package_issue_loop.sh: 228 passed, 0 failed
- test_merge_pr.sh: 187 passed, 0 failed
- test_merge_pr_gate.sh: 259 passed, 0 failed
- test_merge_pr_skill.sh: 138 passed, 0 failed
- test_cross_model_review.sh: 891 passed, 0 failed
- test_ros2_colcon.sh: 1878 passed, 0 failed, 0 skipped
- test_skill_paths.sh: 298 passed, 0 failed
- test_sitrep_carried.sh: 78 passed, 0 failed
- test_worktree_create.sh: PASS 113, FAIL 0
- test_worktree_main_root.sh: 250 passed, 0 failed
- test_project_registry.sh: 423 passed, 0 failed
- test_precommit_hook_path.sh: 19 passed, 0 failed
- test_user_tier_guard.sh: 69 passed, 0 failed
- test_user_tier_install.sh: 358 passed, 0 failed
- test_validate_workspace_stale.sh: 126 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 14:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-393 at `bb2d9ba6`
**Base**: main
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 4 | **Suggestions**: 2
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

Scope: pull request 1 of the plan (the lookup, callers moved, no path change). Lead check: records_root returns the same git toplevel every caller built before, so no records path changes for the workspace or any project; the one change is the --workflow scaffold, and the must-fix items are all there. test_resolve_work_plans_dir.sh (35 passed) and test_records_write_gate.sh (68 passed) run by the lead.

### Findings
- [x] (must-fix) --workflow scaffold now lands in the owning checkout and `cat >` truncates an existing progress.md when the owning branch already has a timeline; write it only when absent (codex) — `.agent/scripts/worktree_create.sh:1300`
- [x] (must-fix) the scaffold writes a timeline through records_file (read gate) without `records_path --write`, so a symlinked progress.md can be followed and truncated; gate the write before mkdir/cat (codex) — `.agent/scripts/worktree_create.sh:1290`
- [x] (must-fix) a package worktree with only sibling repositories plus --workflow now fails in issue_checkout_of after rollback was disarmed (trap cleared at 1217): exit 1 with the worktree left behind, blocking a retry; check for an owning checkout before creating anything, or keep the old success path (codex) — `.agent/scripts/worktree_create.sh:1289`
- [x] (must-fix) the scaffold fix has no test: add one in a package worktree (owning checkout gets progress.md, existing timeline kept, sibling-only case) (lead) — `.agent/scripts/worktree_create.sh:1286`
- [x] (suggestion) plan step 3 says every literal records-path build moves onto the lookup; merge_pr.sh still builds `.agent/work-plans/issue-N/progress.md` itself (1105, 1304-1316, 1386-1396, 1515-1538); design.md explains why, so name the deviation in the PR or take the relative path from the lookup (codex) — `.agent/scripts/merge_pr.sh:1105`
- [x] (suggestion) cmd_handoff prints worktree=/task= before records_file for the exit contract can refuse, leaving a partial handoff; resolve the file first and reuse it for the round count (codex) — `.agent/scripts/dispatch_phase.sh:621`

## Implementation
**Status**: complete
**When**: 2026-12-08 15:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-393 at `494a56de`
**Addressed**: Local Review (Pre-Push) at `bb2d9ba6` (2026-12-08 14:47 -05:00)
**Commits**: ebb3c232, b1e11969, d5310dc0, 494a56de

### Actions
- [x] --workflow scaffold writes progress.md only when absent; an existing timeline on the owning branch is kept with a note — `.agent/scripts/worktree_create.sh` (scaffold block)
- [x] the scaffold passes `records_path --write` on progress.md before mkdir/cat, so a symlinked progress.md is refused — `.agent/scripts/worktree_create.sh` (scaffold block)
- [x] --workflow on a project worktree with no issue checkout (a sibling-only package worktree, or more than one entry on feature/issue-N) is refused before anything is made, by the same rule as issue_checkout_of — `.agent/scripts/worktree_create.sh` (project REPO_LINES block)
- [x] tests in a package worktree (case 18): owning checkout gets progress.md, existing timeline kept, symlinked progress.md refused with its target untouched, sibling-only refused with nothing made and still made without --workflow — `.agent/scripts/tests/test_package_issue_loop.sh`
- [x] merge_pr.sh's own repository-relative records path named as a deviation in plan step 3 (why, and that step 9 changes it) — `.agent/work-plans/issue-393/plan.md`
- [x] cmd_handoff resolves records_file before printing anything and reuses it for the round count; test (case 19) shows a refusal leaves stdout empty (it failed on the old code) — `.agent/scripts/dispatch_phase.sh`, `.agent/scripts/tests/test_package_issue_loop.sh`

### Suites
- test_package_issue_loop.sh: 235 passed, 0 failed
- test_dispatch_phase.sh: 244 passed, 0 failed
- test_worktree_create.sh: PASS: 113, FAIL: 0
- test_ros2_colcon.sh: 1878 passed, 0 failed, 0 skipped
- test_review_code_convergence.sh: 54 passed, 0 failed
- test_sitrep_carried.sh: 78 passed, 0 failed
- test_records_write_gate.sh: 68 passed, 0 failed
- test_skill_paths.sh: 298 passed, 0 failed
- test_merge_pr_skill.sh: 138 passed, 0 failed
- test_precommit_hook_path.sh: 19 passed, 0 failed
- test_user_tier_guard.sh: 69 passed, 0 failed
- test_merge_pr.sh: 187 passed, 0 failed
- test_worktree_main_root.sh: 250 passed, 0 failed
- test_project_registry.sh: 423 passed, 0 failed
- test_validate_workspace_stale.sh: 126 passed, 0 failed
- test_user_tier_install.sh: 358 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 15:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-393 at `c935bb67`
**Base**: origin/main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 2 | **Suggestions**: 1
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 4), not rising — fix and ship rather than another full round

### Findings
- [x] (must-fix) start-task skill still says the `--workflow` scaffold goes under `$WS_ROOT/.agent/work-plans/issue-N/`; it now goes to the issue's own checkout (the owning repository's for a package worktree) — `.claude/skills/start-task/SKILL.md:266`
- [x] (must-fix) a records-gate refusal in the `--workflow` scaffold (e.g. the symlink case the new test exercises) runs after the package rollback trap is disarmed, so the worktree is left behind and a retry stops at "Worktree already exists"; run the gate before the disarm — `.agent/scripts/worktree_create.sh:1311`
- [x] (suggestion) `[ -e "$PROGRESS_FILE" ]` treats a directory named progress.md as a kept timeline and reports success; keep only a regular file, refuse anything else — `.agent/scripts/worktree_create.sh:1315`

## Implementation
**Status**: complete
**When**: 2026-12-08 15:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-393 at `2bba402a`
**Addressed**: Local Review (Pre-Push) at `c935bb67` (2026-12-08 15:02 -05:00)
**Commits**: 0c1ea089, 105f532c, 83b80b83, 2bba402a

### Actions
- [x] start-task skill now says the `--workflow` scaffold goes to the issue's own checkout (the owning repository's checkout for a package worktree), worded without a bare workspace-relative path so test_skill_paths passes — `.claude/skills/start-task/SKILL.md:266`
- [x] the `--workflow` records gate is now `wf_progress_gate`, run in a project worktree before the rollback trap is disarmed; a refusal rolls the worktree and its new branches back and a retry reaches the same gate (two checks in test_package_issue_loop case 18) — `.agent/scripts/worktree_create.sh`
- [x] an existing progress.md is kept only when it is a regular file; a directory (or other non-regular file) is refused and a package worktree rolls back (new check, issue 45, in case 18; confirmed failing without the fix) — `.agent/scripts/worktree_create.sh`

### Suites
Run each on its own: test_package_issue_loop 237 passed, 0 failed; test_worktree_create PASS 113, FAIL 0; test_skill_paths 298 passed, 0 failed (after the rewording; 297/1 before); test_merge_pr 187/0; test_merge_pr_skill 138/0; test_project_registry 423/0; test_validate_workspace_stale 126/0; test_records_write_gate 68/0; test_precommit_hook_path 19/0; test_user_tier_guard 69/0; test_user_tier_install 358/0; test_ros2_colcon 1878/0; test_worktree_main_root 250/0.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 15:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-393 at `369ba21a`
**Base**: origin/main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 3
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Codex completed (EXIT=0) and raised two must-fix items; the lead judged both suggestions: neither is introduced by this branch (main's scaffold also ran after `git worktree add` with no workspace rollback trap, and after the project trap was disarmed), and the branch narrows both (symlinks now refused instead of written through).

### Findings
- [ ] (suggestion) Workspace `--workflow` refusal (symlinked or non-regular progress.md on an existing branch) leaves the worktree behind, so a retry meets "Worktree already exists"; workspace worktrees have no rollback trap (pre-existing) — `.agent/scripts/worktree_create.sh:1338`
- [ ] (suggestion) A regular file at `.agent/work-plans/issue-N` passes the gate as a missing tail; the later `mkdir -p` fails after the project trap is disarmed and strands the worktree (same as main); the gate could refuse a non-directory parent — `.agent/scripts/worktree_create.sh:1263`
- [ ] (suggestion) The write-gate test's assignment matcher misses `FILE=$( records_file ... )` with whitespace after `$(`; extend it and plant such a writer — `.agent/scripts/tests/test_records_write_gate.sh:399`

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: round 3 pre-push review approved, no must-fix)
**After**: publish
**Decision**: publish

Publish pull request 1 of the plan. The round-3 suggestions (a workspace worktree left behind on a refused --workflow scaffold; a regular file at the issue's records folder; the records_file matcher missing a space after "$(") are carried into the integrated review and addressed at the findings checkpoint, not dropped.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 15:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #733 at `9e50542`
**Sources**: 2 (Local Review (Pre-Push) @ `369ba21` (covers 9e50542 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `369ba21`) Workspace `--workflow` refusal (symlinked or non-regular progress.md on an existing branch) leaves the worktree behind, so a retry meets "Worktree already exists"; the project path rolls back, the workspace path has no trap; confirmed against the error text at the gate — `.agent/scripts/worktree_create.sh`
- [x] (suggestion, Local Review (Pre-Push) @ `369ba21`) A regular file at `.agent/work-plans/issue-N` passes the gate as a missing tail; the later `mkdir -p` fails after the project trap is disarmed and strands the worktree; the gate should refuse a non-directory parent — `.agent/scripts/worktree_create.sh`
- [x] (suggestion, Local Review (Pre-Push) @ `369ba21`) The write-gate test's ASSIGN matcher requires no space after `$(`, so `FILE=$( records_file ... )` is missed; extend the matcher and plant such a writer in the test — `.agent/scripts/tests/test_records_write_gate.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: open findings; address is a host token at findings)
**After**: findings
**Decision**: address

Fix all three open findings of the Integrated Review, each with a test.

## Implementation
**Status**: complete
**When**: 2026-12-08 15:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #733 at `f9118523`
**Addressed**: Integrated Review at `9e50542` (2026-12-08 15:10 -05:00)
**Commits**: 6728f1f7, f9118523

### Actions
- [x] Workspace `--workflow` refusal now rolls back: the gate runs right after the checkout, and a refusal removes the worktree and the branch when this run made it (an existing local branch is kept); the refusal text says what was rolled back; the dead post-creation gate call and its message are removed — `.agent/scripts/worktree_create.sh` (tests: symlinked progress.md first and retry, no "Worktree already exists"; new branch removed; plain scaffold still works — `test_worktree_create.sh`)
- [x] The gate refuses a non-directory where a folder above progress.md belongs (regular file at `.agent/work-plans/issue-N`) — `.agent/scripts/worktree_create.sh` (tests: workspace existing and new branch in `test_worktree_create.sh`, package worktree issue 46 in `test_package_issue_loop.sh`)
- [x] ASSIGN matcher reads an unquoted `$( ... )` value whole; planted `rogue_lookup_space.sh` with `FILE=$( records_file ... )` — `.agent/scripts/tests/test_records_write_gate.sh`

New tests were confirmed to fail against the pre-fix script and matcher.

### Suites run
- test_worktree_create.sh: PASS: 118 FAIL: 0
- test_package_issue_loop.sh: 238 passed, 0 failed
- test_records_write_gate.sh: 68 passed, 0 failed
- test_merge_pr.sh: 187 passed, 0 failed
- test_merge_pr_skill.sh: 138 passed, 0 failed
- test_precommit_hook_path.sh: 19 passed, 0 failed
- test_project_registry.sh: 423 passed, 0 failed
- test_ros2_colcon.sh: 1878 passed, 0 failed, 0 skipped
- test_skill_paths.sh: 298 passed, 0 failed
- test_user_tier_guard.sh: 69 passed, 0 failed
- test_user_tier_install.sh: 358 passed, 0 failed
- test_validate_workspace_stale.sh: 126 passed, 0 failed
- test_worktree_main_root.sh: 250 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-08 15:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #733 at `1e9ed95`
**Depth**: Deep (reason: whole diff 1224+/72- over 13 files, enforcement scripts; re-review of the delta 6728f1f7 + f9118523 per handoff; cross-model skipped per handoff: the rollback logic is a straight-line remove-then-delete-if-made and does not warrant a cold read)
**Must-fix**: 0 | **Suggestions**: 1

Checked: workspace rollback removes the worktree first and deletes the branch only when WS_BRANCH_EXISTED is false (set only on the existing-local-branch path, after its add succeeds) and the ref is present; a failed worktree remove keeps the branch; the pre-existing-worktree case exits earlier ("Worktree already exists"), so a removed worktree is always this run's. The project path's gate is unconditional inside its trap, so dropping the post-creation fallback leaves PROGRESS_FILE set on every scaffold path. Tests run: test_worktree_create.sh 118/0, test_package_issue_loop.sh 238/0, test_records_write_gate.sh 68/0; shellcheck --severity=warning clean on the non-test scripts (tests: SC2319 only, the suites' existing check idiom).

### Findings
- [ ] (suggestion) No test covers the rollback on the remote-tracking path (branch only on origin): the local branch the run made should be deleted and origin's left alone — `.agent/scripts/tests/test_worktree_create.sh`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 15:26 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #733 at `f5e8ec5`
**Sources**: 1 (Local Review @ `1e9ed95` covers head via bookkeeping; no PR reviews, comments or CI check-runs exist on the head)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review @ `1e9ed95`) Valid, to fix: no test covers the rollback on the remote-tracking path (branch only on origin): the local branch the run made should be deleted and origin's left alone — `.agent/scripts/tests/test_worktree_create.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: one open finding, a missing test; address is a host token at findings)
**After**: findings
**Decision**: address

Add the test for the rollback on the remote-tracking path: the local branch the run made is deleted and origin's left alone.

## Implementation
**Status**: complete
**When**: 2026-12-08 15:27 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**PR**: #733 at `15fb7055`
**Addressed**: Integrated Review at `f5e8ec5` (2026-12-08 15:26 -05:00)
**Commits**: 15fb7055

### Actions
- [x] Test for the --workflow rollback on the remote-tracking path (local branch deleted, origin's kept, retry refused the same) — `.agent/scripts/tests/test_worktree_create.sh` (no defect found; no script change)

Suites: `bash .agent/scripts/tests/test_worktree_create.sh` ended PASS: 120, FAIL: 0.

## Local Review
**Status**: complete
**When**: 2026-12-08 15:28 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #733 at `8398410`
**Depth**: Light (reason: re-review after 15fb7055, which adds one test case to test_worktree_create.sh; no cold read needed for one test case; nothing else changed since the approved review at 1e9ed95 except progress.md)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM. The new case checks the refusal text including the "Tracking remote branch" line, rc != 0, no leftovers, local branch deleted, origin SHA equal to the seeded SHA, on the first run and the retry. test_worktree_create.sh: 120 pass, 0 fail; shellcheck clean.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 15:28 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #733 at `4e7272e`
**Sources**: 1 (Local Review PR-mode @ `4e7272e`, approved, no findings; no PR reviews, conversation comments or CI check-runs exist)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings. Earlier Local Review entries at 369ba21 and 1e9ed95 are stale (code changed since) and their findings were fixed in later commits; the PR-mode re-review at the current head approved.

### False positives
- none

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner answered "Merge" for PR #733 (part 1 of 2). Issue #393 stays open for part 2.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 06:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the reviewed plan predates #726, whose records_owner the second part is to use, so it is refreshed, not proceeded)
**After**: plan
**Decision**: revise

Refresh the plan for the second pull request: honour location, tracking and location_path; the registry read and its refusals; the write rule (F1-F5 as directions, owner 2026-12-08); merge_pr.sh moves onto the lookup; and use #726's records_owner (now on main, in _resolve_work_plans_dir.sh) as the one step that says which project owns a folder, rather than a helper of its own. #729's private_folder key and #726's home_repo key are now in the per-project key list.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 06:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-393/plan.md` at `b9cd92a3`

Revised for the second pull request (pull request 1, #733, marked done). records_root reads the records settings through #726's records_owner (no ownership helper of its own) and project_records_check; (project, untracked) records go to records_home_root's checkout, outside ones to location_path; registry, settings and home refusals refuse, and a non-default combination in a package worktree is refused. The write rule keeps _wpd_checkout_is_issue on the caller's checkout when the records root is elsewhere (F1); committers act per tracking, tracking=repo commits with the exported identity (F4) after check_private_sources.sh (#729's hook does not run in a records clone); merge_pr.sh takes its path from the lookup and refuses non-default records citing #727; the settings are honoured (refusal, exit 3 and the constant removed); records-two-places checks the home checkout and its worktrees by file list (F5); suites run sandbox copies of the scripts (F2). Open for the owner: what to do with a non-default combination on a multi-repository instance.

## Plan Review
**Status**: complete
**When**: 2026-12-09 06:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #393 — Records lookup: one place that says where a project's work plans and timelines live
**Plan**: `.agent/work-plans/issue-393/plan.md` at `b9cd92a3`
**Branch**: `feature/issue-393`

Fourth review: the plan revised for the second pull request, checked against main at e26f1901 (#726 and #729 merged).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Needs work | Mechanisms 1 and 3 and the one rule, as the owner split it. Large: about 10 scripts, 7 skills, 2 docs and, through F2, most of the 29 suites that run the records scripts. Two pull requests is the owner's choice; no split asked. |
| Issue alignment | Good | Serves: "Light touch on projects and Flexibility, under `docs/design.md#worktrees` (Target)". Both goals exist (README 62, 80), `## Worktrees` at 721. Review-issue items: split done (#726 home, #727 gate). F1 step 2, F2 tests para, F3 context, F4 step 3, F5 step 8: all present. |
| File targeting | Needs work | Code claims hold: `records_root` 563-580, `records_owner` 624, `records_home_root` 718, refusal 3125-3131, exit 3 2869-2872, constant 950, merge_pr 1105/1304-1316/1386-1396/1515-1538, audit 903-908, `wt_ensure_exclusion` call 1039. Wrong or missing: design line 324 is in `#sessions-and-roots`, not `#registry-and-adapters`; `#review-loop-and-timeline` (1043) not named; `test_records_owner` is a function in `test_resolve_work_plans_dir.sh`, not a suite; the merge gate's cases are in `test_merge_pr_gate.sh`, not `test_merge_pr.sh`. |
| Consequences | Concern | Missing or unusable B and shared B are not handled (finding 3). |
| Principle alignment | Needs work | Test what breaks: several steps name no test (finding 2). Keep one current design: finding 4. |
| ADR compliance | Concern | The untracked `plan-sha` is a blob hash, which ADR-0013 forbids (finding 1). 0014, 0016, 0017 named correctly. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[ADR compliance]** ADR-0013 (lines 106 and 130) defines the Plan Authored / Plan Review key as the plan-commit SHA, "not the file's blob SHA". Step 4's untracked `plan-sha` (`git hash-object`) is exactly a blob SHA, and the plan's ADR row says only "`**Plan**` stays a hex id". Resolution: record the untracked key as a new ADR (a scoped exception to 0013, with a cross-reference addendum on 0013 under ADR-0008), list it in Files to Change, and update the `plan-task` text "never a blob SHA" (357) and `review_progress.sh`'s `plan-sha` header. The mechanism itself works: `git hash-object --no-filters` runs outside any repository (checked).
2. **[Principle alignment]** Steps without a named test: step 3 `review_progress.sh persist`/`check` under untracked and repo (only `test_progress_append.sh` named); step 5 the calls from `worktree_create.sh` and `project_setting.sh set` (`test_worktree_create.sh`, `test_project_file.sh`); step 6 `dashboard.sh` and `registration_verify.sh` (no suite checks their "not yet honoured" text today, so nothing fails if one is missed) and `project_setting.sh check`/list output; step 9 the override winning over a non-default setting (`test_cross_model_review.sh`). F2: list the suites moved onto the sandbox helper (29 suites run these scripts today), not "every suite". Name `test_merge_pr_gate.sh` for step 7.
3. **[Consequences]** The plan does not say what happens when B is missing or unusable: `location_path` absent on disk (create it for untracked? refuse?), `(outside, repo)` whose `location_path` is not a git checkout's top (`project_records_check` only notes "unverifiable until cloned"); switching to (project, untracked) when the home repository already tracks `.agent/work-plans/` (the exclude line does not untrack, so untracked appends dirty tracked files on the default branch); and two projects whose `location_path` is the same folder, where issue numbers collide just as in the multi-repository case. Resolution: state each outcome in step 1 or 6 (refusals in `_project_records_check_entries`, so set, check and the lookup agree) and test each.
4. **[Principle alignment]** Keep one current design: the design (849-851) and `project_records_default`'s comment (1267-1273) say the default and layout are "chosen when #393 is built". The plan keeps them provisional (sound: owner, 2026-10-13, "not settled") but step 10 does not change that text, which would then be stale. Step 10 must also name `#sessions-and-roots` (324: "only (project, project) is stored until #393") and `#review-loop-and-timeline` (1043, the lookup "Proposed").

Suggestions (not must-fix):
- Records_owner refuses on a registry parse error before it checks for the workspace, so after this change a broken `projects.local` blocks every workspace timeline write as well. Fail-closed is defensible; say so in the plan and test it.
- When records_owner names a parent root, map it to its default instance (as `records_home_root` does) before `project_records_check`: settings belong to instances.
- `tracking=repo`: run `check_private_sources.sh` with the clone as the current directory (it reads git from the cwd), check the commit message too, and run `--text` on the entry before appending, so a refusal leaves no uncommitted entry behind.

### On the host's veto list

- `project_setting.sh set` refusing a non-default combination on an instance of a multi-repository project: carry it. Put the rule in `_project_records_check_entries`, keyed on the registry (an instance whose type is not `single_project`), so set, check, dashboard, registration_verify, the audit and the lookup share one rule and a hand-written one is reported refused. Keep the `.worktree-repos` test as a second guard. Open the per-repository follow-up issue now and cite it in the refusal, as #727 is cited. The owner should know this keeps project11 on (project, project).
- Untracked `plan-sha` as a content hash: sound, but needs the ADR (finding 1).
- `tracking=repo` running `check_private_sources.sh` first: sound (a records clone can be public; #729's hook runs only on workspace commits). See the suggestion above.
- Default combination and `<clone>-records` layout provisional: sound, given the change to the text in finding 4.

### Summary

The plan matches main and carries F1-F5. It is not ready: the untracked plan id needs an ADR, four steps name no test, missing or shared records folders have no stated outcome, and the design text about #393 choosing the defaults would go stale.

### Recommended Actions

- [ ] Record the untracked plan id as a scoped-exception ADR to ADR-0013 (with an ADR-0008 addendum on 0013), and update `plan-task` and `plan-sha` texts.
- [ ] Name a test for steps 3, 5, 6 and 9, list the suites moved to the sandbox helper, and use `test_merge_pr_gate.sh` for step 7.
- [ ] State and test the outcomes for a missing or non-git `location_path`, already-tracked records under (project, untracked), and a `location_path` shared by two projects.
- [ ] Step 10: change the "chosen when #393 is built" text, and add `#sessions-and-roots` and `#review-loop-and-timeline`.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 06:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: four must-fix findings in the plan review; revise is a host token at plan), with the owner's scope answer below
**After**: plan
**Decision**: revise

Owner's answer on scope: "Accept, open a follow-up": a project of several repositories keeps its records in each repository (the default) for this part; any other records setting there is refused, citing #737 (opened for per-repository outside records). Revise the plan to take the review's four must-fixes: the ADR for a content-hash plan key (scoped exception plus an ADR-0008 addendum on ADR-0013, and the "never a blob SHA" text in plan-task and plan-sha's header); a named test for every step (steps 3, 5, 6, 9; F2's list of the suites moved to the sandbox helper; the merge gate's tests in test_merge_pr_gate.sh); a stated outcome and test for the four uncovered cases (location_path missing on disk; (outside, repo) whose location_path is not a checkout's top; switching to (project, untracked) while the home repository already tracks .agent/work-plans/; two projects sharing one location_path); and step 10's design text (849-851, project_records_default's comment, #sessions-and-roots, #review-loop-and-timeline). Put the multi-repository rule in _project_records_check_entries keyed on the registry type, as the review says. Two host revise answers in a row at plan: the next plan answer is the owner's.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 06:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-393/plan.md` at `a1864562`

Revised after the fourth plan review and the owner's scope answer. Step 1 puts one records rule in _project_records_check_entries (codes 0/2; exit 3 removed), shared by set, check, dashboard, registration_verify, the audit and the lookup: a non-single_project registry type with any combination but (project, project) is refused citing #737; a missing location_path, an (outside, repo) location_path that is not a clone's top, (project, untracked) while the home checkout tracks .agent/work-plans/, and a location_path shared with another instance are refused, each tested in test_project_file.sh and test_resolve_work_plans_dir.sh. Step 5 records the untracked plan key as ADR-0025 (scoped exception to ADR-0013, ADR-0008 addendum on 0013, plan-task and plan-sha texts, review-guide row). Every step names its test; F2 lists the 13 suites moved onto a shared _records_sandbox.sh and the 3 already sandboxed; the merge gate is tested in test_merge_pr_gate.sh. Step 11 rewrites the "chosen when #393 is built" text (design 845-851, project_records_default's comment) and names #sessions-and-roots and #review-loop-and-timeline. tracking=repo runs check_private_sources.sh --text on the entry before appending and on the commit message, and the staged check from inside the clone. Fail-closed on a broken registry for workspace writes is stated; a parent root maps to its default instance before the settings check.

## Plan Review
**Status**: complete
**When**: 2026-12-09 06:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #393 — Records lookup: one place that says where a project's work plans and timelines live
**Plan**: `.agent/work-plans/issue-393/plan.md` at `a1864562`
**Branch**: `feature/issue-393`

Fifth review: the plan revised after the fourth review and the owner's scope answer, checked against main at e26f1901.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Matches the owner's split and his answer on several repositories (#737, refusal 1a). Long (209 lines) but dense; no trim needed (see Size). |
| Issue alignment | Good | Serves: "Light touch on projects and Flexibility, under `docs/design.md#worktrees` (Target)" (checked). The fourth review's four must-fixes are all taken: ADR-0025 (number free on main and on every branch here), a test per step with the F2 suite list and `test_merge_pr_gate.sh`, refusals 1b-1e, and step 11's design text (845-851, 1267-1273, 324 `#sessions-and-roots`, 550, 1043 `#review-loop-and-timeline`; all checked). |
| File targeting | Needs work | Readers that build the records path by hand are missing (finding 3); `register_project.sh` keeps its own refusal (finding 1). |
| Consequences | Concern | Removing exit 3 misses callers and tests (finding 1); refusals 1b, 1c (not a clone), 1d and 1e are machine state, not file content, yet would make the file read as invalid everywhere (finding 2); untracked outside records inside the workspace are not refused (finding 4). |
| Principle alignment | Needs work | "A change includes its consequences": findings 1 and 3. "Verify before claiming": "callers by search" does not hold for the skills in finding 3. |
| ADR compliance | Good | ADR-0025 as a scoped exception with an ADR-0008 addendum on 0013; `plan-task` 357 and `plan-sha` header 743-748 named. 0014, 0016, 0017, 0011/0012 as before. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences] Removing exit 3 misses callers.** Callers of `_project_records_check_entries` / `project_records_check` on main: `project_setting.sh` get (254, comment 249-252), list (305, 312), check (369: it exits with the code, documented at 106); `dashboard.sh` 204-210; `registration_verify.sh` 126-139; `project_integration_audit.sh` 884. Missed by the plan: (a) `register_project.sh` 1197-1205 has its own copy of the non-default refusal, and the plan only drops its wording; the one rule cannot run there as written, since it reads the registry line, the home checkout and other instances, and the project is not registered yet at `--set` time. Say what registration does (run the rule after the line is written and roll back, or keep refusing records keys at registration and point to `project_setting.sh set`). (b) The audit's `|| true` at 884 turns a refused combination into an empty answer and so silently into (project, project); with five new refusals that is now common. It should report the refusal. (c) `project_file_set` does not call the check today (its validation is `_project_file_parse`); step 7 must say the removed refusal at 3125-3131 is replaced by a call to `_project_records_check_entries` on the temporary entries. (d) Tests that assert exit 3 or "not yet honoured" and will fail: `test_project_file.sh` 358-359, 511, 517, 544-564, 1489; `test_register_project.sh` 371; `test_project_integration_audit.sh` 390-391 (the registration-note comes from `registration_verify.sh`). Why it matters: the plan claims set, check, dashboard, verify, audit and lookup "agree"; with these gaps registration and the audit would each follow a different rule.
2. **[Consequences] Machine-state refusals should not make the settings file read as invalid.** Return 2 means "file invalid" to every caller today: `project_setting.sh get` of any key (including `get test`, `get goals`, used by `audit-project`) exits 2 with "INVALID ... records settings refused", and `dashboard.sh` fails the check "settings file ... is invalid". 1b (folder missing), 1c's not-a-clone, 1d (home tracks `.agent/work-plans/`) and 1e (shared folder) depend on the disk and the other projects, not on the file. So an unmounted drive or a deleted records folder would block reading an unrelated setting and report a valid file as invalid. Resolution: say, per caller, which refusals apply (records writes and `check`: all; `get` of a non-records key: none), and have the messages name the real cause and its remedy. Also say what 1d does when `records_home_root` itself refuses, and how 1e reads the other instances (their raw `location_path` and default, without running their own check, so a malformed other file does not refuse this one or recurse). Why it matters: a false "invalid file" sends the user to fix the wrong thing, and blocking unrelated settings goes beyond what the rule protects.
3. **[File targeting] Readers outside the lookup.** Skills that still build `<git top>/.agent/work-plans/issue-N` by hand: `review-plan` step 1 (the `--issue` form at 218-241 looks only in the checkout; the file-path form refuses a plan outside this checkout by design, which is every outside plan); `sitrep` 390 (reads `progress.md` under each checkout); `triage-reviews` 171 (`--progress` built from the git top). The plan names `review-plan` only for `--ref` (461). With outside or (project, untracked) records these report "no plan" or skip the timeline. Resolution: move them onto `records_file` (or name why not) and add them to step 4 or 7 and to a test (`test_skill_paths.sh`). Why it matters: the acceptance run (plan, append, dispatch `next`) passes while `review-plan` cannot find the plan, which is the next phase of the loop.
4. **[Consequences] Untracked outside records inside the workspace.** The workspace refusal runs only for `tracking=repo` (`_records_repo_workspace_reason`, called under `[ "$track" = "repo" ]`). `(outside, untracked)` with `location_path` inside the workspace checkout, or inside a registered project's checkout, is accepted, and its records then sit as untracked files there, one `git add` away from a commit. The owner's 2026-10-13 reason for the workspace refusal (another project's records reaching the workspace) applies the same. Resolution: refuse it in the one rule (location_path inside the workspace tree or another registered root), or state why not; test it. Why it matters: a private project's records could end up in a workspace pull request.

### On the fail-closed choice (asked)

Today no workspace write reads the registry: `records_root` is the git top, and `dispatch_phase.sh` (300-306) reads the registry only for project worktrees. After this plan, `records_owner` reads the registry first (`registry_resolve_session_dir`, before the workspace check), so a broken machine-local `projects.local` stops every workspace `progress_append.sh`, `persist`, dispatch and the merge gate. The user sees `ERROR: records_owner: the registry <path> has errors (above); fix it first` and the parser's line errors. Recovery: fix or remove the bad line (`make validate` names it) and re-run; no deadlock, since the file is not committed and fixing it needs no timeline write. It is proportionate under the no-fallback rule: registered roots are checked first because a root that is not its own git repository can sit inside the workspace tree, and without the registry such a folder would read as the workspace and its records would be written there. Two conditions: the message should say that workspace records are blocked too and name `make validate` (dispatch_phase's message already does), and the test (step 2) should check that text. A narrower rule (answer "workspace" with a broken registry for a folder under the workspace worktree base) would need proof that no root can be registered there; not verified, so not recommended.

### Size

Not split for size, and not trimmed: the Context line references and the F2 suite list are what an implementer needs. One optional split worth the owner's look: F2 (16 suites moved onto `_records_sandbox.sh`) changes no behaviour and could land first as its own pull request, leaving this one with the behaviour change only. Steps 1, 2 and 7 must stay together (accepting a setting nothing reads would be worse than today).

### Summary

All four earlier must-fixes are taken, and ADR-0025 and refusals 1a-1e are sound in intent. Not ready: removing exit 3 misses registration, the audit, `set` and seven test assertions; the machine-state refusals would make a valid file read as invalid; three skills still build the path by hand; untracked records inside the workspace are not refused.

### Recommended Actions

- [ ] Finding 1: list every exit-3 caller and test above in step 1/7; say how `register_project.sh --set` applies the rule; the audit reports a refusal; `set` calls the rule on the temporary entries.
- [ ] Finding 2: split file refusals from machine-state refusals per caller; `get` of a non-records key unaffected; define 1d on a home refusal and 1e's read of other instances.
- [ ] Finding 3: move `review-plan` step 1, `sitrep` 390 and `triage-reviews` 171 onto the lookup, with a test.
- [ ] Finding 4: refuse (outside, untracked) inside the workspace or another registered root, or say why not.
- [ ] Fail-closed: refusal text names `make validate` and that workspace records are blocked too; test it.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 08:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: revise

Owner answered "Revise once more, split": fix the second plan review's four must-fixes (registration and the audit on the shared rule, with every exit-3 caller and failing assertion named; the disk-state refusals 1b-1e move out of the file check into the lookup, and the plan says what 1d does when the home lookup refuses and how 1e reads other projects without recursing; review-plan, sitrep and triage-reviews take the records path from the lookup; untracked outside records refused inside the workspace), make the broken-registry message say workspace records are blocked too and name make validate, with a test. Split: the test-sandbox move (F2, about 16 suites, no behaviour change) becomes its own pull request first; this issue's next pull request carries only the behaviour change. Then a third plan review; the plan answer after it is the owner's.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 08:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-393/plan.md` at `f825d517`

Revised after the fifth plan review and the owner's "Revise once more, split". Part 1 (#733) done. Part 2, the next pull request, is tests only: a sourced tests/_records_sandbox.sh, 13 suites moved onto it and 3 switched, a new test_records_sandbox.sh, no assertion changed. Part 3 splits the records check into a file rule (combination, outside path default, 1a; codes 0/2; exit 3 gone) and a disk rule project_records_usable (the workspace-repo refusal, 1b-1e, and new 1f: outside location_path inside the workspace, its worktree base or any registered root); 1d takes records_home_root's refusal as its own, 1e reads other instances raw through project_file_entries, skipping unparsable files, never running their checks. Per caller: get file rule only; list notes a disk refusal; check exits 2 or 4; set and register_project.sh --set (with $TYPE and $PROJECT_ROOT) run the file rule where the refusal was, refuse 1e/1f and warn on 1b-1d; dashboard and registration_verify fail/warn; the audit reports records-refused or records-not-usable instead of || true. review-plan step 1, sitrep 390, triage-reviews 171 and merge_pr.sh take the path from records_file. records_owner's broken-registry message says workspace records are blocked too and names make validate, tested in test_resolve_work_plans_dir.sh. Every changed assertion is named (test_project_file.sh 358-359, 511, 517, 544-564, 1489; test_register_project.sh 371; test_project_integration_audit.sh 390-391).

## Plan Review
**Status**: complete
**When**: 2026-12-09 08:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #393 — Records lookup: one place that says where a project's work plans and timelines live
**Plan**: `.agent/work-plans/issue-393/plan.md` at `f825d517`
**Branch**: `feature/issue-393`

Sixth review: the plan split into Part 2 (test sandbox, no behaviour change) and Part 3 (honour the settings), checked against main at e26f1901 (origin/main).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | The owner's split is taken: Part 2 tests only, Part 3 the behaviour change, Part 1 done (#733). Several repositories to #737, the merge gate to #727. |
| Issue alignment | Good | Serves: "Light touch on projects and Flexibility, under `docs/design.md#worktrees` (Target)" (checked). The fifth review's four must-fixes: 1 taken (register_project.sh with `$TYPE`/`$PROJECT_ROOT`, both exist at 624-724/816-829; audit `|| true` gone; `set` calls the file rule; every listed assertion named); 2 taken (file rule / disk rule, per caller, 1d on a home refusal, 1e raw read without recursion); 3 taken for the three skills named, but the same pattern remains elsewhere (finding 2); 4 taken as 1f. Broken-registry message and its test: taken. The checkpoint's split: taken. |
| File targeting | Needs work | `run-issue` 409/698/1068 and `address-findings` 97 still build the progress path by hand (finding 2). Part 2 leaves out `test_script_tests_hook_scope.sh` (finding 1). |
| Consequences | Needs work | Findings 1-3. |
| Principle alignment | Needs work | "Enforce what matters": the Part 2 guard misses the scripts one of its own suites runs in place (finding 1). "A change includes its consequences": findings 2 and 3. |
| ADR compliance | Good | ADR-0025 with the ADR-0008 addendum on 0013; 0014, 0016, 0017, 0011/0012 as before. |
| ROS conventions | N/A | Workspace plan. |

### Part 2 against main

Suites that call a records script through the real scripts folder today (`$SCRIPT_DIR/../<script>`): `test_progress_append.sh`, `test_plan_correlation.sh`, `test_address_findings.sh`, `test_review_code_convergence.sh`, `test_triage_reviews_integration.sh`, `test_resolve_work_plans_dir.sh` (sources the helper in place), `test_cross_model_review.sh` (8 calls of `cross_model_review.sh`, which sources the resolver at 722), `test_dispatch_phase.sh` (8 `"$DP"` calls at 55-153 beside its `mk_sandbox`). The other suites in the list already copy the scripts into a `mktemp` sandbox (`test_records_write_gate.sh` 55, `test_merge_pr.sh` 175, `test_merge_pr_gate.sh`, `test_package_issue_loop.sh` 144, `test_worktree_create.sh` 41, `test_project_integration_audit.sh` 126, `test_merge_pr_skill.sh` 112, `test_issue_review_entry.sh` 36). So the 16 cover every suite that matters (no in-place caller is missing: `test_ros2_colcon.sh`, `test_project_file.sh`, `test_project_registry.sh`, `test_register_project.sh` and `test_user_tier_guard.sh` already work in copies or refuse before any records call), but the plan's split into "in place" and "own sandbox" is wrong for 7 of them (suggestion 4).

### Findings

1. **[Consequences, Part 2] The guard misses scripts its suites run, and `test_script_tests_hook_scope.sh` is not named.** (a) `test_records_sandbox.sh` checks for `progress_append.sh`, `review_progress.sh`, `dispatch_phase.sh`, `merge_pr.sh`, `_resolve_work_plans_dir.sh` through the real folder. `test_cross_model_review.sh` runs `cross_model_review.sh` in place (it sources the resolver), and `worktree_create.sh` calls `records_file` (700); neither is in the list, so the guard passes while a moved suite still runs the lookup on the real registry. After Part 3, `project_setting.sh`, `register_project.sh`, `dashboard.sh`, `registration_verify.sh` and `project_integration_audit.sh` reach the registry through the disk rule too. Fix: name every script that reaches `records_owner` or the records rules (or match any `.agent/scripts/*` run through the real folder), and scan every `test_*.sh`, not only the moved ones, so a later suite cannot add an in-place call. (b) `test_script_tests_hook_scope.sh` fails a `ROOT_READERS` entry whose suite no longer derives a real root (360: "stale allowlist entry"); moving the `REAL_ROOT` derivation into `_records_sandbox.sh` does that to any moved suite whose only real-root read was the scripts copy (candidates with entries today: `test_dispatch_phase.sh`, `test_merge_pr.sh`, `test_merge_pr_gate.sh`, `test_merge_pr_skill.sh`, `test_package_issue_loop.sh`, `test_project_integration_audit.sh`), and changes the declared prefixes of the rest. Its scan (169) reads only `test_*.sh`/`test_*.py`, so the helper's own real-root read would be outside the scope check. Fix: add `test_script_tests_hook_scope.sh` to Part 2 (widen the scan to the helper, give it a `ROOT_READERS` entry, update the moved suites' entries) and say its count changes. Why it matters: the guard is the only check that Part 3's suites never read the developer's `projects.local`; as written it is blind to one of its own suites, and the scope suite turns Part 2's CI red.
2. **[File targeting, Part 3] More readers build the progress path by hand.** `run-issue` 409 (`BEFORE`, compared with `--check-exit` at 463), 698 (deferred boxes) and 1068 (cold read) set `PF="$D/.agent/work-plans/issue-<N>/progress.md"` from `dispatch_phase.sh where`; `address-findings` 97 passes `--progress "$(git rev-parse --show-toplevel)/.agent/work-plans/issue-<N>/progress.md"`. `dispatch_phase.sh` itself already uses `records_file` (554, 705, 980). With outside or (project, untracked) records, `BEFORE` reads 0 from a missing file while `--check-exit` counts the real one, so the host's exit-contract check misreads every phase after the first; the cold-read guard stops with "no progress.md"; `address-findings` reads an empty timeline. Fix: move these onto `records_file` (or have `where` print the records file), add them to step 9 and to the `test_skill_paths.sh` check. Why it matters: the acceptance run (plan, append, `review-plan`, dispatch `next`) passes while `run-issue`, the loop that drives it, fails on the second phase.
3. **[Consequences, Part 3] `set` and registration do not say what they do with the workspace-repository refusal.** Step 2 moves `_records_repo_workspace_reason` rc 0 (records repository that is the workspace, a copy of it by marker, or has the workspace's remote) into the disk rule; step 3 says `set` refuses 1e/1f and stores 1b-1d with a warning, and names neither for this refusal. 1f covers a path inside the workspace checkout, not a separate clone of the workspace or one whose remote is the workspace's. Fix: state that `set` and `register_project.sh --set` refuse it (exit 1, nothing written), as for 1e/1f, and test it via `set`. Why it matters: it is the owner's 2026-10-13 refusal (a project's records reaching the workspace); left unstated, `set` may store it with at most a warning.

### Suggestions

4. Part 2's wording: say which suites run in place and which already sandbox (above), so the implementer knows the six already-sandboxed ones change only in setup; `rs_make` should copy `.agent/project_types/` too (or take an option), as `test_dispatch_phase.sh`, `test_package_issue_loop.sh`, `test_worktree_create.sh` and `test_project_integration_audit.sh` copy it today, or their switched sandboxes lose it.
5. 1f against a parent root: a parent root (`project` type, may not be a git repository) contains its instances (`/home/me/shore_tools/jazzy` in the registry example), so an instance's default layout `<clone>-records` lies inside the parent root and 1f would refuse it. Only reachable for a `single_project` instance under a parent (1a refuses other types); say 1f compares against registered roots' git checkouts, or exempts parent roots, and test the default layout.
6. `triage-reviews` 171: `--progress "$(records_file ...)"` passes an empty path when the lookup refuses, and `sources` reads a missing file as an empty timeline. Capture `PF` first and stop on a refusal; the same for the blocks in finding 2.
7. `check` exit 4: no script reads `check`'s exit code today (callers are people and the messages at `dashboard.sh` 206, `registration_verify.sh` 136, `private_folder.sh` 163, `background_checks.sh` 308); say so in step 3 so "its callers" is settled.
8. `project_records_default` taking the clone changes its signature; its callers are `_project_registry.sh` 1313 and 2846 and `onboard-project` 505-506. Name them in step 1 or 11.

### Part 2 now

Part 2 does not depend on Part 3's open points and can proceed now, with finding 1 taken at implementation (it is local to `.agent/scripts/tests/`). Part 3's findings 2 and 3 do not touch it.

### Summary

The fifth review's must-fixes and the owner's split are taken; Part 3's file/disk split, caller rows, 1d, 1e and 1f are sound. Not ready: the Part 2 guard misses scripts its own suites run and the hook-scope suite is not named; `run-issue` and `address-findings` still build the progress path by hand; `set` does not say what it does with the workspace-repository refusal.

### Recommended Actions

- [ ] Finding 1: widen the guard's script list and scope to every suite; add `test_script_tests_hook_scope.sh` to Part 2.
- [ ] Finding 2: move `run-issue` 409/698/1068 and `address-findings` 97 onto the lookup, with a `test_skill_paths.sh` check.
- [ ] Finding 3: `set` and registration refuse the workspace-repository case; test it.
- [ ] Suggestions 4-8 as the planner sees fit.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 08:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

Owner answered "Start Part 2, revise Part 3 later": implement Part 2 only (the test-sandbox move, tests only, no behaviour change), taking the third plan review's must-fix 1 as a direction: the guard covers cross_model_review.sh and worktree_create.sh, checks every test suite (not only the moved ones), and test_script_tests_hook_scope.sh's allowlist and test_* scan cover the new helper; take the review's sandbox suggestions (correct the run-in-place / own-sandbox classes; copy .agent/project_types/). Part 3 is not implemented in this pull request. On Part 3 the owner answered "No: settle #727 first": Part 3 waits until the #727 design discussion (whether a project's timeline lives off the code branch, and what the merge gate reads) has an answer; its plan is then revised (must-fixes 2 and 3 of this review) and reviewed again.

## Implementation
**Status**: complete
**When**: 2026-12-09 08:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-393 at `d2745645`
**Commits**: 5b00b6dc, d2745645

Part 2 of the plan only (the test-sandbox move; tests only, no behaviour change), per the owner's "Start Part 2, revise Part 3 later". Part 3 is not implemented: it waits for #727. Only files under `.agent/scripts/tests/` changed; `generate_script_reference.sh --check` passes with no change to `script_reference.md`.

- `tests/_records_sandbox.sh` (new, sourced): `rs_make [<dir>]` builds a sandbox workspace (git repository on main, copies of `.agent/scripts/` without `tests/` and of `.agent/project_types/` (review suggestion 4), empty `projects.local` and `projects.d/`, a link to the main checkout's `.venv` so `cross_model_review.sh`'s plan parser finds the same interpreter); `rs_register <ws> <name> <type> <root> [k=v...]`, `rs_settings <ws> <name> <k=v>...`, `rs_worktree <ws> <issue>`; `RS_REAL_ROOT`/`RS_REAL_SCRIPTS`; one top-level EXIT trap on `$RS_ROOT` (issue #297). Deviation: the functions take the sandbox as their first argument (the plan wrote `rs_register <name> <type> <root>`), since `rs_make` runs in `$()` and cannot set a global.
- Classes corrected (review suggestion 4). Ran in place, now run a sandbox copy: progress_append, plan_correlation, address_findings, review_code_convergence, triage_reviews_integration, resolve_work_plans_dir, cross_model_review (its 7 reads of the script's function bodies too), dispatch_phase (`"$DP"`; `mk_sandbox` and `mk_project_sandbox` now use rs_make/rs_worktree/rs_register). Already sandboxed, setup only (real root and trap from the helper): records_write_gate, merge_pr, merge_pr_gate, package_issue_loop, worktree_create, project_integration_audit, merge_pr_skill; issue_review_entry builds its sandbox with rs_make/rs_worktree. Hand-made sandboxes with a deliberate shape (dispatch_phase's SBP1/SBP2/PSBW, merge_pr_skill's make_sandbox, the others' builders) are kept as they are.
- `test_records_sandbox.sh` (new, `chmod +x`; review must-fix 1): the sandbox's `records_owner` answers `workspace` for the sandbox and its worktree; a project registered only in the sandbox resolves; a registry error written there gives rc 2 naming the sandbox's file; rs_settings/rs_worktree/trap. The scan covers every `test_*.sh`, `test_*.py` and helper in the directory, not only the moved ones, for a records script named through the real scripts folder (`../`, `$(cd .. && pwd)`, `RS_REAL_*` or a variable assigned from those; copies excepted). Records scripts: the plan's five plus cross_model_review.sh, worktree_create.sh, project_setting.sh, register_project.sh, dashboard.sh, registration_verify.sh, project_integration_audit.sh, plus every script that calls a records lookup function (found by scan, 8 today). One named text read is allowed (test_skill_paths.sh's wording pin greps the real dispatch_phase.sh) and fails if stale. It also checks the 16 suites source the helper and tests the scan on synthetic lines. Run against main's suites in a scratch copy it flags exactly the 8 in-place suites.
- `test_script_tests_hook_scope.sh`: `RS_REAL_ROOT`/`RS_REAL_SCRIPTS` count as a root-derivation idiom (so the switched suites keep their entries instead of going stale), the scan reads `_*.sh` helpers too, new ROOT_READERS entries for `_records_sandbox.sh`, `test_records_sandbox.sh` and `test_records_write_gate.sh`, and two synthetic idiom checks. Count 505 -> 524 (added checks; none reworded).

### Counts (main -> after; each suite run on its own)

| Suite | Main | After |
|---|---|---|
| test_progress_append.sh | 23 | 23 |
| test_plan_correlation.sh | 18 | 18 |
| test_address_findings.sh | 24 | 24 |
| test_review_code_convergence.sh | 54 | 54 |
| test_triage_reviews_integration.sh | 70 | 70 |
| test_records_write_gate.sh | 68 | 68 |
| test_resolve_work_plans_dir.sh | 113 | 113 |
| test_merge_pr.sh | 187 | 187 |
| test_merge_pr_gate.sh | 259 | 259 |
| test_package_issue_loop.sh | 238 | 238 |
| test_worktree_create.sh | 120 | 120 |
| test_cross_model_review.sh | 891 | 891 |
| test_project_integration_audit.sh | 286 | 286 |
| test_dispatch_phase.sh | 244 | 244 |
| test_merge_pr_skill.sh | 138 | 138 |
| test_issue_review_entry.sh | 6 | 6 |
| test_records_sandbox.sh | new | 126 |
| test_script_tests_hook_scope.sh | 505 | 524 |

All pass with 0 failed. The sorted PASS labels match main's except timings and timestamps in a few labels (cross_model_review, merge_pr_gate, worktree_create). Also run: test_run_script_tests.sh (170 passed), test_generate_script_reference.sh (72 passed). Commits used SKIP=validate-script-tests; the other hooks passed. Not run: the full suite pass (left to CI).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 08:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-393 at `a00470da`
**Base**: main
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 5
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: only `.agent/scripts/tests/` and the issue-393 plan and progress change. No suite sets its own EXIT trap after sourcing the helper; `RS_ROOT` is never reassigned. The suite diffs remove only setup lines, no assertions. Ran, each on its own: test_records_sandbox.sh 126 passed 0 failed; test_script_tests_hook_scope.sh 524/0; test_progress_append.sh 23/0; test_issue_review_entry.sh 6/0; test_resolve_work_plans_dir.sh 113/0; test_dispatch_phase.sh 244/0; test_merge_pr_gate.sh 259/0. Codex cold read completed (EXIT=0) with 3 must-fix and 1 suggestion. Its 3 must-fix items are downgraded to suggestions here: the inherited GIT_DIR exposure already existed in the hand-made sandboxes and the runner unsets those variables; the registry helpers only misfire if a suite hands them the real root; the guard's gaps are heuristic limits that no current suite hits.

### Findings
- [x] (suggestion) Fail hard when `mktemp -d` fails and guard the trap with `${RS_ROOT:?}`. Bash 5.3 here errors on `cd ""`, but older bash may treat it as a no-op, which would make RS_ROOT the cwd — `.agent/scripts/tests/_records_sandbox.sh:55`
- [x] (suggestion, codex) Unset GIT_DIR/GIT_WORK_TREE/GIT_INDEX_FILE/GIT_COMMON_DIR in the helper so a suite run directly from a hook cannot reach the caller's repository; this predates the change and the runner already does it — `.agent/scripts/tests/_records_sandbox.sh:71`
- [x] (suggestion, codex) `_rs_need_ws` accepts any folder that has `.agent/projects.local`; require the path to be under `$RS_ROOT` — `.agent/scripts/tests/_records_sandbox.sh:89`
- [x] (suggestion, codex) The `cp` exemption skips the whole line, so `cp a b && bash "$SCRIPT_DIR/../progress_append.sh"` passes. Exempt only the cp command's own words and add synthetic cases (no current suite has such a line) — `.agent/scripts/tests/test_records_sandbox.sh:213`
- [x] (suggestion, codex) Check `scan_text`'s exit status so an awk read failure is not reported as a pass — `.agent/scripts/tests/test_records_sandbox.sh:293`

## Checkpoint
**Status**: complete
**When**: 2026-12-09 09:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the review approved, but one suggestion is a deletion risk: if mktemp -d fails on a bash that treats cd "" as a no-op, the EXIT trap could remove the current directory; address is a host token at publish)
**After**: publish
**Decision**: address

Fix all five suggestions before the push, each with a test where it is code: the helper exits when mktemp -d fails and the trap uses ${RS_ROOT:?} and removes only a path under the sandbox's own temporary parent; the helper unsets GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE and GIT_COMMON_DIR; _rs_need_ws requires a path under RS_ROOT; the guard's cp exemption covers only the copy, not the whole line; scan_text's exit status is checked.

## Implementation
**Status**: complete
**When**: 2026-12-09 09:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-393 at `ca6f5954`
**Addressed**: Local Review (Pre-Push) at `a00470da` (2026-12-09 08:59 -05:00)
**Commits**: 83999975, 98f08209, 5ca8fbde, a510302b, ca6f5954

Tests only: no file outside `.agent/scripts/tests/` changed, apart from this progress file. test_records_sandbox.sh goes from 126 to 143 checks. Every new helper test was also run against the old helper in a scratch copy: 13 of them failed there, so they catch the old behaviour.

### Actions
- [x] The helper exits 1 when `mktemp -d` fails, prints nothing, or gives a folder that is not below $TMPDIR (else /tmp), resolved once at source time. The EXIT trap removes `${RS_ROOT:?}` only while it is still strictly below that folder with no `..` part. Tests: three mktemp stand-ins (fails, prints nothing, prints `.`) stop the suite and leave the current directory and its marker file untouched. RS_ROOT moved outside the folder, set to the folder itself, set to `<folder>/sub/..` or set empty removes nothing. A normal RS_ROOT is made under $TMPDIR and removed. — `.agent/scripts/tests/_records_sandbox.sh:55`
- [x] The helper unsets GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE and GIT_COMMON_DIR. Test: with all four set to a host repository, they are unset after sourcing, rs_make builds its own repository, and the host gets no commit, branch or worktree. — `.agent/scripts/tests/_records_sandbox.sh:71`
- [x] `_rs_need_ws` resolves the path and requires it to be strictly below $RS_ROOT. Tests: rs_register refuses the real root and leaves its registry as it was. rs_register, rs_settings and rs_worktree refuse a sandbox-shaped folder outside the calling suite's $RS_ROOT. A `..` path that resolves below $RS_ROOT is accepted. — `.agent/scripts/tests/_records_sandbox.sh:89`
- [x] The guard cuts each line into commands at `; & |` and drops only those that are a `cp`. The `cd <dir>/.. && pwd)` idiom is kept whole before the cut. Synthetic lines: 4 new flagged lines (`cp ... && bash`, `cp ...; bash`, `if cp ...; then source`, `cp ... || bash ... | tee`) and 4 new clean ones (a copy followed by a run from the sandbox, a copy then chmod, `if cp`, `x="$(cp ...)"`). — `.agent/scripts/tests/test_records_sandbox.sh:213`
- [x] `scan_text` exits 2 when its names file is missing or empty, and awk's own non-zero status stands when a file cannot be read. The per-suite loop fails a suite whose scan fails instead of passing it, and the synthetic checks test the status too. Tests: an unreadable file, a missing names file and an empty names file each make scan_text fail. — `.agent/scripts/tests/test_records_sandbox.sh:293`

### Suites (each run on its own)
- test_records_sandbox.sh: 143 passed, 0 failed
- test_script_tests_hook_scope.sh: 524 passed, 0 failed (unchanged)
- test_cross_model_review.sh: the first run gave 890 passed, 1 failed, and its output was not kept, so the failing case is unknown. Three later runs each gave 891 passed, 0 failed (count unchanged). Treat it as intermittent, cause unknown.
- test_dispatch_phase.sh: 244 passed, 0 failed (unchanged)
- test_progress_append.sh: 23/0, test_issue_review_entry.sh: 6/0, test_merge_pr_gate.sh: 259/0, test_resolve_work_plans_dir.sh: 113/0 (all unchanged)

Commits used SKIP=validate-script-tests; the other hooks passed. Not run: the full suite pass, which is left to CI.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 09:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-393 at `0a6b2e22`
**Base**: main
**Depth**: Standard (reason: whole-diff classification, 21 files, tests only; fix round 2 reviewed by the lead, no cold read per handoff)
**Must-fix**: 1 | **Suggestions**: 2
**Round**: 2 | **Ship**: continue — round 2: must-fix rising (0 -> 1); the one must-fix is mechanical, a narrow round-3 check on it is enough

Scope: the five fixes 83999975, 98f08209, 5ca8fbde, a510302b, ca6f5954. Cross-model: skipped (no cold read per handoff). shellcheck --severity=warning clean on both changed files.

Checked and sound: the trap. Sourced with TMPDIR set to a folder with a trailing slash, to a symlink (with and without a slash), unset, empty, missing and relative: RS_ROOT is made under the resolved (pwd -P) parent and removed at exit; a missing or relative TMPDIR stops the suite with nothing removed. `_rs_need_ws` resolves with pwd -P and requires a path strictly below RS_ROOT (also pwd -P); a symlink that points out is refused. The git-variable unset runs before any rs_make. scan_text's status: a missing or empty names file gives 2, an unreadable suite file fails that suite. The command split catches a run after `;`, `&&`, `||`, `|` and `&`, and a `;` or `|` inside a double-quoted cp argument does not hide it.

Flake: test_cross_model_review.sh run on its own 6 times on this branch (891 passed, 0 failed each, about 125 s), 4 times on a detached origin/main (e26f1901, the branch's merge base; 891/0 each), and 2 more times on the branch with every CPU kept busy (891/0 each). The 890/1 failure did not recur in 12 runs, so the failing case is still unknown; nothing points at the sandbox. The suite's only changes are the sandbox setup and reading function bodies from the sandbox copy, and the case timing is unchanged.

### Findings
- [x] (must-fix) The guard strips single-quoted text without tracking double quotes, so apostrophes in double-quoted messages hide a run between them: `fail "can't"; bash "$SCRIPT_DIR/../progress_append.sh" || fail "won't run"` is not flagged (checked against the extracted scan_text). Strip '...' only outside "...", and add that line to the flagged synthetic cases. No current suite hides a hit this way: a run without the strip adds hits only in lines that are deliberately single-quoted (test_records_sandbox.sh's synthetic lines, test_skill_paths.sh's wording pins) — `.agent/scripts/tests/test_records_sandbox.sh:323`
- [x] (suggestion) The helper unsets 4 git variables. run_script_tests.sh also unsets GIT_OBJECT_DIRECTORY, GIT_ALTERNATE_OBJECT_DIRECTORIES and GIT_PREFIX. An inherited GIT_OBJECT_DIRECTORY would send rs_make's init commit into the host's object store, so use the runner's list — `.agent/scripts/tests/_records_sandbox.sh:90`
- [x] (suggestion) Contrived evasions remain. A run nested inside the cp command (`cp "$(bash "$SCRIPT_DIR/../progress_append.sh")" x`, `x=$(cp a b) bash "$SCRIPT_DIR/../progress_append.sh"`) is dropped with the copy, and a path built from single-quoted pieces (`"$SCRIPT_DIR"/'../progress_append.sh'`) is stripped. Note them as known limits in the scan_text comment, or treat a cp segment that holds `$(` as a run — `.agent/scripts/tests/test_records_sandbox.sh:335`

## Implementation
**Status**: complete
**When**: 2026-12-09 09:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-393 at `2e601704`
**Addressed**: Local Review (Pre-Push) at `0a6b2e22` (2026-12-09 09:47 -05:00)
**Commits**: 9b50e8f8, 2e601704

Tests only: no file outside `.agent/scripts/tests/` changed, apart from this progress file. test_records_sandbox.sh stays at 143 checks (new cases are folded into existing checks).

### Actions
- [x] (must-fix) scan_text drops a single-quoted word only outside double quotes, so an apostrophe in a double-quoted message no longer hides a run. Flagged synthetic lines added: the review's `fail "can't"; bash ... || fail "won't run"`, an `echo "it's"; source ...; echo "that's it"` variant, and one with escaped double quotes. Clean line added: `echo "it's" 'run $SCRIPT_DIR/../dispatch_phase.sh' "that's all"`. The suite's own clean case that was written in double quotes is rewritten with the '"'"' idiom; every other suite still passes the guard. The old scan_text, run on the new synthetic file, misses all eight new flagged lines. — `.agent/scripts/tests/test_records_sandbox.sh:323`
- [x] (suggestion) The helper unsets GIT_OBJECT_DIRECTORY, GIT_ALTERNATE_OBJECT_DIRECTORIES and GIT_PREFIX too (run_script_tests.sh's list). The test sets all seven and checks the host repository gains no object; the host commit's message now differs from rs_make's, since an identical commit hash hid the write. Against the old helper the test fails twice. — `.agent/scripts/tests/_records_sandbox.sh:90`
- [x] (suggestion) A cp command holding `$(` or a backquote, or closed by `)` before more words, is no longer exempt (the `$(cd <dir>/.. && pwd)` idiom is still not a run). A single-quoted piece glued to an unquoted path character keeps its text, and double quotes no longer split a path (`"$D"/x.sh`). Flagged lines added for the review's two cp cases, a backquote one, `"$SCRIPT_DIR"/'../progress_append.sh'` and `"$RS_REAL_SCRIPTS"/'dispatch_phase.sh'`; clean line added for a cp of `$(cd ... && pwd)/merge_pr.sh`. The header comment names the remaining limits (a path built at runtime, a name in a single-quoted word of its own). — `.agent/scripts/tests/test_records_sandbox.sh:335`

### Suites (each run on its own)
- test_records_sandbox.sh: 143 passed, 0 failed
- test_script_tests_hook_scope.sh: 524 passed, 0 failed (unchanged)
- The 16 moved suites, counts unchanged from the table above, all 0 failed: progress_append 23, plan_correlation 18, address_findings 24, review_code_convergence 54, triage_reviews_integration 70, records_write_gate 68, resolve_work_plans_dir 113, merge_pr 187, merge_pr_gate 259, package_issue_loop 238, worktree_create 120, cross_model_review 891, project_integration_audit 286, dispatch_phase 244, merge_pr_skill 138, issue_review_entry 6

Commits used SKIP=validate-script-tests; the other hooks passed. Not run: the full suite pass (left to CI).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 09:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-393 at `89fe87be`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff; whole-diff tier Standard, tests only)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Scope: the round-2 fixes 2e601704 (quote-aware strip, cp exemption, quoted-path joining) and 9b50e8f8 (seven git variables, changed host commit message). Cross-model: skipped (round-3 convergence check, no cold read per handoff). shellcheck --severity=warning clean on both changed files.

Checked: a single-quoted `"` does not hide a run. strip_sq skips a single-quoted piece whole, so its `"` never toggles the double-quote state; eight probe lines run against the extracted scan_text were all flagged (`echo '"'; bash ...; echo '"'`, `x='"';bash ...;y='"'`, a glued `a'"'b`, `printf '%s"'`, an escaped `\"` before `'` inside double quotes, `\'` outside quotes, and the same around a cp). The cp change flags no legitimate copy: the guard over every current suite passes. The clean case's rewrite prints the same line as before (`echo 'run $SCRIPT_DIR/../dispatch_phase.sh by hand'`, compared by printing both). The git-variable test sets all seven, and the object-store cksum check is sound now that the host commit differs from rs_make's.

Suites, each run on its own: test_records_sandbox.sh 143 passed, 0 failed; test_script_tests_hook_scope.sh 524 passed, 0 failed.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 09:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: round 3 pre-push review approved, no findings)
**After**: publish
**Decision**: publish

Publish Part 2 (the test-sandbox move) as its own pull request, "Part of #393" (Part 3 waits for #727, so the issue stays open).

## Integrated Review
**Status**: complete
**When**: 2026-12-09 10:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #738 at `83e098b`
**Sources**: 1 (local timeline; the round-3 pre-push review approved with no findings, nothing open at this head; no PR reviews or comments exist)
**Cross-source confirmations**: 0
**CI**: none

### Findings
(none)

### False positives
(none)

## Checkpoint
**Status**: complete
**When**: 2026-12-09 10:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner answered "Merge" on PR #738 (Part 2, the test-sandbox move). #393 stays open for Part 3, which waits for #727.
