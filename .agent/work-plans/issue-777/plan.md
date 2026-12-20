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

1. **Verdict rule, in `review-code`** (Verdict section and Next step, SKILL.md lines ~807-836, and its cold-read mode). `**Verdict**: approved` when `**Must-fix**: 0`, with the suggestions kept as unchecked `(suggestion)` boxes; `changes-requested` only with a must-fix. `review_progress.sh verdict` already says the same (`ship=recommended`); the skill names it as the source. This covers rounds 1 (pre-push), 2 (review after a fix on the PR) and 3 (cold read) with the same sentence. Residual risk, stated: a reviewer that ignores the rule writes `changes-requested` at `**Must-fix**: 0`. Without a guard `cmd_next` sends that entry to `address-findings` (1459, 1471) and the host dispatches it with nobody asked, which is #775's cold read at 14:42. Step 1a closes it.
1a. **Disagreement guard, in `cmd_next`** (`dispatch_phase.sh`, both `Local Review (Pre-Push)` and `Local Review` branches). Read the leading integer of `**Must-fix**` (`progress_read.py` gives `"0 | **Suggestions**: 2"`, so the leading integer is what counts). When the verdict and the count disagree, `approved` with more than 0 or anything other than `approved` with 0, emit `checkpoint:phase-failed` with `phase="review-code"` and a reason naming the verdict and the count ("verdict <v> disagrees with Must-fix <n>"), by `emit("checkpoint:phase-failed", <reason>, phase="review-code")`. A review whose verdict contradicts its own count is a malformed review, and the work goes to a second review, never to a fix round. The guard comes before every verdict route of the branch: in the pre-push branch before `checkpoint:publish` and before `checkpoint:rounds` (which the host may answer `address`, so the guard must precede it, with a row at `MAX_ROUNDS`); in the post-publish branch before `triage-reviews` and `address-findings`. A missing or unparseable count is not a disagreement (older entries keep today's route). Why this checkpoint, checked in the code: the `Checkpoint` block (`dispatch_phase.sh` 1361-1414) routes `**After**: phase-failed` with a `**Phase**` and `retry` to `emit(phase, ...)` (1409-1411, `review-code` here), `takeover` to the same phase with `mode="inline"`, and `stop` ends the drive (row 2, line 1300). `**Phase**` is the `phase=` line `next` printed, which the host copies into the `## Checkpoint` it writes (`run-issue` line 696, 707), so the entry carries `**Phase**: review-code`. `/orchestrator` (line 81) lets the host answer `retry` there and keeps `takeover` for the owner, with the owner's turn after two host `retry` answers in a row for the same phase. No new checkpoint name, answer token or route is added, so the nine-name vocabulary, `/orchestrator`'s table and `cmd_next`'s `Checkpoint` block stay as they are. Left out: routes for `**After**: unexpected` (the first review's example) or a new checkpoint name. Both add routes, a new dialog and an owner question for a reviewer's writing mistake that a second review corrects.
1b. **`run-issue` text for the guard.** Step 4, where `phase-failed` is described (line ~542): one sentence saying a complete review whose verdict and `**Must-fix**` count disagree is raised by `next` as `phase-failed` with `phase=review-code`; the dialog shows the verdict and the count; a `retry` re-dispatches `review-code` and its handoff tells the reviewer that its last entry's verdict and count disagreed and quotes the verdict rule (`approved` at `**Must-fix**: 0`, `changes-requested` only with a must-fix). The handoff line is the host's, added to the dispatch prompt; `cmd_handoff` is not changed. Step 9a: a retry after a disagreeing cold read is dispatched with the cold-read task line, as 9a already says for a failed one. Read in `review_progress.sh` `cmd_cold_read` (789-847): `cold-read` answers `yes` for the disagreeing entry, because it tests only base type `Local Review`, `**Status**: complete` and the `**Depth**` words, never verdict or count. So the disagreeing read counts as the cold read that ran: 9a does not dispatch a second one on its own, and the retry the owner or the host answers is the only second read; the retry's entry carries the same `**Depth**` words and is routed by `next` like any PR-mode review. A `takeover` follows 9a's existing takeover text. Nothing in `cold-read` changes.
1c. **A disagreeing review is not a round** (the third plan review's must-fix; decided: not counted, so no early round and nothing for the owner). Checked: `round_count()` (`dispatch_phase.sh` 1278-1293) and `review_progress.sh round` (175-206) count every complete, branch-correlated `## Local Review (Pre-Push)`, so a disagreeing entry would raise the retry's round number by one, `cmd_handoff` (650-668) would send the retry as "round 3: a narrow convergence check ... no cross-model reviewers", and `checkpoint:rounds` would come one round early. One predicate decides it: `review_disagrees(entry)` in `pr_start.py`, beside `_counts_no_findings` and `is_lgtm_placeholder`, which `dispatch_phase.sh` (line 1175) and `review_progress.sh` (190, 480, 669) already import (checked). It reads the entry's `**Verdict**` and the leading integer of `**Must-fix**` (the `_COUNTS` read: `"0 | **Suggestions**: 2"` is 0). True when the verdict is `approved` with a count above 0, or a verdict other than `approved` with count 0. False when the verdict is absent or the count is missing or unparseable (older entries keep today's route and today's count). Three callers, one rule: the guard in `cmd_next` (step 1a), `round_count()` (skips an entry the predicate calls disagreeing) and `review_progress.sh round` (the same skip). What the retry is told: with the disagreeing entry not counted, the pre-push round number for the retry after a disagreeing round-N review is N, the same round, and `prev_must_fix` is read from the last counted (agreeing) entry, so `-` after a disagreeing round 1 and the round N-1 value after a disagreeing round N. The retry is dispatched as round N, never as a narrow round-3 check, with its cross-model reviewers; and `checkpoint:rounds` comes when N agreeing rounds have run, not one earlier. PR mode: review-code (line ~204, the sentence on the PR-mode count) gets one sentence: a complete `## Local Review` whose verdict and `**Must-fix**` count disagree is not counted, as the pre-push count does not count it, so a host counting PR-mode rounds by hand gives the retry the same round number as the review it re-runs. The PR-mode count stays the host's own (no script counts it); only the sentence and the shared predicate are added. Rejected: counting it and putting the early round to the owner (a reviewer's writing mistake would cost a round and a question).
2. **Label vocabulary, in one place**: the `triage-reviews` format section (where the labels are written, SKILL.md ~447), cited from `docs/design.md#review-loop-and-timeline` and from `review-code`. ADR-0013 has no section on finding labels (only the example at lines 114-118) and is not amended. The text states two sets separately. Dispatch (`cmd_next`) treats as blocking, raising `checkpoint:findings`: `must-fix`, `cross-confirmed`, `should-fix`, and any box with no label or an unknown one; non-blocking: the severity word `suggestion`. A box's hint is the whole parenthesis (`suggestion, Local Review` when `triage-reviews` writes `(<severity>, <source>)`); the severity word is what it starts with, before the first comma, and the route matches that start, as `gate` does (the label with its source, `suggestion, Local Review`, is one suggestion box, not a blocking one). The merge gate (`merge_pr.sh` 1601) blocks a merge only on `must-fix` and `cross-confirmed`; `should-fix` and unlabelled boxes pass it, and reach it only after an owner `merge` at `findings`, so no route skips a question. `should-fix` appears in #775's triage entries only; `triage-reviews` writes `must-fix` or `suggestion` from now on. The gate's regex is left alone (out of scope, noted).
2a. **A suggestion two sources raise.** Decision: two sources agreeing is not a raise. `triage-reviews` keeps the severity: a finding both sources call a suggestion is written `(suggestion)` with `(also raised by <source>)` in its text, and `(cross-confirmed)` stays the label of findings at must-fix severity only (SKILL.md 446, 474 say so). The gate regex and `cmd_next` then need no change. Raising such a suggestion is step 3's raise, with a reason. The alternative (label `(cross-confirmed, suggestion)`) is rejected: the gate's prefix match would block a merge on it.
3. **Raising a suggestion** (Quality Standard). `review-code` step 5 gets: a concern about error handling, a silent failure, stale data or missing validation is must-fix unless the failure cannot occur, and the reason it cannot is written in the box. Who may raise a suggestion to must-fix: `triage-reviews` (the integrator, with the code in front of it) and the owner at the merge question (`address`); a reviewer simply labels it must-fix in the first place. The reason is written on the box itself (`- [ ] (must-fix) <text> (raised from suggestion: <reason>)`) and in the entry's decision note. `address-findings` may defer a box only with a reason, as today, and may not relabel it. Agreement of two sources is not in this list of raises (step 2a).
4. **Triage route, in `dispatch_phase.sh`** (the owner's decision, section below). In the `Integrated Review` branch, when every open non-placeholder box has hint `suggestion`, emit `checkpoint:merge` with the reason "only suggestions open"; any other open box still emits `checkpoint:findings`. Hint is read as `gate` reads it (`source_hint`, severity word at the start), with a helper shared by test and route.
5. **Suggestions at the merge question** (the owner's decision). `run-issue`: the `merge` dialog lists the open suggestion boxes with `file:line`, and offers `merge` (defers them: existing "Deferred suggestion-only boxes" step is extended from `findings` + `merge` to this `merge`) and `address`. They are closed as deferred on `merge`; no follow-up issue is opened (opening one stays the owner's, apart from the manifest rule's standing exception, which is untouched). The pre-push case: `publish` is the host's, and the owner's second decision (section below) is a rule for the host's answer there: when only suggestions are open in the review, the host answers `publish`, never `address`; `address` at `publish` stays for a must-fix and for the owner. `sources` carries the unchecked boxes of an `approved` review to triage, which lists them at the merge question; the `publish` dialog lists them too. This is a rule for the host's answer, not a route change: `cmd_next` still raises `checkpoint:publish` for an approved pre-push review and `address` there still routes to `address-findings`.
6. **Texts that say the rule**: `run-issue` (routing summary near lines 213-215, 9a closing paragraph, merge dialog), `review-code`, `triage-reviews` (label vocabulary, the raise step, route), `address-findings` (pre-push note), `docs/design.md#review-loop-and-timeline` (the `triage-reviews` row at line ~956 and the review-code route text), `host_standing_rules.md`, three bullets of the lighter level: (a) line 56, the pre-push "suggestions only" host-written `publish`: no longer needed, a suggestion-only pre-push review is `approved` and raises `publish` itself (the fix-pass-for-a-must-fix half stands); (b) line 57, the `findings` bullet "The host answers `address` only for a must-fix": now true of every level, because a suggestion-only triage no longer reaches `findings`; the sentence about the `publish` checkpoint's body feeding the dialog is replaced by the merge dialog listing them; (c) line 58, the cold-read bullet "with suggestions only, it is not dispatched": the cold read writes `approved` at must-fix 0, so `next` sends it to triage; the sentence shrinks to the must-fix case. The lighter level's other rows stand until it ends. `/orchestrator` gets its checkpoint table's `publish` row edited (the first decision's `findings` edit is beside it): the host's `address` there is for a must-fix only, on suggestions alone the host answers `publish`, with the owner's second answer below quoted as the reason. The same sentence goes into `run-issue` where it describes the host's answers (the paragraph near line 220-224 and the one near line 1611) and into `host_standing_rules.md` where it describes the host's answer at `publish` (the manifest-work bullets at lines 56-58, beside the bullet edits above). `run-issue` also gets the guard text and the cold-read sentence of step 1b, and review-code gets the PR-mode sentence of step 1c.
7. **Roadmap**: Path 3 line gets the check `gh-issue 777 closed`.

## Answers to the nine Issue Review Actions

1. Design picture: `docs/design.md#review-loop-and-timeline` is updated in step 6; the who-may-answer question was the owner's and is decided (section below).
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
| `.agent/scripts/pr_start.py` | New `review_disagrees(entry)`, the one predicate (step 1c) |
| `.agent/scripts/review_progress.sh` | `round` skips a disagreeing entry (step 1c), via the predicate |
| `.agent/scripts/dispatch_phase.sh` | `round_count()` skips a disagreeing entry (step 1c); both Local Review branches: verdict/count disagreement guard -> `checkpoint:phase-failed phase=review-code` (step 1a); Integrated Review branch: suggestion-only -> `checkpoint:merge` (step 4) |
| `.agent/scripts/tests/test_dispatch_phase.sh` | New fixtures and rows (Tests) |
| `.agent/scripts/tests/test_merge_pr_gate.sh` | Rows: approved Local Review with an open suggestion box, Integrated Review with open suggestion and with open `should-fix`: gate result as checked |
| `.agent/scripts/tests/test_triage_reviews_integration.sh` | Row: an approved review's open suggestion box reaches `sources` |
| `.agent/scripts/tests/test_review_code_convergence.sh` | A firm pin of the verdict rule (`approved` at `**Must-fix**: 0`) beside the handoff-word pins at lines 361-376 |
| `.claude/skills/{review-code,triage-reviews,address-findings,run-issue}/SKILL.md` | Steps 1-3, 5, 6 (`test_skill_size.sh` budget checked) |
| `docs/design.md`, `docs/roadmap.md`, `.agent/knowledge/host_standing_rules.md` | Steps 2, 6, 7 (ADR-0013 not edited) |
| `.claude/skills/orchestrator/SKILL.md` | Checkpoint table: the `findings` row sentence and the `publish` row sentence (host `address` at `publish` for a must-fix only), each quoting the owner's answer below as its reason |

## Tests

Suites expected to change: `test_dispatch_phase.sh`, `test_merge_pr_gate.sh`, `test_triage_reviews_integration.sh`, and `test_design_anchors.sh` is run if a heading changes. The implement pass runs `run_script_tests.sh -j 4 --no-full --files <changed>`.

Cases to add in `test_dispatch_phase.sh` (new `integrated_review` box kinds `suggestion`, `suggestion+must`, `should-fix`, `unlabelled`):
- Disagreement guard, pre-push and post-publish alike: `changes-requested` at `**Must-fix**: 0` -> `checkpoint:phase-failed phase=review-code`; `approved` at `**Must-fix**: 2` -> the same; the pre-push `changes-requested` at 0 at `MAX_ROUNDS` -> `checkpoint:phase-failed phase=review-code`, not `checkpoint:rounds`; `changes-requested` at 1 -> `address-findings` (pre-push: `checkpoint:rounds` at the limit) and `approved` at 0 -> `publish` / `triage-reviews` (unchanged); no `**Must-fix**` field -> today's route. A cold read with `changes-requested` at 0 is the same post-publish row.
- Round count, one predicate (`review_disagrees` called by `round_count()` and `review_progress.sh round`; rows in `test_dispatch_phase.sh` and the suite that tests `review_progress.sh round`): a disagreeing round-1 entry alone -> `round=1`, `prev_must_fix=-`, and its retry's task line has no round words; disagreeing round-1 entry, then its agreeing retry (`approved`, 0) -> next review `round=2`; a disagreeing round-2 entry after an agreeing round 1 with must-fix 1 -> `round=2`, `prev_must_fix=1`, and the retry's task line carries no "round 3" or "no cross-model reviewers" words; a disagreeing entry at the limit does not make `round_count()` reach `MAX_ROUNDS`; no verdict or no count -> counted as today. Predicate table: `approved`/0 and `changes-requested`/2 false; `approved`/2 and `changes-requested`/0 true; `approved` with no count, count with no verdict and an unparseable count false.
- After the guard, in both PR states: a `## Checkpoint` with `**After**: phase-failed`, `**Phase**: review-code`, `**Decision**: retry` after such an entry -> `review-code`; `takeover` -> `review-code` with `mode=inline`; `stop` -> `done` (existing rows; the new rows pin the disagreement entry as the one before). The `retry` row runs twice, with `--pr none` (pre-push entry) and with `--pr open` (post-publish entry), and so does `takeover`.
- A `review_progress.sh cold-read` row (in the existing cold-read tests): a complete `## Local Review` with the cold-read `**Depth**` words and verdict `changes-requested` at `**Must-fix**: 0` -> `cold_read=yes`.
- Sourced suggestion: an Integrated Review box `(suggestion, Local Review)` alone -> `checkpoint:merge`; beside a `(must-fix, Local Review)` box -> `checkpoint:findings`; in `test_merge_pr_gate.sh` it passes.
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

Changes `docs/design.md#review-loop-and-timeline` (what a suggestion-only review writes, where a suggestion-only triage goes), in the same PR. The checkpoint table in `/orchestrator` gets a sentence in its `findings` row and one in its `publish` row, per the owner's two decisions below.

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

## The owner's decisions: the host no longer sends suggestions to a fix round on its own

First decision, after triage. Asked on 2026-12-19: "When only suggestions are open after triage, may the host still send them to a fix round on its own?" Options: "No, ask me (Recommended)", "Yes, as today", "Once, then me". The owner answered "No, ask me (Recommended)". The plan is written that way.

A suggestion-only triage raises `checkpoint:merge`; the host answers nothing there (`/orchestrator`: every answer is the owner's); the owner answers `merge` or `address`. Rounds: none unless he says `address`. The merge question every pull request gets now lists the suggestions. Edited because of it: the `dispatch_phase.sh` route (step 4), its test rows, the `run-issue` dialog and deferral step (step 5), and one sentence in `/orchestrator`'s checkpoint table, with the owner's answer above quoted as its reason: the `findings` row is raised only with a blocking box open, so the host's `address` there is for must-fix only. What "Yes, as today" would have cost: the route stays, a suggestion-only triage still raises `findings`, and the host's `address` there has no repeat limit (`/orchestrator` 86-90 limit repeated host `address` at `rounds` only); two of #775's three extra rounds were such host answers (11:13, 11:26), and the list of suggestions would reach no one. "Once, then me" would have needed a counter in the loop. What "No" costs: the host cannot send a suggestion it judges worth a round without the owner (the issue grants some were worth it, such as two untested routes); the ways left are triage raising it to must-fix with a written reason (step 3) and the owner's `address` at `merge`.

Second decision, before publishing. Asked on 2026-12-19: "Before publishing, when only suggestions are open, may the host still send them to a fix round on its own?" Options: "No, publish (Recommended)" and "Yes, before publishing". The owner answered "No, publish (Recommended)". The dialog told him that the suggestions then go on to triage and his merge question, and that the suggestions of a review made stale by later code changes are dropped unless a later review raises them again; he accepted that. The plan is written that way and does not design around the limit. It is a rule for the host's answer, not a route change: `cmd_next` still raises `checkpoint:publish` for an approved pre-push review, and `address` there still routes to `address-findings` for the owner and for a must-fix. Edited because of it: `/orchestrator`'s checkpoint table (`publish` row), `run-issue` and `host_standing_rules.md` where they describe the host's answer at `publish` (step 6). What "Yes, before publishing" would have cost: a fix and a second review (at most three rounds) on suggestions alone, which on issue 775 no pre-publish round was.

## Routes checked against the issue's sentence

Each route, with where it ends. Question: can a round whose findings are all suggestions reach a fix round with nobody asked?

| Route | Ends at |
|---|---|
| Pre-push review, `approved` (count 0, suggestions kept as `(suggestion)` boxes) | `checkpoint:publish` (host may answer `publish`; its dialog lists the suggestions); `publish` -> `publish` (no PR) or `triage-reviews` (PR open). The host answers `publish` when only suggestions are open (the owner's second decision); `address` at `publish` is for a must-fix and for the owner and still routes to `address-findings`. Accepted limit, found by the third plan review: the suggestions of a pre-push review reach triage while that entry still covers the head, and are dropped if code changes after it (a later fix round) unless a later review raises them again |
| Pre-push review, verdict and count disagree | `checkpoint:phase-failed phase=review-code`; the entry is not a round (step 1c); `retry` (host, up to two in a row) -> `review-code`, as the same round number as the review it re-runs, with `prev_must_fix` from the last agreeing entry; `takeover` (owner) -> `review-code` inline; `stop` ends. Never a fix round |
| Pre-push review, disagrees, at `MAX_ROUNDS` | The same `checkpoint:phase-failed`: the guard precedes `checkpoint:rounds` |
| Pre-push `changes-requested` with a must-fix, at `MAX_ROUNDS` | `checkpoint:rounds` (unchanged); `publish` and `address` -> `publish`/`triage-reviews` and `address-findings` |
| Post-publish review, `approved` | `triage-reviews`; disagreeing -> `checkpoint:phase-failed phase=review-code`, same answers; `changes-requested` with a must-fix -> `address-findings` |
| Cold read, `approved` | `triage-reviews` (as any PR-mode review) |
| Cold read, disagreeing, then retry | `checkpoint:phase-failed phase=review-code`; `retry` -> `review-code` dispatched with the cold-read task line; `cold-read` already says `yes` for the disagreeing entry, so 9a starts no second read by itself; the retry's entry routes as above |
| Triage with only suggestions open (placeholder aside) | `checkpoint:merge`, owner only: `merge` -> `merge` (deferring the suggestions), `address` -> `address-findings` |
| Triage with any must-fix, cross-confirmed, should-fix, unlabelled or unknown-label box open | `checkpoint:findings`: `address` (host) -> `address-findings`; `merge` (owner) -> `merge` |
| A suggestion two sources raise | Stays `(suggestion)` with `(also raised by <source>)` (2a), so the triage row for suggestions only: `checkpoint:merge`; a sourced `(suggestion, <source>)` is the same |
| A suggestion raised to must-fix with its reason (step 3) | A `(must-fix)` box: `checkpoint:findings` |

Answers at each checkpoint these routes reach, each with a non-`stop` answer `cmd_next` routes: `publish` (`publish`, `address`; lines 1380-1386), `rounds` (the same two), `phase-failed` (`retry`, `takeover`; 1409-1413), `merge` (`merge`, `address`; 1388-1394), `findings` (the same). A review with no `**Must-fix**` count keeps today's route; the owner's `address` at `merge` is his own answer.

## Open Questions

- None. The owner's decision above settles the one question the plan had.

## Out of Scope

A limit on fix-and-review rounds after publishing whatever they find (item 7 of #477's later work), and a repeat limit for `address` at the `findings` checkpoint (none exists today; the owner's decision above removes the case that needed it). The other loop gaps from the #775 drive: outside reviewers get no list of settled points, the cold read is handed the plan's approach, and the box-ticking helper reaches only the newest entry.

## Estimated Scope

Single PR.
