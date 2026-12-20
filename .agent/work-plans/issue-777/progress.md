---
issue: 777
---

# Issue #777 — A review round that raises only suggestions goes to the merge question, not to another round

## Issue Review
**Status**: complete
**When**: 2026-12-19 18:42 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #777

### Scope Assessment

**Well-scoped?** Yes, with one split to decide in the plan. The issue's claims check out against the files: `cmd_next` in `.agent/scripts/dispatch_phase.sh` routes a `## Local Review (Pre-Push)` on its verdict alone (`approved` to `checkpoint:publish`, otherwise `address-findings`, `checkpoint:rounds` at round 3); a post-publish `## Local Review` goes to `triage-reviews` when approved and to `address-findings` otherwise, with no checkpoint; an `## Integrated Review` with any open box (the LGTM placeholder aside) raises `checkpoint:findings`. `review_progress.sh verdict` answers `ship=recommended` at zero must-fix, and `next` never reads it. The work is one routing rule, one verdict rule and the texts that say them, which fits one PR. The cold read and the triage rows are separable if the plan finds them heavier.
**Right repo?** Yes. Scripts, skills and design all live in the workspace repo.
**Serves**: "A safeguard has to earn its cost" (README goal), and the Path 3 line of `docs/roadmap.md` — `docs/design.md#review-loop-and-timeline`
**Design picture?** Changes `docs/design.md#review-loop-and-timeline` (which review goes where, and what a suggestion-only round writes). If the host's `address` answer at `findings` or `rounds` is limited, it also changes the checkpoint table in `/orchestrator`, which decides who answers; that part is the owner's. It is asked on its own, not folded into the implementation.
**Dependencies**: none blocking. Related and kept out by the issue: the repeat limit after publishing (#477 item 7), #550 and #544.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| A safeguard has to earn its cost | OK | The issue's measurement (four suggestion-only reviews, three extra rounds, 27 dispatches on #775) is the case for it. |
| Keep one current design | Action needed | The change alters the review-loop routing and possibly who answers at `findings`; `docs/design.md#review-loop-and-timeline` is updated in the same change, and the question of who may still answer `address` on suggestions alone goes to the owner by itself, with the cost of each answer shown. |
| Verify before claiming | Action needed | Verdict is written by the reviewer's judgement (`review-code` says `approved` only when no finding survived). Whether a suggestion-only review writes `approved`, or `changes-requested` is routed on counts instead, is a choice with consequences for `merge_pr.sh`'s review gate (it needs an approved entry at the PR head) and for open boxes left unchecked under an `approved` verdict. The plan names one rule and checks it against both. |
| Quality Standard (no nit dismissal of error handling, silent failures, stale data, missing validation) | Action needed | A suggestion label must not hide a real defect. The plan states who may raise a suggestion to must-fix (triage, with a reason written on the entry, is the issue's example) and that a concern in those four categories is never routed away as a suggestion. |
| Tests next to the change | Action needed | The routes change in `dispatch_phase.sh`, so `test_dispatch_phase.sh` gets a row for each: pre-push suggestion-only, post-publish review suggestion-only, cold read, triage with only suggestions open, and the unchanged must-fix cases. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0013 (progress.md entry types) | Yes | Any new label (`should-fix` appears in #775's triage entries but not in the `review-code` template, which has `must-fix` and `suggestion`) or new field is a vocabulary change; the parser in `progress_read.py` and `review_progress.sh findings` need to read it. |
| ADR-0017 (design kept current) | Yes | See Design picture. |
| ADR-0016 (user tier) | No | |

### Consequences

- `run-issue`, `review-code` (Verdict section, Next step), `triage-reviews`, `address-findings` and `docs/design.md#review-loop-and-timeline` say the same rule after the change.
- `/orchestrator` checkpoint table, if who answers at `findings` changes.
- `merge_pr.sh`'s review gate: check it still passes for a suggestion-only entry.
- The roadmap Path 3 line has an empty Check column; the plan proposes a check (for example the issue closed as completed).
- The lighter review level in `host_standing_rules.md` (suggestions deferred to one follow-up issue) overlaps; the plan says how the two rules sit together.

### Recommendations

- Settle the verdict rule first: a review whose findings are all suggestions writes `approved` with the suggestions listed, so the existing `approved` routes (publish, triage) need no new dispatch logic. Then check what that does to triage's open-box routing.
- Put the label vocabulary in one place (`must-fix`, `should-fix`, `suggestion`) and say which side `should-fix` falls on; name it in `review-code` and `triage-reviews`.
- Decide what happens to unaddressed suggestions in the plan: list them at the merge checkpoint and defer them with the existing `findings` + `merge` path, so the owner can still say address.
- Bring the question "may the host still answer `address` on suggestions alone" to the owner on its own, before the orchestrator table is edited.
- Add the roadmap line's check in the same change.

### Actions
- [ ] The change alters the review-loop routing and possibly who answers at `findings`; `docs/design.md#review-loop-and-timeline` is updated in the same change, and the question of who may still answer `address` on suggestions alone goes to the owner by itself, with the cost of each answer shown.
- [ ] Verdict is written by the reviewer's judgement (`review-code` says `approved` only when no finding survived). Whether a suggestion-only review writes `approved`, or `changes-requested` is routed on counts instead, is a choice with consequences for `merge_pr.sh`'s review gate (it needs an approved entry at the PR head) and for open boxes left unchecked under an `approved` verdict. The plan names one rule and checks it against both.
- [ ] A suggestion label must not hide a real defect. The plan states who may raise a suggestion to must-fix (triage, with a reason written on the entry, is the issue's example) and that a concern in those four categories is never routed away as a suggestion.
- [ ] The routes change in `dispatch_phase.sh`, so `test_dispatch_phase.sh` gets a row for each: pre-push suggestion-only, post-publish review suggestion-only, cold read, triage with only suggestions open, and the unchanged must-fix cases.
- [ ] Settle the verdict rule first: a review whose findings are all suggestions writes `approved` with the suggestions listed, so the existing `approved` routes (publish, triage) need no new dispatch logic. Then check what that does to triage's open-box routing.
- [ ] Put the label vocabulary in one place (`must-fix`, `should-fix`, `suggestion`) and say which side `should-fix` falls on; name it in `review-code` and `triage-reviews`.
- [ ] Decide what happens to unaddressed suggestions in the plan: list them at the merge checkpoint and defer them with the existing `findings` + `merge` path, so the owner can still say address.
- [ ] Bring the question "may the host still answer `address` on suggestions alone" to the owner on its own, before the orchestrator table is edited.
- [ ] Add the roadmap line's check in the same change.

## Checkpoint
**Status**: complete
**When**: 2026-12-19 18:42 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's nine actions are directions for the plan and none changes the issue's scope; the one question it names for the owner, whether the host may still answer address on suggestions alone, is put to him alone at the plan checkpoint, before any file is edited)
**After**: issue-actions
**Decision**: proceed

The Issue Review (712e06bc6) found the issue well scoped and its claims true against dispatch_phase.sh, review_progress.sh and the orchestrator's checkpoint table. Its open Actions ask the plan to name one verdict rule, a label vocabulary, how a real defect labelled a suggestion is still fixed, what happens to unaddressed suggestions, the tests and the texts. The plan-task handoff carries them, and asks the plan to state the cost of each answer to the owner's question.

## Plan Authored
**Status**: complete
**When**: 2026-12-19 18:50 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-777/plan.md` at `68c984910`

A review whose findings are all suggestions writes `approved` (existing publish and triage routes carry it, and the merge gate passes it); a triage whose open boxes are all `(suggestion)` goes to `checkpoint:merge` instead of `findings`. The plan answers the nine Issue Review Actions by name and sets out both answers to the owner's question (the steps that depend on it are 4, 5 and the `/orchestrator` edit).

## Plan Review
**Status**: complete
**When**: 2026-12-19 18:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #777 — A review round that raises only suggestions goes to the merge question, not to another round
**Plan**: `.agent/work-plans/issue-777/plan.md` at `68c984910`
**Branch**: `feature/issue-777`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One routing change, one writer rule and their texts; one PR. |
| Issue alignment | Needs work | Serves: README goal "A safeguard has to earn its cost"; `docs/design.md#review-loop-and-timeline` (anchor exists, line 936). All nine Issue Review actions are answered by name. But the rule rests on the writer alone, and #775's own cold read (14:42, `changes-requested`, `**Must-fix**: 0`) is the case it leaves on today's route (finding 1); a cross-confirmed suggestion still reaches `findings` (finding 3). |
| File targeting | Good | Files match the routes. `test_review_code_convergence.sh` already pins review-code SKILL.md text (lines 361-376), so its row need not be conditional (finding 4). |
| Consequences | Needs work | `host_standing_rules.md`'s lighter level overlaps in three bullets, not one (finding 6); ADR-0013 has no finding-label section to hold the vocabulary (finding 5). |
| Principle alignment | Needs work | "Enforce what matters, as simply as possible": the one rule that matters (a suggestion-only review does not start a round) has no check that fails when a reviewer breaks it; the guard is a few lines in `cmd_next` (finding 1). "Verify before claiming": the owner's-question section states two things the files contradict (finding 2). |
| ADR compliance | Good | ADR-0013 (vocabulary) and ADR-0017 (design in the same change) named; see finding 5 on where the vocabulary goes. |
| ROS conventions | N/A | Workspace plan. |

Line references checked: `dispatch_phase.sh` 1388 (`findings`/`merge` block), 1453/1459 (pre-push), 1469/1471 (post-publish), 1479 (`checkpoint:findings`); `merge_pr.sh` 1601 (gate regex `^(must-fix|cross-confirmed)`), 1645 (Local Review verdict), 1653 (open must-fix); `review_progress.sh` 221 (`ship=recommended`), 651 (`cmd_findings`). All hold. `progress_read.py` parses `**Must-fix**: 0 | **Suggestions**: 2` into `fields["Must-fix"] = "0 | **Suggestions**: 2"`, so a leading integer is readable in `next`.

### Findings

1. **[Principle alignment]** The plan's residual-risk claim in step 1 (and the second Open Question) is untrue: a Local Review or pre-push review with `**Verdict**: changes-requested` and `**Must-fix**: 0` never reaches `merge_pr.sh`; `cmd_next` emits `address-findings` (dispatch_phase.sh 1459, 1471) and the host dispatches it with nobody asked. That is exactly #775's cold read at 14:42, one of the three measured extra rounds, so the plan repeats the fault it sets out to fix whenever a reviewer departs from the writer rule. Add the guard: in both Local Review branches, when the verdict and the `**Must-fix**` count disagree (not `approved` with 0, or `approved` with more than 0), emit a checkpoint rather than `address-findings`, `publish` or `triage-reviews`, with test rows for each disagreement.
2. **[Issue alignment]** The owner's-question section does not state the "Yes" answer's cost truthfully. (i) "the host's repeat rule (after two host `address` answers in a row, the next is the owner's) is the only limit": `/orchestrator` lines 86-90 limit repeated `address` at `rounds` only, not at `findings` (the issue's Not-in-scope names that limit as missing), so under "Yes" there is no limit at all. (ii) "Steps 1-3 still remove the pre-push and post-publish rounds, which are the larger share": on #775 two of the three extra rounds were host `address` answers at `findings` (11:13, 11:26), which "Yes" keeps; steps 1-3 remove only the cold read's round, and the pre-push rounds there were must-fix. (iii) Under "Yes", listing the suggestions in the `findings` dialog reaches no one when the host answers it. Also state the "No" answer's cost in full: the host can no longer take a suggestion it judges worth a round (the issue grants some were, e.g. two untested routes) without the owner, except by triage raising it to must-fix with a reason (step 3).
3. **[Issue alignment]** A suggestion two sources both raise is written `(cross-confirmed)` by `triage-reviews` (SKILL.md lines 446, 474), which drops its severity; the plan puts `cross-confirmed` on the blocking side, so a triage whose findings are all suggestions still raises `checkpoint:findings` and the host may answer `address`. Decide and state it: either the cross-confirmed label carries the severity (`(cross-confirmed, suggestion)`, read by step 4 and by the gate regex at merge_pr.sh 1601) or confirmation by two sources is a deliberate raise to blocking, written as such in the vocabulary and in step 3; and add the row.
4. **[File targeting]** `test_review_code_convergence.sh` already reads review-code SKILL.md text (lines 361-376, the handoff-word pins); make its row a firm pin of the verdict rule (`approved` at `**Must-fix**: 0`) rather than conditional.
5. **[Consequences]** ADR-0013 has no section on finding labels (its only mention is the example `(suggestion, Copilot R2)` at lines 114-118), and design.md lists it as superseded in practice. Put the label vocabulary in `docs/design.md#review-loop-and-timeline` or the `triage-reviews` format section and cite it from there, rather than amending the ADR.
6. **[Consequences]** `host_standing_rules.md`'s lighter level overlaps in three bullets, not one: the pre-push "suggestions only" host-written `publish`, the `findings` bullet ("The host answers `address` only for a must-fix"), and the cold-read bullet ("with suggestions only, it is not dispatched"). Say what each becomes after the change.
7. **[Consequences]** `should-fix` and unlabelled boxes are blocking in dispatch but pass the merge gate (regex `^(must-fix|cross-confirmed)`). Reaching the gate with one open takes an owner `merge` at `findings`, so no route skips a question; state the two sets in the vocabulary text so it does not claim `should-fix` blocks a merge.

### Summary

The approach (writer rule `approved` at must-fix 0, plus a triage route to `merge`) is sound and its line references hold, but it leaves the #775 cold-read case on today's route, the cross-confirmed label as a second route to a host-answered round, and the owner's-question section misstates the "Yes" cost. Revise before implementation.

### Recommended Actions

- [ ] (must-fix) Add a `cmd_next` guard for a Local Review / pre-push review whose verdict and `**Must-fix**` count disagree, emitting a checkpoint, with rows; correct the residual-risk sentence in step 1 and the Open Question.
- [ ] (must-fix) Correct the owner's-question section: no repeat limit exists at `findings`; on #775 the "Yes" answer keeps two of three extra rounds; a host-answered `findings` dialog lists to no one; state the "No" answer's cost to the host's discretion.
- [ ] (must-fix) Decide where a cross-confirmed suggestion falls, carry the severity in the label or name the raise, and add the row.
- [ ] (suggestion) Make the `test_review_code_convergence.sh` row a firm pin of the verdict rule.
- [ ] (suggestion) Put the label vocabulary in design.md or `triage-reviews`, not ADR-0013.
- [ ] (suggestion) Cover all three overlapping lighter-level bullets in `host_standing_rules.md`.
- [ ] (suggestion) State the dispatch and gate blocking sets separately in the vocabulary text.

## Checkpoint
**Status**: complete
**When**: 2026-12-19 18:49 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review, c75a51534, says needs-work with three must-fix findings; each fix stays inside the issue's scope and none decides the owner's question)
**After**: plan
**Decision**: revise

The three must-fix findings: a guard in next for a review whose verdict and Must-fix count disagree (today a changes-requested review with 0 must-fix goes to a fix round with nobody asked, which is what the cold read on issue 775 did); a truthful section on the owner's question (no repeat limit exists at findings; the "yes" answer keeps two of the three extra rounds seen on issue 775; the "no" answer costs the host its discretion to send a worthwhile suggestion to a round); and where a suggestion that two sources raise falls, since triage labels it cross-confirmed and that label drops its severity. First host revise at this checkpoint. The owner's question is put to him while the plan is revised; his answer goes into the next plan checkpoint.

## Plan Authored
**Status**: complete
**When**: 2026-12-19 18:50 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-777/plan.md` at `0f5576efc`

Revision after the needs-work plan review. Step 1a adds a `cmd_next` guard that sends a Local Review whose verdict and `**Must-fix**` count disagree to `checkpoint:unexpected` (owner-answered, existing name), with rows; the owner's-question section now states the "Yes" cost truthfully (no limit at `findings`, two of #775's three extra rounds kept, a host-answered dialog lists to no one) and the "No" cost; step 2a decides that two sources agreeing on a suggestion keeps `(suggestion)` with an "also raised by" note. The four suggestions are taken. A routes-checked section lists each route that could reach a fix round unasked.

## Plan Review
**Status**: complete
**When**: 2026-12-19 18:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #777 — A review round that raises only suggestions goes to the merge question, not to another round
**Plan**: `.agent/work-plans/issue-777/plan.md` at `0f5576efc`
**Branch**: `feature/issue-777`

Second review, of the revision after the first `## Plan Review` (plan `68c984910`, three must-fix). The owner has answered the plan's question "No, ask me" (2026-12-19); steps 4 and 5 and the `/orchestrator` sentence are written on that reading and match it: a suggestion-only triage raises `checkpoint:merge`, which `/orchestrator`'s table keeps for the owner (every answer), and the host's `address` at `findings` is left for a blocking box only.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: two route changes in `cmd_next`, the writer rule, the label vocabulary and their texts. |
| Issue alignment | Needs work | Serves: README goal "A safeguard has to earn its cost"; `docs/design.md#review-loop-and-timeline` (heading at line 936). All three first-review must-fix are answered: the guard (step 1a), the owner's-question section corrected (each point checked against `/orchestrator` 86-90 and the #775 rounds), and the cross-confirmed suggestion decided (step 2a). The guard's checkpoint has no way out (finding 1). |
| File targeting | Good | Files match the steps; `test_review_code_convergence.sh` is now a firm pin. |
| Consequences | Good | Three lighter-level bullets each say what they become; vocabulary in `triage-reviews`, ADR-0013 untouched; dispatch and gate sets stated apart. |
| Principle alignment | Needs work | "Enforce what matters": the guard fails when the rule is broken, but its checkpoint, as planned, cannot be answered into any route (finding 1). |
| ADR compliance | Good | ADR-0013, ADR-0017 as before. |
| ROS conventions | N/A | Workspace plan. |

Claims checked in the code:
- (1) Guard input: `progress_read.py` puts `**Must-fix**: 0 | **Suggestions**: 2` in `fields["Must-fix"]`, and review-code writes that line (SKILL.md 813), so the leading integer is readable; with the field absent the guard does nothing and the branch's emits run as today. Holds.
- (2) `triage-reviews` writes `(cross-confirmed)` and `(<severity>, <source>)` (SKILL.md 446-447, 474); keeping a two-source suggestion as `(suggestion) ... (also raised by <source>)` leaves its hint starting `suggestion`, so the gate regex (`merge_pr.sh` 1601) passes it and step 4 routes it to `merge`. Holds.
- (3) `unexpected` is the owner's for this case: `/orchestrator` line 82 lets the host answer it only when the state is another checkpoint under a missed name, or a `restart` entry; neither fits. Holds. What he is shown: the generic self-contained dialog (run-issue, "Every dialog is self-contained") carrying the reason "verdict <v> disagrees with Must-fix <n>"; there is no `unexpected`-specific dialog, and the plan adds one sentence to it. What the loop accepts afterwards: nothing but `stop`. `cmd_next`'s `Checkpoint` block (1361-1414) has no `after == "unexpected"` branch, so a `## Checkpoint` with `**After**: unexpected` and any `**Decision**` falls through to row 28 and raises `checkpoint:unexpected` again (pinned today by `test_dispatch_phase.sh` 920-921 for `restart`); only `stop` (row 2, 1300) leaves, and it ends the drive. run-issue line 705 has the host write the `**After**` that `action=` named, so he cannot be recorded under `publish` either. A dead end (finding 1).

Routes checked once more for the issue's fault. No route found by which a round whose findings are all suggestions reaches a fix round with nobody asked, once finding 1 is resolved: pre-push `approved` goes to `publish`; post-publish and cold read `approved` go to triage; a disagreeing verdict goes to the guard; a suggestion-only triage goes to `merge` (owner only); a two-source suggestion stays `(suggestion)`. No route found by which a must-fix reaches the merge question as a suggestion: a triage box with `must-fix`, `cross-confirmed`, `should-fix`, no label or an unknown label raises `findings`; an `approved` review at count 0 that still carries an open `(must-fix)` box is carried to triage by `sources` and blocks there, and the gate counts open must-fix boxes on a Local Review too (1653).

### Findings

1. **[Principle alignment]** The guard's `checkpoint:unexpected` (step 1a) cannot be answered into any route: `cmd_next` has no `**After**: unexpected` row (1361-1414), so whatever the owner answers ("fix it", "treat it as approved", "review again") is recorded as `**After**: unexpected` and routes to row 28, `checkpoint:unexpected`, again; only `stop` leaves, and it ends the drive. Implemented as written, the #775 cold-read case would stall the drive at a question with no usable answer. Name the answers this checkpoint offers and route them, with rows: for example `**After**: unexpected` with `address` -> `address-findings`, `publish` -> `publish` (PR none) or `triage-reviews` (PR open), and `review` -> `review-code`, accepted only when the entry before the checkpoint is a Local Review (pre-push or post-publish) whose verdict and `**Must-fix**` count disagree, so the general row-28 case stays as it is; or give the guard its own checkpoint name with those tokens and accept the vocabulary change. In either form, write the options into `run-issue`'s sentence for this case and keep it owner-only in `/orchestrator`.
2. **[Issue alignment]** Step 2 says the non-blocking set is "exactly `suggestion`", but the hint `progress_read.py` gives is the whole parenthesis (`suggestion, Local Review`, from `triage-reviews`' `(<severity>, <source>)`), and step 4 reads it by prefix as the gate does. An implementer following step 2 literally would make every sourced suggestion blocking. Say once: non-blocking when the hint's severity word (before the first comma) is `suggestion`, and add a row with a sourced `(suggestion, <source>)` box.
3. **[Issue alignment]** In the pre-push branch `checkpoint:rounds` (host may answer `address`) is emitted before `address-findings`; step 1a lists the emits the guard precedes without naming `rounds`. Say the guard precedes `checkpoint:rounds`, and add a row: `changes-requested` at `**Must-fix**: 0` at `MAX_ROUNDS` -> `checkpoint:unexpected`.

### Summary

The revision answers the first review's three must-fix items and matches the owner's "No, ask me" answer; claims (1)-(3) hold in the code. One must-fix remains: the guard's checkpoint has no answer the router accepts, so the case it was added for would stall the drive. Two suggestions tighten texts the implementer could otherwise misread.

### Recommended Actions

- [ ] (must-fix) Give the guard's checkpoint answers that `cmd_next` routes (`address`, `publish`, `review` or an equivalent set, limited to the disagreement case), with rows, the `run-issue` sentence and the owner-only `/orchestrator` entry.
- [ ] (suggestion) State the non-blocking test as the hint's severity word `suggestion`, consistent with step 4's prefix read; add a sourced-suggestion row.
- [ ] (suggestion) Place the guard before `checkpoint:rounds` in the pre-push branch and add the `MAX_ROUNDS` row.

## Checkpoint
**Status**: complete
**When**: 2026-12-19 18:55 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the second plan review, 5cd743fba, says needs-work with one must-fix: the guard's checkpoint has no answer that routes; the fix is a choice of an existing checkpoint and stays inside the issue's scope and the owner's answer below)
**After**: plan
**Decision**: revise

The owner's answer to the plan's question, asked on 2026-12-19 as "When only suggestions are open after triage, may the host still send them to a fix round on its own?" with the options "No, ask me (Recommended)", "Yes, as today" and "Once, then me": "No, ask me (Recommended)". The plan is already written that way.

The must-fix: a review whose verdict and Must-fix count disagree was sent to checkpoint unexpected, which cmd_next cannot route on any answer but stop. Host direction for the revision: send it to the phase-failed checkpoint with phase review-code instead, whose retry, takeover and stop answers already route (dispatch_phase.sh, the phase-failed rows), so no new answer and no new checkpoint name is needed and the review is run again, never a fix round. Second host revise in a row at this checkpoint; the next answer here is the owner's.

## Plan Authored
**Status**: complete
**When**: 2026-12-19 18:58 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-777/plan.md` at `23daffb47`

Second revision. The disagreement guard now raises `checkpoint:phase-failed phase=review-code` (retry, takeover and stop already route; a second review, never a fix round). The owner's "No, ask me" is recorded as a decision with its date and quoted question. The severity word is named once, with a sourced-suggestion row; the guard precedes `checkpoint:rounds`; the routes section lists each route and where it ends. `review_progress.sh cold-read` answers `yes` for a disagreeing cold read, so 9a starts no second read by itself and the retry is the only one.

## Plan Review
**Status**: complete
**When**: 2026-12-19 19:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #777 — A review round that raises only suggestions goes to the merge question, not to another round
**Plan**: `.agent/work-plans/issue-777/plan.md` at `23daffb47`
**Branch**: `feature/issue-777`

Third review, of the revision after the second `## Plan Review` (plan `0f5576efc`, one must-fix: the guard's `checkpoint:unexpected` had no route). The guard now raises `checkpoint:phase-failed phase=review-code`, as the host directed. The owner's "No, ask me" answer is settled and the plan is written on it.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, as before. |
| Issue alignment | Good | Serves: README goal "A safeguard has to earn its cost"; `docs/design.md#review-loop-and-timeline`. The second review's must-fix is answered (routes below); its two suggestions are taken (severity word read before the first comma, with a sourced row; guard before `checkpoint:rounds`, with the `MAX_ROUNDS` row). |
| File targeting | Needs work | The round counters (`dispatch_phase.sh` `round_count()`, `review_progress.sh round`, their shared `pr_start.py`) read the disagreeing entry and are not in the table (finding 1). |
| Consequences | Needs work | Finding 1. |
| Principle alignment | Good | The guard is the simplest check that fails when the verdict rule is broken, and it routes through an existing checkpoint. |
| ADR compliance | Good | ADR-0013, ADR-0017 as before. |
| ROS conventions | N/A | Workspace plan. |

Claims checked in the code:
- (1) The route out of the guard holds in both PR states. `cmd_next`'s `Checkpoint` block (`dispatch_phase.sh` 1361) has `after == "phase-failed" and phase` at 1409: `retry` -> `emit(phase)` (`review-code`), `takeover` -> the same with `mode=inline`; neither branch reads `PR_STATE`, and row 3a (the only earlier row that reads `PR` for a Checkpoint) needs `**Decision**: merge`. `stop` is row 2 (1299-1309), pinned today with `phase=review-code` (`test_dispatch_phase.sh` 341-342). `**Phase**` is copied from `next`'s `phase=` line (run-issue 696, 707).
- (2) `--check-exit` reads only the entry count, `**Status**` and the correlation, so the complete disagreeing entry is `status=OK` and the next `next` call raises the guard. Correct.
- (3) `review_progress.sh findings` reads the single latest review; after a retry that is the retry's entry, and no route takes the disagreeing entry to `address-findings`. `sources` keeps the disagreeing entry's open boxes until a covering complete triage (a newer Local Review supersedes nothing, by design), so an `approved` entry with `**Must-fix**: 2` still carries its must-fix boxes to triage, where they block. Correct, not a misread. `cold-read` answers `yes` for it, as step 1b says.
- (4) `merge_pr.sh` gate: it reads the newest Local Review or Integrated Review (1595-1601). Every route out of the guard writes a newer review (retry, takeover) or ends the drive (stop), and a post-publish Local Review reaches merge only through triage, so the disagreeing entry is never the newest review at a merge. Note: the second review's line "the gate counts open must-fix boxes on a Local Review too (1653)" is not so; the open-box test runs only for a type other than `Local Review` (the `elif [[ "$_gate_r_type" != "Local Review" ...` chain, 1645-1654). The plan's own text (Context, third bullet) states the gate correctly; nothing in the plan depends on the wrong line.
- (5) Loop: `/orchestrator` (lines 81, 86-90) lets the host answer `retry` at `phase-failed` and gives the owner the next answer after two host `retry` answers in a row for the same phase, counted on the timeline. A review that disagrees again raises the guard again, so a disagreeing reviewer reaches the owner after at most two host retries. No loop without him.
- (6) The pre-push round count does misread the entry (finding 1).

Suggestions left open at `publish` (for the host to put to the owner; not a finding of this plan): a pre-push review `approved` at `**Must-fix**: 0` raises `checkpoint:publish`, which `/orchestrator` (line 77) lets the host answer `publish` or `address`. On `address`, `address-findings` actions every unchecked pre-push box, suggestions included, so the host can start a fix round on suggestions alone with nobody asked; the owner's answer covered the stage after triage only. On `publish`, the suggestion boxes stay unchecked on the pre-push entry, `sources` carries them to triage while that entry still covers the head (same SHA, or only records and roadmap changed since), triage writes them as `(suggestion)` boxes, and step 4 raises `checkpoint:merge`, the owner's. If code changes after the pre-push review (a fix round after a must-fix in a later review), `sources` lists the pre-push entry as stale and its suggestions reach triage only if a later review raises them again. The `publish` dialog that lists them (step 5) reaches no one when the host answers it.

### Findings

1. **[Consequences]** The disagreeing pre-push entry is `**Status**: complete` and branch-correlated, so `round_count()` (`dispatch_phase.sh` 1278-1293) and `review_progress.sh round` (155-206) both count it as a round, and the guard's `retry` review is numbered one round higher. That breaks the rule `round_count()` states for retried reviews ("a partial/failed review that was retried ... must not inflate the round count toward MAX_ROUNDS"). Two wrong results follow as the plan is written: a retry after a disagreeing round-2 review is dispatched by `cmd_handoff` (650-668) as "round 3: a narrow convergence check on the round 2 review's findings and the fix diff since it; no cross-model reviewers", so the second review the guard asks for loses its cross-model read and its scope is a fix diff that does not exist; and every disagreement brings `checkpoint:rounds`, which the host may answer `address`, one full round early. `prev_must_fix` is read from the disagreeing entry too. Resolve it in the plan: either a disagreeing entry does not count as a round (one predicate, for instance in `pr_start.py` beside `round_start`, used by the guard, `round_count()` and `review_progress.sh round`, with rows: a disagreeing round-1 entry then its retry -> `round=2`, and the retry after a disagreeing round-2 entry carries no round-3 words), or the plan states the early round as accepted, as run-issue 9a does for the cold read, which is then a question for the owner. The PR-mode count review-code describes (complete `## Local Review` entries, counted by the host) needs the same sentence.
2. **[File targeting]** (suggestion) The plan's "After the guard" rows name no PR state; the route holds in both (claim 1), so pin it in both: the `retry` row with `--pr none` and with `--pr open`.

### Summary

The `phase-failed` route answers the second review's must-fix: `retry`, `takeover` and `stop` route in both PR states, nothing else misroutes the disagreeing entry, and a retry cannot loop past two host answers. One must-fix remains: the disagreeing entry counts as a pre-push round, so the guard's retry can arrive as a narrow round-3 check with no cross-model read, and the rounds limit comes one round early.

### Recommended Actions

- [ ] (must-fix) Decide whether a review whose verdict and `**Must-fix**` count disagree counts as a round; if not, one shared predicate used by the guard, `round_count()` and `review_progress.sh round`, with rows; if so, state the early round as accepted and put it to the owner. Add the PR-mode sentence.
- [ ] (suggestion) Pin the guard's `retry` route with `--pr none` and `--pr open`.

## Checkpoint
**Status**: complete
**When**: 2026-12-19 19:14 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: revise

Asked "Send the plan back once more for F1, F3 and your pre-publish answer, or implement now with them carried as directions?" with the options "Revise once more (Recommended)", "Implement now" and "Stop", the owner answered: "Revise once more (Recommended)". F1 was the third plan review's must-fix (df5ce3bd8): whether a review whose verdict and Must-fix count disagree counts as a round. F3 was its suggestion to pin the guard's retry route in tests for both pull request states.

A second answer of his, given just before, goes into the same revision. Asked "Before publishing, when only suggestions are open, may the host still send them to a fix round on its own?" with the options "No, publish (Recommended)" and "Yes, before publishing", he answered: "No, publish (Recommended)". The dialog told him that the suggestions then go on to triage and his merge question, and that the suggestions of a review made stale by later code changes are dropped unless a later review raises them again.

## Plan Authored
**Status**: complete
**When**: 2026-12-19 19:16 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-777/plan.md` at `bfcce1ac8`

Third revision. A review whose verdict and `**Must-fix**` count disagree is not a round: one predicate, `review_disagrees` in `pr_start.py`, used by the `cmd_next` guard, `round_count()` and `review_progress.sh round`, so the retry runs as the same round with `prev_must_fix` from the last agreeing entry; test rows and the PR-mode sentence added; the guard's `retry` is pinned with `--pr none` and `--pr open`. The owner's second answer (host answers `publish` on suggestions alone before publishing) is in the `publish` row edits, the routes section with the accepted stale-review limit, and the decisions section, both decisions quoted with the date.

## Plan Review
**Status**: complete
**When**: 2026-12-19 19:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #777 — A review round that raises only suggestions goes to the merge question, not to another round
**Plan**: `.agent/work-plans/issue-777/plan.md` at `bfcce1ac8`
**Branch**: `feature/issue-777`

Fourth review, of the revision after the third `## Plan Review` (plan `23daffb47`, one must-fix: a disagreeing review counted as a round). The owner's two answers (checkpoints ce002ef46 and cfd42b5ad) are quoted in the plan's decisions section word for word: "No, ask me (Recommended)" after triage, "No, publish (Recommended)" before publishing, with the accepted stale-review limit stated as he was told it.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, as before; the predicate adds one function and two call sites. |
| Issue alignment | Good | Serves: README goal "A safeguard has to earn its cost"; `docs/design.md#review-loop-and-timeline`. The third review's must-fix is answered (step 1c: not counted, one predicate, three callers, rows, the PR-mode sentence); its suggestion is taken (`retry` and `takeover` pinned with `--pr none` and `--pr open`). |
| File targeting | Good | `pr_start.py`, `review_progress.sh`, `dispatch_phase.sh` are in the table. The `round` rows belong in `test_review_code_convergence.sh`, which the table lists for the verdict pin only (finding 3). |
| Consequences | Good | Two comments that describe the count need the same change (finding 3). |
| Principle alignment | Good | One predicate shared by guard and both counters is the simplest form that keeps them from drifting. |
| ADR compliance | Good | ADR-0013, ADR-0017 as before. |
| ROS conventions | N/A | Workspace plan. |

Claims checked in the code:
- (1) Inputs. `progress_read.py` gives `fields["Verdict"]` and `fields["Must-fix"] = "0 | **Suggestions**: 2"` for the line review-code writes (SKILL.md 813). `pr_start.py` has `_COUNTS` (`^\s*(\d+)\s*\|\s*\*\*Suggestions\*\*:\s*(\d+)\b`, line 101) and `_norm` beside `_counts_no_findings` (192) and `is_lgtm_placeholder` (202); `dispatch_phase.sh` and `review_progress.sh` import from it, so `review_disagrees` has its inputs and its callers' import path. `cmd_next` reads the verdict as `.strip().lower()` (1451, 1466); the predicate should normalise the same way (`_norm`). One divergence the implementer settles (finding 1): `_COUNTS` needs the `| **Suggestions**:` part, and `_counts_no_findings` falls back to a lone `**Must-fix**` value; step 1a says "leading integer", step 1c says "the `_COUNTS` read".
- (2) Round numbers. `review_progress.sh round` (cmd_round, 154-206) gives `round=len(mine)+1` over prior complete branch-correlated pre-push entries and `prev_must_fix` = the count of `(must-fix)` boxes (by `source_hint`, not the `**Must-fix**` field) of `mine[-1]`. With the predicate filtering `mine`: retry after a disagreeing round-N entry -> `round=N`, `prev_must_fix` from the last agreeing entry; after an agreeing round-1 retry the next review is `round=2`. This matches the plan's rows, including the author's reading of the third review's example (the third review's "-> `round=2`" meant the review after the retry). `round_count()` (1278-1293) includes the newest entry; with the skip, `checkpoint:rounds` comes after N agreeing rounds, and the guard runs before it anyway when the newest entry disagrees. `cmd_handoff` (650-668) takes the round from `review_progress.sh round` and adds the narrow words only at `round >= 3`, so the retry gets whatever its own round gives (finding 2). review-code uses the round only for `verdict --round --prev-must-fix` (SKILL.md 566-572; `review_progress.sh` 219-239), so the retry's ship advice is computed against the last agreeing round, as intended.
- (3) Pre-publish rule. `/orchestrator` table row `publish`, `rounds` -> `publish`, `address` (line 77); run-issue 220-226 and 1609-1614 describe the host's answers; `host_standing_rules.md` 55-58 hold the three lighter-level bullets. The plan changes the host's answer only; `cmd_next` 1453-1454 and the `publish`/`address` checkpoint routes are untouched. Holds.

No route found by which a suggestion-only round reaches a fix round with nobody asked, or by which a disagreeing review is counted.

### Findings

1. **[Issue alignment]** (suggestion) Step 1a reads "the leading integer of `**Must-fix**`", step 1c "the `_COUNTS` read"; they differ for an entry whose `**Must-fix**` value has no `| **Suggestions**:` part (`_COUNTS` fails, a leading integer parses). Name one, preferably the same two forms `_counts_no_findings` accepts, and normalise the verdict with `_norm`; add the lone-count row to the predicate table.
2. **[Issue alignment]** (suggestion) Step 1c says the retry is dispatched "never as a narrow round-3 check, with its cross-model reviewers". That holds below round 3; the retry of a disagreeing round-3 review is round 3 and `cmd_handoff` correctly gives it the narrow words. Reword to "the handoff of round N" and add the round-3 row, so no one suppresses the words for retries.
3. **[Consequences]** (suggestion) Update the two texts that describe the count: review-code SKILL.md 562-566 ("prev_must_fix = must-fix count of the newest such entry") and the `round_count()` comment (1279-1287). Put the `round` rows in `test_review_code_convergence.sh` (where `round` is tested, lines 44-135) and list it for them in the Files table; their round-1 fixture carries one `(must-fix)` box, since `prev_must_fix` counts boxes.
4. **[Consequences]** (suggestion) `/orchestrator` line 77 is one row for `publish` and `rounds`; the edit words the must-fix-only `address` for `publish` (or splits the row) so the `rounds` answer stays as it is.

### Summary

The revision answers the third review's must-fix: one predicate, filtered out of both counters and checked first by the guard, gives the retry the same round and the last agreeing `prev_must_fix`, as the code paths confirm. The owner's two decisions are quoted as the timeline records them. Ready for implementation; four suggestions the implementer can settle from the plan's own text.

### Recommended Actions

- [ ] (suggestion) One count read for `review_disagrees` (both forms `_counts_no_findings` accepts), verdict via `_norm`, with a lone-count row.
- [ ] (suggestion) Retry of a disagreeing round-3 review keeps the narrow round-3 words; reword step 1c and add the row.
- [ ] (suggestion) Update review-code 562-566 and the `round_count()` comment; `round` rows in `test_review_code_convergence.sh`, with a `(must-fix)` box in the fixture.
- [ ] (suggestion) Word the `/orchestrator` edit for `publish` only, leaving `rounds` as is.

## Checkpoint
**Status**: complete
**When**: 2026-12-19 19:18 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the fourth plan review, f9f036486, says ready with no must-fix; the owner's revise answer came with the option text "If that review says ready the host starts the implementation without asking again")
**After**: plan
**Decision**: proceed

The plan at bfcce1ac8 is implemented as written. The review's four suggestions go into the implement handoff as directions: one way to read the Must-fix count (the forms pr_start.py already accepts) and the verdict normalised as cmd_next does; the retry of a disagreeing round-3 review is itself round 3; the two comments that still describe the old count, with the round rows in test_review_code_convergence.sh; and the orchestrator table's shared publish and rounds row worded so that only publish changes.

## Implementation
**Status**: complete
**When**: 2026-12-19 19:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-777 at `5d5645db4`

- `pr_start.py`: `review_disagrees` (the `**Must-fix**` count read in the two forms `_counts_no_findings` accepts, the verdict through `_norm`) and `is_blocking_box` (severity word before the first comma).
- `dispatch_phase.sh`: both Local Review rows raise `checkpoint:phase-failed phase=review-code` on a disagreeing entry, before every verdict route (`checkpoint:rounds` included); `round_count()` skips such an entry; an Integrated Review with only suggestions open raises `checkpoint:merge`. Header comment and `round_count()` comment updated. `review_progress.sh round` skips the same entry; its usage comment says so.
- Tests: `test_dispatch_phase.sh` (guard rows with `--pr none` and `--pr open`, retry, takeover and stop after it, the `MAX_ROUNDS` row, round counts, the handoff of a retry at rounds 1, 2 and 3, the triage rows, the predicate table); `test_review_code_convergence.sh` (`round` rows with `(must-fix)` boxes, the disagreeing cold read is `cold_read=yes`, the verdict-rule pin); `test_merge_pr_gate.sh` (open suggestion on an approved Local Review, sourced and two-source suggestions, should-fix: all pass); `test_triage_reviews_integration.sh` (an approved review's suggestion reaches `sources`); `test_skill_paths.sh` pins updated for the new `/orchestrator` rows and standing-rules bullet.
- Texts: review-code (verdict rule, severity rule, PR-mode count sentence, `prev_must_fix` comment, cold-read mode), triage-reviews (label vocabulary, two-source suggestion, raising a suggestion, next step), address-findings (pre-push note), run-issue (overview, the guard in step 4, publish answer in step 7, merge dialog and deferral, 9a, host answers), `/orchestrator` (`publish` row split from `rounds`, `findings` row; the owner's two answers quoted), `host_standing_rules.md` (the three lighter-level bullets), `docs/design.md` (review-code and triage-reviews rows), `review_loop_lifecycle.md`, roadmap check `gh-issue 777 closed`.
- Changed from the plan: the row "suggestion beside the LGTM placeholder -> merge" needed the bare marker beside suggestions to be non-blocking (`is_lgtm_placeholder` keeps it listed when another box is open), so `is_blocking_box` treats it so; the severity rule is in review-code step 6 (where severity is classified), not step 5. `review_loop_lifecycle.md` and `test_skill_paths.sh` were not in the plan's table and needed the change.
- Suites: `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the 17 changed files>`, 46 suites, run 19:45 to 19:50 -05:00: "run_script_tests: all 46 suites passed in 324s (scoped run, 46 of 83)".

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-19 19:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-777 at `ede999a54`
**Base**: main
**Depth**: Standard (reason: governance-touching: skills, design.md, dispatch_phase.sh routing; ~500 code/doc lines in 17 files)
**Must-fix**: 3 | **Suggestions**: 4
**Round**: 1 | **Ship**: continue — round 1: 3 must-fix; first round always re-reviews after fixes

Specialists: static analysis (shellcheck clean on the changed .sh files; flake8 Q000 hits on pr_start.py come from a system plugin, not the workspace config, and are dropped), governance, plan drift (the two files outside the plan's table, review_loop_lifecycle.md and test_skill_paths.sh, are consequences of the change, no finding; the severity rule in step 6 is the right place), Claude adversarial (probed inputs through the predicates and `next`; test_dispatch_phase.sh 350/350 and test_review_code_convergence.sh 62/62 passed), cross-model: Codex ran (3 must-fix, 1 suggestion), Gemini ran (3 must-fix, 3 suggestions). Dropped after a check: Gemini's bare-LGTM fallback must-fix (a labelled marker box keeps its label in its text and blocks, probed; an Integrated Review writes no Must-fix count), its `sources` and merge-gate suggestions (triage judges a retracted box; the gate's newest entry is the Integrated Review), and its reason-string suggestion (folded into must-fix 3).

### Findings
- [x] (must-fix) The general "Review depth" row still says review-code writes `changes-requested` whenever any finding survives, so a suggestions-only round 1 goes to address-findings and the next round; that is false after this change. Rewrite it to the new verdict rule (Codex) — `.agent/knowledge/host_standing_rules.md:30`
- [x] (must-fix) Manifest-work rule: the `merge` bullet builds the follow-up issue only "with the suggestions from the `publish` checkpoint's body", but a suggestions-only pre-push review or cold read no longer writes that checkpoint, so triage's open suggestions are deferred at `merge` and never reach the follow-up issue the rule promises. Take them from triage's open suggestion boxes too, deduplicated; line 56 still says "for the `findings` question" where it is now the merge question (Codex, Gemini) — `.agent/knowledge/host_standing_rules.md:56,59`
- [x] (must-fix) `must_fix_count` reads the count only in the two exact forms, so `approved` with `**Must-fix**: 1 | **Suggestions**: unknown` or `1 (mechanical) | **Suggestions**: 0` is not a disagreement and goes to `checkpoint:publish` (probed). The plan (step 1a, 1c) says the leading integer of `**Must-fix**`; read that, add rows for those inputs, and let the guard's reason use the same read (Codex, Claude adversarial, Gemini) — `.agent/scripts/pr_start.py:248`
- [x] (suggestion) A two-label hint whose first word is `suggestion`, e.g. `(suggestion, cross-confirmed)` or `(suggestion, must-fix)`, is non-blocking at dispatch and passes the merge gate; treat a hint holding any blocking word as blocking (Claude adversarial) — `.agent/scripts/pr_start.py:280`
- [x] (suggestion) Slightly off suggestion labels, `(suggestion; Codex)`, `(suggestions)`, `(Suggestion — Codex)`, raise `checkpoint:findings`, where the host may answer `address`, so a suggestion can still reach a fix round with nobody asked; fails safe for a must-fix. Normalise the severity word (split on `,;—-` and whitespace, accept `suggestions`) or have triage's write be checked (Claude adversarial) — `.agent/scripts/pr_start.py:280`
- [x] (suggestion) The guard reads only the count field: `approved` with `**Must-fix**: 0` and an open `(must-fix)` box goes to `checkpoint:publish`; only triage stops it later. Count an approved entry with an open `(must-fix)`/`(cross-confirmed)` box as disagreeing (Claude adversarial) — `.agent/scripts/pr_start.py:258`
- [x] (suggestion) The label vocabulary says "Write `must-fix` or `suggestion`; the others are read only on older entries", while lines 447 and 475 tell triage to write `(cross-confirmed)` for a must-fix two sources raised; name `cross-confirmed` as a label to write (Codex, Gemini) — `.claude/skills/triage-reviews/SKILL.md:494`

## Implementation
**Status**: complete
**When**: 2026-12-19 20:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-777 at `bdacab50c`
**Addressed**: Local Review (Pre-Push) at `ede999a54` (2026-12-19 19:57 -05:00)
**Commits**: 30501a327, 52c5710a2, c1961dae8, 16ad62c35, bdacab50c

### Actions
- [x] (must-fix) The Review depth row now states the verdict rule: approved at zero must-fix, a suggestions-only round goes to publish, a disagreeing review goes to a second review and is not a round — `.agent/knowledge/host_standing_rules.md:30` (30501a327)
- [x] (must-fix) Manifest-work rule: the follow-up issue takes the `publish` checkpoint's suggestions and triage's open suggestion boxes, each once; "for the `findings` question" is now the merge question. Nothing else in the section changed — `.agent/knowledge/host_standing_rules.md:56,59` (30501a327)
- [x] (must-fix) `must_fix_count` reads the leading integer of `**Must-fix**`; rows for `1 | **Suggestions**: unknown` and `1 (mechanical) | **Suggestions**: 0` in the guard (both pull-request states), the unit table and `review_progress.sh round`; the guard's reason prints `must_fix_count` — `.agent/scripts/pr_start.py:248`, `.agent/scripts/dispatch_phase.sh` (52c5710a2)
- [x] (suggestion) A hint holding `must-fix`, `cross-confirmed` or `should-fix` anywhere blocks at dispatch, whatever its first word; rows for `(suggestion, cross-confirmed)`, `(suggestion, must-fix)`, `(suggestion, should-fix)`. The merge gate is left alone: refusing such a hint would change `merge_pr.sh`'s result for a label it accepts today; the box raises `findings` first, so it reaches the gate only after the owner's `merge` there — `.agent/scripts/pr_start.py:280` (c1961dae8)
- [x] (suggestion) The label match is not loosened; a misspelt label keeps blocking (rows for `(suggestion; Codex)`, `(suggestions)`). The `/orchestrator` `findings` row now says the host's `address` is for a blocking finding only, and that when every open box is a suggestion by its text the owner answers; the owner's 2026-12-19 quote kept as it is — `.claude/skills/orchestrator/SKILL.md:79` (16ad62c35)
- [x] (suggestion) `review_disagrees` also counts `approved` at a count of 0 with an open `(must-fix)` or `(cross-confirmed)` box. All three callers read entries with their boxes from `progress_read.py`, so none is left out; rows in the guard (both states, a checked box as the control), the unit table and `review_progress.sh round` — `.agent/scripts/pr_start.py:258` (52c5710a2)
- [x] (suggestion) The label vocabulary names `cross-confirmed` as a label triage writes, beside `must-fix` and `suggestion` — `.claude/skills/triage-reviews/SKILL.md:494` (bdacab50c)

### Checks
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the 10 files changed since 45f0edb1e>` at 2026-12-19 20:06 -05:00: "run_script_tests: all 37 suites passed in 278s (scoped run, 37 of 83)".
- The two invariants, checked against the rows of `test_dispatch_phase.sh` (363 passed) and the `/orchestrator` table. A round whose findings are all suggestions reaches no fix round with nobody asked: pre-push or PR-mode `approved` at zero goes to `checkpoint:publish` or `triage-reviews`, where the host answers `publish`; a triage with only suggestions open raises `checkpoint:merge` (owner only); a misspelt suggestion label raises `findings`, where the row now leaves the answer to the owner; `checkpoint:rounds` needs an agreeing `changes-requested`, which needs a must-fix. A must-fix never reaches the merge question as a suggestion: a triage box holding any blocking word raises `findings`; an `approved` review with a must-fix count, or with an open `(must-fix)` or `(cross-confirmed)` box, goes to `checkpoint:phase-failed` for a second review.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-19 20:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-777 at `7ca4567dc`
**Base**: main
**Depth**: Standard (reason: governance-touching: skills, design.md, dispatch_phase.sh routing; 19 files, +1154 -51; fix-round re-review on the whole diff)
**Must-fix**: 1 | **Suggestions**: 4
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 3), not rising — fix and ship rather than another full round

Round 1's seven findings are fixed as their boxes say: the Review depth row states the verdict rule; the manifest-work bullets say merge question and take triage's suggestions (but see the must-fix); `must_fix_count` reads the leading integer, with rows for both probed inputs; a hint holding any blocking word blocks; the `/orchestrator` `findings` row leaves a misspelt suggestion label to the owner; `review_disagrees` reads open `(must-fix)`/`(cross-confirmed)` boxes; the label vocabulary names `cross-confirmed` as written.

Specialists: static analysis (shellcheck --severity=warning clean on the changed .sh files; flake8 on pr_start.py clean apart from a system plugin's Q000, dropped), governance, plan drift (fix-pass files all in the plan's table or consequences of it; no finding), Claude adversarial (test_dispatch_phase.sh 363/363, test_review_code_convergence.sh 64/64; probed the predicates and `next` on crafted entries; no must-fix, 4 suggestions), cross-model: Codex ran (2 must-fix, 2 suggestions), Gemini ran (2 must-fix, 5 suggestions). Dropped after a check: `int()` overflow on a 4,301-digit count (nothing writes one, and it fails loudly); the bare-LGTM exemption in `is_blocking_box` (dropped in round 1; two bare markers route to `merge` either way, only the reason text differs, and an Integrated Review writes no Must-fix count); `sources` passing a disagreeing review's open boxes to triage (dropped in round 1: triage judges each box, fails safe); `0-2` read as 0 and an unreadable count with an open must-fix box not guarded (nothing writes the first; the second is the pinned older-entry rule).

### Findings
- [x] (must-fix) The manifest-work follow-up issue takes "triage's open suggestion boxes" just before `merge_pr.sh`, but run-issue's "Deferred suggestion-only boxes" step closes those boxes with `review_progress.sh check --deferred` when the `merge` checkpoint is written, before `merge_pr.sh`; the host then finds none open and the suggestions are left out of the follow-up issue with no sign. Take the boxes deferred at that `merge` answer (or collect them before closing them) (Codex, Gemini) — `.agent/knowledge/host_standing_rules.md:59`
- [x] (suggestion) The third disagreement case (`approved`, count 0, an open `(must-fix)`/`(cross-confirmed)` box) is missing from run-issue's retry text ("verdict and count disagreed"), so a retried reviewer is told the wrong cause, and from the `disagreement_guard` comment, `review_progress.sh`'s header and `review_loop_lifecycle.md:101,114`; the guard's reason also appends "and an open must-fix box" for a `changes-requested` verdict, where the box is not the cause (Claude adversarial, Gemini) — `.claude/skills/run-issue/SKILL.md:555-562`, `.agent/scripts/dispatch_phase.sh:1318,1326-1331`
- [x] (suggestion) The verdict rule text says the verdict is the rule `review_progress.sh verdict` applies, but that gives `ship=recommended` at round 2 or later with up to two mechanical must-fix, where the verdict must stay `changes-requested`; earlier timelines hold `approved` with `Must-fix: 1` and `Ship: recommended` (issue-269), which now goes to a retry. Say that `Ship: recommended` with any must-fix still writes `changes-requested`, and that the verdict is the bare word `approved` (a decorated "approved (0 findings)" now disagrees, with a self-contradictory reason line) (Claude adversarial) — `.claude/skills/review-code/SKILL.md:828-830`, `.agent/knowledge/host_standing_rules.md:30`
- [x] (suggestion) Step 9a still says "a cold read with findings reaches triage only after the fix and its re-review", while the sentence before sends an `approved` cold read with suggestions straight to triage; narrow it to "with a must-fix" (Codex, Gemini) — `.claude/skills/run-issue/SKILL.md:1251-1252`
- [x] (suggestion) `open_must_fix_box` reads boxes from every `###` sub-section of the entry, where the Integrated Review route reads `### Findings` only; restrict it to `Findings` so a must-fix box quoted under another heading does not make a review disagree (Gemini) — `.agent/scripts/pr_start.py:259-266`

## Implementation
**Status**: complete
**When**: 2026-12-19 20:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-777 at `38f889cb7`
**Addressed**: Local Review (Pre-Push) at `7ca4567dc` (2026-12-19 20:19 -05:00)
**Commits**: 88af84866 3fac6b22c 88c41c865 67da6d8b9 b8602cc50 38f889cb7

### Actions
- [x] (must-fix) The manifest-work `merge` bullet takes triage's suggestion boxes that were open at his `merge` answer: every box of the latest Integrated Review's `### Findings` that is open or carries the `(deferred: …)` that run-issue's "Deferred suggestion-only boxes" step writes when the `merge` checkpoint is written, never only the open ones; run-issue's deferral sentence says the manifest-work follow-up issue takes those deferred boxes. The section's other words kept — `.agent/knowledge/host_standing_rules.md:59`, `.claude/skills/run-issue/SKILL.md:756` (88af84866; pin updated in 38f889cb7)
- [x] (suggestion) The retry text, the guard's comment, `review_progress.sh`'s header and round comment and `review_loop_lifecycle.md` name all three disagreements; the retry prompt names which one from `next`'s reason. The guard's reason names the open box only for `approved` at 0; row for `changes-requested` at 0 with an open `(must-fix)` box — `.agent/scripts/dispatch_phase.sh:1318`, `.claude/skills/run-issue/SKILL.md:555` (3fac6b22c)
- [x] (suggestion) The verdict rule says `**Ship**` does not set the verdict (`ship=recommended` at round 2+ with up to two mechanical must-fix still writes `changes-requested`), that the verdict is the bare word, that a decorated `approved (0 findings)` at 0 disagrees with its value quoted in the reason, and that an older `approved` with `Must-fix: 1` is not a round and as the newest entry goes to a second review. No code change for either input; a row pins the decorated case — `.claude/skills/review-code/SKILL.md:828`, `.agent/knowledge/host_standing_rules.md:30` (88c41c865; pin updated in 38f889cb7)
- [x] (suggestion) Step 9a says a cold read "with a must-fix" reaches triage only after the fix — `.claude/skills/run-issue/SKILL.md:1251` (67da6d8b9)
- [x] (suggestion) `open_must_fix_box` reads boxes under `### Findings` only; unit row for an open `(must-fix)` box under another heading (not read) — `.agent/scripts/pr_start.py:259` (b8602cc50)

### Checks
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the 9 files changed since 2d73db9a9>` at 2026-12-19 20:26 -05:00: "run_script_tests: 1 of 37 suites failed in 277s: test_skill_paths.sh" (two pins on the old host-standing-rules wording); pins updated in 38f889cb7.
- The same command at 2026-12-19 20:32 -05:00: "run_script_tests: all 37 suites passed in 278s (scoped run, 37 of 83)". `test_dispatch_phase.sh` 367 passed, `test_skill_paths.sh` 425 passed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-19 20:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-777 at `9399afcbd`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Scope: round 2's five findings (Local Review at `7ca4567dc`) and the fix diff 2d73db9a9..9399afcbd without `.agent/work-plans` (9 files, +61 -31). Cross-model: skipped (round-3 convergence check, per handoff).

Each round 2 finding is fixed as its box says:
- must-fix (follow-up issue misses deferred boxes): `host_standing_rules.md` now takes every box of the latest Integrated Review's `### Findings` that is open or carries `(deferred: …)`, the marker `review_progress.sh check --deferred` writes (checked at `review_progress.sh:698`); run-issue's deferral step points to it.
- the three disagreement cases are named in run-issue's retry text, the guard comment, `review_progress.sh`'s header and round comment and `review_loop_lifecycle.md`; the guard names the box only for `approved` at 0, using the same strip-and-lowercase as `_norm` in `review_disagrees`; rows pin `changes-requested` at 0 with an open box and the decorated verdict.
- the verdict rule says `**Ship**` does not set the verdict and the verdict is the bare word.
- step 9a says "with a must-fix".
- `open_must_fix_box` reads `section == "Findings"` only; `progress_read.py:257` sets that field; a row pins a box under `### Checks` as not read.

Checks: `test_dispatch_phase.sh` 367 passed, 0 failed; `test_review_code_convergence.sh` 64 passed, 0 failed; shellcheck --severity=warning clean on the changed .sh files; flake8 not run (not installed here; the pr_start.py change is one condition). Governance: no new principle, ADR or consequence item raised by the fix diff. Plan drift: none.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-19 20:40 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the round 3 pre-push review, 281d58980, approved with no finding open)
**After**: publish
**Decision**: publish

Round 1 (45f0edb1e) found 3 must-fix and 4 suggestions, round 2 (2d73db9a9) 1 must-fix and 4 suggestions, and both fix passes closed every box. Round 3 checked the second fix pass's diff and found nothing. No whole-suite pass ran, by the owner's rule of 2026-12-04; the scoped runs were 46 suites (implement), 37 (fix pass 1) and 37 (fix pass 2), all passed.

## Integrated Review
**Status**: complete
**When**: 2026-12-19 20:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #778 at `37286f8`
**Sources**: 3 (Local Review (Pre-Push) @ `45f0edb1e`, round 1; @ `2d73db9a9`, round 2; @ `281d58980`, round 3, approved, which covers 37286f8 via bookkeeping), CI rollup
**Cross-source confirmations**: 0
**CI**: none

The pull request has no review, no conversation comment and no check-run at the head; this root's `ci_wait` is `never` and its validation workflow does not run on pull requests. `review_progress.sh sources` at the head returns no open local finding and no dropped entry: round 1's 3 must-fix and 4 suggestions and round 2's 1 must-fix and 4 suggestions were closed by the two fix passes, and round 3 checked the second fix diff and found nothing. The only change after round 3 (281d58980..37286f8) is this issue's `progress.md`.

### Findings
None open.

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-19 20:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #778 at `37286f8`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 2

Codex was given the pull request's title, URL and diff only (the issue's `plan.md` and `progress.md` left out of the diff); it completed (EXIT=0). Findings judged by the lead against the code at `37286f8`.

### Findings
- [x] (must-fix) The follow-up issue can lose suggestions the owner deferred: on a `findings` checkpoint answered `merge`, the deferral step closes the suggestion boxes of the latest `## Integrated Review`; step 9a's cold read then runs and its triage writes a newer `## Integrated Review` that supersedes the earlier one and does not re-list its boxes (triage-reviews, "superseded"), and the follow-up rule reads only the latest Integrated Review. Collect the open or deferred suggestion boxes across this pull request's Integrated Reviews, each once — `.agent/knowledge/host_standing_rules.md:59`
- [x] (suggestion) `must_fix_count` calls `int()` on an unbounded `\d+`, which raises `ValueError` past Python's 4300-digit limit and stops `next` and `round` with a traceback; nothing writes such a count (review-code writes the count of its boxes) and the failure is loud, not a wrong route, so it is a suggestion: bound the match (e.g. `\d{1,6}`) or treat the conversion error as unreadable, with a test — `.agent/scripts/pr_start.py:256`
- [x] (suggestion) The "Deferred suggestion-only boxes" text still says a retriage on the same still-open boxes makes row 19 re-raise `checkpoint:findings`; since this change, suggestion-only boxes raise `checkpoint:merge` and only a blocking box raises `findings`. Update the reason given there — `.claude/skills/run-issue/SKILL.md:771`

## Implementation
**Status**: complete
**When**: 2026-12-19 21:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #778 at `164b594da`
**Addressed**: Local Review at `37286f8` (2026-12-19 20:43 -05:00)
**Commits**: da66352eb, 164b594da, 9b94b6022, 6c7d21fe8

### Actions
- [x] (must-fix) The manifest-work follow-up issue now takes the open or deferred suggestion boxes of every `## Integrated Review` of the pull request, each suggestion once, not only the latest entry's; the section's other words are kept, and run-issue's pointer sentence already agrees, so it is unchanged — `.agent/knowledge/host_standing_rules.md:59`; assertion updated in `.agent/scripts/tests/test_skill_paths.sh:1430`
- [x] (suggestion) `must_fix_count` reads a count of more than six digits as unreadable (match bounded to `\d{1,6}`), which takes the route a missing count takes (`review_disagrees` False, today's verdict route, counted as a round as today); rows added to the pr_start table and the guard — `.agent/scripts/pr_start.py:245`
- [x] (suggestion) The retriage reason in "Deferred suggestion-only boxes" now says suggestion-only boxes raise `checkpoint:merge` again and only a blocking box raises `checkpoint:findings`; the paragraph's other sentences checked against `dispatch_phase.sh` and left as they are — `.claude/skills/run-issue/SKILL.md:771`

### Checks
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files .agent/scripts/pr_start.py .agent/scripts/tests/test_dispatch_phase.sh .agent/knowledge/host_standing_rules.md .claude/skills/run-issue/SKILL.md .agent/scripts/tests/test_skill_paths.sh` (37 of 83 suites, 20:57): "run_script_tests: all 37 suites passed in 278s (scoped run, 37 of 83)". An earlier run without the test update failed test_skill_paths.sh on the old wording, fixed in 164b594da.

## Local Review
**Status**: complete
**When**: 2026-12-19 21:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #778 at `099a927c7`
**Depth**: Deep (reason: fix-round re-review, classified on the whole diff: 19 files, +1323 -53, governance and routing files)
**Must-fix**: 0 | **Suggestions**: 5

Re-review of the fix pass (6fbd2a76e..099a927c7, commits 9b94b6022, da66352eb, 6c7d21fe8, 164b594da) answering the cold read at `37286f8`. The cold read's must-fix (the follow-up issue reads every Integrated Review of the pull request) and both its suggestions (a bounded Must-fix count; the retriage reason in run-issue) are fixed as described. Specialists: static analysis (shellcheck on the two changed test files, flake8 on `pr_start.py`: clean), governance and plan drift (the fix pass stays in the plan's files; nothing missing), Claude adversarial (two suggestions), cross-model Gemini and Codex on the whole pull request (both EXIT=0). Suites run here: `test_skill_paths.sh` 425 passed, `test_dispatch_phase.sh` 369 passed. Not raised again: the decided items of the handoff. Dropped: Gemini's "verify `cmd_sources` for a disagreeing review's boxes" (triage judges those boxes like any other local finding, no wrong route) and Codex's test request for the bookkeeping transition (`test_triage_reviews_integration.sh` case h1 covers bookkeeping coverage; an approved verdict does not change how `sources` reads unchecked boxes).

Two findings Codex and Gemini labelled must-fix are suggestions here, with the reason written down. An approved review with an open must-fix box and a missing count does not reach a merge unseen: `next` sends it to triage, `sources` lists its open box, and `is_blocking_box` raises `findings`. A suggestion box that an earlier Integrated Review left open is closed before any later triage runs: by the deferral step at a `merge` answer (retriage is offered only at `merge-refused`, after that answer) or by the fix pass, which ticks or defers each box under the manifest rule. So the follow-up issue takes no item a later entry dismissed, except a deferred box that a later change fixed by the way, which only adds a finished item to an issue the owner reads.

### Findings
- [ ] (suggestion) The follow-up rule takes every open or deferred suggestion box of every Integrated Review, so a box a later entry recorded as fixed or a false positive would still go into the follow-up issue (Claude adversarial and Codex both raised it; reached today only by a deferred box a later change fixed, see above). One clause closes it: "except one a newer entry records as fixed or dismissed" — `.agent/knowledge/host_standing_rules.md:59`
- [ ] (suggestion) `review_disagrees` returns False on a missing or unreadable count before it checks `open_must_fix_box`, so an `approved` review with an open must-fix box and no readable count is routed by its verdict; triage catches the box (above), but checking the box whatever the count would stop it at the review (Gemini, Codex) — `.agent/scripts/pr_start.py:292`
- [ ] (suggestion) `_LEADING_COUNT` reads `0.5`, `0-1` and `0/2` as 0, because `\b` matches before punctuation (Gemini, Codex), and since the six-digit bound an `approved` review with a count of seven or more digits reads as no count and is routed by its verdict, where before it was a disagreement (Claude adversarial). Nothing writes such counts. A stricter read covers both: allow only the end, a space or `|` after the digits, and read an over-long count as nonzero unless every digit is 0, with rows in the pr_start table — `.agent/scripts/pr_start.py:245`
- [ ] (suggestion) `is_blocking_box` treats any open box whose text is `No issues found. LGTM.` as non-blocking whatever its label, so `- [ ] (must-fix) No issues found. LGTM.` raises `merge`, not `findings`; nothing writes that box (triage writes the bare marker), but requiring an empty `source_hint` would match the docstring's "bare marker" (Gemini) — `.agent/scripts/pr_start.py:331`
- [ ] (suggestion) Step 4's text on a `retry` of a disagreeing review does not say that a disagreeing cold read is retried with the cold-read task line; only step 9a says so, and a host reading step 4 alone would dispatch a full PR-mode review. A pointer to step 9a would close it (Gemini) — `.claude/skills/run-issue/SKILL.md:560`

## Integrated Review
**Status**: complete
**When**: 2026-12-19 21:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #778 at `099a927`
**Sources**: 2 (Local Review @ `099a927` (exact, the re-review after the cold read's fix pass), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments at this head, and no check ran (this root's `ci_wait` is `never`; its validation workflow does not run on pull requests). The five suggestions below are the local review's, each checked against the code at this head; four hold and are carried as `(suggestion)` for the owner's merge question, one is a false positive. None would produce a wrong or unsafe result if left, so none is raised to must-fix.

### Findings
- [x] (suggestion) The follow-up rule takes every open or deferred suggestion box of every Integrated Review, so a box a later entry recorded as fixed or a false positive would still go into the follow-up issue (Claude adversarial and Codex both raised it; reached today only by a deferred box a later change fixed). One clause closes it: "except one a newer entry records as fixed or dismissed". Confirmed: the bullet says "every suggestion box of each such entry's `### Findings` that is open or carries that deferral" with no exclusion; the cost is a follow-up issue listing an item already done, not a wrong merge — `.agent/knowledge/host_standing_rules.md:59` (deferred: owner answered merge on 2026-12-19; parked in the inbox)
- [x] (suggestion) `review_disagrees` returns False on a missing or unreadable count before it checks `open_must_fix_box`, so an `approved` review with an open must-fix box and no readable count is routed by its verdict; triage catches the box, but checking the box whatever the count would stop it at the review (Gemini, Codex). Confirmed by a call at this head: an `approved` entry with no `**Must-fix**` field and an open `(must-fix)` box gives False; triage's `is_blocking_box` still blocks that box, so it cannot reach merge unseen — `.agent/scripts/pr_start.py:292` (deferred: owner answered merge on 2026-12-19; parked in the inbox)
- [x] (suggestion) `_LEADING_COUNT` reads `0.5`, `0-1` and `0/2` as 0, because `\b` matches before punctuation (Gemini, Codex), and since the six-digit bound an `approved` review with a count of seven or more digits reads as no count and is routed by its verdict, where before it was a disagreement (Claude adversarial). Nothing writes such counts. A stricter read covers both: allow only the end, a space or `|` after the digits, and read an over-long count as nonzero unless every digit is 0, with rows in the pr_start table. Confirmed by a call at this head: `must_fix_count` gives 0 for `0.5` and None for `1234567` — `.agent/scripts/pr_start.py:245` (deferred: owner answered merge on 2026-12-19; parked in the inbox)
- [x] (suggestion) Step 4's text on a `retry` of a disagreeing review does not say that a disagreeing cold read is retried with the cold-read task line; only step 9a says so, and a host reading step 4 alone would dispatch a full PR-mode review. A pointer to step 9a would close it (Gemini). Confirmed: the step 4 paragraph says a `retry` "re-dispatches `review-code`" with no mention of the cold read; step 9a (around line 1254) carries the rule — `.claude/skills/run-issue/SKILL.md:560` (deferred: owner answered merge on 2026-12-19; parked in the inbox)

### False positives
- (Local Review @ `099a927`, Gemini) `is_blocking_box` treats `- [ ] (must-fix) No issues found. LGTM.` as non-blocking — the box's `text` from `progress_read.py` (line 253) keeps its leading parenthesis, so that box's text is `(must-fix) No issues found. LGTM.`, which is not equal to the bare marker, and `is_blocking_box` returns True for it (checked by a call at this head); only a box with no label at all matches the marker clause, which is the docstring's "bare marker".

## Checkpoint
**Status**: complete
**When**: 2026-12-19 22:59 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

Asked "Merge pull request 778 into main now with F1 to F4 deferred, or fix them first?", with the four open suggestions of the Integrated Review at a92e2d53a quoted (F1 `host_standing_rules.md:59`, F2 `pr_start.py:292`, F3 `pr_start.py:245`, F4 `run-issue/SKILL.md:560`), the owner answered: "Merge (Recommended)". That option's text: "Merges pull request 778 into main and closes issue 777. F1 to F4 are recorded as deferred on the timeline and parked as one inbox line; nothing else tracks them. Undone by a revert pull request."

On this branch's own routing the question is the merge checkpoint; `next` on main still raises `findings` for suggestion boxes, so the answer is recorded under that name. The host did not answer `address` here (owner, 2026-12-19: "No, ask me (Recommended)"). The cold read for this pull request ran (6fbd2a76e). The re-fetch on the answer found no review, no comment and no check on head 099a927c7.
