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

## Plan Review
**Status**: complete
**When**: 2026-12-04 16:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #696 — Drop the host's full local test pass from the issue loop
**Plan**: `.agent/work-plans/issue-696/plan.md` at `53f4bcdb`
**Branch**: `feature/issue-696`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: wording in 4 skills, 1 script string, comments, rules file, design.md, ADR-0005 note, two test suites. No routing code. |
| Issue alignment | Good | Every checklist item of the issue is covered; the review-issue recommendations are taken up (wider file list, workspace `ci_wait=never` settled and stated, manifest suite named for his veto, sit-rep failing-CI line checked). Serves: "A safeguard has to earn its cost" (README, Quality of the work) — `docs/design.md#review-loop-and-timeline`, `docs/design.md#merge-gate`; both anchors exist (lines 855, 987) and the goal is README line 37. |
| File targeting | Needs work | `git grep -i "full pass\|trial merge\|no SKIP"` finds two describers of the host's pass the plan does not list: the `validate-script-tests` hook comment in `.pre-commit-config.yaml` (lines 85-93: "The host runs ... once per pull request, with no SKIP, at the publish checkpoint before the push (run-issue step 7)") and the header comment in `.agent/scripts/tests/run_script_tests.sh` (lines 153-158: "the host runs every hook once over the branch, with no SKIP, at the publish checkpoint before the push"). No test pins either. Every other grep hit is listed or correctly excluded (`research_digest.md`, `sitrep` line 919). |
| Consequences | Good | Readers checked: `next`, `review_progress.sh round`, `progress_read.py` have no full-pass field (confirmed: only comments in `dispatch_phase.sh` 82-84 and the `pass_rule` string at 626). Row 22 kept for a CI-failure `address`. `#700` change-log conflict noted. |
| Principle alignment | Good | Safeguard-cost decision is the owner's, quoted; design picture named with anchors; negative tests planned for the removed text; prior art stated (nothing built). |
| ADR compliance | Good | ADR-0005 cross-reference note per ADR-0008; ADR-0013 vocabulary unchanged; ADR-0014 handoff text only; ADR-0017 design sections in the same PR. |
| ROS conventions | N/A | Workspace plan. |

Host checks asked for: no checkpoint route the host still needs is lost (row 22 `address` at `merge`/`findings` stays; the orchestrator `publish`/`rounds` host answers stay; the manifest-work host-written `publish` checkpoint keeps its first two cases, only the "full-pass fix" case goes, which has no producer after the change). The Background checks section (`docs/design.md` line 1142) has no full-pass text and the plan leaves it to #700.

### Findings

1. **[File targeting]** (must-fix) — Add `.pre-commit-config.yaml` (the `validate-script-tests` comment, lines 85-93) and `.agent/scripts/tests/run_script_tests.sh` (header comment, lines 153-158) to Approach item 6 and Files to Change: both still say the host runs every hook once over the branch at the publish checkpoint. Note in the plan that the `.pre-commit-config.yaml` edit is comment-only, so it is not the Ask First "Changing CI configuration".
2. **[Consequences]** (suggestion) — `test_package_issue_loop.sh` (line ~891) extracts step 7's publish block from `run-issue/SKILL.md` as the only bash block holding both `gh_create_pr.sh` and `git push`. Removing step 7's full-pass text must keep that block whole and unique; add `test_package_issue_loop.sh` to the suites run in item 9.
3. **[Issue alignment]** (suggestion) — Step 9's "What remains" bullet carries the sit-rep failing-CI pointer; make sure the replacement paragraph in item 1 keeps that pointer (the plan says it does, "shown in the sit-rep"), and that step 9a's sentence "Step 9's full pass before the merge question runs after 9a" (line 1382) is among the grep-found removals.

### Summary

A careful, well-checked plan; the owner's decision is quoted and the workspace `never` case is stated, not assumed. One must-fix: two comment-only describers of the host's pass (`.pre-commit-config.yaml`, `run_script_tests.sh`) are missing from the file list. Small enough to carry into the implement handoff as a direction if the host prefers that to a revise.

### Recommended Actions

- [ ] Add `.pre-commit-config.yaml` and `run_script_tests.sh` comment edits to the plan (Finding 1)
- [ ] Run `test_package_issue_loop.sh` with the other suites (Finding 2)
- [ ] Keep the sit-rep pointer and remove the 9a ordering sentence (Finding 3)

## Checkpoint
**Status**: complete
**When**: 2026-12-04 16:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one comment-only must-fix, passed to implement as a direction)
**After**: plan
**Decision**: proceed

Directions for implement: (1) also update the comments in .pre-commit-config.yaml (validate-script-tests, ~lines 85-93) and .agent/scripts/tests/run_script_tests.sh (~lines 153-158); the .pre-commit-config.yaml edit is comment-only, no hook or setting changes, so it is not the Ask First CI change. (2) Run test_package_issue_loop.sh: step 7's publish block must stay whole and the only one of its kind. (3) Keep the sit-rep failing-CI pointer in the paragraph replacing step 9's section, and remove the 9a line "Step 9's full pass before the merge question runs after 9a".

## Implementation
**Status**: complete
**When**: 2026-12-04 16:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-696 at `40b08e0e`
**Commits**: 95c1f0b6, 93c50aac, 2136d995, 40b08e0e

Implemented the plan at `53f4bcdb` with the three directions of the 16:16 plan checkpoint. The host's full pass (before publish, before the merge question, on the merge answer, its trial merge, `Full pass:` lines and the local manifest-suite run) is removed from run-issue (steps 4, 7, 9, 9a, 11), orchestrator (checkpoint table: `merge` row's host column is now "—", `findings` row loses the re-shown-dialog clause; repeat limit; `stop`), address-findings (the host-pass finding, its `**Addressed**` form and wording), `dispatch_phase.sh` (`pass_rule` and header), the rules file (hook-rule row rewritten with the 2026-12-04 words, 2026-11-13 and 2026-11-30 quotes kept as superseded history; manifest-work row and section: two cases, `merge` his alone), `script_reference.md`, the ci_wait describers (`ci_wait.sh`, `_project_registry.sh`, `projects.local.example`, onboard-project), `docs/design.md` (Review loop, Merge gate, one change-log row) and an ADR-0005 note.

Directions: (1) `.pre-commit-config.yaml` (comment only, no hook or setting change) and `run_script_tests.sh` header updated; (2) `test_package_issue_loop.sh` run, step 7's publish block intact; (3) step 9's replacement paragraph keeps the sit-rep failing-CI pointer, and the 9a line "Step 9's full pass before the merge question runs after 9a" is removed.

Not touched: background-checks sections (#700), AGENTS.md, CLAUDE.md, research_digest.md, sitrep.

Suites run (each on its own, all exit 0): test_skill_paths 284 passed, 0 failed; test_dispatch_phase 244/0; test_package_issue_loop 228/0; test_ci_wait_setting 50/0; test_merge_pr 187/0; test_merge_pr_skill 138/0; test_merge_pr_gate 259/0; test_script_tests_hook_scope 470/0; test_run_script_tests 170/0; test_project_registry 423/0; test_design_anchors 82/0; test_records_write_gate 68/0; test_review_code_convergence 54/0; test_sitrep_carried 78/0. Not run: the other ~20 suites `grep -lwF _project_registry.sh` lists (that file's change is a comment); left to CI on main and the nightly check. New negative checks in test_skill_paths were verified to catch the old text of all five files they scan.

Open for the owner's veto (from the plan): the manifest tool's local pre-merge suite goes with the rest; CI on main runs it on Python 3.10 and 3.14.

### Actions
- [x] Plan items 1-9 — files above
- [x] Checkpoint directions 1-3 — `.pre-commit-config.yaml`, `run_script_tests.sh`, `run-issue/SKILL.md` step 9 and 9a

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 16:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-696 at `388ace0e`
**Base**: main
**Depth**: Deep (reason: governance and enforcement files — run-issue, address-findings, orchestrator, host_standing_rules, dispatch_phase.sh, .pre-commit-config.yaml, ADR-0005, design.md — 18 files, +458 -640)
**Must-fix**: 1 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

Outside reviewers: gemini complete, codex complete (Claude adversarial subagent also ran). Suites run in this worktree: test_skill_paths 284 passed, 0 failed; test_dispatch_phase 244 passed, 0 failed; shellcheck --severity=warning clean on the six changed scripts. Routes checked and intact: run-issue step 9's CI-failure route (`**Decision**: address` at `merge`/`findings`, step 11's precondition) and the manifest-work publish checkpoint (both cases, `merge` his alone). Plan drift: none (the review-plan must-fix files were added; research_digest.md and sitrep/SKILL.md left unchanged as planned).

### Findings
- [x] (must-fix) Manifest-work row says "the cold read, and CI read the fix" for a must-fix with no second round; the workspace's CI runs on no pull request (issue 550), and with the host pass gone nothing but the cold read and the pass's own suites read it before the merge: say CI on `main` reads it after the merge (gemini, Claude adversarial) — `.agent/knowledge/host_standing_rules.md:48`
- [x] (suggestion) "under `never` ... nothing holds the merge" overstates it: `merge_pr.sh` still waits for an in-progress review check-run (as `ci_wait.sh:28-31` says) and the owner's answer holds it; narrow to "no CI wait and no local pass", in the standing-rules row and the test pin too (gemini, codex) — `.claude/skills/run-issue/SKILL.md:981`, `.agent/knowledge/host_standing_rules.md:32`
- [x] (suggestion) A nightly-check failure reaches the sit-rep through the background-checks results (`sitrep_background.sh`), not the failing-CI-on-default-branch line, and the nightly runs the shell suites only, not every hook or the manifest suite; also the nightly is "once it is on" / "once on" / stated as present in different files (#693 is merged, switched on per machine) — pick one wording, e.g. "where it is switched on" (codex, Claude adversarial) — `.claude/skills/run-issue/SKILL.md:985`, `docs/design.md:1013`, `.claude/skills/address-findings/SKILL.md:250`
- [x] (suggestion) The new negative check is a phrase blocklist, the fragile form the #691 rule warns about (a reword such as "trial merge with main" passes); prefer structural markers (no `Full pass:` record field, no "The full pass again" step heading or bullet, no `trial-merge-issue` worktree name), give design.md's Review loop and Merge gate a negative check with the change log excluded, print `${f#"$WS_ROOT"/}` not `basename` (three files are SKILL.md), and replace the vacuous `once per pull request, with no SKIP` check (0 matches on main) with one on the removed row text (gemini, codex, Claude adversarial) — `.agent/scripts/tests/test_skill_paths.sh:932-937,1011-1025`
- [x] (suggestion) address-findings step 2 now acts only on review boxes, so an `address` answer at `merge`/`findings` for a CI failure (run-issue step 9's route) and any legacy checkpoint quoting a host-pass failure exit "nothing to address"; gap predates this change (main never covered CI), but the deleted bullet was the only checkpoint-quoted-failure path — generalise it to "a failure quoted in the `address` checkpoint" or say how such a checkpoint is handled; no open issue holds one today (465 ended in a merge) (codex, Claude adversarial) — `.claude/skills/address-findings/SKILL.md:108`
- [x] (suggestion) With the pre-merge manifest-suite run gone, the hook rule gives a change under `tools/repos-manifest/` no suite ("any other changed file ... gets none"); the plan put the manifest suite up for the owner's veto — either name `pytest tools/repos-manifest/tests` as that pass's own suite or record his answer (gemini) — `.agent/scripts/dispatch_phase.sh:626`
- [x] (suggestion) Stale comment: "the full pre-commit pass is the host's (run-issue step 7)" (Claude adversarial) — `.agent/scripts/tests/test_dispatch_phase.sh:947`
- [x] (suggestion) The Hook rule still cites "yes, one local run before a pr" as its authority, which this change supersedes; mark it superseded as host_standing_rules.md does (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:502-504`

## Implementation
**Status**: complete
**When**: 2026-12-04 16:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-696 at `21ae5a34`
**Addressed**: Local Review (Pre-Push) at `388ace0e` (2026-12-04 16:27 -05:00)
**Commits**: 8a4ba9ca, 9558db9f, c5c319c3, 4a4a5099, 6fbbb429, 831c5f12, 2bf6246c, 21ae5a34

Fix pass for round 1, with the host's decisions on each suggestion applied.

Suites run (each on its own, all exit 0): test_skill_paths 294 passed, 0 failed; test_dispatch_phase 244/0; test_package_issue_loop 228/0; test_ci_wait_setting 50/0; test_merge_pr 187/0; test_merge_pr_skill 138/0; test_merge_pr_gate 259/0; test_script_tests_hook_scope 470/0; test_run_script_tests 170/0; test_project_registry 423/0; test_design_anchors 82/0; test_records_write_gate 68/0; test_review_code_convergence 54/0; test_sitrep_carried 78/0. Changed script with no suite of its own beyond those: none. The manifest tool's suite was not run: no file under tools/repos-manifest/ changed.

### Actions
- [x] (must-fix) Manifest-work row: the fix pass's own suites and the cold read read the fix before the merge; CI on `main` reads it after — `.agent/knowledge/host_standing_rules.md:48` (8a4ba9ca)
- [x] Under `never`, no CI wait and no local pass hold the merge; a review check-run in progress and the owner's answer still do (run-issue, rules row, test pin) — `.claude/skills/run-issue/SKILL.md:981` (9558db9f)
- [x] One nightly wording, "where it is switched on"; it runs the shell suites and its failures show in the sit-rep's background-check results (run-issue, address-findings, rules, design.md Review loop and Merge gate only, ADR-0005 note, dispatch_phase.sh, ci_wait comments); background-checks sections left to #700 — (c5c319c3)
- [x] Negative checks use structural markers (`Full pass:`, "The full pass again", `trial-merge-issue`, `**Addressed**: host full pass`), design.md read up to its change log, relative paths printed, script-reference check now tests text main had; a pin for the one nightly wording — `.agent/scripts/tests/test_skill_paths.sh` (4a4a5099). The marker loop covers run-issue, address-findings, the rules file and design.md; orchestrator and dispatch_phase.sh held none of the markers, so they stay pinned by the table check and test_dispatch_phase.sh; design.md's old text held none either, so it is pinned positively and kept in the loop
- [x] address-findings step 2: a CI failure the owner answered `address` is an open finding until a complete Implementation follows, `**Addressed**: CI failure at <head sha> (Checkpoint <its When>)`; run-issue step 9 has the checkpoint and handoff quote the failing checks — (6fbbb429)
- [x] A change under `tools/repos-manifest/` runs that tool's pytest suite against the worktree's code (PYTHONPATH and an import-path check), in run-issue step 4, address-findings step 4 and the handoff; rules row and design.md say so — (831c5f12)
- [x] Stale comment — `.agent/scripts/tests/test_dispatch_phase.sh:947` (2bf6246c)
- [x] Hook rule's authority cites 2026-12-04 "Drop it now", the 2026-11-13 local-run quote named as superseded — `.claude/skills/run-issue/SKILL.md:502` (21ae5a34)

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 16:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-696 at `5104ba9d`
**Base**: main
**Depth**: Deep (reason: whole-diff classification unchanged from round 1 — governance and enforcement files, run-issue, address-findings, host_standing_rules, dispatch_phase.sh, ADR-0005, design.md)
**Must-fix**: 3 | **Suggestions**: 3
**Round**: 2 | **Ship**: continue — round 2: 3 must-fix is high; another independent read warranted (all three are mechanical file:line fixes)

Round-1 findings: all 8 fixed in 8a4ba9ca..21ae5a34 (manifest row now says CI on main reads the fix after the merge; "nothing holds the merge" narrowed; one nightly wording, its sit-rep place and its shell-suite scope, checked against background_checks/test_suite; structural markers, rel paths, design.md in the loop, non-vacuous script_reference check, which matches main once; CI-failure route in address-findings step 2; manifest suite in the hook rule; stale comment; hook-rule authority). Outside reviewers: gemini complete, codex complete. Suites run here: test_skill_paths 294 passed, 0 failed; test_dispatch_phase 244/0; test_ci_wait_setting 50/0; shellcheck --severity=warning clean on six changed scripts. The manifest-suite command was run: with the export, the import resolves to the worktree's src; without it, to main's. Not carried: codex's legacy host-pass `address` checkpoint (no in-flight issue holds one: 696 and 700 are the only workspace worktrees, 700's timeline has none, 465 ended in a merge); codex's "merge_pr.sh also refuses" (a refusal is not a hold; the text is about what waits).

### Findings
- [x] (must-fix) The new marker check catches only the old text restored, not a reworded return: a scratch copy of run-issue with an added step "the host runs every hook over the branch once, with no SKIP: `.venv/bin/pre-commit run --files ...`" passes the four-marker check. The pass's own command is the stable marker (main's run-issue has it once, the branch has none): also fail on `pre-commit run` or `.venv/bin/pre-commit` in run-issue, orchestrator, address-findings and host_standing_rules, and put orchestrator back in the loop (Claude lead, gemini) — `.agent/scripts/tests/test_skill_paths.sh:1046-1054`
- [x] (must-fix) The manifest-suite instruction gives the export, the import check and the background pytest run as separate steps; a sub-agent's shell resets between calls, so a pytest run in its own call without the export silently tests main's code. Give one chained, guarded command (cd to the worktree, export, check the import path is under the worktree, then pytest), and add `-rs` so skipped tests show their reason, in the handoff text and both skill copies, with the test pins (gemini, codex) — `.agent/scripts/dispatch_phase.sh:628`, `.claude/skills/run-issue/SKILL.md:517-527`, `.claude/skills/address-findings/SKILL.md:210-220`
- [x] (must-fix) The CI-failure bullet reads "the newest `## Checkpoint` entry (`**After**: merge` or `findings`)"; after a failed fix pass answered `retry` at `phase-failed`, that checkpoint is the newest, so the retry exits "nothing to address", against the bullet's own "a retry still fixes it". Match the newest `merge` or `findings` checkpoint answered `address` (gemini) — `.claude/skills/address-findings/SKILL.md:108`
- [x] (suggestion) "Superseded history" lists "yes, do the third option on both machines" (the 2026-11-13 SKIP rule, still in force) and the 2026-11-30 manifest-suite yes (now carried by the dispatched pass) as removed by issue 696; separate what is still active from what was dropped (gemini) — `.agent/knowledge/host_standing_rules.md:32`
- [x] (suggestion) The CI-failure bullet says "Reproduce the failing check locally with the suite or hook it names"; in a project root with `ci_wait=wait` a failing check may be a build or workflow step; say "the command the check runs" (gemini) — `.claude/skills/address-findings/SKILL.md:122`
- [x] (suggestion) The bullet is titled "A CI failure the owner answered `address`", but under `/orchestrator` the host may answer `findings` too; "answered `address`" without naming who (gemini) — `.claude/skills/address-findings/SKILL.md:108`

## Implementation
**Status**: complete
**When**: 2026-12-04 16:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-696 at `2ba34e3d`
**Addressed**: Local Review (Pre-Push) at `5104ba9d` (2026-12-04 16:45 -05:00)
**Commits**: 877cb336, 21e0f4c1, 161de634, 2ba34e3d

Fix pass for round 2, with the host's directions.

Suites run (each on its own, all exit 0): test_skill_paths 301 passed, 0 failed; test_dispatch_phase 244/0; test_package_issue_loop 228/0; test_ci_wait_setting 50/0; test_merge_pr 187/0; test_merge_pr_skill 138/0; test_merge_pr_gate 259/0; test_script_tests_hook_scope 470/0; test_run_script_tests 170/0; test_project_registry 423/0; test_design_anchors 82/0; test_records_write_gate 68/0; test_review_code_convergence 54/0; test_sitrep_carried 78/0. The manifest command's import check was run by hand from this worktree: with the export it passes; with PYTHONPATH elsewhere it exits 1, naming the main checkout's module. The manifest pytest suite itself was not run: no file under tools/repos-manifest/ changed.

### Actions
- [x] (must-fix) The marker check also fails on `pre-commit run` or `.venv/bin/pre-commit`, orchestrator back in the loop; in-suite proof: a scratch run-issue with a host pre-commit step before the push fails it, and so does main's run-issue (skipped once main carries issue 696) — `.agent/scripts/tests/test_skill_paths.sh` (877cb336)
- [x] (must-fix) The manifest suite is one chained, guarded command (cd, export, import check that exits non-zero unless repos_manifest is the worktree's, pytest -q -rs) in the handoff and both skills; pins assert the command and that no separate `print(repos_manifest.__file__)` step remains — `dispatch_phase.sh`, `run-issue/SKILL.md` step 4, `address-findings/SKILL.md` step 4 (21e0f4c1)
- [x] (must-fix) The CI-failure checkpoint is found by `**After**` merge/findings and `**Decision**` address, past a newer `retry`; one awk line in the skill, run in test_skill_paths on two fixture timelines — `address-findings/SKILL.md` step 2 (161de634)
- [x] The rules row separates quotes still in force (the 2026-11-13 SKIP rule; the 2026-11-30 manifest-suite yes, now carried by the dispatched pass) from those dropped — `.agent/knowledge/host_standing_rules.md:32` (2ba34e3d)
- [x] Reproduce with "the command the failing check runs (a suite, a hook, a build or a workflow step)" — (161de634)
- [x] Bullet titled "A CI failure answered `address`", no answerer named — (161de634)

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 16:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-696 at `0cf88a2e`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Scope: the round-2 findings and the fix diff 877cb336..0cf88a2e only. Cross-model: skipped (round-3 convergence check, per handoff). All six round-2 findings are fixed:
- The marker check now also fails on the pass's own command (`pre-commit run`, `.venv/bin/pre-commit`), and the orchestrator is back in the loop. A mutation self-test proves a reworded host step is caught.
- The manifest suite is one chained, guarded command with `-rs`. I ran its guard: it exits 0 on the worktree's code and exits 1 with a message when the import comes from main.
- address-findings finds the CI checkpoint by `**After**` and `**Decision**`. Its awk line is tested on a fixture with a newer `retry`.
- The standing rules separate the quotes still in force from those dropped.
- "The command the check runs" and "answered `address`" are worded as suggested.

The self-skip is sound. Only the meta-check, the one that runs the marker check on main's pre-change run-issue, skips once main carries issue 696. The negative loop over the current run-issue, address-findings, orchestrator, standing rules and design.md runs unconditionally, and so does the mutation self-test. The skip therefore cannot hide a real return of the pass. It only stops re-proving the check against a version of main that no longer exists. It prints no skip line, which I judge below the suggestion threshold.

Suites: test_skill_paths 301 passed, 0 failed; test_dispatch_phase 244 passed, 0 failed; shellcheck --severity=warning clean.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 16:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, 0 findings)
**After**: publish
**Decision**: publish

No full local pass, by the owner's decision of 2026-12-04 (the change this branch writes down). The branch is level with main and merges cleanly.

## Local Review
**Status**: complete
**When**: 2026-12-04 16:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #702 at `7047a70`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 1

### Findings
- [x] (must-fix) The manifest-suite text names `vcs` as a tool whose tests skip, but the `vcs` fixture fails without it (conftest.py:46), and it drops the prerequisites the old text named: `pytest` and `vcs2l` come from the tool's `[test]` extra, which `make setup` does not install, so a pass on a freshly set up machine gets failures it cannot fix in code. Restore the prerequisites, say a missing `vcs` fails, and tell setup failure from test failure — `.agent/scripts/dispatch_phase.sh:628`, `.claude/skills/run-issue/SKILL.md`, `.claude/skills/address-findings/SKILL.md` (manifest-suite paragraphs)
- [x] (suggestion) The plan's open question has the manifest suite go with the rest (left to CI on main), but the diff adds it to every dispatched pass that touches `tools/repos-manifest/`, a run of well over 10 minutes; reconcile plan and change, or name the owner decision behind it — `.agent/work-plans/issue-696/plan.md:142`

Codex findings not kept: test_skill_paths.sh running the skill's awk line through bash -c (the skill text is reviewed repository content, the same trust as the test itself, and testing that exact line is the point); in-flight host-pass address checkpoints left unrouted by address-findings (no open drive holds one: issue 700's timeline has no checkpoint, and PR 702 is the only open pull request).

## Implementation
**Status**: complete
**When**: 2026-12-04 17:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #702 at `b0ef3d9f`
**Addressed**: Local Review at `7047a70` (2026-12-04 16:56 -05:00)
**Commits**: 33db5ab3, b0ef3d9f

Fix pass for Codex's cold read of PR 702.

Suites run (each on its own, all exit 0): test_skill_paths 305 passed, 0 failed; test_dispatch_phase 244/0; test_package_issue_loop 228/0; test_ci_wait_setting 50/0; test_merge_pr 187/0; test_merge_pr_skill 138/0; test_merge_pr_gate 259/0; test_script_tests_hook_scope 470/0; test_run_script_tests 170/0; test_project_registry 423/0; test_design_anchors 82/0; test_records_write_gate 68/0; test_review_code_convergence 54/0; test_sitrep_carried 78/0. The prerequisite check was run by hand: it prints "prerequisites: present" with this machine's main venv and "not run: prerequisites missing" with a python and vcs that lack them. The manifest pytest suite was not run: no file under tools/repos-manifest/ changed.

### Actions
- [x] (must-fix) Manifest-suite text in the handoff and both skills: the `[test]` extra (pytest, vcs2l) is checked first in the main checkout's venv; when missing the pass reports "manifest suite: not run: prerequisites missing" with `<main checkout>/.venv/bin/python -m pip install -e "<main checkout>/tools/repos-manifest[test]"` for the owner and runs nothing; a missing vcs fails the cloning tests (conftest.py's vcs fixture), colcon or cmake missing skips the colcon tests, a few tests skip by platform. Pinned in test_dispatch_phase and test_skill_paths, including the conftest and pyproject facts and a negative check that no text says a missing vcs skips — `dispatch_phase.sh`, `run-issue/SKILL.md` step 4, `address-findings/SKILL.md` step 4 (33db5ab3)
- [x] plan.md's open question now says the dispatched agents run the manifest suite (host's decision after round 1, for the owner's veto), in the background, well over 10 minutes — `.agent/work-plans/issue-696/plan.md:142` (b0ef3d9f)

## Implementation
**Status**: complete
**When**: 2026-12-04 17:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #702 at `b1a8c948`
**Commits**: b1a8c948

Merge of origin/main into feature/issue-696 (merge commit, not a rebase) after PR 703 (issue 700, nightly tests clone from the public repository) landed.

Conflicts: one, in `docs/design.md`'s change log, the last row of each side. Both rows kept, in date order; both are dated 2026-12-04, so main's #700 row (already on main) comes first and #696's row after it, as earlier merges ordered them. Each row keeps its own line count. Every other file merged cleanly: the #700 files (`background_checks/test_suite`, `background_checks.sh`, `knowledge/background_checks.md`, their three suites, issue-700 records) do not overlap this branch's.

Wording check: #700 rewrote the Background checks section (`test_suite` clones the default branch anonymously from the public address and still runs `run_script_tests.sh`; "Nothing fetches", `BG_FETCH` gone). This branch's text in the Review loop, the Merge gate, the skills, the rules file, ADR-0005 and `dispatch_phase.sh` says "the nightly check where it is switched on", that it runs the shell suites and that its failures show in the sit-rep's background-check results. That still holds after #700 (the check runs `run_script_tests.sh`; the sit-rep reads it through `sitrep_background.sh`), and nothing on this branch speaks of the fetch or the copy of the main checkout, so no text changed.

Suites run (each on its own, all exit 0): test_skill_paths 305 passed, 0 failed; test_dispatch_phase 244/0; test_design_anchors 82/0; test_test_suite_check 216/0; test_background_checks 275/0; test_sitrep_background 114/0. Nothing broke; no fix was needed.

## Local Review
**Status**: complete
**When**: 2026-12-04 17:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #702 at `4556f9f2`
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1

Scope: the cold read's two findings, their fix (33db5ab3, b0ef3d9f) and the merge of main (b1a8c948). Cross-model: skipped (round-3 convergence check, per handoff). Both cold-read findings are fixed. The manifest-suite text in the handoff and both skills now checks the `[test]` extra first and says a missing `vcs` fails (checked against conftest.py's `vcs` fixture, which calls `pytest.fail`) while missing colcon or cmake skips. The `.venv/bin/vcs` fallback in the check matches conftest's PATH, which appends the running Python's directory. pyproject's `test` extra is pytest and vcs2l, and the Makefile's `repos-manifest.done` installs without it. plan.md's open question now names the host's decision for the owner's veto. The merge kept both change-log rows in date order, main's #700 row first. Each keeps its own line count, as earlier merges did.

Leaving the `[test]` install to the owner is sound. The main checkout's venv is shared by every worktree and session, and the Makefile mutates it only under its lock. A pass that installed into it would change shared state from a sub-agent. The pass reports "not run" with the command, so the skip does not pass silently.

Suites run: test_dispatch_phase 244 passed, 0 failed; test_skill_paths 305/0; test_design_anchors 82/0.

### Findings
- [ ] (suggestion) "manifest suite: not run: prerequisites missing" reaches only the pass's progress entry. Nothing in run-issue has the host carry it into the merge question, so the owner could answer `merge` on a manifest change whose suite never ran, and only CI on `main` would read it afterwards. Have the host name a "not run" suite in the merge question. — `.claude/skills/run-issue/SKILL.md:548-554`

## Integrated Review
**Status**: complete
**When**: 2026-12-04 17:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #702 at `4dc6f33`
**Sources**: 1 (Local Review @ `4556f9f` (covers 4dc6f33 via bookkeeping)); no PR reviews or conversation comments; no Copilot requested; CI: no check-runs on the head (workspace CI runs only on pushes to main)
**Cross-source confirmations**: 0
**CI**: none

The cold read (Codex, Local Review @ `7047a70`) is closed: its must-fix and suggestion are ticked and the convergence review at `4556f9f` confirmed both fixes. One open suggestion carries forward. Verified valid: run-issue's merge-checkpoint text (around line 1020-1035) says no CI wait and no local pass hold the merge under `ci_wait=never` (the workspace's setting), and nothing there carries a fix pass's "manifest suite: not run: prerequisites missing" into the merge question; the only catch is `validate.yml` on main after the merge.

### Findings
- [x] (suggestion, Local Review @ `4556f9f`) Have the host name any suite a pass reported "not run" (e.g. "manifest suite: not run: prerequisites missing") in the merge question, so the owner does not answer `merge` on a manifest change whose suite never ran — `.claude/skills/run-issue/SKILL.md` (deferred: issue #705, at the owner's merge answer)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 17:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner answered "Merge" with one suggestion open, deferred to issue #705, opened by the host on that answer. The cold read ran (Codex). No full local pass, by his decision of 2026-12-04, which this pull request records.
