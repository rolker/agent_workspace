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
