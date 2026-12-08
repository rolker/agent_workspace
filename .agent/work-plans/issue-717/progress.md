---
issue: 717
---

# Issue #717 — Nightly checks: a GPU with no driver reads as three model timeouts, not as its own problem

## Issue Review
**Status**: complete
**When**: 2026-12-08 09:42 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #717

### Scope Assessment

**Well-scoped?** Yes. One script (`.agent/scripts/background_checks.sh`: `probe_card` and the pre-skip block around line 822), its tests (`test_background_checks.sh`, `test_model_and_card` already has a broken-card case at line ~398 asserting "a broken card command is not busy"), and the docs that describe the pre-skips. One PR. The "decide" bullet is a design question inside the same change.
**Right repo?** Yes. The runner, its settings and the sit-rep reader are workspace infrastructure.
**Serves**: Trust, control and information (a failure whose real cause reached the owner only as a timeout); the line "A safeguard has to earn its cost" also applies, since the run was spent on three 120 s timeouts. `docs/design.md#background-checks`
**Design picture?** Changes `docs/design.md#background-checks`: the pre-skip list ("when no model is set or the model is not installed, or when the card is busy") gains a skip when the card probe shows the driver is not loaded, and the "card probe failure is taken as not busy" rule is revised. This is a small behaviour change to a section already describing the pre-skips; the issue states the owner's wish, so it is recorded as OK, with the design text updated in the same PR.
**Dependencies**: none identified. Nearby open issues touch the same runner (#648 runner suggestions, #704 clone check suggestions); #648 may touch `probe_card`, so check for overlap before editing.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Trust, control and information (README goal) | OK | The issue exists because the real cause (`results.json` `card`) never reached the sit-rep. |
| Keep one current design | OK | Design section `docs/design.md#background-checks` is named above; update it in the same PR (ADR-0017). |
| A change includes its consequences | Watch | The header comment of `background_checks.sh` (lines ~39-47, 82-85, `CARD_NOTE` comment "the card is then taken as not busy"), `.agent/knowledge/background_checks.md`, `.agent/settings.local.example` (`background_card_command`) and the design text all state the current rule and must change with it. |
| Test what breaks | Watch | The existing test asserts a broken card command "ran" and is not busy. That assertion changes for the driver case and stays for the others, so keep both cases covered (driver missing; empty command; no number in output; other nonzero exit) and add the sit-rep wording case in `test_sitrep_background.sh`. |
| Enforce what matters, as simply as possible | Watch | Telling "driver not loaded" from other probe failures means reading the probe's output. A match on `nvidia-smi`'s text is brittle and the probe is a configurable command. Prefer the simplest rule that holds: for a model check, any nonzero probe exit (or no number) means the card can't be used, so skip with the probe's first line as the reason. That avoids parsing and settles the "decide" bullet. |
| Know whether it works | OK | The check's own result and the sit-rep show whether the skip fired; no extra measure needed. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0011 (adapter contract) | No | The runner is shape-independent. |
| ADR-0013 (progress entries) | No | No entry types change. |
| ADR-0017 (design doc is the current picture) | Yes | The pre-skip rule changes; update the Background checks section, no ADR needed. |

### Consequences

- Script header comment, `.agent/knowledge/background_checks.md`, `.agent/settings.local.example`, and `docs/design.md#background-checks` state the "probe failure = not busy" rule.
- `test_background_checks.sh` (the broken-card assertion) and `test_sitrep_background.sh` (reason shown in words).
- A `card check` (`needs: card` only, not `model`) should be decided separately: it is a card-only check with no model to time out, so the skip may apply only to model checks, as the issue says.

### Recommendations

- Decide the "other cause" question by the simplest rule: skip a check that needs the model when the probe fails or prints no number, with the probe's first output line as the reason; keep "not busy" only for an empty `background_card_command` (a misconfiguration the owner can see) if at all. Say in the PR which cases were kept and why.
- Apply the skip to `needs: model` checks only; leave `needs: card` checks as they are unless the owner wants them skipped too.
- Make the sit-rep line carry the reason text already in the skipped check's reason (it already prints the reason, `sitrep_background.sh`), and add a test that the full reason, not just "skipped", shows; check whether the 300-character truncation of the reason cuts the nvidia-smi line.
- Check #648 for overlap with `probe_card` before starting.

### Actions
- [ ] The header comment of `background_checks.sh`, `.agent/knowledge/background_checks.md`, `.agent/settings.local.example` (`background_card_command`) and the design text all state the current rule and must change with it.
- [ ] The existing test asserts a broken card command "ran" and is not busy. That assertion changes for the driver case and stays for the others, so keep both cases covered (driver missing; empty command; no number in output; other nonzero exit) and add the sit-rep wording case in `test_sitrep_background.sh`.
- [ ] Telling "driver not loaded" from other probe failures means reading the probe's output. A match on `nvidia-smi`'s text is brittle and the probe is a configurable command. Prefer the simplest rule that holds: for a model check, any nonzero probe exit (or no number) means the card can't be used, so skip with the probe's first line as the reason. That avoids parsing and settles the "decide" bullet.
- [ ] Decide the "other cause" question by the simplest rule: skip a check that needs the model when the probe fails or prints no number, with the probe's first output line as the reason; keep "not busy" only for an empty `background_card_command` (a misconfiguration the owner can see) if at all. Say in the PR which cases were kept and why.
- [ ] Apply the skip to `needs: model` checks only; leave `needs: card` checks as they are unless the owner wants them skipped too.
- [ ] Make the sit-rep line carry the reason text already in the skipped check's reason (it already prints the reason, `sitrep_background.sh`), and add a test that the full reason, not just "skipped", shows; check whether the 300-character truncation of the reason cuts the nvidia-smi line.
- [ ] Check #648 for overlap with `probe_card` before starting.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 09:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the actions keep the issue's scope; none adds or drops a behaviour the issue asks for)
**After**: issue-actions
**Decision**: proceed

The review's actions go to plan-task as they are. Its one question (also skip card-only checks, those with needs: card and no model, when the probe fails?) is answered by the issue's own words: "Model checks are skipped with that reason". Card-only checks are left as they are, as the review recommends. This is listed for the owner's veto.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 10:05 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-717/plan.md` at `c9b47337`

Model checks are skipped, with the probe's first output line as the reason, when the card probe fails (nonzero exit or no number). An empty card command stays "not busy", and card-only checks are left as they are (host decision). Tests, sit-rep reason, knowledge doc, settings example and design section change with it.
