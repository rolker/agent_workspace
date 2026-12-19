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

1. **Verdict rule, in `review-code`** (Verdict section and Next step, SKILL.md lines ~807-836, and its cold-read mode). `**Verdict**: approved` when `**Must-fix**: 0`, with the suggestions kept as unchecked `(suggestion)` boxes; `changes-requested` only with a must-fix. `review_progress.sh verdict` already says the same (`ship=recommended`); the skill names it as the source. This covers rounds 1 (pre-push), 2 (review after a fix on the PR) and 3 (cold read) with the same sentence. Residual risk, stated: a reviewer that ignores the rule writes `changes-requested` and the route is today's; `merge_pr.sh` would refuse it too, so it fails loud rather than silent.
2. **Label vocabulary, in one place** (ADR-0013's section on finding labels, which `review-code` and `triage-reviews` then cite, not restate). Blocking side: `must-fix`, `cross-confirmed`, `should-fix`, and any box with no label or an unknown one. Non-blocking: exactly `suggestion`. `should-fix` appears in #775's triage entries only; it is named as blocking so a mislabel fails safe, and `triage-reviews` writes `must-fix` or `suggestion` from now on. The gate's regex is left alone (a separate change would make `should-fix` block a merge; out of scope, noted).
3. **Raising a suggestion** (Quality Standard). `review-code` step 5 gets: a concern about error handling, a silent failure, stale data or missing validation is must-fix unless the failure cannot occur, and the reason it cannot is written in the box. Who may raise a suggestion to must-fix: `triage-reviews` (the integrator, with the code in front of it) and the owner at the merge question (`address`); a reviewer simply labels it must-fix in the first place. The reason is written on the box itself (`- [ ] (must-fix) <text> (raised from suggestion: <reason>)`) and in the entry's decision note. `address-findings` may defer a box only with a reason, as today, and may not relabel it.
4. **Triage route, in `dispatch_phase.sh`** *(answer-dependent: see the section below)*. In the `Integrated Review` branch, when every open non-placeholder box has hint `suggestion`, emit `checkpoint:merge` with the reason "only suggestions open"; any other open box still emits `checkpoint:findings`. Hint is read as `gate` reads it (`source_hint`, prefix match), with a helper shared by test and route.
5. **Suggestions at the merge question** *(answer-dependent)*. `run-issue`: the `merge` dialog lists the open suggestion boxes with `file:line`, and offers `merge` (defers them: existing "Deferred suggestion-only boxes" step is extended from `findings` + `merge` to this `merge`) and `address`. They are closed as deferred on `merge`; no follow-up issue is opened (opening one stays the owner's, apart from the manifest rule's standing exception, which is untouched). The pre-push case: `publish` is the host's as today, and its dialog lists the review's open suggestions so the owner sees them at the merge question later, since `sources` carries unchecked boxes of an `approved` review to triage.
6. **Texts that say the rule**: `run-issue` (routing summary near lines 213-215, 9a closing paragraph, merge dialog), `review-code`, `triage-reviews` (label vocabulary, the raise step, route), `address-findings` (pre-push note), `docs/design.md#review-loop-and-timeline` (the `triage-reviews` row at line ~956 and the review-code route text), `host_standing_rules.md` (one sentence: a suggestion-only pre-push review now raises `publish` itself, so the lighter level's host-written `publish` checkpoint for it is no longer needed; the lighter level's other rows stand until it ends). `/orchestrator` is edited only per the answer below.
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
| `.agent/scripts/dispatch_phase.sh` | Integrated Review branch: suggestion-only -> `checkpoint:merge` (step 4) |
| `.agent/scripts/tests/test_dispatch_phase.sh` | New fixtures and rows (Tests) |
| `.agent/scripts/tests/test_merge_pr_gate.sh` | Rows: approved Local Review with an open suggestion box, Integrated Review with open suggestion and with open `should-fix`: gate result as checked |
| `.agent/scripts/tests/test_triage_reviews_integration.sh` | Row: an approved review's open suggestion box reaches `sources` |
| `.agent/scripts/tests/test_review_code_convergence.sh` | Row asserting the verdict text only if that suite already reads the skill text; otherwise `test_skill_paths.sh`-style grep is not added |
| `.claude/skills/{review-code,triage-reviews,address-findings,run-issue}/SKILL.md` | Steps 1-3, 5, 6 (`test_skill_size.sh` budget checked) |
| `docs/design.md`, `docs/decisions/0013-*.md` (vocabulary), `docs/roadmap.md`, `.agent/knowledge/host_standing_rules.md` | Steps 2, 6, 7 |
| `.claude/skills/orchestrator/SKILL.md` | Only per the answer below |

## Tests

Suites expected to change: `test_dispatch_phase.sh`, `test_merge_pr_gate.sh`, `test_triage_reviews_integration.sh`, and `test_design_anchors.sh` is run if a heading changes. The implement pass runs `run_script_tests.sh -j 4 --no-full --files <changed>`.

Cases to add in `test_dispatch_phase.sh` (new `integrated_review` box kinds `suggestion`, `suggestion+must`, `should-fix`, `unlabelled`):
- Pre-push `approved` with an open `(suggestion)` box -> `checkpoint:publish`; `changes-requested` with the same box -> `address-findings` (unchanged).
- Post-publish `Local Review` `approved` with an open suggestion box -> `triage-reviews`; with the cold-read `**Depth**` words, same.
- Integrated Review: suggestion only -> `checkpoint:merge`; suggestion beside a must-fix -> `checkpoint:findings`; `should-fix` only and unlabelled only -> `checkpoint:findings`; suggestion beside the LGTM placeholder -> `checkpoint:merge`.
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

This plan is written on the first answer. The only steps that differ are 4, 5 and the `/orchestrator` edit; steps 1-3, 6 (except the orchestrator line) and 7 are the same.

- **No (the plan's reading, from the roadmap line "A review round that raises only suggestions goes to the merge question, not to another round").** A suggestion-only triage raises `checkpoint:merge`; the host answers nothing there; the owner answers `merge` or `address`. Rounds: none unless the owner says `address`. Questions reaching the owner: none beyond the merge question every pull request gets, which now lists the suggestions; an `address` costs one more merge question after the extra round. Edited: `dispatch_phase.sh` route, its test rows, the `run-issue` dialog and deferral step, and one sentence in the `/orchestrator` checkpoint table (the `findings` row is raised only with a blocking box open, so the host's `address` there is for must-fix only). The table's `merge` row already reads "every answer" for the owner.
- **Yes (the host may still answer `address` on suggestions alone, as today).** Step 4 is not made: a suggestion-only triage still raises `findings`, and the host may answer `address`. Rounds: as many as the host chooses, each a fix, review and triage (on #775 three extra rounds of the 27 dispatches); the host's repeat rule (after two host `address` answers in a row, the next is the owner's) is the only limit. Questions reaching the owner: none for those rounds. Edited: no route change, no `/orchestrator` edit; step 5 shrinks to listing the suggestions in the `findings` dialog. Steps 1-3 still remove the pre-push and post-publish rounds, which are the larger share.

## Open Questions

- The owner's question above, put to him alone at the plan checkpoint before any file is edited.
- Whether to harden the writer rule with a loud `next` guard when verdict is `changes-requested` with `**Must-fix**: 0` (left out; the gate already fails loud).

## Out of Scope

A limit on fix-and-review rounds after publishing whatever they find (item 7 of #477's later work), and a repeat limit for `address` at the `findings` checkpoint. The other loop gaps from the #775 drive: outside reviewers get no list of settled points, the cold read is handed the plan's approach, and the box-ticking helper reaches only the newest entry.

## Estimated Scope

Single PR.
