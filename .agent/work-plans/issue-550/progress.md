---
issue: 550
---

# Issue #550 — Revisit CI so it keeps catching defects without stalling merges

## Issue Review
**Status**: complete
**When**: 2026-11-30 10:55 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #550

Comment posted: https://github.com/rolker/agent_workspace/issues/550#issuecomment-7283697570

### Scope Assessment

**Well-scoped?** Not yet as one pull request — the issue lists six options and says nothing is decided. It splits cleanly: (A) config-only, no change to what is checked: cancel superseded runs, stop the duplicate push-plus-pull-request runs, path filters; (B) a surfacing step for a red `main`; (C) the merge-wait policy, which is the owner's call (below). The owner's 2026-11-24 lean (CI on a schedule or after merge) moves the center of the issue from options 1-2 to options 4-5 and widens option 4 from "low-risk changes" to "every change"; the issue text has not caught up.
**Right repo?** Yes — `.github/workflows/validate.yml` and `.agent/scripts/merge_pr.sh` are workspace files.
**Serves**: Light touch / Easy to use and "A safeguard has to earn its cost" (README goals) — `docs/design.md#rules` (the CI row of the enforcement table)
**Design picture?** Changes `docs/design.md#rules` if the merge no longer waits on CI: rows that say a hook is backed by `CI` ("Hooks are not skipped", "Design anchors resolve", "`AGENTS.md` stays at most 200 lines", each "`make lint` and CI run it again") would then describe a check that runs after the merge, not before it. The `merge_pr.sh` CI-target paragraph (design, around "waits for CI on the reviewed head") changes too. Goal-level question, below.
**Dependencies**: #428 (CI wait with no CI, same wait), #539 (adapter test case CI skips). Both touch what the jobs check; settle which lands first so the measurements are not redone.

**Facts checked against the files as they are on 2026-11-30** (the issue's numbers are 10 days old):
- `validate.yml` is unchanged in shape: no `concurrency` block, no `paths` filter, triggers are `push` on `main`, `feature/**`, `fix/**` **and** `pull_request` to `main`. A feature-branch push with an open pull request therefore starts two runs of the whole workflow. The issue does not mention this; it is a free win (drop `feature/**` and `fix/**` from `push`, or keep them and drop the pull-request trigger) that changes what is checked on no commit that has a pull request.
- The `main` ruleset is still only `require_pr`; no required status check. So "merges stop waiting on CI" is a change to `merge_pr.sh` alone, not to branch protection.
- Recent `main` push runs (2026-11-24) took 14 to 27 minutes, all green. The issue's "12-15 minutes" is, if anything, low.
- The local full pre-commit pass per pull request now exists (owner rule 2026-11-13) and script suites run in parallel locally, so the Lint job duplicates the host's pass on the same commit; the cases CI still adds are the other-Python-version catch (the issue's `feature/issue-498` failure, Python 3.10) and a clean environment.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Ask about what matters, and show how much | Action needed | The wait policy is goal-level and the owner's: whether a merge ever waits on CI. His 2026-11-24 lean (CI on a schedule or after a merge) is not a decision. Ask it on its own, with what it changes (merge time, what a break on `main` costs) and how hard it is to undo (easy: one default in `merge_pr.sh`), and keep the mechanism choices out of that question. |
| Name the rule before bending it | Action needed | Changing CI configuration is on the AGENTS.md Ask First list. The plan checkpoint asks for it by name; the owner's lean is not that approval. |
| Know whether it works | Action needed | The issue's "Done when" asks for median wait before and after. Add the other half: the catch rate. Count real defects CI found that the local pass did not (so far one in 200 runs, the Python 3.10 failure), before and after, and look again after a few weeks. Without it a cheaper CI cannot be told from a blind one. |
| A change includes its consequences | Action needed | If the merge stops waiting, the enforcement table rows that name `CI` as the backstop, and the `merge_pr.sh` header and `test_merge_pr*.sh`, need updating in the same change; so does anything telling an agent "CI green" before asking to merge (run-issue and triage-reviews read CI status). |
| Enforce what matters, as simply as possible | Watch | A red-`main` signal (option 5) is the simplest check that makes "CI after merge" safe. A sit-rep Problems line reads `gh run list --branch main`; prefer that over a new notifier. Keep it a read, not a new gate. |
| Test what breaks | Watch | A path filter that skips a job the change did affect is a silent failure. The filter for the adapter job must include everything `test_adapter.sh`, `test_project_registry.sh` and `test_ros2_colcon.sh` read, and each filter needs a test or a recorded argument for its list. |
| Only what's needed | Watch | Option 3 (lint changed files only) saves little once the host runs the full pass locally and Lint is skipped or scheduled; decide it after options 1, 2 and the policy question, not before. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0004 / ADR-0005 (enforcement hierarchy, layers) | Yes | CI is the third layer; moving it after the merge changes what a layer guarantees. State it in the design row. |
| ADR-0011 (adapter contract) | Watch | The adapter job is the contract's CI backstop; a path filter must keep it running when adapters or the scripts they call change. |
| ADR-0017 (design is the current picture) | Yes | `docs/design.md` rows naming CI change in the same pull request. |
| ADR-0013 | Yes | This entry; the work plan and later entries go on the same timeline. |
| Others | No | |

### Consequences

- `docs/design.md#rules` rows that cite CI, and the `merge_pr.sh` section of the design (the CI target on the reviewed head).
- `merge_pr.sh` header and `.agent/scripts/tests/test_merge_pr*.sh` for any default change; the AGENTS.md / run-issue text that says the merge waits on CI.
- Sit-rep Problems line (`sitrep_checks.sh` and its test) if a red `main` is surfaced there.
- Roadmap Path 3 line "A merge does not wait on CI that the change cannot affect (#550)" is narrower than the owner's lean; its wording and check should follow his decision.
- Adding a scheduled trigger to `validate.yml` is a CI change (Ask First); also decide who sees a scheduled failure (GitHub emails the committer of the last change to the workflow, not the owner, by default).

### Recommendations

- Goal-level, the owner's, ask on its own: **G1** Does a merge ever wait on CI? Options: (a) never, CI runs after the merge and on a schedule, and a red `main` is made visible; (b) only when the change can affect what CI checks (the issue's options 2+4, and the roadmap line as written); (c) as today. The Python 3.10 catch is the case to weigh: under (a) it arrives after the merge.
- Goal-level, the owner's, only if G1 is (a) or (b): **G2** How much risk on `main` he accepts between a merge and CI's report, and who is told when `main` is red (the sit-rep line only, or also a notification).
- Mechanism, decided from the principles and listed for veto: add `concurrency` with cancel-in-progress (option 1); remove the duplicate push-plus-pull-request runs; add path filters with tested lists (option 2); add the red-`main` Problems line (option 5) whichever way G1 goes, since it is cheap and also covers today's `--no-wait` merges; add `--no-wait` default only after G1. Option 3 and option 6 wait for G1 and the measurements.
- Split the work into two pull requests: workflow-only changes that do not alter what is checked (concurrency, duplicate trigger, path filters, the red-`main` line), then the merge-wait default change per G1, so the first can go in without waiting for the owner's policy answer. Note both need Ask First approval for the CI file.
- Measure first, from `gh run list`: the median wait for a docs-only and a code pull request today (the host's local pass and parallel suites have changed it), and the number of defects CI caught that local did not over a longer window than 200 runs, to give G1 real numbers. Record them on the issue.
- Add to the issue body's "Done when" the design and test updates listed under Consequences (the issue only lists the sit-rep surfacing).

### Actions
- [ ] The wait policy is goal-level and the owner's: whether a merge ever waits on CI. His 2026-11-24 lean (CI on a schedule or after a merge) is not a decision. Ask it on its own, with what it changes (merge time, what a break on `main` costs) and how hard it is to undo (easy: one default in `merge_pr.sh`), and keep the mechanism choices out of that question.
- [ ] Changing CI configuration is on the AGENTS.md Ask First list. The plan checkpoint asks for it by name; the owner's lean is not that approval.
- [ ] The issue's "Done when" asks for median wait before and after. Add the other half: the catch rate. Count real defects CI found that the local pass did not (so far one in 200 runs, the Python 3.10 failure), before and after, and look again after a few weeks. Without it a cheaper CI cannot be told from a blind one.
- [ ] If the merge stops waiting, the enforcement table rows that name `CI` as the backstop, and the `merge_pr.sh` header and `test_merge_pr*.sh`, need updating in the same change; so does anything telling an agent "CI green" before asking to merge (run-issue and triage-reviews read CI status).
- [ ] Goal-level, the owner's, ask on its own: **G1** Does a merge ever wait on CI? Options: (a) never, CI runs after the merge and on a schedule, and a red `main` is made visible; (b) only when the change can affect what CI checks (the issue's options 2+4, and the roadmap line as written); (c) as today. The Python 3.10 catch is the case to weigh: under (a) it arrives after the merge.
- [ ] Goal-level, the owner's, only if G1 is (a) or (b): **G2** How much risk on `main` he accepts between a merge and CI's report, and who is told when `main` is red (the sit-rep line only, or also a notification).
- [ ] Mechanism, decided from the principles and listed for veto: add `concurrency` with cancel-in-progress (option 1); remove the duplicate push-plus-pull-request runs; add path filters with tested lists (option 2); add the red-`main` Problems line (option 5) whichever way G1 goes, since it is cheap and also covers today's `--no-wait` merges; add `--no-wait` default only after G1. Option 3 and option 6 wait for G1 and the measurements.
- [ ] Split the work into two pull requests: workflow-only changes that do not alter what is checked (concurrency, duplicate trigger, path filters, the red-`main` line), then the merge-wait default change per G1, so the first can go in without waiting for the owner's policy answer. Note both need Ask First approval for the CI file.
- [ ] Measure first, from `gh run list`: the median wait for a docs-only and a code pull request today (the host's local pass and parallel suites have changed it), and the number of defects CI caught that local did not over a longer window than 200 runs, to give G1 real numbers. Record them on the issue.
- [ ] Add to the issue body's "Done when" the design and test updates listed under Consequences (the issue only lists the sit-rep surfacing).

## Checkpoint
**Status**: complete
**When**: 2026-11-30 10:51 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions change no scope: they go into the plan, and its goal-level question G1 goes to the owner on its own)
**After**: issue-actions
**Decision**: proceed

Host answer under /orchestrator's checkpoint table. Read: the Issue Review entry at 798419cd. Its actions are carried as follows. The wait policy (G1: a merge never waits on CI, waits only when the change can affect what CI checks, or waits as today) and G2 are asked of the owner on their own; his 2026-11-24 lean is not a decision. The plan is written in two parts: part 1 the workflow-only changes and the red-main line, which hold whichever way G1 goes; part 2 the merge-wait default, left open until his answer and then revised. Ask-First approval for CI configuration is asked at the plan checkpoint. The catch-rate measurement and the consequence updates (design rows, merge_pr.sh header and tests, agent texts) go into the plan.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 11:20 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-550/plan.md` at `81cf8db1`

Written for the owner's 2026-11-30 decision ("Let's go with A."): a merge never waits on CI. Three pull requests in order: (1) a sit-rep line for a red main (new script, tests), (2) `merge_pr.sh` stops waiting on CI, the review check-run hold kept, `--no-wait` refuses, and the texts that state the rule reworded for his veto, (3) `validate.yml` triggers (Ask First: push to main, daily schedule, manual dispatch; pull-request and branch triggers removed; concurrency group added). Open: an ADR-0005/ADR-0004 amendment is his decision (Q-ADR); whether the nine failed runs in the last 100 were catches the local pass missed is read at implementation.

## Plan Review
**Status**: complete
**When**: 2026-11-30 11:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #550 — Revisit CI so it keeps catching defects without stalling merges
**Plan**: `.agent/work-plans/issue-550/plan.md` at `81cf8db1`
**Branch**: `feature/issue-550`

Reviewed against the owner's settled decision (2026-11-30, "Let's go with A.": a merge never waits on CI); the decision is not reopened here. Checked against `merge_pr.sh` (lines 1676-2206), `test_merge_pr_gate.sh`, `validate.yml`, `host_standing_rules.md`, `run-issue/SKILL.md`, `triage-reviews/SKILL.md`, `fetch_pr_reviews.sh`, `sitrep/SKILL.md` step 6, `docs/design.md`, and `gh` (issue 436 open, issue 428 closed, main's recent runs).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Three pull requests in a sound order: the red-main read (PR 1) before the wait goes (PR 2), the triggers (PR 3) only after nothing waits on a pull-request run. PR 2 is large but its texts must move with the code. One item left to implementation (finding 8). |
| Issue alignment | Needs work | Delivers A, but the cost it states (the Python 3.10 kind only) is narrower than what A plus PR 3 actually lets through (finding 2). Done-when's split median not planned (finding 7). Serves line as written: "Light touch / Easy to use and \"A safeguard has to earn its cost\" (README goals); `docs/design.md#rules` and `docs/design.md#merge-gate`." Both anchors resolve; "Light touch" is the goal "Light touch on projects", which a workspace CI change does not serve; the safeguard bullet sits under "Quality of the work". |
| File targeting | Needs work | Missing: `fetch_pr_reviews.sh` and the triage `**CI**` values (finding 4); standing-rules row "Manifest work only" (finding 2); `sitrep_checks.sh` if the new read is gated like the other Problems checks (finding 3). |
| Consequences | Needs work | The review-hold proof does not hold as written (finding 1); the sit-rep line has silent-wrong cases (finding 3); project merges are changed without saying so (finding 5). |
| Principle alignment | Needs work | "Test what breaks": the hold's existing tests assert CI text, so "unchanged expectations" cannot be the proof (finding 1). "Ask about what matters, and show how much": the cost shown to the owner is incomplete (finding 2). "Keep one current design": section and changelog named; PR 2 would state a schedule that only PR 3 creates (finding 6). Prior art stated. |
| ADR compliance | Good | ADR-0004/0005 conflict named and put to the owner (Q-ADR). Note for Q-ADR: under option (c) the design's ADR index row for 0005 ("CI is the enforcement layer ... new rules go CI-first", `in force`, `docs/design.md` line 1073) also goes false. ADR-0011: no path filter, adapter job still runs in full. ADR-0017: design edits in the same pull requests. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences] must-fix** — The review-check-run hold is not shown to survive. The plan's proof is that the hold cases in `test_merge_pr_gate.sh` "keep passing without edits to their expectations", but they assert CI text or rest on code PR 2 deletes: ci-24 and ci-26 require "CI checks passed", ci-37 requires "CI target: reviewed head", ci-33 and ci-34 are built on the bookkeeping walk-back (ci-34 pins the #300 round-5 carry-over bug), ci-41/42 rely on a green CI target. The plan also does not say (a) what the review SHA falls back to when there is no local worktree (package PRs) or `HEAD_NOW` cannot be read — today it is `CI_TARGET_SHA`, which PR 2 removes; (b) that the `HEAD_NOW` fetch inside the Step 2 CI-target block stays, since the hold's walk starts from it; (c) which limits bound the hold (today `MERGE_PR_CI_TIMEOUT_SECONDS` 1800 s for a running review, `MERGE_PR_CI_GRACE_SECONDS` 120 s for unreadable, the latter also used by the mergeability settle) and whether those env names stay. Resolution: list each hold case with the assertion that is hold behaviour (kept verbatim) and the CI text that is dropped; port or retire ci-33/34 with a reason; state the fallback SHA, the kept fetch, and the limits.
2. **[Issue alignment] must-fix** — The cost the owner accepted was stated as "a defect only CI can see (the Python 3.10 kind) lands on main first". With pull-request CI gone, three more kinds reach main unchecked, and the plan does not say so: (a) fix commits pushed after publish — `host_standing_rules.md` row "Dispatched implement and fix passes ..." says "After publish, CI on each push is the check"; fix passes run only touched suites and the host runs no second full pass, so a fix that breaks an untouched suite is caught by nothing before the merge, on any Python; (b) the branch combined with a main that moved after the local pass — `run-issue/SKILL.md` near line 792 says this is "left to CI's run on the branch combined with main" (the pull-request run tests the merge ref); (c) the row "Manifest work only, from 2026-11-24 ..." (live: issue 436 is open) relies on "CI read the fix" for the one must-fix fix pass that gets no second review round, and manifest work (`tools/repos-manifest`) is where the Python 3.10 failure was. The plan edits (a)'s sentence and lists line 792 for re-reading, but not row (c), and states none of the three as cost. Resolution: name all three at the plan checkpoint and add row (c) to the standing-rules edits; whether to accept them or add a local check that does not wait on CI is the owner's (below).
3. **[Consequences] should-fix** — The red-main line can be silently wrong as specified: (a) it takes the newest run across all workflows, so a newer green run of another workflow (a project's Pages build, an `event: dynamic` run, a second workflow file) hides a red validation run — the verdict should be per workflow, red if any workflow's latest completed run is red, `dynamic` runs left out; (b) `running` prints nothing even when the latest completed run is red — a docs merge onto a red main would hide the red for the length of a run; (c) conclusions other than success, failure, cancelled and skipped (`timed_out`, `startup_failure`, `action_required`, `neutral`, `stale`) are not mapped; (d) `none` covers both "no workflow or no runs" and "20 runs, all cancelled or skipped", which should be `unknown`; (e) a root with no GitHub repository (`issue_repo.sh` exit 4, an ordinary case since hosting is optional) should be skipped quietly, in the sit-rep's `skipped (...)` vocabulary, not print an `unknown` line every sit-rep; exit 5 or `gh` failing stays `unknown`. Resolution: specify these and add stubbed cases for each; consider gating it as a `check_*` in `sitrep_checks.sh` like the other Problems checks.
4. **[File targeting] should-fix** — After PR 3, `fetch_pr_reviews.sh` returns `ci_checks: []` for every workspace pull request, and the triage `**CI**` field's values (`all-pass | failures-noted | pending`) have none for "no checks ran", so a triage will record `all-pass` with nothing behind it, or `pending` that nothing clears. The plan keeps the values. Resolution: add a value such as `none` (or say the field is omitted when no checks exist), update `triage-reviews/SKILL.md`, `fetch_pr_reviews.sh`'s description, `run-issue` lines 1035-1038 and `test_triage_reviews_integration.sh`; put it in the pull request that removes the trigger (PR 3) or in PR 2 if worded for both states.
5. **[Scope] should-fix** — `merge_pr.sh` merges project and package pull requests too. PR 2 removes the CI wait for all of them, while PR 3 changes only the workspace's workflow: projects keep pull-request CI that nothing waits on any more, and a project whose branch protection requires a status check now gets a raw `gh pr merge` refusal instead of a wait. The plan does not mention projects. Resolution: state the scope; if projects are included, handle a required check with a clear refusal and a test. Whether the decision covers project merges is the owner's (below).
6. **[Principle alignment] suggestion** — PR 2's Rules-row text "CI runs after a merge, on a schedule" is false until PR 3 lands, and stays false if the owner declines the schedule in Q-WORKFLOW. Put the when-it-runs sentence in PR 3 only; PR 2 says only that the merge does not wait. Also: on a second machine the user tier runs `merge_pr.sh` from that machine's main checkout, which keeps the waiting script until pulled; after PR 3 it refuses with "no checks registered" and a `--no-wait` hint. That is loud, not silent, but PR 3's hand-off should say to pull main on every machine first.
7. **[Issue alignment] suggestion** — The issue's Done-when asks the median wait for a docs-only and for a code pull request, before and after; the plan gives one median of run durations. The issue review's action to add the design and test updates to the issue body's Done-when is not carried. Issue 428 is already closed, so the Consequences row "Note on the issue at PR 2" is stale. Serves names "Light touch" (the goal is "Light touch on projects", not served here); "Quality of the work" holds the safeguard bullet.
8. **[Scope] suggestion** — PR 2 item 4 (an informational line in `merge_pr.sh` when main is red) is left to implementation. Decide it now as a mechanism choice for veto: it adds a `gh` call to every merge and makes `merge_pr.sh` depend on a sit-rep script; if kept, it needs its own test case.

### Summary

The plan delivers A in a safe order and covers most of the texts that state the CI wait, but its proof that the review hold is unchanged rests on tests that assert the CI wait being removed, and the cost it puts to the owner leaves out three kinds of defect that pull-request CI catches today (fix pushes after publish, main moving after the local pass, and the manifest-work rule's "CI read the fix"). Fix findings 1 and 2 in the plan, and specify the sit-rep line's edge cases, before implementation.

### Recommended Actions

- [ ] Map each review-hold test case to the assertion kept and the CI text dropped; state the review SHA's fallback, the kept `HEAD_NOW` fetch, and the hold's time limits (finding 1).
- [ ] State at the checkpoint the three added kinds of unchecked defect and add the "Manifest work only" row to the standing-rules edits (finding 2).
- [ ] Specify the red-main line's per-workflow verdict, running-over-red, conclusion mapping, all-filtered and no-hosting cases, with a test for each (finding 3).
- [ ] Give the triage `**CI**` field a value for "no checks ran" and list `fetch_pr_reviews.sh` and its consumers (finding 4).
- [ ] State whether the change covers project and package merges, and how a required status check is handled (finding 5).
- [ ] Move the when-CI-runs sentence to PR 3; note "pull main on every machine" in PR 3's hand-off (finding 6).
- [ ] Split the before/after median by docs-only and code pull requests; drop the stale issue 428 row; correct the Serves goal names (finding 7).
- [ ] Decide PR 2 item 4 now (finding 8).

For the owner (goal-level, not decided here): whether the three added kinds of unchecked defect in finding 2 are accepted as part of A, or a local check that does not wait on CI covers them (for example the host's full pass run again when code changed after publish, or a local Python 3.10 run for manifest work); and whether "a merge never waits on CI" covers project merges (finding 5). Unchanged and still his: Q-WORKFLOW (Ask First) and Q-ADR.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 12:12 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's verdict is needs-work with two must-fix findings; the owner's answers below go into the one revision)
**After**: plan
**Decision**: revise

Host answer under /orchestrator's checkpoint table. Read: the Plan Review entry at 3ca37759 (F1 to F8, O1, O2).

The owner's answers, 2026-11-30. Asked five questions with recommendations, he answered "yes"; asked what the yes covered, he chose "All five as recommended":

- O1, the wider cost of no pull-request CI (fix commits after publish, main moving after the local pass, the manifest work's lighter level relying on CI): the option "Add one local check (recommended): the host re-runs the full local pass before the merge question whenever code changed, or main was merged in, since the last pass. About 4 minutes, on this machine, no GitHub wait. It covers the first two kinds and most of the third. Cross-Python-version failures still land on main first."
- O2, project merges: "Recommended: no, workspace only. A project keeps its own CI and may require a check before merging; the workspace should not decide that for it."
- O3, the CI workflow change (Ask First), yes to exactly: "CI runs on a push to main, daily on a schedule, and when started by hand. The pull-request trigger and the feature-branch and fix-branch push triggers are removed. A newer run on the same branch cancels the older one. Python 3.10 and 3.14 both stay. No path filters."
- O4, ADR-0005 and the row of ADR-0004's table: "Recommended: amend both in Part 2, with a dated note of your decision."
- Q2, asked beside them: "Drop the one Copilot review request the loop makes before each merge, going straight to the cross-model read." Yes. Behind it, his words the same day: "can you make sure the part about not waiting for copilot gets done? I thought it had a while ago, but it keeps on being reported as not done."

Host decisions, listed to him for veto: the removed --no-wait flag refuses with a message; no "main is red" line inside merge_pr.sh; a merge onto a red main is not held; the wait is measured separately for docs-only and code pull requests; Q2's change to run-issue step 9a is folded into this issue's part 2, which rewrites steps 9 to 11 anyway, with no separate issue.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 12:19 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-550/plan.md` at `4f0dd8de`

Revision after the plan review (F1 to F8) and the owner's 2026-11-30 answers (O1 to O4, Q2). Three pull requests kept. Part 1: sit-rep red-main line (per-workflow verdict, running-over-red, conclusion mapping, all-cancelled and no-hosting cases). Part 2: `merge_pr.sh` drops the CI verdict for workspace pull requests only (project and package keep the wait and `--no-wait`; `--no-wait` refuses on workspace), the review check-run hold is kept and proved by workspace twins of the hold cases with the CI text dropped, the host re-runs the full pass before the merge question when `_bookkeeping.sh --review` says more than records changed since the recorded pass, the loop's Copilot request and its waits are removed from run-issue 9/9a/11, triage-reviews gains `**CI**: none`, standing rules and design reworded, ADR-0005 and ADR-0004 amended with dated notes. Part 3: the workflow triggers exactly as approved, plus the text true only after it, with "pull main on every machine first". The plan states what still reaches main (cross-Python-version, main moved but not merged in, indirectly reached suites) and that no local hook runs the repos-manifest pytest. Open: whether that pytest can run locally (colcon) and its time; the manifest-rule no-code cold-read clause and the other mechanism choices are listed for his veto.

## Plan Review
**Status**: complete
**When**: 2026-11-30 12:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #550 — Revisit CI so it keeps catching defects without stalling merges
**Plan**: `.agent/work-plans/issue-550/plan.md` at `4f0dd8de`
**Branch**: `feature/issue-550`

Second review, of the revision after the checkpoint at 2c606685. The owner's decisions there (A, O1 to O4, Q2) are taken as settled. Verdict scope: **ready for Part 1** (nothing below blocks it). Part 2 is not ready: findings 1 and 2 must be fixed in the plan, and finding 3 answered by the owner, before Part 2's implementation starts. Checked against `merge_pr.sh` (lines 451-549, 1676-2206), `test_merge_pr_gate.sh` (helpers, case list, project sandbox), `run-issue/SKILL.md` steps 7-9, `host_standing_rules.md` (Manifest work row and section), the Makefile's resolver install, the main checkout's `.venv`, `validate.yml`, the jobs of a green main run (2026-11-24), and issue 436 (open). One local measurement was run (finding 2).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Three parts in a safe order. Part 2 has grown (Q2, O1, ADRs, ~45 test cases moved); its split fallback runs in the unsafe order (finding 4). |
| Issue alignment | Good | First review's findings resolved: F1 (hold twins, fallback SHA, kept `HEAD_NOW` fetch and limits all match the code), F2 (cost table, manifest row edited), F3 (all five edge cases specified, each with a test), F4 (`**CI**: none`), F5 (O2, workspace only, project and package untouched), F6 (when-CI-runs text moved to Part 3), F7 (split median; issue 428 row; Serves fixed), F8 (decided). Serves as checked: README goal "Quality of the work" ("A safeguard has to earn its cost", README line 37), roadmap Path 3, `docs/design.md#rules` and `docs/design.md#merge-gate`; both anchors resolve. |
| File targeting | Good | Complete for the three parts. Test-case classification has gaps, a direction (finding 5). |
| Consequences | Needs work | Part 2: the O1 coverage told to the owner is wider than the plan delivers (finding 1); the manifest `pytest` line would test the main checkout's code (finding 2). |
| Principle alignment | Needs work | "Ask about what matters, and show how much": O1 was accepted at "about 4 minutes" and "covers the first two kinds"; neither holds as planned for every pull request (findings 1, 2). "Name the rule before bending it": the manifest rule's no-code clause is dropped without his question (finding 3). "Verify before claiming": the reason given against a trial merge is the reverse of the code (finding 1). |
| ADR compliance | Good | ADR-0005/0004 amended in place on his O4, the ADR-0008/0013 override named in the note; ADR-0011 unchanged (no path filter); ADR-0017 design edits in Parts 2 and 3. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences] must-fix, Part 2 (plan text, then the owner)** — O1 was put to the owner as covering "the first two kinds", the second being "main moving after the local pass". The plan covers it only when main was merged into the branch; the cost table's row "main moved on after the last pass and was not merged in" is left uncovered, which is the ordinary case (step 8 merges the base only before the pre-push review, and merging it later makes the review stale, run-issue line 915). The plan's reason for not planning a trial merge, "it changes what is tested without being what merges", is the reverse of the code: `merge_pr.sh` line 2253 merges with `gh pr merge --merge`, so the tree that lands on main is the branch merged with main, which a trial merge (not pushed, head unchanged, review not stale) reproduces and the branch head alone does not. Resolution: correct the reason in Open Questions, and put to the owner at the next checkpoint, as its own yes/no, that O1 as planned does not cover the second kind unless main is merged in, with the option of a trial merge of the head with current `origin/main` before the pre-merge pass when main has moved (cost: the same pass, run whenever main moved since the last one). A race between the pass and the merge remains either way and should be stated.
2. **[Consequences] must-fix, Part 2 (2.5)** — The manifest `pytest` line as written would not test the branch. The resolver is installed editable from the main checkout (`Makefile` line 207, `-e $(WS_ROOT)/tools/repos-manifest`), so `<main checkout>/.venv/bin/pytest tools/repos-manifest/tests` run in a worktree imports the main checkout's `repos_manifest` (tests import it, `helpers.py` line 16): a silent pass on main's code. On this machine today the venv cannot import `repos_manifest` at all (only a stale `ros_manifest` `.pth`) and has no `vcs2l` (the `vcs` fixture fails, not skips, without a `vcs`; this machine has `/usr/bin/vcs` and `colcon`; tests marked `colcon` skip where colcon is missing). Measured here with `PYTHONPATH=<worktree>/tools/repos-manifest/src`: the suite did not finish in 580 s (cut off); CI's job takes about 12-13 minutes including setup. So a manifest pull request's pre-merge pass is not "about 4 minutes" but 15 or more, past the Bash tool's 600000 ms limit unless run in the background. Resolution: put the worktree's source first on the import path (or say how else the branch's code is imported), state the tool requirements (`vcs`, colcon) and that skips are reported as skipped, run it in the background, and put the measured cost to the owner (finding below, "for the owner").
3. **[Principle alignment] should-fix, Part 2 (owner's answer needed)** — The planner drops the manifest rule's clause "That day, a pull request that changes no code gets no cold read". Its condition was a day Copilot was skipped; once the loop never requests Copilot, that condition is true every day, so the reading closer to his own example ("one Codex cold read on pull requests that change code") is that the no-code exemption now applies every day, the opposite of the plan's. The row is his and Q2 asked only about the Copilot request. Resolution: keep the clause, with "That day" and the Copilot condition cut as the smallest edit, unless he says otherwise; ask it as its own one-line yes/no at the next checkpoint.
4. **[Scope] suggestion, Part 2** — If Part 2 is split, the plan's fallback order (script first, sentences the same day) is the unsafe one: the script alone leaves workspace merges with neither the CI wait nor the O1 re-run. The safe order is the loop text first (O1 re-run in step 9, Q2's removal of the Copilot request, triage `none`, standing rules, which are all true while CI still waits), then `merge_pr.sh` and its tests. That order also lands Q2, which he asked to see done, sooner.
5. **[File targeting] direction for the implementer, Part 2 (2.2)** — The case lists leave out ci-2b, ci-7, ci-8, ci-9, ci-13 and nw-1. ci-7, ci-8, ci-13 are mergeability-settle cases (a third class: they stay on workspace, the settle is unchanged); ci-9 (zero workflows) is a verdict case; nw-1 asserts "CI wait skipped (--no-wait)" on a workspace pull request and moves to project kind. Moving about 35 verdict cases to a project pull request means parametrising `ci_wt` (the workspace worktree) and `checkruns_path` (built for an empty slug; the project sandbox's origin under `fake_remotes/github.com/owner/proj.git` may resolve to a real one); check this before trusting the "about 150 test lines" estimate.
6. **[Consequences] direction for the implementer, Part 2 (2.1, 2.3)** — When the walk back from `HEAD_NOW` fails part way (a parent that cannot be read), today the review SHA stays the CI target, which can be `HEAD_REVIEWED`; the plan's fallback `HEAD_NOW` can then be this run's own record commit. Prefer `HEAD_REVIEWED` there. And say explicitly that the pre-merge re-run's passing head is written into the `merge` or `findings` checkpoint body ("Full pass: passed on `<sha>`"), so a resumed loop does not re-run it.
7. **[Consequences] direction for the implementer, Part 1** — "CI on main is red since <date>" gives the latest red run's date, not when the red began: word it as that run's date, or find the streak's first red run. A workflow deleted or disabled after a red run stays red until it ages out of the 50 runs; leave out workflows that are no longer active or say so in the bullet. Every `gh` call names `-R github.com/<slug>`.

### Summary

The revision resolves all eight first-review findings and carries the owner's decisions faithfully; Part 1 is ready to implement as planned. Part 2 is not: the local check sold to the owner as O1 covers less (main moving without a merge) and costs more for manifest work (15+ minutes, and as written it would test the main checkout's code) than he was told. Those two go back into the plan and to him before Part 2 starts, with the manifest no-code clause as a third yes/no.

### Recommended Actions

- [ ] Part 1: implement as planned, with finding 7's directions.
- [ ] Before Part 2: correct the trial-merge reason and put the uncovered "main moved, not merged in" case to the owner as its own yes/no (finding 1).
- [ ] Before Part 2: fix 2.5 so the worktree's code is tested, state tool needs and skips, and put the measured cost to the owner (finding 2).
- [ ] Before Part 2: ask the owner whether the manifest no-code clause stays (finding 3); keep it until he answers.
- [ ] Part 2: if split, loop text first, script second (finding 4); test classification and fallback directions (findings 5, 6).

For the owner (goal-level, not decided here): **(a)** O1 does not cover main moving without being merged in; accept that, or add a trial merge before the pre-merge pass? **(b)** The manifest `pytest` adds 10+ minutes to a manifest pull request's pre-merge pass; run it locally, or leave it to CI after the merge (Python 3.10 already is)? **(c)** Does the manifest rule's "no cold read for a pull request that changes no code" now hold every day (recommended), or go?

## Checkpoint
**Status**: complete
**When**: 2026-11-30 12:34 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the second plan review's verdict is ready for Part 1, with no finding against Part 1; its Part 2 findings wait for the plan checkpoint raised after Part 1 merges)
**After**: plan
**Decision**: proceed

Host answer under /orchestrator's checkpoint table. Read: the Plan Review entry at 4e86d057, reviewing the plan at 4f0dd8de.

Scope of this proceed: Part 1 only (a red main shows in the sit-rep). Its direction from the review, finding 7, goes into the implement handoff: "red since" must not claim when the red began; a workflow deleted or disabled after a red run; every gh call names -R.

Part 2 is not implemented on this answer. Before it: findings 1 and 2 (must-fix) are fixed in the plan, finding 3 and the review's owner questions (a) a trial merge before the pre-merge pass, (b) the manifest pytest in the local pass or left to CI after the merge, (c) keeping "no cold read for a pull request that changes no code", are put to the owner, and findings 4 to 6 go in as directions. The plan checkpoint raised after Part 1's merge is answered revise for that.

## Implementation
**Status**: complete
**When**: 2026-11-30 12:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-550 at `0b274bd4`

Part 1 only (a red main shows in the sit-rep), as the checkpoint at 25f97f4d scoped it. Parts 2 and 3 untouched: no change to `merge_pr.sh`, run-issue, triage-reviews, the standing rules, the ADRs, the roadmap or `.github/workflows`. The pull request says `Part of #550`.

- New code: `.agent/scripts/sitrep_ci_main.sh`, read-only. `--repo <owner/repo|none>` (the sit-rep passes `pr_source`) or `[--dir <d>]` (a github.com origin of a root that is its own repository, through `extract_gh_slug`). Prints `ci_main=green|red|running|none|unknown|skipped (<detail>)`, then one `ci_main_red=` line per failing workflow and one `ci_main_unknown=` line per unmapped one beside red. Verdict per workflow, conclusion mapping, running-over-red note, "no runs" versus "all cancelled or skipped", skipped for no GitHub repository, unknown for gh missing or failing (gh's first error line kept) and for an answer that does not parse, all as the plan's 1.
- Review finding 7: "failing since <date>" walks the workflow's finished runs back to the first failed run after the last passing one; with no passing run in the 50 read it says "failing in every finished run read, back to <date>", and a streak stopped by an unmapped result says "failing since at least <date>". Workflows not `active` in `gh workflow list --all` (disabled, or deleted and gone from the list) are left out, so they cannot stay red until they age out; a `none` line counts what was left out. `gh workflow list` and `gh run list` take `-R <repo>`; `gh repo view <repo>` and `gh api repos/<repo>/commits/<branch>` have no `-R` and name the repository as their argument; the test asserts every call names it and is a read.
- Beyond the plan, for the planner's veto: `pull_request` and `pull_request_target` runs are left out too (a pull request whose head branch is named like the default branch, e.g. from a fork, would otherwise count as main's verdict); the branch is the default branch GitHub names (`gh repo view`), not the local one; the head is looked up (one `gh api` GET) only for a red verdict; each gh call is bounded at 30 seconds by `timeout`.
- `.claude/skills/sitrep/SKILL.md`: step 6 calls the script and gains a "Main's CI" rule bullet (the Problems line's words; green, running, none and skipped print nothing; the skipped difference stated; no gate, no notice); step 8's Problems template gets the two lines' format and the "Problems in words" rule points at step 6. The skill's structure and the plan agree on where the line goes; the plan's sample wording "CI on main is red since <date>" was replaced by "CI on <branch>: <workflow> failing since <date>, the first failed run after the last passing one" per finding 7. The description and "What it is" source list name the CI fact (a consequence of the new source).
- Tests: `.agent/scripts/tests/test_sitrep_ci_main.sh` (new, stubbed gh, 50 checks: every state the plan lists plus the review's past-workflow, branch-head, pull-request-run and every-call-names-the-repository cases); `test_skill_paths.sh` gains three `has` pins for steps 6 and 8.
- Design picture: `docs/design.md` Direction row names the CI fact and a change-log row is added; `.agent/knowledge/script_reference.md` gains the script's row.

Suites run, each on its own: `bash .agent/scripts/tests/test_sitrep_ci_main.sh` → "Results: 50 passed, 0 failed"; `bash .agent/scripts/tests/test_skill_paths.sh` → "test_skill_paths: 264 passed, 0 failed". No other suite names `sitrep_ci_main.sh` (grep). Commit hooks other than `validate-script-tests` ran and passed (shellcheck after one fix). The full pre-commit pass and every suite are left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 12:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-550 at `aa014c7b`
**Base**: origin/main
**Depth**: Deep (reason: 200+ changed lines of code and tests, plus sit-rep skill text); scope Part 1 only per the newest checkpoint
**Must-fix**: 4 | **Suggestions**: 6
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

Reviewers: Claude adversarial ran (6 findings, 1 kept as must-fix, 2 merged into suggestions, 1 downgraded); Gemini (agy) ran, EXIT=0, 10 findings, 2 merged into must-fix, 4 into suggestions, 4 dropped (cannot occur with gh's output: null conclusion, naive timestamps, empty headSha; --dir edge cases the sit-rep does not use); Codex ran, EXIT=0, 2 findings, both kept as must-fix (reproduced on the verdict logic). Static: pre-commit on the changed files, every hook but validate-script-tests clean; that hook failed on test_sitrep_checks.sh (finding 3 and 4).

### Findings
- [x] (must-fix) A re-run of the failed run hides the red: while the re-run is queued or in progress the run has status != completed and conclusion "", so line 246 skips it and an older green run becomes the verdict (green, printed as nothing) until the re-run ends; the first reaction to a red main is often "Re-run failed jobs". `gh run list` offers `attempt`; a run with attempt > 1 not yet completed had an earlier finished attempt. Needs a test case (Codex) — `.agent/scripts/sitrep_ci_main.sh:246`
- [x] (must-fix) No check that every active workflow was read: an active workflow with no run among the last 50 on the branch (a weekly scheduled one behind a busy push one), one past the `--all --limit 200` workflow cap (treated as no longer active at line 207), or a window filled entirely by left-out runs (prints `none`, which the sit-rep drops) leaves a red workflow silently absent while the line says green or nothing (Codex, Gemini, Claude) — `.agent/scripts/sitrep_ci_main.sh:153,157,207-221`
- [x] (must-fix) test_sitrep_checks.sh fails "(skill 8) no list item joins items with '; '": the new step 8 template line `commits>[; a newer run has not finished yet]` breaks the report-layout rule the suite pins — `.claude/skills/sitrep/SKILL.md:1188`
- [x] (must-fix) test_sitrep_checks.sh fails "(skill 6) audit" and "(project 6)" with rc=127: the step 6 block now calls `sitrep_ci_main.sh`, which the sandbox workspaces (ws, ws6) do not have; the fixtures need it (with a `--repo none` or stubbed gh path, never the network) and the cases need to see its line. The implementation entry's "no other suite names sitrep_ci_main.sh" missed a suite that runs the skill's blocks — `.agent/scripts/tests/test_sitrep_checks.sh:793-795,1564-1572`
- [x] (suggestion) The output never names the branch it read, yet the skill's lines say "CI on <branch>" (the host must supply one; the local default branch can differ from GitHub's); `unknown` lines before the branch is read have none, and a sole `unknown` drops the run URL that `ci_main_unknown=` carries — `.agent/scripts/sitrep_ci_main.sh:309`, `.claude/skills/sitrep/SKILL.md:1046,1184,1190`
- [x] (suggestion) Step 8's CI template has no wording for the script's third head phrase "cannot tell whether <branch> has newer commits", nor the event, which the plan names — `.claude/skills/sitrep/SKILL.md:1184-1189`
- [x] (suggestion) An empty `--repo` is "skipped" (silent in the sit-rep). Not reachable from the sit-rep today (sitrep_root.sh defaults pr_source to none, and step 6 exits when it fails), but empty should be refused or unknown, not the silent state — `.agent/scripts/sitrep_ci_main.sh:102`
- [x] (suggestion) run_gh: with `timeout -k 5 30`, a gh that needs the kill exits 137 and is reported as "exit 137", not as the timeout; a gh stderr notice written mid-JSON gives "did not parse" (loud, so not must-fix) — `.agent/scripts/sitrep_ci_main.sh:130-140`
- [x] (suggestion) Naming in gh calls: the branch goes raw into `gh api repos/$REPO/commits/$BRANCH` (a `#`, `%` or `?` in a branch name reads another ref), SLUG_RE accepts `owner/..`, and the plan review's direction 7 asked `-R github.com/<slug>`, while `-R owner/repo` follows gh's default host — `.agent/scripts/sitrep_ci_main.sh:100,331`
- [x] (suggestion) Tests: `go()`/`go_dir()` merge stderr into stdout and drop the exit status, so a run that exits non-zero or prints a stray traceback after line 1 still passes; no `--repo ""` case — `.agent/scripts/tests/test_sitrep_ci_main.sh:87,323`

## Implementation
**Status**: complete
**When**: 2026-11-30 13:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-550 at `6d06ad6c`
**Addressed**: Local Review (Pre-Push) at `aa014c7b` (2026-11-30 12:56 -05:00)
**Commits**: f4fb06e4, b3cc1248, 6d06ad6c

Fix pass after the first pre-push review, Part 1 scope only (no change to merge_pr.sh, run-issue, triage-reviews, the standing rules, the ADRs, the roadmap or .github/workflows). New code in `sitrep_ci_main.sh`: the verdict and the gh calls moved into its Python part (subprocess, own timeout, stderr apart); the bash part still decides the repository. Each new must-fix case was run against the pre-fix script and fails there (the re-run and the quiet workflow read green, the full window of pull-request runs read none, the 500-workflow list and an unlistable workflow read green).

### Actions
- [x] M1, a re-run hides the red: a run with no result of its own (queued, running, or cancelled) whose attempt is above 1 takes its earlier attempt's result from `gh api --hostname github.com repos/<repo>/actions/runs/<id>/attempts/<n>` (down to attempt 1, at most 5 lookups); the red line says "it is being re-run"; an earlier result that cannot be read makes the workflow not told, never the older green. Tests: re-run of a failed run, third attempt after a cancelled second, cancelled re-run, re-run of a green run, unreadable earlier attempt, a streak reaching an unreadable re-run ("at least") — `.agent/scripts/sitrep_ci_main.sh` (Workflow.result), `.agent/scripts/tests/test_sitrep_ci_main.sh`
- [x] M2, an active workflow not read: each active workflow (the hosting service's own `dynamic/` ones left out) is read through its own `gh run list --workflow <id> --branch <b> --limit 50`; green, running and none are answered only when every active workflow was read; one whose 50 runs hold no result, whose run list fails or does not parse, or whose runs were all cancelled or skipped gets a `ci_main_unknown=<workflow>: <why>[; <url>]` line, beside red or under `ci_main=unknown (could not tell the result of k of n active workflows)`; a workflow list as long as its limit (500) is unknown. A workflow never run on the branch (no run at all, fewer than 50 read) is named in the green detail. Tests: a quiet workflow's red behind 60 busy runs, 50 pull-request runs, 50 cancelled runs, 500 workflows, one workflow's list failing (alone and beside red) — same files
- [x] M3, step 8 joined items with "; ": the CI template's notes are separate sentences, one item per line; the suite's layout rule untouched — `.claude/skills/sitrep/SKILL.md` step 8
- [x] M4, the step 6 sandboxes lacked the script (exit 127): `sitrep_ci_main.sh` joins the root helpers every sandbox workspace gets; gh stays stubbed; the workspace case asserts `skipped` with no gh call, the project case swaps in a stub answering the reader's calls and asserts the red line read from github.com/acme/proj — `.agent/scripts/tests/test_sitrep_checks.sh`
- [x] S1, the branch read and the run link: `ci_main_branch=<branch>` follows the first line once the branch is read; every `ci_main_unknown=` line keeps its run's link, also when unknown stands alone; step 6 says <branch> is that name, else "the default branch" — script, `.claude/skills/sitrep/SKILL.md` step 6
- [x] S2, the third head phrase and the event: step 8's template has "Cannot tell whether <branch> has newer commits." and "from <a push | a scheduled run | a manual run | ...>"; step 6's rule says the same — `.claude/skills/sitrep/SKILL.md`
- [x] S3, empty --repo: `ci_main=unknown (no repository was named)`, no gh call; tested — script, test
- [x] S4, timeout and stderr: gh runs under `subprocess.run(timeout=30)` with stderr captured apart, so a timeout reads "timed out after <n> seconds" and a stderr notice cannot corrupt the JSON; `SITREP_CI_GH_TIMEOUT` overrides the 30 seconds (used by the timeout test) — script, test
- [x] S5, naming in gh calls: the branch is percent-encoded in the API path (`urllib.parse.quote(branch, safe="/")`) and passed as is to `gh run list --branch`; `owner/.` and `owner/..` are usage errors; every call names github.com (`-R github.com/<repo>`, `gh repo view github.com/<repo>`, `gh api --hostname github.com`); tested — script, test
- [x] S6, the test helpers: `go` keeps stdout, stderr and the exit status apart, and every check fails on a non-zero exit or any stderr; `--repo ""` case added — `.agent/scripts/tests/test_sitrep_ci_main.sh`

Also from the outside reviewers' raw findings, small and in the same code: a run time with no zone and a null conclusion parse as unknown and as no result, not a traceback; an empty head commit reads "cannot tell". Consequences updated: `.agent/knowledge/script_reference.md` row and the `docs/design.md` Direction row (a workflow not read is a line too); `test_skill_paths.sh` pins follow the new step 6 and 8 wording.

Suites run, each on its own from the worktree: `bash .agent/scripts/tests/test_sitrep_ci_main.sh` → "Results: 88 passed, 0 failed"; `bash .agent/scripts/tests/test_skill_paths.sh` → "test_skill_paths: 264 passed, 0 failed"; `bash .agent/scripts/tests/test_sitrep_checks.sh` → "test_sitrep_checks: 303 passed, 0 failed" (the only other suite that runs the sit-rep skill's blocks; `grep -lwF sitrep_ci_main.sh` lists these three). Commit hooks other than `validate-script-tests` ran and passed, shellcheck included. The full pre-commit pass and every suite are left to the host. Not pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 13:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-550 at `acbd81a9`
**Base**: origin/main
**Depth**: Deep (reason: 2152 changed lines, new script with its embedded Python, sit-rep skill text); scope Part 1 only per the newest checkpoint
**Must-fix**: 1 | **Suggestions**: 9
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 4), not rising — fix and ship rather than another full round

Round 1's fixes hold: M1 (a queued, running or cancelled re-run takes its earlier attempt's result; an unreadable earlier attempt is not told, never the older green), M2 (each active workflow read through its own run list; green, running and none only when all were read; the rest named; one gap in S1), M3 and M4 (test_sitrep_checks.sh 303 passed, layout rule unchanged, fixtures only; no suite touches the network). No state was found where a red default branch reads green, none, running or prints nothing from the script itself. Reviewers: Claude adversarial ran (7 points, 2 kept as suggestions S3 and S4, 1 merged into the must-fix, 1 into S2, the disabled/deleted-workflow point dropped as the plan review's own direction); Gemini (agy) ran, EXIT=0, 8 findings: 2 marked must-fix downgraded (wording in an unknown line; a test-only env var that fails safe to unknown), 1 merged into the must-fix, the rest suggestions; Codex ran, EXIT=0, 2 findings, the must-fix kept, 1 suggestion. Static: pre-commit on the changed files clean (validate-script-tests skipped by the one-full-run rule); flake8 on the embedded Python: style only. Suites: test_sitrep_ci_main.sh 88 passed, test_sitrep_checks.sh 303 passed, test_skill_paths.sh 266 passed. Live read-only smoke on the workspace repository: green, 3 s.

### Findings
- [x] (must-fix) Workflow names (and run fields) are printed raw into the line-based output: a newline in a name (a folded YAML `name: >` ends in one) splits a `ci_main_red=`/`ci_main_unknown=` line, and a crafted name can add a `ci_main=green` record after the red header (Codex reproduced it); replace newlines and control characters before printing, as the branch already is — `.agent/scripts/sitrep_ci_main.sh:381,394,415`
- [x] (suggestion) `gh workflow list` without `--all` fetches 500 and then hides disabled ones, so the 500-cap check undercounts when non-active workflows exist; pass `--all` (the state filter is already in the code) and let the stub mirror gh — `.agent/scripts/sitrep_ci_main.sh:364,378`
- [x] (suggestion) No overall deadline: each call is bounded at 30 s but calls are serial per workflow (run list, up to 5 attempt lookups, the since walk) and batched 4 at a time, plus the head lookup; a degraded GitHub can push step 6 past the host's 2-minute Bash timeout and lose all of step 6's facts; a deadline after which unread workflows are named unknown — `.agent/scripts/sitrep_ci_main.sh:153,386-387`
- [x] (suggestion) The skill has no rule for a missing `ci_main=` line or a state its table does not name (script missing, exit 2 on a slug SLUG_RE refuses, a future state): say it is one line "CI on <branch>: could not be read (<why>)", or have the step 6 block echo `ci_main=unknown (the check did not run)` on failure — `.claude/skills/sitrep/SKILL.md:998,1030`
- [x] (suggestion) An unexpected exception in one workflow's evaluate reaches only the top-level handler: the whole answer becomes one bare unknown, other workflows' red lines and the branch line lost; catch per workflow and mark that one not told — `.agent/scripts/sitrep_ci_main.sh:386-387,439-444`
- [x] (suggestion) "Failing since" walk: an older run still in progress (attempt 1) is skipped like a cancelled one, so "failing since <B> (the first failed run after the last passing one)" can name a later start than the true one; an unfinished run in the walk should give "at least"; also "among its last <n> runs" counts left-out runs, and an empty conclusion prints "ended " with no word — `.agent/scripts/sitrep_ci_main.sh:330-351`
- [x] (suggestion) Head words: a different SHA proves only that the head moved, not that the branch has newer commits (a rollback force-push), and `repos/<repo>/commits/<branch>` resolves a tag of the same name too; read `branches/<branch>` (`.commit.sha`) and say "the branch head is now another commit" — `.agent/scripts/sitrep_ci_main.sh:400-414`
- [x] (suggestion) A completed (cancelled) re-run whose earlier attempt cannot be read is reported "is being re-run"; say so only when the run's status is not completed, as line 306 does — `.agent/scripts/sitrep_ci_main.sh:293-299`
- [x] (suggestion) `SITREP_CI_GH_TIMEOUT` is not validated: a non-integer gives a traceback on stderr (fails safe to unknown), 0 or negative times out every call; accept positive integers only — `.agent/scripts/sitrep_ci_main.sh:153,447`
- [x] (suggestion) The Main's CI rule says "a merge no longer waits for it": untrue until Part 2 lands, and for project roots (the skill is `session_scope: both`) it stays untrue; say a merge may not wait for it — `.claude/skills/sitrep/SKILL.md:1031`

## Implementation
**Status**: complete
**When**: 2026-11-30 13:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a4b845cd73ad9d75f, resume 2 of 3)

**Branch**: feature/issue-550 at `0f39aa83`
**Addressed**: Local Review (Pre-Push) at `acbd81a9` (2026-11-30 13:27 -05:00)
**Commits**: d55af3e7, 0f39aa83

Second fix pass, Part 1 scope only, changes kept to the findings. The script's fixes share one file and interleave, so they are one commit (d55af3e7); the skill's two are the other (0f39aa83). Every new case below was run against the script before this pass and fails there.

### Actions
- [x] Must-fix, values from GitHub printed raw: every printed line goes through one function, `safe()` in `done()`, which replaces newlines, control characters (C0, DEL, C1) and the Unicode line and paragraph separators with a space. Tests: a workflow name ending in a newline stays on its line (three lines, `ci_main_red=Validate : failure; ...`); a name carrying `\nci_main=green (...)` and ` ci_main=none (...)` leaves exactly one `ci_main=` line, red, with the text inside the red line — `.agent/scripts/sitrep_ci_main.sh`, `.agent/scripts/tests/test_sitrep_ci_main.sh`
- [x] S1 `--all`: the workflow list is read with `--all`, so the 500 cap counts disabled ones; the stub mirrors gh (cut to the limit, then without `--all` only active ones). Test: 499 active and 1 disabled is unknown — same files
- [x] S2 overall limit: the whole check is bounded at 60 seconds (`SITREP_CI_DEADLINE`); each gh call gets the smaller of its 30 seconds and what is left; a workflow not read by then is `ci_main_unknown=<w>: gh could not list its runs: the check's limit of <n> seconds ran out`. Test: six workflows, slow run lists, a 2-second limit: all six named, done within 5 seconds — same files
- [x] S3 no `ci_main=` line: step 6's block prints `ci_main=unknown (the check did not run)` when the script gives no `ci_main=` line (missing, or a usage refusal); step 6's rule and step 8's template make that, and a state step 6 does not name, the one "could not be read" line. Test: `test_sitrep_checks.sh` runs step 6 with the script removed: the line is there, the other facts kept, exit 0 — `.claude/skills/sitrep/SKILL.md`, `.agent/scripts/tests/test_sitrep_checks.sh`, pins in `test_skill_paths.sh`
- [x] S4 one workflow's exception: `Workflow.judge` wraps `evaluate`; an unexpected exception makes that workflow `its runs could not be judged (<exception>)` and keeps the others' lines and the branch line; the verdict's date is computed inside it, so the red and green lines use strings only. Test: a run dated year 1 under a western time zone (OverflowError) beside another red workflow — script, test
- [x] S5 the "failing since" walk: a run not finished stops the walk with "at least (the run before it has not finished)"; "no passing run among the <n> run(s) of it read" counts the runs not left out; an empty result reads "finished with no result named", both in the walk and as the verdict (not told). Four tests — script, test
- [x] S6 head words: the head is read from `repos/<repo>/branches/<branch>` (`.commit.sha`); a different head reads "<branch>'s head is now another commit", a failed lookup "cannot tell whether <branch>'s head has moved"; the skill's rule and template follow — script, skill, tests and pins
- [x] S7 re-run wording: "is being re-run" only for a run not finished; a finished one whose earlier result cannot be read is "was re-run with no result". Test — script, test
- [x] S8 timing knobs: `SITREP_CI_GH_TIMEOUT` and `SITREP_CI_DEADLINE` take whole seconds above 0 (1 to 9999), else a usage error. Tests: 0, -1, abc, 1.5, and a 0 limit exit 2 — script, test
- [x] S9 the rule's opening: "A run on the default branch can fail after its merge, and no merge waits for that run, so this is where such a failure shows", which holds for every root today; the script header says the same — skill, script

Consequence: `.agent/knowledge/script_reference.md`'s row gains `--all`, the safe printing and the 60-second limit.

Suites run, each on its own from the worktree, on the committed state: `bash .agent/scripts/tests/test_sitrep_ci_main.sh` → "Results: 109 passed, 0 failed"; `bash .agent/scripts/tests/test_sitrep_checks.sh` → "test_sitrep_checks: 304 passed, 0 failed"; `bash .agent/scripts/tests/test_skill_paths.sh` → "test_skill_paths: 266 passed, 0 failed"; `bash .agent/scripts/tests/test_script_tests_hook_scope.sh` (names `test_sitrep_checks.sh`, changed here) → "test_script_tests_hook_scope: 375 passed, 0 failed". Commit hooks other than `validate-script-tests` ran and passed, shellcheck included. The full pre-commit pass and every suite are left to the host. Not pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 13:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent aeed8707021b73b3c, resume 1 of 3)
**Verdict**: approved

**Branch**: feature/issue-550 at `8f7748c4`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Scope: round 2's ten findings and the fix diff since it (d55af3e7, 0f39aa83). Cross-model: skipped (round-3 convergence check, per handoff). Each of the ten is fixed as the Implementation entry says. Checked by hand with a stub gh: a workflow name carrying `\r`, `\n`, `ci_main=green (forged)` and a U+2028, an event and a run link carrying `\r\n ci_main=` text, all stay inside their one line (one `ci_main=` line, red); with a 3-second limit and five slow run lists the red workflow already read is printed and the five unread ones are each a `ci_main_unknown=` line, done in 3 s; a red found before the limit keeps its line when the head lookup runs out (it reads "cannot tell"). Every printed line passes through `done()`/`safe()`; the top-level fallback prints only an exception's type name. Step 6's fallback `ci_main=unknown (the check did not run)` and step 8's "could not be read (<why>). (only when unknown names no workflow, the check did not run, or the state is one step 6 does not name)" agree with the Main's CI rule. Suites: test_sitrep_ci_main.sh 109 passed, test_sitrep_checks.sh 304 passed, test_skill_paths.sh 266 passed.

Ruling asked by the host: the `docs/design.md` change-log row for #550 ("so a red main shows once a merge no longer waits for CI") need not be reworded. It is a dated record of why the change was made, and the reason is true as written: it is conditional and names the owner's decision of 2026-11-30. Round 2's finding was against the skill rule, which hosts read as current behaviour on every root; a change-log row is not read that way.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:54 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the round 3 pre-push review approved with nothing open, and the full pre-commit pass passed on the head to be pushed)
**After**: publish
**Decision**: publish

Host answer under /orchestrator's checkpoint table. Read: the round 3 Local Review (Pre-Push) at bfd561b8 (approved, must-fix 0, suggestions 0, Ship recommended). After it main moved (pull request 609 merged) and the branch conflicted in the docs/design.md change log; main was merged in at ca8205ff, both sides kept, no code change. The host's full pre-commit pass, no SKIP, over the changed files on ca8205ff: every hook passed, the script test suites included, exit 0; the branch is 0 commits behind origin/main. An earlier pass on bfd561b8, before that merge, passed too. Part 1 only is published (a red main shows in the sit-rep); the pull request says Part of #550.

## Integrated Review
**Status**: complete
**When**: 2026-11-30 13:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #619 at `87260f76`
**Sources**: 4 (Local Review (Pre-Push) round 1 @ `aa014c7b` and round 2 @ `acbd81a9`, both stale, every finding closed by the Implementation entries after them; round 3 @ `8f7748c4`, recorded at `bfd561b8`, approved, nothing open; CI rollup). No pull-request review and no conversation comment: automatic Copilot review is off and none was requested, which is not a gap.
**Cross-source confirmations**: 0
**CI**: pending

Coverage of the pushed head. The last approved review (round 3, `8f7748c4`; `bfd561b8` adds only its record) does not formally cover `87260f76`: the merge of main at `ca8205ff` sits between them and brings non-bookkeeping files, so `review_progress.sh sources` keeps no covering entry. Checked by hand instead: every file of the pull request's own diff is byte-identical between `bfd561b8` and the head (`sitrep_ci_main.sh`, its tests, `test_sitrep_checks.sh`, `test_skill_paths.sh`, the sit-rep SKILL.md, plan.md) except `docs/design.md` and `.agent/knowledge/script_reference.md`, where the pull request's own added and removed lines are identical too, save the #550 change-log row's line count, 1329 to 1334, which equals the file's length now (correct). What main brought (worktree scripts and their tests, `test_merge_pr.sh`, issue 585 records) touches no file the new script or the sit-rep step reads; it was reviewed in its own pull request (609). `ca8205ff` to `87260f76` is the publish checkpoint only. The host's full pre-commit pass, script suites included, passed on `ca8205ff`. So the reviews cover the pull request's own changes as pushed; the merged-in main code they did not read, and the cold cross-model read (run-issue step 9a) should read the final diff against current main.

### Findings
- [x] No open findings at this head. (deferred: not a finding: the triage wrote its 'no open findings' statement as an unchecked box; ticked by the host so the loop does not raise a findings checkpoint on it)

### Pull request text (for the host; not a code finding)
Checked against the branch: the six states, the 30- and 60-second limits, the left-out pull-request runs, the safe printing, 109 checks in `test_sitrep_ci_main.sh` (as recorded by the implementation entry, not rerun here), two plan reviews, three pre-push rounds with the reviewers and counts as stated, three merges of main, and `Part of #550` all hold. Wrong or missing:
- Missing: the approach list names the script, the skill and the tests but not the other two files changed, the `docs/design.md` Direction row and change-log row, and the `.agent/knowledge/script_reference.md` row. A design-document change belongs in the summary.
- Wording: "It changes no merge behaviour, no CI configuration and no rule text" while the sit-rep skill gains a Main's CI rule in step 6; "no standing-rule text" says what is meant.
- Precision: "passed on the pushed head" — the pass ran on `ca8205ff`; the pushed head adds only the publish checkpoint record. True in substance; naming `ca8205ff` would be exact.
- Optional: the round 3 approval predates the last merge of main; one line saying the merge changed none of the pull request's own code (only the change-log line count) would let a reader see the reviews still apply.

### False positives

## Local Review
**Status**: complete
**When**: 2026-11-30 13:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #619 at `87260f7`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 0

Cold read: Codex alone was given the title, URL and diff (`cross_model_review.sh --pr 619 --issue 550 --agents codex`; `--issue` was needed because the part-1 body has no closure keyword). The lead did not read earlier review entries, PR comments or the plan. Codex ran to completion (EXIT=0) and returned one finding. The lead checked it against real gh 2.104.0: valid.

### Findings
- [x] (must-fix) A GitHub repository with no workflows reads `unknown`, not `none`. Its sit-rep then shows a Problems line ("CI on <branch>: could not be read (the answer from GitHub did not parse)") for an ordinary root with no CI. Cause: with stdout not a terminal, real `gh workflow list --json` prints nothing and exits 0 when no workflows exist. `json.loads("")` then fails, and the broad `except Exception` turns that into "did not parse", so the `if not active` → `none` branch is unreachable for this case. Evidence: `gh workflow list -R github.com/octocat/linguist --all --limit 500 --json id,name,path,state` gives 0 bytes, rc=0, nothing on stderr; `sitrep_ci_main.sh --repo octocat/linguist` prints `ci_main=unknown (the answer from GitHub did not parse)` / `ci_main_branch=master`. The tests stub `[]`, which real gh never prints, so they miss it. Fix direction is open: treat an empty successful answer as no workflows, or read the list from an API endpoint that returns an empty array. Either way, add a test with gh's real empty output. — `.agent/scripts/sitrep_ci_main.sh:415-428`

## Implementation
**Status**: complete
**When**: 2026-11-30 14:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #619 at `d5f0f5be`
**Addressed**: Local Review at `87260f7` (2026-11-30 13:58 -05:00)
**Commits**: d5f0f5be

### Actions
- [x] (must-fix) A repository with no workflows read `unknown`, not `none`: the workflow list call now reads an empty answer (0 bytes) with exit 0 as an empty list (`gh_json(..., nothing=[])`); a non-zero exit, or text that does not parse, stays unknown. The run lists keep the strict reading. Real check after the fix: `sitrep_ci_main.sh --repo octocat/linguist` prints `ci_main=none (octocat/linguist has no active workflow of its own)`. — `.agent/scripts/sitrep_ci_main.sh:206-215,421-423`

### What the real gh prints for an empty list (gh 2.104.0, read-only, public repositories)
- `gh workflow list -R github.com/<repo> --all --limit 500 --json id,name,path,state`, a repository with no workflows: nothing (0 bytes), exit 0; the same without `--all`. The stub assumed `[]`; it now prints nothing.
- `gh run list -R github.com/<repo> --workflow <id> --branch <no runs> --limit 50 --json ...`: `[]` and a newline, exit 0; the same without `--workflow` on a repository with no runs. The stub already printed this.
- `gh api --hostname github.com repos/<repo>/actions/runs/<id>/attempts/<n>`: a JSON object, exit 0; a missing attempt is a 404 body with exit 1. `gh api ... branches/<branch> --jq .commit.sha`: the 40-character sha, exit 0; a missing branch is 404 with exit 1. Neither gives an empty answer with exit 0, so neither changed.

### Tests (`test_sitrep_ci_main.sh`)
- New: "a repository with no workflows (gh prints nothing, exit 0) is none" — failed before the fix (`ci_main=unknown (the answer from GitHub did not parse)`), passes after; with it, "no workflows: the branch is still named".
- New: "an empty workflow list with a failing exit stays unknown" and "an empty answer for the runs is unknown, not none" (with "and named") hold the honest side of the line; they passed before and after.

### Suites (each run on its own; the full pre-commit pass is left to the host)
- `test_sitrep_ci_main.sh`: Results: 114 passed, 0 failed
- `test_sitrep_checks.sh`: test_sitrep_checks: 304 passed, 0 failed
- `test_skill_paths.sh` (names the script): test_skill_paths: 266 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-11-30 14:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #619 at `f34eafab`
**Depth**: Deep (reason: fix-round re-review classified on the whole diff, +2490 lines; cross-model dispatched)
**Must-fix**: 1 | **Suggestions**: 2

Scope: the fix d5f0f5be (empty workflow list reads none), then the whole pull request through the cross-model reviewers. The fix itself has no finding: `nothing=[]` only on the workflow list (line 424); run lists and attempt lookups still read an empty answer as not parsing; the check is exact (`out == ""`, so a lone newline or whitespace stays unknown). Real gh 2.104.0: octocat/linguist gives 0 bytes, exit 0, and `gh api .../actions/workflows` says total_count 0; a missing repository exits 1 (HTTP 404). gh exits non-zero on API, auth, rate-limit and paging errors, and prints empty with exit 0 only from its no-results path after a successful zero-workflow answer, so a truncated or rate-limited reply cannot read as none, and with zero workflows nothing can be red. GH_FORCE_TTY colours the JSON, which then does not parse: unknown, the safe side. The stub prints nothing for an empty workflow list (as gh) and `[]` for an empty run list (as gh, per the Implementation entry's real check). The new no-workflows case fails on 87260f76's script (113 passed, 1 failed) and passes now; the two other new cases guard the strict side and pass on both. `test_sitrep_ci_main.sh`: Results: 114 passed, 0 failed. shellcheck (workspace venv) clean on both files. The must-fix below is not from this fix: it has been in the script since round 1 and no earlier review read it.

Reviewers: Claude adversarial (fresh sub-agent, the fix diff): no finding. Gemini (EXIT=0): 7 suggestions, 1 kept after filter, 1 merged, 1 false positive (`extract_gh_slug` already applies the slug pattern and rejects . and ..), the rest below threshold or the plan's recorded divergence. Codex (EXIT=0): 1 must-fix, reproduced with the test stub.

### Findings
- [x] (must-fix) A re-run that fails after its first attempt passed backdates the failure: run created Nov 20, attempt 1 passed, attempt 2 failed Nov 30 prints "failing since 2026-11-20 (the first failed run after the last passing one); latest failed run 2026-11-20" (reproduced). Dates are `createdAt` and earlier attempts are never read once the current one has a result; breaks the sit-rep rule "never a start date the runs do not show". Fix direction open (read attempt history, or "since at least" when attempt > 1); add the regression case. — `.agent/scripts/sitrep_ci_main.sh:400-409,474`
- [x] (suggestion) Runs of events that execute on the default branch without being about it (`issues`, `issue_comment`, and similar) count toward the verdict, so a failed comment-bot run shows main red until its next run. — `.agent/scripts/sitrep_ci_main.sh:177`
- [x] (suggestion) SKILL.md says "failing in every run read" where the script says "every finished run read"; the step 8 template has no slot for a result other than `failure` that step 6 says to name in words. — `.claude/skills/sitrep/SKILL.md:1040,1197`

## Implementation
**Status**: complete
**When**: 2026-11-30 14:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a03fc99b80a5793c4, resume 1 of 3)

**PR**: #619 at `236b3811`
**Addressed**: Local Review at `f34eafab` (2026-11-30 14:12 -05:00)
**Commits**: 8b5c2364, 4f637bb9, 236b3811

### Actions
- [x] (must-fix) A re-run's failure was dated by the run's `createdAt`. Each verdict is now dated by the start of the attempt that gave it: the run list's `startedAt` (the current attempt) or the attempts endpoint's `run_started_at` (an earlier attempt). When the first red result in a streak comes from an attempt above 1, the line reads "failing since at least <date> (an earlier attempt of its run was not read)". Green's "latest finished run" uses the same date. — `.agent/scripts/sitrep_ci_main.sh` (`stamp`, `parse_run`, `Workflow.result`, the since walk) (8b5c2364)
- [x] (suggestion) Only `push`, `schedule` and `workflow_dispatch` runs count: they run the pushed commit, or the branch's latest one, as a check of it. Everything else is left out: pull requests, issues and comments, `workflow_run`, `repository_dispatch` and `dynamic`. The rule is named in the header. — `.agent/scripts/sitrep_ci_main.sh:177` (4f637bb9)
- [x] (suggestion) Step 6 and step 8 now say "failing in every finished run read". Step 6 names the new "at least" case and says dates are the failing attempt's. Step 8 has a slot for a result other than `failure`, and its "from" list names only the three counted events. — `.claude/skills/sitrep/SKILL.md` (236b3811)

### What the real gh returned (gh 2.104.0, read-only, public repositories)
- `gh run list --json attempt,createdAt,startedAt,updatedAt,...` on a run with attempt 2: `createdAt` is the first attempt's creation (17:00:46Z) and `startedAt` is attempt 2's start (18:27:37Z).
- `gh api .../actions/runs/<id>/attempts/<n>`: each attempt has its own `run_started_at` and `created_at` (attempt 1: 17:00:46Z; attempt 2: 18:27:37Z / 18:27:40Z), plus `updated_at`.
- The stubs now mirror this. The run list returns only the `--json` fields asked for and carries `startedAt`. Attempt files carry `created_at` and `run_started_at`. The run-list stub in `test_sitrep_checks.sh` (project step 6) gained `startedAt`.

### Tests
- New in `test_sitrep_ci_main.sh`. These failed before the fix (6 FAIL, 115 passed) and pass after:
  - "a re-run that failed after its first attempt passed is dated by the failing attempt, 'at least'" and "and never by the run's creation".
  - "a verdict from an earlier attempt above 1 is dated by that attempt".
  - "a re-run that passed is dated by its attempt".
  - "failed runs of issue_comment, workflow_run and repository_dispatch do not make the branch red".
  - "a workflow whose only runs are left-out events is named, never counted green".
- "a manual run (workflow_dispatch) counts" passed before and after; it guards the new list.
- The judging-break case's planted year-1 date now covers both stamps (`sed .../g`), because dates come from `startedAt` now.
- `test_skill_paths.sh` has three new pins. All three are absent from the previous SKILL.md text.

### Seen on a real repository, not changed
`sitrep_ci_main.sh --repo cli/cli` now prints `ci_main_unknown=Issue Triaging: no finished result among its last 50 runs on trunk`. That workflow runs only on `issues` events, now left out, so its 50-run window fills with runs that do not count. This is the round-1 guarantee as written ("could not tell", never green), but such a repository now gets a Problems line. Left for the host to weigh.

### Suites (each run on its own; the full pre-commit pass is left to the host)
- `test_sitrep_ci_main.sh`: Results: 121 passed, 0 failed
- `test_sitrep_checks.sh`: test_sitrep_checks: 304 passed, 0 failed
- `test_skill_paths.sh`: test_skill_paths: 266 passed, 0 failed

## Implementation
**Status**: complete
**When**: 2026-11-30 14:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a03fc99b80a5793c4, resume 2 of 3)

**PR**: #619 at `c84c0bbb`
**Addressed**: Local Review at `f34eafab` (2026-11-30 14:12 -05:00); the host's direction on the event rule's side effect
**Commits**: c84c0bbb

This entry answers the host's direction on the event rule's side effect. The rule stays. A workflow that only ever runs on left-out events gives no permanent Problems line, and a failed push run can no longer be pushed out of the window by runs of other events.

### Actions
- [x] Each active workflow's runs are listed per counted event: `gh run list --workflow <id> --branch <b> --event <e> --limit 50` for push, schedule and workflow_dispatch. The three lists are merged newest first by creation, the order the API cuts them in. When a list is full, the merge stops at its oldest run, since that event's older runs were not read. Every existing rule applies to the merge unchanged. — `.agent/scripts/sitrep_ci_main.sh` (`Workflow.evaluate`)
- [x] A workflow with no run of a counted event on the branch is not a check of it. It is left out of the verdict, gets no line, and is counted in the first line of green and running: `ci_main=green (2 workflows; latest finished run <date>; 1 more has never run as a check of main)` ("have" for more than one). When every active workflow is of that kind: `ci_main=none (no active workflow has run as a check of main)`. Red and unknown keep "<k> of <n> active workflows", where <n> counts these workflows too. — `.agent/scripts/sitrep_ci_main.sh` (`main`, header)

### What the real gh did with `--event` (gh 2.104.0, read-only, cli/cli)
- GitHub filters it before `--limit` cuts the list. On the Code Scanning workflow, branch trunk, limit 50: unfiltered, the window went back to 2026-11-09. `--event push` returned 50 push runs back to 2026-11-06, and `--event schedule` returned 44 schedule runs back to 2026-02-01.
- An empty list prints `[]` with exit 0. `--event workflow_dispatch` on that workflow, and all three counted events on the Issue Triaging workflow (whose runs are all `issues`), each printed that.
- The stubs mirror this. In `test_sitrep_ci_main.sh` the run list filters by `--event` before `--limit`. In `test_sitrep_checks.sh` the project step-6 stub answers only `--event push` and gives `[]` for the other events.

### Tests (`test_sitrep_ci_main.sh`)
- New: "a failed push run behind 60 issue_comment runs of the same workflow is still red" (with "and named"). Failed against the previous script (it read `unknown`).
- New: "the runs of event push / schedule / workflow_dispatch are listed on their own". Failed against the previous script.
- New: "a full list stops the merge: an older run of another event is not the last passing one". Guards the merge; it passed on the previous script too.
- Changed to the new behaviour: the left-out-only case is now "not a check: counted, never green, no line" (plus a `lacks` for its name). "50 newer pull_request runs do not hide a failed push run: red" replaces the old 50-pull_request "unknown" case. The green and running lines now say "1 more has never run as a check of main", and none says "no active workflow has run as a check of main".
- The malformed-run case now gives its run `"event":"push"`, so the event filter does not drop it. The call-count case expects 9 calls: three run lists per active workflow.
- Run against the previous script, the new suite gave 20 FAIL, 108 passed. With the change it passes.
- Skill text: neither step 6 nor step 8 names the changed states ("never run on", none's wording), so it is unchanged.

### Wall time
- `sitrep_ci_main.sh --repo rolker/agent_workspace`: 3.27 s and 3.0 s, answering `ci_main=green (1 workflow; latest finished run 2026-11-30)`.
- `--repo cli/cli` (17 active workflows, 51 run lists): 11.66 s, inside the 60 s deadline. Its "Issue Triaging" could-not-tell line is gone, and the real red line stays.

### Suites (each run on its own; the full pre-commit pass is left to the host)
- `test_sitrep_ci_main.sh`: Results: 128 passed, 0 failed
- `test_sitrep_checks.sh`: test_sitrep_checks: 304 passed, 0 failed
- `test_skill_paths.sh`: test_skill_paths: 266 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-11-30 14:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #619 at `eeddaddb`
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 2 | **Suggestions**: 1

Scope: the round 2 Local Review at `f34eafab` (recorded 406aff3d; one must-fix, two suggestions) and the fix diff since it: 8b5c2364, 4f637bb9, 236b3811, c84c0bbb, then the host's merge eeddaddb. Cross-model: skipped (round-3 convergence check, per handoff). Claude adversarial: done by the lead on the fix diff, no sub-agent. Static: shellcheck --severity=warning (workspace venv) clean on the script and its test; the embedded Python compiles. Pre-commit and the suites were not run (the host runs them).

Round 2 findings: the verdict run's re-run date is fixed (startedAt / run_started_at, never createdAt; "at least" when the oldest red result comes from an attempt above 1); the event rule and the skill wording are in. The round-1 guarantee after c84c0bbb holds, checked by reading `evaluate` and `main`: any one of the three event lists failing, timing out or not parsing makes the workflow `unknown` (the loop raises before any verdict); a workflow is "not a check" only when all three lists were read and empty; an old red counted run stays red; the merge cut-off keeps every run newer than the edge, and above the edge each list is complete, so the verdict is the newest result in the whole history above it, and no result above it is `unknown`, never green; push runs only on other branches are filtered out by `--branch` server side, so such a workflow is "not a check" by the data. No path found where a red default branch reads green, none or nothing.

Merge eeddaddb: 29 commits from main, 8 files (register_project / register_session_root and their tests, issue 618 records, ADR-0021, docs/manifest/design.md); none is read by `sitrep_ci_main.sh`, its tests, the sit-rep skill or `test_skill_paths.sh`. `docs/design.md` was not touched by the merge; its issue 550 change-log row states 1334 and the file has 1334 lines at eeddaddb: not stale.

The two must-fix were reproduced with the test suite's own gh stub (copied into the session scratchpad; no file in the worktree changed).

### Findings
- [x] (must-fix) The "failing since" walk only checks the attempt of the oldest red result, so a red result from attempt > 1 in the middle of the streak still backdates the start: runs push G (Nov 24, passed), P (Nov 25, attempt 1, failed), Q (created Nov 26, attempt 2 failed Nov 29, attempt 1 not read), V (Nov 28, failed) print "failing since 2026-11-25 (the first failed run after the last passing one)". If Q's attempt 1 passed on Nov 26, the newer commit passed after P, and the date claims more than the runs read show: the round 2 must-fix for runs other than the oldest. Fix direction open (for example: a red result from an attempt above 1 anywhere in the walk stops it with "at least"); add the regression case. — `.agent/scripts/sitrep_ci_main.sh:421-439`
- [x] (must-fix) The script_reference row for `sitrep_ci_main.sh` was not updated for 4f637bb9 and c84c0bbb: it still says each workflow's "last 50 runs on the branch" and "leaves out `dynamic` and pull-request runs" (now: three lists per counted event, only push, schedule and workflow_dispatch counted), "in every run read" (now "every finished run read"), and says nothing of a workflow that is not a check of the branch (left out, counted in the first line) or of none's new meaning. — `.agent/knowledge/script_reference.md:59`
- [x] (suggestion) "failing since at least <date>" can print a date later than the latest failed run, which reads as a contradiction: the same runs with P passed print "failing since at least 2026-11-29 (an earlier attempt of its run was not read); latest failed run 2026-11-28". True (the newest commit has been red since at least then) but weaker than the runs show; the earliest start among the red results read would match the data. — `.agent/scripts/sitrep_ci_main.sh:437-439`

## Implementation
**Status**: complete
**When**: 2026-11-30 14:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a03fc99b80a5793c4, resume 3 of 3)

**PR**: #619 at `e1443caf`
**Addressed**: Local Review at `eeddaddb` (2026-11-30 14:34 -05:00)
**Commits**: 8062a09c, e1443caf

### Actions
- [x] (must-fix) A red result from an attempt above 1 in the middle of the streak backdated the start. "Failing since" is now ONE rule, as the host directed. The special cases, the separate "failing in every finished run read" form among them, are deleted. — `.agent/scripts/sitrep_ci_main.sh` (the since walk in `Workflow.evaluate`, header) (8062a09c)
- [x] (suggestion) "at least" could print a date after the latest failure. The date is now the earliest start among the red results walked, which include the newest, so it is never after "latest failed run". — same change (8062a09c)
- [x] (must-fix) The script_reference row for `sitrep_ci_main.sh` now matches the code. — `.agent/knowledge/script_reference.md:59` (e1443caf)

### The rule as implemented
- Walk back from the newest red result, past cancelled and skipped runs, through the consecutive red results read. A red result from an attempt above 1 is the last one walked, because the attempt before it was not read. The date is the earliest attempt start among the red results walked.
- The line reads "failing since <date> (the first failed run after the last passing one)" only when the walk ended at a passing result it read. Since a re-run ends the walk first, this also means every red result in the streak was a first attempt.
- Otherwise it reads "failing since at least <date> (<one reason>)". The reasons are: no passing run among the runs read; the run before it ended <c>; the run before it could not be read; the run before it has not finished; an earlier attempt of its run was not read.
- "latest failed run <date>" is the newest red result's attempt start.

### One point where the code differs from the direction's wording
The direction says to walk "through the consecutive red results read". Taken literally, the walk would pass a re-run's red result, and on the reviewer's case print "since at least 2026-11-25". If Q's unread attempt 1 passed on Nov 26, that date claims more than the runs read show. So the walk counts that red result and stops there: what lies before it (the earlier attempt) is unread, which is one of the direction's own "at least" cases. That drops precision rather than adding a branch. Both of the reviewer's variants now print "failing since at least 2026-11-28 (an earlier attempt of its run was not read); latest failed run 2026-11-28".

### Tests (`test_sitrep_ci_main.sh`)
- New: the reviewer's two cases. G passed Nov 24; P failed (or passed) Nov 25, attempt 1; Q was created Nov 26, its attempt 2 failed Nov 29, attempt 1 not read; V failed Nov 28. Both failed against the previous script: the first printed "failing since 2026-11-25 (the first failed run …)", the second "since at least 2026-11-29 … latest failed run 2026-11-28".
- New: "a streak of first attempts that ends at a passing run read keeps the plain wording" ("failing since 2026-11-25 (the first failed run after the last passing one); latest failed run 2026-11-28"). It guards the plain form and also passed on the previous script, which already handled this case.
- Changed to the one rule: three cases that expected "failing in every finished run read … (no passing run among the N runs of it read)" now expect "failing since at least <date> (no passing run among the runs read)". The left-out-count case is now "passing pull_request runs are not passing runs read", and one label no longer says "never 'since'".
- Against the previous script, the new suite gave 5 FAIL, 126 passed.
- Skill steps 6 and 8 (`.claude/skills/sitrep/SKILL.md`) state the one rule. In `test_skill_paths.sh`, three pins replace the two "failing in every finished run read" pins; all three are absent from the previous skill text. The pin "never a start date the runs do not show" still holds.
- The reference row now says: three lists per counted event (`--event` push, schedule, workflow_dispatch, filtered by GitHub, merged; a full list stops the merge), other events left out, a workflow that is not a check of the branch gets no line and is counted in the first line of green and running, none means no active workflow has run as a check, dates are the attempt's start, and the one since rule. No suite names that file.

### Suites (each run on its own; the full pre-commit pass is left to the host)
- `test_sitrep_ci_main.sh`: Results: 131 passed, 0 failed
- `test_sitrep_checks.sh`: test_sitrep_checks: 304 passed, 0 failed
- `test_skill_paths.sh`: test_skill_paths: 266 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-11-30 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a21a9d2f57ed85220, resume 1 of 3)
**Verdict**: approved

**PR**: #619 at `ffde6613`
**Depth**: Deep (reason: round 4 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the three round 3 findings (Local Review at `eeddaddb`, recorded f1d29d7b) and the fix diff `git diff f1d29d7b ffde6613 -- . ':!.agent/work-plans'`: 8062a09c (one since-date rule, skill text and pins) and e1443caf (the script reference row). Cross-model: skipped (round-4 convergence check, per handoff). Claude adversarial: done by the lead on the fix diff. Static: shellcheck --severity=warning (workspace venv) clean on the script and its test; the embedded Python compiles. Pre-commit and the suites were not run (the host runs them).

The code change is only the since block of `Workflow.evaluate` (`.agent/scripts/sitrep_ci_main.sh:421-453`); the verdict search, the merge cut-off, and the red, could-not-tell, running, none and not-a-check branches are byte-identical to the round 3 head. The rule as coded: start from the verdict's attempt (an attempt above 1 ends it at once), walk older counted runs past runs with no result, collect each red result's attempt start, stop after a red result from an attempt above 1 (also one reached through result()'s earlier-attempt lookup), and print plain "since" only when the walk stopped at a green result it read; the date is min(starts), and starts holds the verdict's own start, so it is never after "latest failed run".

Checked with the test suite's gh stub, copied into the session scratchpad and removed after:
- round 3 case A (mid-streak re-run red on attempt 2, attempt 1 unread): "failing since at least 2026-11-28 (an earlier attempt of its run was not read); latest failed run 2026-11-28"; no longer backdated.
- round 3 case B (the same with the run before it passed): the same line; the date is no longer after the latest failure.
- a run in the streak whose attempt 2 was cancelled and whose attempt 1 failed (read through the attempts endpoint), then a passing run: plain "failing since 2026-11-26"; correct, attempt 1 has no earlier attempt.
- the same with attempt 3 cancelled and attempt 2 red: "at least", ended there.
- the verdict from attempt 2 while attempt 3 runs: "at least", dated by attempt 2, "it is being re-run".
- an older attempt-1 red run queued until after the newest red: dated by the earlier start, never after the latest failure.
No printed date claims more than the runs read show.

Text against code: the script header (the `<since>` reasons and the "Failing since" paragraph), the skill's step 6 and step 8, and the script reference row (now also the per-event lists, the counted events, not-a-check and none) all state the rule the code implements. No "failing in every finished run read" wording is left outside the work-plan records.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-11-30 14:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #619 at `ffde6613`
**Sources**: 2 (Local Review round 4 @ `ffde6613`, approved, nothing open; CI rollup). No pull-request review and no conversation comment: none was requested (owner, 2026-11-30: the loop's one Copilot request is dropped), which is not a gap. `review_progress.sh sources` at `ffde6613`: no open local finding, no dropped entry, no candidate.
**Cross-source confirmations**: 0
**CI**: pending

Since the first Integrated Review (at `87260f76`): the Codex cold read (1 must-fix: an empty workflow list read as "did not parse"), round 2 with Gemini and Codex (1 must-fix: a re-run backdated the failure's date; 2 suggestions: count only push, schedule and workflow_dispatch runs, skill wording), round 3 (2 must-fix: a re-run in the middle of a streak still backdated the since-date, and the stale script reference row; 1 suggestion: an "at least" date after the latest failure). Every one is ticked and closed by the Implementation entries after it (d5f0f5be; 8b5c2364, 4f637bb9, 236b3811, c84c0bbb on the host's direction; 8062a09c, e1443caf). Round 4 read that fix diff and found nothing. The host's merge of main (eeddaddb) sits before round 3 and round 4, both of which read it; the local commit after `ffde6613` (9d2c17a9) adds only the round 4 record.

### Findings
No open findings at this head (plain text, not a box: nothing to act on).

### Pull request text (for the host; not a code finding)
The body was written at `87260f76` and is stale in four places: the approach list (pull-request runs only, no per-event lists, no since rule, no attempt dating, no not-a-check rule), the test count (109; the last suite run recorded is 131), the Review section (stops at round 3 and the first triage; main merged three times, now four; the "approval before the last merge" line no longer applies, round 4 approved after it) and the pre-commit line (names `ca8205ff`; the host's pass on the current head is running). Replacement text is in the hand-back.

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-11-30 14:47 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner's answer in the dialog, to "How should pull request 619 be merged?": "Merge now, skip CI wait (Recommended)". The option read: "Merge at once on the strength of the reviews and the green local pass; the CI wait is skipped for this merge on your word, as for pull request 609. CI still runs on main afterwards. Undo: revert the merge commit on main." So merge_pr.sh is run with --no-wait on his word for this merge.

The dialog showed: what part 1 does (a read-only sit-rep check of CI on the default branch; no merge behaviour or CI configuration changed); before publishing, two plan reviews and three code review rounds with Gemini and Codex in the first two, 5 must-fix found and fixed; after publishing, a Codex cold read and three more rounds, 4 must-fix found and fixed with tests, the last round approved with nothing open and triage with nothing open (Integrated Review at d8e58fad, Reviews-read none); the host's full pre-commit pass on ffde6613, the reviewed head: every hook and suite passed, exit 0; CI on the pushed head: 3 jobs passed, 7 running; main 22 commits ahead of the last merge of main into the branch, touching no file this change reads, GitHub reporting the pull request mergeable; Codex ran three times, Gemini three times, Copilot not requested on his word of 2026-11-30. The cold read ran for this pull request, so step 9a has nothing to route; no review is on the pull request.

Part 1 of 3: the pull request says Part of #550, so the issue stays open. Part 2 starts with a fresh run and a plan checkpoint answered revise, carrying the second plan review's findings 1 to 6 and the owner's answers of 2026-11-30 to P1 (a trial merge with main before the pre-merge local pass: yes), P2 (the manifest tool's test suite runs locally before a merge when the branch touches the tool: yes) and P3 (under the manifest work's lighter level a pull request that changes no code gets no cross-model read, every day: yes).

## Checkpoint
**Status**: complete
**When**: 2026-12-01 09:48 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan was reviewed "ready for Part 1" only, and the owner answered P1, P2 and P3 after that review, so the plan is not the one to implement for Part 2)
**After**: plan
**Decision**: revise

Host answer under /orchestrator's checkpoint table, at the plan checkpoint raised after the merge of pull request 619 (part 1 of 3: the sit-rep line for a failing default branch). The issue is still open because that pull request said Part of #550; parts 2 and 3 are not delivered.

Read: the second Plan Review (verdict scope "ready for Part 1"; Part 2 not ready, findings 1 to 6), and the merge checkpoint of 2026-11-30 14:47, which carries the owner's answers of 2026-11-30:

- P1, a trial merge with main (not pushed) before the pre-merge local pass: yes.
- P2, the manifest tool's test suite runs locally before a merge when the branch touches the tool: yes.
- P3, under the manifest work's lighter level a pull request that changes no code gets no cross-model read, every day: yes.

The revision carries these and the second plan review's findings 1 to 6 into Part 2 (finding 4: if Part 2 is split, loop text first, script second). The owner's earlier answers (A, O1 to O4, Q2) stand as recorded in the checkpoint of 2026-11-30 12:34.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 09:53 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-550/plan.md` at `7d9dc50a`

Revision for Part 2 after the second plan review (findings 1 to 6) and the owner's P1 to P3 of 2026-11-30. Part 1 marked delivered (pull request 619). Part 2 split: 2a loop text (re-run before the merge question on the branch trial-merged with main, Q2's removal of the Copilot request, `**CI**: none`, standing rules), then 2b `merge_pr.sh` (workspace kind, review SHA fallback `HEAD_REVIEWED`, test classes incl. settle cases ci-7/8/13, nw-1, helper parametrising). Manifest suite runs at pre-merge on the tested tree's own code (import guard, tool needs, 15+ min background). Manifest no-code cold-read clause kept every day. Line numbers re-read against today's files; only run-issue, design.md, test_merge_pr.sh, test_skill_paths.sh, script_reference.md and onboard-project drifted. Mechanism choices D1 to D6 listed in Open Questions for veto.

## Plan Review
**Status**: complete
**When**: 2026-12-01 10:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #550 — Revisit CI so it keeps catching defects without stalling merges
**Plan**: `.agent/work-plans/issue-550/plan.md` at `7d9dc50a`
**Branch**: `feature/issue-550`

Third review on the timeline, of the Part 2 and Part 3 revision. The owner's answers (A, O1 to O4, Q2, P1 to P3) are taken as his decisions; O2 is reported on separately below and is not judged. Repository: rolker/agent_workspace. The issue body was not re-read: the Issue Review and the two earlier plan reviews on this timeline cover it.

**Verdict scope** (for routing):
- **2a (loop text): ready to implement**, with findings 1 and 2 carried into the implement handoff as binding directions. Both are mechanism within P1 and D3; neither needs a plan revision or an owner question. 2a is independent of how O2 ends.
- **2b (`merge_pr.sh`, tests, ADRs): hold until the owner settles O2.** If O2 stands as recorded, 2b is ready with directions 3 and 7. If O2 changes, 2.1, 2.2 and the kind-scoped text are re-planned (see "What O2 reopens").
- **Part 3 (workflow triggers): ready as planned**, after 2b is merged and pulled on every machine. It does not depend on O2.

Checked against this worktree: `merge_pr.sh` (kind derivation 455-545, `_ci_wt` 1020-1037, Step 2 1676-1737, the wait and hold 1957-2206, `gh pr merge --merge` at 2253), `run-issue/SKILL.md` steps 4 (Hook rule, 502-524), 7, 8, 9, 9a, 10 and 11, `address-findings/SKILL.md` step 2 and lines 190-263, `host_standing_rules.md` rows 25, 27, 32, 36 and 48 and the manifest section (lines 51-67), `triage-reviews/SKILL.md` 55 and 428-442, `review_progress.sh` cold-read, `dispatch_phase.sh` 84, 624 and 1171-1175 (routing of `address` at `merge` and `findings`), `_bookkeeping.sh --review` (exit 0/1/3), `.pre-commit-config.yaml` and the two branch-reading hooks, the venv's `pre_commit/commands/run.py`, `tools/repos-manifest` (src layout, `helpers.py:16`, `test_fetch_git.py:339-344`), `Makefile:207`, `validate.yml`, `design.md`, `roadmap.md:82`, the ADR-0004 and ADR-0005 rows, and the cited test lines in `test_merge_pr_gate.sh`, `test_merge_pr.sh`, `test_merge_pr_skill.sh`, `test_dispatch_phase.sh:963` and `test_skill_paths.sh:915`. Every line number the plan cites was found where it says.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Split into 2a then 2b, loop text first, in the order the second review asked for (finding 4). 2a changes no script behaviour. The items that are edited twice (step 9's CI paragraphs and the Hook-rule row) are named. |
| Issue alignment | Good | All six of the second review's findings are resolved. 1: trial merge planned (P1) and the reversed reason withdrawn in Open Questions. 2: `PYTHONPATH` set to the tested tree, import guard, tool needs, skips reported as skipped, run in the background. 3: the no-code clause is kept every day (P3). 4: loop text first. 5: ci-2b, ci-9, the settle cases ci-7/8/13, nw-1 and the helper parametrising (`ci_wt` line 200 and `checkruns_path` line 202, both verified). 6: `HEAD_REVIEWED` fallback, and the `Full pass:` line. The owner's answers are carried faithfully; Q2 lands first, in 2a, as he asked to see. Serves, as checked: README "Quality of the work" ("A safeguard has to earn its cost", README line 37), roadmap Path 3, `docs/design.md#rules` and `docs/design.md#merge-gate`; both anchors resolve. |
| File targeting | Good | Complete, apart from the two texts in finding 3. |
| Consequences | Needs work | The pass is not re-checked on the owner's merge answer (finding 1). The `Full pass:` line cannot express every case its rule reads (finding 2). Two stale texts are missing (finding 3). |
| Principle alignment | Good | "Ask about what matters": the cost table is honest, apart from finding 1's race window. "Test what breaks": the planned integration case already exists (finding 4). "Enforce what matters, as simply as possible": the import guard relies on a reader (finding 5). |
| ADR compliance | Good | ADR-0005 and the ADR-0004 row are amended on O4, and the note names the override of ADR-0008 and ADR-0013. ADR-0013: no new entry type or field (the pass line goes in a Checkpoint body). ADR-0017: design edits are in each part. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences] must-fix, 2a (2.3), as an implement direction.** The pre-merge pass is not re-checked on the owner's merge answer. 2.3 runs it before the `merge` checkpoint is presented, and on a `findings` checkpoint answered `merge`. He may answer hours later, and main moves in the meantime (at pull request 619's merge, main was 22 commits ahead). D3's rule ("main moved since the last pass, run again") is never applied at that point. So the cost table's "A race ... (seconds to minutes)" understates the window: in the ordinary case it lasts until he answers. Step 11 already re-fetches reviews on his merge answer for the same reason. Resolution: apply 2.3's re-run check at step 11 on the merge answer too. It costs nothing when nothing changed and main has not moved, and one pass otherwise. Also say what a failure after his merge answer does, on both paths: the host records `address`, which supersedes his `merge`, and the hand-back says so. Square that with the manifest rule's "`merge`: his answer alone, every answer". Then correct the table's race sentence.
2. **[Consequences] should-fix, 2a (2.3), as an implement direction.** The `Full pass:` line cannot express every case the re-run rule reads. The `, main already contained` form records no main sha, so "the recorded main sha is not the current `origin/main` tip" cannot be evaluated against it. Step 7's pass runs on the branch head with no trial merge, so when main is not contained there, neither form fits. At `rounds` answered `publish`, the pass also ends in a `rounds` checkpoint, which 2.3 does not name. Resolution: always record the main sha the pass ran against, and how (`trial-merged with main <sha>`, `contains main <sha>`, or `main <sha> not merged in`). A recorded pass then counts only when it was trial-merged with, or contains, the current `origin/main` tip. Write the line into whichever checkpoint ends the pass (`publish`, `rounds`, `merge` or `findings`).
3. **[Consequences] should-fix, 2a and 2b.** Two texts go false and are not listed. (a) `address-findings/SKILL.md` lines 260-263 end "... and `merge_pr.sh` waits for it". 2.4 rewords those lines in 2a for the full pass only, and the when-CI-runs part is Part 3's, but the clause "waits for it" goes false with 2b for a workspace pull request: add it to 2b. (b) `review_progress.sh` header comment line 777 says "the host requests Copilot, or dispatches the cold read, at most once per pull request". That goes false with Q2: add it to 2a. Also name `docs/design.md` line 944 (`--no-wait` among the merge gate's relaxing flags) in 2b's design edits, not only through the consequences row's grep.
4. **[Principle: Test what breaks] suggestion, 2a.** The planned `ci_checks: []` case already exists: `test_triage_reviews_integration.sh` lines 119-133 feed `"ci_checks": []` to `sources` (issue 452). The `**CI**` value is written by the triage agent from skill text, and no script computes or checks it (no `all-pass` outside tests). Replace the new integration case with a `test_skill_paths.sh` pin on the four-value vocabulary line and the "an empty list is not a pass" sentence, which is what fails if the text regresses.
5. **[Principle: Enforce what matters, as simply as possible] suggestion, 2a (2.5).** The import guard prints a path for the host to compare. Make it fail on its own, for example `python -c 'import os,sys,repos_manifest; sys.exit(not repos_manifest.__file__.startswith(os.environ["PYTHONPATH"]+"/"))'`, so the `&&` chain stops before `pytest` on a wrong import. Otherwise the guard covers the suite: the tests import in-process (`helpers.py:16`), and the one subprocess (`test_fetch_git.py:339-344`) takes its `PYTHONPATH` from the imported module.
6. **[Consequences] direction, 2a (2.3, D2).** The trial merge in a detached worktree holds up. `pre-commit run --files` neither stashes nor checks unmerged paths during an uncommitted merge (`pre_commit/commands/run.py` 344-347). The always-run hooks that read the branch (`verify-issue-branch`, `check-branch-updates`) return 0 on a detached head. `check-merge-conflict` then scans for markers, which is wanted. Missing is one sentence on a session that dies before `git worktree remove`: a detached worktree stays registered under the scratchpad. Remove a leftover at the next pass, or run `git worktree prune` once the directory is gone.
7. **[Consequences] direction, 2b (2.1 item 1, D6).** The `HEAD_REVIEWED` fallback is right when this run committed and the walk could not complete. With no local worktree, though (`_ci_wt` empty, `merge_pr.sh` 1025-1037), the record commit is made in a checkout the walk cannot use, and today the review SHA there is `HEAD_NOW` from `gh` (lines 1713-1714). `HEAD_REVIEWED` is older: it can miss a review running on a host push that `gh` had not yet shown (#323), which releases the hold silently instead of holding loudly. Prefer `HEAD_NOW` when `_RUN_COMMITTED_SHAS` is empty, and fall back to `HEAD_REVIEWED` only when this run committed. Add that case to the workspace twins.

Note for the host, not a plan finding: the owner's A, O1 to O4 and Q2 are recorded in the `## Checkpoint` of 2026-11-30 12:12. The 12:34 one is the host's proceed. The 2026-12-01 09:48 checkpoint cites 12:34.

### What O2 reopens (for the host; O2 is not judged here)

O2 is "workspace only: a project keeps its own CI and may require a check before merging".

- **Depends on O2.** All of 2b's split by kind: 2.1, where `WORKTREE_TYPE == workspace` takes the new path and project and package pull requests keep the whole wait; D5, `--no-wait` refused for workspace pull requests only; D6. Also 2.2: about 35 verdict cases are moved to a project sandbox, with `ci_wt` and `checkruns_path` parametrised. If no merge waits, those cases are deleted, not moved, and the parametrising is not needed. Then the text scoped by kind: run-issue steps 9 to 11, the scoping sentence in triage-reviews, standing-rules rows 25 and 27, the design's merge gate and skill-worktree bullet, the roadmap wording "A workspace merge", ADR-0004's "(a project may still require it before)", ADR-0005's "in front of a workspace merge", and `script_reference.md`.
- **Also depends on O2 in 2a, as a scope only.** The pre-merge pass is "for a workspace issue", like step 7's. A project issue has no host full pass at all today (run-issue step 4: "a project pass commits with every hook, and the host runs no full pass for it"). If project merges stopped waiting, nothing local would stand in for their CI. That needs a design of its own, for example from `project_setting.sh` build and test commands, not a text edit.
- **Independent of O2.** All of 2a's text (Q2's removal, the re-run, `**CI**: none`, the standing-rules rows) is true while every CI wait still stands, so 2a can be implemented and merged now, however O2 ends. Part 1 (`sitrep_ci_main.sh` reads any root's `pr_source`) and Part 3 (the workspace's own workflow) do not depend on O2 either.

### Principles and the workspace-only split (input for the owner)

- **In tension with "Put each thing at the level it applies to"** ("Code and knowledge go at the widest level where they hold"). The goal served, "a safeguard ... that makes the user wait for nothing is lightened or removed", holds for project merges as much as for workspace ones, and project issues are the loop's main use. Kept to the workspace, the benefit lands on the smaller case.
- **In tension with "Only what's needed" and "Enforce what matters, as simply as possible".** `merge_pr.sh` keeps both regimes, `--no-wait` means different things by kind, and about 35 test cases are moved and kept rather than removed.
- **Serves "Light touch on projects" (README) and "Enforce what matters" in its second sentence** ("Put the check in a project only if that project has chosen to carry it"). A project's CI is its own choice, and the workspace does not override it. There is precedent: the merge gate already enforces on workspace pull requests and only reports on project ones (design, Merge gate).
- **A fact either way.** A required status check in a project's branch protection is enforced by GitHub itself: `gh pr merge` is refused while it is pending or failing, whether or not `merge_pr.sh` waits. So the part of O2's reason about a project that requires a check holds without a workspace wait. A workspace-wide no-wait would change only projects whose CI is advisory, and those would then need the local stand-in from the previous section. (GitHub's refusal is general knowledge, not tested in this repository.)

### Summary

The revision resolves the second review's six findings and carries P1 to P3 faithfully, and every line it cites was verified. 2a is ready, provided the re-run check also runs on his merge answer and the pass line always records the main sha. Both are directions, with no owner question needed. 2b should wait for O2. If O2 stands, 2b is ready with directions 3 and 7. Part 3 is ready after 2b.

### Recommended Actions

- [ ] 2a implement handoff: findings 1 and 2 as binding directions; 3(b), 4, 5 and 6 as directions.
- [ ] 2b: do not start until the owner settles O2. If it stands, carry 3(a), 3's design line 944, and 7 into the handoff.
- [ ] Correct the cost table's race sentence in the 2a pull request and the checkpoint text (finding 1).

## Checkpoint
**Status**: complete
**When**: 2026-12-01 10:02 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's verdict is ready, with 2a ready to implement and its findings carried as directions; nothing in 2a needs the owner)
**After**: plan
**Decision**: proceed

Host answer under /orchestrator's checkpoint table. Read: the Plan Review at 61430324 of the plan at 7d9dc50a. Its verdict scope: 2a (the loop text) ready to implement, findings 1 and 2 binding directions for the handoff; 2b (merge_pr.sh, its tests, the ADRs) held until the owner settles O2; Part 3 ready as planned, after 2b.

This proceed covers 2a only. The implement handoff names 2a as the whole of this pull request and carries findings 1, 2, 3 (its 2a share), 4 and 6 as directions.

O2 is open again. The owner, 2026-12-01: "Is the ci wait stop only for workspace merges? That goes against one of the principles." and "The principle about how parts that can apply to both the workspace and projects are common and behave the same. Is that a principle that still in the design but not implemented?" The host answered with the README goal "The workspace is improved with the same process and standards used on projects" and the principle "Put each thing at the level it applies to", and asked him whether the goal is that merges behave the same in both, with the wait chosen per root. No answer yet. 2b is not started until he answers.

Correction to the checkpoint of 2026-12-01 09:48: the owner's answers A, O1 to O4 and Q2 are in the checkpoint of 2026-11-30 12:12, not 12:34.

Decisions listed to the owner for veto: D1 to D6 from the plan's Open Questions; the plan review started while his O2 question was open; 2a implemented while it is open.

## Implementation
**Status**: complete
**When**: 2026-12-01 10:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-550 at `d8a1d67a`

Part 2a only (the loop text); text only, no script behaviour changes, `merge_pr.sh` and its tests, the ADRs and `validate.yml` untouched, and nothing written presumes how O2 ends. Three commits:

- `635c50d7` Q2, the loop's Copilot request goes: run-issue step 9 loses the wait after the loop's own request (900 s, 1800 s, could-not-review routing), keeps the merge script's hold on a review check-run someone requested by hand and the owner-only `--allow-pending-review`; step 9a is "The cold read" (old item 2 deleted, the cold read renumbered item 2); standing rules rows 36 and 48, the manifest Step 9a bullet and the paragraph below (P3 quoted, "every day"); triage-reviews, audit-project, onboard-project, review-code, the `review_progress.sh` cold-read comment (plan review finding 3, its 2a share), the design's Independent review bullet and the merge gate's "one the loop or a person requested".
- `3e4c71b5` O1, P1, P2, the full pass again before the merge question (run-issue step 9, new section): at `checkpoint:merge` and again at every `action=merge` (finding 1); the `Full pass:` line always records the main SHA in one of three forms, written into whichever checkpoint ends the pass (finding 2); stands only for the same head by `_bookkeeping.sh --review` exit 0 and the current `origin/main`, and carries the manifest count when the branch touches the tool; the trial merge in a detached worktree under the scratchpad, a leftover removed first and `git worktree prune` for a gone folder (finding 6); a conflict is a failure; the manifest suite behind an import guard that exits non-zero on its own (finding 5). A failure before the question is the host's `address`; after his merge answer it goes back to him with the failure quoted, and a merge answer to that dialog stands. The race is stated as "the pass's own minutes and `merge_pr.sh`'s run", not seconds (finding 1). Steps 4, 7 (the previous-result rule names `merge` and `findings`) and 11, address-findings step 2 (also `merge` and `findings`), the `dispatch_phase.sh` handoff and header, standing rules Hook-rule row (his O1, P1, P2 words) and manifest `merge` bullet, the orchestrator table, the design bullet and change-log row.
- `d8a1d67a` `**CI**: none`: triage-reviews' vocabulary and an empty `ci_checks` is never a pass (`pending` when the fetch warned), run-issue step 9, the `fetch_pr_reviews.sh` header. Pinned in `test_skill_paths.sh`, not a new integration case (finding 4: the `ci_checks: []` case exists).

Files disagreed with the plan in one place: `/orchestrator`'s checkpoint table gives every `merge` answer to the owner, so the plan's host `address` at `merge` for a failed pass needed a narrow exception there (and in the manifest `merge` bullet); added, only before the dialog is shown. Row 48 keeps "and CI read the fix" beside the new pass (still true in 2a).

Suites, each run on its own: test_skill_paths.sh: 277 passed, 0 failed (also 269/0 and 276/0 at the two intermediate commits); test_dispatch_phase.sh: 244 passed, 0 failed; test_address_findings.sh: 24 passed, 0 failed; test_issue_review_entry.sh: 6 passed, 0 failed; test_package_issue_loop.sh: 228 passed, 0 failed; test_plan_correlation.sh: 18 passed, 0 failed; test_records_write_gate.sh: 68 passed, 0 failed; test_review_code_convergence.sh: 54 passed, 0 failed; test_ros2_colcon.sh: Results: 1617 passed, 0 failed, 0 skipped; test_triage_reviews_integration.sh: 70 passed, 0 failed; test_user_tier_guard.sh: 64 passed, 0 failed. The full pass was left to the host.

Manifest suite timing (plan 2.5 asks for a measured number): run on this worktree's code with the guard (the guard exited 0 here and 1 with a wrong `PYTHONPATH`); stopped after about 10 minutes at about 18%, with other suites sharing the machine for part of it. Not measured to completion; it may take well over the 15 minutes the plan assumed. The skill text cites CI's 12 to 13 minutes and says to run it in the background.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 10:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-550 at `ea1eb22d`
**Base**: origin/main
**Depth**: Standard (reason: governance files changed: host_standing_rules.md and seven skills; 16 files outside the records)
**Must-fix**: 4 | **Suggestions**: 9
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

Part 2a, the loop text only, code head `d8a1d67a`. Static: shellcheck (pre-commit hook) passed on the 6 changed scripts; test_skill_paths.sh 277 passed, 0 failed. `merge_pr.sh`, its tests, the ADRs and `.github/workflows` are untouched. No sentence in the diff states or presumes that the CI wait is removed, for workspace pull requests or any others. On the implementer's four choices: (1) the orchestrator's `address` at `merge`, before the dialog only: sound, row 22 routes it and pr_start does not arm on it; (2) "and CI read the fix" kept: true while CI waits; (3) "in a row" reset by `merge`: sound, apart from S4; (4) step 4's "no second full pass" removed: correct, and no stale copy remains except M4.

Cross-model: Gemini ran (4 must-fix claimed: G1 and G2 kept, as M2 and S2; G3 downgraded to S1; G4 dismissed: `git worktree remove` accepts a missing folder since git 2.20 (not run here; the test needed a delete)). Codex ran (1 must-fix, confirmed: M1). Claude adversarial ran (M4, S4, S5, S6). Dismissed: Gemini's realpath point (`__file__` keeps the `PYTHONPATH` spelling given) and its `ci_checks: []` test point (plan review finding 4 replaced that test with pins).

### Findings
- [x] (must-fix) The trial merge is left uncommitted (`--no-commit`), so HEAD is still the branch tip and suites that read HEAD test the unmerged code while the line says "trial-merged" (`test_fresh_clone_no_project.sh:56` exports with `git archive HEAD`); commit the merge in the detached throw-away worktree, or say which suites it cannot cover (Codex) — `.claude/skills/run-issue/SKILL.md:1128`
- [x] (must-fix) Under the manifest-work rule, the case "full-pass fix, no second round" also catches the fix for a failure of the pass before the merge question. The host then runs step 7's pass (no trial merge, no manifest suite), it passes, and the host writes `**After**: publish`/`**Decision**: publish`, which resets step 7's "in a row". A failure that persists is then answered `address` by the host forever and never reaches the owner (Gemini; Claude adversarial) — `.agent/knowledge/host_standing_rules.md:56`, `.claude/skills/run-issue/SKILL.md:860-867`
- [x] (must-fix) A failure that shows only on the trial-merged tree and is not a conflict leaves the fix pass on the unmerged worktree. Its own suites pass there, and only a conflict tells it to merge `origin/main`. The fix pass cannot reproduce or verify the failure, so the loop spends a round and goes to the owner (lead) — `.claude/skills/address-findings/SKILL.md:109-113`, `.claude/skills/run-issue/SKILL.md:1176-1184`
- [x] (must-fix) The `run_script_tests.sh` row still says the host runs the full pass "once per pull request, ... at the publish checkpoint before the push", contrary to step 9's second pass (lead; Claude adversarial) — `.agent/knowledge/script_reference.md:61`
- [x] (suggestion) `origin/main` is read three times (merge, diff, the record's main SHA), and parallel hosts fetch it meanwhile. Pin the SHA once after the fetch and use it for all three, or the record can name a main that was never tested (Gemini) — `.claude/skills/run-issue/SKILL.md:1087-1128`
- [x] (suggestion) When the owner answers `merge` at a pre-question second failure (his dialog, failure quoted), `action=merge` runs the pass again and asks him a second time. Only an answer to the after-merge dialog is exempt (Gemini) — `.claude/skills/run-issue/SKILL.md:1186-1191,1384-1391`
- [x] (suggestion) `$(git rev-parse HEAD)` in the stands check names no directory. Write `git -C <worktree> rev-parse HEAD` (Gemini) — `.claude/skills/run-issue/SKILL.md:1100-1102`
- [x] (suggestion) A `merge` answer that quotes a failure and then does not land still resets "in a row". Say that it does not (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:862-867`
- [x] (suggestion) Step 7's "It fails" says the fix routes to `review-code --branch` and `publish` again. That holds only before publish; after a failure at the merge question it is the PR-mode review, then triage, then `checkpoint:merge` (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:846-848`
- [x] (suggestion) `**CI**: none` gets no re-check in step 9's CI bullet, which names only `pending`; and a Copilot check-run requested by hand is not kept out of triage's CI value, so `none` cannot be written then (Claude adversarial; Gemini) — `.claude/skills/run-issue/SKILL.md:1021-1022`, `.claude/skills/triage-reviews/SKILL.md:444`
- [x] (suggestion) The manifest suite's cost cites CI's 12 to 13 minutes. The implementation's own run reached about 18% in about 10 minutes, and plan 2.5 asked for a measured number. The owner accepted "10 minutes or more", so show him the measured cost (lead) — `.claude/skills/run-issue/SKILL.md:1170-1173`
- [x] (suggestion) `merge_pr.sh`'s header still says a running review check-run is "one the loop requested (run-issue step 9a)". The file is 2b's, so carry this into 2b's header edit (lead) — `.agent/scripts/merge_pr.sh:150-151` (deferred: merge_pr.sh is Part 2b's file; carry the header edit into Part 2b)
- [x] (suggestion) Stale "once" wording elsewhere: the hook-rule comment in test_skill_paths.sh ("the host runs the full pass once"), and the dated digest note "the review loop asks Copilot once per pull request" (mark it superseded 2026-11-30, or leave it as history) (lead; Claude adversarial) — `.agent/scripts/tests/test_skill_paths.sh:888`, `.agent/knowledge/inspiration_ros2_agent_workspace_digest.md:877`

## Implementation
**Status**: complete
**When**: 2026-12-01 10:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-550 at `6013ced9`
**Addressed**: Local Review (Pre-Push) at `ea1eb22d` (2026-12-01 10:24 -05:00)
**Commits**: bb1b0722, 8d4e8b54, 5c83d843, e22177d0, 794d80cd, a51ab344, 2e2d2073, eb9bb8a8, 272110ec, 3904cc73, 4165649f, 6013ced9

Part 2a round-1 fixes; text only. `merge_pr.sh`, its tests, the ADRs and `.github/workflows` untouched; nothing written states or presumes that the CI wait is removed for any kind of pull request.

### Actions
- [x] M1 the trial merge is committed (`git merge --no-ff --no-edit <main sha>` on the detached head, host's agent identity via `$WS_ROOT/.agent/scripts/set_git_identity_env.sh`, never pushed, gc'd after the worktree goes), so `HEAD` there is the merged tree; `<head sha>` stays the branch head; no hook runs on it (only the `pre-commit` hook type is installed), so no `--no-verify` (bb1b0722, 8d4e8b54: the first form used a relative path that test_skill_paths.sh's workspace-relative check refused) — `.claude/skills/run-issue/SKILL.md` step 9
- [x] M2 + S4 "in a row" for the pass before the merge question is read from the `merge`/`findings` entries alone, so a `publish` or `rounds` entry between (the manifest rule's host `publish` after a full-pass fix) does not reset it; a `merge` answer resets only once that merge landed; same in the orchestrator's cap sentence and the manifest bullet (5c83d843) — run-issue step 7 and step 9, `orchestrator/SKILL.md`, `host_standing_rules.md` manifest section
- [x] M3 a non-conflict failure seen on the trial merge: the entry carries `Full pass: failed on <head sha>, trial-merged with main <main sha>`; the handoff has the fix pass merge `origin/main` into the branch first (own commit), reproduce with the quoted suite or hook, then fix; stale review as for a conflict (e22177d0) — run-issue step 9, `address-findings/SKILL.md` step 2
- [x] M4 the `run_script_tests.sh` row names the pass before the merge question too; a negative pin on "once per pull request, with no SKIP" (794d80cd) — `.agent/knowledge/script_reference.md:61`
- [x] S1 `<main sha>` read once after the fetch and used for the merge, the file list (`<main sha>...HEAD`) and the line (a51ab344) — run-issue step 9
- [x] S2 a merge answer to any dialog that quoted a full-pass failure stands; the pass does not run again at `action=merge` (eb9bb8a8) — run-issue steps 9 and 11
- [x] S3 `git -C <worktree> rev-parse HEAD` (2e2d2073) — run-issue step 9
- [x] S5 step 7 "It fails" names the post-publish route (PR-mode review, triage, `checkpoint:merge`) (272110ec) — run-issue step 7
- [x] S6 `**CI**: none` re-read from the merge re-fetch's `ci_checks`; triage leaves a review check-run out of the CI value (3904cc73) — run-issue step 9, `triage-reviews/SKILL.md`
- [x] S7 no unmeasured number: the one partial run (2026-12-01, shared machine, about 18% in about 10 minutes) and "well over CI's 12 to 13 minutes"; the first full run is the measurement (4165649f) — run-issue step 9
- [x] S8 `merge_pr.sh` header — `.agent/scripts/merge_pr.sh:150-151` (deferred: merge_pr.sh is Part 2b's file; carry the header edit into Part 2b)
- [x] S9 suite comment names both host passes; the dated digest note kept and marked superseded 2026-11-30 (6013ced9) — `test_skill_paths.sh`, `inspiration_ros2_agent_workspace_digest.md:877`

### Mechanism choices (for the owner's veto)
- M1: commit the trial merge (not "say which suites it cannot cover"), with the host's agent identity; the commit is left unreachable for gc.
- M2: pre-merge "in a row" reads only `merge`/`findings` entries; no change to which pass the manifest rule's full-pass fix runs.
- S4: a `merge` answer resets only once its merge landed, judged by the same pull request still being open.
- M3: the fix pass always merges main first when the failed pass ran on a trial merge (no attempt on the unmerged branch first); a new `Full pass: failed on ...` line form records it (the stands check greps `passed` only).
- S6: a `copilot-pull-request-reviewer` check-run is left out of triage's CI value.

### Suites
Each run on its own: test_skill_paths.sh: 287 passed, 0 failed; test_checkpoint_269.sh: 43 passed, 0 failed; test_package_issue_loop.sh: 228 passed, 0 failed; test_dispatch_phase.sh: 244 passed, 0 failed (the last three read the changed skill and knowledge files). No script changed. The full pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 10:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a3487873bd11d85d0, resume 1 of 3)
**Verdict**: changes-requested

**Branch**: feature/issue-550 at `96e42740`
**Base**: origin/main
**Depth**: Standard (reason: governance files changed: host_standing_rules.md and seven skills; whole-diff classification, fix round)
**Must-fix**: 2 | **Suggestions**: 8
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 4), not rising — fix and ship rather than another full round

Round 2. It reviews the fix pass at code head `6013ced9` (12 commits) for the round-1 review at `1fda1947`, and the whole diff again. The branch contains the current origin/main. test_skill_paths.sh: 287 passed, 0 failed. Untouched, as required: `merge_pr.sh`, its tests, `docs/decisions` and `.github/workflows` (empty diff stat). No sentence states or presumes that the CI wait is removed, for workspace pull requests or any others.

Round-1 must-fix:
- M1 is closed: the trial merge is committed on a detached head and never pushed, and `<head sha>` stays the branch head. `<main sha>...HEAD` is still the branch's own files, because the merge-base of `<main sha>` and the merge commit is `<main sha>`. Only the `pre-commit` hook is installed (checked in the common git dir), so `git merge` runs no hook.
- M2 is closed: a host `address` entry is the previous result for the next pass before the question, so a second failure always reaches the owner, never a first one.
- M3 is closed, apart from MF2 below.
- M4 is closed.

On the fix pass's own mechanism choices:
- The new `Full pass: failed on` form is read by nothing that greps `passed`. The stands check greps `^Full pass: passed on ` only, and nothing else in the repository parses the lines.
- S4's "still open" test is computable but not spelled out (see S4 below).
- S6 is consistent between triage-reviews and run-issue step 9, apart from MF1.
- The new pins grep wording. The `--no-commit` and "once per pull request" absence pins do what their titles say.

Cross-model and fresh adversarial reviewers:
- Gemini ran, 4 must-fix claimed. MF1 and MF2 were kept. Its "step 7 sees the older publish" claim was downgraded to S7: the definition counts merge and findings entries as ends of a pass whichever pass reads them, and the misreading costs at most one host `address`. Its orchestrator `findings` row claim was downgraded to S8. Dismissed: realpath and namespace-package (`repos_manifest/__init__.py` exists, and `__file__` keeps the `PYTHONPATH` spelling); the follow-up issue opened early (the bullet already says "just before `merge_pr.sh`", after the pass); the roadmap exemption (deliberately the merge gate's rule); and the `ci_checks: []` test (plan review finding 4).
- Codex ran: one must-fix claimed, downgraded to S1 (a mechanism for the owner's veto; CI still waits in 2a), and one suggestion (S2).
- The fresh Claude adversarial reviewer found no must-fix: S3, S4, S5, S6, and it confirmed MF1.

### Findings
- [x] (must-fix) The re-fetch check after `**CI**: none` reads `ci_checks` but not the fetch's `Warning: Failed to fetch CI check-runs`, so a failed fetch is shown in the merge dialog as "no CI". Treat that warning as `pending`, as triage does (Gemini; Claude adversarial) — `.claude/skills/run-issue/SKILL.md:1040-1044`
- [x] (must-fix) A failure of the manifest suite handed to the fix pass, "reproduce it with the quoted suite", gives no `PYTHONPATH` or guard. From the worktree, a plain `pytest` imports the main checkout's editable install and passes silently. Point the fix pass at step 9's guarded command (Gemini) — `.claude/skills/address-findings/SKILL.md:108-118`, `.claude/skills/run-issue/SKILL.md:1186-1190`
- [x] (suggestion) A merge answer to a dialog that quoted a full-pass failure skips the pass at `action=merge` even when main moved since: a resumed run hours later merges a main nobody tested. Tie the waiver to the head and main SHAs it saw, or list the choice for the owner's veto (Codex) — `.claude/skills/run-issue/SKILL.md:1095-1099`
- [x] (suggestion) The fix pass merges the moving `origin/main` and not the `<main sha>` the failure line records, so a parallel fetch can hand it a different tree. Merge the recorded SHA (Codex) — `.claude/skills/run-issue/SKILL.md:1186-1188`, `.claude/skills/address-findings/SKILL.md:112-117`
- [x] (suggestion) If sourcing the identity script fails, the `&&` chain stops before the merge. Say whether that counts as a failed pass, and remove the trial worktree on that path too (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:1161-1163`
- [x] (suggestion) "Still open" is not spelled out. Name `gh pr view <M> --json state,mergedAt` and the closed-unmerged case. Name `merge-refused` as an entry that can carry the `Full pass:` line held from a pass at `action=merge` (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:866-872,1112-1116`
- [x] (suggestion) The previous result for the pass before the question is read across the whole timeline, so a failure from a pull request closed unmerged makes the replacement's first failure look like a second. Scope the read to `pr_start.py`'s pull-request start (Gemini; Claude adversarial) — `.claude/skills/run-issue/SKILL.md:875-883`
- [x] (suggestion) Only the non-conflict trial failure writes a greppable `Full pass: failed on` line. Writing it on every failure record, the owner's included, would let a resumed host read "in a row" without parsing prose (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:1110-1116`
- [x] (suggestion) Under the manifest rule, a step-7 pass run after a pre-merge fix could be read as seeing only `publish`/`rounds` entries. Say that merge and findings entries count for every pass. That pass is also spent again at `checkpoint:merge`, where step 7's line never stands for a manifest branch (Gemini) — `.agent/knowledge/host_standing_rules.md:56`, `.claude/skills/run-issue/SKILL.md:853-863`
- [x] (suggestion) The orchestrator's `findings` row lets the host answer `address` unconditionally, while run-issue gives the owner a findings dialog re-shown after his merge answer failed the pass. Add the same exception the `merge` row has (Gemini) — `.claude/skills/orchestrator/SKILL.md:78`

## Implementation
**Status**: complete
**When**: 2026-12-01 10:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a94206864e3457050, resume 1 of 3)

**Branch**: feature/issue-550 at `306fed53`
**Addressed**: Local Review (Pre-Push) at `96e42740` (2026-12-01 10:43 -05:00)
**Commits**: 64c3d713, 7f98f0e1, 017cf1c0, e904a3ca, 61c45a28, ba7ae20a, 306fed53

Part 2a round-2 fixes; text only. `merge_pr.sh`, its tests, the ADRs and `.github/workflows` untouched; nothing states or presumes the CI wait is removed for any kind of pull request.

### Actions
- [x] MF1 the `**CI**: none` re-check reads the fetch's stderr too: `Warning: Failed to fetch CI check-runs` is CI not known, treated as `pending`, never no CI; pinned (64c3d713) — `.claude/skills/run-issue/SKILL.md` step 9
- [x] MF2 a manifest suite failure is reproduced with step 9's guarded command (`PYTHONPATH` and import guard), never a plain `pytest`; pinned in both skills (7f98f0e1) — run-issue step 9, `address-findings/SKILL.md` step 2
- [x] S2 the fix pass merges the failure line's `<main sha>` after `git fetch origin main`, never the moving `origin/main` (7f98f0e1, same sentences as MF2)
- [x] S6 every failure record carries `Full pass: failed on <head sha>, <form>`, owner's answers and conflicts included (017cf1c0) — run-issue step 9
- [x] S1 a merge answer over a quoted failure stands only while that line's head and main pass the stands test; otherwise the pass runs again (017cf1c0) — run-issue steps 9 and 11
- [x] S3 a failed identity script: no pass ran, nothing passed, no branch failure recorded; trial worktree removed, merge made again, else told to the owner (e904a3ca) — run-issue step 9
- [x] S4 "still open" is `gh pr view <M> --json state,mergedAt` reading `OPEN`; `merge-refused` carries the `Full pass:` line and counts as a pass end (61c45a28) — run-issue steps 7 and 9
- [x] S5 the pre-merge "in a row" reads only this pull request's entries (`**When**` not before `gh pr view <M> --json createdAt`), so an earlier pull request's failure, merged or closed unmerged, does not count; orchestrator sentence aligned (61c45a28) — run-issue step 7, `orchestrator/SKILL.md`
- [x] S7 every pass reads the merge/findings entries (61c45a28); under the manifest rule the fix for a failed pre-merge pass is checked by that pass (trial merge, manifest suite), which then stands at `checkpoint:merge`; manifest bullet only, no rule row or quoted words changed (ba7ae20a) — `host_standing_rules.md:56`, run-issue step 7
- [x] S8 orchestrator `findings` row: host `address` for a failed pass only before the dialog; every answer to a dialog quoting a full-pass failure is the owner's (306fed53) — `orchestrator/SKILL.md:78`

### Mechanism choices (for the owner's veto)
- S5: "this pull request" is judged by the entry's `**When**` against the pull request's `createdAt`, not by `pr_start.py` (which draws no boundary at a pull request closed unmerged).
- S7: after a pre-merge fix under the manifest rule, a later pre-merge failure still goes to the owner even when that re-run passed in between (only `merge`/`findings`/`merge-refused` entries reset it): conservative, may reach him once early.
- S3: an identity failure is a host setup problem, not answered `address`.

### Suites
Each run on its own: test_skill_paths.sh: 287 passed, 0 failed; test_checkpoint_269.sh: 43 passed, 0 failed; test_package_issue_loop.sh: 228 passed, 0 failed; test_dispatch_phase.sh: 244 passed, 0 failed. No script changed. The full pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 10:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a3487873bd11d85d0, resume 2 of 3)
**Verdict**: changes-requested

**Branch**: feature/issue-550 at `2e9f326e`
**Base**: origin/main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 1 | **Suggestions**: 5
**Round**: 3 | **Ship**: recommended — round 3: 1 mechanical must-fix (prev 2), not rising — fix and ship rather than another full round

A narrow convergence check of the round-2 findings and the fix diff `96e42740..306fed53`. Cross-model: skipped (round-3 convergence check, per handoff). A fresh Claude adversarial read ran on the fix diff: F1 kept as the must-fix, F2 to F4 as suggestions. test_skill_paths.sh: 287 passed, 0 failed. Untouched, as required: `merge_pr.sh`, its tests, `docs/decisions` and `.github/workflows`. No sentence presumes the CI wait is removed.

Round-2 findings:
- MF1 and MF2 are closed.
- S1 to S8 are addressed. On S1: the waiver uses the stands test, which passes a record-only head move (`_bookkeeping.sh --review` exits 0), so a progress entry does not void his answer; only a change to code or main reruns the pass. But see the must-fix below.
- On the pins: the count is unchanged because the fix added fragments to existing `has` calls, and each `has` passes or fails as one check. Checked by mutation: in a copy under the session scratchpad, removing the MF1 sentence from run-issue and the MF2 wording from address-findings made those two checks fail (284 passed, 3 failed; the third failure was the copy not being a git repository).

The fix pass's own choices:
- S5: the `createdAt` scope covers only the pass before the merge question, which always has a pull request. Step 7's pass is not scoped (see the F2 suggestion).
- S7: conservative. At worst the owner is asked once early; there is no loop.
- S3: sound.

### Findings
- [x] (must-fix) The owner's waiver of a failed pass "stands" only when its `Full pass: failed on` line passes the stands test, and that test requires the manifest suite's count on a manifest branch. A failed line has no count when the guard failed or the suite never ran, so on such a branch every `merge` answer reruns the pass, fails, and asks him again: a loop. Say that the count condition does not apply to a failed line, and give its own grep (`^Full pass: failed on `) (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:1094-1100,1133-1145`
- [x] (suggestion) "Every pass, step 7's included, reads all of these", but the `createdAt` scope is written only for the pass before the merge question. A failure from a pull request of this issue that was closed unmerged therefore makes step 7's first failure on a new pull request look like a second one. With no pull request, no merge or findings entry should count (Claude adversarial) — `.claude/skills/run-issue/SKILL.md:858-867`
- [x] (suggestion) Under the manifest rule, the host's `publish` that carries a passed line from the pass before the merge question does not reset an earlier failure, so a later first failure at `checkpoint:merge` goes to the owner. This is conservative, and the fix pass listed it for veto (Claude adversarial) — `.agent/knowledge/host_standing_rules.md:56`, `.claude/skills/run-issue/SKILL.md:884-890` (deferred: conservative on purpose: it only sends a failure to the owner one round early; listed for his veto)
- [x] (suggestion) A conflict entry now also carries `failed on …, trial-merged with main <main sha>`, so address-findings step 2 gives a conflict two rules (merge `origin/main`, or merge the recorded SHA). Make the conflict case use the recorded SHA too (Claude adversarial) — `.claude/skills/address-findings/SKILL.md:108-123`
- [x] (suggestion) The orchestrator's `findings` row "`address`, but for a full pass that failed only before the dialog was shown" can be read as restricting the host's `address` for review findings. Also, no pass runs before a `findings` dialog (step 9 "When" names only `checkpoint:merge`), so that clause never applies (lead) — `.claude/skills/orchestrator/SKILL.md:78`

## Checkpoint
**Status**: complete
**When**: 2026-12-01 10:54 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 3 left one must-fix open, and a must-fix is not published past; first host address at rounds for this pull request)
**After**: rounds
**Decision**: address

Host answer under /orchestrator's checkpoint table. Read: the round 3 Local Review (Pre-Push) at 1c216c70 (narrow convergence check, no cross-model reviewers; ship line "round 3: 1 mechanical must-fix (prev 2), not rising"). Must-fix counts by round: 4, 2, 1.

Open: F1 (must-fix), the owner's waiver of a failed pass only holds while the `Full pass: failed on` line passes the stands test, which on a manifest branch needs a suite count a failed line can lack, so each of his merge answers would rerun the pass and ask him again without end (run-issue/SKILL.md 1094-1100, 1133-1145). Suggestions F2 (step 7's "in a row" not scoped before a pull request exists), F3 (under the manifest rule a host publish with a passed line does not reset an earlier failure; conservative), F4 (a conflict entry matches two address-findings rules), F5 (the orchestrator's findings-row exception is ambiguous).

The fix pass fixes F1, F2, F4 and F5. F3 is left as it is and deferred: it only sends a failure to the owner one round early, and is listed for his veto.

The full pre-commit pass is not run now: it runs once publish is the chosen answer.

## Implementation
**Status**: complete
**When**: 2026-12-01 10:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a94206864e3457050, resume 2 of 3)

**Branch**: feature/issue-550 at `94ff400e`
**Addressed**: Local Review (Pre-Push) at `2e9f326e` (2026-12-01 10:53 -05:00)
**Commits**: 9d5040d0, 9a55b20b, 7edee44f, 94ff400e

Part 2a round-3 fixes; text only. `merge_pr.sh`, its tests, the ADRs, workflows and every script's behaviour untouched; nothing presumes the CI wait is removed.

### Actions
- [x] F1 his waiver over a failed pass checks only the head and main parts of the stands test, with no manifest count condition, and the failed line has its own grep (`^Full pass: failed on `); pinned (9d5040d0) — `.claude/skills/run-issue/SKILL.md` step 9
- [x] F2 step 7's pass reads "in a row" from `pr_start.py`'s pull-request start (step 13); that boundary follows a `merge` answer only, so a pull request closed unmerged draws none and the reading is conservative (owner asked one round early), said in the text; pinned (9a55b20b) — run-issue step 7
- [x] F3 manifest-rule publish does not reset an earlier pre-merge failure — `host_standing_rules.md:56` (deferred: conservative on purpose: it only sends a failure to the owner one round early; listed for his veto)
- [x] F4 one rule: whenever the entry says `trial-merged with main <main sha>`, conflict or not, the fix merges that recorded SHA first; run-issue's conflict sentence matches (7edee44f) — `address-findings/SKILL.md` step 2, run-issue step 9
- [x] F5 no pass runs before a `findings` dialog, so the host-column exception is removed; the owner column keeps every answer to a `findings` dialog shown again after his merge answer failed the pass (94ff400e) — `orchestrator/SKILL.md:78`

### Mechanism choices (for the owner's veto)
- F2: no script change; a pull request closed unmerged still counts toward "in a row" for step 7's pass.

### Suites
Each run on its own: test_skill_paths.sh: 287 passed, 0 failed; test_checkpoint_269.sh: 43 passed, 0 failed; test_package_issue_loop.sh: 228 passed, 0 failed; test_dispatch_phase.sh: 244 passed, 0 failed. No script changed. The full pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 10:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a3487873bd11d85d0, resume 3 of 3)
**Verdict**: approved

**Branch**: feature/issue-550 at `9a85037a`
**Base**: origin/main
**Depth**: Standard (reason: round 4 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 4 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Narrow convergence check of round 3's F1 to F5 and the fix diff `2e9f326e..94ff400e`. Cross-model: skipped (round-4 convergence check, per handoff). The adversarial read was done by the lead, on the 27 changed lines only. test_skill_paths.sh: 287 passed, 0 failed. Untouched: `merge_pr.sh`, its tests, `docs/decisions`, `.github/workflows`. No sentence presumes the CI wait is removed.

- F1 is closed. The waiver reads `^Full pass: failed on ` and tests only the head and main parts, with no manifest-count condition, so on a manifest branch too his merge answer stands while the head and main are unchanged (records-only moves pass `_bookkeeping.sh --review`). The new fragments sit in an existing `has` call, which fails when any fragment is missing (checked from `has()` in the test's source; no copy made).
- F2 is closed. It is true of `pr_start.py`: only a `**Decision**: merge` at `merge` or `findings` arms the boundary, so a pull request closed unmerged draws none. The new text says so, and step 13's "Where a pull request ends" exists.
- F3 was deferred by the host (conservative, listed for the owner's veto). It is not counted.
- F4 is closed. Address-findings and run-issue step 9 now give one rule: merge the recorded `<main sha>`, a conflict included. Neither file still says to merge `origin/main` into the branch.
- F5 is closed. The `findings` row gives the host `address` and the owner every answer to a findings dialog shown again after a failed pass on his merge answer. That matches run-issue step 9, where no pass runs before a `findings` dialog.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-01 11:16 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the full pass failed; the owner's 2026-11-13 rule sends a failure back as findings)
**After**: publish
**Decision**: address

The round 4 pre-push review approved with nothing open (9834095f). The host's full pre-commit pass on that head, main at cf023119 already contained, failed in one hook; every other hook passed and no hook rewrote a file.

Failing hook: validate-script-tests (exit code 2). 53 of 54 suites passed. The failing lines:

```
--- run_script_tests: test_plugin_manifest.sh FAILED, left files in its TMPDIR, in 1s (50 of 54 done)
test_plugin_manifest: 12 passed, 0 failed
run_script_tests: FAILED at test_plugin_manifest.sh (suite 23 of 54) after 1s — it left 1 entry behind in TMPDIR (/tmp/run-script-tests.TQ0az8/tmp/test_plugin_manifest.sh):
/tmp/run-script-tests.TQ0az8/tmp/test_plugin_manifest.sh/claude-1000
run_script_tests: 1 of 54 suites failed in 316s: test_plugin_manifest.sh
```

Not caused by this branch: the same runner on the main checkout at 3638065d, unchanged, fails the same way ("run_script_tests: 1 of 54 suites failed in 318s: test_plugin_manifest.sh"). The suite's twelve assertions pass; its last one runs `claude plugin validate .` (claude 2.1.333 on this machine), and the entry left behind is named `claude-<uid>`. This branch changes neither the suite nor the plugin files; the suite is in scope because skill text changed. CI has no claude CLI, so it skips that assertion and does not see this.

The fix goes through the loop on this branch, since every full pass on a machine with the claude CLI fails until it is fixed: the suite must not leave that entry behind; the runner's leak check is not weakened.

The previous full-pass result was a pass (the publish checkpoint of 2026-11-30 13:54), so this is not a second failure in a row.

## Implementation
**Status**: complete
**When**: 2026-12-01 11:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a94206864e3457050, resume 3 of 3)

**Branch**: feature/issue-550 at `a201a31a`
**Addressed**: host full pass at 9a85037a (Checkpoint 2026-12-01 11:16 -05:00)
**Commits**: a201a31a

Cause confirmed: `claude plugin validate .` (claude 2.1.333) creates a `claude-1000` directory under `$TMPDIR` and leaves it; run with `TMPDIR` set to an empty scratch directory, it left exactly `claude-1000` there. Same failure on unchanged main, so not caused by this branch.

### Actions
- [x] host full pass: `test_plugin_manifest.sh` left `claude-1000` in its TMPDIR (hook `validate-script-tests`, exit 2) — the `claude plugin validate` call now runs with `TMPDIR` set to a `mktemp -d` directory of the suite's own, removed by an EXIT trap (the suite had none); the assertion is unchanged and the runner's leak check untouched; robust when the CLI creates nothing — `.agent/scripts/tests/test_plugin_manifest.sh:131-138`

### Suites
Through the runner, `bash .agent/scripts/tests/run_script_tests.sh -j 1 --files .agent/scripts/tests/test_plugin_manifest.sh` (before the fix: "FAILED at test_plugin_manifest.sh ... it left 1 entry behind in TMPDIR"): after it, test_plugin_manifest: 12 passed, 0 failed; "run_script_tests: all 5 suites passed in 65s (scoped run, 5 of 59)". The runner itself was not touched, so test_run_script_tests.sh was not run. The full pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 11:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-550 at `cb0f9f5c`
**Base**: origin/main
**Depth**: Standard (reason: round 5 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 5 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: commit `a201a31a` only (test_plugin_manifest.sh gives `claude plugin validate` its own `mktemp -d` TMPDIR, removed by an EXIT trap). Cross-model: skipped (round-5 convergence check, per handoff). Checked: the trap removes only the quoted `mktemp -d` path, set before the trap under `set -u`; the suite has no other trap and sources nothing; exit status is unchanged (probe: EXIT trap after a failing last command keeps rc=1); with claude hidden from PATH the assertion is skipped, 11 passed, rc 0, nothing left in TMPDIR; the assertion and the runner's leak check are unchanged (runner not in the diff). Runner run `-j 1 --files test_plugin_manifest.sh`: all 5 scoped suites passed, no leak.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-01 11:20 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the round 5 pre-push review approved with nothing open, and the full pre-commit pass passed on the head to be pushed)
**After**: publish
**Decision**: publish

Full pass: passed on ed5b0adf, contains main cf023119

Host answer under /orchestrator's checkpoint table. Read: the round 5 Local Review (Pre-Push) at ed5b0adf (approved, no findings; it reviewed the one commit a201a31a that fixes the suite the earlier full pass failed on). The full pre-commit pass, every hook with no SKIP, over the branch's changed files: every hook passed, exit 0, no file rewritten. origin/main was fetched after the pass and is still cf023119, which the branch contains.

Rounds of this pull request: round 1 (Gemini and Codex) 4 must-fix; round 2 (Gemini and Codex) 2 must-fix; round 3 (convergence) 1 must-fix; round 4 (convergence) approved; a failed full pass (a suite that fails on unchanged main too); round 5 (convergence, the suite fix only) approved.

Deferred, not fixed in this pull request: round 1's S8 (a comment in merge_pr.sh still says the loop requests Copilot; merge_pr.sh is Part 2b's file) and round 3's F3 (under the manifest rule a host publish with a passed line does not reset an earlier failure; conservative, listed for the owner's veto).

Correction: the checkpoint above stamped 2026-12-01 11:16 was written at about 11:08; the stamp was the host's mistake. The order of entries in this file is the true order.

This pull request is Part 2a only (the loop text) and says Part of #550. Part 2b is not planned: the owner's answer of 2026-12-01 replaces O2 and is recorded as a restart before 2b.

## Integrated Review
**Status**: complete
**When**: 2026-12-01 11:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #639 at `11b20205`
**Sources**: 2 (Local Review (Pre-Push) round 5 @ `cb0f9f5c`, recorded at `ed5b0adf`, approved, nothing open, covering `11b20205` via bookkeeping (the diff `cb0f9f5c..11b20205` is this issue's `progress.md` only); CI rollup). Rounds 1 to 4 (@ `ea1eb22d`, `96e42740`, `2e9f326e`, `9a85037a`) are earlier rounds: every finding is ticked and closed by the Implementation entries after them, round 4 approved, and round 5 approved the one fix for the host's failed full pass. No pull-request review and no conversation comment: no Copilot review was requested (owner, 2026-11-30), which is not a gap. `review_progress.sh sources` at `11b20205`: no open local finding, no dropped entry, no GitHub comment, no candidate.
**Cross-source confirmations**: 0
**CI**: pending

Part 2a of issue 550 (the loop text); the reviews of pull request 619, an earlier part, are not this pull request's. CI at the fetch: 10 check-runs on the head, 2 concluded success (Validate Documentation, twice), 8 not concluded (Lint (pre-commit), Validate Adapter Contract, repos-manifest tests on Python 3.10 and 3.14, each twice). The branch contains `origin/main` `cf023119`, unchanged since the host's full pass (`Full pass: passed on ed5b0adf, contains main cf023119`).

### Findings
- [x] (suggestion, Local Review (Pre-Push) round 1 S8) `merge_pr.sh`'s header comment still says a running review check-run is "one the loop requested (run-issue step 9a)" — `.agent/scripts/merge_pr.sh:150-151` (deferred: host decision in the Checkpoint entries of 2026-12-01; merge_pr.sh is Part 2b's file and the header edit goes there; a comment only, no behaviour, so not a defect that must not merge)
- [x] (suggestion, Local Review (Pre-Push) round 3 F3) under the manifest rule, a host `publish` carrying a passed line does not reset an earlier pre-merge failure — `.agent/knowledge/host_standing_rules.md:56` (deferred: host decision in the Checkpoint entries of 2026-12-01; conservative on purpose, it only sends a failure to the owner one round early, never loops; listed for his veto)

No open findings at this head (plain text, not a box: nothing to act on).

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-01 11:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #639 at `11b20205`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2

Codex ran (EXIT=0, about 1 minute, 11-line findings file, 2 findings). Lead judgment: both confirmed against the text at `11b20205`. Codex's must-fix is lowered to a suggestion: a `git merge` that fails without a conflict (e.g. commit signing, not configured on this machine) exits non-zero with git's own error, so the host is not misled silently, and the ordinary path (clean merge or conflict) is covered; the text still never says the pass runs only after the merge command exited 0.

### Findings
- [ ] (suggestion) Trial merge: say the pass runs, and `trial-merged with` is recorded, only when `git merge` exited 0; any other non-zero exit without unmerged files (e.g. a signing failure) is an operational failure: remove the trial worktree and report it, as for the identity script (Codex) — `.claude/skills/run-issue/SKILL.md:1188`
- [ ] (suggestion) Leftover cleanup force-removes every registered worktree ending `/trial-merge-issue-<N>`, including one in another session's scratchpad that may still be running a background suite; limit it to this session's path, or check the earlier runner has stopped (Codex) — `.claude/skills/run-issue/SKILL.md:1175`

## Integrated Review
**Status**: complete
**When**: 2026-12-01 11:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a3285ad3ab30d0c1a, resume 1 of 3)
**Reviews-read**: none

**PR**: #639 at `11b20205`
**Sources**: 3 (Local Review (Pre-Push) round 5 @ `cb0f9f5c`, approved, nothing open, covering `11b20205` via bookkeeping; Local Review (Codex cold read) @ `11b20205`, approved, 2 suggestions; CI rollup). No pull-request review and no conversation comment at the second fetch; no Copilot review was requested (owner, 2026-11-30), which is not a gap. `review_progress.sh sources` at `11b20205`: the cold read's 2 open boxes, no dropped entry, no candidate.
**Cross-source confirmations**: 0
**CI**: pending

Second triage, after the cold read. CI at the fetch (11:25): 10 check-runs on the head; 4 concluded success (Validate Documentation and Validate Adapter Contract, each twice), 6 not concluded (Lint (pre-commit), repos-manifest tests on Python 3.10 and 3.14, each twice). None failed.

Cold read, judged against `.claude/skills/run-issue/SKILL.md` at `11b20205`:
- Trial merge exit status (Codex: must-fix; lead: suggestion): valid, kept as a suggestion. The text handles the conflict ("no pass runs") and a failed identity script, but not a `git merge` that exits non-zero without unmerged files; a host that went on would run the pass on the unmerged tip and record `trial-merged with main <sha>`, a line the stands check then accepts. Not must-fix: on this machine no such cause is in reach (`commit.gpgsign` unset; the worktree is fresh, so no untracked file blocks the merge; `<main sha>` was just fetched), git prints its error and exits non-zero in the host's own command, and `merge_pr.sh` still gates the merge on CI.
- Leftover cleanup removes any `/trial-merge-issue-<N>`: false positive, below.

### Findings
- [x] (suggestion, Local Review (Codex cold read) @ `11b20205`) Trial merge: say the pass runs, and `trial-merged with` is recorded, only when `git merge` exited 0; a non-zero exit with no unmerged files is an operational failure handled as the identity script's is (remove the trial worktree, no pass, nothing recorded as passed or as a branch failure; say so to the owner when it cannot be fixed) — `.claude/skills/run-issue/SKILL.md:1188-1205`
- [x] (suggestion, Local Review (Pre-Push) round 1 S8) `merge_pr.sh`'s header comment still says a running review check-run is "one the loop requested (run-issue step 9a)" — `.agent/scripts/merge_pr.sh:150-151` (deferred: host decision in the Checkpoint entries of 2026-12-01; merge_pr.sh is Part 2b's file and the header edit goes there; a comment only, no behaviour)
- [x] (suggestion, Local Review (Pre-Push) round 3 F3) under the manifest rule, a host `publish` carrying a passed line does not reset an earlier pre-merge failure — `.agent/knowledge/host_standing_rules.md:56` (deferred: host decision in the Checkpoint entries of 2026-12-01; conservative on purpose, it only sends a failure to the owner one round early, never loops; listed for his veto)
- [x] (suggestion, Local Review (Codex cold read) @ `11b20205`) Leftover cleanup force-removes every registered worktree ending `/trial-merge-issue-<N>`, another session's included — `.claude/skills/run-issue/SKILL.md:1175-1179` (false positive: see the False positives section; ticked so the loop does not raise it)

### False positives
- (Local Review (Codex cold read)) The leftover cleanup can force-remove another session's live trial worktree for the same issue — a trial worktree is registered in this checkout's git directory, so only a session on this machine driving issue `<N>` makes one, and only the host makes one, at step 9's pass. A live second driver of the same issue is out of contract ("One driver per issue", ADR-0014 and run-issue's section of that name). The remaining case is a leftover whose run was cut off: its pass result has no reader, since the loop records a pass only in the run that made it, so removing it, even with an orphaned suite still running in it, discards nothing the loop would use; that is the cleanup's purpose. A workspace issue and a project issue with the same number live in different repositories' worktree lists and cannot collide.

## Checkpoint
**Status**: complete
**When**: 2026-12-01 11:26 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (one valid suggestion is open and its fix is a few sentences; a review with open findings is sent back for fixes, merging past it is the owner's answer only)
**After**: findings
**Decision**: address

Host answer under /orchestrator's checkpoint table. Read: the Integrated Review at b75c1c76 (pull request 639, head 11b20205; CI pending, 4 of 10 check-runs passed, none failed; Reviews-read none).

Open: one suggestion from Codex's cold read, judged valid by triage: the trial-merge text should say the pass runs, and `trial-merged with` is recorded, only when `git merge` exited 0; any other non-zero exit without unmerged files (a signing failure, for one) is an operational failure: the trial worktree is removed and it is reported, as for the identity script (`.claude/skills/run-issue/SKILL.md:1188`). Codex called it must-fix; the lead reviewer and triage lowered it to a suggestion.

The cold read's second suggestion (the leftover cleanup removing another session's trial worktree) was judged a false positive by triage: two live drivers of one issue are against ADR-0014, and a cut-off run's leftover has no result anyone reads.

## Implementation
**Status**: complete
**When**: 2026-12-01 11:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #639 at `ce454843`
**Addressed**: Integrated Review at `11b20205` (2026-12-01 11:25 -05:00)
**Commits**: ce454843

### Actions
- [x] Trial merge: the `git merge` now has three stated outcomes. Exit 0: the pass runs on the merged tree, and only then may the record say `trial-merged with`. Non-zero with unmerged files: a conflict, as before. Non-zero with no unmerged files (a signing failure, for one): an operational failure, no pass, no `Full pass:` line, trial worktree removed, handled as the identity script's failure. The command block already joins with `&&`, so no block change. The removal sentence now names the operational failure too. New pin in `test_skill_paths.sh`, the conflict pin updated to the new wording — `.claude/skills/run-issue/SKILL.md:1207-1229`

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 288 passed, 0 failed`
- Full pre-commit pass and the other suites left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-01 11:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #639 at `4850dbdf`
**Depth**: Deep (reason: fix-round re-review, round 2 of this pull request; whole diff 2190 lines across 20 files, skill files included)
**Must-fix**: 1 | **Suggestions**: 5

Scope: the fix `git diff 11b20205 ce454843` against the cold read's open suggestion (trial merge exit status), within the whole pull request at the Deep tier. Specialists: static (`test_skill_paths.sh`: 288 passed, 0 failed; shellcheck not installed, so not run), governance and plan drift (the fix stays in step 9's planned text, with its pin added; no consequence missing), Claude adversarial (fresh sub-agent), cross-model: Gemini ran (EXIT=0, 13 findings), Codex ran (EXIT=0, 1 finding).

The cold read's finding is closed in substance: the three outcomes are stated, the `&&` chain matches them, an operational failure writes no `Full pass:` line, so it never reaches `address-findings` and step 11 merges nothing on it, and the new pin matches the new sentences (each pinned string appears once). One sentence of the fix contradicts the record rule, below.

Judged and dropped: Gemini's worktree-cleanup order (probe: `git worktree remove --force` on a registered worktree whose folder is gone exits 0 and unregisters it); Gemini's `grep | tail -n 1` scope, the import-guard symlink and `None` cases (they fail closed), the `createdAt` minute precision, the EXIT trap in `test_plugin_manifest.sh` (round 5 checked that the suite has no other trap), "reads all of these" against step 9's narrower rule (the general rule followed by an explicit exception), and its follow-on items 12 and 13 (13 is the deferred round 3 F3). Codex's and the adversarial reviewer's leftover-cleanup concurrency point: already a triaged false positive (Integrated Review 2026-12-01 11:25).

### Findings
- [x] (must-fix) "Only this outcome lets the record say `trial-merged with`" contradicts the record rule ("a trial merge that conflicts included (as `trial-merged with`)", line 1148-1149), the failure paragraph's `Full pass: failed on ..., trial-merged with main` (line 1233) and `address-findings` (line 113-114), which rely on a conflict's failed line carrying the `<main sha>`; say a passed line instead, e.g. "Only this outcome lets a `Full pass: passed on` line say `trial-merged with`", and update the pin — `.claude/skills/run-issue/SKILL.md:1212-1213`
- [x] (suggestion) "A failure that is not a conflict but was seen on the trial merge goes back the same way" now follows a third outcome that is also not a conflict yet must not go back; name it a failure of the pass (a hook or suite) — `.claude/skills/run-issue/SKILL.md:1230`
- [x] (suggestion) The record bullet lists the checkpoints that hold a pass's line as `publish`, `rounds`, `merge` or `findings`, leaving out `merge-refused`, which lines 861 and 1154 include (Gemini) — `.claude/skills/run-issue/SKILL.md:1124-1126`
- [x] (suggestion) The operational failure (and the identity-script failure it copies) says "say so to the owner at the checkpoint instead of answering it", but at `action=merge` the owner has already answered and no dialog is up; say: no merge, stop and report to him (adversarial) — `.claude/skills/run-issue/SKILL.md:1203-1205,1226-1228`
- [x] (suggestion) Step 7's pass lists files with the moving `origin/main` while the record rule says the pass's file list uses the one `<main sha>` read, "never `origin/main` again"; scope that claim to step 9 or give step 7 the same SHA (adversarial, Gemini) — `.claude/skills/run-issue/SKILL.md:803,1134-1140`
- [x] (suggestion) A `Warning: Failed to fetch CI check-runs` on the re-fetch is treated as `pending` only after `**CI**: none`; after `**CI**: pending` an empty `ci_checks` with that warning could read as CI finished; apply the warning rule to every re-fetch (Gemini) — `.claude/skills/run-issue/SKILL.md:1050-1058`

## Implementation
**Status**: complete
**When**: 2026-12-01 11:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a9d565629f5c4ec61, resume 1 of 3)

**PR**: #639 at `dbb7ccc5`
**Addressed**: Local Review at `4850dbdf` (2026-12-01 11:36 -05:00)
**Commits**: dbb7ccc5

### Actions
- [x] (must-fix) Exit 0 now "lets a `Full pass: passed on` line say `trial-merged with`", so a conflict's failed `trial-merged with` line (record rule, `address-findings` step 2) stands; pin updated — `.claude/skills/run-issue/SKILL.md:1217-1218`
- [x] The paragraph after the three outcomes now opens "A failure of the pass itself (a hook or suite) on the trial merge's tree goes back the same way as a conflict"; pinned — `.claude/skills/run-issue/SKILL.md:1236-1237`
- [x] The record bullet lists `merge-refused` beside `publish`, `rounds`, `merge`, `findings`; pin updated — `.claude/skills/run-issue/SKILL.md:1126-1127`
- [x] Identity-script and operational failures: at `action=merge`, do not merge, stop and report to him; both pinned — `.claude/skills/run-issue/SKILL.md:1207-1210,1232-1234`
- [x] The one-SHA rule is scoped to step 9; step 7's pass lists files against `origin/main` and its line names the SHA read just before it (the smaller edit: changing step 7's command would ripple into `script_reference.md`); pinned — `.claude/skills/run-issue/SKILL.md:1136-1143`
- [x] The CI fetch warning is treated as `pending` on every re-fetch, whatever triage recorded; pin updated — `.claude/skills/run-issue/SKILL.md:1050-1058`

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 288 passed, 0 failed`
- Full pre-commit pass and the other suites left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-01 11:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a094f2b09c5733a93, resume 1 of 3)
**Verdict**: approved

**PR**: #639 at `69f3b074`
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the round 2 Local Review's six findings (at `4850dbdf`, recorded at `69510446`) and `git diff 4850dbdf dbb7ccc5` (`run-issue/SKILL.md`, its pins in `test_skill_paths.sh`); `69f3b074` adds only this issue's `progress.md`. Cross-model: skipped (round-3 convergence check, per handoff). `test_skill_paths.sh`: 288 passed, 0 failed. Each changed or new sentence is pinned verbatim.

Round 2's findings, all closed:
- F1 (must-fix) closed: "Only this outcome lets a `Full pass: passed on` line say `trial-merged with`" now agrees with the record rule's conflict case (line 1149), the failure paragraph's `failed on ..., trial-merged with` line (1238) and `address-findings` (113-114).
- F2 closed: the paragraph now names "a failure of the pass itself (a hook or suite)", so the operational outcome no longer reads as going back as a finding; the manifest guard's failure is a failed pass, covered as a suite's.
- F3 closed: `merge-refused` added to the record bullet's list, matching lines 861 and 1154.
- F4 closed: both the identity-script failure and the operational outcome now say, at `action=merge`, do not merge, stop and report to him; consistent with step 11, whose return to the answered checkpoint is for a recorded pass failure.
- F5 closed: the one-SHA claim is scoped to step 9, and step 7's file list against `origin/main` is stated. True and sufficient: `<main sha>` is still read once right after the fetch, and a fast-forward of `origin/main` during step 7's pass leaves the merge base of `origin/main...HEAD` unchanged for a head that contains or is behind the SHA read, so the file list is the one that SHA gives; step 7 runs on the head itself, so its `contains` or `not merged in` line is true of that SHA, and only a `contains` line equal to the current tip can stand later.
- F6 closed: the fetch warning is now `pending` on every re-fetch, "never as no CI and never as CI finished", ahead of the `pending` and `none` cases.

No new contradiction found with the passages the changes cite.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-01 11:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a3285ad3ab30d0c1a, resume 2 of 3)
**Reviews-read**: none

**PR**: #639 at `69f3b074`
**Sources**: 2 (Local Review round 3 @ `69f3b074`, convergence check, approved, nothing open; CI rollup). Earlier rounds: the Codex cold read @ `11b20205` (stale: `test_skill_paths.sh` changed since) had 2 open boxes, the trial-merge exit status closed by `ce454843` and the leftover cleanup ruled a false positive in the Integrated Review of 2026-12-01 11:25; PR-mode round 2 @ `4850dbdf` (Gemini and Codex; 1 must-fix, 5 suggestions), every one ticked and closed by `dbb7ccc5` and confirmed closed by round 3. No pull-request review and no conversation comment at this fetch; no Copilot review was requested (owner, 2026-11-30), which is not a gap. `review_progress.sh sources` at `69f3b074`: no open local finding, no GitHub comment, no candidate; one dropped entry, the cold read (stale), ruled on as above.
**Cross-source confirmations**: 0
**CI**: pending

Third triage, after two fix rounds. CI at the fetch (11:38): 10 check-runs on `69f3b074`, 0 concluded, 10 not concluded (Lint (pre-commit), Validate Documentation, Validate Adapter Contract, repos-manifest tests on Python 3.10 and 3.14, each twice); none failed. The head contains `origin/main` `cf023119`. The local commit after `69f3b074` adds only this issue's `progress.md` (round 3's record).

### Findings
- [x] (suggestion, Local Review (Pre-Push) round 1 S8) `merge_pr.sh`'s header comment still says a running review check-run is "one the loop requested (run-issue step 9a)" — `.agent/scripts/merge_pr.sh:150-151` (deferred: host decision in the Checkpoint entries of 2026-12-01; merge_pr.sh is Part 2b's file and the header edit goes there; a comment only, no behaviour)
- [x] (suggestion, Local Review (Pre-Push) round 3 F3) under the manifest rule, a host `publish` carrying a passed line does not reset an earlier pre-merge failure — `.agent/knowledge/host_standing_rules.md:56` (deferred: host decision in the Checkpoint entries of 2026-12-01; conservative on purpose, it only sends a failure to the owner one round early, never loops; listed for his veto)

No open findings at this head (plain text, not a box: nothing to act on).

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-01 12:27 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Full pass: passed on c23eacc4, contains main cf023119

The owner's answer in the dialog, to "Merge pull request 639?": "Merge (Recommended)". The option read: "Merges 639 into main the normal way (CI already green, no skip flags). The issue stays open for the remaining parts. Undo: revert the merge commit on main." So merge_pr.sh is run with no relaxing flag.

The dialog showed: what part 2a does (skill and rules text plus one test fix; the merge script untouched, so merges still wait on CI); W1 the host's full local pass on a trial merge with main before every merge question and again at the merge answer if anything moved; W2 no Copilot request, one cross-model cold read; W3 a failed pass sent back once, a second in a row to the owner; W4 the plugin manifest suite's leftover fixed; R1 five rounds before publishing (7 must-fix found and fixed), Codex's cold read and two more rounds (1 must-fix, fixed), last round approved, triage with nothing open (Integrated Review at c23eacc4, Reviews-read none); R2 CI passed all 10 jobs on the pushed head 69f3b074, the host's full pre-commit pass passed on the same code (head c23eacc4, records only above dbb7ccc5), main not moved, GitHub reporting mergeable and clean; R3 Gemini ran three times and Codex four, Copilot not requested on his word of 2026-11-30; D1 the stale comment in merge_pr.sh left for the next part; D2 the conservative manifest-rule behaviour left as is; D3 the host's narrow `address` at a merge checkpoint for a failed pass. The cold read ran for this pull request, so step 9a has nothing to route. The re-fetch on his answer: 0 reviews, 0 comments; main still cf023119.

Part 2a of the issue: the pull request says Part of #550, so the issue stays open. Before Part 2b is planned, the owner's answer of 2026-12-01 is recorded as a restart: asked "Is the goal that merges behave the same in the workspace and in a project, with the CI wait something each root chooses?", he answered "q1 yes". It replaces O2.

## Checkpoint
**Status**: complete
**When**: 2026-12-01 12:35 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: restart

The owner restated the goal for what remains of this issue (the merge script's part and the CI triggers) on 2026-12-01, while part 2a was being built. His words, in order:

"Is the ci wait stop only for workspace merges? That goes against one of the principles."

"The principle about how parts that can apply to both the workspace and projects are common and behave the same. Is that a principle that still in the design but not implemented?"

Asked by the host "Is the goal that merges behave the same in the workspace and in a project, with the CI wait something each root chooses?", he answered: "q1 yes".

After part 2a merged (pull request 639), asked whether to start the merge-script part now, restarted at issue review with this goal, he answered: "Start it".

This replaces his answer O2 of 2026-11-30 ("no, workspace only. A project keeps its own CI and may require a check before merging; the workspace should not decide that for it"). His other answers of 2026-11-30 (A, O1, O3, O4, Q2, P1, P2, P3) are not restated here. Parts 1 and 2a are merged and stay as they are.

What the host found when asked, for the review and the plan: the README goal "The workspace is improved with the same process and standards used on projects" (Modular) and the principle "Put each thing at the level it applies to"; no sentence in the design, the principles or the decision records says in so many words that common parts behave the same in the workspace and in a project. Today the merge gate enforces on workspace pull requests and is report-only for project ones, and only workspace issues have the host's full local pass.

## Issue Review
**Status**: complete
**When**: 2026-12-01 13:02 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #550

Restart review against the restated goal (merges behave the same in workspace and project; CI wait chosen per root). Posted: https://github.com/rolker/agent_workspace/issues/550#issuecomment-7320312837

### Scope Assessment

**Well-scoped?** No, not as one pull request. The restated goal adds a new piece (a per-root setting and what a project does without a local full pass) to part 2b (script default and tests) and part 3 (workflow triggers).
**Right repo?** Yes for the workspace side (`merge_pr.sh`, `validate.yml`, settings, docs). A project's own CI stays in the project.
**Serves**: Light touch / Easy to use, and "A safeguard has to earn its cost" (README goals) — `docs/design.md#rules` (CI row); the same-level question is "Put each thing at the level it applies to" (`docs/principles.md:50`).
**Design picture?** Changes `docs/design.md#rules` and the merge-script section: the merge gate row (design.md:202) says "refuses by default on workspace PRs and is report-only for project PRs", and a root-chosen CI wait is new to the design.
**Dependencies**: #428 (CI wait with no CI), #539, issue 265 follow-ups on project timelines (the gate's workspace-only enforcement waits on them).

### What "the same" meets in the code today (facts, file:line)

- The CI wait itself is already the same for every PR: one poll, one `--no-wait` flag, no `--type` branch (`merge_pr.sh` header 43-57, `NO_WAIT` at 135, 174-175). "No CI configured" ends the wait at once for any repository with no active workflow (merge_pr.sh 87-105). So the wait is not workspace-only today; only the proposed default would be.
- The gate differs by kind: enforced on workspace PRs only; project, package and skill PRs report-only (merge_pr.sh 137-143, 1635, 1652 "gate enforcement applies to workspace PRs only until #265 settles project timelines"; design.md:202). The CI wait sits in the same script but is not part of that gate.
- The host's full local pass is workspace-only: run-issue step 9 says "a workspace issue ... a project issue has no host pass" (run-issue/SKILL.md:1094-1095); step 7 the same (790). A project's local check is only its own `build=`/`test=` keys (project_setting.sh; `_project_registry.sh` header 44-46).
- Package PRs: roadmap update skipped (merge_pr.sh 745-747); `REPO_KIND` workspace|project|package from `--repo` (131, 467-471); cleanup differs.
- Principle "Put each thing at the level it applies to" is in `principles.md:50` and design.md:205/211 name it for adapter verbs and project names. Nothing in design.md states "behave the same for workspace and project" as a rule, and the merge row at 202 states the opposite for the gate. So the owner's reading (in the principle, not implemented) is half true: the principle is there, its application to merging is not built or written.

### What "each root chooses" needs and does not exist (facts)

- Project settings: `.agent/projects.d/<name>`, flat key=value, read/written by `project_setting.sh`; keys are build, test, install, bootstrap_url, instructions, doc keys goals/design/roadmap, records keys (`project_setting.sh` 1-66; `_project_registry.sh` 16-54). There is no CI or merge key, and an unknown key is an error.
- The workspace's own equivalent: none. `.agent/settings.local` holds only `inbox` and `run_record` (settings.local.example). The workspace is not a registry line, so it has no `projects.d` file.
- No setting names whether a merge waits for CI, and `merge_pr.sh` reads none; only the flag and the "no workflows" detection.
- What replaces the wait in a project with no local full pass: nothing recorded. The project's own `test=` is not run by the loop or the script before merge (run-issue 1095), and project timelines are unsettled (#265).
- The sit-rep's red-main read (`sitrep_ci_main.sh`, design.md:105) already works for any root with a GitHub repository, so "CI after the merge" has a visible signal for a project too.
- Recorded decisions that bear: README goals ("Light touch", "A safeguard has to earn its cost"); principles `Put each thing at the level it applies to` ("placed too wide, it breaks what it wasn't built for"); `Ask about what matters`; "Name the rule before bending it" (CI is Ask First, AGENTS.md); owner's 2026-11-30 answer A and O2 (now replaced).

### Tension for the owner (named, not resolved)

- Answer A: "a workspace merge never waits on CI, CI runs after the merge and on a schedule". Goal: merges behave the same in both, the wait chosen per root. Both hold only if A is read as the workspace's choice of its own root's setting. Goal-level sides: (1) one rule everywhere, so a project merges without waiting too, though it has no host full pass and the workspace "should not decide that for it" (O2, now replaced); (2) per-root choice, so the workspace default is its own setting and a project's default is something else. The owner decides which, and what a project does by default.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | Action needed | The wait default and the setting belong where the same code serves both kinds; the host full pass (workspace only) is the part that does not generalize, and the plan must say which part sits at which level. |
| Ask about what matters, and show how much | Action needed | Ask the tension above on its own: what a project's default is, and whether the workspace default is a setting like a project's. Easy to undo (one default), but it sets what a project is told. |
| Name the rule before bending it | Action needed | A new setting key and a changed default touch CI/merge behavior (Ask First); the plan checkpoint asks by name. |
| A change includes its consequences | Action needed | Design merge row, enforcement table CI rows, `merge_pr.sh` header, `test_merge_pr*.sh`, `project_setting.sh` key list and tests, `_project_registry.sh` header, `.agent/projects.local.example`, onboarding text, run-issue wait wording, roadmap Path 3 line. |
| Know whether it works | Watch | Catch rate (defects CI found that local missed) before/after; a project without a host pass loses a layer. |
| Only what's needed | Watch | Do not add a key a project would not set; consider whether one default plus `--no-wait` suffices. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0011 (adapter contract) | Watch | A per-type or per-root setting should go through the registry, not an adapter verb. |
| ADR-0017 | Yes | design.md changes in the same PR. |
| ADR-0013 | Yes | Timeline. |
| ADR-0004/0005 | Yes | CI layer moves after the merge. |
| ADR-0022 | No | No part-level design involved. |

### Consequences

- As listed in the Principle Alignment row; plus the replaced O2 wording wherever it was recorded (checkpoints of 2026-11-30 are history, not rewritten).

### Recommendations

- Owner question **Q-A**: when a project and the workspace both choose per root, what is a project's default (waits, or does not) given it has no host full pass?
- Owner question **Q-B**: is "the workspace never waits" (answer A) the workspace's own setting, or a rule for all roots?
- Smallest first step true on its own, as input: part 3 (workflow triggers: drop the duplicate push-plus-pull-request runs, `concurrency`, path filters) changes no merge behavior, serves both kinds of root, and needs no answer to Q-A/Q-B; the per-root setting follows as its own issue once answered.
- Treat the per-root CI setting plus the project's replacement for a local pass as a new issue (or a design-discussion item), not part of #550's remaining parts.
- Change "Done when": add the per-root setting and a project path (what a project without a host pass does), tests for both kinds, and the design merge row; keep the red-main surfacing (already merged in part 1).

### Actions
- [ ] The wait default and the setting belong where the same code serves both kinds; the host full pass (workspace only) is the part that does not generalize, and the plan must say which part sits at which level.
- [ ] Ask the tension above on its own: what a project's default is, and whether the workspace default is a setting like a project's. Easy to undo (one default), but it sets what a project is told.
- [ ] A new setting key and a changed default touch CI/merge behavior (Ask First); the plan checkpoint asks by name.
- [ ] Design merge row, enforcement table CI rows, `merge_pr.sh` header, `test_merge_pr*.sh`, `project_setting.sh` key list and tests, `_project_registry.sh` header, `.agent/projects.local.example`, onboarding text, run-issue wait wording, roadmap Path 3 line.
- [ ] Owner question **Q-A**: when a project and the workspace both choose per root, what is a project's default (waits, or does not) given it has no host full pass?
- [ ] Owner question **Q-B**: is "the workspace never waits" (answer A) the workspace's own setting, or a rule for all roots?
- [ ] Smallest first step true on its own, as input: part 3 (workflow triggers: drop duplicate runs, concurrency, path filters) changes no merge behavior and needs no answer to Q-A/Q-B; the per-root setting follows as its own issue once answered.
- [ ] Treat the per-root CI setting plus the project's replacement for a local pass as a new issue (or a design-discussion item), not part of #550's remaining parts.
- [ ] Change "Done when": add the per-root setting and a project path, tests for both kinds, and the design merge row; keep the red-main surfacing (already merged in part 1).

## Checkpoint
**Status**: complete
**When**: 2026-12-01 15:04 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: issue-actions
**Decision**: proceed

The host put the issue review's two goal questions to the owner with a recommendation for each. He answered both, and the listed decisions, with: "Looks good".

- QA, what a project's merge does by default before it has chosen: wait on CI, as today. A project has no local full pass, so CI is its only check. It changes only when the project chooses otherwise.
- QB, whether "the workspace never waits" (his answer A of 2026-11-30) is the workspace's own setting or a rule for every root: the workspace's own setting. The same code reads each root's choice; the workspace's choice is "don't wait", backed by its local full pass.
- The new setting changes merge behaviour, which is on the Ask First list. It was named to him in QB and is covered by his answer.

Decisions the host listed for veto, not vetoed:

- The remaining work stays in issue 550, with no new issue: one setting, the merge script reading it, tests for both kinds.
- The review's suggestion to do the CI-trigger part first is not taken. With pull-request CI off and the merge script unchanged, every workspace merge would wait two minutes and then refuse. The triggers stay last (part 3), after this part is merged and pulled on every machine.
- The review mentions path filters for the triggers. His answer O3 of 2026-11-30 said no path filters, and that stands.

For the plan: how the setting is named, where the workspace's value lives, and its allowed values are mechanism, decided in the plan and listed for veto. A new or substantively edited decision record is asked by name at the plan checkpoint.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 15:06 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-550/plan.md` at `2b78a7d3`

Third revision. Parts 1 and 2a marked delivered. The merge-script part now adds a per-root `ci_wait` setting (`wait` default, `never`), read by one path for every kind of pull request; the workspace's value lives in a new tracked `.agent/workspace_settings`, a project's in `projects.d`. `--no-wait` stays valid for all kinds. Part 3 (workflow triggers) stays last. Decisions D1 to D8 are listed for veto; no new ADR, only O4's amendments.

## Plan Review
**Status**: complete
**When**: 2026-12-01 15:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #550 — Revisit CI so it keeps catching defects without stalling merges
**Plan**: `.agent/work-plans/issue-550/plan.md` at `2b78a7d3`
**Branch**: `feature/issue-550`

Repository: rolker/agent_workspace. Reviewed against the restated goal (restart checkpoint 2026-12-01 12:35, "q1 yes"; issue-actions checkpoint 15:04, "Looks good" to QA/QB) and the code on this branch.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One gate change plus its text, about 17 files, most of them one-paragraph doc edits; part 3 kept last and separate. Nothing beyond the goal except the comment fix at 148-153 (a deferred item, fine). |
| Issue alignment | Good | Delivers the goal: one wait path, a per-root value, the same `never` semantics for workspace, project, package and skill PRs; QA (project default `wait`) and QB (workspace's own setting) are encoded as D3 and the tracked file. Serves: "Goals "Light touch" and "A safeguard has to earn its cost" (README `## Workspace goals`), and the principle "Put each thing at the level it applies to"; `docs/design.md#merge-gate` and `docs/design.md#rules`." Anchors resolve. The goal the owner invoked is Modular's "the same process and standards used on projects" (the restart checkpoint names it); the Serves line should name it (S7). |
| File targeting | Needs work | Several text places that become false in this part are missing, and some citations point at the wrong lines (S3); the test copy lists that must gain the new helper are not named (S5). |
| Consequences | Needs work | Design's Registry and adapters section (settings-file keys; the workspace's settings stores) is not in the design picture (S4); the loop's own CI wait in run-issue step 9 needs a way to read the root's value (S2). |
| Principle alignment | Needs work | "Put each thing at the level it applies to": sound (tracked file for the workspace's own value; the per-machine project store is the only store the workspace keeps for a project, by "Leave in a project only what it chose to carry"), but the asymmetry is not stated (S6). "Enforce what matters": the value's source can be a branch under review (M1). "Test what breaks": good coverage, gaps in S8. "Look for prior art": `project_types/*/registration.conf` is an existing tracked flat key=value file with a parser in the registry, not mentioned (nit, S9). |
| ADR compliance | Needs work | ADR-0005/0004 amendments: the "CI runs after the merge and on a schedule" clause is true only after part 3 (S1); the per-root extension of ADR-0005 is a substantive edit to be asked by name (owner flag O-1). ADR-0017 and ADR-0013 handled. ADR-0011 correctly not triggered. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **M1 [Principle alignment, must-fix]** — The workspace value is read from `$SCRIPT_DIR/..` (plan Approach 1). `merge_pr.sh` is supported "run as the copy inside the PR's own worktree" (`script_reference.md:40`, issue 585; `make merge-pr` from a worktree does the same), so the file read is the branch's unmerged `.agent/workspace_settings`: a pull request that sets `ci_wait=never` skips the CI wait for its own merge although main says `wait`, silently. It also makes plan item 7 ("this pull request's own merge ... still waits") true only when the host uses `$WS_ROOT`'s copy (run-issue step 11 does; `make merge-pr` from the worktree would not). Read it from `$ROOT_DIR/.agent/workspace_settings` instead: the main checkout the script already resolves (merge_pr.sh 234-240) and where it reads `projects.d` and the registry, so both stores come from the same place. Add a test: a worktree copy whose branch holds `never` while the main checkout holds `wait` waits.
2. **S1 [ADR compliance]** — The amendment text for ADR-0005 and ADR-0004's "CI + branch protection | Enforcement at merge time" row has two claims with different truth times: "whether a merge waits is each root's choice" is true when this part merges; "CI runs after the merge and on a schedule" is true only after part 3's triggers. The plan's own rule (Part 3: text true only after the triggers moves in that PR) applies; split the note, and the design ADR-register row for 0005 (`docs/design.md:1103`) follows the same split.
3. **S2 [Consequences]** — run-issue step 9 has the loop's own CI wait before the merge checkpoint (SKILL.md 1050-1059 the CI re-fetch bullet, 1061-1066 "CI's verdict on the pushed head is confirmed before the merge checkpoint", 1571-1578 "Do not let a pending-CI triage reach merge_pr.sh", and step 4's 522-523). Under `never` with PR CI still on (this part until part 3), the loop would keep holding the checkpoint for CI, so the root's choice is half honoured. The plan says these become "scoped by the root's `ci_wait`" but gives the host no command to read the value: the helper is sourced-only (`ci_wait_for <kind> <project>`), and the workspace's value has no `project_setting.sh get`. Give one command that prints a root's resolved value (both kinds) and cite it in the skill, so the skill never hard-codes "the workspace never waits".
4. **S3 [File targeting]** — Text the plan missed or mis-cites (re-grep at implementation, but the plan's list is the contract): `address-findings/SKILL.md:275-277` ("`merge_pr.sh` waits for it"; the plan says address-findings has no wait wording) and 207; `run-issue/SKILL.md:1024-1026` ("`merge_pr.sh` still gates the merge on CI regardless"); `triage-reviews/SKILL.md:458-459` ("`merge_pr.sh` gates the merge on CI either way"); `docs/design.md:972` (skill PRs: "CI is still awaited"); `host_standing_rules.md:32` (the Hook-rule row). Wrong citations: run-issue 1087-1103 is the full-pass paragraph, not the CI paragraphs; `docs/design.md` line 53 is not a rules-table row (the CI rows are 199 and, for the gate, 202; 199 changes only in part 3).
5. **S4 [Consequences, design picture]** — `docs/design.md#registry-and-adapters` lists the settings-file keys (468-478) and describes the workspace's settings stores (`settings.local` beside the registry, 432-440). A new `projects.d` key and a new tracked `.agent/workspace_settings` change both; the Design Picture says "no other section". Add that section (ADR-0017).
6. **S5 [File targeting, tests]** — `test_merge_pr.sh` (175-184), `test_merge_pr_gate.sh` (150, and any other copy loop) and `test_merge_pr_skill.sh` (106) copy an explicit file list into their sandboxes; `merge_pr.sh` sourcing `_ci_wait_setting.sh` breaks every case until the helper is added to each list. Name them in the files table. (`test_package_issue_loop.sh` copies the whole scripts folder and needs nothing.)
7. **S6 [Principle alignment]** — The project's value is per machine (gitignored `projects.d`), the workspace's is tracked; D2 rejects per-machine for the workspace because values would differ between machines, which is exactly what a project gets. The reason is sound (the workspace keeps nothing in a project it did not choose, and `projects.d` is the only store it has for one), but the plan should say it, and say the consequence: a project's `never` must be set on every machine; a machine without it waits (the safe side), and if that project later drops pull-request CI, that machine's merge waits 120 s and refuses with the never-registered hint.
8. **S7 [Issue alignment]** — Serves should name the Modular goal ("the same process and standards used on projects"), the one the owner's question appeals to. Also state in "Not in this part" that the gate's enforce (workspace) versus report-only (project, package, skill) difference stays, and why (project timelines, issue 265 follow-ups), so "merges behave the same" is not read as covering the gate.
9. **S8 [Tests]** — Add: a single-repo project PR whose registry name differs from its folder name reads its own `projects.d/<name>` (merge_pr.sh holds only `PJ_REPO_ROOT` today, no name; the plan does not say how the name is found for a non-package PR; it must come from the registry resolution `wt_resolve_project_repo_root` uses, never a path); a project-side skill PR (`onboard-project`) takes its project's value; a project PR merged with `--repo` (classified `package` with no manifest) waits; the bad-value refusal happens before Step 1's roadmap push. And print the resolved value and its source on every run (`ci_wait=wait (default: no key in projects.d/<name>)`), not only under `never`, so a choice that was not honoured is visible.
10. **S9 [Prior art, nit]** — `_registration_conf_parse` / `registration_conf_get` (`_project_registry.sh` 2475) already read a tracked flat key=value file; a candidate for the reader before writing a second one. Minor: `never` with `--allow-pending-review` has nothing left to read and can skip the loop; the header's exit-code list should name exit 2 for an invalid setting.

Checked and sound: one wait path today (merge_pr.sh 1957-2205, no `--type` branch); `_PROJECT_FILE_KEYS` at `_project_registry.sh:843` with unknown-key and duplicate refusal in `_project_file_parse`; `settings.local` holds only `inbox` and `run_record`; settings belong to instances, not parent roots, so a package's `PKG_WT_PROJECT` (the resolved instance) is the right file; the user tier calls the main checkout's scripts by absolute path, so a project session reads the workspace's main checkout; no required status checks on the workspace's `main` (ruleset `require_pr`: deletion, non-fast-forward, pull_request only), so `never` is not undone by GitHub; transition order is safe (an unpulled machine runs the old script, which waits while PR CI still runs; after part 3 it refuses clearly after 120 s); the sandbox has no tracked file, so existing wait cases keep the default.

### Summary

The plan delivers the owner's goal with one code path and a per-root value, and its decisions D1-D8 are sound with one exception: reading the workspace value beside the running script lets a branch under review set its own merge's wait (M1, a one-line change to read the main checkout). The rest is completeness: the loop's own CI wait needs a readable value, the ADR note must be split by when each clause becomes true, and several text places and test copy lists are missing.

### Recommended Actions

- [ ] (must-fix) M1: read `.agent/workspace_settings` from `$ROOT_DIR` (the main checkout), not `$SCRIPT_DIR/..`; test a worktree copy whose branch says `never` while main says `wait`.
- [ ] (should-fix) S1: split the ADR-0005/0004 note: per-root wait now, "CI after the merge and on a schedule" in part 3; same for design.md:1103.
- [ ] (should-fix) S2: give the host one command printing a root's resolved `ci_wait`, and scope run-issue step 9's CI waits (and step 4's 522-523) by it.
- [ ] (should-fix) S3: add the missed text places and correct the citations listed in finding 4.
- [ ] (should-fix) S4: add `docs/design.md#registry-and-adapters` to the design picture.
- [ ] (should-fix) S5: name the three test files whose sandbox copy lists gain `_ci_wait_setting.sh`.
- [ ] (should-fix) S6: state the per-machine project versus tracked workspace asymmetry, its reason and its consequence.
- [ ] (should-fix) S7: name the Modular goal in Serves; say the gate's enforce/report-only difference stays out of this part.
- [ ] (should-fix) S8: add the listed tests, specify the project-name resolution, print the resolved value and its source every run.
- [ ] (nit) S9: consider the existing registration.conf parser; `never` with `--allow-pending-review`; exit 2 in the header.
- [ ] (owner) O-1: the ADR-0005 amendment changes its core claim (CI + branch protection as the non-bypassable enforcement layer at merge time) for every root that chooses `never`, not only the workspace as O4 approved. That is a substantive edit to a decision record: ask it by name at the plan checkpoint as a yes/no, not shown "for his eye".

## Checkpoint
**Status**: complete
**When**: 2026-12-01 15:13 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's verdict is needs-work with one must-fix; a revise is in the host's table)
**After**: plan
**Decision**: revise

The plan review (entry f1e222ba, plan 2b78a7d3) found one must-fix, M1: the workspace's setting would be read from beside the running script, so a branch under review could set its own merge's CI wait. The plan is sent back to take M1 and the should-fix items S1 to S9.

The review's item O-1 is the owner's and is not decided here: the ADR-0005 amendment changes that record's core claim for every root that chooses `never`, which is wider than his answer O4 of 2026-11-30 approved. It is asked by name, as a yes or no, at the plan checkpoint that follows the revised plan's review.

This is the first host `revise` at `plan` since the restart.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 15:17 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-550/plan.md` at `c7baaaa4`

Fourth revision, taking plan review M1 and S1 to S9. M1: the workspace's `ci_wait` is read from the main checkout (`$ROOT_DIR`), with a test where a branch says `never` and main says `wait`. S1: the ADR note is split; part 3 carries "CI after the merge and on a schedule". S2: one `ci_wait.sh` command prints a root's value for the loop. S3: missed text places and wrong citations fixed. S4: `docs/design.md#registry-and-adapters` added. S5: the three sandbox copy lists named. S6: per-machine project versus tracked workspace asymmetry stated. S7: Modular goal named; the gate difference stays out. S8: project-name resolution, four extra tests, value and source printed every run. S9: the registration.conf reader, the `--allow-pending-review` skip and exit 2 in the header are taken. O-1 (ADR-0005/0004 amendment, wider than O4) is asked by name as a yes/no with exact text and alternatives; not decided here.

## Plan Review
**Status**: complete
**When**: 2026-12-01 15:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #550 — Revisit CI so it keeps catching defects without stalling merges
**Plan**: `.agent/work-plans/issue-550/plan.md` at `c7baaaa4`
**Branch**: `feature/issue-550`

Repository: rolker/agent_workspace. Second review of this plan: the fourth revision, which takes the first review's M1, S1-S9 and O-1 (entry f1e222ba). Judged against the code on this branch after main was merged in; cited lines re-checked.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged in size: one gate change plus its text; part 3 kept last and separate. The new `ci_wait.sh` (D9) is the smallest way to give the loop the value (S2). |
| Issue alignment | Good | Serves: "Goals "Modular" ("the same process and standards used on projects", the one the owner's question appeals to), "Light touch" and "A safeguard has to earn its cost" (README `## Workspace goals`), and the principle "Put each thing at the level it applies to"; `docs/design.md#merge-gate` and `docs/design.md#rules`." Modular's bullet is quoted correctly (README 77-78); anchors `#merge-gate`, `#rules`, `#registry-and-adapters` resolve. (Nit: the goal heading is "Light touch on projects", and "A safeguard has to earn its cost" is a bullet under "Quality of the work", not a goal name.) S7 taken: the gate's enforce/report-only difference is stated as out of this part, with its reason. |
| File targeting | Good | S3 and S5 taken; citations checked against the files now: run-issue 520-524, 1024-1026, 1050-1066, 1543, 1558, 1571-1578; `host_standing_rules.md` 27, 32, 76-78; `triage-reviews` 456-459; `address-findings` 207, 275-277; `docs/design.md` 199, 202, 432-440, 468-478, 945, 957-958, 972, 1104 (0004), 1105 (0005); `roadmap.md:82`; test copy lists at `test_merge_pr.sh:176`, `test_merge_pr_gate.sh:150`, `test_merge_pr_skill.sh:106`. Two stale: `script_reference.md`'s `merge_pr.sh` entry is now line 41, not 40; the project-settings tests are in `test_project_file.sh` (no `test_project_setting.sh` exists). |
| Consequences | Good | S2 (the loop reads `ci_wait.sh`) and S4 (Registry and adapters in the design picture) taken. One gap in the new command, finding 1. |
| Principle alignment | Good | M1 closed for `merge_pr.sh`: the value is read from `$ROOT_DIR/.agent/workspace_settings`, and `ROOT_DIR` is the main worktree from `git -C "$SCRIPT_DIR" worktree list --porcelain` (merge_pr.sh 236-237), so a worktree copy reads main; the test (branch `never`, main `wait` waits; the reverse does not) is planned. S6 stated (per-machine project value vs tracked workspace value, reason and consequence). S8: the project name comes from the registry resolution (`wt_resolve_project_repo_root`, `_worktree_helpers.sh:217`: `--project`, else the session dir's entry, else the single non-parent entry), never a path; kind, `PKG_WT_PROJECT` (615-696) and `PJ_REPO_ROOT` (354) are all known before Step 1 (743), so the exit-2 refusal can precede the roadmap push as planned. Value and source printed every run. S9: `_registration_conf_parse` (now line 2395) treats a missing file as an error and accepts only `_REGISTRATION_KEYS`, so it will not fit as is; the plan's fallback (a small reader of the same grammar, with a test that they agree) covers that. |
| ADR compliance | Needs work | S1 taken: "CI runs after the merge and on a schedule" moves to part 3. O-1 is put as a clean yes/no with exact text and two alternatives, and the plan does not decide it. But the proposed ADR-0005 note and ADR-0004 cell state for every root what is true only of the workspace (finding 2). ADR-0013 and ADR-0017 handled; ADR-0011 correctly not triggered. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **S1 [Consequences, M1 for the new command, should-fix]** — `ci_wait.sh` (D9) "wraps the helper", and the helper's signature `ci_wait_for <kind> <project>` takes no root, so the plan does not say where `ci_wait.sh` finds the workspace file. Run as a worktree copy (a workspace session calling `.agent/scripts/ci_wait.sh` from the issue's worktree), a root resolved from `$SCRIPT_DIR/..` would read the branch's file, the same defect M1 closed for `merge_pr.sh`, and the loop and the merge script could then disagree. It is not a silent wrong merge (`merge_pr.sh` still reads main), but the skill's CI holds would follow the branch. Fix: the helper takes the main checkout's path as an argument (`ci_wait_for <root_dir> <kind> <project>`), and `ci_wait.sh` resolves it as `merge_pr.sh` does (first entry of `git worktree list --porcelain` from its own directory); extend the M1 test to `ci_wait.sh` run as a worktree copy. Also say whether `merge_pr.sh` calls the helper or `ci_wait.sh` (Approach 2 says both "one call" to the helper and that `merge_pr.sh` uses `ci_wait.sh`); either is fine as long as it is one.
2. **S2 [ADR compliance, O-1 text, should-fix before the question is asked]** — The proposed ADR-0005 note says "A root that chooses `never` relies on its local full pass before the merge, and CI is then a check after the merge". For a project neither is assured: the plan's own QA ("it has no local full pass; CI is its only check"), D8 ("no replacement local pass is added for projects") and the `projects.local.example` line ("`never` leaves CI as the only check, after the merge") say a project has no local full pass, and whether a project's CI runs after the merge depends on that project's own triggers, which the workspace does not set. The ADR-0004 cell ("after the merge for a root that chose `never`") has the same problem. The owner would be approving text that is false for the project case. Reword before asking O-1, e.g. ADR-0005: "whether a merge waits for CI is each root's choice (`ci_wait`: `wait`, the default, or `never`). For a root that chooses `never`, CI is not a gate on the merge: the workspace backs that with its local full pass before the merge; a project that chooses it has only what its own CI checks after the merge, if it runs there. The layering is otherwise unchanged." and ADR-0004: "Enforcement at merge time for a root whose `ci_wait` is `wait`; not a merge-time gate for a root that chose `never` (ADR-0005 note, 2026-12)." The same correction applies to the design text that describes the setting.
3. **[File targeting, nit]** — Re-grep at implementation as the plan already says: `script_reference.md`'s `merge_pr.sh` entry is line 41; the project-key tests belong in `test_project_file.sh`; `script_reference.md` needs rows for both `ci_wait.sh` and `_ci_wait_setting.sh` ("the new helper" names one). D9 is listed before D8.

Checked and sound in the revision: M1 for `merge_pr.sh` and its test; plan item 7 now holds whichever copy runs (no file in main before this merge, so it waits); the bad-value refusal can precede Step 1; the `--repo` project PR is classified `package` with no manifest (merge_pr.sh 466-472) and so waits, printed as such, which is a visible default, not a silent wrong action; `never` with `--allow-pending-review` skipping the loop; exit 2 in the header; O-1 is asked, not decided, and its fallback (a) is stated.

### Summary

Ready to implement. M1 is closed for the merge script, S1-S9 were taken with citations that match the files (two stale line refs, nits). Two should-fixes: the new `ci_wait.sh` must resolve the main checkout the same way so the loop and the merge script read the same file (fold in at implementation), and the O-1 ADR text must not claim a local full pass and post-merge CI for projects (the host corrects the text before asking the owner).

### Recommended Actions

- [ ] (should-fix) S1: `ci_wait.sh` and the helper read the workspace file from the main checkout (helper takes the root; `ci_wait.sh` resolves it via `git worktree list`); extend the M1 test to `ci_wait.sh` run as a worktree copy; say which of the two `merge_pr.sh` calls.
- [ ] (should-fix) S2: before O-1 is asked, reword the ADR-0005 note and ADR-0004 cell so they do not claim a local full pass or post-merge CI for a project that chooses `never`; same in the design text.
- [ ] (nit) Re-grep stale refs (`script_reference.md:41`, `test_project_file.sh`), list both new scripts in `script_reference.md`.
- [ ] (owner) O-1 as planned, with the corrected text from S2.

## Checkpoint
**Status**: complete
**When**: 2026-12-01 22:27 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

The second plan review (entry aa0ed679, plan c7baaaa4) found the plan ready to implement, with two should-fix items. The host asked the owner item O-1 by name: "may this part amend ADR-0005 (layered enforcement) and ADR-0004's row for every root, not only the workspace?", with the proposed text below, and said that on his answer the plan checkpoint is answered proceed with the two should-fix items folded into the implement handoff. He answered: "Yes".

Text he approved, to be added in place:

- ADR-0005, a note after its Decision: "Note (2026-12, issue 550): whether a merge waits for CI is each root's choice (`ci_wait`: `wait`, the default, or `never`). For a root that chooses `never`, CI is not a gate on the merge: the workspace backs that with its local full pass before the merge; a project that chooses it has only what its own CI checks after the merge, if it runs there. The layering is otherwise unchanged."
- ADR-0004, third cell of the row "CI + branch protection": "Enforcement at merge time for a root whose `ci_wait` is `wait`; not a merge-time gate for a root that chose `never` (ADR-0005 note, 2026-12)."

This text replaces the plan's draft of the O-1 text (review aa0ed679, finding S2); the design text describing the setting follows the same wording.

Folded into the implement handoff rather than a third plan round (listed to him for veto, not vetoed): review aa0ed679 finding S1 (the helper takes the main checkout's path; `ci_wait.sh` resolves it as `merge_pr.sh` does; the branch-copy test covers `ci_wait.sh` too; `merge_pr.sh` calls one of the two, not both) and the nits (re-grep stale line references, project-key tests in `test_project_file.sh`, a `script_reference.md` row for each new script).

## Implementation
**Status**: complete
**When**: 2026-12-01 22:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-550 at `78da816a`

The merge-script part of the plan (plan c7baaaa4, with plan review aa0ed679's S1 and nits and the owner's O-1 text from the checkpoint). Part 3 (CI triggers) not touched: no change under `.github/workflows/`.

**Commits**: fb05d4c7, 9a9d49ff, 53c2d479, 9582ab28, 8e78556e, 78da816a

### Actions
- [x] New project key `ci_wait` (`wait` | `never`, absent is `wait`) in the registry's closed key list, with its value check in `_project_file_value_error`; header text in `_project_registry.sh`, `project_setting.sh`, `.agent/projects.local.example` — fb05d4c7
- [x] New `_ci_wait_setting.sh`: `ci_wait_for <root_dir> workspace|project <name>` prints `<value><TAB><source>`, return 2 on an invalid store; the workspace store is the new tracked `.agent/workspace_settings` (`ci_wait=never`), read from the main checkout the caller passes; `ci_wait_project_of_root` names a project by registry entry, never by folder name — 9a9d49ff
- [x] New `ci_wait.sh --root workspace | --project <name> [--source]`, resolving the main checkout from `git worktree list --porcelain` run from its own directory, as `merge_pr.sh` does (review S1) — 9a9d49ff
- [x] `merge_pr.sh` reads the value through the sourced helper, not through `ci_wait.sh` (one of the two, review S1), after the kind is known and before Step 1; prints `ci_wait=<v> (<source>)` every run; invalid value: exit 2, nothing pushed or merged. Under `never`: no CI target decision, no workflow count, only the review commit's check-runs read; the review hold stays (walk over this run's own commits, factored into `_ci_review_sha_before_own_pushes`, fallback the reviewed head); `--allow-pending-review` under `never` reads nothing; `--no-wait` unchanged. Header (exit 2, the per-root wait), the stale Copilot comment, and failure hints naming flag and setting — 53c2d479
- [x] run-issue step 9 reads the root's value with `ci_wait.sh` and scopes the re-fetch CI bullet, the paragraph after it and step 11's pending-CI precondition to `wait`; steps 4 and 11 wording; address-findings, triage-reviews, onboard-project (names the key, does not ask it), `host_standing_rules.md`, `script_reference.md` (rows for `ci_wait.sh` and `_ci_wait_setting.sh`, line 41's `merge_pr.sh` row) — 9582ab28, 78da816a
- [x] `docs/design.md` (Merge gate, Rules row, 0004/0005 register rows, Registry and adapters, change-log row), ADR-0005 note and ADR-0004 cell with the owner-approved text verbatim, roadmap Path 3 line — 8e78556e
- [x] Tests: `test_ci_wait_setting.sh` (new, exec bit set), cases in `test_merge_pr_gate.sh`, `test_merge_pr_skill.sh`, `test_project_file.sh`; copy lists of `test_merge_pr.sh`, `test_merge_pr_gate.sh`, `test_merge_pr_skill.sh` gain the two scripts; the `test_skill_paths.sh` pin follows step 9's scoped wording

### Deviations
- `ci_wait_for` prints `<value><TAB><source>` rather than the value alone, so `merge_pr.sh` can print the source every run (plan item 3) from one call.
- "An unreadable parent in the walk" was not built as its own case: no sandbox shape makes `git rev-parse <own commit>^` fail. The fallback it reaches (the reviewed head) is covered by `(cw-no-walk)`, a run with no local worktree to walk in.
- The skill suite's gh stub now answers `gh api` with `{}`, for its one `ci_wait=never` case (every other case passes `--no-wait`).
- `test_project_file.sh`: `set` with a bad value exits 2 (the suite's convention for an invalid result), not 1.
- Onboarding gains no question for the key, only a paragraph and a report line: asking it would change what onboarding does, beyond "list the key".

### Checks
Each suite on its own (`bash .agent/scripts/tests/<suite>`), the list from the handoff's grep over every changed script plus `test_skill_paths.sh`:
- `test_ci_wait_setting.sh`: `test_ci_wait_setting: 50 passed, 0 failed`
- `test_merge_pr_gate.sh`: `test_merge_pr_gate: 238 passed, 0 failed`
- `test_merge_pr.sh`: `=== Results: 187 passed, 0 failed ===`
- `test_merge_pr_skill.sh`: `test_merge_pr_skill: 138 passed, 0 failed`
- `test_merge_pr_root_resolution.sh`: `=== Results: 6 passed, 0 failed ===`
- `test_project_file.sh`: `=== Results: 719 passed, 0 failed ===`
- `test_project_registry.sh`: `=== Results: 423 passed, 0 failed ===`
- `test_skill_paths.sh`: `test_skill_paths: 288 passed, 0 failed` (after 78da816a; the first run had 3 failures, fixed there)
- `test_adapter.sh` 267/0, `test_capture.sh` 41/0, `test_checkpoint_269.sh` 43/0, `test_design_anchors.sh` 82/0, `test_discover_governance.sh` 32/0, `test_dispatch_phase.sh` 244/0, `test_fresh_clone_no_project.sh` 26/0, `test_gh_create_issue.sh` PASS 88 FAIL 0, `test_gh_create_pr.sh` PASS 113 FAIL 0, `test_package_issue_loop.sh` 228/0, `test_precommit_hook_path.sh` 19/0, `test_project_documents.sh` 204/0, `test_project_integration_audit.sh` 286/0, `test_pr_status.sh` 3/0, `test_records_write_gate.sh` 68/0, `test_register_project.sh` 426/0, `test_session_start_layer.sh` 52/0, `test_sitrep_checks.sh` 305/0, `test_sitrep_root.sh` 93/0, `test_user_tier_guard.sh` 64/0, `test_validate_workspace_stale.sh` 126/0, `test_worktree_create.sh` PASS 113 FAIL 0, `test_worktree_enter_stderr.sh` 35/0, `test_worktree_main_root.sh` 250/0, `test_worktree_remove.sh` 138/0
- `test_ros2_colcon.sh`: `=== Results: 1688 passed, 1 failed, 0 skipped ===`. The failure is not from this branch: "add-distro: the root holds a directory per distro" compares `ls -A` output with C-locale order, and under this shell's `LC_ALL=en_US.UTF-8` `ls -A` sorts `.repos-manifest` after `fakefox2` (checked directly: C gives `.repos-manifest fakefox fakefox2`, en_US gives `fakefox fakefox2 .repos-manifest`). The assertion came with b9d89a1c (flat root gains a distro); this branch does not touch the suite or the ros2_colcon type.
- shellcheck ran through the commit hooks on every commit (passed).
- Full pre-commit pass and the other suites left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 22:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-550 at `dc6e862a`
**Base**: origin/main
**Depth**: Deep (reason: merge-gate enforcement script `merge_pr.sh`, 23 files, about 1200 lines; scope: the merge-script part, commits fb05d4c7..78da816a)
**Must-fix**: 0 | **Suggestions**: 7
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Specialists: static analysis (shellcheck --severity=warning on the changed scripts and suites: clean), governance, plan drift, Claude adversarial, cross-model (gemini: complete, 2 must-fix claimed; codex: complete, 2 must-fix claimed; all four judged by the lead as below). `test_ci_wait_setting.sh` re-run: 50 passed, 0 failed. No other suite run.

Checked and sound: no path skips the CI wait unless the root's value is `never` (every unresolvable kind falls to `wait`; `ci_wait_project_of_root`'s swallowed rc 2 cannot occur because a malformed registry stops the script earlier); the value is read from `ROOT_DIR` (main checkout) by both `merge_pr.sh` and `ci_wait.sh`, and both M1 tests run a worktree copy in both directions; the exit-2 refusal precedes Step 1 (cw-bad checks origin unchanged); the walk refactor is equivalent; `PKG_WT_PROJECT` and `_PROJECT_SEL` are already resolved instance names, so `merge_pr.sh` and `ci_wait.sh` read the same file; the ADR-0005 note and ADR-0004 cell match the owner-approved text verbatim; no text claims a local full pass or post-merge CI for a project under `never`, none says "CI runs after the merge and on a schedule", no real project named. Dismissed: Gemini's ADR-0008 objection to editing ADR-0004's cell (the owner approved the in-place amendment, O4 and O-1); the hard-coded `never` assertion in `test_ci_wait_setting.sh` (the plan asks for it).

### Findings
- [x] (suggestion) Make the final branch fail closed: `elif [[ "$CI_WAIT" == never ]]` plus an `else` that exits 2, so a future empty `CI_WAIT` can never skip the wait — `.agent/scripts/merge_pr.sh:2306`
- [x] (suggestion) Under `never` the review hold reads `_ci_poll_state`, which also needs the commit `/status` API (CI only); a failing status read ends in a `review-unreadable` refusal after the grace period although the check-runs were read; read only the check-runs for the hold (codex, gemini) — `.agent/scripts/merge_pr.sh:2329`
- [x] (suggestion) No-walk fallback is `HEAD_REVIEWED` even when this run committed nothing; then `HEAD_NOW` is safe and newer, and `wait` mode reads it; use it when `_RUN_COMMITTED_SHAS` is empty (codex) — `.agent/scripts/merge_pr.sh:2319`
- [x] (suggestion) Empty review SHA under `never` polls `error|` for the full grace period, then refuses naming an empty SHA; refuse at once with a clear message — `.agent/scripts/merge_pr.sh:2318-2328`
- [x] (suggestion) Plan asked for the same assertions in project and workspace sandboxes; a project-kind invalid `ci_wait` through `merge_pr.sh` (exit 2, nothing pushed) is not tested — `.agent/scripts/tests/test_merge_pr_gate.sh:3351`
- [x] (suggestion) The inserted `workspace_settings` sentence now precedes "The registry has no such fallback", so "such fallback" reads as referring to it; move the sentence after the registry one — `docs/design.md:438-441`
- [x] (suggestion) Scoping the whole re-fetch CI bullet to `wait` also drops, under `never`, its rule that a failed check-run fetch is never said as "no CI"; keep that reporting rule for both values — `.claude/skills/run-issue/SKILL.md:1074`

## Implementation
**Status**: complete
**When**: 2026-12-01 23:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-550 at `43b23cba`
**Addressed**: Local Review (Pre-Push) at `dc6e862a` (2026-12-01 22:58 -05:00)
**Commits**: bea5c39c, 3cf49cde, 94861880, 02c4c44d, 736d1b2e, 2c2f48e8, 3d304a1f, 43b23cba

### Actions
- [x] S1 fail closed on a ci_wait that is neither wait nor never: refused with exit 2 right after the read, before Step 1 pushes, and the CI wait's last branch is now `elif never` plus an `else` that exits 2 (unreachable while the early check holds); tests cw-odd '' and 'Never' (the pre-pass code exited 0 on both) — `.agent/scripts/merge_pr.sh` (bea5c39c)
- [x] S2 under never the hold reads only the check-runs (`_ci_review_poll_state`; the excluded-run filter is shared with `_ci_poll_state` as `_ci_excluded_verdicts`); tests cw-status-fails-finished/-running — `.agent/scripts/merge_pr.sh` (3cf49cde)
- [x] S3 no walk and no own commit: the hold reads HEAD_NOW, else the reviewed head; test cw-no-walk-newer, with a gh-stub fixture for the later `--json headRefOid` read — `.agent/scripts/merge_pr.sh` (94861880)
- [x] S4 no review SHA at all: refused at once with a message naming why, nothing polled; test cw-no-sha — `.agent/scripts/merge_pr.sh` (02c4c44d)
- [x] S5 project-kind invalid ci_wait through merge_pr.sh: exit 2, project origin unchanged, no merge, with a control run proving Step 1 pushes in that sandbox — `.agent/scripts/tests/test_merge_pr_gate.sh` (736d1b2e)
- [x] S6 the workspace ci_wait sentence moved after "The registry has no such fallback"; the main-branch sentences are unchanged again — `docs/design.md` (2c2f48e8)
- [x] S7 the re-fetch CI bullet's reporting rule (a failed check-run fetch never said as no CI or passed) holds under both values; only its holds are scoped to wait; the skill-paths pin updated and a new pin added — `.claude/skills/run-issue/SKILL.md` (3d304a1f)
- [x] Host decision, not from the review: the add-distro assertion lists the root with `LC_ALL=C ls -A`, so it no longer depends on the locale's collation — `.agent/scripts/tests/test_ros2_colcon.sh` (43b23cba)

### Checks
- The S1-S4 tests were also run against the pre-fix scripts: all six fail there (cw-odd x2, cw-status-fails x2, cw-no-walk-newer, cw-no-sha), so each pins its change.
- Suites run, each on its own (four at a time through xargs -P 4): test_merge_pr_gate.sh 246 passed, 0 failed; test_merge_pr.sh 187 passed, 0 failed; test_merge_pr_root_resolution.sh 6 passed, 0 failed; test_merge_pr_skill.sh 138 passed, 0 failed; test_checkpoint_269.sh 43 passed, 0 failed; test_project_documents.sh 204 passed, 0 failed; test_dispatch_phase.sh 244 passed, 0 failed; test_package_issue_loop.sh 228 passed, 0 failed; test_records_write_gate.sh 68 passed, 0 failed; test_worktree_main_root.sh 250 passed, 0 failed; test_user_tier_guard.sh 64 passed, 0 failed; test_project_registry.sh 423 passed, 0 failed; test_skill_paths.sh 289 passed, 0 failed; test_ros2_colcon.sh 1689 passed, 0 failed, 0 skipped (under LC_ALL=en_US.UTF-8).
- Every commit used SKIP=validate-script-tests; every other hook ran. The full pre-commit pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 23:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-550 at `78895027`
**Base**: origin/main
**Depth**: Deep (reason: merge-gate enforcement script `merge_pr.sh`; whole-part classification kept for the fix round; scope: the merge-script part, fix round 40c2641d..43b23cba, then the whole part fb05d4c7..43b23cba)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Specialists: static analysis (shellcheck --severity=warning on merge_pr.sh, _ci_wait_setting.sh, ci_wait.sh and the three touched suites: clean), governance and plan drift (fix round touches no ADR; design.md change is a sentence move; no new script, so no script_reference row owed), Claude adversarial (no must-fix), cross-model (gemini: complete, 1 must-fix claimed; codex: complete, 1 must-fix claimed; both judged by the lead as below). No suite run.

Round 1 closed: S1 early exit 2 plus fail-closed `else` (cw-odd); S2 `_ci_review_poll_state` reads check-runs only (cw-status-fails-*); S3 HEAD_NOW when nothing committed (cw-no-walk-newer); S4 immediate refusal on no SHA (cw-no-sha); S5 project twin with a control run (cw-project-bad); S6 sentence moved; S7 reporting rule under both values, pinned in test_skill_paths.sh. `wait` unchanged: `_ci_excluded_verdicts` is the old jq program verbatim, called with the same `|| echo ""`; the `wait` branch condition and fallback are as before for every value past the early check. 43b23cba is a test-only locale fix.

Dismissed: gemini's swallowed rc 2 of `ci_wait_project_of_root` (round 1: a malformed registry stops the script earlier, and the fallback is `wait`, the safe side); its ADR-0004 edit objection (owner approved, O-1); `ci_wait.sh` ignoring an empty flag beside a valid one (no wrong action); the run-issue "no CI" clause wording (the never paragraph already says results are said as they are); extra path-error test coverage (nit).

### Findings
- [x] (suggestion) `_ci_review_poll_state` takes an empty body, `{}` or a page with null or missing `check_runs` as a clean read (verified: each gives `{"check_runs":[]}` rc 0), which clears the never-path review hold, a held one included; return `error|` unless every page carries a `check_runs` array, add a test, and change the skill suite's gh stub from `{}` to `{"check_runs":[]}` (codex) — `.agent/scripts/merge_pr.sh:1918`
- [x] (suggestion) Stale stub comment: the never path no longer reads the commit status since 3cf49cde — `.agent/scripts/tests/test_merge_pr_skill.sh:79`

## Implementation
**Status**: complete
**When**: 2026-12-02 00:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-550 at `049502a7`
**Addressed**: host full pass at 78895027 (Checkpoint: host handoff, failed on 78895027, contains main e1cd7e21); Local Review (Pre-Push) at `78895027` (2026-12-01 23:52 -05:00)
**Commits**: 46ad1e83, 2c807668, 049502a7

### Actions
- [x] F1 Full pass: failed on 78895027, contains main e1cd7e21 -- `test_script_tests_hook_scope.sh` 389 passed, 1 failed: `test_ci_wait_setting.sh` derives a real repo root but had no ROOT_READERS entry. Added `[test_ci_wait_setting.sh]=".agent/scripts .agent/project_types .agent/workspace_settings"` (it copies `_ci_wait_setting.sh`, `ci_wait.sh`, `_project_registry.sh` and the single_project type into its sandbox, and reads the tracked `.agent/workspace_settings` in place) and listed `.agent/workspace_settings` among the literal-file prefixes; the branch already contains e1cd7e21, so no merge was needed — `.agent/scripts/tests/test_script_tests_hook_scope.sh:203` (049502a7)
- [x] S1 `_ci_review_poll_state` answers `error|` unless every page carries a `check_runs` array (empty body, `{}`, null or missing `check_runs` no longer release the never-path hold); gate cases `cw-malformed-{empty,object,null-array,page-missing}` added; skill suite's gh stub answers `{"check_runs":[]}` — `.agent/scripts/merge_pr.sh:1914` (2c807668)
- [x] S2 stale stub comment corrected: the never path reads the review commit's check-runs only, no commit status — `.agent/scripts/tests/test_merge_pr_skill.sh:79` (46ad1e83)

### Notes
- `_ci_poll_state` (the `wait` path) keeps the same lenient parse, unchanged as instructed. It deserves the same guard: under `wait`, a `{}` check-runs answer with green commit statuses reads as success with no excluded run, which releases the review hold the same way. Not changed here because it is not provably behaviour-preserving within the existing tests: the gate suite's gh stub answers `{}` for any check-runs path without a fixture, and wait-path cases may rely on that default.

### Suites run (each on its own; full pass left to the host)
- test_merge_pr.sh: `=== Results: 187 passed, 0 failed ===`
- test_merge_pr_gate.sh: `test_merge_pr_gate: 250 passed, 0 failed`
- test_merge_pr_skill.sh: `test_merge_pr_skill: 138 passed, 0 failed`
- test_merge_pr_root_resolution.sh: `=== Results: 6 passed, 0 failed ===`
- test_checkpoint_269.sh: `test_checkpoint_269: 43 passed, 0 failed`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_dispatch_phase.sh: `test_dispatch_phase: 244 passed, 0 failed`
- test_records_write_gate.sh: `test_records_write_gate: 68 passed, 0 failed`
- test_package_issue_loop.sh: `test_package_issue_loop: 228 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 289 passed, 0 failed`
- test_worktree_main_root.sh: `test_worktree_main_root: 250 passed, 0 failed`
- test_project_registry.sh: `=== Results: 423 passed, 0 failed ===`
- test_user_tier_guard.sh: `test_user_tier_guard: 64 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 398 passed, 0 failed`
- test_ci_wait_setting.sh: `test_ci_wait_setting: 50 passed, 0 failed`

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 00:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-550 at `d36f303a`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff; whole-part tier kept: merge-gate enforcement script `merge_pr.sh`; scope: round 2 findings S1, S2 and the fix diff 2dc80e0c..049502a7)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Specialists: static analysis (shellcheck --severity=warning on merge_pr.sh and the three touched suites: clean), lead's own adversarial read of the fix diff; cross-model: skipped (round-3 convergence check, per handoff). No suite run (host runs the full pass).

Checked:
- S1 closed: `_ci_review_poll_state` now answers `error|` unless every slurped page is an object with a `check_runs` array. Probed the jq guard directly: empty body, `{}`, `{"check_runs":null}`, a good page followed by `{"total_count":0}`, `[]` and non-JSON all exit non-zero with no output; two good pages merge to one array. A failed `gh` gives empty stdout, which the guard also refuses. Four new gate cases cover empty, object, null-array and page-missing.
- S2 closed: the skill suite's gh stub comment now says the never path reads no commit status, and the stub answers `{"check_runs":[]}`, which the new guard requires.
- F1 truthful: `test_ci_wait_setting.sh` reads from `REAL_ROOT` exactly `_ci_wait_setting.sh`, `ci_wait.sh`, `_project_registry.sh` (under `.agent/scripts`), `.agent/project_types/single_project`, and the tracked `.agent/workspace_settings` (parsed in place and checked with `git ls-files`). The entry names those three prefixes. `.agent/workspace_settings` is a tracked file, not a directory, so it belongs in `LITERAL_FILE_PREFIXES`; without it the coverage check would probe `.agent/workspace_settings/coverage-probe.txt`.
- The wait path is unchanged: the only `merge_pr.sh` hunk is inside `_ci_review_poll_state`; `_ci_poll_state` is not in the diff.
- Note, not a finding of this change: `_ci_poll_state` (wait path) has the same malformed-answer gap, from before this work. Follow-up, not must-fix here: it is how every merge behaves today, and the change neither introduces it nor breaks an ordinary case.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 00:14 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 3 of the pre-push review approved with no findings and the full pass passed; publish is in the host's table)
**After**: publish
**Decision**: publish

Full pass: passed on d36f303a, contains main e1cd7e21

The pass ran every hook with no SKIP over the branch's changed files; the script-test suites all passed. It ran while the round 3 review was being written, against the step's "never alongside the review"; the only commit since the pass's head is that review's record commit (8c266fa4), so the code that is pushed is the code that passed.

The pass before this one failed (on 78895027: `test_script_tests_hook_scope.sh`, 389 passed, 1 failed, no ROOT_READERS entry for the new `test_ci_wait_setting.sh`). It went back as finding F1 in the second fix round, recorded in that round's `## Implementation` entry (d36f303a), and was fixed in 049502a7.

Decisions listed to the owner for veto during this part: all review suggestions of rounds 1 and 2 fixed rather than shipped; the locale fix for one assertion of `test_ros2_colcon.sh`, failing on unchanged main on this machine, rides on this branch (43b23cba); the malformed check-runs answer in the `wait` path (`_ci_poll_state`), which predates this work, stays out of this pull request as a follow-up (round 3 review's judgement).

## Integrated Review
**Status**: complete
**When**: 2026-12-02 00:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #642 at `00e1d8ce`
**Sources**: 2 (Local Review (Pre-Push) @ `d36f303a` (covers 00e1d8ce via bookkeeping: 8c266fa4 and 00e1d8ce touch only this issue's progress.md), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

Scope: the merge-script part of issue 550 only (entries after the owner's `plan` `proceed` checkpoint of 2026-12-01 22:27). `fetch_pr_reviews.sh --pr 642` found 0 reviews, 0 inline comments and 0 conversation comments; no Copilot review was requested. `review_progress.sh sources` at head 00e1d8ce returned no open local findings, no candidates and no dropped entries.

Timeline of this part: round 1 (`dc6e862a`, 7 suggestions) and round 2 (`78895027`, 2 suggestions) are all ticked, each fixed in a recorded `## Implementation` entry; the host full pass failure on 78895027 (F1, `test_script_tests_hook_scope.sh`) was fixed in 049502a7; round 3 (`d36f303a`) approved with no findings, and the full pass passed on d36f303a (publish checkpoint).

CI at this triage (fetched 2026-12-02 00:16): 10 check-runs on 00e1d8ce over two workflow runs; `Validate Documentation` succeeded in both; `Lint (pre-commit)`, `Validate Adapter Contract` and `repos-manifest tests (#267 prototype)` (Python 3.10, 3.14) still running in both. No failure seen.

Recorded follow-up, not an open finding of this pull request: the `wait` path's `_ci_poll_state` takes a malformed check-runs answer (`{}`, missing `check_runs`) as a clean read, as the never path did before 2c807668. It predates this work and is how every merge behaves today; round 3 review's judgement, listed in the publish checkpoint (00e1d8ce).

### Findings
No open findings: every finding of this part's three pre-push rounds is closed, and the pull request has no reviews or comments.

### False positives
None.

## Local Review
**Status**: complete
**When**: 2026-12-02 00:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #642 at `00e1d8c`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 1

Codex ran to completion (EXIT=0) on the pull request's title, URL and diff only. It returned no must-fix and two suggestions. The lead dropped one: the test that fixes the workspace's tracked value at `never` is what the plan asked for (plan.md, Verification), and a change of policy fails it loudly, not silently. The size signal alone (+2230 -987, 27 files, ADR edits) gives Deep.

### Findings
- [ ] (suggestion) The ADR-0004 table row says CI and branch protection are "not a merge-time gate" under `never`, but `merge_pr.sh` still merges through `gh pr merge`, so a hosting service's required status checks still gate it. That holds for any project whose repository requires checks (the workspace repository requires none today). Say that `never` stops only the script's own CI wait. — `docs/decisions/0004-enforcement-hierarchy-for-agent-compliance.md:33`

## Integrated Review
**Status**: complete
**When**: 2026-12-02 00:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #642 at `00e1d8c`
**Sources**: 2 (Local Review @ `00e1d8c` (Codex, cross-model, approved), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

Second triage, after the cold read. GitHub: 0 reviews, 0 inline comments, 0 conversation comments on the pull request (fetched 00:18). CI at `00e1d8c`: Validate Documentation and Validate Adapter Contract pass in both runs; Lint (pre-commit) and the two repos-manifest test jobs (Python 3.10, 3.14) still pending in both runs; none failed. The local branch is 2 commits ahead of the pull request head, both `.agent/work-plans/issue-550/progress.md` only (bookkeeping).

### Findings
- [x] (suggestion, Local Review @ `00e1d8c`; OWNER DECISION, not for a fix pass: the cell and the ADR-0005 note are text he approved word for word at the plan checkpoint, 2026-12-01) Valid, low severity. The new ADR-0004 cell says CI + branch protection is "not a merge-time gate for a root that chose `never`". `ci_wait=never` only skips `merge_pr.sh`'s own CI wait (lines 1800-1804); the merge still goes through `gh pr merge "$PR_NUMBER" ... --merge` (line 2488), no `--admin`, so a repository whose rules require status checks still holds the merge at the hosting service, and branch protection (pull request required, no force push) applies either way. True for the workspace today only because its repository requires no checks (checked: classic protection on main is absent, rulesets on main are deletion, non_fast_forward, pull_request). The ADR-0005 note has the same imprecision ("For a root that chooses `never`, CI is not a gate on the merge"), as do `docs/design.md:971-973` and the 0004 register row at `docs/design.md:1121`, which echo it. Proposed minimal rewording for him: ADR-0004 cell: "Enforcement at merge time for a root whose `ci_wait` is `wait`; for a root that chose `never`, the merge script does not wait for CI, and CI holds the merge only where the hosting service itself requires the checks (ADR-0005 note, 2026-12)." ADR-0005 note: "Note (2026-12, issue 550): whether a merge waits for CI is each root's choice (`ci_wait`: `wait`, the default, or `never`). For a root that chooses `never`, the merge script does not wait for CI, and CI holds the merge only where the hosting service itself requires the checks: the workspace, whose repository requires none, backs that with its local full pass before the merge; a project that chooses it, without required checks, has only what its own CI checks after the merge, if it runs there. The layering is otherwise unchanged." If he takes it, `docs/design.md:971-973` follows ("the script does not wait for CI, and CI holds the merge only where the hosting service itself requires the checks") and the register row's "CI is a merge-time gate only for a root whose `ci_wait` is `wait`" becomes "the merge script waits for CI only for a root whose `ci_wait` is `wait`". — `docs/decisions/0004-enforcement-hierarchy-for-agent-compliance.md` (deferred: owner, 2026-12-02: merge now, reword in part 3 (the CI workflow triggers pull request of issue 550))

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-02 09:52 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

Full pass: passed on d36f303a, contains main e1cd7e21

The owner's answer, verbatim, to "Q1 Reword these sentences, and if so before or after merging pull request 642?": "Merge now, reword in part 3 (Recommended)". The option's text as shown to him: "Merges pull request 642 as it stands (your merge answer). The proposed wording goes into the plan of the issue's last pull request (part 3, the CI workflow triggers), and F1 is ticked as deferred to it. Until then main carries the imprecise sentences."

The dialog showed him the one open finding (the Codex cold read's suggestion on the ADR-0004 cell and the ADR-0005 note), both sentences as they stand and as proposed in the integrated review of 2026-12-02 00:20, and that two lines of the design document would follow.

Checked before the merge: no pass was run again, the line above is the publish checkpoint's and still stands (`_bookkeeping.sh --review` from d36f303a to the head exits 0; origin/main after a fetch is still e1cd7e21 and the head contains it; the branch touches nothing under `tools/repos-manifest/`). `fetch_pr_reviews.sh --pr 642`: 0 reviews, 0 comments; CI: all 10 check-runs succeeded. The cold read already ran for this pull request (`cold_read=yes`).

Carried to part 3 (the CI workflow triggers): the proposed rewording of the ADR-0004 cell, the ADR-0005 note, `docs/design.md` 971-973 and the ADR-0004 register row, as the integrated review gives it.

Outside reviewers: Codex (cold read) ran, no must-fix, one suggestion (this one). Gemini and Codex ran in pre-push rounds 1 and 2. Copilot not requested.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 10:45 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan itself says part 3's "own plan revision follows when it starts", and the owner's merge answer on pull request 642 adds work to it; revise is in the host's table)
**After**: plan
**Decision**: revise

Pull request 642 (the merge-script part) merged on 2026-12-02; parts 1 (pull request 619) and 2a (pull request 639) merged before it. The issue is still open because part 3, the CI workflow triggers, is not delivered. The owner started this part: "Start 550 in the background." (2026-12-02).

The plan (c7baaaa4) names part 3 in one paragraph only and says its own revision follows when it starts, so proceed is not open. The revision must also carry the owner's answer at pull request 642's findings checkpoint, "Merge now, reword in part 3": the rewording of the ADR-0004 "CI + branch protection" cell, the ADR-0005 note, docs/design.md's lines that echo them and the ADR-0004 register row, as proposed in the integrated review of 2026-12-02 00:20.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 11:20 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-550/plan.md` at `3577dd91`

Revision for the last part of the issue (the CI workflow triggers), as one pull request that closes it; the delivered parts (619, 639, 642) are marked and kept short. `validate.yml` becomes push to main, one daily cron, manual run, with a cancelling concurrency group (owner answer O3, no path filters, Python 3.10 and 3.14 kept); no change to the sit-rep script (it already counts push, schedule and manual runs). Carries the deferred ADR rewording with this part's clause combined, in full text for approval by name, plus the texts the triggers make false (address-findings, the dispatch handoff, comments, design) and a new text-pinning suite for the workflow file. O3's words hold no "pulled on every machine" condition: it is the host's 2026-12-01 ordering; met on this machine, the other machine is listed as a question. Questions: Q1 ADR wording, Q2 instruction-file edits, Q3 other machine pulled.

## Plan Review
**Status**: complete
**When**: 2026-12-02 10:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #550 — Revisit CI so it keeps catching defects without stalling merges
**Plan**: `$WS_ROOT/.agent/work-plans/issue-550/plan.md` at `3577dd91`
**Branch**: `feature/issue-550`

Repository: rolker/agent_workspace. Independent review of the Part 3 revision (the CI workflow triggers, one pull request that closes the issue). Parts 1, 2a, 2b are merged and not reviewed. Checked against the files on this branch (main 43054fe3 merged), `gh api` reads of the rulesets and branch protection (2026-12-02), the issue body and comments, and the timeline's owner answers (A and O3 at 2026-11-30 12:12, QA/QB at 2026-12-01 15:04, the 642 findings checkpoint at 2026-12-02 09:52 and the Integrated Review at 00:20).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One workflow file, text edits, two ADR sentences, design, one new suite: right size for one pull request. Stays inside O3 and does not take up the pickerel CI (background only, as told). |
| Issue alignment | Needs work | Carries A, O3 and "Merge now, reword in part 3" with full final text. But the pull request closes the issue and the issue's Done-when ("the median wait for a docs-only PR and for a code PR is measured before and after") is met nowhere (finding 1). Serves, as checked: README "A safeguard has to earn its cost" (a bullet of "Quality of the work") and "Light touch" (the section is "Light touch on projects", about project footprint, which this part does not touch; finding 6); `docs/design.md#merge-gate` and `#rules` exist. |
| File targeting | Needs work | `address-findings/SKILL.md:207-209` missed (finding 3). The hook-scope choice left open is in fact forced by `test_script_tests_hook_scope.sh` (finding 2). |
| Consequences | Needs work | The verified-true list checks out (below). Gaps: finding 3; the workspace's `ci_wait=wait` becomes unusable after this part and the setting file does not say so (finding 5). |
| Principle alignment | Needs work | "Know whether it works": the plan verifies the triggers, not whether the change helped; the earlier plan's catch-rate look-again (revision 7d9dc50a: "Part 3 adds a roadmap deferral") was dropped without a record (finding 1). "Keep one current design": sections named and edited in the same pull request. "Test what breaks": new suite with a negative case. |
| ADR compliance | Good | ADR-0004/0005 text asked by name (Q1); ADR-0017 design edits in the same pull request; ADR-0013 entries. ADR text accuracy checked (finding 7, nits for the owner's reading only). |
| ROS conventions | N/A | Workspace plan. |

Verified as the plan states: `validate.yml` triggers, jobs, `SKIP` list and matrix; one ruleset `require_pr` on `~DEFAULT_BRANCH` with `deletion`, `non_fast_forward`, `pull_request` only, classic protection 404, repository public, so no required check names a job. `sitrep_ci_main.sh:198` counts `push`, `schedule`, `workflow_dispatch` and reads `--branch <default>` only; the cited `test_sitrep_ci_main.sh` lines exercise all three. run-issue steps 4 (523), 9 (1022-1095) and 11 (1605-1612) scope every CI hold to `ci_wait` = `wait`; `triage-reviews` 440-460 records `**CI**: none` as "no check ran" and never `all-pass`; `host_standing_rules.md` rows 27, 32, 76-80 hold. The no-check-run path: under `never`, `merge_pr.sh` (1800-1804) reads no CI verdict and its review hold reads check-runs only, so a head with none holds nothing; under `wait` (a project) a head with no check-runs ends `no-ci` or `never-registered` as today, unaffected because the workspace's workflow is not a project's. The ADR lines (0004:33, 0005:43) and design lines (199, 186-192, 971-973, 1121-1122) are where the plan says. The rewording carried matches the 00:20 Integrated Review's proposal, with this part's clause added as S1 of the earlier review placed it. The roadmap Path 3 line needs no edit.

### Findings

1. **[Issue alignment] must-fix** — The pull request says `Closes #550`, but the issue body's Done-when, still unedited, asks for "the median wait for a docs-only PR and for a code PR ... measured before and after". Plan revisions 4f0dd8de and 7d9dc50a had a "Wait before / Wait after / Catch rate" section ("posted on the issue when 2b is published"; "Part 3 adds a roadmap deferral to look at the count after a few weeks"). Revision 2b78a7d3 dropped it, and no measurement was posted: the issue has four comments, none with one, and the bodies of pull requests 619, 639 and 642 give none. The issue review's action to rewrite Done-when (entries of 2026-11-30 and 2026-12-01) was not carried either. Resolution: add a step that posts the before baseline (validate.yml run durations on pull-request heads before 2b, from `gh run list`, split docs-only and code) and the after (0 minutes of CI wait in `merge_pr.sh` for a workspace merge since 642, plus the host's pre-merge pass cost) on the issue before it closes. Or put a Done-when change to the owner. Either way, say where the catch rate is looked at again (the roadmap's Path 3 line "Defects found after a merge are counted", or a deferral).
2. **[File targeting / Tests] should-fix** — The plan leaves open whether `.github/workflows/` enters the `validate-script-tests` hook's `files:` scope, with "or the suite is left to the host's pass and CI's all-files run" as an alternative. That alternative does not exist. The regex (`.pre-commit-config.yaml:109`) does not cover `.github/workflows/`. `test_script_tests_hook_scope.sh` requires a `ROOT_READERS` entry for a suite that reads the real root, and checks every declared prefix against that regex (lines 300-345), so the new suite's entry fails until the regex gains the path. `suites_for_files.sh` also takes only in-scope files into its vocabulary, so a change to `validate.yml` alone would map to no suite. Decide it in the plan: add `\.github/workflows/` to the regex, with a literal-file or directory prefix in the guard (`LITERAL_FILE_PREFIXES` if it names the file), and update the scope lists in the `run_script_tests.sh` header (143-145) and the hook comment.
3. **[Consequences] should-fix** — `address-findings/SKILL.md:207-209` says "after publish CI checks every push it runs on (a gate on the merge only where the root's `ci_wait` is `wait`...)". For the workspace no CI runs on a pull request's pushes after this part, so a dispatched fix pass is told something false about what checks its commits. The plan's grep missed it because "CI checks every" and "push" fall on different lines. Add it to the table (and re-grep with line-joined text at implementation).
4. **[Consequences] suggestion** — Verification 6(b) starts a manual run on `main`, in the same concurrency group (`validate-refs/heads/main`) as 6(a)'s push run. If started before (a) finishes, it cancels the push run, so the merge commit's push run proves only that it started. Run (b) after (a) completes. For (c), read the event, not the latest verdict: `gh run list --workflow validate.yml --event schedule --limit 1`. The sit-rep's `ci_main=` names whichever run is newest, which may be a later push.
5. **[Consequences] suggestion** — After this part the workspace's `ci_wait=wait` is no longer a working choice. No check registers on a workspace pull request, so `merge_pr.sh` waits 120 s and refuses (its header's known gap (1): a workflow that runs only on other events still counts). `.agent/workspace_settings` presents `wait` as the plain alternative. One comment line there ("the workspace's CI runs on no pull request; `wait` here needs the pull-request trigger back"), or a clause in the Merge gate bullet, keeps that coupling visible. `test_ci_wait_setting.sh` pins `never` today, so a change fails loudly, but without the reason.
6. **[Issue alignment] suggestion** — Serves: the README's goals are sections, and "Light touch on projects" is about the footprint left in a project, which this part does not affect. Cite "Quality of the work" ("A safeguard has to earn its cost") and drop or replace "Light touch".
7. **[ADR compliance] nit, for the owner's reading of Q1 only (not a plan change)** — "CI holds the merge only where the hosting service itself requires the checks" is accurate at the ADR's level. In `merge_pr.sh` the mechanism is a refusal, not a wait: `gh pr merge` (2488, no `--admin`) refuses while a required check is pending, the script retries once and ends "Merge failed", after it has pushed its record. "a project that chooses it ... has only what its own CI checks after the merge" leaves out a project whose CI runs on pull requests: that result is still shown in the dialog (run-issue step 9), only not waited for. That clause is 642's approved text, kept unchanged.
8. **[Consequences] nit** — The fact "its own pushes and its pull request start no CI" holds for this branch. Branches cut before the merge still carry the old file, so their pushes to `feature/**` keep starting CI until main is merged in (run-issue step 8). Their `**CI**` reads `all-pass`/`failures-noted` rather than `none` for a while. Harmless; one line in the Facts avoids surprise.

### Summary

The trigger change, the concurrency group and the ADR text are accurate against the workflow, the rulesets, the sit-rep script and the merge script. The loop's `**CI**: none` and `never` paths already handle pull requests with no check-runs. The plan is not ready only because it closes the issue with its Done-when (median wait before and after) unmet and unrecorded (finding 1). Two concrete file-targeting gaps (2, 3) should be folded in at the same revision. The rest are small.

### Recommended Actions

- [ ] Plan how the issue's Done-when is met before `Closes #550` (post the before/after wait, split docs-only and code), or put a Done-when change to the owner; name where the catch rate is looked at again (finding 1).
- [ ] Decide the hook scope now: `.github/workflows/` into the `validate-script-tests` regex, the guard's prefix entry, and the `run_script_tests.sh` header and hook comment scope lists (finding 2).
- [ ] Add `address-findings/SKILL.md:207-209` to the texts made false (finding 3).
- [ ] Sequence verification 6(b) after 6(a) completes; check 6(c) by `--event schedule` (finding 4).
- [ ] One line on the workspace's `wait` no longer working, in `.agent/workspace_settings` or the Merge gate bullet (finding 5).
- [ ] Serves: cite "Quality of the work" (finding 6).

## Checkpoint
**Status**: complete
**When**: 2026-12-02 10:56 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review of 925e4828 is needs-work with one must-fix and two should-fix; revise is in the host's table; this is the second host revise in a row at plan, so the next plan answer is the owner's)
**After**: plan
**Decision**: revise

The plan review's findings F1 to F6 go into the revision; F7 and F8 are carried to the owner with the ADR text at the next plan checkpoint.

Host decision on F1 (listed for the owner's veto): the issue's Done-when clause on waits is met, not dropped. The plan posts, as a signed comment on issue 550 before it closes, the wait before a merge for a docs-only and for a code pull request before and after, measured from GitHub's run records of pull requests merged before pull request 642 and from the timeline's own times after it, and names where the catch rate is looked at again: the roadmap's Path 3 line "Defects found after a merge are counted, so it is known what a lighter level or a removed step costs". Undoing it: delete one comment.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 10:58 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-550/plan.md` at `400379f7`

Revision answering the plan review of 3577dd91 (needs-work). F1: the Done-when's wait clause is met by a signed comment on the issue before the merge (before from `gh` run records of pull requests merged 2026-11-02 to 2026-12-01, docs-only vs code defined; after = merge-script wait none plus the host's local pass time, a median only if five or more have merged since); catch rate looked at again on the roadmap's Path 3 line, no issue opened. F2: `.github/workflows/` joins the validate-script-tests hook scope, new suite gets a ROOT_READERS entry, scope lists updated. F3: address-findings 207-209 and run-issue 1488-1489 added; second search made. F4: manual run only after the push run finished; schedule proved with `--event schedule`. F5: comment line in workspace_settings and a clause in the Merge gate text. F6: Serves cites "Quality of the work". F7 and F8 are listed for the owner. Q1 to Q3 kept; Q2 now also covers the hook configuration and the setting file comment. Note: the previous Plan Authored entry's When (11:20) was ahead of the machine clock (about 10:50).

## Plan Review
**Status**: complete
**When**: 2026-12-02 11:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #550 — Revisit CI so it keeps catching defects without stalling merges
**Plan**: `$WS_ROOT/.agent/work-plans/issue-550/plan.md` at `400379f7`
**Branch**: `feature/issue-550`

Repository: rolker/agent_workspace. Second review of the Part 3 plan (the CI workflow triggers, one pull request that closes the issue), scoped to whether F1 to F8 of the review of `3577dd91` are answered and whether the revision added a defect. Checked against the files on this branch and read-only `gh` queries run 2026-12-02 (the step 7 queries over all 93 workspace pull requests merged 2026-11-02 to before pull request 642, and the commits of four of them).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged in size; carries "Merge now, reword in part 3" and A, does not take up the pickerel CI (background only). |
| Issue alignment | Needs work | F1 is now a plan step and the order (comment before the merge, `Closes #550`) is sound, but the "before" measurement the step defines reports the wrong run as the wait (finding 1). Serves, as checked: README `## Workspace goals`, "Quality of the work" (README.md:33), "A safeguard has to earn its cost" (:37); `docs/design.md#merge-gate` and `#rules` resolve; roadmap Path 3. F6 answered. |
| File targeting | Good | F2 and F3 answered (below). My own search found no further instruction text that assumes a pull request or a branch push starts the workspace's CI. |
| Consequences | Good | F4 and F5 answered. F8 carried to the owner. |
| Principle alignment | Needs work | "Verify before claiming": the signed comment would carry a mislabelled number and two claims about records that do not exist (findings 1, 2). |
| ADR compliance | Good | ADR text unchanged since the first review except the design Merge-gate echo's new clause, which matches the code (`MERGE_PR_CI_GRACE_SECONDS` default 120, `never-registered` refusal at merge_pr.sh:2313-2318). F7 carried to the owner. |
| ROS conventions | N/A | Workspace plan. |

F1 to F8, as answered:

- **F1** step 7 added; the queries are real and return what is named (`gh pr list ... --json number,mergedAt,headRefOid,files` gives 93 pull requests in the window, files at most 77 per pull request, so the 100-file cap is not hit; `gh run list --event pull_request --commit <sha>` returns a run for every one, back to pull request 416 on 2026-11-02). The docs-only/code split is workable: 17 or 18 of 93 docs-only (only pull request 607 changes between the two readings, nit in finding 3). Posting before the merge is the right order for an issue the merge closes. But the measured run is not the wait: finding 1.
- **F2** answered correctly. Read from the files: `\.github/workflows/` in the `files:` regex makes the guard's probe (`.github/workflows/coverage-probe.txt`) match and its `git ls-files` check find `validate.yml`; a directory-shaped prefix is right (not `LITERAL_FILE_PREFIXES`). `suites_for_files.sh` then takes `validate.yml` into its vocabulary. The `run_script_tests.sh` header list (143-146) is where the plan says. Two loud-failing details for the implementer, not a revision: drift check (b) (`test_script_tests_hook_scope.sh:640-665`) needs the new suite's text to name `.github/workflows/validate.yml` (or carry a `# covers:` line), and a ROOT_READERS entry is only valid if the suite matches the root-derivation scan's idioms (else "stale allowlist entry"). Suites that name `validate.yml` as a fixture (`test_sitrep_ci_main.sh`) will also map to the file by basename: harmless extra selection.
- **F3** answered: `address-findings/SKILL.md:206-209` and `run-issue/SKILL.md:1487-1489` are as quoted, the 1499 reason as quoted. Own search (`git grep` of push/PR/CI phrasings across `.claude`, `.agent/scripts`, `.agent/knowledge`, `.agent/templates`, `docs`, `.github`, `AGENTS.md`, `README.md`, `Makefile`, `.pre-commit-config.yaml`) found nothing new beyond the plan's list; `run-issue:481`, `:1345`, `sitrep:69`, `project_setting.sh:35`, `host_standing_rules.md:32`, design rows 205-209 ("make lint and CI run it again", still true on `main`) hold. Wording nit in finding 4.
- **F4** answered: (b) after (a) completes; group key `validate-${{ github.ref }}` gives `validate-refs/heads/main` for push, schedule and a manual run on main alike; (c) by `--event schedule`.
- **F5** answered: `.agent/workspace_settings` already has three comment lines, so the reader ignores a fourth; the Merge-gate clause is accurate.
- **F6** answered. **F7, F8** carried to the owner unchanged.

### Findings

1. **[Issue alignment] must-fix** — Step 7's "before" defines the wait as `updatedAt - createdAt` of the `pull_request` run on each pull request's final head, "which is what `merge_pr.sh` waited for under `wait`", and sets apart heads that are "only a progress-record commit ... where CI's walk-back is the only reading" as having no run. The records say the opposite. In the ordinary case the final head is the record commit pushed at the merge (pull requests 639, 619, 416: "progress: checkpoint for #..."; 491: "progress: defer the open suggestion at the owner's merge"), and it has its own run: 0 of 93 have none. `merge_pr.sh` did not wait for that run. It walked back over bookkeeping commits to the code head's finished run (merge_pr.sh:2163-2190). The merge came a median 0.2 minutes after the final head's run started, and in 80 of 93 before that run finished; only 13 merged after it. The plan's method gives a median of about 13.6 minutes and labels it the merge's wait. The issue's own Done-when evidence would then be a confident wrong claim in a signed comment. Resolution (the host's choice; one or two sentences of the step): measure the CI time on each pull request's last code commit, the walk-back target, and call it what it is, the CI time each code push cost, which the loop waited for before the merge question (`run-issue` step 9) or in `merge_pr.sh`. Optionally show beside it the time `merge_pr.sh` itself held the merge (`mergedAt` minus the final head's push, median about 12 s). Drop the empty "no run on the final head" bucket.
2. **[Issue alignment] suggestion** — Step 7's "after" cites two records that do not exist. (a) "the merge line `CI wait: never`": `merge_pr.sh` prints `ci_wait=never (<source>)` (:803) and "CI not read (ci_wait=never)" (:2420). Under `never` the review-in-progress hold can still wait (:2377-2430), so the honest figure is "no CI wait; the review hold remains". (b) "the host's local full pass duration is on the timeline ... quotes the figure from `progress.md`": `Full pass:` lines carry no duration (progress.md:1789, 1863; the formats at run-issue:1160-1162). Time this pull request's own full pass, or cite the recorded figure, about 4 minutes at 4 jobs (2026-11-13, `run-issue/SKILL.md:823`, `host_standing_rules.md:32`). Also "the count is made at the next sit-rep that finds the Path 3 line due, from red-main runs (`sitrep_ci_main.sh`)" claims a mechanism that does not exist. That roadmap line (roadmap.md:84) has no check, and Path 3's next line would be 83, not 84. `sitrep_ci_main.sh` reports the state of `main`, not a count. Say that the line names where it is looked at and that nothing counts it yet.
3. **[Issue alignment] nit** — The docs-only rule ("or is a Markdown file") and the code rule ("any ... `.claude/` ... file") overlap on `.claude/**/*.md`. Say which wins (only pull request 607 changes class). Without path filters, docs-only and code pull requests ran the same jobs, so the "before" split will show about the same time for both. One line in the comment saves a reader the puzzle.
4. **[Consequences] suggestion** — The replacement at `address-findings/SKILL.md:207-209` says "CI checks `main` after the merge" for every root. The skill also runs in project roots, where CI may run on pull requests only. Root-neutral words, for example "CI checks what the root's CI runs on (the workspace's: `main` after the merge)", keep it true everywhere. The `dispatch_phase.sh` handoff text is workspace-only (`type == workspace`, :625), so its wording is fine. Optional: `.agent/knowledge/agent_wait_patterns.md:26-35`'s generic `gh pr checks <N> --watch` example finds no checks on a workspace pull request now. It is referenced by no skill, so no edit is needed.

### Summary

F2 to F6 are answered correctly and completely, F7 and F8 are carried, and my own search found no further text that assumes a pull request starts the workspace's CI. The revision's new step 7 has the right shape and order, and its queries work, but it measures the wrong run. In the ordinary case the final head is the record commit pushed at the merge, which `merge_pr.sh` walked back past. So the signed comment meant to meet the Done-when would report about 13.6 minutes as a wait the merge script did not make (finding 1), with two citations of records that do not exist (finding 2). The fix is a few sentences in step 7, executed by the host.

### Recommended Actions

- [ ] Step 7 "before": measure the CI run on each pull request's last code commit (the walk-back target), label it as the CI time a code push cost, optionally show `merge_pr.sh`'s own hold beside it, drop the "no run on the final head" bucket (finding 1).
- [ ] Step 7 "after": quote the real merge lines, note the review hold, time this pull request's own full pass or cite the 2026-11-13 figure; reword the catch-rate sentence to name the line without claiming a counting mechanism (finding 2).
- [ ] Optional: settle the `.claude/*.md` overlap and add the same-jobs line (finding 3); root-neutral wording at address-findings 207-209 (finding 4).

## Checkpoint
**Status**: complete
**When**: 2026-12-02 12:32 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

The plan is 400379f7; its second review (e796bf39) is needs-work with one must-fix (step 7 measures the wrong CI run for "before") and three smaller points. The owner's answers, verbatim, to the four questions of the plan checkpoint dialog:

- Q1 "Approve this ADR text as written?" (the ADR-0004 "CI + branch protection" cell and the ADR-0005 note exactly as the plan gives them, shown in full with the review's two precision notes N1 and N2, and the two design lines that echo them): "Approve as written (Recommended)".
- Q2 "Approve these edits?" (E1 the workflow file's triggers; E2 the address-findings and run-issue skills and the dispatch handoff text; E3 the pre-commit hook's file scope; E4 one comment line in the workspace settings file): first "I'm not sure I ahve enough context to answer these." The host explained it again in plain words (after this part a pull request starts no CI on GitHub; CI runs on a push to main, once a day at 06:17 UTC, and when started by hand, which is his 2026-11-30 answer A; the other three are consequences: corrected sentences in two skills, a test that pins the triggers, one comment line) and asked "Yes or no: go ahead with the CI trigger change and its three consequences as described?" He answered: "yes".
- Q3 "Has pickerel's workspace checkout pulled main?": "I'll pull before the merge (Recommended)". The host reminds him once, at the merge question.
- Q4 "Proceed to implementation with F1 to F3 as directions, or revise the plan a third time first?": "Proceed with directions (Recommended)".

Directions carried into the implement handoff, from the second plan review: (1) must-fix: the "before" wait in the issue comment is the CI run on each pull request's last code commit, called the CI time a code push cost, not the run on the final head; (2) the "after" half cites no record that does not exist: this pull request's own local full pass is timed, and nothing claims the sit-rep counts defects; (3) the docs-only and code classes do not overlap and the comment says both ran the same jobs; (4) the corrected sentence at address-findings 207-209 does not depend on the root, since that skill also runs in projects; and the two implementer notes on the new suite (its text names `.github/workflows/validate.yml`; it uses a scanned root-finding idiom).

Mechanism question that reached the owner: Q2 as first asked listed four file edits by name; only the trigger change itself was his.

## Implementation
**Status**: complete
**When**: 2026-12-02 12:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-550 at `52b9522e`

Part 3, the CI workflow triggers, as plan `400379f7` gives it with the owner's 2026-12-02 directions. Commits: 64746648, 205a419b, 790e0559, 52b9522e.

- `.github/workflows/validate.yml`: `on:` is `push` to `main`, `schedule` `17 6 * * *` and `workflow_dispatch`; no `pull_request`, no `feature/**` or `fix/**`, no `paths`; top-level `concurrency` `validate-${{ github.ref }}` with `cancel-in-progress: true`. Jobs, names, `SKIP` list and Python versions unchanged. YAML parse checked with `yaml.safe_load`; `actionlint` is absent on this machine (64746648).
- New `test_validate_workflow.sh`: pins the `on:` block, one `on:` key, no `pull_request`, no `feature/**`/`fix/**`, no path filter, the `concurrency` block, the four job ids and names, the `SKIP` line, the matrix and the two `python-version: '3.10'` lines; negative cases on sandbox copies (pull_request added, feature/** added, a path filter, cancel-in-progress false, a renamed job). It names `.github/workflows/validate.yml` in code and finds the root with `$SCRIPT_DIR/../../..`. Run against the old workflow it fails 4 checks. `.github/workflows/` joins the `validate-script-tests` hook's `files:`; the guard's `ROOT_READERS` gets `[test_validate_workflow.sh]=".github/workflows"`; `run_script_tests.sh`'s header scope list names the directory. `suites_for_files.sh -- .github/workflows/validate.yml` now selects test_checkpoint_269, test_sitrep_ci_main, test_validate_workflow (64746648, one commit because pre-commit refuses while its config is unstaged).
- ADR-0004 cell and ADR-0005 note: the plan's text, checked character for character against the plan's quotes. `docs/design.md`: Merge gate bullet (the plan's text, checked the same way), the Rules paragraph and the Hooks row, the 0004 and 0005 register rows, a change-log row (1375 lines); `check_design_anchors.sh` passes (205a419b).
- Texts: address-findings step 4 and step 5 worded root-neutrally (direction 3); run-issue step 10's clause and the record-only reason; `dispatch_phase.sh` header and the workspace hook rule now say "CI checks `main` after the merge"; `test_dispatch_phase.sh` pins the new words and the absence of "CI checks every push"; comments in `run_script_tests.sh` and `.pre-commit-config.yaml`; the `script_reference.md` row; `test_skill_paths.sh` pins the new address-findings and run-issue words and that neither names `feature/**`, "CI checks every push" or "each push starts CI runs" (790e0559).
- `.agent/workspace_settings`: one comment line, the plan's F5 text; the parser still reads `ci_wait=never` (52b9522e).

### Departures from the plan
- address-findings step 5 (old lines 275-278): the plan's replacement opened with "and CI after the merge" for every root. Reworded so it holds in a root whose pull requests run CI too, for the same reason as direction 3: "and CI where the root's own CI setup runs it: the workspace's ... runs on `main` after a merge, daily and when started by hand, no longer on pull requests; a root whose CI runs on its pull requests checks each push too."
- Nothing in the changed text follows step 7's measurement method, quotes a `CI wait: never` line, gives `Full pass:` a duration, or says the sit-rep counts defects (direction 2; checked by grep of the diff). plan.md is not edited.

### Found, not changed (outside this part's scope)
- `docs/roadmap.md:515` (an agent-identity CI check "rejecting PRs") and `:587` (a CI-failure watcher reading `gh run list` for the branches of active worktrees), and `docs/fork_parity.md:176` (the CI pull-request author check port): backlog ideas that assume CI runs on pull requests or feature branches; each would now need the trigger back or a manual run.
- `.agent/knowledge/agent_wait_patterns.md:26-35`: its generic `gh pr checks <N> --watch` example finds no checks on a workspace pull request now (second plan review, optional; no skill references it).

### Suites run (each on its own; full pass left to the host)
- test_validate_workflow.sh: `test_validate_workflow: 17 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 403 passed, 0 failed`
- test_dispatch_phase.sh: `test_dispatch_phase: 244 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 292 passed, 0 failed`
- test_run_script_tests.sh: `test_run_script_tests: 170 passed, 0 failed`
- test_sitrep_ci_main.sh: `Results: 131 passed, 0 failed`
- test_ci_wait_setting.sh: `test_ci_wait_setting: 50 passed, 0 failed`
- test_review_code_convergence.sh: `test_review_code_convergence: 54 passed, 0 failed`
- test_records_write_gate.sh: `test_records_write_gate: 68 passed, 0 failed`
- test_package_issue_loop.sh: `test_package_issue_loop: 228 passed, 0 failed`
- test_sitrep_carried.sh: `test_sitrep_carried:78 passed, 0 failed`
- test_ros2_colcon.sh: `=== Results: 1689 passed, 0 failed, 0 skipped ===`
- test_checkpoint_269.sh: `test_checkpoint_269: 43 passed, 0 failed`
- test_progress_read.sh: `OK`
- test_review_viewer.sh: `OK`
- test_plugin_manifest.sh: `test_plugin_manifest: 12 passed, 0 failed`

Not run (left to the host's full pass): test_merge_pr.sh, test_merge_pr_gate.sh, test_merge_pr_skill.sh (they read `.agent/workspace_settings`, which gained only a comment). No CI runs on this branch once it carries the edited workflow, so the host's full pass is the check before the merge. Nothing pushed; nothing posted on GitHub; no workflow run started.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 12:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-550 at `3252a8f3`
**Base**: origin/main
**Depth**: Deep (reason: 15 files, 277+/35- outside records; CI workflow, pre-commit config and ADR-0004/0005 are override triggers)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Checked: `validate.yml` parses (PyYAML; triggers push main, schedule `17 6 * * *`, workflow_dispatch; no job reads `github.event.pull_request`, `base_ref` or `head_ref`); yamllint and shellcheck clean on the changed files; the ADR-0004 cell, the ADR-0005 note and the design Merge-gate sentence equal plan `400379f7`'s quotes character for character (the design one after unwrapping lines); `check_design_anchors.sh` passes, design.md is 1375 lines as its change-log row says; the new suite run on main's old workflow fails 4 checks; `suites_for_files.sh -- .github/workflows/validate.yml` selects it; suites test_validate_workflow (17/0), test_script_tests_hook_scope (403/0), test_skill_paths (292/0), test_dispatch_phase (244/0); the owner's directions hold (no added text quotes `CI wait: never`, gives `Full pass:` a duration or says the sit-rep counts defects). Concurrency on main: a cancelled run is always replaced by a run in the same group on the same or a newer head of main, so no merge's content goes unchecked; the sit-rep skips cancelled runs to the newest result. The address-findings step 5 departure (root-neutral wording) is right: the skill runs in project roots. The four left-alone places are backlog or generic-pattern text: follow-ups, not this pull request (agent_wait_patterns.md below as an optional one-clause note). Cross-model: Gemini and Codex completed; their findings on the new suite are merged below, Gemini's points 4-6 (design line count, suite selection, event fields in jobs) checked and false.

### Findings
- [x] (suggestion) The new suite's pins have gaps: the SKIP and matrix greps match a substring anywhere, so a hook appended to SKIP or a commented-out line still passes; `top_block` stops at a column-0 comment, which can hide an added trigger after it. Anchor both lines as line 136 does, let `top_block` pass `#` lines, add a negative case for an appended SKIP hook (Gemini, Codex) — `.agent/scripts/tests/test_validate_workflow.sh:60-66,124-135`
- [x] (suggestion) The `gh pr checks <N> --watch` example finds no checks on a workspace pull request now and exits non-zero, which the example reads as "abort the merge"; one clause saying so — `.agent/knowledge/agent_wait_patterns.md:26-35`

## Checkpoint
**Status**: complete
**When**: 2026-12-02 12:50 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 1 approved with two suggestions and no must-fix; both are small, and after this part no CI runs on a pull request, so the suite that pins the workflow file is the only guard on it; address is in the host's table)
**After**: publish
**Decision**: address

Round 1 of the pre-push review (0d963522) is approved, Ship recommended, 0 must-fix, 2 suggestions. The host sends both back for one fix pass before publishing, listed for the owner's veto: the new suite `test_validate_workflow.sh` does not pin all it says it pins (the SKIP and matrix checks match a substring anywhere in the file; `top_block` stops at a comment in column 0), and `.agent/knowledge/agent_wait_patterns.md` 26-35 shows a `gh pr checks --watch` example that now finds no checks on a workspace pull request. No full pass was run at this checkpoint: the answer changes the code, so the pass runs on the head that follows the fix. Undoing it: the cost is one fix pass and one narrow review round; nothing is pushed yet.

Outside reviewers, round 1: Gemini (through agy) ran, 6 points, three real ones folded into the first suggestion, three checked and found false; Codex ran, a short answer with one real finding (the substring match on the SKIP list), agreeing with Gemini's first point.

## Implementation
**Status**: complete
**When**: 2026-12-02 12:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-550 at `75f290ff`
**Addressed**: Local Review (Pre-Push) at `3252a8f3` (2026-12-02 12:49 -05:00)
**Commits**: fe9f9c1f, 75f290ff

### Actions
- [x] The workflow suite's pins had gaps: the SKIP and matrix checks now match the expected text as a whole line (leading and trailing whitespace stripped, fixed-string `grep -cx`), `top_block` passes over whole-line comments instead of stopping at a column-0 one, and `jobs_list` lists a job with no `name:` line as `(no name)` instead of dropping it; five negative cases added (a job added with no name, a hook appended to SKIP, a commented-out SKIP line, a commented-out matrix line beside a changed one, a trigger added after a column-0 comment inside `on:`). Each of the five mutations passed the old suite's checks and fails the new one (run in a scratch git root); the new suite still fails main's old workflow (18 passed, 4 failed). Still text only, no YAML library; the workflow file was not changed and needed no change — `.agent/scripts/tests/test_validate_workflow.sh:57-95,124-135`
- [x] The `gh pr checks <N> --watch` example now says it is for a root whose pull requests start CI, and that on a root whose CI does not run on pull requests the no-checks non-zero exit is not a failed pull request and not a reason to abort the merge — `.agent/knowledge/agent_wait_patterns.md:26-30`

Suites run, each on its own: test_validate_workflow (`test_validate_workflow: 22 passed, 0 failed`), test_script_tests_hook_scope (`test_script_tests_hook_scope: 403 passed, 0 failed`), test_skill_paths (`test_skill_paths: 292 passed, 0 failed`). Commits made with `SKIP=validate-script-tests`; every other hook ran (shellcheck passed on the suite). The full pre-commit pass was left to the host. Not removed: the scratch root `wfroot.hTo7` in the session scratchpad (its delete was denied).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 12:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a0791d9785008cd01, resume 1 of 3)
**Verdict**: approved

**Branch**: feature/issue-550 at `10ccde73`
**Base**: origin/main
**Depth**: Deep (reason: fix round classified on the whole branch diff: 15 files outside records; CI workflow, pre-commit config and ADR-0004/0005 are override triggers)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: round 1's two suggestion boxes and the fix diff 0d963522..75f290ff (fe9f9c1f, 75f290ff); the fix touches only `test_validate_workflow.sh` and `agent_wait_patterns.md`. Round 1 box 1 is closed: the SKIP and matrix checks now match a whole line (a hook appended to SKIP, a commented-out SKIP or matrix line each fail), `top_block` reads past whole-line comments (a trigger added after a column-0 comment inside `on:` fails), a job with no `name:` is listed, and negative cases N1 to N5 pin each. Round 1 box 2 is closed: the `gh pr checks` example now says it is for a root whose pull requests start CI and that its no-checks exit is not a failed pull request. Checked: the suite passes on the committed workflow (22 passed, 0 failed) and fails main's old workflow (18 passed, 4 failed: on: block, pull_request, feature/**, concurrency); shellcheck clean; test_skill_paths 292/0, test_script_tests_hook_scope 403/0; a second cron line after a comment fails as it should; `\x27` in the matrix case works under mawk too, and would not turn a negative case green if it did not. Cross-model: Gemini and Codex ran. Gemini's points 2-8 are dropped: a duplicate `'on':` key or a second SKIP line elsewhere is a contrived edit; a comment naming `pull_request` fails loudly; suite selection, the sit-rep's cancelled-run handling and the design.md line count (1375) were checked in round 1 and hold.

### Findings
- [ ] (suggestion) The suite still matches some things loosely: a fifth job whose id line carries an inline comment or a quoted id is not listed, so it passes (reproduced: 22 passed); the SKIP and `python-version` lines are counted over the whole file, not inside the Lint job, so moving them between jobs passes. None of this touches the decided triggers, which are pinned exactly; worth a follow-up, not another round (Gemini 1, Codex 1) — `.agent/scripts/tests/test_validate_workflow.sh:79,139-156`

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:06 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 2 of the pre-push review approved with no must-fix and the full pass passed; publish is in the host's table)
**After**: publish
**Decision**: publish

Full pass: passed on e965bfba699381a50933b85440767734ccdb11cb, contains main 43054fe3e0b2867b9e04b8f169cfa633f02a20c9

The pass ran every hook with no SKIP over the branch's changed files, after the round 2 review was written, and took 377 seconds; the script-test suites all passed.

Round 2 (e965bfba) left one suggestion, which the host does not send to another round and carries to the owner with the merge question: `test_validate_workflow.sh` still matches a few things loosely (a job whose id line carries an inline comment or is quoted is not listed; the SKIP and python-version lines are counted anywhere in the file, not inside the Lint job) — `.agent/scripts/tests/test_validate_workflow.sh:79,139-156`. The decided triggers are pinned exactly. Undoing the host's choice: one more fix pass and review round.

Outside reviewers, round 2: Gemini (through agy) ran, 8 suggestions, one kept in the finding above and seven dropped with reasons; Codex ran, a short answer with one real point, the same finding.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 13:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #651 at `c0a15eee`
**Sources**: 2 (Local Review (Pre-Push) @ `10ccde73` (covers c0a15eee via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Scope: the CI-trigger part of issue 550 only (entries after the owner's `plan` `proceed` checkpoint of 2026-12-02 12:32). `fetch_pr_reviews.sh --pr 651` found 0 reviews, 0 inline comments, 0 conversation comments and 0 CI checks, with no warning on the check-runs fetch: no check ran on this head, and none will, because this pull request removes the pull_request and branch-push triggers from the workflow. No Copilot review was requested. `review_progress.sh sources` at head c0a15eee returned one open local finding (round 2's suggestion, review at 10ccde73, covering the head through bookkeeping-only commits), no candidates and no dropped entries. Round 1's two suggestions were fixed in fe9f9c1f and 75f290ff and closed by round 2. The host's full pass passed on e965bfba, which contains main 43054fe3.

Round 2's suggestion is valid and stays a suggestion. Reproduced at this head: a workflow with a fifth job whose id line is `  extra-job: # added` passes the suite (22 passed, 0 failed), because `jobs_list` matches only an id line ending at the colon (line 79); a quoted id is missed the same way; the SKIP and `python-version: '3.10'` counts (lines 139-156) read the whole file, not the Lint job. These gaps leave the jobs-and-SKIP pin, which keeps the sit-rep's per-job reading continuous, slightly open; the owner's decided triggers (the `on:` block, one `on:` key, no pull_request, no feature/** or fix/**, no path filter, the concurrency block) are pinned exactly and are untouched by it. Not must-fix: no silent wrong action follows from the gap in the ordinary case, and the edits that slip through are a deliberate job or step change that a review of that change would see. Carried to the owner with the merge question, as the host's publish checkpoint says: fix now (one fix pass and one review round) or merge and track it as a follow-up.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `10ccde73`, for the owner's decision: fix now or follow-up) The workflow suite still matches some things loosely: a job whose id line carries an inline comment or a quoted id is not listed, so a fifth job added that way passes (reproduced at c0a15eee: 22 passed); the SKIP and `python-version: '3.10'` lines are counted over the whole file, not inside the Lint job, so moving them between jobs passes. Fix direction if taken: let the id-line pattern accept an optional quoted id and a trailing comment, and cut the SKIP and Python 3.10 checks to the job blocks that own them — `.agent/scripts/tests/test_validate_workflow.sh`

### False positives
No false positives: no review or comment was dismissed.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:08 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the one open finding is a valid suggestion the triage reproduced at the head; address at findings is in the host's table)
**After**: findings
**Decision**: address

The integrated review of pull request 651 (faf12574) has one open box: `test_validate_workflow.sh` still matches some things loosely (a job whose id line has an inline comment or a quoted id is not listed, reproduced with a fifth job `  extra-job: # added` still passing; the SKIP and Python 3.10 lines are counted anywhere in the file, not inside the Lint job) — `.agent/scripts/tests/test_validate_workflow.sh` lines 79 and 139-156.

The host had said at the publish checkpoint that it would carry this to the owner with the merge question. It sends it to a fix pass instead, listed for his veto: the fix is small and confined to the new suite, the suite is the only guard on the workflow file now that pull requests start no CI, and a merge answer given at a findings checkpoint would have the cold read still to run behind it, so he could be asked twice. After the fix the loop comes back to the merge checkpoint with the cold read done first, and he is asked once. Undoing it: nothing; the cost is one fix pass, one narrow review and a triage before the merge question.

No full pass at this checkpoint: the answer changes the code, and the pass runs again before the merge question.

## Implementation
**Status**: complete
**When**: 2026-12-02 13:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7edfe7a15fbb0785, resume 1 of 3)

**PR**: #651 at `72e6ec70`
**Addressed**: Integrated Review at `c0a15eee` (2026-12-02 13:07 -05:00)
**Commits**: 72e6ec70

### Actions
- [x] The workflow suite matched some things loosely. `jobs_list` now takes every two-space child of `jobs:` as a job (a shared `job_id` awk function: the text inside the quotes of a quoted id, else everything before the first colon), so a job whose id line carries an inline comment or a quoted id is listed. A new `job_block` cuts one job's lines, and the SKIP line, the matrix line and the two `python-version: '3.10'` lines are each counted inside the job that owns them (Lint; repos-manifest; Lint and adapter-contract) as well as over the file, so a line moved or copied to another job fails. Five negative cases added: a job with an inline comment on its id line, a job with a quoted id, the SKIP line moved to another job, the matrix line moved to another job, Python 3.10 moved out of the Lint job. Each of the five mutations passed the old suite (10ccde73's) and fails the new one, run in a scratch git root; the new suite still fails main's old workflow (23 passed, 4 failed: on: block, pull_request, feature/**, concurrency). Passes under gawk and mawk. Still text only, no YAML library; the workflow file was not changed and needed no change — `.agent/scripts/tests/test_validate_workflow.sh:74-121,165-190`

Suites run, each on its own: test_validate_workflow (`test_validate_workflow: 27 passed, 0 failed`), test_script_tests_hook_scope (`test_script_tests_hook_scope: 403 passed, 0 failed`). Commits made with `SKIP=validate-script-tests`; every other hook ran (shellcheck passed). The full pass is left to the host. Not removed: this pass's scratch folder `mawk.EczX` in the session scratchpad (its delete was denied, as the previous pass's `wfroot.hTo7` was).

## Local Review
**Status**: complete
**When**: 2026-12-02 13:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a0791d9785008cd01, resume 2 of 3)
**Verdict**: approved

**PR**: #651 at `10a5c518`
**Depth**: Deep (reason: narrow convergence check of one fix per handoff; whole-diff tier Deep; no cross-model reviewers, per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the one finding of the Integrated Review at faf12574 and the fix diff e965bfba..72e6ec70 (only `test_validate_workflow.sh`). The box is closed: job ids are now any line at two spaces' indent in the jobs block (an inline comment, a quoted id, a flow-style job or spaces before the colon are all listed), and the SKIP, matrix and Python 3.10 lines are counted inside the job that owns them and over the whole file. Checked: 27 passed, 0 failed on the committed workflow, the same under mawk (Ubuntu's awk); main's old workflow fails 4 checks; shellcheck clean; N6 to N10 are asserted by the suite itself and pass. Mutations tried, each failing as it should: a job id with spaces before the colon, a flow-style job, the SKIP, matrix and 3.10 lines each duplicated inside their own job, the SKIP line copied to another job. A tab-indented job passes the suite, but the file is then invalid YAML (PyYAML refuses it) and GitHub would reject it, so the check-yaml and yamllint hooks catch it, not this suite: not a finding. Nothing new introduced. Cross-model: skipped (per handoff, a narrow check of one fix). The suite is good enough to stop: what it still misses requires edits that break the YAML itself.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 13:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7562759f54700b87, resume 1 of 3)
**Reviews-read**: none

**PR**: #651 at `c6565bc8`
**Sources**: 2 (Local Review @ `10a5c518` (covers c6565bc8 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Scope: the CI-trigger part of issue 550, entries after the integrated review at faf12574. `fetch_pr_reviews.sh --pr 651` again found 0 reviews, 0 inline comments, 0 conversation comments and 0 CI checks, with no warning on the check-runs fetch: no check ran on head c6565bc8, as expected now that the workflow has no pull_request or branch-push trigger. No Copilot review was requested. `review_progress.sh sources` at c6565bc8 returned no open local findings and no candidates; its one dropped entry is round 2's pre-push review at 10ccde73, stale because `test_validate_workflow.sh` changed since, and its one box is the finding closed below.

The previous integrated review's one finding (F1, the loose matches in the workflow suite) is closed, confirmed from the diff faf12574..c6565bc8, which touches only `test_validate_workflow.sh` and progress.md (72e6ec70): `jobs_list` now takes every line at two spaces' indent in the jobs block as a job, with a shared `job_id` that reads a quoted id or the text before the first colon, so an inline comment or a quoted id is listed; a new `job_block` cuts one job's lines, and the SKIP line, the matrix line and the two `python-version: '3.10'` lines are each counted inside the job that owns them and over the whole file; five negative cases pin it (inline-comment id, quoted id, SKIP moved, matrix moved, Python 3.10 moved out of Lint). The workflow file itself is unchanged. The PR-mode re-review at 10a5c518 (committed as c6565bc8) approved it with 0 must-fix and 0 suggestions; its only box, "No issues found. LGTM.", is a no-findings statement, not a finding, and the sources helper does not list it. Suites were not re-run by this triage (the host's full pass is running in this worktree); the implementation and re-review entries report test_validate_workflow 27 passed, 0 failed, under gawk and mawk.

### Findings
No open findings: F1 is closed by 72e6ec70 and no review, comment or local entry raises anything else at this head.

### False positives
No false positives: no review or comment was dismissed.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:16 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the full pass failed before the merge question; the owner's 2026-11-13 rule sends a failure back as findings)
**After**: merge
**Decision**: address

Full pass: failed on c6565bc88fd58435d3e417cbd9b784c4fcadc812, trial-merged with main 382994aac2ce9ef684c245003161b49160128e12

(The head named is the branch head c6565bc8 the trial worktree was made from.) Main moved while the fix round ran: pull request 647 (issue 644, the background-check runner) merged. The trial merge of the branch with main 382994aa did not complete, so no hook or suite ran: `git merge --no-ff --no-edit 382994aa` exited 1 with one unmerged file, `docs/design.md`. `.agent/knowledge/script_reference.md` and `.agent/scripts/tests/test_script_tests_hook_scope.sh` merged automatically.

The conflict is in the change log at the end of `docs/design.md` (about line 1397 of the merged file): this branch's row "2026-12-02 | Merge gate, Rules, Decision register | The workspace's CI (`validate.yml`) runs on a push to `main`, daily and by hand ... | #550 | 1375" against main's two rows for #644 ("Background checks, Registry and adapters ... | #644 | 1428" and "Change log | Main merged into issue 644's branch ... | #644 | 1447"), added at the same place.

The fix pass merges 382994aa into the branch, keeps the rows of both sides (main's, already landed, before this branch's) and adds the change-log row a merge of main gets by this file's own convention. The merge makes the reviews stale, so the loop reviews it before the merge question.

## Implementation
**Status**: complete
**When**: 2026-12-02 13:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7edfe7a15fbb0785, resume 2 of 3)

**PR**: #651 at `9593e318`
**Addressed**: host full pass at c6565bc8 (Checkpoint 2026-12-02 13:16 -05:00)
**Commits**: 9593e318

### Actions
- [x] The full pass's trial merge with main 382994aa stopped on a conflict in `docs/design.md`: `git fetch origin main`, then main 382994aa (pull request 647, issue 644 part (a), the background-check runner) merged into the branch with `--no-ff` as merge commit 9593e318 (parents 1c8494ff and 382994aa). The conflict was only in the change log: the rows are now, in order, main's "Background checks, Registry and adapters" row (#644, 1428) and its "Main merged into issue 644's branch" row (#644, 1447), both unchanged, then this branch's "Merge gate, Rules, Decision register" triggers row (#550, 1375), unchanged, then a new row "Main merged into issue 550's branch after #644 part (a) landed (pull request 647): the rows of both sides are kept, #644's (already on main) before #550's, and their line counts are each side's own file at the time; this row's count is the merged file's" (#550, 1454; `wc -l` of the merged file, which is main's 1447 plus this branch's net 6 plus the row). Where both sides touched the same sections, nothing is untrue beside the other: main's Background checks section says nothing about CI or pull requests, and its Registry and adapters sentence on `ci_wait` describes a project's settings key (absent is `wait`), which this branch's Merge gate also says; this branch's Merge gate, Rules, Hooks and register text names only the workspace's CI. Auto-merged files checked: `.agent/knowledge/script_reference.md` has main's `background_checks.sh` row (line 33) and this branch's `run_script_tests.sh` row, order kept; `test_script_tests_hook_scope.sh` has main's `test_background_checks.sh` and this branch's `test_validate_workflow.sh` ROOT_READERS entries. Nothing needed more than keeping both sides — `docs/design.md:1397-1400`

Checks run on the merged tree, each on its own: test_validate_workflow (`test_validate_workflow: 27 passed, 0 failed`), test_script_tests_hook_scope (`test_script_tests_hook_scope: 411 passed, 0 failed`), `pre-commit run --files docs/design.md` (every hook that applies passed, "Check docs/design.md anchors resolve (issue #335)" among them). Commits made with `SKIP=validate-script-tests`; the merge commit's hooks checked the conflict file only. The full pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-02 13:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a0791d9785008cd01, resume 3 of 3)
**Verdict**: approved

**PR**: #651 at `0b85e400`
**Depth**: Deep (reason: narrow check of one merge of main per handoff; whole-diff tier Deep; no cross-model reviewers, per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Scope: merge commit 9593e318 (parents 1c8494ff and main 382994aa, pull request 647, issue 644's background-check runner). Checked: for every file, `git diff 1c8494ff 9593e318` carries exactly main's own change (merge base 43054fe3 to 382994aa) and `git diff 382994aa 9593e318` exactly this branch's, line for line, except `docs/design.md`, whose only extra line on both sides is the new change-log row "Main merged into issue 550's branch". The change log ends with the 2026-12-01 #550 row, main's two #644 rows, this branch's #550 triggers row, then the merge row; its count 1454 equals `wc -l` of the merged file. The two auto-merged files keep both sides: `script_reference.md` (main's new row beside this branch's reworded `run_script_tests.sh` row) and `test_script_tests_hook_scope.sh` (main's ROOT_READERS entry beside `test_validate_workflow.sh`'s); test_script_tests_hook_scope 411 passed, 0 failed; test_validate_workflow 27 passed, 0 failed; `check_design_anchors.sh` passes. Nothing main added assumes CI on pull requests or branch pushes: `background_checks.sh`, its knowledge file, tests and the new design section name no CI, workflow or `gh run`; the `ci_wait` lines main brought (`projects.local.example`, the Registry and adapters sentence) are about a project's own merges and stay true beside this branch's change. Cross-model: skipped (per handoff, a narrow check of one merge).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 13:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7562759f54700b87, resume 2 of 3)
**Reviews-read**: none

**PR**: #651 at `305a1b45`
**Sources**: 2 (Local Review @ `0b85e400` (covers 305a1b45 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Scope: entries after the integrated review at 38650e36. Main moved (pull request 647, issue 644's background-check runner); the host's trial merge with main 382994aa stopped on a conflict in the `docs/design.md` change log, and the fix pass merged 382994aa into the branch as 9593e318 (parents 1c8494ff and 382994aa). `fetch_pr_reviews.sh --pr 651` again found 0 reviews, 0 inline comments, 0 conversation comments and 0 CI checks, with no warning on the check-runs fetch: no check ran on head 305a1b45, as expected with no pull_request or branch-push trigger. No Copilot review was requested. `review_progress.sh sources` at 305a1b45 returned no open local findings and no candidates; its one dropped entry is still round 2's pre-push review at 10ccde73 (stale), whose one box is F1, closed in 72e6ec70 and confirmed by the integrated review at 38650e36.

The merge resolution checked from the merge commit's combined diff (`git show --cc 9593e318`): the only conflicted file is `docs/design.md`, and its only hunk keeps main's two #644 change-log rows unchanged, then this branch's #550 triggers row unchanged, then one new row for the merge itself (#550, 1454); the merged file is 1454 lines and has no conflict markers. Every other file merged automatically and the combined diff shows no hand edit in them. The PR-mode review at 0b85e400 (committed as 305a1b45) approved the merge with 0 must-fix and 0 suggestions, having also checked that nothing main brought assumes CI on pull requests; its only box, "No issues found. LGTM.", is a no-findings statement, which the sources helper does not list. This triage ran no suite (the host's full pass may be running in this worktree); the fix and review entries report test_validate_workflow 27 passed, test_script_tests_hook_scope 411 passed and `check_design_anchors.sh` passing on the merged tree. The host's full pass on this head is still to come before the merge question.

### Findings
No open findings: F1 stays closed, the merge of main 382994aa added only the change-log row its convention asks for, and no review, comment or local entry raises anything at this head.

### False positives
No false positives: no review or comment was dismissed.

## Local Review
**Status**: failed
**When**: 2026-12-02 13:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #651 at `2e16b714`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff; 18 files, +1291 -369, CI workflow and ADR files)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
No review ran. Codex failed twice on its usage limit ("You've hit your usage limit ... try again at 2:25 PM"; `cross_model_review.sh --pr 651 --agents codex`, EXIT=1 both runs at 13:26 -05:00). This cold read is not recorded as one that ran; it has to be re-dispatched after 14:25 -05:00, or with Gemini, as the host decides. No other specialist ran (cold-read mode skips 5a-5d), and the lead did not stand in for Codex.

## Local Review
**Status**: complete
**When**: 2026-12-02 13:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #651 at `2e16b714`
**Depth**: Deep (reason: cold read, cross-model only: gemini, per handoff)
**Must-fix**: 0 | **Suggestions**: 1

Cold read of the final diff against main (382994aa), Gemini through agy
only (Codex unavailable on its usage limit); the work-plan files were left
out of its prompt and no earlier entry or finding was read. Gemini ran:
EXIT=0, six findings. Judged against the code: one kept as a suggestion,
five not valid:
- duplicate top-level keys slip past the suite: not valid, the yamllint
  hook's key-duplicates rule fails them (checked on sandbox copies with a
  second `"on":` and a second `concurrency:`), and GitHub rejects them too;
- a second SKIP or python-version line elsewhere passes: not valid, a
  second key in the same env is a duplicate key, a job-level env is
  overridden by the step's, and another job's line does not change the
  Lint step;
- `\x27` in awk is not POSIX: not valid, gawk, mawk, nawk and busybox awk
  all print a quote for it;
- `suites_for_files.sh` may not map the workflow file: not valid, it maps
  `.github/workflows/validate.yml` to `test_validate_workflow.sh` (and
  `test_sitrep_ci_main.sh`);
- the schedule can cancel a push run on main: not valid, the newer run
  checks the same or a newer head, cancelling is the approved setting the
  suite pins, and `sitrep_ci_main.sh` skips cancelled runs (NO_RESULT), so
  no false red; no step reads pull-request context.

### Findings
- [ ] (suggestion) the `pull_request` and `feature/**|fix/**` greps also scan comment lines, unlike the block checks, so a comment in `validate.yml` explaining the removed triggers fails the suite (loudly) — `.agent/scripts/tests/test_validate_workflow.sh:138`

## Integrated Review
**Status**: complete
**When**: 2026-12-02 13:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7562759f54700b87, resume 3 of 3)
**Reviews-read**: none

**PR**: #651 at `7abee5fb`
**Sources**: 2 (Local Review (cold read, Gemini) @ `2e16b714` (covers 7abee5fb via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Scope: entries after the integrated review at 2e16b714, which are the pull request's cold read. Codex's attempt (b2a1b732) is `**Status**: failed` on its usage limit and holds no findings; Gemini's (7abee5fb) is complete, approved, 0 must-fix, one suggestion box, five other points judged not valid in that entry with reasons. `fetch_pr_reviews.sh --pr 651` again found 0 reviews, 0 inline comments, 0 conversation comments and 0 CI checks, with no warning on the check-runs fetch: no check ran on head 7abee5fb, as expected with no pull_request or branch-push trigger. No Copilot review was requested. `review_progress.sh sources` at 7abee5fb returned that one box as the only open local finding, no candidates, and the same stale dropped entry as before (round 2's pre-push review at 10ccde73, whose box F1 was closed in 72e6ec70).

The one box is valid and stays a suggestion. Read against the file: lines 138 and 143 grep the whole of `validate.yml` for `pull_request` and for `feature/**` or `fix/**`, comment lines included, while the block checks (`top_block`, `job_block`) pass over whole-line comments. So a comment that explains the removed triggers by name fails the suite. The committed workflow names neither (grep finds nothing), so no ordinary case is broken today, and the failure is loud (a named `bad|` line), never a silent wrong action: under the workspace rule it is not must-fix. Round 2's pre-push review (10ccde73) had noted the same behaviour and dropped it as loud; this triage keeps it open because a cold reader reached it independently and a comment about the old triggers is a plausible future edit, but the call is the owner's. The whole-file reach is worth keeping for real YAML (a job `if:` or a step reading `github.event.pull_request` is caught today), so a fix would skip comment text only, not narrow the grep to the `on:` block. Carried to the owner with the merge question: fix now (one small fix pass and a narrow review) or merge and leave it.

### Findings
- [x] (suggestion, Local Review (cold read, Gemini) @ `2e16b714`, for the owner's decision: fix now or leave) The `pull_request` and `feature/**|fix/**` greps scan comment lines too, unlike the block checks, so a comment in `validate.yml` naming the removed triggers fails the suite (loudly; the committed file has no such comment). Fix direction if taken: strip whole-line and trailing `#` comments before those two greps, keeping their whole-file reach over real YAML, and add a negative case for a comment that names `pull_request` — `.agent/scripts/tests/test_validate_workflow.sh` (deferred: owner, 2026-12-02: Merge now, F2 left as is)

### False positives
No false positives: Gemini's five other points were judged not valid in its own entry (7abee5fb) and are not re-listed here.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:44 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner's answer, verbatim, to the dialog for pull request 651 ("Q1 What should happen with pull request 651?"), which showed both points below: "Merge now (Recommended)". The option's text: "Merges with F1 known to be main's own failure and F2 left as is. Issue 550 closes. I then watch the first CI run on main, which will also show what GitHub makes of the failing suite."

Full pass: failed on 0b85e400fd219d132106dc5f9ddba5fc9f4f769b, contains main 382994aac2ce9ef684c245003161b49160128e12

F1, as shown to him. The pass ran every hook with no SKIP (408 s). One hook failed, the script-test suite, in one suite of 64: `run_script_tests: 1 of 64 suites failed in 401s: test_background_checks.sh`, which main brought with pull request 647 (issue 644) and this branch does not change. Its failing lines: "FAIL: long: cut by the run limit / expected: failed: run time limit reached / actual: skipped: run time limit reached" and "FAIL: a whole run: no file for the parent / expected: _workspace inst / actual: inst _workspace" (219 passed, 2 failed). Run alone in this worktree: 220 passed, 1 failed (the second). Run twice on a clean detached copy of main 382994aa with none of this branch: failed both times (the second failure both times, the first once). The other 63 suites passed, `test_validate_workflow.sh` and `test_script_tests_hook_scope.sh` included; every other hook passed. This is the second full-pass failure in a row before the merge question (the first was the trial merge's conflict), so the answer was the owner's.

F2, deferred by this answer: the one open box of the Integrated Review at 6b3d3bcc (the two removed-trigger checks in `test_validate_workflow.sh` lines 138 and 143 also read comment lines; a loud failure, no such comment today).

Outside reviewers on the cold read: Codex failed twice on its usage limit, nothing read; Gemini (through agy) ran in its place, six points, one kept (F2), five judged not valid against the code. Copilot: not requested, by the standing rule.

He was told that a machine whose workspace checkout has not pulled main since pull request 642 must pull before its next merge.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:46 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: address

Not merged. Between the owner's "Merge now" and the merge, main moved from 382994aa to f9b6e597c (pull request 650, issue 643, test time limits for colcon projects), and the pass for the merge could not run:

Full pass: failed on 3abb2fc02c5e490f3a1fe7df6b394f1a9d870b3c, trial-merged with main f9b6e59703bf577c51cb852c2bb581143c42485c

The trial merge exited non-zero with one unmerged file, `docs/design.md` (the change log at its end, rows added by both sides at the same place); `.agent/scripts/tests/test_script_tests_hook_scope.sh` merged automatically. No hook or suite ran.

The checkpoint was shown to him again with that failure. His answer, verbatim, to "Q1 May I resolve it the same way and then merge without asking you again?": "Yes, resolve and merge (Recommended)". The option's text, which is the authorization: "I merge once the merge review finds nothing and the full pass fails only in the known background-checks suite (or passes). If main moves again with the same change-log clash, I repeat this without asking. Anything else new comes back to you."

So: the fix pass merges that main sha into the branch and keeps both sides' change-log rows, a narrow review of the merge follows, then the full pass; the host then merges under this answer if the review has no finding and the pass passes or fails only in `test_background_checks.sh` (main's, from pull request 647).

## Implementation
**Status**: complete
**When**: 2026-12-02 13:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7edfe7a15fbb0785, resume 3 of 3)

**PR**: #651 at `8a04ddf2`
**Addressed**: host full pass at 3abb2fc0 (Checkpoint 2026-12-02 13:46 -05:00)
**Commits**: 8a04ddf2

### Actions
- [x] The full pass's trial merge with main f9b6e597 stopped on a conflict in `docs/design.md`: `git fetch origin main`, then main f9b6e597 (pull request 650, issue 643, test time limits for colcon projects) merged into the branch with `--no-ff` as merge commit 8a04ddf2 (parents edafef5f and f9b6e597). The conflict was only in the change log. The 2026-12-02 rows are now, in order: #644 Background checks (1428) and #644 merge row (1447), both already on main; #643 Registry and adapters (1377) and #643 merge row (1456), main's, unchanged; this branch's #550 triggers row (1375) and its first merge row (1454), unchanged; then a new row "Main merged into issue 550's branch again after #643 landed (pull request 650): the rows of both sides are kept, #643's two (already on main) before #550's, and their line counts are each side's own file at the time; this row's count is the merged file's" (#550, 1464; `wc -l` of the merged file, which is main's 1456 plus this branch's net 7 plus the row). No clash of meaning: main's change adds the `pytest_timeout` and `test_layer_timeout` keys to the Registry and adapters settings text and says nothing about CI or pull requests; this branch's text speaks only of the workspace's CI. Auto-merged files checked: `test_script_tests_hook_scope.sh` has main's `test_ros2_colcon_test_limits.sh` and `test_background_checks.sh` entries and this branch's `test_validate_workflow.sh` entry; `script_reference.md` differs from main only in this branch's `run_script_tests.sh` row — `docs/design.md:1404-1410`

Checks run on the merged tree, each on its own: test_validate_workflow (`test_validate_workflow: 27 passed, 0 failed`), test_script_tests_hook_scope (`test_script_tests_hook_scope: 419 passed, 0 failed`), `SKIP=validate-script-tests pre-commit run --files docs/design.md` (every hook that applies passed, "Check docs/design.md anchors resolve (issue #335)" among them). Commits made with `SKIP=validate-script-tests`; the merge commit's hooks checked the conflict file only. The full pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-02 13:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #651 at `e6025115`
**Depth**: Light (reason: narrow check of merge commit 8a04ddf2 per handoff; no cross-model reviewers, no specialist fan-out)
**Must-fix**: 0 | **Suggestions**: 0

Checked:
- `git diff edafef5f 8a04ddf2` matches main's own change since the old merge base (382994aa..f9b6e597), and `git diff f9b6e597 8a04ddf2` matches this branch's own change, except for index hashes, hunk offsets and context lines; the only extra line is the new change-log row.
- `docs/design.md` change log: every row of both parents is present unchanged (sorted row comparison, none missing); one row is new; #643's two rows come before #550's, as that row says; its count 1464 equals `wc -l` at 8a04ddf2 and at e6025115; no conflict markers; `check_design_anchors.sh` exits 0.
- `test_script_tests_hook_scope.sh` holds both entries (`test_validate_workflow.sh` from this branch, `test_ros2_colcon_test_limits.sh` from main): 419 passed, 0 failed. `test_validate_workflow.sh`: 27 passed, 0 failed.
- Main's added lines (work plans excluded) mention CI only in settings-key lists (`ci_wait`) and the change-log row; nothing says or assumes CI runs on pull requests or branch pushes.
- e6025115 changes only `progress.md` relative to the merge.

### Findings
No issues found.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 13:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #651 at `ae6dc395`
**Sources**: 2 (Local Review @ `e6025115` (covers ae6dc395 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Scope: entries after the integrated review at 6b3d3bcc. Since then the owner answered the findings checkpoint `merge` (the one suggestion, the cold read's comment-line greps in `test_validate_workflow.sh`, deferred by that answer and its box ticked; not reopened here); main moved to f9b6e597 (pull request 650, issue 643) and the trial merge stopped on a change-log conflict in `docs/design.md`; the owner answered `address` ("Yes, resolve and merge"); the fix pass merged main f9b6e597 into the branch as 8a04ddf2 (entry e6025115), keeping both sides' change-log rows and adding one; a narrow PR-mode review of that merge (ae6dc395) approved it, 0 must-fix, 0 suggestions. The code change since 6b3d3bcc is main's own change brought in by that merge plus the one new change-log row.

`fetch_pr_reviews.sh --pr 651` found 0 reviews, 0 inline comments, 0 conversation comments and 0 CI checks at head ae6dc395, with no warning on the check-runs fetch: no check ran on the head, as expected now that this pull request removes the pull_request trigger. No Copilot review was requested. `review_progress.sh sources` at ae6dc395 returned no open local findings and no candidates; its two dropped entries are stale prior rounds (the pre-push review at 10ccde73 and the local review at 2e16b714), whose boxes were closed or ruled on in earlier integrated reviews (the latter's is the deferred suggestion above).

Nothing is open: the pull request is ready for the merge under the owner's `address` answer, subject to the host's full pass.

### Findings
No open findings.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:56 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

No dialog was shown: the owner answered this in advance at the checkpoint of 13:46 ("Q1 May I resolve it the same way and then merge without asking you again?": "Yes, resolve and merge (Recommended)", whose option read "I merge once the merge review finds nothing and the full pass fails only in the known background-checks suite (or passes). If main moves again with the same change-log clash, I repeat this without asking. Anything else new comes back to you."). Both conditions hold:

- The merge review (ae6dc395) of merge commit 8a04ddf2 has no findings, and the Integrated Review at 858245fd has none open.
- Full pass: failed on e6025115ac6c979dd6acf49bcd63978901e64bd8, contains main f9b6e59703bf577c51cb852c2bb581143c42485c

The pass ran every hook with no SKIP (486 s). One hook failed, the script-test suite, in one suite of 65: `run_script_tests: 1 of 65 suites failed in 473s: test_background_checks.sh`. Its one failing line: "FAIL: a whole run: no file for the parent / expected: _workspace inst / actual: inst _workspace", the failure main's own copy shows (Checkpoint 13:39). The other 64 suites and every other hook passed. Main was still f9b6e597 when the pass ended.
