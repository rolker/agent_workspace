---
issue: 711
---

# Issue #711 — Generate the script reference from script headers, with a hook that keeps it current

## Issue Review
**Status**: complete
**When**: 2026-12-07 15:00 -05:00
**By**: claude-code (claude-sonnet-5-5)

**Issue**: #711

### Scope Assessment

**Well-scoped?** Mostly, with one risk. The generator, the hook and the follow-on edits fit one PR. Moving the detail is the large part: the current file is about 66 KB, and many rows run to several hundred words (the `worktree_create.sh`, `project_setting.sh`, `register_project.sh` rows). Those paragraphs go into about 70 script headers, so that part is a bulk edit of nearly every script. Consider two PRs on one issue (or a sub-issue): generator, convention and hook first, header migration second.
**Right repo?** Yes: workspace scripts, hooks and knowledge file.
**Serves**: "A safeguard has to earn its cost" and Keep one current design / Only what's needed: cuts a hand-kept table that drifts (11 scripts plus `lib/` missing) — `docs/design.md#rules` (the hook is a new row there)
**Design picture?** No change to how the parts fit. `docs/design.md` has no description of the table, only change-log lines that cite it, so nothing needs updating. If the hook is added to the enforcement table (the `hook` rows near design.md#rules), add one row there in the same change.
**Dependencies**: none blocking. #402 (docs drift) is driven in parallel and leaves this file to #711; make sure it does not also edit the table, and close or edit #402's script-table item to point here.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| A safeguard has to earn its cost | Watch | The hook must run only when a script header or the generated file is staged (as `agents-md-line-budget` does), not on every commit. Header checks are cheap; keep it that way. |
| Enforcement over documentation (ADR-0004/0005) | OK | Replacing a "remember to add a row" rule with a hook is the intended direction. |
| Only what's needed | Action needed | "One line per script" and "nothing is lost" pull against each other. Decide where the long detail lives: in the header (as the issue says) and the generated line takes only the first summary sentence, or the long text appears in the reference too. State the rule in the convention, or the generated file and the headers will disagree about what a summary is. |
| Keep one current design / verify before claiming | Action needed | The header convention has to cover files that are not `.sh` with a `#!/bin/bash` and a path line: `.py` scripts (`identity_base.py`, `_plan_approach.py`, `pr_start.py`, ...), the extensionless `adapter` and `agent`, `lib/` (`git_helpers.sh`, `workspace.py`, `__init__.py`), and `tests/`. Headers today open in several shapes (`#!/usr/bin/env bash` then prose, `#!/bin/bash` then a path line then prose). Define the rule for each (shebang, path line optional or not, `"""` docstring for Python) and test the generator against all of them before the hook goes in. |
| Don't leave a half-fix | Action needed | The current table has rows that are not one file (`.agent/scripts/agent start-task <N>`) and a **(source)** marker that is prose in the row. The generator needs a reliable way to read "must be sourced": a header tag, or detection from the header's own "Source it" line. Pick one explicit marker and enforce it in the hook, or the marker silently drops. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0004 / ADR-0005 (enforcement hierarchy, layers) | Yes | The hook is a layer-2 check; CI must run it too (`make lint` runs pre-commit on all files), so it is covered if it is a normal pre-commit hook. |
| ADR-0017 (design document is the current picture) | Weak | Only if the enforcement table in design.md lists hooks one by one; check and add the row. |
| ADR-0013 | No | No progress.md shape change. |

### Consequences

- Update `principles_review_guide.md` line 69 (the consequences-map row) from "script reference table" to "give it a header" (in the issue).
- Update `audit-workspace/SKILL.md` line 75 (drop the table comparison) and its "be specific" example at line 158 that cites `script_reference.md`.
- Update `.agent/knowledge/README.md` line 20: it still says "Add a row when you add a script".
- Update the table's own preamble ("Add a row when you add a script"): it becomes a generated-file banner saying "do not edit, run <generator>".
- `test_skill_paths.sh` lines 937-939 grep the file for the `run_script_tests.sh` row; move that assertion to the script's header (in the issue). Run that suite, since the move changes what it greps.
- `AGENTS.md` line 198 ("every script in `.agent/scripts/`") stays true; no edit needed, and AGENTS.md stays under its 200-line budget.
- Add tests for the generator itself (a header it must read, one it must refuse, the source marker, `lib/` and Python), per the "with tests" standard.
- Parallel PRs: a generated file changes whenever a header does, so two PRs editing different scripts' headers do not conflict, but one edit to the file itself would. Make the output sorted and deterministic and say in the convention that a conflict in the file is resolved by re-running the generator.

### Recommendations

- Split into two PRs (convention, generator and hook, then the header migration) so the review of the generator is not buried under about 70 header edits.
- Write the header convention in one place, linked from the generated file's banner and from the hook's failure message, so a failing commit says what to write.
- Have the hook's failure message print the exact command that regenerates the file.
- Check the generator output against the old table before replacing it: list every script path and every concept the old rows name, so the "nothing is lost" item is a diff, not a read-through.
- Coordinate with #402 so only one issue edits `script_reference.md`.

### Actions
- [ ] "One line per script" and "nothing is lost" pull against each other. Decide where the long detail lives and say so in the convention.
- [ ] The header convention has to cover Python scripts, the extensionless `adapter` and `agent`, `lib/` and `tests/`, not only `.sh` files; test the generator against all of them before the hook goes in.
- [ ] Pick one explicit marker for "must be sourced" and enforce it in the hook.
- [ ] Split into two PRs (convention, generator and hook, then the header migration) so the review of the generator is not buried under about 70 header edits.
- [ ] Write the header convention in one place, linked from the generated file's banner and from the hook's failure message, so a failing commit says what to write.
- [ ] Have the hook's failure message print the exact command that regenerates the file.
- [ ] Check the generator output against the old table before replacing it: list every script path and every concept the old rows name, so the "nothing is lost" item is a diff, not a read-through.
- [ ] Coordinate with #402 so only one issue edits `script_reference.md`.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 10:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the actions are mechanism; none changes the scope the owner chose)
**After**: issue-actions
**Decision**: proceed

The actions go to plan-task as directions. On "one line versus nothing lost": the detail lives in each script's header comment, and the generated reference carries one line per script. The host told the owner this on 2026-12-07 ("The long explanations would stay in the script headers, where most of them are already"), and he chose this route. Two pull requests are accepted: the first holds the convention, generator and hook; the second migrates the headers (the first says Part of #711, the last Closes #711). Issue 402 does not touch script_reference.md.

## Plan Authored
**Status**: complete
**When**: 2026-12-07 15:20 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-711/plan.md` at `0e228320`

Two PRs. PR 1: a header convention (`# Summary:` and `# Sourced: yes` tags for shell, first docstring line for Python), a generator with `--write`/`--check`/`--lint`, a scoped `script-header-check` hook with a shrink-only pending list, tests, and the follow-on edits. PR 2: diff the old table against the headers, migrate about 80 headers, switch to the generated file.
