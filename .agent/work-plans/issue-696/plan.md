# Plan: Drop the host's full local test pass from the issue loop

## Issue

https://github.com/rolker/agent_workspace/issues/696

## Context

The owner, 2026-12-04, asked about the host's full local pass (every hook, no SKIP, about 5 to 10
minutes, at the `publish` checkpoint and again before the merge question and on his merge answer,
on a trial merge with main, plus the manifest tool's suite): "This is the kind of test I don't want
to have to wait on, especially if we run it nightly". He chose "Drop it now", knowing GitHub CI runs
on `main` after the merge. The workspace's `ci_wait` is `never` (`.agent/workspace_settings`, read
2026-12-04), so from this change no check holds a workspace merge: what catches a bad merge is CI on
`main` (`validate.yml`: push to main, daily, by hand; it runs the hooks with `make lint` and the
manifest suite on Python 3.10 and 3.14) and, once switched on here, the nightly check (#693, merged).
A failure there shows in the sit-rep's "failing CI run on the default branch" line
(`sitrep/SKILL.md`, the `ci_main_branch=` read). This is his decision, not an open question.

What stays: dispatched implement and fix passes keep `SKIP=validate-script-tests` with every other
hook, never `--no-verify`, and run the suites that test what they changed.

Checked before removing anything: no script reads the full pass's records. `dispatch_phase.sh next`
routes on `**After**`/`**Decision**` and on whether `**Addressed**` is non-empty (`skill_for()`),
never on a `Full pass:` line or a host-pass quote; `review_progress.sh round` counts only
`## Local Review (Pre-Push)` entries from `pr_start.round_start`; `progress_read.py` has no
full-pass field. `grep -rn "Full pass"` finds only `run-issue/SKILL.md` and `test_skill_paths.sh`.
So `next`, `review_progress.sh` and the entry vocabulary (ADR-0013) need no change; old timelines
that hold `Full pass:` lines stay readable as plain body text. Row 22 (`address` at `merge` or
`findings` to `address-findings`) stays: the owner's `address` for a CI failure still uses it.

## Approach

1. **`run-issue/SKILL.md`** — step 4's Hook rule: drop "left to the host's full pass" and the
   sentences on when the host runs it; an indirectly reached suite is left to CI on `main` and the
   nightly check. Step 7: remove "The host's full pass comes first", its command, timing, "It
   passes / It fails / It fails again"; `checkpoint:publish` and a `rounds` answered `publish` go
   straight to the dialog and the push. Step 9: remove "The full pass again, before the merge
   question" whole (When, The record, Whether the last pass stands, The trial merge, The pass, The
   manifest suite, both failure bullets, What remains), and the paragraph before it that says the
   workspace's pass is the check under `never`: replace with one paragraph stating his decision and
   words, that under `never` nothing holds the merge, and that CI on `main` and the nightly check
   catch it after, shown in the sit-rep. Step 9a's last sentence, step 11's full-pass paragraph,
   and any other mention found by `grep -n -i "full pass\|full-pass\|trial merge"`.
2. **`orchestrator/SKILL.md`** — checkpoint table: `merge` row's host column becomes "—" (every
   answer the owner's); `findings` row drops the re-shown-dialog clause. Repeat-limit paragraph:
   drop the full-pass clause. `stop` paragraph: drop "(but for the host's `address` ...)".
3. **`address-findings/SKILL.md`** — remove the "host full-pass failure" bullet of step 2 and its
   mention in the "open is empty" bullet and step 5 (`**Addressed**: host full pass at ...`);
   step 3's hook-rule text and step 5's "checks on a dispatched pass's commits" say CI on `main`
   after the merge and the nightly check, no host pass.
4. **`dispatch_phase.sh`** — the `pass_rule` string (around line 626) and the header comment
   (lines 79-87): no host full pass; indirect suites and other changed files are left to CI on
   `main` after the merge and the nightly check.
5. **`host_standing_rules.md`** — the row opening "Dispatched implement and fix passes set
   `SKIP=validate-script-tests`": keep the pass's part; the host runs no full pass before the push
   or the merge question; reason column gains his 2026-12-04 words and choice, the 2026-11-13 and
   2026-11-30 quotes kept as superseded history. Manifest-work rule row and section: drop "the
   host's full pass before the merge question" from what reads the fix; the second-round bullet
   loses "runs the full pre-commit pass first" and its third case ("full-pass fix"); the `merge`
   bullet loses the host `address` exception.
6. **`ci_wait`-describing text** — `ci_wait.sh` header, `_project_registry.sh` key comment,
   `projects.local.example`, `onboard-project/SKILL.md`: no root has a local pass before the merge;
   with `never`, what CI checks after the merge (and a nightly check where one is on) is the check.
   `script_reference.md`'s `run_script_tests.sh` row: drop the host's runs.
7. **`docs/design.md`** — Review loop bullet (around line 930): drop the full pass sentences.
   Merge gate (around line 1014): the workspace's `never` rests on CI on `main` and the nightly
   check. One change-log row. Background checks section untouched (#700 works there).
8. **ADR-0005** — a cross-reference note (2026-12, issue 696) after the issue-550 note, per
   ADR-0008, not a rewrite of it.
9. **Tests** — `test_skill_paths.sh`: remove or rewrite every assertion on the removed text (lines
   ~314-323, 896-1010, 1022-1028, 1036-1042, 1061, 1081-1129); add positive checks for his
   2026-12-04 words in `run-issue` and the rules file, and negative checks that no skill, the rules
   file, `dispatch_phase.sh` or `design.md` says the host runs a full pass or names `Full pass:`.
   `test_dispatch_phase.sh` (~960-970): the handoff carries the new sentence and not "the host runs
   the full pass". Run both suites and the suites `grep -lwF` finds for `dispatch_phase.sh`,
   `ci_wait.sh` and `_project_registry.sh`.

## Files to Change

| File | Change |
|------|--------|
| `.claude/skills/run-issue/SKILL.md` | Steps 4, 7, 9, 9a, 11: full pass and trial merge removed |
| `.claude/skills/orchestrator/SKILL.md` | Checkpoint table, repeat limit, `stop` exception |
| `.claude/skills/address-findings/SKILL.md` | Host-pass finding and wording removed |
| `.claude/skills/onboard-project/SKILL.md` | `ci_wait=never` wording |
| `.agent/scripts/dispatch_phase.sh` | Hook-rule string and header comment |
| `.agent/scripts/ci_wait.sh`, `_project_registry.sh`, `.agent/projects.local.example` | Comments only |
| `.agent/knowledge/host_standing_rules.md` | Hook-rule row, manifest-work row and section |
| `.agent/knowledge/script_reference.md` | `run_script_tests.sh` row |
| `docs/design.md` | Review loop, Merge gate, change log |
| `docs/decisions/0005-layered-enforcement-strategy.md` | Cross-reference note |
| `.agent/scripts/tests/test_skill_paths.sh`, `test_dispatch_phase.sh` | Assertions follow the text |

Not changed: `research_digest.md` (its "full local CI coverage" is about `act`, not this pass);
`sitrep/SKILL.md` (its hit is "full local branch ref"; its failing-CI line already exists).

## Prior Art

Nothing new is built; this removes a mechanism. The post-merge path already exists: `validate.yml`
on `main` and the sit-rep's failing-CI line; the nightly runner (`background_checks.sh`, #693).

## Serves

"A safeguard has to earn its cost" (README, Workspace goals, Quality of the work), roadmap Path 3 —
`docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`.

## Design Picture

Yes: `docs/design.md#review-loop-and-timeline` (no host pass before publish or merge) and
`docs/design.md#merge-gate` (what backs the workspace's `never`), in this pull request.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | The owner weighed it; per-suite runs and all other hooks stay |
| Keep one current design | design.md and ADR-0005 note updated in the same change |
| Verify before claiming | Script readers checked (above); tests assert absence of the old text |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005 | Yes | Cross-reference note, issue 550 note kept |
| ADR-0008 | Yes | Addendum, not a rewrite |
| ADR-0013 | Checked | No entry type or field changes; no reader of `Full pass:` lines |
| ADR-0014 | Watch | Handoff text changes, not its mechanism |
| ADR-0017 | Yes | design.md sections above |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Hook-rule handoff text | `test_dispatch_phase.sh` | Yes |
| Skill and rules wording | `test_skill_paths.sh` | Yes |
| What backs `never` | `ci_wait.sh`, registry, example, onboard-project, ADR-0005 | Yes |
| Project roots | None in behaviour: they never had a host pass; `wait` still waits on their own CI | Yes (wording only) |
| design.md change log | #700 may add a row too: a merge conflict, resolved by keeping both | Noted |

## Open Questions

- For his veto (the issue asks): the manifest tool's suite before a merge that touches the tool
  (owner, 2026-11-30). Revised after the round-1 pre-push review, by the host's decision: it is no
  longer left to CI on `main` with the rest. The dispatched implement and address-findings agents
  run it as one of the suites their change touches, when they change a file under
  `tools/repos-manifest/` (run-issue step 4, address-findings step 4, the `dispatch_phase.sh`
  handoff): its `[test]` prerequisites checked first ("not run: prerequisites missing" when they
  are absent), then one chained command against the worktree's own code. It can take well over
  10 minutes (the one local run so far stopped at about 18% after 10 minutes), so the agent runs
  it in the background. CI on `main` still runs it on Python 3.10 and 3.14 after the merge.

## Estimated Scope

Single PR; wording and test changes, no routing code.
