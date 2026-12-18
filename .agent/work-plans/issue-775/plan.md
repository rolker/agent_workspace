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

1. **One command for the agent, with no full run.** Add `--no-full` to `run_script_tests.sh`; it works only with `--files` (without it: exit 1 with the usage). When the mapper answers a subset, the run is as today. When it answers ALL, the run does not run every suite; it finds which files cause the ALL, and runs the mapper's selection for the others plus the own suites of the causes:
   - **Which files cause it.** One mapper call per changed file (`suites_for_files.sh -- <file>`, about 1 s each, measured with `pr_status.sh`): a file whose own answer is ALL is a trigger. The rest go to one more mapper call together; its subset is part of the run. This is exact because a mapper answer for a set is ALL only when some file in it is ALL by itself. The per-file calls run only when the changed files number at most `$FILES_MAX` (200) and the ALL is not from the environment (the deletion check failed, no default branch, mapper error); then every file counts as a trigger, and each gets the own-suite rule. A deleted in-scope path makes every per-file answer ALL, so every file is a trigger too. When the non-trigger files themselves exceed the limit, the same: all files get the own-suite rule.
   - **Own suites of a trigger** (the rule the handoff holds today, moved into the runner): per changed script `test_<name>.sh` and `test_<name>_*.sh` (`<name>` without a leading `_` and without `.sh` or `.py`), every suite naming the file (`grep -lwF`), `test_skill_paths.sh` for text under `.claude/skills/` or `.agent/knowledge/`, and the file itself when it is a suite. The required suite `test_checkpoint_269.sh` joins as in every scoped run. When a trigger has no own suite, the run still runs the rest and prints `no own suite for <file>`; if nothing else was selected it runs the required suite only and says so (never a silent exit 0).
   - **What is printed**, for an agent to quote: `run_script_tests: selection is ALL (<mapper's reason>); --no-full: trigger file(s) <files> get their own suites, the other file(s) the mapper's selection; the rest is left to CI on main and the nightly check`, followed by the usual `scoped run, k of n suites for m changed file(s): <names>` line and the result lines. Exit follows the suites.
   - The hook's own call has no `--no-full` and is unchanged, so CI and `--all-files` still run every suite. No step runs every suite before a merge (owner, 2026-12-04, issue 696; 2026-11-13, issue 465).
2. **Misplaced options.** `--files` takes every later argument as a file, so `--files a.sh --no-full` maps `--no-full` to no suite and runs all 83 (checked: `suites_for_files.sh -- --no-full` prints `ALL: '--no-full' maps to no suite`). The runner refuses any argument starting with `--` after `--files` (exit 1, names the argument, prints the usage); a case in `test_run_script_tests.sh` pins it. The hook's `entry:` ends in `--files` and pre-commit appends repository file names, so the hook never passes one; a tracked file whose name starts with `--` would be refused loudly (exit 1), and nothing produces one.
3. **Write the rule once.** The runner's header holds the rule (mapper selection, the `--no-full` fallback); the mapper's header keeps the mapper's rules. Every other place names the command `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the files you changed>` and points there. All places found (grep over `run_script_tests`, `--files`, `suites that test`, `only the suites`, across `.agent/`, `.claude/`, `docs/`, `.pre-commit-config.yaml`, `.github/` (no hit in `.github/`)):
   - Changed: `dispatch_phase.sh` line 723 (handoff sentence becomes the command; SKIP, no-full-pass and no-`--no-verify` text stays); its header comment lines 89-96 ("indirect suites ... are left to CI" is no longer true once the mapper follows references; it says the command and that the runner's header holds the rule); `.claude/skills/address-findings/SKILL.md` 214-226 and `.claude/skills/run-issue/SKILL.md` 583-592 (recipe and `INDIRECT_RULE` sentence replaced by the command); `.claude/skills/run-issue-light/SKILL.md` line 81 (names `--files <changed files>` with no `-j` and no `--no-full`; now the same pinned command); `.pre-commit-config.yaml` comment 130-132 (points at the runner header; last commit).
   - Pins that move: `test_dispatch_phase.sh` 1150-1181, `test_skill_paths.sh` `SUITE_RULE`/`INDIRECT_RULE` (1498-1518) and a new pin for run-issue-light.
   - Left as they are: `host_standing_rules.md` line 32, `docs/design.md` 1078 and `run-issue` 1071 (say only "the suites that test what they changed", still true); `docs/decisions/0005` (dated note, issue 696); the runner's header lines 159-163 (history, true); `_records_sandbox.sh` 90, `lib/workspace.py` 34, `generate_script_reference.sh`, `script_header_convention.md`, `script_reference.md`, `background_checks.md`, `.agent/background_checks/test_suite` (they name the runner, not the rule; the nightly check runs it without `--files`), `docs/design.md` 698 (names the runner), `docs/roadmap.md` 552 (history), `live/plugin_acceptance.sh`. No design sentence names the recipe (ADR-0017: no design change).
4. **Tests move with the wording and cover the finding.** `test_dispatch_phase.sh` and `test_skill_paths.sh` pin the command and the pointer. `test_run_script_tests.sh` gets: (i) `--no-full` with a helper plus a suite file selects the suite's scanning suites and the helper's own suites, and prints the line above; (ii) a helper no suite names runs the required suite only and prints `no own suite`; (iii) `--no-full` without `--files` and an argument starting with `--` after `--files` each exit 1; (iv) without `--no-full`, ALL still runs everything (existing case). `test_script_tests_hook_scope.sh` gets: (v) a drift test that reads the handoff through a `run_handoff`-style call (as `test_dispatch_phase.sh` does) and the hook's `entry:` from `.pre-commit-config.yaml`, and fails unless the handoff's command is that entry plus `-j 4 --no-full` before `--files`, the same command appears in the run-issue-light, address-findings and run-issue skills, and no place outside the runner spells the recipe (`test_<name>_*.sh`); (vi) with a suite file as the changed file, the mapper selects every suite the `--dump` output lists with a `scans` row covering `.agent/scripts/tests/` (read as the check near line 852 reads `--dump`), so `test_records_sandbox.sh`, `test_records_write_gate.sh`, `test_script_tests_hook_scope.sh` and the next scanning suite are covered with none hard-coded.
5. **Commits, in order.** (1) runner option, refusal and their tests; (2) handoff, header comment, `address-findings`, `run-issue`, `run-issue-light`, with `test_dispatch_phase.sh` and `test_skill_paths.sh`; (3) the drift test and the scanning-suite case; (4) last, the `.pre-commit-config.yaml` comment, because an edit to that file makes the hook select every suite. Every commit uses `SKIP=validate-script-tests git commit ...` (never `--no-verify`), the progress entry's included. The agent runs `run_script_tests.sh -j 4 --no-full --files <all changed files>` after commit 3 and again after commit 4 with `.pre-commit-config.yaml` in the list (an ALL trigger, so the fallback runs); this pull request is itself the review's case (runner plus suite files), so the run also checks the fallback.
6. **PR description** (`Closes #775`) carries the recount table and the timings, and this pull request's own scoped run: suites, seconds (the reviewer expects about 22 suites for the runner alone; the figure is measured and written in). It says a scoped run is about 30 s to 2 min where an agent ran one suite, within his rule; a veto goes to him.

## Files to Change

| File | Change |
|---|---|
| `.agent/scripts/tests/run_script_tests.sh` | `--no-full` (trigger split, own-suite fallback), refusal of `--` after `--files`, usage and header text (the rule's home) |
| `.agent/scripts/tests/test_run_script_tests.sh` | `--no-full` and refusal cases |
| `.agent/scripts/dispatch_phase.sh` | handoff names the one command; header comment 89-96 |
| `.agent/scripts/tests/test_dispatch_phase.sh` | pin the new wording |
| `.claude/skills/address-findings/SKILL.md`, `.claude/skills/run-issue/SKILL.md`, `.claude/skills/run-issue-light/SKILL.md` | point at the command |
| `.agent/scripts/tests/test_skill_paths.sh` | pin the pointer (three skills), `INDIRECT_RULE` |
| `.agent/scripts/tests/test_script_tests_hook_scope.sh` | drift test (hook `entry:`, handoff via `run_handoff`), scanning-suite case from `--dump` |
| `.pre-commit-config.yaml` | comment points at the runner (last commit) |

## Prior Art

The mapper, the runner's `--files` mode and its drift tests (issue 410) already exist; nothing new is selected. `--no-full` moves today's recipe into the code that already owns suite selection and uses the mapper for every file that does not itself cause ALL. Rejected: a separate "ask the mapper first" step (two commands, and the agent then needs the recipe anyway); telling an agent to run every suite on ALL (changes the owner's decision).

## Serves

Workspace goal "A safeguard has to earn its cost, and reviews that catch the real problems"; `docs/design.md#rules` (the hook rows).

## Design Picture

No change to the design picture; no design sentence names the recipe (grep, step 3).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | Cost is measured and stated in the PR for the owner's veto: 28 s to 115 s per scoped run. |
| Enforce what matters, as simply as possible | One command, one home for the rule; a test fails on drift. |
| A change includes its consequences | Every restatement found by grep is updated, pointed or listed as left (step 3); pinning tests move with it. |
| Verify before claiming | Counts and times above are from commands run here. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005 | Yes | CI on main and the nightly check still run every suite; `--no-full` only narrows what an agent runs. |
| ADR-0013 | Yes | The entry still names each suite with its result line. |
| ADR-0017 | Yes | No design sentence changes (step 3). |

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
