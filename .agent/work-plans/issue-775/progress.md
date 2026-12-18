---
issue: 775
---

# Issue #775 — Dispatched agents pick their suites by file name and miss the suites that scan other suites

## Issue Review
**Status**: complete
**When**: 2026-12-18 00:34 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #775

### Scope Assessment

**Well-scoped?** Yes. One rule change (the handoff names the hook's selection command), its restatements, and two tests fit one pull request. The "Not in this issue" gap (host reads CI on `main` after its merge) is rightly left out; it is a second issue if the owner wants it.
**Right repo?** Yes, workspace (`.agent/scripts/`, skills, knowledge).
**Serves**: A safeguard has to earn its cost, and reviews that catch the real problems (a failure on `main` for two days across five merges) — `docs/design.md#rules` (the hook rows) and the issue-loop section of `docs/design.md#the-design`.
**Design picture?** No change expected. The design states no sentence about which suites a dispatched agent runs; the plan should grep to confirm (ADR-0017).
**Dependencies**: none open. Related, closed: #465, #696, #596 (PRs 768, 774), #550.

**Claims checked against the code**
- Handoff text: `dispatch_phase.sh` line 723 gives the file-name recipe as the issue says (`test_<name>.sh`, `test_<name>_*.sh`, suites naming the script, `test_skill_paths.sh` for skill/knowledge text, each changed suite file). It says "do not run every suite", and "a suite that reaches a script only through another script or an import is left to CI".
- Hook comment above `validate-script-tests` (`.pre-commit-config.yaml` lines 123-141) says the same: agents "run only the suites that test what they changed". It also says CI runs every suite on `main` because the file list includes the runner.
- Selection: `suites_for_files.sh` follows references and `# scans:` declarations; `test_records_sandbox.sh` declares `# scans: .agent/scripts/`, which is how a change to any suite reaches it. The mechanism the issue asks for exists and is tested (`test_script_tests_hook_scope.sh`).
- Counts differ a little from the issue. Today `test_skill_paths.sh` alone selects 10 of 83 suites (issue: 8), and that file plus the `design-discussion` skill selects 18 (issue: 15). The suites list has grown since the issue's figures, or its measurement used another state; the plan should recount rather than quote. The point stands: `test_records_sandbox.sh`, `test_records_write_gate.sh` and `test_script_tests_hook_scope.sh` are all in the selection.
- Cost, measured now: `run_script_tests.sh -j 4 --files .agent/scripts/tests/test_skill_paths.sh` ran 10 of 83 suites, all passed, in 130 s (about 2 min 11 s wall). The 2026-11-13 timings in #465 were about 4 minutes at 4 jobs for the full pre-commit pass on a branch, 14 to 18 minutes at one job. So a typical scoped run costs about half a minute-to-two-minute class, not the 5 to 10 minutes of the dropped pass; a change that selects ALL would cost several minutes (not measured here, and not to be run).
- Other selections: a change to `dispatch_phase.sh` selects 8+ suites; a `_*.sh` helper selects ALL (`_project_registry.sh` confirmed); `.claude/skills/run-issue/SKILL.md` selects 4.

**Against the owner's decisions**
- #465 (2026-11-13): the rule is "run only the suites the change touches", no full pass, host runs none. The hook's selection is that same sentence made exact, so the asked change stays inside it. Note #465's Where-things-stand also says "Which suites a change reaches (issue #410)" is the hook's job; using #410's answer is consistent.
- #696 (2026-12-04, "Drop it now"): dropped the host's full pass; says dispatched passes "still run the suites that test what they changed". Same reading: inside it. The change does not add a host pass and does not run a whole suite before a merge in the normal case.
- Only two places could change a decision. (1) The ALL answer: if the handoff told an agent to run every suite when the selection says ALL, that would be a whole-suite run before the merge, contrary to the owner's rule; that is his call, not the plan's. The plan can stay inside the rule by keeping today's behaviour for ALL (the file-name recipe for the changed files, rest left to CI on `main`, which already runs everything), and say so. (2) Trade of wait time: about 2 minutes per scoped run on a skill-text or suite change is a new cost he did not weigh by name (he weighed 5 to 10 minutes). It is within "suites that test what they changed", so it needs no decision, but state the numbers in the pull request so he can veto.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| A safeguard has to earn its cost | Watch | A scoped run costs about 2 minutes where one suite cost seconds. The failure it prevents (a red `main` for two days) is real; state both numbers in the plan and the PR. |
| Enforce what matters, as simply as possible | OK | Replaces a prose recipe with the tested selection command, and asks for a test that fails on drift. |
| A change includes its consequences | Action needed | Handoff, hook comment, `address-findings`, `run-issue`, `host_standing_rules.md` each restate the recipe today. After the change the rule is written once (the command) and the others point to it or repeat the same words, and the new drift test covers the handoff and the hook comment together. |
| Verify before claiming | OK | The issue's figures (8 and 15 suites) were off by today's state; recount in the plan and measure the times for the three changes the issue names. |
| Only what's needed | OK | The host-reads-CI gap is correctly kept out. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0005 (CI is the enforcement layer, hooks the local mirror) | Yes | CI on `main` still runs every suite; this narrows the agents' gap, it does not replace CI. |
| ADR-0013 (progress timeline) | Yes | The handoff already has agents name each suite with its result line; keep that, add "the selection command's summary line". |
| ADR-0017 (design in the same change) | Watch | No design sentence expected; confirm by grep. |

### Consequences

- Update the same rule everywhere it is written: `dispatch_phase.sh` line 723 text, the comment above `validate-script-tests` in `.pre-commit-config.yaml`, `address-findings`, `run-issue`, `.agent/knowledge/host_standing_rules.md` (grep for "suites that test what", "test_skill_paths.sh when you changed").
- Editing `.pre-commit-config.yaml` makes the hook select every suite on commit; put that edit in the last commit (dispatched agents skip the hook with `SKIP=validate-script-tests`).
- `test_dispatch_phase.sh` pins the handoff wording (about lines 942-1002 per #465's review) and `test_skill_paths.sh` may pin skill text; both need updating with the wording.
- Add the drift test to `test_script_tests_hook_scope.sh` (it already reads `suites_for_files.sh`), plus one case: a changed suite file selects `test_records_sandbox.sh`, `test_records_write_gate.sh` and itself.

### Recommendations

- Name one command in the handoff (`bash .agent/scripts/tests/run_script_tests.sh -j 4 --files <the changed files>`) in place of the file-name recipe; the job count is required by the conventions, never the bare flag.
- Say what an agent does when the selection prints ALL: keep today's rule (the changed files' own suites by file name, the rest left to CI on `main` and the nightly check), and do not tell it to run every suite. Only the owner could change that; do not ask him unless the plan wants to.
- In the plan, recount the selections and measure the scoped run for the three changes the issue names (the commit above, a one-script change, a skill-text change), and state the times in the PR for his veto.
- Test: one case that fails when the handoff text and the hook's comment name a different selection than `run_script_tests.sh --files`, and one case that a changed suite file selects the three suites that scan the tests folder.
- Keep the host-reads-CI-on-`main` gap as a separate issue; offer it to the owner, do not fold it in.

### Actions
- [ ] Handoff, hook comment, address-findings, run-issue and host_standing_rules each restate the recipe; write the rule once and let the drift test cover handoff and hook comment together.
- [ ] Name one command in the handoff (`bash .agent/scripts/tests/run_script_tests.sh -j 4 --files <the changed files>`) in place of the file-name recipe; the job count is required by the conventions, never the bare flag.
- [ ] Say what an agent does when the selection prints ALL: keep today's rule (the changed files' own suites by file name, the rest left to CI on `main` and the nightly check), and do not tell it to run every suite. Only the owner could change that; do not ask him unless the plan wants to.
- [ ] In the plan, recount the selections and measure the scoped run for the three changes the issue names, and state the times in the PR for his veto.
- [ ] Test: one case that fails when the handoff text and the hook comment name a different selection than `run_script_tests.sh --files`, and one case that a changed suite file selects the three suites that scan the tests folder.
- [ ] Keep the host-reads-CI-on-`main` gap as a separate issue; offer it to the owner, do not fold it in.

## Checkpoint
**Status**: complete
**When**: 2026-12-18 00:34 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions are directions for the plan and none changes the issue's scope)
**After**: issue-actions
**Decision**: proceed

The issue review (8a360d863) finds the issue ready to plan as one pull request, inside the owner's decisions of issues 465 and 696, with no question for him. Its actions go to the plan as they stand: write the rule once; name one command in the handoff; on a selection of every suite keep today's behaviour (the changed files' own suites by file name, the rest left to CI on main and the nightly check) and do not tell an agent to run every suite; recount the selections and time the three changes the issue names; two tests; the host-reads-CI gap stays out. The review's recount (10 and 18 suites where the issue says 8 and 15) is for the plan to settle; the host corrects the issue's numbers from the plan's count.

The owner's words that started this drive, 2026-12-18: "yes, open the issue for the suite-selection gap and drive it".

## Plan Authored
**Status**: complete
**When**: 2026-12-18 00:40 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-775/plan.md` at `e48c9aa34`

Adds a `--no-full` option to `run_script_tests.sh` as the agent's one command (mapper's selection; on ALL only the changed files' own suites, never every suite), writes the rule once in the runner's header with the handoff, hook comment, `address-findings` and `run-issue` pointing at it, and adds a drift test plus a suite-file case. Recount: 10 suites for the test file alone, 18 for commit 6e40c17ff's two files (about 115 s), 5 for `pr_status.sh` (28 s), 12 for a skill-text change (70 s); the mapper and runner agree, the issue's 8 and 15 are not reproducible.

## Plan Review
**Status**: complete
**When**: 2026-12-18 00:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #775 — Dispatched agents pick their suites by file name and miss the suites that scan other suites
**Plan**: `.agent/work-plans/issue-775/plan.md` at `e48c9aa34`
**Branch**: `feature/issue-775`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, 8 files plus the two found below. |
| Issue alignment | Needs work | Serves: "A safeguard has to earn its cost, and reviews that catch the real problems"; `docs/design.md#rules` (the hook rows), checked. The ALL fallback repeats the issue's own fault (finding 1). |
| File targeting | Needs work | `run-issue-light/SKILL.md` line 80 and the `dispatch_phase.sh` header comment (lines 89-96) are missed (findings 3, 4). |
| Consequences | Needs work | See findings 3 and 4. |
| Principle alignment | Needs work | "Test what breaks": test (ii) hard-codes its suites and drops one the issue names (finding 5). |
| ADR compliance | Good | ADR-0005, 0013, 0017 addressed; no design sentence names the recipe (grep confirms; `docs/design.md` line 1078 stays true). |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment, must-fix]** The `--no-full` fallback brings back the fault this issue is about. The mapper stops at the first ALL reason: `suites_for_files.sh -- .agent/scripts/_settings.sh .agent/scripts/tests/test_skill_paths.sh` prints only `ALL` (checked), so the subset the suite file alone selects (10 suites, `test_records_sandbox.sh`, `test_records_write_gate.sh`, `test_script_tests_hook_scope.sh` among them) is lost, and the own-suite rule runs only `test_skill_paths.sh`. This PR is that case itself: it changes the runner (an ALL trigger) together with four suite files, so its own scoped run would skip `test_records_sandbox.sh`, the suite that kept `main` red after PR 768. Resolution: on ALL, run the mapper again on the files that do not trigger ALL by themselves and take the union with the own suites of the trigger files only. That keeps the hand rule for the triggers alone and uses the tested selection for every other file.
2. **[Principle alignment, must-fix]** A misplaced option runs every suite. `--files` takes every argument after it as a file, and `suites_for_files.sh -- --no-full` answers `ALL: '--no-full' maps to no suite` (checked), so `run_script_tests.sh -j 4 --files a.sh --no-full` runs all 83 suites, against the owner's rule (issues 465, 696). Resolution: the runner refuses a `--files` argument that starts with `--` (exit 1, with the usage), and a case in `test_run_script_tests.sh` tests it.
3. **[File targeting, must-fix]** `.claude/skills/run-issue-light/SKILL.md` line 80 names `bash .agent/scripts/tests/run_script_tests.sh --files <changed files>`, with no job count and no `--no-full`: a helper change there runs every suite today. The plan's grep missed it, and so did its "written once" list. Resolution: point it at the same command (`-j 4 --no-full --files`), pin it in `test_skill_paths.sh`, and include it in the drift test.
4. **[Consequences]** The `dispatch_phase.sh` header comment (lines 89-96) restates the rule ("only the suites that test what the pass changed ... indirect suites and other changed files are left to CI"). Once the mapper follows references, "indirect suites are left to CI" is no longer true. The same goes for `INDIRECT_RULE` in the skills (`test_skill_paths.sh` line 1511). Update both, or point them at the runner header.
5. **[Test what breaks]** Test (ii) lists `test_records_sandbox.sh`, `test_records_write_gate.sh` and the suite itself, and leaves out `test_script_tests_hook_scope.sh`, which the issue names (it is selected today, checked). A hard-coded list also misses the next scanning suite. Derive the expected set from `--dump`'s `scans` rows that cover `.agent/scripts/tests/`, the way the existing document check at line 852 does.
6. **[Test what breaks, suggestion]** Drift test (i) checks the handoff string and the hook comment. The hook's real selection is its `entry:` line (`bash .agent/scripts/tests/run_script_tests.sh --files`). Assert that the handoff's command is that entry plus `-j 4 --no-full`, read from `.pre-commit-config.yaml`, so the test fails if the hook switches runner or arguments. Read the handoff through `run_handoff` (as `test_dispatch_phase.sh` does), not through grep of the source.
7. **[Suggestion]** Say what `--no-full` does when the fallback finds no own suite (for example a helper that no suite names): run the required suite only and print that, not exit 0 in silence. Also, the fallback for the runner itself is the 22 suites that name `run_script_tests.sh` (checked), so this PR's own scoped run will be among the longer ones. Time it and put the figure in the PR.
8. **[Suggestion]** Commit order works with the hooks: every commit carries `SKIP`, and the `.pre-commit-config.yaml` edit comes last. Run the scoped suites once more after commit 4 with `.pre-commit-config.yaml` in the list (it is an ALL trigger, so `--no-full` takes the fallback), not only before it.

Spot-check: 83 suites; `test_skill_paths.sh` alone selects 10; it and the `design-discussion` skill select 18; `pr_status.sh` selects 5. All match the plan.

The new option is the right form. Asking the mapper first takes two commands and leaves the recipe in the handoff. Leaving ALL to the old recipe in prose keeps two rules. An option in the code that already owns selection is the one place the rule can be written once and tested. Findings 1 and 2 are about its correctness, not its existence.

### Summary

The approach is sound and stays within the owner's decisions. Two holes need fixing first: the ALL fallback drops the scanning suites for a change that mixes a trigger file and a suite file (this PR is such a change), and a misplaced `--no-full` runs every suite. The run-issue-light command and the dispatcher's header comment also need adding to the list.

### Recommended Actions

- [ ] On ALL with `--no-full`, run the mapper on the files that do not trigger ALL themselves, then add the own suites of the trigger files (finding 1).
- [ ] The runner refuses a `--` argument after `--files`, with a test (finding 2).
- [ ] Add `run-issue-light/SKILL.md` line 80 to the files that name the command, with its pin and the drift test (finding 3).
- [ ] Update the `dispatch_phase.sh` header comment and `INDIRECT_RULE` (finding 4).
- [ ] Test (ii) derives the expected scanning suites from `--dump` and includes `test_script_tests_hook_scope.sh` (finding 5).
- [ ] Drift test reads the hook's `entry:` line and the handoff through `run_handoff` (finding 6).

## Checkpoint
**Status**: complete
**When**: 2026-12-18 00:43 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review, d95c80d7a, says needs-work with three must-fix findings; each fix stays inside the owner's decisions of issues 465 and 696)
**After**: plan
**Decision**: revise

The plan is revised to take the review's findings as the reviewer states them, with no other design from the host: (1) on an "every suite" answer the run asks the mapper again for the files that do not trigger it by themselves and adds the own suites of only the files that do, so a helper changed together with a suite file still selects the suites that scan the tests folder; (2) the runner refuses an argument that starts with `--` after `--files`, with a test, so a misplaced option cannot start a run of every suite; (3) `.claude/skills/run-issue-light/SKILL.md` names the same command and joins the pins and the drift test; (4) the `dispatch_phase.sh` header comment and the pin on the "left to CI" sentence are updated; (5) the suite-file test derives its expected suites from the mapper's output. The four suggestions are taken up or answered in the plan.

## Plan Authored
**Status**: complete
**When**: 2026-12-18 00:58 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-775/plan.md` at `dccad55ef`

Revision after the plan review (d95c80d7a). Each finding was checked against the code and taken as stated. (1) On an every-suite answer `--no-full` makes one mapper call per file; files that answer ALL alone get their own suites, the others go to one more mapper call; over 200 files or an environment failure, all files get the own-suite rule; the run prints the trigger files. (2) The runner refuses `--` arguments after `--files`, with a test; the hook never passes one. (3) `run-issue-light/SKILL.md` line 81 joins the command, pins and drift test; the grep list with what happens to each place is in step 3. (4) `dispatch_phase.sh` header and `INDIRECT_RULE` updated. (5) The scanning-suite test reads `--dump`; the drift test reads the hook `entry:` and the handoff via `run_handoff`. Suggestions: no own suite prints a notice and runs the required suite; the PR carries this pull request's own scoped-run time; a final scoped run includes `.pre-commit-config.yaml`. No finding was wrong.

## Plan Review
**Status**: complete
**When**: 2026-12-18 00:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #775 — Dispatched agents pick their suites by file name and miss the suites that scan other suites
**Plan**: `.agent/work-plans/issue-775/plan.md` at `dccad55ef`
**Branch**: `feature/issue-775`

Second review, of the plan as revised after the first review (d95c80d7a).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, 10 files. |
| Issue alignment | Needs work | Serves: "A safeguard has to earn its cost, and reviews that catch the real problems"; `docs/design.md#rules` (the hook rows), checked. The own-suite rule still drops the scanning suites on two routes (finding 1). |
| File targeting | Good | Every place that names the command or the recipe is listed (grep over `.agent/`, `.claude/`, `docs/`, `.pre-commit-config.yaml`); `run-issue-light` line 81 now included. `docs/design.md` 1404 names the runner only and can stay. |
| Consequences | Good | Header comment, `INDIRECT_RULE`, pins and the config comment are all covered. |
| Principle alignment | Needs work | "Enforce what matters, as simply as possible": the refusal misses `-j 4` (finding 2); a simpler exact form exists (finding 3). |
| ADR compliance | Good | ADR-0005, 0013, 0017 addressed. |
| ROS conventions | N/A | Workspace plan. |

### First review's findings

1. ALL fallback drops the subset: resolved for the case named (helper plus suite file: the per-file split keeps the suite file on the mapper). Not resolved on the routes where every file gets the own-suite rule (finding 1 below).
2. Misplaced option runs every suite: resolved for `--` options only; `-j 4` after `--files` still runs 76 suites (finding 2).
3. `run-issue-light`: resolved (step 3, pin, drift test).
4. Header comment and `INDIRECT_RULE`: resolved.
5. Test (ii) hard-codes suites: resolved (now (vi), derived from `--dump`).
6. Drift test reads `entry:` and the handoff through `run_handoff`: resolved.
7. No own suite: resolved (required suite only, printed); PR timing: resolved (step 6).
8. Second scoped run after commit 4: resolved.

### Findings

1. **[Issue alignment, must-fix]** The own-suite rule leaves out `# scans:` suites, so two routes still skip `test_records_sandbox.sh`-type suites. (a) A new script: `suites_for_files.sh -- .agent/scripts/brand_new_tool.sh` answers `ALL: ... maps to no suite` (checked), because a scan does not count as a mapping. Under `--no-full` it is a trigger; its own-suite rule finds no `test_<name>.sh` and no suite naming it, so the run is the required suite plus "no own suite", and `test_records_sandbox.sh`, `test_records_write_gate.sh` (scan `.agent/scripts`) and `test_skill_paths.sh` (scans `.agent`) do not run. Those are the suites that check every script. (b) An in-scope deletion or rename (9 in-scope deletions on `main`'s recent history): `--deleted .agent/scripts/old_name.sh -- .agent/scripts/tests/test_skill_paths.sh` is ALL (checked), every per-file answer is ALL, every file gets the own-suite rule, and the suite file keeps only the 4 suites `grep -lwF` finds, losing `test_records_write_gate.sh` (selected by scan only). The deleted path itself is not in the agent's file list unless the agent puts it there, so the suites that still name it are not looked for either. Resolution: the own-suite rule adds every suite whose `# scans:` prefix covers the file (the `--dump` `scans` rows); an in-scope deleted path the runner lists is itself a trigger (suites naming it), and the other files go to the mapper without that `--deleted`. A `test_run_script_tests.sh` case for each route (new unmapped script; suite file with an in-scope deletion) asserts the scanning suite runs.
2. **[Principle alignment, must-fix]** Refuse every argument starting with `-` after `--files`, not only `--`. `run_script_tests.sh -j 4 --no-full --files a.sh -j 4` passes `-j` and `4` as files; `suites_for_files.sh -- -j 4` selects 76 of 83 suites (checked: the passed name `4` joins the vocabulary and matches every token `4`), so the run is nearly a full one and is not an ALL, so `--no-full` does not stop it. No caller or test passes a `-` argument after `--files` (grep of every `run_script_tests.sh` call; the hook's `entry:` ends in `--files` and pre-commit appends tracked names). The refusal test covers `-j` as well as `--no-full`.
3. **[Simplicity, suggestion; owner or host may choose]** A simpler exact form exists: give the mapper the `--no-full` behaviour instead of the runner. In the mapper's loop, a per-file ALL reason (fixed trigger, helper, non-suite under tests, unmapped file) records the file as a trigger and falls through to the hits and scans the mapper already computes; the global reasons (no files, parse wrong, error) stay ALL; an in-scope deleted path is mapped like a passed file. That is one mapper call over one vocabulary (the per-file calls see a different vocabulary per call, a theoretical difference only for untracked files), no `$FILES_MAX` loop of N calls, and no hand recipe in the runner at all: the trigger's suites come from the tested closure (`_settings.sh`: 17 suites by closure against 8 by grep; `run_script_tests.sh`: 15 against 22, the grep counting comment mentions). It removes finding 1's gap by construction. If the planner keeps the runner-side form, finding 1 must still be fixed.
4. **[Test what breaks, suggestion]** Drift test (v)'s "no place outside the runner spells `test_<name>_*.sh`" needs its scope stated: exclude `.agent/work-plans/` (this plan spells it) and the drift test's own text, or it fails on day one.
5. **[Suggestion]** Under `--no-full`, a passed path that neither exists nor is in the runner's deletion list is a typo; refusing it (exit 1, names it) keeps a typo from widening the run the way `4` does in finding 2. Optional; nothing in the hook produces one.

### Summary

The revision fixes six of the first review's eight findings fully and the other two in part. Two must-fix remain: the own-suite rule drops the scanning suites for a new script and for any change with an in-scope deletion, which is the issue's own fault, and a trailing `-j 4` still runs 76 suites. A mapper-side form would be smaller and exact; the planner should weigh it before revising.

### Recommended Actions

- [ ] Own-suite rule adds the `# scans:` suites covering each trigger; in-scope deleted paths become triggers and the rest are mapped without them; one test per route (finding 1).
- [ ] Refuse any `-`-prefixed argument after `--files`, tested with `-j` and `--no-full` (finding 2).
- [ ] Decide between the runner-side split and a mapper-side `--no-full` (finding 3).
- [ ] State the drift test's exclusions (finding 4).

## Checkpoint
**Status**: complete
**When**: 2026-12-18 00:48 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the second plan review, 4e36f5c98, says needs-work with two must-fix findings and names a simpler exact form; all of it stays inside the owner's decisions of issues 465 and 696)
**After**: plan
**Decision**: revise

This is the second host `revise` at the plan checkpoint in a row; the next answer at this checkpoint is the owner's.

The plan is revised to the form the reviewer recommends (its suggestion 3), which closes its must-fix 1 by design: the `--no-full` behaviour moves into the mapper, `suites_for_files.sh`. Where one file alone would make the answer every suite, the mapper records that file as a trigger and goes on to the matches and scans it already computes for it; an in-scope deleted path is mapped like a passed file; the reasons that belong to the whole run stay as they are. The runner keeps no file-name rule of its own. Must-fix 2 is taken as stated: the runner refuses any argument that starts with `-` after `--files`, tested with `-j` and with `--no-full`. Suggestions 4 (the drift test says what it leaves out) and 5 (a passed path that neither exists nor is a listed deletion) are taken up or answered in the plan. Host decision, listed for the owner's veto: the mapper-side form over the runner-side one, because it is one call with one rule and the reviewer found it exact where the runner-side form was not.

## Plan Authored
**Status**: complete
**When**: 2026-12-18 01:20 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-775/plan.md` at `666e52093`

Third authoring, after the second plan review (4e36f5c98) and the host's checkpoint. The `--no-full` behaviour moves into the mapper: a per-file ALL reason (fixed trigger, helper, non-suite under tests, unmapped file) becomes a trigger and the file still gets its hits and scans; an in-scope deleted path is mapped like a passed file; whole-run reasons stay ALL. The runner keeps no file-name rule. Whole-run ALL under `--no-full`: the runner runs nothing, prints one `NOT RUN ... CI on main and the nightly check cover them` line and exits 3. Refusals: any `-` argument after `--files`, a missing path under `--no-full`. Drift test states its exclusions. Recount: `_settings.sh` 17 by closure (20 with scans and required), `run_script_tests.sh` 15 (17); this PR's own run about 34 of 83 suites, 3 to 4 minutes.

## Plan Review
**Status**: complete
**When**: 2026-12-18 00:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #775 — Dispatched agents pick their suites by file name and miss the suites that scan other suites
**Plan**: `.agent/work-plans/issue-775/plan.md` at `666e52093`
**Branch**: `feature/issue-775`

Third review, of the plan revised to the mapper-side form (666e52093). Ready to implement, with three conditions an implementer can take as written; none changes the design.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, 11 files; the tests are one per code path. Nothing is more machinery than the issue needs. |
| Issue alignment | Good | Serves: "A safeguard has to earn its cost, and reviews that catch the real problems"; `docs/design.md#rules` (the hook rows), checked. Every route that failed before now selects the scanning suites (checked below). |
| File targeting | Good | Grep of every `run_script_tests` caller: only the hook (`entry:` ends in `--files`) and `run-issue-light` line 81 pass `--files`; both are in the plan. `.agent/background_checks/test_suite` runs without `--files` and reads only the summary line. |
| Consequences | Good | Header comment, `INDIRECT_RULE`, pins, the config comment last. The runner header's exit-code list gains 3 (implicit in step 4; condition 3). |
| Principle alignment | Good | One rule, in the code that owns selection; the hook path is unchanged byte for byte. |
| ADR compliance | Good | ADR-0005, 0013, 0017 addressed. |
| ROS conventions | N/A | Workspace plan. |

### Second review's findings

1. Own-suite rule drops the scanning suites: resolved by design. Checked against `suites_for_files.sh` main loop (lines 700-731): the scans loop already runs for every file that is not excluded, so turning the four per-file `run_all` calls into notes leaves hits and scans computed. Simulated from `--dump` (83 suites): a new unmapped script selects 4 (required, `test_records_sandbox.sh`, `test_records_write_gate.sh`, `test_skill_paths.sh`); `_settings.sh` plus `test_skill_paths.sh` selects 25, the three scanning suites and `test_script_tests_hook_scope.sh` among them; an in-scope deletion plus `test_skill_paths.sh` selects 10, `test_records_write_gate.sh` and `test_script_tests_hook_scope.sh` among them (the deleted path is in the vocabulary through `gone`, so suites still naming it are found). This PR's 11 files select 34, as the plan says.
2. `-j 4` after `--files`: resolved (step 3, test vii).
3. Mapper-side form: adopted.
4. Drift test exclusions: resolved (`.agent/work-plans/` and its own text).
5. Missing-path refusal: adopted, with condition 1.

### Findings

1. **[Condition]** The missing-path refusal earns its keep (a typo silently narrows the run, and a bare token like `4` widens it to 76 suites), but as written it refuses a file removed with plain `rm` and not yet staged: the runner's deletion list holds only staged and branch deletions, and the plan does not fix whether the agent runs the suites before or after committing. The mapper handles that path correctly today (it is still in `git ls-files`). Accept a path that exists, is in the deletion list, or is still tracked (`git ls-files --error-unmatch -- <path>`); refuse only the rest. One case in test (vii) for an unstaged `rm`.
2. **[Condition]** Under `--no-full`, an absolute or `..` path (the mapper's "not a path inside the repository" ALL) is an argument error, not a whole-run reason: refuse it in the runner with exit 1 beside the missing-path check, so an agent that passes `$PWD/...` fixes its command instead of quoting "NOT RUN, covered by CI". Test (vi)'s second exit-3 case then uses another whole-run reason (a mapper that fails, through the fake tests folder, or no default branch).
3. **[Condition]** The runner header's "Exit codes" list gains `3` (`--no-full` only, every suite selected, none run), and step 4's handoff sentence says exit 3 is not a failure to fix and not a reason to rerun without `--no-full`.
4. **[Suggestion]** The PR description says what `--no-full` still leaves to CI: a helper's suites are its closure within the mapper's distance 2, so a suite that reaches the helper only further away is not run; that is why the hook keeps ALL for helpers. A file that maps to nothing and lies under no scan prefix (for example `.github/` text) runs the required suite only.

Exit 3 checked against the callers: nothing passes `--no-full` today, the hook does not, and the background check and CI run without `--files`; no caller reads a code above 2. Exit 3 with one NOT RUN line is the smallest behaviour that neither runs every suite nor passes as tested.

### Summary

The mapper-side form is exact on every route that failed before, and the hook's path is unchanged. The plan is ready to implement under conditions 1-3, none of which changes the design.

### Recommended Actions

- [ ] Missing-path refusal accepts tracked paths; test an unstaged `rm` (condition 1).
- [ ] Out-of-repository path under `--no-full` exits 1; exit-3 test uses another whole-run reason (condition 2).
- [ ] Exit 3 in the runner header and the handoff's "do not rerun" sentence (condition 3).
- [ ] PR description names what `--no-full` leaves to CI (suggestion 4).

## Checkpoint
**Status**: complete
**When**: 2026-12-18 09:07 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

The owner's answer in the dialog, 2026-12-18: "Implement (Recommended)". The option read: "Go ahead with the plan and the reviewer's three conditions. The measured costs go in the pull request, where you can still say no." The plan is the one at 666e52093, reviewed ready to implement at b3d1a149d. The implementation takes the review's three conditions as written: the missing-path refusal accepts a path git still tracks, with a test for a file removed and not yet staged; under `--no-full` an absolute or `..` path is refused with exit 1, and the exit-3 test uses another whole-run reason; exit 3 joins the runner header's exit-code list and the handoff says it is neither a failure to fix nor a reason to rerun without the option.

## Implementation
**Status**: complete
**When**: 2026-12-18 09:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-775 at `a00a84ca1`

The plan at 666e52093, with the third plan review's three conditions, in five commits in the plan's order:

- `0011047d3` `suites_for_files.sh --no-full`: a full-run trigger, helper, non-suite under tests/, unmapped file or in-scope deleted path is noted and still gets its closure suites and scanning suites; no files, a path outside the repository, no regex parse and an error stay ALL. Without the option the answer is unchanged. Tests in `test_script_tests_hook_scope.sh`: (i) helper plus suite file, (ii) unmapped new script selects exactly its `# scans:` suites, (iii) suite file plus in-scope `--deleted`, each expected set derived from `--dump`; (iv) without `--no-full` each of the three still answers ALL; and the two whole-run reasons stay ALL under `--no-full`.
- `3d0e17773` `run_script_tests.sh --no-full`: forwarded to the mapper; a whole-run answer runs nothing, prints `run_script_tests: --no-full: selection is every suite (<reason>); NOT RUN: all <n> suites; CI on main and the nightly check cover them` and exits 3. Refusals (exit 1): any `-` argument after `--files`; `--no-full` without `--files`; under `--no-full` an absolute path or one with a `..` component (condition 2), and a path that does not exist, is not in the deletion list and is not tracked (`git ls-files --error-unmatch`, condition 1). The header holds the agent's one command, what exit 3 means, what `--no-full` still leaves to CI, and exit 3 in the exit-code list (condition 3). Tests (w1)-(w5) in `test_run_script_tests.sh`: helper scoped run; (w2) without `--no-full` a helper still gives `full run, all <n> suites`; exit 3 for over 200 files, no files and no default branch (condition 2's other whole-run reason); the six refusals; an unstaged `rm` of a tracked file is taken (condition 1).
- `d77b3b312` handoff sentence in `dispatch_phase.sh` (the one command; exit 3 is not a failure to fix and not a reason to rerun without `--no-full`, condition 3) and its header comment; `address-findings` step 4, `run-issue` step 4, `run-issue-light` step 2 give the same command and point at the runner's header. Pins moved in `test_dispatch_phase.sh` and `test_skill_paths.sh` (`SUITE_RULE`/`INDIRECT_RULE` replaced by the command, the pointer and a check that the old recipe is gone from the three skills).
- `51fd045de` drift check: the hook's entry has no `--no-full`, the printed handoff's command is the entry plus `-j 4 --no-full` before `--files`, the three skills give the same command, and no tracked file outside `.agent/work-plans/` spells the old recipe.
- `a00a84ca1` `.pre-commit-config.yaml` comment points at the runner's command (last).

Decided differently from the plan: the drift check lives in `test_dispatch_phase.sh`, not `test_script_tests_hook_scope.sh`. Printing the handoff needs a records sandbox (`rs_make`), which only `test_dispatch_phase.sh` already builds; the hook-scope suite promises it writes nothing. The suite declares the three skills it reads (`# covers:`), and its `ROOT_READERS` entry gains `.pre-commit-config.yaml .claude/skills/`. `run-issue` and `address-findings` are `session_scope: both`, so `test_skill_paths.sh` refuses a bare `.agent/scripts/` there: they give the command as `bash <worktree>/.agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the files you changed>`; the drift check accepts that form.

What `--no-full` still leaves to CI (for the PR description, review suggestion 4): a helper's suites are its closure within the mapper's distance 2, so a suite that reaches it only from farther away is not run (why the hook keeps ALL for helpers); a file no suite maps and no `# scans:` prefix covers (for example `.github/` text) runs only the suites that join every scoped run.

Suites run:
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the 10 files the branch changed outside .agent/work-plans/>`, after commit 4: `scoped run, 33 of 83 suites for 10 changed file(s)`, `all 33 suites passed in 248s (scoped run, 33 of 83)`.
- The same with the 11 files (`.pre-commit-config.yaml` added), after commit 5: `scoped run, 34 of 83 suites for 11 changed file(s)`, `all 34 suites passed in 248s (scoped run, 34 of 83)`.
- Along the way, each on its own: `test_script_tests_hook_scope: 619 passed, 0 failed`, `test_run_script_tests: 228 passed, 0 failed`, `test_dispatch_phase: 301 passed, 0 failed`, `test_skill_paths: 421 passed, 0 failed`.

Tests seen to fail with the behaviour broken, each put back: mapper skipping a trigger's hits and scans under `--no-full` (fails (i) and (iii)); mapper answering ALL for an unmapped file under `--no-full` (fails (ii)); runner without the tracked-file acceptance (fails (w5)); runner exiting 0 instead of 3 (fails all three (w3)); runner without the absolute/`..` refusal (fails both (w4) path cases); handoff and `run-issue-light` without `--no-full` (fail the `test_dispatch_phase.sh` hook-rule pin and the `test_skill_paths.sh` pin); hook entry given `--no-full` and the old recipe written into `docs/design.md` (fail the drift check, 7 cases).

Not done: nothing pushed and no pull request (host's). The issue's counts (8 and 15, the plan says 10 and 18) are not corrected here; that is the host's.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-18 09:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-775 at `9bec76625`
**Base**: origin/main
**Depth**: Deep (reason: 13 files, +897 -104, enforcement files: .pre-commit-config.yaml, the test runner and mapper, three skills)
**Must-fix**: 3 | **Suggestions**: 5
**Round**: 1 | **Ship**: continue — round 1: 3 must-fix; first round always re-reviews after fixes

Verified: the mapper without `--no-full` answers as origin/main's on 9 inputs (a helper, a suite file, a skill, a deleted path, an unmapped script, README.md, docs/design.md, a `./` path, dispatch_phase.sh); the runner's refusals and exit 3 with no files run as described; shellcheck --severity=warning clean on the 7 changed shell files; `run_script_tests.sh -j 4 --no-full --files <the 11 branch files>`: scoped run, 34 of 83 suites, `all 34 suites passed in 248s`. Cross-model: Codex completed (EXIT=0), Gemini completed (EXIT=0). Claude adversarial subagent completed.

### Findings
- [x] (must-fix) `--no-full` still runs every suite when the mapper names all of them: the exit-3 guard checks only `selection == full`; `--files .agent/scripts/tests/test_*.sh` makes the mapper list 83 of 83 and the runner does a "scoped" run of all 83. Compare the scoped set with the full set and exit 3; add a test (Codex) — `.agent/scripts/tests/run_script_tests.sh:551`
- [x] (must-fix) The `--no-full` path check lets through arguments that narrow the run and still exit 0: an empty argument and a folder (`-e` is true; `.agent/scripts` selects only the 4 scanning/required suites) and a git pathspec glob (`ls-files --error-unmatch` matches `dispatch_phas?.sh`, the mapper then selects no test_dispatch_phase.sh). Refuse empty and directory arguments, use literal pathspecs; add tests (Codex, Gemini, Claude adversarial) — `.agent/scripts/tests/run_script_tests.sh:404-410`
- [x] (must-fix) The drift check's `git grep` reads every tracked file outside work-plans, but the suite declares (and the mapper selects it for) only `.agent/project_types .agent/scripts .pre-commit-config.yaml .claude/skills/` and three skills: writing the old recipe into docs/ or .agent/knowledge/ is not caught by a scoped or `--no-full` run, the same failure class as this issue. Scope the grep to the declared paths (or declare what it reads); also `2>/dev/null` plus `-z` output treats a git error as a pass, so require exit 1 for "no match" (Gemini, Codex, lead) — `.agent/scripts/tests/test_dispatch_phase.sh:1220-1224`
- [x] (suggestion) When the deletion check failed or there is no default branch, a branch-deleted path is refused as "a typo?" with exit 1 instead of reaching the exit-3 NOT RUN line (Gemini) — `.agent/scripts/tests/run_script_tests.sh:397-414`
- [x] (suggestion) A `./` prefix is accepted for an existing file but refused for a branch-deleted one (`deleted_paths` are compared unnormalised); normalise or refuse `./` consistently (Gemini) — `.agent/scripts/tests/run_script_tests.sh:405-408`
- [x] (suggestion) No test sends a staged or committed `git rm` path through the `deleted_paths` acceptance; (w5) covers only an unstaged `rm` (Gemini) — `.agent/scripts/tests/test_run_script_tests.sh:1231-1244`
- [x] (suggestion) The refusal of a `-` argument after `--files` applies without `--no-full` too, so the hook no longer maps a path starting with `-` (none is tracked today); limit it to `--no-full` or state the hook change in the header and PR, since the owner's bound is that the hook is unchanged (Claude adversarial) — `.agent/scripts/tests/run_script_tests.sh:300-307`
- [x] (suggestion) `.agent/knowledge/host_standing_rules.md:32` still says passes "run only the suites that test what they changed, and name them in their entry"; the entry now names the one command with count, time and result line (the plan left it as still true; worth one clause pointing at the command) (lead) — `.agent/knowledge/host_standing_rules.md:32`

## Implementation
**Status**: complete
**When**: 2026-12-18 10:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-775 at `61ff752b6`
**Addressed**: Local Review (Pre-Push) at `9bec76625` (2026-12-18 09:44 -05:00)
**Commits**: 3ceececc4, d5963aa0d, f96cde1fc, 2bf4f0a2a, 7b10c96d9, 61ff752b6

### Actions
- [x] (must-fix) `--no-full` with a selection that names every suite now takes the exit-3 NOT RUN route (reason "suites_for_files.sh named every suite"); test (w3) passes every suite file. With the fix taken out the test fails (rc=0, ran=22) — `.agent/scripts/tests/run_script_tests.sh` (3ceececc4)
- [x] (must-fix) The `--no-full` path check refuses an empty argument and a folder (including `x/`), and asks git with a `:(literal)` pathspec, accepted only when `ls-files -z` lists exactly that path, so a glob matches nothing and a folder removed with `rm` is refused too. Tests in (w4) (empty, folder, `bet?.sh`) and (w5) (removed folder); against the previous check all four fail (rc=0, 3 or 4 suites ran) — `.agent/scripts/tests/run_script_tests.sh` (d5963aa0d)
- [x] (must-fix) The drift check now searches only the paths of the suite's own `# scans: .agent/scripts/ .claude/skills/ .pre-commit-config.yaml` line (read at runtime; where the old recipe lived on `main`), so the mapper selects the suite for what it searches (`test_skill_size.sh` and `check_agents_md_budget.sh` now select it; before, 0). Only exit 1 is "no match"; any other exit fails, and git's stderr is kept. Shown by hand: the old form with `git -C /nonexistent` passes, the new form gets rc=128 and fails — `.agent/scripts/tests/test_dispatch_phase.sh` (7b10c96d9)
- [x] (suggestion) Where the deletion check failed or there is no default branch, a path that does not exist is no longer refused as a typo; the run reaches the exit-3 NOT RUN line. Test (w3) with a branch deletion and no `main`; fails against the earlier runner (rc=1) — `.agent/scripts/tests/run_script_tests.sh` (f96cde1fc)
- [x] (suggestion) A path is compared with the deleted paths and asked of git with `./` parts and doubled slashes removed; test (w6) passes a committed deletion as `./<path>` (fails against the earlier runner, rc=1) — `.agent/scripts/tests/run_script_tests.sh` (f96cde1fc)
- [x] (suggestion) Tests (w6) send a staged `git rm` and a committed `git rm` path through the deleted-paths list (scoped run with the suite that names it) — `.agent/scripts/tests/test_run_script_tests.sh` (f96cde1fc)
- [x] (suggestion) The refusal of a `-` argument after `--files` applies only under `--no-full`; the hook's form takes it as a file as on `main`, kept by a (w4) test (`-j 4` after `--files`, full run). One exception kept on purpose: `--no-full` itself after `--files` is refused in either form, since there it would turn an agent's run into the hook's selection (every suite for a helper); the hook cannot pass it, as its `files:` regex matches no path starting with `-` — `.agent/scripts/tests/run_script_tests.sh` (2bf4f0a2a)
- [x] (suggestion) The row was no longer true ("name them in their entry"); smallest edit to the rule column: the one `--no-full` command, named in the entry with its suite count, time and result line. Quoted owner words unchanged — `.agent/knowledge/host_standing_rules.md:32` (61ff752b6)

### Suites run
`bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the 12 files this branch changes outside .agent/work-plans/>`: 34 of 83 suites, 247 s, exit 0, result line `run_script_tests: all 34 suites passed in 246s (scoped run, 34 of 83)`. Also run on their own while fixing: `test_run_script_tests.sh` (238 passed, 0 failed) and `test_dispatch_phase.sh` (301 passed, 0 failed).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-18 10:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-775 at `f417c6b9b`
**Base**: main
**Depth**: Deep (reason: 14 files, +1078 -107, enforcement files: .pre-commit-config.yaml, the test runner and mapper, three skills; round 2 classified on the whole diff)
**Must-fix**: 2 | **Suggestions**: 6
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 3), not rising — fix and ship rather than another full round

Round 1 fixes, each run on this branch: every suite file passed exits 3 with the NOT RUN line (83 of 83); an empty argument, `.agent/scripts`, `.agent/scripts/`, `dispatch_phas?.sh`, `*.sh`, `/etc/passwd`, `../x` and a missing path exit 1; `--no-full` after `--files` exits 1 in both forms; run outside a git repository (deletion check failed) exits 3; `test_run_script_tests.sh` 238 passed, 0 failed, including (w3) no default branch, (w5) `rm`, (w6) staged and committed `git rm` and `./`. All eight hold, except that must-fix 3's fix brought the cost below. Hook unchanged: main's mapper and this branch's, run on this branch's tree, give the same `--dump` and the same output on 13 inputs. `test_skill_paths.sh` maps to 10 suites on main and 6 here because main's `dispatch_phase.sh` text named that suite; four suites reached it at distance 2 through that text (shown with `--dump`). Mapper logic is unchanged. Timing: `run_script_tests.sh -j 4 --no-full --files .agent/scripts/pr_status.sh` gave 6 suites in 63-64 s (twice). `test_dispatch_phase.sh` took 63 s of that; the other five finished within 27 s. A selection one suite short of all (82 suite files) runs 82. Nothing real produces it: the largest selection for one script is 60 (`_project_registry.sh`), so it needs no guard. shellcheck --severity=warning clean on the 7 changed shell files. Cross-model: Codex completed (EXIT=0), Gemini completed (EXIT=0). Claude adversarial subagent completed (no must-fix).

### Findings
- [x] (must-fix) The drift check puts a 63 s suite on every agent pass. Its `# scans: .agent/scripts/ .claude/skills/ .pre-commit-config.yaml` selects `test_dispatch_phase.sh` for every script change, in the hook too. The loop's `.claude/skills/$drift_skill/SKILL.md` token matches every SKILL.md by basename, so every skill change also selects it. A one-script pass went from about 27 s to 64 s. Recommended exact form, checked in a scratch checkout: scans only `.agent/scripts/dispatch_phase.sh .agent/scripts/tests/run_script_tests.sh` and the three skills' SKILL.md and `.pre-commit-config.yaml`, with the loop over the three literal paths. There `pr_status.sh` selects 5 suites, an unrelated skill no longer selects it, the named files still do, and the suite passes 301/0. Update `ROOT_READERS` in `test_script_tests_hook_scope.sh:243` to match. The recipe is only read from those files (Gemini, lead) — `.agent/scripts/tests/test_dispatch_phase.sh:15,1218-1222`
- [x] (must-fix) A path through the tracked `scripts` -> `.agent/scripts` link passes the path check and narrows the run with exit 0. `--no-full --files scripts/_settings.sh` ran 18 suites, while `.agent/scripts/_settings.sh` selects 21: it drops `test_dispatch_phase.sh`, `test_records_sandbox.sh` and `test_records_write_gate.sh`. This is the same class as round 1's must-fix 2. Fix: refuse a path whose folder is reached through a link (resolved parent differs from `$repo_top/<parent>`), and add a (w4) test (Codex) — `.agent/scripts/tests/run_script_tests.sh:423`
- [x] (suggestion) Run from a subfolder, `--no-full` checks and maps each path against the top folder. A name that also exists at the top (`README.md` from `.agent/`) maps the wrong file and exits 0. Refuse when `pwd -P` is not the top folder; this fits with the link fix (Claude adversarial) — `.agent/scripts/tests/run_script_tests.sh:409`
- [x] (suggestion) Two exit-3 routes under `--no-full` have no test: the deletion check failing (shown by hand: run outside git, exit 3) and the mapper answering ALL or failing (for example, an unparsable hook regex in a scratch config). Add (w3) cases (Gemini, lead) — `.agent/scripts/tests/test_run_script_tests.sh:1188`
- [x] (suggestion) The path check could drop or refuse paths it should accept. If the branch replaced a file with a folder of the same name, the deleted file name is refused as a folder (check deletions first) (Codex). An unmerged path removed from the tree gives several `ls-files` entries and is refused (accept when any entry equals the path) (Gemini) — `.agent/scripts/tests/run_script_tests.sh:420,446` (deferred: both refusals are loud (exit 1) and lose nothing: a file replaced by a folder is in the runner's own deletion list (git diff --diff-filter=D lists it, checked in a scratch repository) and goes to the mapper as --deleted whatever the agent passes, so the refusal's advice (pass the files) is right; an unmerged path exists only mid-conflict, where no commit can be made, and is accepted once the conflict is resolved)
- [x] (suggestion) Plan step 3 refuses any `-` argument after `--files`. The code refuses only under `--no-full`, plus a literal `--no-full` in either form. That is round 1's suggestion and sound: the hook's entry passes pre-commit's repo-relative names, no tracked path starts with `-`, and (w4) tests both forms. Say so in the PR description as a deliberate deviation (Codex, Gemini) — `.agent/scripts/tests/run_script_tests.sh:310` (deferred: for the pull request's description, sentence in the Implementation entry below)
- [x] (suggestion) A tests-folder argument still works under `--no-full`, and a copy of the folder with fewer suites would run less with exit 0. Refuse it unless it resolves to the runner's own folder (Claude adversarial) — `.agent/scripts/tests/run_script_tests.sh:290-293` (deferred: nothing passes it: git grep shows no handoff, skill, hook or background check giving run_script_tests.sh a tests folder; only test_run_script_tests.sh does, to point the runner at scratch copies, so no guard is added)
- [x] (suggestion) Small text fixes: the header says `(w1)-(w5)` but (w6) exists (`test_run_script_tests.sh:11`). For a deleted suite file under `--no-full`, the note says "not a test_*.sh suite" when it should say deleted (`suites_for_files.sh:725`) (Gemini) — `.agent/scripts/tests/test_run_script_tests.sh:11`

## Implementation
**Status**: complete
**When**: 2026-12-18 10:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-775 at `7ab93d7fe`
**Addressed**: Local Review (Pre-Push) at `f417c6b9b` (2026-12-18 10:24 -05:00)
**Commits**: d8ef66947, 45f4bf2f4, 448924649, 8a0794ffd, 865ed1a79, 7ab93d7fe

### Actions
- [x] (must-fix) The drift check's `# scans:` line now names the six files the recipe was written in (`dispatch_phase.sh`, `run_script_tests.sh`, the three SKILL.md files, `.pre-commit-config.yaml`); the skill loop writes the three paths out in full; a new check fails if the line names a folder; `ROOT_READERS` lists the three skill files, which also had to join `LITERAL_FILE_PREFIXES` (as directory prefixes they failed "no tracked files found under", shown by `test_script_tests_hook_scope.sh`: 631 passed, 3 failed before that). Mapper: `pr_status.sh` selects 5 suites; `design-discussion/SKILL.md` no longer selects `test_dispatch_phase.sh`; each of the six named files does — `.agent/scripts/tests/test_dispatch_phase.sh:15,1218-1250`, `.agent/scripts/tests/test_script_tests_hook_scope.sh:243,406`
- [x] (must-fix) Under `--no-full` a path with a link among its folders is refused with exit 1 and the real path when the link resolves inside the repository (`scripts/_settings.sh` -> "pass the real path, '.agent/scripts/_settings.sh'"); (w4) test through the synthetic repo's `linkdir` link — `.agent/scripts/tests/run_script_tests.sh:436-459`
- [x] (suggestion) Under `--no-full` a run whose `pwd -P` is not the top folder's is refused with exit 1; (w4) test runs `--files Makefile` from `.agent/` — `.agent/scripts/tests/run_script_tests.sh:415-419`
- [x] (suggestion) Two (w3) cases: the deletion check failing (suites copied outside any git repository, `GIT_CEILING_DIRECTORIES`) and the mapper answering ALL (the hook's `files:` regex matching no tracked file); both exit 3 with the NOT RUN line — `.agent/scripts/tests/test_run_script_tests.sh:1212-1226`
- [x] (suggestion) File replaced by a folder, unmerged path — `.agent/scripts/tests/run_script_tests.sh:461,481` (deferred: both refusals are loud and lose nothing: the old file is in the runner's own deletion list, `git diff --diff-filter=D` lists it, checked in a scratch repository, and reaches the mapper as `--deleted` whatever the agent passes; an unmerged path exists only mid-conflict, where no commit can be made)
- [x] (suggestion) The `-` deviation — `.agent/scripts/tests/run_script_tests.sh:310` (deferred: for the pull request's description, sentence below)
- [x] (suggestion) Tests-folder argument under `--no-full` — `.agent/scripts/tests/run_script_tests.sh:290-293` (deferred: `git grep` finds no handoff, skill, hook or background check passing a tests folder; only `test_run_script_tests.sh` does, for its scratch copies; no guard added)
- [x] (suggestion) The header says (w1)-(w6); a deleted suite file under `--no-full` is noted as "a .agent/scripts/tests/ suite deleted or renamed away" (the hook's own message for it is unchanged) — `.agent/scripts/tests/test_run_script_tests.sh:11`, `.agent/scripts/tests/suites_for_files.sh:725`
- [x] The runner's usage text names the two new refusals — `.agent/scripts/tests/run_script_tests.sh:98-107`

For the pull request's description: the plan refused every argument starting with `-` after `--files`; the code refuses one only under `--no-full`, plus a literal `--no-full` in either form, because the hook passes pre-commit's repo-relative names, no tracked path starts with `-`, and the hook's behaviour stays unchanged.

### Checks
- Each new test failed with its fix taken out, tried by hand once: the files-only check failed with the old wide `# scans:` line (`test_dispatch_phase: 301 passed, 1 failed`); the link test failed with the link refusal disabled (rc=0, 3 suites run); the subfolder test failed with the top-folder refusal disabled (rc=0, 3 suites run).
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the 12 files this branch changes outside .agent/work-plans/>`: scoped run, 34 of 83 suites, 247 s; `run_script_tests: all 34 suites passed in 246s (scoped run, 34 of 83)`.
- Timings, `-j 4 --no-full --files <path>`, once each: `.agent/scripts/pr_status.sh` 5 suites in 27 s; `.claude/skills/design-discussion/SKILL.md` 12 suites in 67 s; `test_skill_paths.sh` with that skill 14 suites in 70 s; `.agent/scripts/_settings.sh` selects 20 suites (mapper only).
- Every commit used `SKIP=validate-script-tests`; no full pre-commit pass, no full suite run.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-18 10:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-775 at `655c3302b`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings (prev 2)

Scope: the round 2 entry at `6a0bb5e7f` and `git diff 6a0bb5e7f..HEAD -- . ':!.agent/work-plans'` (d8ef66947, 45f4bf2f4, 448924649, 8a0794ffd, 865ed1a79, 7ab93d7fe). Cross-model: skipped (round-3 convergence check, per handoff).

Each check was run on this branch. Must-fix 1 holds. The mapper selects 5 suites for `.agent/scripts/pr_status.sh`. `design-discussion/SKILL.md` gives 12 suites and none is `test_dispatch_phase.sh`. `dispatch_phase.sh` and the three named SKILL.md files select it; `run_script_tests.sh` and `.pre-commit-config.yaml` are full-run triggers, so their answer is ALL, which includes it. Comparing the `--dump` at 6a0bb5e7f with the one at HEAD gives two changes: the 22 per-skill `ref` rows and the two folder `scans` rows are gone, and `test_script_tests_hook_scope.sh` gains `ref` rows for the three skill files. That suite reads them (ROOT_READERS), so the mapping is right; it adds a 32 s suite to a change of those three skills, which already selects the 50 s `test_dispatch_phase.sh`. The `LITERAL_FILE_PREFIXES` entries are right: they are files, and only `test_dispatch_phase.sh`'s ROOT_READERS names them. Must-fix 2 holds. `--no-full --files scripts/_settings.sh` and `scripts/tests/test_pr_status.sh` exit 1 and name the real `.agent/scripts/...` path. The refusal is inside `if (( no_full ))`, and the hook's entry has no `--no-full`, so the hook is unchanged; this was checked by reading the code, not by a run without `--no-full`. Subfolder refusal: runs from `.agent/` and `.agent/scripts/` exit 1. The two new (w3) exit-3 tests pass in the suite. The three answers without a code change are sound. For a file replaced by a folder, the runner always passes `--deleted` from `git diff --diff-filter=D` (`run_script_tests.sh:589`). The unmerged-path refusal is loud and lasts only until the conflict is resolved. `git grep` finds no caller that passes a tests folder outside `test_run_script_tests.sh`. Suites, each run on its own: `test_dispatch_phase: 302 passed, 0 failed` (50 s); `test_run_script_tests: 242 passed, 0 failed` (53 s); `test_script_tests_hook_scope: 631 passed, 0 failed` (32 s). shellcheck --severity=warning is clean on the four changed shell files. No full suite run.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-18 10:45 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the round 3 pre-push review, 905d6c37c, approved with no finding open)
**After**: publish
**Decision**: publish

Three pre-push review rounds: 3 must-fix, then 2, then 0. Codex and Gemini both ran in rounds 1 and 2; round 3 is the narrow check with no outside reviewers. The host ran no full suite pass (owner, 2026-12-04, issue 696). The branch's own scoped run, by the fix pass: 34 of 83 suites passed in 247 s.

## Integrated Review
**Status**: complete
**When**: 2026-12-18 10:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #776 at `bff386a`
**Sources**: 4 (Local Review (Pre-Push) rounds 1-3 @ `9bec76625`, `f417c6b9b`, `655c3302b`; the round 3 reviewer's out-of-scope note; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The fetch at `bff386a` found no review, no conversation comment and no check-run (no warning on the check-run fetch; this root's `ci_wait` is `never`). `review_progress.sh sources` returns no open local finding at the head.

Rounds 1 and 2, checked on this head: every suite named exits 3 ("named every suite", `run_script_tests.sh:631`); under `--no-full` an empty argument, `.agent/scripts`, `dispatch_phas?.sh` (quoted), `.agent/scripts/dispatch_phas?.sh`, `scripts/_settings.sh`, `/etc/passwd`, `../x`, `nosuch.sh` and a run from `.agent/` all exit 1; the drift check's `# scans:` names the six files (`test_dispatch_phase.sh:15`) and only exit 1 counts as no match (`:1248-1253`). The round 2 answers without a code change hold: a file replaced by a folder and an unmerged path are refused loudly (exit 1) and lose nothing; no caller passes a tests folder; the `-` deviation is in the PR description.

### Findings
- [x] (must-fix, round 3 reviewer's note, confirmed by a run) Started from another checkout's top folder, as the skills' `bash <worktree>/.agent/scripts/tests/run_script_tests.sh` form allows (a dispatched shell returns to its start folder on each call), `--no-full` reads the branch's deletion list from that other checkout (`git diff --cached` and `<default>...HEAD` run in the cwd, `run_script_tests.sh:389-400`), while the mapper reads the worktree (`git -C <tests dir>`). A deletion on the branch is then never passed as `--deleted`, and the run narrows with exit 0. Shown: in the worktree `git rm --cached .agent/scripts/ci_wait.sh` (restored afterwards), then from a scratch repository on `main` holding `.agent/scripts/pr_status.sh`, `bash <worktree>/.agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files .agent/scripts/pr_status.sh` gave `all 5 suites passed in 27s (scoped run, 5 of 83)`, rc 0; the worktree's mapper with `--deleted .agent/scripts/ci_wait.sh` selects 18 (test_ci_wait_setting.sh, test_backport.sh, test_merge_pr*.sh among the 13 dropped). The PR description's "Known limit" says only that a new file is refused; that claim is incomplete. Fix: under `--no-full`, refuse (exit 1) when the cwd's top folder is not the runner's own repository's (`git -C "$SCRIPT_DIR" rev-parse --show-toplevel`), with a (w4) test run from another repository; then drop or correct the known-limit paragraph — `.agent/scripts/tests/run_script_tests.sh:417-422`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-18 10:51 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the triage, 62e902d7a, has one valid must-fix open; fixing it is inside the reviewed design)
**After**: findings
**Decision**: address

The open finding: started from another checkout with the worktree's path to the runner, a `--no-full` run reads the branch's deletion list from the folder it was started in, so a deletion on the branch is not passed to the mapper and the run passes with fewer suites (5 where 18 were due, in the triage's trial). The host had written this into the pull request's description as a known limit whose only effect was a refusal; that was wrong. The fix is the triage's as stated: under `--no-full`, exit 1 when the current folder's repository is not the runner's own, with a test, and the description's "Known limit" paragraph corrected by the host after the fix.

## Implementation
**Status**: complete
**When**: 2026-12-18 11:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #776 at `fe87b7968`
**Addressed**: Integrated Review at `bff386a` (2026-12-18 10:51 -05:00)
**Commits**: fe87b7968

### Actions
- [x] --no-full run from another checkout's top folder dropped the branch's deletions and passed with fewer suites: now refused with exit 1 — `.agent/scripts/tests/run_script_tests.sh:423-428`, test `.agent/scripts/tests/test_run_script_tests.sh:1278-1295`

The stated fix compared the current folder with `git -C "$SCRIPT_DIR"`; that breaks the runner's own tests, which run the worktree's runner from a scratch repository with that repository's tests folder: with `$SCRIPT_DIR` in place, `bash .agent/scripts/tests/test_run_script_tests.sh` gave `222 passed, 21 failed`. The check compares with `git -C "$TESTS_DIR" rev-parse --show-toplevel` instead: the repository the mapper reads, and the runner's own unless a tests folder is passed. A tests folder an agent passes cannot bring the gap back: deletions, paths and suites then all come from the one repository. The existing subfolder check is the same comparison, so one check covers both; both (w4) tests stay. Header text updated. The hook's form (no --no-full) is unchanged.

Checks:
- `bash .agent/scripts/tests/test_run_script_tests.sh`: `243 passed, 0 failed`; with the fix taken out (cwd's top again) `242 passed, 1 failed`, the new (w4) case failing with rc=0, 4 suites run.
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files .agent/scripts/tests/run_script_tests.sh .agent/scripts/tests/test_run_script_tests.sh`: `all 20 suites passed in 249s (scoped run, 20 of 83)`.
- Triage trial repeated (scratch `git worktree add --detach` on main, the worktree's runner by full path, `-j 4 --no-full --files .agent/scripts/pr_status.sh`): before, per the triage, rc 0 with 5 of 83 suites; now rc 1, "error: --no-full: run it from the repository's top folder (<worktree>), not <scratch>: the paths and the branch's deletions are read from there". Scratch checkout removed.

Left for the host: the PR description's "Known limit" paragraph.

## Local Review
**Status**: complete
**When**: 2026-12-18 11:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #776 at `003a87235`
**Depth**: Deep (reason: whole-PR diff of 1426 lines over 14 files, enforcement files; fix-round re-review keeps the whole-diff tier, effort on fe87b7968)
**Must-fix**: 0 | **Suggestions**: 2

### Findings
- [ ] (suggestion) Under `--no-full`, refuse a run with `GIT_DIR`, `GIT_WORK_TREE` or `GIT_INDEX_FILE` inherited: the top-folder check and the deletion list are read before the `GIT_*` unset, the mapper after it, so `GIT_DIR`+`GIT_WORK_TREE` naming checkout B, run from B's top, passes the check and reads B's deletions (Claude adversarial, Gemini, Codex; not produced by a hook-free command: `git rebase --exec` exports none of them; `GIT_DIR` alone is refused, trial T11) — `.agent/scripts/tests/run_script_tests.sh:389-424`
- [ ] (suggestion) No test drives the mapper's `--no-full` branches for a full-run trigger or for a deleted `test_*.sh` suite (the selection lines "is a full-run trigger; selects the suites that reach it" and "suite deleted or renamed away") (Gemini) — `.agent/scripts/tests/suites_for_files.sh:720-734`

### Checks run on this head
- The triage's trial refuses: scratch checkout of `origin/main` as the current folder, this worktree's runner by full path, `--no-full --files .agent/scripts/pr_status.sh`: exit 1, "run it from the repository's top folder (<worktree>)". The same from the main checkout (`/home/roland/agent_workspace`, a second top folder of the same repository): exit 1. Worktree as current folder with main's tests folder as argument: exit 1. A subfolder: exit 1. `GIT_DIR` exported alone: exit 1.
- Accepted, and consistent: main's checkout with main's tests folder (one repository throughout); a current folder that is a symlink to the worktree top (`pwd -P`); a tests folder named through the tracked `scripts` link. A tests folder in no repository: exit 3, NOT RUN (the mapper or the deletion check fails), nothing narrowed.
- Mutation: with line 424 put back to `git rev-parse --show-toplevel` in a scratch checkout, the new (w4) case fails (rc=0, 4 suites ran); restored code passes.
- Hook form unchanged: the only code change is inside `if (( no_full ))`; the hook's `entry:` passes no `--no-full`.
- `bash .agent/scripts/tests/test_run_script_tests.sh`: "test_run_script_tests: 243 passed, 0 failed" (57 s).
- `run_script_tests.sh -j 4 --no-full --files .agent/scripts/tests/run_script_tests.sh .agent/scripts/tests/test_run_script_tests.sh`: "all 20 suites passed in 249s (scoped run, 20 of 83)".
- shellcheck --severity=warning on both changed files: clean. The PR shows no CI checks.

### Cross-model
- Gemini: ran, complete. Must-fix 1 merged into suggestion 1 (its claim that the check falls back to "." under `GIT_DIR` is wrong: T11 refused). Its drift-scope finding dropped: the one-line `# scans:` is by design and `git grep` finds the old recipe nowhere (exit 1); the `-` refusal deviation and the unmerged path were settled in earlier rounds and are in the PR description.
- Codex: ran, complete. `GIT_INDEX_FILE` finding merged into suggestion 1. A folder named `test_*.sh` in the tests folder dropped: nothing makes one, and it would break a normal run too. The `-` deviation is settled.
- Claude adversarial (fresh subagent): ran, no must-fix; its one suggestion is suggestion 1.

## Integrated Review
**Status**: complete
**When**: 2026-12-18 11:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #776 at `59825e6`
**Sources**: 2 (Local Review @ `003a872` (covers 59825e6 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The fetch found no pull-request reviews, no conversation comments and no check-runs on the head (no fetch warning; this root's `ci_wait` is `never` and validation does not run on pull requests). The first Integrated Review's must-fix was fixed in fe87b7968; the Local Review at 003a872 approved with two suggestions, ruled on here.

### Findings
- [x] (should-fix, Local Review @ `003a872` (covers 59825e6 via bookkeeping)) No test drives the mapper's two `--no-full` branches this pull request adds: a full-run trigger (`is a full-run trigger; selects the suites that reach it`) and a deleted `test_*.sh` suite (`suite deleted or renamed away`). Cases (i) to (iv) in `test_script_tests_hook_scope.sh` cover a helper, an unmapped script and a deleted in-scope script; `test_run_script_tests.sh` (w1)-(w6) and line 902 test triggers only without `--no-full`. A regression in either branch (the trigger or deleted suite falling through to "maps to no suite") would select only the scanning suites with exit 0, so suites would be skipped silently. Fix: add cases (v) and (vi) after (iii): `map_no_full -- .agent/scripts/tests/run_script_tests.sh` and `map_no_full -- .pre-commit-config.yaml`, each asserting the selection equals `want_no_full` for that path and the stderr note names the trigger; `map_no_full --deleted .agent/scripts/tests/test_<an existing suite>.sh --` asserting the selection equals `want_no_full` of the deleted path and the note "suite deleted or renamed away"; and the matching (iv)-style checks that without `--no-full` the deleted suite still selects ALL — `.agent/scripts/tests/test_script_tests_hook_scope.sh`, `.agent/scripts/tests/suites_for_files.sh`

### False positives
- (Local Review @ `003a872`) Under `--no-full`, an inherited `GIT_DIR`+`GIT_WORK_TREE` (or `GIT_INDEX_FILE`) naming another checkout would make the top-folder check and the deletion list read it (`run_script_tests.sh:389-424`) — nothing in this workspace produces that environment for an agent's run: no workspace script, hook or Makefile exports any of the three (grep over `.agent/scripts`, `.claude/settings*.json`, `.pre-commit-config.yaml`, `Makefile`; the scripts that touch them only unset them); the session shell has none set; `git rebase --exec` exports none (checked on git 2.53); the one place git sets them is a commit hook, and the hook's runner entry never passes `--no-full` and no hook starts an agent; `GIT_DIR` alone is already refused (trial T11). Reaching it takes a person setting both variables by hand to another checkout and running from that checkout's top. No guard is asked for.

## Checkpoint
**Status**: complete
**When**: 2026-12-18 11:13 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the second triage, 1e04602f3, leaves one valid finding open: two routes this pull request adds have no test; closing it adds tests only)
**After**: findings
**Decision**: address

The fix is the triage's as stated: cases (v) and (vi) in `test_script_tests_hook_scope.sh` for the `--no-full` selection of a full-run trigger file and of a deleted suite file, and a check that without `--no-full` the deleted suite still selects every suite. The triage dismissed the inherited `GIT_DIR` case as one nothing in the workspace produces; the host agrees and asks for no guard.

## Implementation
**Status**: complete
**When**: 2026-12-18 11:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #776 at `c706080`
**Addressed**: Integrated Review at `59825e6` (2026-12-18 11:12 -05:00)
**Commits**: c706080

### Actions
- [x] Tests for the two untested `--no-full` routes — `.agent/scripts/tests/test_script_tests_hook_scope.sh`, after case (iii). (v): `map_no_full -- .agent/scripts/tests/run_script_tests.sh` and `-- .pre-commit-config.yaml` select exactly `want_no_full` of the path (20 and 12 suites) and the note says "is a full-run trigger". (vi): `map_no_full --deleted .agent/scripts/tests/test_gone_<pid>.sh -- test_skill_paths.sh` selects exactly `want_no_full` (5 suites) and the note says "is a .agent/scripts/tests/ suite deleted or renamed away"; without `--no-full` the same call still selects ALL. The deleted suite is a name built at runtime, not an existing suite as the finding wrote: the mapper lists suites from disk, so a suite still on disk is in `suite_paths` and never reaches the deleted-suite route (it took the "deleted ... in the hook's scope" note when tried with `test_run_script_tests.sh`). No change to `suites_for_files.sh` or the runner.

### Checks
- Mutation (v): `if f in fixed_triggers:` changed to `if False and f in fixed_triggers:` in `suites_for_files.sh`; both (v) checks failed (633 passed, 2 failed) and no other check in the suite failed. File restored from a copy.
- Mutation (vi): the deleted-suite `if` at line 725 prefixed with `False and`; (vi) failed on the note (634 passed, 1 failed). File restored; `git status --short` showed only the test file before the commit.
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files .agent/scripts/tests/test_script_tests_hook_scope.sh`: 5 of 83 suites, 39 s wall, "all 5 suites passed in 37s (scoped run, 5 of 83)". `test_script_tests_hook_scope.sh` on its own: 635 passed, 0 failed.

## Local Review
**Status**: complete
**When**: 2026-12-18 11:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #776 at `105a091`
**Depth**: Deep (reason: whole-PR diff over enforcement files; fix-round re-review keeps the whole-diff tier, effort on c706080c4)
**Must-fix**: 0 | **Suggestions**: 2

### Findings
- [ ] (suggestion) (vi)'s selection check cannot tell the deleted suite's contribution apart: `test_skill_paths.sh` alone already selects the same 5 suites (the required suite plus the four that scan the tests folder), so dropping the deleted path entirely would be caught only by the note check; a companion file the tests-folder scanners do not reach would make the set show what the deleted suite adds (Claude adversarial) — `.agent/scripts/tests/test_script_tests_hook_scope.sh:1028-1036`
- [ ] (suggestion) Under `--no-full` a deleted suite (and a trigger with no reach) prints a second note, "maps to no suite; selects only the suites that scan it", after "is a ... suite deleted or renamed away; selects the suites that reach it": the route that ran reads like one that fell through. Print the "maps to no suite" note only when `why_all` is unset. Predates c706080c4 (Claude adversarial, confirmed by a direct mapper call) — `.agent/scripts/tests/suites_for_files.sh:745-746`

### Checks run on this head
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: "test_script_tests_hook_scope: 635 passed, 0 failed" (38 s); (v) 20 and 12 suites, (vi) 5 suites and the without-`--no-full` ALL check pass. `git status --short` empty before and after: the suite writes nothing into the tree.
- Expected sets: `want_no_full` builds them from `--dump` rows (always, ref, covers, scans, suites with no row) plus the required suite; independent of the mapper's routing; never empty. The runtime name `test_gone_<pid>.sh` is in the tests folder, matches `test_*.sh`, is in the deleted list and not on disk, so it reaches the deleted-suite branch (line 725); `want_no_full` skips its basename through the `-f` guard, matching the mapper. Pattern checks quote every expansion.
- Mutation spot-check in a scratch `git worktree` of HEAD: the deleted-suite `if` at `suites_for_files.sh:725` prefixed with `False and`; (vi) fails on the note ("is under .agent/scripts/tests/ but is not a test_*.sh suite..."), "634 passed, 1 failed". Scratch worktree removed.
- shellcheck --severity=warning on the test file: clean. No whole-suite run.

### Cross-model
- Gemini: ran, complete. Nothing on c706080c4. Its must-fix (drift check scoped to the six `# scans:` files, not repo-wide) and its suggestions (the `-` refusal only under `--no-full`, multi-stage index entries, the `host_standing_rules.md` row, the `# covers:` comment, multi-line `# scans:`) re-raise points settled in earlier rounds or are on untouched code; dropped.
- Codex: ran, complete. Nothing on c706080c4. Its two must-fix (a directory named `test_*.sh` in the tests folder; inherited `GIT_DIR`+`GIT_WORK_TREE`) were dropped in the previous Local Review and ruled false positive by the Integrated Review at 59825e6; its `-` and drift-scope suggestions are settled deviations. Dropped.
- Claude adversarial (fresh subagent): ran, no must-fix; suggestions 1 and 2.

## Integrated Review
**Status**: complete
**When**: 2026-12-18 11:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #776 at `112ad58`
**Sources**: 1 (Local Review @ `105a091` (covers `112ad58` via bookkeeping); no pull-request reviews or comments; no CI check-runs on the head)
**Cross-source confirmations**: 0
**CI**: none

The second Integrated Review's open finding (two untested `--no-full` routes) is closed by c706080c4: cases (v) and (vi) now test the trigger and deleted-suite routes. Neither finding below can make a run skip suites or pass wrongly today; one weakens a test, one misleads the reader of a run's output.

### Findings
- [x] (suggestion, Local Review @ `105a091`) Case (vi)'s selection check cannot show what the deleted suite adds: `test_skill_paths.sh` alone selects the same 5 suites (checked: `--no-full -- test_skill_paths.sh` and `--no-full --deleted test_gone_x.sh -- test_skill_paths.sh` both print the same 5). A future change that kept the note but stopped adding the deleted suite's scanners would still pass. Test-only: the selection is right today. Fix: pair the deleted suite with a file that the tests-folder scanners do not reach, and assert that the wanted set is strictly larger than the companion's own `want_no_full` set. Checked with `.agent/scripts/worktree_create.sh`: the deleted suite adds `test_script_tests_hook_scope.sh` to it. Pick the companion from `--dump` at runtime, as case (iii) does, not by name — `.agent/scripts/tests/test_script_tests_hook_scope.sh:1028-1036`
- [x] (suggestion, Local Review @ `105a091`) Under `--no-full` a deleted suite prints "is a ... suite deleted or renamed away; selects the suites that reach it" and then "maps to no suite; selects only the suites that scan it", so a route that worked reads like one that fell through. A direct mapper call (`--no-full --deleted .agent/scripts/tests/test_gone_x.sh -- .agent/scripts/tests/test_skill_paths.sh`) shows the selection is right: the required suite plus the four that scan the tests folder. Only the message is wrong. The same double note follows a full-run trigger that no suite reaches. A misleading message in a run's output is a real defect, if a small one. Fix: print the "maps to no suite" note only when `why_all` is unset, and have (v)/(vi) assert that it is absent — `.agent/scripts/tests/suites_for_files.sh:745-746`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-18 11:26 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the third triage, 6c120bc33, leaves two valid suggestions open and no must-fix; both fixes are a few lines inside the reviewed design)
**After**: findings
**Decision**: address

Both are fixed as the triage states them: case (vi) pairs the deleted suite with a file the tests-folder scanners do not reach and asserts the selection is strictly larger than that file's own; the "maps to no suite" note prints only when no other reason was given, and cases (v) and (vi) check it is absent. Neither finding can make a run skip suites today.

This is the third host `address` at the findings checkpoint in a row. The repeat rule names `address` at `rounds` only; in its spirit, the host answers this checkpoint no further: if the next triage leaves anything open, the answer is the owner's, with the merge question.

## Implementation
**Status**: complete
**When**: 2026-12-18 11:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #776 at `3c6c1a6`
**Addressed**: Integrated Review at `112ad58` (2026-12-18 11:26 -05:00)
**Commits**: 58f3334, 3c6c1a6

### Actions
- [x] The "maps to no suite" note prints only when no other reason was given (`why_all` unset); cases (v) and (vi) check it is absent. Direct mapper calls before and after (deleted suite, three full-run triggers, a helper, an unmapped script, a suite file, each with and without `--no-full`: 14 calls) print identical stdout selections. With the note put back, (vi) fails; (v) still passes, because every full-run trigger in today's tree is reached by some suite, so (v) guards the case only if a trigger stops being reached — `.agent/scripts/tests/suites_for_files.sh:745`
- [x] Case (vi) pairs the deleted suite with a mapped `.agent/scripts/*.sh` chosen at runtime from `--dump` that a scanner of the deleted path does not reach (today `agent_status.sh`; the deleted suite adds `test_script_tests_hook_scope.sh`), and checks the selection is strictly larger than that script's own. With the mapper dropping a deleted path's scanners, both (vi) selection checks fail — `.agent/scripts/tests/test_script_tests_hook_scope.sh:1029`

### Tests
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files .agent/scripts/tests/suites_for_files.sh .agent/scripts/tests/test_script_tests_hook_scope.sh`: `run_script_tests: all 14 suites passed in 254s (scoped run, 14 of 83)`

## Local Review
**Status**: complete
**When**: 2026-12-18 11:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #776 at `6d85a2fd1`
**Depth**: Deep (reason: whole-PR diff, 14 files, +1534 -107, the test runner and the hook's suite selection; effort on 58f3334b2 and 3c6c1a6e3 per handoff)
**Must-fix**: 0 | **Suggestions**: 1

### Findings
- [ ] (suggestion) The two new (v) asserts "trigger gets no 'maps to no suite' note" cannot fail: `run_script_tests.sh` and `.pre-commit-config.yaml` are reached by suites, so the pre-change mapper (105a091d9) printed no such note for them either (also true of `Makefile`, `set_git_identity_env.sh`, `suites_for_files.sh`). Inputs that do tell old from new: a new helper `.agent/scripts/_zz_<pid>.sh` or a non-suite file under the tests folder, built at runtime as (vi) does (old mapper: 1 note, new: 0). Add one, or drop the two asserts; (vi)'s assert already guards the change — `.agent/scripts/tests/test_script_tests_hook_scope.sh:1022-1026`

### Checks
- Mapper stdout, 105a091d9 vs HEAD on this tree, with and without `--no-full`, byte-identical for: deleted suite plus suite file, deleted suite plus `worktree_create.sh`, trigger `run_script_tests.sh`, trigger `.pre-commit-config.yaml`, helper `_agy_review.sh`, unmapped script, suite file `test_skill_paths.sh`. The only stderr difference: the "maps to no suite" note for the deleted suite is gone; the unmapped script's note is still printed.
- Readers of the note: `git grep 'maps to no suite'` finds test_run_script_tests.sh:892 (no `--no-full`, run_all text, unchanged), test_script_tests_hook_scope.sh:907 and 1083 (ALL routes) and 981 (unmapped script under `--no-full`, no reason, still printed). The runner, skills and knowledge docs do not parse mapper stderr. Nothing breaks.
- New (vi): the pick walks `git ls-files` order and takes the first match, so it is repeatable (picked `.agent/scripts/agent_status.sh`; the deleted suite adds `test_script_tests_hook_scope.sh`). No match fails loudly with "the tree changed"; an empty scanner list gives a blank line that `grep -q .` ignores, so it fails too; an ALL answer fails the strictly-larger assert. The no-note assert fails against the old mapper (it printed the note), so it guards the change.
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: `test_script_tests_hook_scope: 639 passed, 0 failed` (39 s). shellcheck --severity=warning clean on both changed files. No other suite run; `run_script_tests.sh` not run.
- Claude adversarial subagent: completed; same (v) finding (it rated it must-fix by its reading; lead rates it a suggestion: the asserts are inert, the behaviour is right and guarded by (vi)); no other finding.
- Cross-model: Gemini completed (EXIT=0), Codex completed (EXIT=0), both on the whole PR diff. Every item is on the settled list or predates the two commits: inherited GIT_DIR/GIT_WORK_TREE (Gemini 1, Codex 2), `-` refusal under `--no-full` only (Gemini 2, Codex 4), folder named test_*.sh, here with a dangling suite symlink as a variant nothing produces (Codex 1), file replaced by a folder and unmerged paths (Gemini 3b, Codex 3), drift check reading six files (Gemini 4). Dropped: Bash 4.4 for `mapfile -d ''` (already used on main at run_script_tests.sh:326), (w3) not matching each reason text and `sp`/`sn` not local in `want_no_full` (test-precision nits in code earlier rounds reviewed). Copilot not requested.
- PR has no CI checks reported and no review comments (`fetch_pr_reviews.sh`).

## Integrated Review
**Status**: complete
**When**: 2026-12-18 11:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #776 at `5e1eaad`
**Sources**: 2 (Local Review @ `6d85a2f` (covers 5e1eaad via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review @ `6d85a2f`) The two case (v) checks "trigger gets no 'maps to no suite' note" cannot fail. Both triggers (`.agent/scripts/tests/run_script_tests.sh`, `.pre-commit-config.yaml`) are reached by suites, so the mapper before 58f3334b2 also printed no such note for them (checked: the old and new mapper both print 0 notes for each under `--no-full`). They only read as coverage that is not there; they cannot make a run skip suites or pass wrongly, since the note is stderr text and the selection checks in (v) still assert the exact suite set. What the change guards is covered for one route only: (vi)'s deleted-suite check fails against the old mapper (1 note) and passes on the new (0). The other routes the change affects, a new `_*.sh` helper and a non-suite file under the tests folder, have no check: the old mapper printed the note for each (1), the new prints none (0). Fix: replace the two (v) checks with one built at runtime as (vi) does, for `.agent/scripts/_zz_<pid>.sh` (or a non-suite file under the tests folder), asserting its "shared helper" note and no "maps to no suite" note; or drop them — `.agent/scripts/tests/test_script_tests_hook_scope.sh`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-18 14:39 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner's answer in the dialog, 2026-12-18: "Merge if the read is clean (Recommended)". The option read: "Run the outside read now. If it finds nothing, merge without asking again and park the two no-op checks in the inbox. If it finds anything, I come back to you." The answer is conditional: it covers a merge only when the cold read (run-issue step 9a) finds nothing. The open finding it defers is the one in the Integrated Review at f298f29c6: two checks in case (v) of `test_script_tests_hook_scope.sh` that cannot fail. The host parks it in the inbox on the merge.

## Local Review
**Status**: complete
**When**: 2026-12-18 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #776 at `26744bbd6`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2

Codex (`cross_model_review.sh --pr 776 --agents codex`) ran and completed (EXIT=0). It was given the title, URL and diff with `.agent/work-plans/**` left out; the script also appends the plan's `## Approach` section as Plan Context (its design, issue 320; only `--no-progress` drops it), so the read saw the plan's approach but no review entry or finding. Codex rated two findings must-fix; judged against the code as it stands, neither is reachable through any workflow, so both are recorded below as suggestions or dropped.

- Codex 2 (must-fix, kept as suggestion): under `--no-full` the top-folder check (`git -C "$TESTS_DIR" rev-parse --show-toplevel`, line 424) and the deletion read (lines 390-404) run before the git-environment sanitization (line 496). Confirmed: with `GIT_DIR=<main .git> GIT_WORK_TREE=<main>` inherited, `git -C <worktree>/.agent/scripts/tests rev-parse --show-toplevel` returns the main checkout and `branch --show-current` returns `main`. A pair with `GIT_WORK_TREE` set to the worktree would pass the check and read the deletions from the other repository, while the mapper (env unset) reads the worktree, so a suite naming a deleted path could be missed with exit 0. Not reachable today: no skill or handoff sets these variables and the agent shell has none (`env` checked); the deletion read's ordering is the hook's, unchanged from main. A five-minute guard (refuse `--no-full` when `GIT_DIR`/`GIT_WORK_TREE` are set, or read the top folder with them unset) would make the header's "another checkout's top folder is refused" hold.
- Codex 4 (suggestion, kept): plan step 3 says the runner refuses any `-` argument after `--files`; the code refuses one only under `--no-full` (plus `--no-full` itself), and documents that choice in the runner header, not in the plan. Without `--no-full`, `--files a.sh -j 4` still takes `-j`/`4` as files and runs every suite, as on main. The agent command always carries `--no-full`, so it is unaffected; record the divergence in the plan or the PR description.
- Codex 1 (must-fix, dropped): the runner's `suites=("$TESTS_DIR"/test_*.sh)` (line 509) is unfiltered while the mapper lists regular files only, so a directory or dangling link named `test_*.sh` would keep `all_named` (line 631) false and let a selection of every real suite run. Real in logic, but no such entry exists (`find ... ! -type f` empty), nothing creates one, and one would already fail every hook run loudly (bash on a directory), so it cannot sit there unnoticed.
- Codex 3 (suggestion, dropped): `IFS=/ read -r -a` (line 452) stops at a newline in a path. No tracked path holds a newline (0 of 711) and nothing produces one.

### Findings
- [x] (suggestion) `--no-full` top-folder check and deletion read use inherited `GIT_DIR`/`GIT_WORK_TREE`; the mapper runs without them, so the check can be bypassed and deletions read from another repository (no workflow sets them) — `.agent/scripts/tests/run_script_tests.sh:424`
- [x] (suggestion) Plan step 3's refusal of any `-` argument after `--files` is implemented only under `--no-full`; record the divergence in the plan or PR description — `.agent/scripts/tests/run_script_tests.sh:316` (deferred: no code change: the narrowing keeps the hook's behaviour as on main; the PR description's 'Departures from the plan' states it (checked with gh pr view 776), and plan.md step 3 now carries an as-built line)

## Implementation
**Status**: complete
**When**: 2026-12-18 14:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #776 at `ce3af6e57`
**Addressed**: Local Review at `26744bbd6` (2026-12-18 14:42 -05:00), and the open box of the Integrated Review at `5e1eaad` (2026-12-18 11:46 -05:00, commit f298f29c6)
**Commits**: 97f02104b, 2a9548e6d, ce3af6e57

### Actions
- [x] `--no-full` refuses with exit 1 when `GIT_DIR`, `GIT_WORK_TREE` or `GIT_INDEX_FILE` is set, before its first git call, with a message to unset it; listed in the runner's usage text beside the other refusals. `GIT_INDEX_FILE` is in the refusal because the deletion read uses it for the staged deletions and skips the branch's deletions when it is set (the commit's case), so a run with it set would drop the branch's deletions while the mapper reads none of them. The hook never passes `--no-full`, so its run with `GIT_INDEX_FILE` set is unchanged. One (w4) check per variable in `test_run_script_tests.sh`; with the refusal taken out all three failed (GIT_WORK_TREE and GIT_INDEX_FILE ran 4 suites with exit 0; GIT_DIR was caught by the top-folder check instead, without the new message) — `.agent/scripts/tests/run_script_tests.sh:339`
- [x] Plan step 3's `-` refusal is `--no-full` only — `.agent/scripts/tests/run_script_tests.sh:316` (deferred: no code change; the PR description's "Departures from the plan" states it, checked with `gh pr view 776`; `plan.md` step 3 now carries an as-built line)
- [x] (Integrated Review) The two (v) checks that could not fail are replaced by names built at runtime: `.agent/scripts/_zz_<pid>.sh` and `.agent/scripts/tests/zz_<pid>.sh`, each checked for its own reason note and for no "maps to no suite" note. Both routes were reachable without creating a file. Against the mapper from `58f3334b2~1` both "no note" checks failed (with (vi)'s, 3 failed); the reason-note checks pass on both mappers, as they should — `.agent/scripts/tests/test_script_tests_hook_scope.sh:1028`

### Checks
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files .agent/scripts/tests/run_script_tests.sh .agent/scripts/tests/test_run_script_tests.sh .agent/scripts/tests/test_script_tests_hook_scope.sh`: `run_script_tests: all 20 suites passed in 250s (scoped run, 20 of 83)`
- Each changed suite on its own before that: `test_run_script_tests: 246 passed, 0 failed`, `test_script_tests_hook_scope: 641 passed, 0 failed`

## Local Review
**Status**: complete
**When**: 2026-12-18 15:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #776 at `ee5ee2ac4`
**Depth**: Deep (reason: whole-PR diff, 14 files, +1671 -107, the test runner and the hook's suite selection; fix-round re-review keeps the whole-diff tier, effort on 97f02104b, 2a9548e6d and ce3af6e57 per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Round: by the skill's count this is PR-mode round 5 (four complete `## Local Review` entries since the pull request's start, the cold read among them; no restart checkpoint). The handoff's task line (`/review-code 776`) carries no "no cross-model reviewers" words, so the round-3 convergence check does not apply and the fix-round rule does: whole-diff tier, cross-model run. `cross_model_review.sh --pr 776 --agents gemini,codex`: both EXIT=0. Claude adversarial (fresh subagent) ran on the three commits. shellcheck --severity=warning on the three changed scripts: clean.

Checked:
- The refusal (`run_script_tests.sh:338-345`) runs before the first git call of the `--no-full` path (deletion read at 410, top-folder check at 444); only argument parsing precedes it. It runs only under `--no-full`. The hook's form with `GIT_INDEX_FILE` set (`GIT_INDEX_FILE=<worktree index> run_script_tests.sh -j 4 --files .agent/scripts/tests/test_review_viewer.sh`) was not refused: it selected and ran 11 suites, 10 passed; `test_repos_manifest_install.sh` failed 3 checks that fetch github.com (pip install and clone of repos-manifest), and `git ls-remote https://github.com/rolker/repos-manifest` fails to connect from this session, so the failure is the session's network, not this change.
- Callers: no hook, skill or script passes `--no-full` with these variables set (`grep -rn -- --no-full`); the runner unsets GIT_* before starting suites, so the suites' own `--no-full` runs are unaffected.
- Mutation: with the refusal disabled (scratch worktree at HEAD), `test_run_script_tests.sh` gave 243 passed, 3 failed: all three new (w4) checks (GIT_WORK_TREE and GIT_INDEX_FILE ran 4 suites with exit 0; GIT_DIR was refused by the top-folder check with the other message).
- (v): the mapper from `58f3334b2~1` prints the "maps to no suite" note for both runtime names (`.agent/scripts/_zz_<pid>.sh`, `.agent/scripts/tests/zz_<pid>.sh`); the current mapper prints only the reason note. The new checks fail against the old mapper.
- Suites on their own: `test_run_script_tests: 246 passed, 0 failed` (56 s); `test_script_tests_hook_scope: 641 passed, 0 failed` (41 s).

Dropped:
- GIT_COMMON_DIR / GIT_OBJECT_DIRECTORY / GIT_ALTERNATE_OBJECT_DIRECTORIES not in the refusal (Codex 3, suggestion; Claude adversarial, suggestion): nothing sets them; a wrong value makes the deletion read fail, which the runner reports (`deletion_check_error`, line 606) rather than narrowing silently; and from a worktree the right GIT_COMMON_DIR is the one git already uses.
- Codex 1 (directory named `test_*.sh`) and Codex 2 (file replaced by a folder): settled in earlier rounds; the three commits do not change the facts.
- Gemini 1-6 (one `# scans:` line read by `read -a`; drift-check scope; a header comment in `test_dispatch_phase.sh`; `./` normalization; bash 4.4 for `mapfile -d`; `nf_not_run` reason): all on code outside the three commits; the drift scope is settled; the mapper normalizes `./` (`suites_for_files.sh:614`, checked with `./.agent/scripts/_resolve_default_branch.sh`); the rest name nothing that occurs.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-18 15:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #776 at `e1c4d10`
**Sources**: 2 (Local Review @ `ee5ee2a` (covers e1c4d10 via bookkeeping), CI rollup; no pull-request reviews or comments)
**Cross-source confirmations**: 0
**CI**: none

`fetch_pr_reviews.sh --pr 776` at e1c4d10: 0 reviews, 0 conversation comments, 0 check-runs (no fetch warning; this root's `ci_wait` is `never`). `review_progress.sh sources`: no open local finding covers the head; three older Local Reviews (003a872, 105a091, 6d85a2f) are stale and their findings were closed by the Integrated Reviews at 112ad58 and 5e1eaad. The newest Local Review (ee5ee2a, commit e1c4d10b0) approved with no finding; its drops (GIT_COMMON_DIR and the other object-directory variables, which nothing sets and whose wrong value makes the deletion read fail loudly; points settled in earlier rounds; items on code outside the three fix commits) are carried forward, not re-raised.

Open boxes in entries that cover the head: none. The Integrated Review at 5e1eaad (commit f298f29c6) has its one box ticked, and the reason holds: case (v) of `test_script_tests_hook_scope.sh` (lines 1022-1039) no longer checks the two reached triggers for the note; it checks `.agent/scripts/_zz_<pid>.sh` and `.agent/scripts/tests/zz_<pid>.sh`, built at runtime, for their own reason note and no "maps to no suite" note (the fix pass showed both fail against the mapper from 58f3334b2~1). Run here: `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: 641 passed, 0 failed, the four new (v) checks among them. The cold read's two boxes (commit d53bf63d6) are ticked: the `--no-full` refusal of GIT_DIR, GIT_WORK_TREE and GIT_INDEX_FILE is at `run_script_tests.sh:338-345`, before the first git call of that path; plan.md step 3 carries the as-built line on the `-` refusal.

### Findings
None open.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-18 15:34 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner's answer in the dialog, 2026-12-18: "Merge (Recommended)". The option read: "Merge pull request 776 into main, which closes issue 775. I then read the CI run on main and report it." His earlier conditional answer (After findings) was not used: the cold read kept two suggestions, so a fix round followed and he was asked again. At this answer: the last `## Local Review` (e1c4d10b0) and `## Integrated Review` (39180de95) leave nothing open; the cold read ran (d53bf63d6); the re-fetch found no review, comment or check on the pull request. The host ran no full suite pass (owner, 2026-12-04, issue 696); 49 of 83 suites were not run on the branch and run in CI on main after the merge.
