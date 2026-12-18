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
