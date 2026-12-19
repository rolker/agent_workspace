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
