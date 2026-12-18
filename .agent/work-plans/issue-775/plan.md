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

1. **The mapper gets `--no-full`; the runner passes it on.** Spelling: on `suites_for_files.sh` an option before `--` (`[--no-full]`, beside `--tests-dir` and `--deleted`); on `run_script_tests.sh` an option before `--files` (`-j 4 --no-full --files <files>`), which the runner forwards to the mapper's `mapper_args`. The runner holds no file-name rule. In the mapper's loop over `deleted + files`, each per-file ALL reason (fixed trigger, `_*.sh` helper, non-suite under the tests folder, non-document file that maps to no suite) is recorded under `--no-full` as a trigger and the loop goes on to the matches and scans it computes for that file:

   ```python
   why_all = None
   if f in fixed_triggers: why_all = "is a full-run trigger"
   elif <helper>:          why_all = "is a shared helper (.agent/scripts/_*.sh)"
   elif <under tests, not suite/covered>: why_all = "is under tests/ but not a suite or covered file"
   if why_all:
       if not no_full: run_all(f"'{f}' {why_all}")
       note(f"--no-full: '{f}' {why_all}; selects the suites that reach it, not every suite")
   hits = ...                                  # unchanged
   if not hits:
       if is_document(f): ...                  # unchanged
       elif no_full: note(f"--no-full: '{f}' maps to no suite")
       else: run_all(f"'{f}' maps to no suite")
   ... scans loop runs for every f                # unchanged
   ```

   The in-scope deleted check becomes `if in_scope(d) and not no_full: run_all(...)`; the path then goes through the loop like a passed file (its suites by `hits`, `scans` by prefix). Kept as ALL under `--no-full`, because they belong to the whole run: no files, a path outside the repository, no parse of the hook's regexes, an error. Without `--no-full` the mapper is byte-for-byte as today.

   Why this closes the review's must-fix 1: (a) a new script that no suite maps is a trigger with no `hits`, then the unchanged scans loop adds every suite whose `# scans:` prefix covers it (`test_records_sandbox.sh`, `test_records_write_gate.sh` via `.agent/scripts`, `test_skill_paths.sh` via `.agent`); (b) a suite file plus an in-scope deletion keeps the suite file's own hits and scans, and the deleted path adds the suites that still name it and the suites that scan its prefix; one call, one vocabulary, so a trigger never removes what another file selects. A trigger's suites are the tested closure (the `ref` rows of `--dump`), not a hand recipe.

2. **When the answer is still every suite (the whole-run reasons).** Under `--no-full` the runner has these: more than `$FILES_MAX` files, the deletion check failed, no default branch, the mapper failed, answered nothing or `ALL` (its reasons above), or names a suite not in the tests folder. One fixed behaviour: the runner runs no suite and prints one line, then exits 3:

   `run_script_tests: --no-full: selection is every suite (<reason>); NOT RUN: all <n> suites; CI on main and the nightly check cover them`

   Exit 3 is new (0 pass, 1 fail or bad arguments, 2 leak, 130/143/129 signals). It is not 0, so a caller cannot take it for a tested change; it is not 1, so it is told apart from a failed suite. The agent quotes the line in its entry as "not run, covered by CI on main and the nightly check" and moves on; it does not rerun without `--no-full`. The required suite is not run alone: a run of one suite would look like a result. A case for each reason is not needed; one test per code path: over the limit (201 names against a fake tests folder) and a mapper that answers ALL (a path outside the repository).

3. **Argument refusals (must-fix 2 and suggestion 5).** After `--files` the runner refuses any argument starting with `-` (exit 1, names it, prints the usage); today `--files a.sh -j 4` takes `4` as a file. Under `--no-full` it also refuses a passed path that does not exist and is not in its deletion list (exit 1, names it), so a typo cannot widen or empty the run. `--no-full` without `--files` exits 1 with the usage. The hook's `entry:` ends in `--files` and pre-commit appends tracked names, so the hook never passes a `-` argument or a missing path; a tracked file whose name starts with `-` would be refused loudly, and nothing produces one.

   As built: the refusal of an argument starting with `-` after `--files` applies under `--no-full` only, so the hook's form (no `--no-full`) still takes such an argument as a file, as on main; a literal `--no-full` after `--files` is refused in either form. The pull request's "Departures from the plan" says the same.

4. **Write the rule once.** The runner's header holds it (mapper selection; `--no-full`; the exit 3 line); the mapper's header gets the `--no-full` paragraph. Every other place names `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the files you changed>` and points there. Places (grep over `run_script_tests`, `--files`, `suites that test`, `only the suites`, across `.agent/`, `.claude/`, `docs/`, `.pre-commit-config.yaml`, `.github/`; no hit in `.github/`):
   - Changed: `dispatch_phase.sh` line 723 (handoff sentence becomes the command; SKIP, no-full-pass and no-`--no-verify` text stays, plus the exit 3 line to quote) and its header comment lines 89-96 ("indirect suites ... are left to CI" is no longer true); `.claude/skills/address-findings/SKILL.md` 214-226 and `.claude/skills/run-issue/SKILL.md` 583-592 (recipe and `INDIRECT_RULE` sentence replaced by the command); `.claude/skills/run-issue-light/SKILL.md` line 81 (now the same command); `.pre-commit-config.yaml` comment 130-132 (points at the runner header; last commit).
   - Pins that move: `test_dispatch_phase.sh` 1150-1181, `test_skill_paths.sh` `SUITE_RULE`/`INDIRECT_RULE` (1498-1518) and a new pin for run-issue-light.
   - Left as they are: `host_standing_rules.md` line 32, `docs/design.md` 1078 and `run-issue` 1071 (still true); `docs/decisions/0005` (dated note); the runner header's history lines 159-163; `_records_sandbox.sh` 90, `lib/workspace.py` 34, `generate_script_reference.sh`, `script_header_convention.md`, `script_reference.md`, `background_checks.md`, `.agent/background_checks/test_suite`, `docs/design.md` 698, `docs/roadmap.md` 552, `live/plugin_acceptance.sh` (they name the runner, not the rule). No design sentence names the recipe (ADR-0017: no design change).

5. **Tests.** `test_dispatch_phase.sh` and `test_skill_paths.sh` pin the command and the pointer. In `test_script_tests_hook_scope.sh` (the mapper's suite), one per route: (i) `--no-full` with a helper plus a suite file selects the helper's closure suites and the suite's scanning suites; (ii) a new unmapped script selects the scanning suites of `--dump` (`scans` rows covering its path), never a hard-coded list; (iii) a suite file with an in-scope `--deleted` selects the suite's scans and the suites naming the deleted path; (iv) without `--no-full` each of the three still answers ALL (the mapper unchanged). In `test_run_script_tests.sh`: (v) `--no-full` selects, runs and prints a scoped run for a helper (fake tests folder, as the existing cases); (vi) over the limit and a path outside the repository each print the NOT RUN line and exit 3 with no suite run; (vii) `-j 4` and `--no-full` after `--files`, a missing path under `--no-full`, and `--no-full` without `--files` each exit 1; (viii) the hook's behaviour: without `--no-full` a helper still gives `full run, all <n> suites`. Drift test in `test_script_tests_hook_scope.sh`: reads the handoff through a `run_handoff`-style call and the hook's `entry:` from `.pre-commit-config.yaml`; fails unless the entry has no `--no-full` and the handoff's command is the entry plus `-j 4 --no-full` before `--files`, the same command is in the run-issue-light, address-findings and run-issue skills, and no file spells the old recipe (`test_<name>_*.sh`). It leaves out `.agent/work-plans/` (this plan and its progress file spell the recipe) and its own text.

6. **Commits, in order.** (1) mapper `--no-full` with its tests (i)-(iv); (2) runner option, refusals, exit 3 and tests (v)-(viii); (3) handoff, header comment, `address-findings`, `run-issue`, `run-issue-light`, with `test_dispatch_phase.sh`, `test_skill_paths.sh`; (4) the drift test; (5) last, the `.pre-commit-config.yaml` comment, because an edit to that file makes the hook select every suite. Every commit uses `SKIP=validate-script-tests git commit ...` (never `--no-verify`), the progress entry's included. The agent runs `run_script_tests.sh -j 4 --no-full --files <all changed files>` after commit 4 and again after commit 5.

7. **PR description** (`Closes #775`) carries the recount table, the cost of a helper change under the new rule, and this pull request's own scoped run, measured and written in. It says a scoped run is about 30 s to 4 min where an agent ran one suite, within the owner's rule; a veto goes to him.

### Counts under the new rule (commands run on this branch: `suites_for_files.sh --dump`, `ref` rows per file, plus the `scans` rows and the required and always-on suites, 83 suites)

| Change | Suites under the new rule | Closure (`ref` rows) alone |
|---|---|---|
| `_settings.sh` | 20 | 17 (the reviewer's 17 holds) |
| `run_script_tests.sh` | 17 | 15 (the reviewer's 15 holds; 22 suites name it by `grep -lwF`) |
| a new unmapped script | 4 (the required suite plus the three suites that scan `.agent/scripts` or `.agent`) | 0 |
| this pull request's 11 files (runner, mapper, 4 suites, dispatcher, 3 skills, hook config) | 34 of 83 | |

This pull request's own run is the 34 suites, about 3 to 4 minutes at `-j 4` from the earlier timing (18 suites took 115 s); the figure is measured after commit 5 and replaces this estimate.

## Prior Art

The mapper, the runner's `--files` mode and its drift tests (issue 410) already exist; nothing new is selected. `--no-full` is a mode of the code that already owns suite selection: a file that alone would mean every suite selects what reaches it. Rejected: a hand-written own-suite rule in the runner (it dropped the scanning suites, review 2); a separate "ask the mapper first" step (two commands, and the agent then needs the recipe anyway); telling an agent to run every suite on ALL (changes the owner's decision); running the required suite alone on a whole-run ALL (looks like a result).

## Serves

Workspace goal "A safeguard has to earn its cost, and reviews that catch the real problems"; `docs/design.md#rules` (the hook rows).

## Design Picture

No change to the design picture; no design sentence names the recipe (grep, step 3).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | Cost stated in the PR for the owner's veto: 28 s to about 4 min per scoped run. |
| Enforce what matters, as simply as possible | One command, one home for the rule; a test fails on drift. |
| A change includes its consequences | Every restatement found by grep is updated, pointed or listed as left (step 3); pinning tests move with it. |
| Verify before claiming | Counts and times above are from commands run here. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0005 | Yes | CI on main and the nightly check still run every suite; `--no-full` only narrows what an agent runs; a whole-run answer exits 3 and prints that CI and the nightly check cover it. |
| ADR-0013 | Yes | The entry still names each suite with its result line. |
| ADR-0017 | Yes | No design sentence changes (step 3). |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| the recipe wording | `test_dispatch_phase.sh`, `test_skill_paths.sh` pins | Yes |
| `.pre-commit-config.yaml` | makes the hook select every suite on commit | Yes, last commit under `SKIP` |
| the mapper's header or the runner's usage text | `test_run_script_tests.sh` usage checks | Yes |

## Open Questions

None for the owner. For the host: correct the issue's counts (10 and 18, not 8 and 15). Out of scope: the host reading CI on main after its own merge (a separate issue if wanted).

## Estimated Scope

Single PR, `Closes #775`.
