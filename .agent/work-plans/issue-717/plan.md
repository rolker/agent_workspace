# Plan: Nightly checks: a GPU with no driver reads as three model timeouts, not as its own problem

## Issue

https://github.com/rolker/agent_workspace/issues/717

## Context

`probe_card()` in `.agent/scripts/background_checks.sh` records `CARD_NOTE` when the probe fails (nonzero exit, no number) and the caller (around line 823) takes the card as not busy, so a model check runs anyway. With no driver it times out three times. The note reaches `results.json` (`card`) but the sit-rep shows only the check's reason. The review (issue comment) recommends the simplest rule, with no parsing of nvidia-smi text.

## Approach

1. **Rule** — in the pre-skip block, after `probe_card`, when the check `needs` model and the probe ran and failed (nonzero exit, or no number), set `R_STATUS=skipped` and `R_REASON` to the probe's note without repeating itself, e.g. `card not usable (exit 9): <first output line>`. `R_CARD` still records the note. `probe_card` gets a distinct flag (`CARD_FAILED=1`) so a `background_card_command=none` stays "no probe, not busy" and is not skipped. The `none` branch replaces `probe_card`'s "is empty" branch, which is unreachable (`settings_get` returns 1 for an empty value, so the key reads as unset and falls back to nvidia-smi).
2. **Unset key** — an unset `background_card_command` falls back to `DEFAULT_CARD_COMMAND` (nvidia-smi), so its failure skips model checks like any other probe failure, exit 127 (no nvidia-smi on a machine with no NVIDIA tooling) included. Behaviour change, named in the PR and the docs: such a machine ran its model checks before and now skips them until it sets `background_card_command=none`, the way to run model checks with no card probe: no probe, card taken as not busy, model checks run. Only the value `none` means that (host decision, for the owner's veto).
3. **Card-only checks** (`needs: card`, no model) keep running when the probe fails, as the issue says "model checks are skipped" (host decision, for the owner's veto).
4. **Sit-rep** — no change to `sitrep_background.sh` or the sit-rep skill: the reason already goes through `background_check=` (cut at 300) and renders as "Nightly check <name>: skipped: <reason>"; the new reason is well under 300. Only a test is added.
5. **Tests** — `.agent/scripts/tests/test_background_checks.sh` `test_model_and_card`: keep the broken-card case for `cardcheck` (ran, note recorded); add a model check with a failing probe (skipped, reason carries `exit 9`, `.card` recorded), a probe command that does not exist (exit 127, model check skipped, reason carries the exit), a probe printing no number (skipped), and `background_card_command=none` (no probe, model check runs, not busy; this tests the new `none` branch). `.agent/scripts/tests/test_sitrep_background.sh`: a skipped result with the long driver reason shows in full in the sit-rep line.
6. **Consequences** — update the "taken as not busy" rule in: header comment and the `probe_card` comment of `background_checks.sh`, `.agent/knowledge/background_checks.md` (pre-skip list line ~99 and results.json note ~631; document `none` and the behaviour change), `.agent/settings.local.example` (`background_card_command`: document that `none` runs model checks with no card probe, and that an empty value is read as unset (nvidia-smi)), `docs/design.md#background-checks` (line ~1217 pre-skip list).

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/background_checks.sh` | probe failure flag; model checks skipped with the probe's first line; comments |
| `.agent/scripts/tests/test_background_checks.sh` | failing-probe, exit-127, no-number, `none` cases for model checks |
| `.agent/scripts/tests/test_sitrep_background.sh` | full driver reason shown |
| `.agent/knowledge/background_checks.md`, `.agent/settings.local.example`, `docs/design.md` | the new pre-skip rule; the `none` value; the behaviour change |

## Prior Art

The existing pre-skips (model not installed, server not answering, card busy) use the same `R_STATUS=skipped`/`R_REASON` path; the new skip joins them. Parsing nvidia-smi text was rejected as brittle for a configurable command.

## Serves

Trust, control and information (README workspace goals); `docs/design.md#background-checks`.

## Design Picture

Changes `docs/design.md#background-checks`: the pre-skip list gains the failed card probe for model checks, and the "probe failure is not busy" rule narrows to `background_card_command=none`. Updated in the same PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Trust, control and information | The real cause reaches the sit-rep as the skip reason |
| A safeguard has to earn its cost | No run spent on three 120 s timeouts |
| A change includes its consequences | Step 5 lists every place stating the old rule |
| Test what breaks | Failing, exit-127, no-number, `none` and card-only cases covered |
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

- Settled by the host, listed for the owner's veto: an unset key runs nvidia-smi and its failure skips model checks (behaviour change for machines with no NVIDIA tooling); only `background_card_command=none` means no probe, not busy.
- Card-only checks keep running when the probe fails.

## Estimated Scope

Single PR.
