# Plan: Nightly checks: a GPU with no driver reads as three model timeouts, not as its own problem

## Issue

https://github.com/rolker/agent_workspace/issues/717

## Context

`probe_card()` in `.agent/scripts/background_checks.sh` records `CARD_NOTE` when the probe fails (empty command, nonzero exit, no number) and the caller (around line 823) takes the card as not busy, so a model check runs anyway. With no driver it times out three times. The note reaches `results.json` (`card`) but the sit-rep shows only the check's reason. The review (issue comment) recommends the simplest rule, with no parsing of nvidia-smi text.

## Approach

1. **Rule** — in the pre-skip block, after `probe_card`, when the check `needs` model and the probe left `CARD_NOTE` because the command ran and failed (nonzero exit, or no number), set `R_STATUS=skipped`, `R_REASON="card not usable: $CARD_NOTE"` (note keeps the probe's first line, e.g. `card probe failed (exit 9): NVIDIA-SMI has failed ...`). `R_CARD` still records the note. Add a distinct return/variable (`CARD_FAILED=1`) from `probe_card` so an empty `background_card_command` stays "not busy" (a visible misconfiguration; the owner may use the probe off on purpose) and is not skipped. This settles the issue's "other causes" question: any failed probe skips model checks; only an unset command means not busy.
2. **Card-only checks** (`needs: card`, no model) keep running as today when the probe fails, as the issue says "model checks are skipped" (host decision, for the owner's veto).
3. **Sit-rep** — `sitrep_background.sh` already prints a skipped check's reason (cut at 300 chars). Verify the reason text is not cut for a realistic nvidia-smi line (note is one line; check length with a long first line) and that the sit-rep shows it in words; if the existing output only says the status with a reason column, add a wording line "Nightly checks: <reason>; model checks skipped" only if the existing format does not already show it. Decide while reading the file; keep to the existing output shape.
4. **Tests** — `.agent/scripts/tests/test_background_checks.sh` `test_model_and_card`: keep the broken-card case for `cardcheck` (ran, note recorded); add a model check with a failing probe (skipped, reason contains `card probe failed (exit 9)`, `.card` recorded), a probe printing no number (model check skipped), and an empty command (model check still runs, not busy). `.agent/scripts/tests/test_sitrep_background.sh`: a skipped result with the long driver reason shows in full in the sit-rep line.
5. **Consequences** — update the "taken as not busy" rule in: header comment and the `probe_card` comment of `background_checks.sh`, `.agent/knowledge/background_checks.md` (pre-skip list line ~99 and results.json note ~631), `.agent/settings.local.example` (`background_card_command`), `docs/design.md#background-checks` (line ~1217 pre-skip list).
6. **Overlap** — #648 (runner suggestions, open) was checked by title only; re-read its body for `probe_card` before editing and rebase if touched.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/background_checks.sh` | probe failure flag; model checks skipped with the probe's first line; comments |
| `.agent/scripts/tests/test_background_checks.sh` | failing-probe, no-number, empty-command cases for model checks |
| `.agent/scripts/tests/test_sitrep_background.sh` | full driver reason shown |
| `.agent/scripts/sitrep_background.sh` | only if the reason is cut or not shown in words |
| `.agent/knowledge/background_checks.md`, `.agent/settings.local.example`, `docs/design.md` | the new pre-skip rule |

## Prior Art

The existing pre-skips (model not installed, server not answering, card busy) use the same `R_STATUS=skipped`/`R_REASON` path; the new skip joins them. Parsing nvidia-smi text was rejected as brittle for a configurable command.

## Serves

Trust, control and information (README workspace goals); `docs/design.md#background-checks`.

## Design Picture

Changes `docs/design.md#background-checks`: the pre-skip list gains the failed card probe for model checks, and the "probe failure is not busy" rule narrows to an unset command. Updated in the same PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Trust, control and information | The real cause reaches the sit-rep as the skip reason |
| A safeguard has to earn its cost | No run spent on three 120 s timeouts |
| A change includes its consequences | Step 5 lists every place stating the old rule |
| Test what breaks | Failing, no-number, empty-command and card-only cases covered |
| Enforce as simply as possible | No parsing of driver text; exit/number only |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 | Yes | Design section updated in the same PR |
| ADR-0011, ADR-0013 | No | |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Pre-skip rule | header comment, knowledge doc, settings example, design | Yes |
| Broken-card test assertion | test for model vs card checks | Yes |

## Open Questions

- Should an empty `background_card_command` also skip model checks? Plan keeps it as not busy (no probe configured).
- Card-only checks keep running when the probe fails; owner may veto.

## Estimated Scope

Single PR.
