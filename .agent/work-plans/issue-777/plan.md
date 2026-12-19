# Plan: A review round that raises only suggestions goes to the merge question, not to another round

## Issue

https://github.com/rolker/agent_workspace/issues/777

## Context

Today a review's route depends on its verdict or on any open box, never on
whether the findings block. Checked in the files:

- `dispatch_phase.sh` `cmd_next`: a `## Local Review (Pre-Push)` goes to `checkpoint:publish` only on verdict `approved` (line 1453), else to `address-findings` (1457-1459). A post-publish `## Local Review` goes to `triage-reviews` on `approved` and to `address-findings` otherwise, no checkpoint (1469-1471). An `## Integrated Review` with any open box that is not the LGTM placeholder raises `checkpoint:findings` (1477-1479).
- A `merge` or `findings` checkpoint answered `address` already routes to `address-findings` (1388-1394), so the owner can still send a round from the merge question.
- `merge_pr.sh` review gate (1599-1654): a Local Review at the head must have verdict `approved` (1645); an Integrated Review must be `complete` and have no open box whose hint starts `must-fix` or `cross-confirmed` (1601, 1653). An open `suggestion` box passes both. An open `should-fix` box also passes the gate.
- `review_progress.sh`: `verdict` answers `ship=recommended` at zero must-fix (lines 221-222) and `next` never reads it. `findings` lists every unchecked box of the latest review, the LGTM placeholder aside (651-690); `sources` and `cold-read` do not look at labels or verdict (`cold-read` reads only the `**Depth**` words, run-issue step 9a item 1).
- The cold read has no route of its own: run-issue step 9a says its `## Local Review` is "routed like any PR-mode review, with no router change" (step 9a item 2, closing paragraph). So a cold read that writes `changes-requested` on suggestions alone goes to `address-findings` with no question, which is what happened on #775.
- `address-findings` actions every unchecked pre-push box, suggestions included (SKILL.md "Pre-push actions all unchecked findings").

## Approach

The rule: a review whose findings are all suggestions writes `approved`; a triage whose open boxes are all `(suggestion)` goes to the merge question, which is the owner's. This is the issue review's first recommendation, and it holds against the checks above: `approved` already routes pre-push to `publish` and post-publish (cold read included) to triage, and the gate passes it, so those two routes need no dispatch change. Only the triage stage needs one.

1. **Verdict rule, in `review-code`** (Verdict section and Next step, SKILL.md lines ~807-836, and its cold-read mode). `**Verdict**: approved` when `**Must-fix**: 0`, with the suggestions kept as unchecked `(suggestion)` boxes; `changes-requested` only with a must-fix. `review_progress.sh verdict` already says the same (`ship=recommended`); the skill names it as the source. This covers rounds 1 (pre-push), 2 (review after a fix on the PR) and 3 (cold read) with the same sentence. Residual risk, stated: a reviewer that ignores the rule writes `changes-requested` at `**Must-fix**: 0`. That entry never reaches `merge_pr.sh`: `cmd_next` sends it to `address-findings` (1459, 1471) and the host dispatches it with nobody asked, which is #775's cold read at 14:42. Step 1a closes it.
1a. **Disagreement guard, in `cmd_next`** (`dispatch_phase.sh`, both `Local Review (Pre-Push)` and `Local Review` branches). Read the leading integer of `**Must-fix**` (`progress_read.py` gives `"0 | **Suggestions**: 2"`, so the leading integer is what counts). When the verdict and the count disagree, `approved` with more than 0 or anything other than `approved` with 0, emit `checkpoint:unexpected` with the reason "verdict <v> disagrees with Must-fix <n>", before the `approved`, `address-findings`, `publish` and `triage-reviews` emits. A missing or unparseable count is not a disagreement (older entries keep today's route). Checkpoint choice: `unexpected` already exists, is answered by the owner except in the narrow cases `/orchestrator` line 82 names (none of which fits), and its dialog is the plain "no row matches" one. `findings` and `rounds` are rejected because the host answers `address` there, which is the fault being closed; a new name would change `run-issue` (line 221's list), `/orchestrator`'s table and the nine-name vocabulary for no gain. `run-issue`'s `unexpected` text gets one sentence naming this case so the owner reads it as "reviewer departed from the verdict rule".
2. **Label vocabulary, in one place**: the `triage-reviews` format section (where the labels are written, SKILL.md ~447), cited from `docs/design.md#review-loop-and-timeline` and from `review-code`. ADR-0013 has no section on finding labels (only the example at lines 114-118) and is not amended. The text states two sets separately. Dispatch (`cmd_next`) treats as blocking, raising `checkpoint:findings`: `must-fix`, `cross-confirmed`, `should-fix`, and any box with no label or an unknown one; non-blocking: exactly `suggestion`. The merge gate (`merge_pr.sh` 1601) blocks a merge only on `must-fix` and `cross-confirmed`; `should-fix` and unlabelled boxes pass it, and reach it only after an owner `merge` at `findings`, so no route skips a question. `should-fix` appears in #775's triage entries only; `triage-reviews` writes `must-fix` or `suggestion` from now on. The gate's regex is left alone (out of scope, noted).
2a. **A suggestion two sources raise.** Decision: two sources agreeing is not a raise. `triage-reviews` keeps the severity: a finding both sources call a suggestion is written `(suggestion)` with `(also raised by <source>)` in its text, and `(cross-confirmed)` stays the label of findings at must-fix severity only (SKILL.md 446, 474 say so). The gate regex and `cmd_next` then need no change. Raising such a suggestion is step 3's raise, with a reason. The alternative (label `(cross-confirmed, suggestion)`) is rejected: the gate's prefix match would block a merge on it.
3. **Raising a suggestion** (Quality Standard). `review-code` step 5 gets: a concern about error handling, a silent failure, stale data or missing validation is must-fix unless the failure cannot occur, and the reason it cannot is written in the box. Who may raise a suggestion to must-fix: `triage-reviews` (the integrator, with the code in front of it) and the owner at the merge question (`address`); a reviewer simply labels it must-fix in the first place. The reason is written on the box itself (`- [ ] (must-fix) <text> (raised from suggestion: <reason>)`) and in the entry's decision note. `address-findings` may defer a box only with a reason, as today, and may not relabel it. Agreement of two sources is not in this list of raises (step 2a).
4. **Triage route, in `dispatch_phase.sh`** *(answer-dependent: see the section below)*. In the `Integrated Review` branch, when every open non-placeholder box has hint `suggestion`, emit `checkpoint:merge` with the reason "only suggestions open"; any other open box still emits `checkpoint:findings`. Hint is read as `gate` reads it (`source_hint`, prefix match), with a helper shared by test and route.
5. **Suggestions at the merge question** *(answer-dependent)*. `run-issue`: the `merge` dialog lists the open suggestion boxes with `file:line`, and offers `merge` (defers them: existing "Deferred suggestion-only boxes" step is extended from `findings` + `merge` to this `merge`) and `address`. They are closed as deferred on `merge`; no follow-up issue is opened (opening one stays the owner's, apart from the manifest rule's standing exception, which is untouched). The pre-push case: `publish` is the host's as today, and its dialog lists the review's open suggestions so the owner sees them at the merge question later, since `sources` carries unchecked boxes of an `approved` review to triage.
6. **Texts that say the rule**: `run-issue` (routing summary near lines 213-215, 9a closing paragraph, merge dialog), `review-code`, `triage-reviews` (label vocabulary, the raise step, route), `address-findings` (pre-push note), `docs/design.md#review-loop-and-timeline` (the `triage-reviews` row at line ~956 and the review-code route text), `host_standing_rules.md`, three bullets of the lighter level: (a) line 56, the pre-push "suggestions only" host-written `publish`: no longer needed, a suggestion-only pre-push review is `approved` and raises `publish` itself (the fix-pass-for-a-must-fix half stands); (b) line 57, the `findings` bullet "The host answers `address` only for a must-fix": now true of every level, because a suggestion-only triage no longer reaches `findings`; the sentence about the `publish` checkpoint's body feeding the dialog is replaced by the merge dialog listing them; (c) line 58, the cold-read bullet "with suggestions only, it is not dispatched": the cold read writes `approved` at must-fix 0, so `next` sends it to triage; the sentence shrinks to the must-fix case. The lighter level's other rows stand until it ends. `/orchestrator` is edited only per the answer below.
7. **Roadmap**: Path 3 line gets the check `gh-issue 777 closed`.

## Answers to the nine Issue Review Actions

1. Design picture: `docs/design.md#review-loop-and-timeline` is updated in step 6; the who-may-answer question is the owner's, asked alone (section below), and no `/orchestrator` file is edited before it is answered.
2. Verdict rule vs the review gate: one rule, step 1 (`approved` at must-fix 0). Checked against `merge_pr.sh` lines 1645 and 1653 (passes) and against open boxes under `approved`: dispatch ignores them for Local Review (lines 1446-1471 route on verdict only), `findings` and `sources` carry them to triage.
3. Real defect labelled a suggestion: step 3.
4. Tests: see Tests, a row per route.
5. Verdict rule first: step 1, then its effect on triage's open-box routing: step 4 (an open suggestion alone no longer raises `findings`).
6. Vocabulary: step 2; `should-fix` is on the blocking side.
7. Unaddressed suggestions: listed at the merge question and closed as deferred on `merge` (step 5); dropped is refused (silent), follow-up issue stays the owner's.
8. The `address` question: its own section below.
9. Roadmap check: step 7.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/dispatch_phase.sh` | Both Local Review branches: verdict/count disagreement guard -> `checkpoint:unexpected` (step 1a); Integrated Review branch: suggestion-only -> `checkpoint:merge` (step 4) |
| `.agent/scripts/tests/test_dispatch_phase.sh` | New fixtures and rows (Tests) |
| `.agent/scripts/tests/test_merge_pr_gate.sh` | Rows: approved Local Review with an open suggestion box, Integrated Review with open suggestion and with open `should-fix`: gate result as checked |
| `.agent/scripts/tests/test_triage_reviews_integration.sh` | Row: an approved review's open suggestion box reaches `sources` |
| `.agent/scripts/tests/test_review_code_convergence.sh` | A firm pin of the verdict rule (`approved` at `**Must-fix**: 0`) beside the handoff-word pins at lines 361-376 |
| `.claude/skills/{review-code,triage-reviews,address-findings,run-issue}/SKILL.md` | Steps 1-3, 5, 6 (`test_skill_size.sh` budget checked) |
| `docs/design.md`, `docs/roadmap.md`, `.agent/knowledge/host_standing_rules.md` | Steps 2, 6, 7 (ADR-0013 not edited) |
| `.claude/skills/orchestrator/SKILL.md` | Only per the answer below |

## Tests

Suites expected to change: `test_dispatch_phase.sh`, `test_merge_pr_gate.sh`, `test_triage_reviews_integration.sh`, and `test_design_anchors.sh` is run if a heading changes. The implement pass runs `run_script_tests.sh -j 4 --no-full --files <changed>`.

Cases to add in `test_dispatch_phase.sh` (new `integrated_review` box kinds `suggestion`, `suggestion+must`, `should-fix`, `unlabelled`):
- Disagreement guard, pre-push and post-publish alike: `changes-requested` at `**Must-fix**: 0` -> `checkpoint:unexpected`; `approved` at `**Must-fix**: 2` -> `checkpoint:unexpected`; `changes-requested` at 1 -> `address-findings` and `approved` at 0 -> `publish` / `triage-reviews` (unchanged); no `**Must-fix**` field -> today's route. A cold read with `changes-requested` at 0 is the same post-publish row.
- Pre-push `approved` with an open `(suggestion)` box -> `checkpoint:publish`; `changes-requested` with the same box -> `address-findings` (unchanged).
- Post-publish `Local Review` `approved` with an open suggestion box -> `triage-reviews`; with the cold-read `**Depth**` words, same.
- Integrated Review: suggestion only -> `checkpoint:merge`; suggestion beside a must-fix -> `checkpoint:findings`; `should-fix` only and unlabelled only -> `checkpoint:findings`; suggestion beside the LGTM placeholder -> `checkpoint:merge`.
- Cross-confirmed: a box `(suggestion) ... (also raised by <source>)` alone -> `checkpoint:merge`; a `(cross-confirmed)` box alone -> `checkpoint:findings`. In `test_merge_pr_gate.sh`, a `(cross-confirmed)` open box blocks and a `(suggestion) ... (also raised by ...)` box passes.
- `merge` checkpoint answered `address` after a suggestion-only triage -> `address-findings` (route exists; row pins it); answered `merge` -> `merge`.
- Unchanged must-fix cases keep their rows.

## Prior Art

The manifest-work lighter level (`host_standing_rules.md`, lines 48-59) already does this by hand: the host writes a `publish` checkpoint so suggestions skip a round, lists them at `findings`, and opens one follow-up issue on `merge`. This plan moves the first part into the router and the writer's rule, drops the host-written checkpoint, and leaves the follow-up-issue authorization as it is. Rejected: routing on the `**Must-fix**` count in `next` (the gate needs `approved` on the entry, so two places would have to agree).

## Serves

README goal "A safeguard has to earn its cost"; `docs/design.md#review-loop-and-timeline`.

## Design Picture

Changes `docs/design.md#review-loop-and-timeline` (what a suggestion-only review writes, where a suggestion-only triage goes), in the same PR. The checkpoint table in `/orchestrator` changes only if the owner's answer is the first one below.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | A round on suggestions alone becomes the owner's choice; must-fix rounds are untouched |
| Keep one current design | Design section edited with the code (ADR-0017) |
| Verify before claiming | Routes checked in file and line; rows pin each |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0013 | Yes | Label vocabulary written once; `should-fix` named |
| ADR-0017 | Yes | Step 6 |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| Triage route | `run-issue` dialog and deferral step, design, tests | Yes |
| Verdict rule | `review-code`, `address-findings` pre-push note | Yes |
| Lighter level overlap | `host_standing_rules.md` sentence | Yes |
| Gate regex for `should-fix` | `merge_pr.sh` | No: out of scope, noted |

## The owner's question: may the host still answer `address` on suggestions alone?

This plan is written on the "No" reading. The steps that depend on the answer are 4, 5 and the `/orchestrator` edit, kept together here; a "Yes" changes those only. Steps 1-3, 1a, 2a, 6 (except the orchestrator line) and 7 are the same either way.

- **No (the plan's reading, from the roadmap line "A review round that raises only suggestions goes to the merge question, not to another round").** A suggestion-only triage raises `checkpoint:merge`; the host answers nothing there; the owner answers `merge` or `address`. Rounds: none unless the owner says `address`. Questions reaching the owner: only the merge question every pull request gets, which now lists the suggestions; an `address` costs one more merge question after the extra round. Edited: `dispatch_phase.sh` route, its test rows, the `run-issue` dialog and deferral step, and one sentence in the `/orchestrator` checkpoint table (the `findings` row is raised only with a blocking box open, so the host's `address` there is for must-fix only). Cost of "No": the host can no longer send a suggestion it judges worth a round to one without the owner (the issue grants some were worth it, such as two untested routes). The ways left are triage raising it to must-fix with a written reason (step 3), or the owner answering `address` at `merge`.
- **Yes (the host may still answer `address` on suggestions alone, as today).** Step 4 is not made: a suggestion-only triage still raises `findings`, and the host may answer `address`. There is no limit on how often: `/orchestrator` lines 86-90 limit repeated host `address` at `rounds` only, not at `findings` (the issue's Not-in-scope names that limit as missing). Rounds on #775: of the three extra rounds, two were host `address` answers at `findings` (11:13, 11:26), which "Yes" keeps; steps 1-3 and 1a remove only the cold read's round (14:42), and the pre-push rounds there were must-fix. Questions reaching the owner: none for those rounds, and a `findings` dialog the host answers itself lists the suggestions to no one, so step 5 would shrink to a list in the timeline entry the owner may never read. Edited: no route change, no `/orchestrator` edit.

## Routes checked against the issue's sentence

Can a round whose findings are all suggestions reach a fix round with nobody asked? Pre-push review: `approved` goes to `publish`; `changes-requested` at 0 or `approved` at more than 0 goes to `checkpoint:unexpected` (1a). Post-publish review and cold read (same entry type): `approved` goes to triage; a disagreement goes to `unexpected`. Triage with only suggestions open: `checkpoint:merge`, owner's. A cross-confirmed suggestion: stays `(suggestion)` (2a), so the same. A verdict that disagrees with its counts: 1a. Remaining routes, stated: a review with no `**Must-fix**` count keeps today's route; a triage box with no label, an unknown label or `should-fix` still raises `findings` (blocking by design, so a mislabel fails safe; `triage-reviews` writes only `must-fix` or `suggestion` from now on); and the owner's `address` at `merge` is his own answer.

## Open Questions

- The owner's question above, put to him alone at the plan checkpoint before any file is edited.

## Out of Scope

A limit on fix-and-review rounds after publishing whatever they find (item 7 of #477's later work), and a repeat limit for `address` at the `findings` checkpoint (none exists today; it matters only under a "Yes" answer). The other loop gaps from the #775 drive: outside reviewers get no list of settled points, the cold read is handed the plan's approach, and the box-ticking helper reaches only the newest entry.

## Estimated Scope

Single PR.
