# Plan: Dispatched agents pick their suites by file name and miss the suites that scan other suites

## Issue

https://github.com/rolker/agent_workspace/issues/775

## Context

A dispatched implement or fix pass picks its suites by a file-name recipe (handoff text, `dispatch_phase.sh` line 723). The recipe misses suites that reach a file only through a `# scans:` declaration or a reference (`test_records_sandbox.sh`, `test_records_write_gate.sh`, `test_script_tests_hook_scope.sh` scan `.agent/scripts/`), which is how `main` stayed red after PR 768. The hook's selection, `suites_for_files.sh` run through `run_script_tests.sh -j N --files`, already finds them and is tested. The plan makes that command the agent's one command and writes the rule once.

### Recount (commands run on this branch, 83 suites; the runner adds `test_checkpoint_269.sh` to every scoped run, and the mapper already lists it)

| Change | `suites_for_files.sh -- <files>` | `run_script_tests.sh -j 4 --files <files>` | Wall time |
|---|---|---|---|
| (a) `test_skill_paths.sh` alone | 10 | 10 (the issue review's run: 130 s) | about 130 s |
| (a) the two files of 6e40c17ff | 18 | `scoped run, 18 of 83 suites`, `all 18 suites passed in 114s` | 115 s |
| (b) `.agent/scripts/pr_status.sh` (one non-helper script) | 5 | `all 5 suites passed in 27s (scoped run, 5 of 83)` | 28 s |
| (b') `dispatch_phase.sh` / `merge_pr.sh` | 20 / 25 | not run | not measured |
| (c) `.claude/skills/design-discussion/SKILL.md` alone | 12 | `all 12 suites passed in 69s (scoped run, 12 of 83)` | 70 s |
| `_settings.sh` (a helper) | `ALL` | not run (a full run, not to be run here) | not measured |

The two counts do not differ today: the mapper and the runner give 10 and 18 for (a), because the mapper's list already contains the one suite the runner adds. The issue's 8 and 15 are not reproducible: at commit 6e40c17ff itself (`git archive` into a scratch repo, 80 suites) the mapper gives 10 and 16. The issue's figures came from some other state or tally; the host corrects the issue to 10 for the test file alone and 18 for the two files (what the hook selects today, of 83 suites), and 5 and 12 for (b) and (c). The 2-minute cost is therefore the realistic worst scoped case; one script takes half a minute.

## Approach

1. **One command for the agent, with no full run.** Add one option to `run_script_tests.sh`, `--no-full`, that works only with `--files`. When the mapper answers a subset, it behaves as today. When the answer is ALL (a `_*.sh` helper, the runner, more than `$FILES_MAX` files, a deleted in-scope path, an unmapped script, a mapper error: the cases its header lists), it does not run every suite. It prints `run_script_tests: selection is ALL (<reason>); --no-full runs only the changed files' own suites; CI on main and the nightly check cover the rest`, runs those own suites, and exits by their results. The own suites are the rule the handoff gives today, moved into the runner: per changed script `test_<name>.sh` and `test_<name>_*.sh` (`<name>` without a leading `_` and without `.sh` or `.py`), every suite naming the file (`grep -lwF`), `test_skill_paths.sh` for text under `.claude/skills/` or `.agent/knowledge/`, and each changed suite file. An agent asks nothing first: the one command reports which case it was. The hook's own call (no `--no-full`) is unchanged, so CI and `--all-files` still run every suite. No step runs every suite before a merge; the owner's rule of 2026-12-04 (issue 696) and of 2026-11-13 (issue 465) stands.
2. **Write the rule once.** The runner's header holds the rule (selection by the mapper, the `--no-full` fallback); `suites_for_files.sh`'s header keeps the mapper's rules. Everything else names the command and points there:
   - `.agent/scripts/dispatch_phase.sh` line 723: the recipe sentence becomes `Run \`bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the files you changed>\` from the worktree; do not run every suite. It reports the suites it ran; name them with their result lines in your entry. A suite the mapper does not reach is left to CI on main after the merge and the nightly check where it is switched on.` The SKIP, no-full-pass and no-`--no-verify` text stays.
   - `.pre-commit-config.yaml` comment above `validate-script-tests` (lines 130-132): "run only the suites that test what they changed" gets "with `run_script_tests.sh --no-full`, see its header" in place of any recipe; it never held the recipe.
   - `.claude/skills/address-findings/SKILL.md` lines 214-226 and `.claude/skills/run-issue/SKILL.md` lines 583-592: the recipe is replaced by "the command the handoff prints"; line 1071 of `run-issue` needs no change.
   - `.agent/knowledge/host_standing_rules.md` line 32 and `docs/design.md` line 1078 say only "the suites that test what they changed", which stays true; `grep` finds no design sentence naming the recipe, so no design change (ADR-0017). Also searched and unchanged: `docs/decisions/0005` (note, issue 696), `run_script_tests.sh` line 159 (a history comment), `test_skill_paths.sh` lines 1349-1356 and 1498-1518 (see step 3).
3. **Tests move with the wording.** `test_dispatch_phase.sh` lines 1150-1181 pins the recipe sentence; it now pins the command line. `test_skill_paths.sh` line 1498 (`SUITE_RULE`) pins the recipe in the skills; it now pins the pointer. Add to `test_run_script_tests.sh`: with `--no-full` and a helper in the changed files, only the own suites run (no ALL run), the closing line says so, and the exit code follows them; without it, ALL still runs everything (existing case).
4. **The two tests the review asks for**, both in `test_script_tests_hook_scope.sh` (which already reads the mapper): (i) a drift test that extracts the command from the handoff text (`dispatch_phase.sh`) and from the runner header and fails if the handoff's command differs from `run_script_tests.sh -j 4 --no-full --files` or the hook comment stops pointing at `run_script_tests.sh`; it also fails if either place names a recipe again (`test_<name>_*.sh` outside the runner); (ii) one case: with a suite file (`.agent/scripts/tests/test_skill_paths.sh`) as the changed file, the mapper selects `test_records_sandbox.sh`, `test_records_write_gate.sh` and itself.
5. **Commits, in order.** (1) runner option and its test; (2) handoff, `address-findings`, `run-issue`, with `test_dispatch_phase.sh` and `test_skill_paths.sh`; (3) the drift test and the suite-file case; (4) last, the `.pre-commit-config.yaml` comment edit, because an edit to that file makes the hook select every suite. All commits are made with `SKIP=validate-script-tests git commit ...` (never `--no-verify`), and the last one as well, since the agent runs its scoped suites by hand: the files of commits 1 to 3, run together with `run_script_tests.sh -j 4 --no-full --files <all changed files>` before commit 4. The progress entry's commit also uses `SKIP`. Every other hook runs.
6. **PR description** (`Closes #775`) carries the recount table and the timings, and says: a scoped run is about 30 s to 2 min where an agent ran one suite; it is within his rule (suites that test what the change touches); a veto goes to him.

## Files to Change

| File | Change |
|---|---|
| `.agent/scripts/tests/run_script_tests.sh` | `--no-full` option, usage and header text (the rule's home) |
| `.agent/scripts/tests/test_run_script_tests.sh` | `--no-full` cases |
| `.agent/scripts/dispatch_phase.sh` | handoff names the one command |
| `.agent/scripts/tests/test_dispatch_phase.sh` | pin the new wording |
| `.claude/skills/address-findings/SKILL.md`, `.claude/skills/run-issue/SKILL.md` | point at the command |
| `.agent/scripts/tests/test_skill_paths.sh` | pin the pointer |
| `.agent/scripts/tests/test_script_tests_hook_scope.sh` | drift test, suite-file case |
| `.pre-commit-config.yaml` | comment points at the runner (last commit) |

## Prior Art

The mapper, the runner's `--files` mode and its drift tests (issue 410) already exist; nothing new is selected. `--no-full` only moves today's recipe into the code that already owns suite selection. Rejected: a separate "ask the mapper first" step (two commands, and the agent then needs the recipe anyway); telling an agent to run every suite on ALL (changes the owner's decision).

## Serves

Workspace goal "A safeguard has to earn its cost, and reviews that catch the real problems"; `docs/design.md#rules` (the hook rows).

## Design Picture

No change to the design picture; no design sentence names the recipe (grep, step 2).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | Cost is measured and stated in the PR for the owner's veto: 28 s to 115 s per scoped run. |
| Enforce what matters, as simply as possible | One command, one home for the rule; a test fails on drift. |
| A change includes its consequences | Every restatement found by grep is updated or pointed; pinning tests move with it. |
| Verify before claiming | Counts and times above are from commands run here. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005 | Yes | CI on main and the nightly check still run every suite; `--no-full` only narrows what an agent runs. |
| ADR-0013 | Yes | The entry still names each suite with its result line. |
| ADR-0017 | Yes | No design sentence changes (step 2). |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| the recipe wording | `test_dispatch_phase.sh`, `test_skill_paths.sh` pins | Yes |
| `.pre-commit-config.yaml` | makes the hook select every suite on commit | Yes, last commit under `SKIP` |
| the runner's usage text | `test_run_script_tests.sh` usage checks | Yes |

## Open Questions

None for the owner. For the host: correct the issue's counts (10 and 18, not 8 and 15). Out of scope: the host reading CI on main after its own merge (a separate issue if wanted).

## Estimated Scope

Single PR, `Closes #775`.
