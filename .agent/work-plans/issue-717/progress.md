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

## Plan Review
**Status**: complete
**When**: 2026-12-08 09:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #717 — Nightly checks: a GPU with no driver reads as three model timeouts, not as its own problem
**Plan**: `.agent/work-plans/issue-717/plan.md` at `c9b47337`
**Branch**: `feature/issue-717`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One runner, two test files, three docs; one PR. |
| Issue alignment | Needs work | Covers the skip, the "decide" bullet, tests and the sit-rep reason. Serves: "Trust, control and information (README workspace goals); `docs/design.md#background-checks`" — goal and anchor exist. But the opt-out for "no probe" is misdescribed (finding 1). |
| File targeting | Good | Right files. `sitrep_background.sh` will not need a change (finding 2). |
| Consequences | Needs work | Every place stating "not busy" is listed (script lines 453-454, knowledge doc 631 and skip-reason list ~95, design ~1217, settings example 49-54); the settings example must also gain how to run model checks with no card probe (finding 1). |
| Principle alignment | Good | Simplest rule (exit/number, no text parsing); tests for failing, no-number and empty cases; design section named. |
| ADR compliance | Good | ADR-0017: design section updated in the same PR. No other ADR triggered. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment / Consequences]** — Step 1 says "only an unset command means not busy", but an unset `background_card_command` is not empty: line 269 falls back to `DEFAULT_CARD_COMMAND` (nvidia-smi). Only a key set to an empty value reaches the "is empty" note. So under the new rule a machine with no NVIDIA card (nvidia-smi not found, exit 127) and the key unset will have every model check skipped, where today they run. Correct the wording to "set to an empty value", state this behaviour change in the PR and the docs, and add to `.agent/settings.local.example` (and the knowledge doc) that `background_card_command=` with an empty value runs model checks with no card probe. Add a test for a probe command that does not exist (model check skipped, reason carries the exit).
2. **[File targeting]** — Step 3's conditional is already answerable: `sitrep_background.sh` passes the reason in `background_check=` (cut at 300), and `.claude/skills/sitrep/SKILL.md` (~line 1193) renders it as "Nightly check <name>: skipped: <reason>". The nvidia-smi first line plus "card not usable: card probe failed (exit 9): " is well under 300. No change to `sitrep_background.sh` or the skill is needed; keep only the test that the full reason shows.
3. **[Issue alignment]** — Overlap with #648 (runner suggestions deferred from PR 647) checked here: its body mentions the card probe only in an item about testing `$STOP` before the probes (`background_checks.sh:616`); no change to `probe_card`'s failure handling. Step 6 can be dropped.
4. **[Scope]** — Minor: the reason "card not usable: card probe failed (exit 9): ..." repeats itself; "card not usable (exit 9): <first line>" or the note as is would read better in the sit-rep. Implementer's choice.

### Summary

The approach is the review's simplest rule and the tests and docs are well chosen. One must-fix before implementing: the plan confuses an unset card command (which runs nvidia-smi) with an empty one, which hides a behaviour change for machines without an NVIDIA card and leaves the opt-out undocumented.

### Recommended Actions

- [ ] Correct step 1: "not busy" only when `background_card_command` is set to an empty value; an unset key runs the default nvidia-smi and a failure there now skips model checks.
- [ ] Document in `.agent/settings.local.example` and `.agent/knowledge/background_checks.md` that an empty `background_card_command` is how a machine with no card probe runs model checks; name the behaviour change in the PR.
- [ ] Add a test: probe command not found (exit 127) skips a model check with the exit in the reason.
- [ ] Drop the `sitrep_background.sh` change from step 3 and the #648 step 6; keep the full-reason sit-rep test.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 09:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the plan review found a must-fix; revise is a host token at plan)
**After**: plan
**Decision**: revise

Revise the plan per the Plan Review's must-fix (finding 1) and its directions. The host settles the open question of the plan as follows (listed for the owner's veto): with background_card_command unset, the probe falls back to nvidia-smi, and a failure of that probe (exit 127 included, on a machine with no NVIDIA tooling) skips model checks like any other probe failure. Only a key set to an empty value means "no probe, not busy". The plan and the pull request name this behaviour change, and settings.local.example and background_checks.md document the empty value as the way to run model checks with no card probe. Advisory findings 2 to 4 are taken as the review gives them: no sitrep_background.sh change, only the sit-rep test; drop step 6 (#648 does not overlap); the implementer picks reason wording without repeating itself.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 10:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-717/plan.md` at `88ef2090`

Revised per the Plan Review: an unset background_card_command falls back to nvidia-smi, so its failure (exit 127 included) skips model checks, and only a key set to an empty value means no probe, not busy. The behaviour change is named, the empty value is documented in settings.local.example and background_checks.md, and an exit-127 test is added. No sitrep_background.sh change (only the sit-rep test), step 6 (#648) dropped, and the reason wording does not repeat itself.

## Plan Review
**Status**: complete
**When**: 2026-12-08 09:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #717 — Nightly checks: a GPU with no driver reads as three model timeouts, not as its own problem
**Plan**: `.agent/work-plans/issue-717/plan.md` at `88ef2090`
**Branch**: `feature/issue-717`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One runner, two test files, three docs; one PR. |
| Issue alignment | Concern | Skip rule, model-only scope, sit-rep test and the host's settled questions are all there. Serves: "Trust, control and information (README workspace goals); `docs/design.md#background-checks`" — goal and anchor exist. But the opt-out the plan (and the host's checkpoint) rely on does not exist in the code (finding 1). |
| File targeting | Needs work | Right files for the plan as written; the fix for finding 1 adds `.agent/scripts/_settings.sh` or a sentinel value in `background_checks.sh` line 269. |
| Consequences | Good | Header comment (lines 85-88, 453-454), knowledge doc (~99, ~631), settings example (49-54, 64), design (~1217) all listed. |
| Principle alignment | Needs work | Simplest rule, no text parsing. "Test what breaks": the planned empty-value test would fail against the current settings reader (finding 1). |
| ADR compliance | Good | ADR-0017: design section updated in the same PR. No other ADR triggered. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment / Principle alignment]** — Must-fix. The empty-value opt-out is unreachable. `settings_get` (`.agent/scripts/_settings.sh:78-93`, documented "Return 1 ... when the file or the key is absent or the value is empty") returns 1 for `background_card_command=`, so line 269 of `background_checks.sh` falls back to `DEFAULT_CARD_COMMAND` exactly as for an unset key. `probe_card`'s "is empty" branch (line 463) is never reached through settings. Under the plan, a machine with no NVIDIA tooling would have no way to run model checks at all, and step 5's "key set to an empty value (model check runs, not busy)" test fails. The previous review's finding 1 and the host's checkpoint both assumed empty differs from unset; it does not. Pick a reachable opt-out and say which: the simplest consistent one is a reserved word, `background_card_command=none` (same as `background_checks=none`, line 89/281), meaning no probe, not busy; the alternative, a settings helper that tells empty from absent, changes a shared reader and is more than this needs. Update steps 1, 2 and 5, the docs wording, and the Open Questions line (the host settled "empty value"; the replacement word goes back to the host for the owner's veto).
2. **[Consequences]** — With the opt-out fixed, the "background_card_command is empty" note in `probe_card` (line 464) is dead code unless the reserved word routes through it; either reuse it for the new word (note text changed to say the probe is switched off) or remove it, and cover it in the test.
3. **[Issue alignment]** — Checked: `run_bounded` runs the probe under `timeout`, which exits 127 for a missing command, so the exit-127 test case is sound and the reason will read `card not usable (exit 127): ...` with the first stderr line.

### Summary

The revision addressed every earlier action, but the opt-out it was told to use (an empty `background_card_command`) is read by `settings_get` as unset, so it cannot work and its planned test would fail. Choose a reachable opt-out (suggested: `none`), then the plan is ready.

### Recommended Actions

- [ ] Replace "set to an empty value" with a reachable opt-out (suggested `background_card_command=none`) in steps 1, 2, 5, Design Picture, Open Questions, and the settings example and knowledge doc wording.
- [ ] Decide the fate of `probe_card`'s "is empty" branch (reuse for the opt-out word, or remove) and test it.
- [ ] Return the opt-out word to the host for the owner's veto, since it replaces the host's "empty value" decision.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 09:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the second plan review found a must-fix; second host revise in a row, so the next plan answer is the owner's)
**After**: plan
**Decision**: revise

The host checked finding 1 against the code: settings_get (.agent/scripts/_settings.sh) returns 1 on an empty value, so background_checks.sh falls back to nvidia-smi exactly as for an unset key. It holds.

The host's decision, listed for the owner's veto, replaces the "empty value" decision of the previous checkpoint: the opt-out is background_card_command=none (the same word background_checks=none uses). With none, no card probe runs, the card is taken as not busy, and model checks run. probe_card's currently unreachable "is empty" branch becomes the none branch (no dead branch left), with a test. Update plan steps 1, 2 and 5, the Design Picture section, Open Questions, settings.local.example and background_checks.md to match. Everything else from the previous checkpoint stands (an unset key's nvidia-smi probe failing, exit 127 included, skips model checks; card-only checks unchanged).

## Plan Authored
**Status**: complete
**When**: 2026-12-08 09:45 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-717/plan.md` at `b4f65730`

Revised per the Plan Review and Checkpoint: an empty background_card_command reads as unset (settings_get returns 1), so the opt-out is unreachable. The opt-out is now `background_card_command=none` (no probe, card not busy, model checks run). probe_card's unreachable "is empty" branch becomes the `none` branch, with a test. Steps 1, 2, 5, 6, the Design Picture, Open Questions, Files and Consequences text updated; settings.local.example also notes an empty value is read as unset. No text still describes the empty-value opt-out.

## Plan Review
**Status**: complete
**When**: 2026-12-08 09:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #717 — Nightly checks: a GPU with no driver reads as three model timeouts, not as its own problem
**Plan**: `.agent/work-plans/issue-717/plan.md` at `b4f65730`
**Branch**: `feature/issue-717`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One runner, two test files, three docs; one PR. |
| Issue alignment | Good | Model checks skipped on a failed probe with the note as reason; card-only checks unchanged; `none` opt-out; behaviour change named. Serves: "Trust, control and information (README workspace goals); `docs/design.md#background-checks`" — goal and anchor exist. Every action of the two earlier reviews and both checkpoints is reflected. |
| File targeting | Good | Right files; no `sitrep_background.sh` change needed (it passes the reason at `txt(300)`, line 317; `record` keeps up to REASON_MAX 2000). |
| Consequences | Good | Header comment (85-88), `probe_card` comment (452-454), knowledge doc (99, 631), settings example (49-54, 64), design (1217) all listed. |
| Principle alignment | Good | Exit/number rule, no text parsing; failing, exit-127, no-number and `none` cases tested; the existing card-only failing-probe tests (lines 398-401, 1237-1240) stay valid. |
| ADR compliance | Good | ADR-0017: design section updated in the same PR. No other ADR triggered. |
| ROS conventions | N/A | Workspace plan. |

### Checked against the code

- `settings_get` (`_settings.sh:76-93`) returns 1 on an empty value, so `read_settings` (`background_checks.sh:269`) falls back to `DEFAULT_CARD_COMMAND`: the plan's claims that an unset or empty key runs nvidia-smi and that `probe_card`'s "is empty" branch (463-465) is unreachable both hold.
- `background_card_command=none` is returned as the string `none`; with no special case `read -r -a` would run a command named `none` (exit 127, now a skip), so the planned `none` branch must test `CARD_COMMAND` before the argv split. The plan's wording (replacing the empty branch, which sits before the split) gives that.
- The pre-skip block (822-838) runs `probe_card` for `model` or `card` needs and keeps `R_CARD="$CARD_NOTE"` on failure; adding the skip there for `needs model` only, after the `rc -eq 3` and `STOP` checks, fits the existing order. The model probe (`model_installed`) runs first, so "model server not answering" still wins over a card failure; acceptable.

### Findings

1. **[Principle alignment]** — Advisory. The plan does not say what the `none` branch records: `CARD_NOTE` (so `.card` in results.json) and its text. Earlier review finding 2 suggested a note saying the probe is switched off (e.g. `card probe off (background_card_command=none)`), not "failed". Pick one and assert it in the `none` test, and make sure `CARD_FAILED` stays 0 for it.
2. **[Consequences]** — Advisory. `docs/design.md` line ~1200 also describes `background_card_command` ("the card probe (busy above 20%)"); a few words there on `none` keep the design's settings list current. Same for the header comment (85-88), already listed.
3. **[Consequences]** — Advisory. The knowledge doc's skip-reason list (line 99) should gain the new reason string in its order (after `model server not answering`, before or beside `card busy`); the plan names the line, so this is just the wording to add.

### Summary

The opt-out is now reachable (`none`, checked before the argv split), every claim the plan makes about the code holds, and all earlier must-fixes are addressed. Ready for implementation; the three findings are advisory.

### Recommended Actions

- [ ] Choose the `none` branch's note text and assert it, with `CARD_FAILED` unset, in the `none` test.
- [ ] Mention `none` where `docs/design.md` (~1200) and the script header list `background_card_command`.
- [ ] Add the new skip reason to the knowledge doc's skip-reason list (line 99).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 09:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

Owner answered "Proceed" to the plan as summarised (P1 to P5: skip model checks on a failed card probe with the reason shown; card-only checks unchanged; an unset key's nvidia-smi probe failing skips model checks; background_card_command=none as the opt-out; tests and docs). The third Plan Review's three advisory notes go to the implementer as directions.

## Implementation
**Status**: complete
**When**: 2026-12-08 10:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-717 at `829150fb`

- `background_checks.sh`: `probe_card` sets `CARD_FAILED=1` when the probe ran and failed (nonzero exit, exit 127 included, or no number); the pre-skip then skips a check that needs the model with `card not usable (exit <n>): <first line>` or `card not usable: no number in its output`; `.card` still records the note; card-only checks still run. `background_card_command=none` replaces the unreachable empty-value branch: no probe, note `card probe off (background_card_command=none)`, `CARD_FAILED` empty, model checks run. Header and `probe_card` comments updated.
- Tests: `test_model_and_card` adds failing-probe, missing command (127), no-number and `none` cases (the `none` case asserts the note and that the model check runs, which it would not with `CARD_FAILED` set); `test_sitrep_background.sh` shows a long driver reason whole on the check line.
- Docs: knowledge doc skip-reason list (with the behaviour change and `none`) and results.json `card` note; `settings.local.example` (failure skips model checks, `none`, empty reads as unset); `docs/design.md#background-checks` settings list (`none`) and pre-skip list.
- Suites: test_background_checks.sh "Results: 316 passed, 0 failed"; test_sitrep_background.sh "Results: 122 passed, 0 failed"; test_background_checks_timer.sh "Results: 222 passed, 0 failed, 0 skipped"; test_done_not_closed.sh "Results: 52 passed, 0 failed"; test_script_tests_hook_scope.sh "489 passed, 0 failed"; test_skill_paths.sh "298 passed, 0 failed".

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 10:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-717 at `0af0c231`
**Base**: main
**Depth**: Standard (reason: runner script plus docs/design.md and knowledge doc; ~85 code lines)
**Must-fix**: 1 | **Suggestions**: 3
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

### Findings
- [x] (must-fix) A card probe shortened by the run deadline (`bounded` caps it below CARD_PROBE_TIMEOUT) and cut by `timeout` (exit 124) now skips a model check as `card not usable (exit 124): ` instead of `run time limit reached`; report the deadline when rc is 124 and the limit was below CARD_PROBE_TIMEOUT (or check the budget before the card-failure skip), with a test — `.agent/scripts/background_checks.sh:474,852`
- [x] (suggestion) A probe that fails with no stdout or stderr (most likely a hung nvidia-smi on a broken driver, exit 124) gives a reason ending in a bare `: `; say `no answer within <n>s` for 124 or `no output` otherwise, and test a timing-out probe — `.agent/scripts/background_checks.sh:486-488`
- [x] (suggestion) For exit 127 (no nvidia-smi), name the way back in the reason, e.g. `; set background_card_command=none to run without a probe`, since machines without NVIDIA tooling now skip model checks every night — `.agent/scripts/background_checks.sh:852`
- [x] (suggestion) Test the default path: unset `background_card_command` with a PATH lacking nvidia-smi skips the model check (the documented behaviour change) — `.agent/scripts/tests/test_background_checks.sh:412`

## Implementation
**Status**: complete
**When**: 2026-12-08 10:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-717 at `318b4d98`
**Addressed**: Local Review (Pre-Push) at `0af0c231` (2026-12-08 10:08 -05:00)
**Commits**: 318b4d98

### Actions
- [x] (must-fix) A card probe cut by the run's deadline (exit 124 with its limit below CARD_PROBE_TIMEOUT) now returns 3 from probe_card, so the check is skipped as `run time limit reached`; test `test_card_probe_cut` (run limit 20 s, a probe that sleeps 60), confirmed to fail against the code before the fix — `.agent/scripts/background_checks.sh` probe_card
- [x] (suggestion) A failing probe with no stdout or stderr gives `no answer within <n>s` (exit 124, its own limit) or `no output`, never a bare `: `; tested with a 30 s hanging probe and a silent exit 3 — `.agent/scripts/background_checks.sh` probe_card
- [x] (suggestion) Exit 127 appends `; set background_card_command=none to run without a probe` to the note and so to the skip reason; knowledge note and settings example updated — `.agent/scripts/background_checks.sh` probe_card
- [x] (suggestion) Test of the default path: `background_card_command` unset with a PATH (a link farm of the real PATH without nvidia-smi) skips the model check with exit 127 and the hint, and the card-only check runs — `.agent/scripts/tests/test_background_checks.sh` test_model_and_card

### Suites run
- test_background_checks.sh: `=== Results: 324 passed, 0 failed ===`
- test_done_not_closed.sh: `=== Results: 52 passed, 0 failed ===`
- test_background_checks_timer.sh: `=== Results: 222 passed, 0 failed, 0 skipped ===`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 489 passed, 0 failed`
- test_sitrep_background.sh: `Results: 122 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 298 passed, 0 failed`

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 10:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-717 at `a93fad75`
**Base**: main
**Depth**: Standard (reason: runner script plus docs/design.md and knowledge doc; whole-diff classification at round 2)
**Must-fix**: 1 | **Suggestions**: 4
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 1), not rising; fix and ship rather than another full round

### Findings
- [x] (must-fix) probe_card reads a timeout as `rc -eq 124` only: a probe that ignores TERM is killed after the grace and `timeout` exits 137, so a deadline cut gives `card not usable (exit 137): no output` and an own-limit cut `no output`; and a probe that exits 124 itself under a deadline-shortened limit is taken as a deadline cut (return 3), skipping card-only checks too. Use the script's own rule (lines 330, 907, 1253): `{ rc 124 || rc 137 } && RB_MS >= lim*1000`, for both the deadline cut and `no answer within`; test with a TERM-ignoring hang (`trap "" TERM; sleep 60`) — `.agent/scripts/background_checks.sh:488,496` (Claude adversarial, Codex, Gemini)
- [x] (suggestion) test_card_probe_cut waits out the hard-coded 30 s CARD_PROBE_TIMEOUT (about 50 s in all); a test override such as BG_CARD_PROBE_TIMEOUT (like BG_KILL_GRACE, BG_START_FLOOR) makes it a few seconds — `.agent/scripts/background_checks.sh:201`, `.agent/scripts/tests/test_background_checks.sh:1672-1675` (Claude adversarial, Gemini)
- [x] (suggestion) The upper bound `took -le 20` with `background_run_limit=20` leaves no margin for start-up and the results write; the other deadline tests allow limit + 3 — `.agent/scripts/tests/test_background_checks.sh:1670` (Claude adversarial, Gemini)
- [x] (suggestion) The link farm breaks on a relative PATH entry (`.`, `.venv/bin`): the link is dangling, and a later same-named binary makes `ln -s` fail under `set -e`; resolve each dir to an absolute path and test `-e || -L` — `.agent/scripts/tests/test_background_checks.sh:431-438` (Gemini)
- [x] (suggestion) A failing probe whose first stdout line is blank (with empty stderr) reports `no output` though it printed later lines; take the first non-blank line — `.agent/scripts/background_checks.sh:492-493` (Claude adversarial, Gemini)

## Implementation
**Status**: complete
**When**: 2026-12-08 10:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-717 at `e60c3d79`
**Addressed**: Local Review (Pre-Push) at `a93fad75` (2026-12-08 10:20 -05:00)
**Commits**: bf5e4b54, f4fb96cd, acc72519, 5594c1fe, e60c3d79

### Actions
- [x] (must-fix) probe_card counts a timeout by the script's own rule (rc 124 or 137, and RB_MS >= lim*1000): a TERM-ignoring probe killed (137) at the deadline gives `run time limit reached`, at its own limit `no answer within <n>s`; a probe that exits 124 itself is a failed probe and card-only checks run. test_card_probe_cut gains a TERM-ignoring probe (both cuts) and a self-124 probe under a deadline-shortened limit; the four new assertions fail on the old code — `.agent/scripts/background_checks.sh:493` (acc72519)
- [x] (suggestion) BG_CARD_PROBE_TIMEOUT (1 to 30, only shortens) overrides the probe's limit for tests; test_card_probe_cut uses 3 s for the own-limit cases — `.agent/scripts/background_checks.sh:202,239` (bf5e4b54)
- [x] (suggestion) the deadline run-time assertions allow limit + 3 s, like the other deadline tests — `.agent/scripts/tests/test_background_checks.sh` test_card_probe_cut (f4fb96cd)
- [x] (suggestion) the no-nvidia-smi PATH farm skips relative PATH entries and names already linked (`-e || -L`); checked also with `.` and `.venv/bin` on PATH — `.agent/scripts/tests/test_background_checks.sh` test_model_and_card (e60c3d79)
- [x] (suggestion) a failing probe's reason is the first non-blank line, stdout's before stderr's; tests for blank leading lines on both — `.agent/scripts/background_checks.sh` probe_card (5594c1fe)

### Suites run
- `test_background_checks.sh`: === Results: 331 passed, 0 failed ===
- `test_background_checks_timer.sh`: === Results: 222 passed, 0 failed, 0 skipped ===
- `test_done_not_closed.sh`: === Results: 52 passed, 0 failed ===
- `test_script_tests_hook_scope.sh`: test_script_tests_hook_scope: 489 passed, 0 failed
- `test_sitrep_background.sh`: Results: 122 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 10:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-717 at `3ecd5e42`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; all five round-2 findings verified fixed

Scope: the round-2 findings and the fix diff cc1694d7..3ecd5e42 (acc72519, bf5e4b54, f4fb96cd, e60c3d79, 5594c1fe). Cross-model: skipped (round-3 convergence check, per handoff). Checked: probe_card's cut rule now matches the runner's own (124 or 137 and RB_MS >= limit, as at line 923); BG_CARD_PROBE_TIMEOUT is clamped to 1..30 and documented beside BG_KILL_GRACE/BG_START_FLOOR; the first-non-blank reason reads stdout then stderr (last unterminated line included); the PATH farm skips relative entries and taken names. shellcheck --severity=warning clean on both changed scripts; test_background_checks.sh: 331 passed, 0 failed (run in this review).

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 10:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: round-3 pre-push review approved with no findings; publish is a host token)
**After**: publish
**Decision**: publish

Round 3 convergence check approved, 0 must-fix, 0 suggestions. Publishing.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 10:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #719 at `b3873e8`
**Sources**: 1 (Local Review (Pre-Push) @ `3ecd5e42` (covers b3873e8 via bookkeeping); no PR reviews, no conversation comments, no CI check-runs)
**Cross-source confirmations**: 0
**CI**: none

Round-3 pre-push review approved with no findings; all five round-2 findings (Local Review (Pre-Push) @ `a93fad75`) were fixed and verified there. The sources helper returns no open local findings and no dropped entries at this head.

### Findings

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-08 10:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #719 at `b3873e88`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2

### Findings
- [ ] (suggestion) Failed-probe first-nonblank scan reads all of stdout then stderr unbounded in bash (stdout path was already unbounded pre-PR; stderr scan is new); cap the bytes inspected for the diagnostic — `.agent/scripts/background_checks.sh:503`
- [ ] (suggestion) Exit-127 hint "set background_card_command=none" is appended after the raw diagnostic, so a long command path can push it past sit-rep's 300-char reason cut; put the hint first or cap the diagnostic — `.agent/scripts/background_checks.sh:517`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 10:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #719 at `9cfc263`
**Sources**: 1 (Local Review @ `b3873e88` (covers 9cfc263 via bookkeeping), cold read by Codex; no PR reviews, no conversation comments, no CI check-runs)
**Cross-source confirmations**: 0
**CI**: none

The cold read approved with two suggestions; both hold against the code at `.agent/scripts/background_checks.sh` 499-518. One fix covers both: bound what the failed-probe diagnostic reads and keeps (e.g. read at most a few KiB of each stream, without a pipe, and cut `$first` to ~150 chars), and put the exit-127 hint before the diagnostic so the way back survives sit-rep's 300-char reason cut (`R_REASON="card not usable${CARD_NOTE#card probe failed}"` at line 882 carries the whole note).

### Findings
- [x] (suggestion, Local Review @ `b3873e88`) Failed-probe first-nonblank scan reads stdout (already fully `cat`'d) and then stderr unbounded; a single huge line is held whole and copied into CARD_NOTE and the skip reason. Cap the bytes inspected and the length of `$first` — `.agent/scripts/background_checks.sh`
- [x] (suggestion, Local Review @ `b3873e88`) Exit-127 hint "set background_card_command=none" is appended after the raw diagnostic, so a long first line pushes it past sit-rep's 300-char reason cut; put the hint first or cap the diagnostic — `.agent/scripts/background_checks.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 10:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: two valid suggestions from the cold read, one small change fixes both; address is a host token at findings)
**After**: findings
**Decision**: address

Address both open boxes of the Integrated Review: cap the bytes read from each probe stream and the length of the first non-blank line; put the exit-127 hint before the raw diagnostic so the sit-rep's 300-character cut cannot drop it.

## Implementation
**Status**: complete
**When**: 2026-12-08 10:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #719 at `743e9e9b`
**Addressed**: Integrated Review at `9cfc263` (2026-12-08 10:36 -05:00)
**Commits**: 743e9e9b

### Actions
- [x] Failed card probe: the first non-blank line is looked for in the first 4096 bytes (CARD_DIAG_BYTES) of stdout, then of stderr, with `read -N` (no pipe), and cut to 150 characters (CARD_DIAG_CHARS) plus "..."; stdout is read whole only on the success path — `.agent/scripts/background_checks.sh` probe_card
- [x] Exit 127: "set background_card_command=none to run without a probe; " now comes before the probe's own words, so the sit-rep's 300-character reason cut keeps it; knowledge note updated — `.agent/scripts/background_checks.sh` probe_card, `.agent/knowledge/background_checks.md`

### Tests
New: huge single line on stdout and on stderr (cut to 150), long exit-127 diagnostic (way back within the first 300 characters); the exit-127 assertion now checks the hint's new place.
- test_background_checks.sh: === Results: 334 passed, 0 failed ===
- test_done_not_closed.sh: === Results: 52 passed, 0 failed ===
- test_background_checks_timer.sh: === Results: 222 passed, 0 failed, 0 skipped ===
- test_script_tests_hook_scope.sh: test_script_tests_hook_scope: 489 passed, 0 failed
- test_sitrep_background.sh: Results: 122 passed, 0 failed
- test_skill_paths.sh: test_skill_paths: 298 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-08 10:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #719 at `3ef0c98f`
**Depth**: Deep (reason: fix-round re-review classified on the whole PR diff, as the cold read's Deep; 8 files, +781 -22)
**Must-fix**: 0 | **Suggestions**: 3

Both cold-read suggestions verified fixed at 743e9e9b (bounded read with `read -N`, 150-cut, exit-127 hint first so sit-rep's 300-character cut keeps it). Specialists: shellcheck --severity=warning clean on the three changed scripts; governance pass (design.md, knowledge note and settings example updated with the code, ADR-0017); plan drift none (changed files match the plan's list); Claude adversarial (ran test_background_checks.sh: 334 passed, 0 failed); cross-model gemini and codex both completed. Dropped: codex must-fix "card not usable return bypasses the 60 s start-floor check" (the card-busy skip returns before that check the same way, and both reasons are true; the card one is more useful); gemini empty-argv guard (settings_get trims and treats empty as unset); gemini tab/CR in reason (sit-rep's txt() cleans control characters); gemini wall-clock RB_MS (same rule as the runner's own cut); Claude exit-126 hint and sit-rep fixture wording (minor, not worth a round). The default-nvidia-smi behaviour change for machines with no NVIDIA card is the issue's intent and is documented.

### Findings
- [ ] (suggestion) `local LC_ALL=C` makes the 150 cut count bytes, so a multibyte character can be split (jq writes U+FFFD); the knowledge note and comment say "characters": cut on a character boundary or say bytes (gemini, codex, Claude) — `.agent/scripts/background_checks.sh:520`
- [ ] (suggestion) `read -N 4096` drops NUL bytes without counting them, so a NUL-heavy stream is scanned past 4096 bytes (whole file) and the "first 4096 bytes" claim does not hold; take the bytes with `head -c` (no pipe) or word the doc to match (codex, Claude) — `.agent/scripts/background_checks.sh:509,513`
- [ ] (suggestion) The TERM-ignoring (exit 137) deadline test checks only the upper bound of the run time, not `took >= 5` like the `hang` case, so it would pass if the probe never ran (gemini) — `.agent/scripts/tests/test_background_checks.sh:1731`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 10:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #719 at `024ec90`
**Sources**: 1 (Local Review @ `3ef0c98` (covers 024ec90 via bookkeeping); no GitHub reviews or comments; no CI check-runs, ci_wait is never)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review @ 3ef0c98) `local LC_ALL=C` (line 479) makes the 150 cut count bytes, so a multibyte character can be split; the knowledge note (line 105) and comment say "characters": cut on a character boundary or say bytes. Verified: under LC_ALL=C, `${#x}` of "éé" is 4 and `${x:0:1}` yields a lone lead byte — `.agent/scripts/background_checks.sh`
- [x] (suggestion, Local Review @ 3ef0c98) `read -N 4096` drops NUL bytes without counting them, so a NUL-heavy stream is read past 4096 bytes and the "first 4096 bytes" claim (knowledge note line 104) does not hold; take the bytes with `head -c` into a file (no pipe) or word the doc to match. Verified: `read -N 4` on "a" + 8 NULs + "bcdefgh" returns "abcd" — `.agent/scripts/background_checks.sh`
- [x] (suggestion, Local Review @ 3ef0c98) The TERM-ignoring (exit 137) deadline case checks only `took <= limit+3`, not `took >= 5` like the `hang` case, so it would pass if the probe never ran; add the lower bound — `.agent/scripts/tests/test_background_checks.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 11:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: address

Owner answered "Fix, then merge": fix the three open suggestions (F1 the 150 cut counts bytes, docs and comment say characters; F2 read -N drops NULs so the scan can pass 4096 bytes, read with head -c; F3 the TERM-ignoring deadline test gets a lower bound on run time), then the merge question returns to him.

## Implementation
**Status**: complete
**When**: 2026-12-08 11:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #719 at `7dbee4d`
**Addressed**: Integrated Review at `024ec90` (2026-12-08 10:57 -05:00)
**Commits**: 81e0f6e, 7dbee4d

### Actions
- [x] The 150 cut counts bytes under LC_ALL=C: renamed CARD_DIAG_CHARS to CARD_DIAG_LINE_BYTES; the code comment, knowledge note and test names now say bytes (the note says a multibyte character can be split) — `.agent/scripts/background_checks.sh` probe_card, `.agent/knowledge/background_checks.md:105`
- [x] `read -N 4096` dropped NULs uncounted: the first CARD_DIAG_BYTES of each stream are now taken with `head -c` into a file and read line by line (a last line with no newline included); new test: 5000 NULs then a line on stdout gives stderr's line — `.agent/scripts/background_checks.sh` probe_card, `.agent/scripts/tests/test_background_checks.sh`
- [x] TERM-ignoring (exit 137) deadline case now also checks `took >= 5` — `.agent/scripts/tests/test_background_checks.sh` test_card_probe_cut

### Suites run
- test_background_checks.sh: `=== Results: 335 passed, 0 failed ===`
- test_background_checks_timer.sh: `=== Results: 222 passed, 0 failed, 0 skipped ===`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 489 passed, 0 failed`
- test_sitrep_background.sh: `Results: 122 passed, 0 failed`
- test_done_not_closed.sh: `=== Results: 52 passed, 0 failed ===`
- test_skill_paths.sh: `test_skill_paths: 298 passed, 0 failed`

## Local Review
**Status**: complete
**When**: 2026-12-08 11:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #719 at `2b68040c`
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Round 3 of PR mode (cold read, the 10:56 re-review, this one; no restart checkpoint). Scope: the three suggestions of the Integrated Review at `024ec90` and the fix diff 024ec90..7dbee4d. All three verified fixed: the line cut is now CARD_DIAG_LINE_BYTES with comment, knowledge note (`.agent/knowledge/background_checks.md:105`) and test names saying bytes; each stream's first 4096 bytes are taken with `head -c` into a WORK temp file (cleaned by the EXIT trap) and read line by line including an unterminated last line, with a new 5000-NUL test; the exit-137 deadline case now checks `took >= 5`. Specialists: shellcheck --severity=warning clean on background_checks.sh and its test; governance pass (doc changed with code); plan drift none; test_background_checks.sh run here: 335 passed, 0 failed. Cross-model: skipped (round-3 convergence check, per handoff).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 11:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #719 at `c71d184`
**Sources**: 2 (Local Review @ `2b68040c` (covers c71d184 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No GitHub reviews or conversation comments on the PR, and no check-runs on the head (this root's ci_wait is `never`). The round-3 Local Review at `2b68040c` approved with no findings. The two dropped Local Review entries (`b3873e8`, `3ef0c98`, stale) were already ruled on by the Integrated Reviews at `9cfc263` and `024ec90`; the three suggestions of the latter were checked in code here: CARD_DIAG_LINE_BYTES with the doc saying bytes, `head -c "$CARD_DIAG_BYTES"` for each stream (81e0f6e), and the exit-137 deadline case checking `took >= 5` (7dbee4d).

### Findings
None open.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 11:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner answered "1, but not squash": merge pull request 719 with a merge commit. merge_pr.sh merges with --merge (a merge commit), which is what he asked; the dialog's "squash-merges" wording was the host's error.
