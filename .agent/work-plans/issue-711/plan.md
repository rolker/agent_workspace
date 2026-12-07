# Plan: Generate the script reference from script headers, with a hook that keeps it current

## Issue

https://github.com/rolker/agent_workspace/issues/711

## Context

`.agent/knowledge/script_reference.md` is a 66 KB hand-kept table (67 rows) that
drifts (11 scripts plus `lib/` missing) and repeats each script's header. The
owner chose to generate it. Host directions: the long detail stays in script
headers; the generated file is one line per script; two pull requests;
issue 402 does not touch the file but adds sit-rep and Decision register rows to
`principles_review_guide.md`, so this issue edits only the script row there.

Headers today have several shapes: `#!/bin/bash` + path line + prose, `#!/usr/bin/env bash`
+ `name -- text`, no header at all (`lib/git_helpers.sh` opens with a one-line
comment), Python module docstrings (`pr_start.py`, `identity_base.py`,
`lib/*.py`), and the extensionless `adapter` and `agent`.

## Approach

Part 1 merged as PR #712 (convention, generator with `--write`/`--check`/`--lint`/`--root`, `script_header_pending.txt` with 74 entries, the `script-header-check` hook, tests, follow-on edits). Part 2 is one PR (`Closes #711` in the PR body only; no closing keyword in any commit message). Every commit runs with `SKIP=validate-script-tests`, never `--no-verify`.

1. **F4-F7 fixes (one commit, with tests)** in `generate_script_reference.sh`, `tests/test_generate_script_reference.sh`, `script_header_convention.md`:
   - F4: the test helper `sgit` (line 349) and the generator's own git calls run with `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`, so a host's global config (hooks path, signing, `core.quotepath`) cannot change results. Test: a hostile `GIT_CONFIG_GLOBAL` for one case gives the same output.
   - F5: one wording for control characters in the file-name error (line ~399), the summary error (line ~416) and the convention (lines 20-21): "a control character (below 0x20, or 0x7f)", with the tab and newline-escape examples dropped from the messages; test expectations (lines 232-234) updated to match.
   - F6: refuse a summary that does not encode as UTF-8 (a lone surrogate from a Python docstring such as `"\ud800"`): try `summary.encode("utf-8")`, error "the summary is not valid UTF-8". Test with a `.py` docstring holding a lone surrogate; `--write` cannot crash on it.
   - F7: `--check` reads `script_reference.md` from the index (`git show :<path>`; the working file outside a git checkout), because the hook checks what is staged. Tests: a stale staged file with a matching working copy fails; the reverse passes.
2. **Verify, then migrate headers.** For each of the 74 pending entries: read the script, write `# Summary:` (one line) after the shebang and `# Sourced: yes` where the script is sourced (the old table's **(source)** is a cross-check, not the source of truth), and keep or move detail into the header prose. A scratchpad script (not committed) diffs each old row's backticked tokens, flags, issue numbers and exit codes against the new header and lists what the header lacks; that detail moves into the header prose (not wholesale, much already duplicates). Rows that are not one file (`agent start-task <N>`) go into the `agent` header's usage text. Commits grouped by area: worktree, project registration, review/progress, status/sitrep, hooks/checks, helpers (`_*.sh`) and `lib`, build/test/tests, identity/CLI (`adapter`, `agent`, detect, framework). Each entry leaves the pending list in the same commit as its header (the hook refuses a listed file that has a header); `--lint` runs after each batch.
3. **Switch.** Delete `script_header_pending.txt` and its code path in the generator (`read_pending`, the pending branches and messages), the pending cases in the generator tests and the pending mention in the convention; make the drift check unconditional; drop the pending list from the hook `files:` pattern; run `--write` to regenerate `script_reference.md`; confirm `--check` is clean, every old row's path is present, and the 11 missing scripts and `lib/` appear.
4. **`test_skill_paths.sh`** (lines 937-939): the assertion greps the header of `tests/run_script_tests.sh` for `the host runs no full pass of its own (owner, 2026-12-04, issue #696)` (and the negative check for the removed wording) instead of the reference. Run that suite and the generator suite.
5. **Docs.** `audit-workspace/SKILL.md` step 3 (lines 75-84): drop the pending-list paragraph, keep the `--check` run; `docs/design.md` rule row (line 211): drop the "Until issue 711 part 2" sentence, add a dated change-log line (ADR-0017); `knowledge/README.md` line 20: drop "Being moved to generation". Update this plan for any deviation.
6. **Verify**: `pre-commit run script-header-check --all-files`, the generator suite and `test_skill_paths.sh`, and `--check`; the full suite pass is left to CI (owner's note).

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/generate_script_reference.sh` | F4-F7 fixes; remove the pending-list code |
| `.agent/scripts/tests/test_generate_script_reference.sh` | F4-F7 tests; drop pending cases |
| `.agent/knowledge/script_header_convention.md` | Control-character wording (F5); drop pending mention |
| 74 files named in `script_header_pending.txt` | Add `Summary:` / `Sourced:` and moved detail |
| `.agent/scripts/script_header_pending.txt` | Deleted |
| `.agent/knowledge/script_reference.md` | Regenerated |
| `.pre-commit-config.yaml` | `files:` pattern drops the pending list |
| `.agent/scripts/tests/test_skill_paths.sh` | Assertion reads the `run_script_tests.sh` header |
| `.claude/skills/audit-workspace/SKILL.md`, `docs/design.md`, `.agent/knowledge/README.md` | Drop the "until part 2" text; change-log line |

## Prior Art

`check_agents_md_budget.sh` and its hook: the scoped `files:` pattern and the failure-message style. `generate_make_skills.sh`: the existing generated-file pattern in this repo. PEP 257 for Python docstring summaries. Considered and rejected: taking the first sentence of free prose (ambiguous on "e.g." and path lines, so the line and the header can disagree); detecting "(source)" from a "Source it" phrase (silent drop when the wording differs); a `make` target for the generator (adds a `/make_*` skill for little use; the hook prints the command).

## Serves

README goal "Quality of the work" (`README.md#quality-of-the-work`); design section `docs/design.md#rules` (a hook row is added there).

## Design Picture

No change to how the parts fit. The `docs/design.md#rules` script-header row loses its "until part 2" sentence and the change log gains one line.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | Hook scoped by `files:`; the check is a header scan, no network |
| Enforcement over documentation | A hook replaces "remember to add a row" |
| Only what's needed | One line per script; detail stays in the header; one explicit marker for each of summary and sourced |
| Don't leave a half-fix | Pending list with stale-entry failure so the split cannot leave the check silently loose; old table diffed, not read |
| Verify before claiming | Scope list taken from the directory; counts (67 rows) from the file |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0004/0005 | Yes | Layer-2 pre-commit hook, also run by `make lint` and CI |
| ADR-0017 | Yes | `docs/design.md` rule row and change-log line in PR 1 |
| ADR-0013 | No | No timeline shape change |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Script reference table | audit-workspace step 3, knowledge README line 20, design.md rule row, test_skill_paths.sh 937-939 | Yes (steps 4-5) |
| Deleting the pending list | Hook `files:` pattern, generator code, tests, convention | Yes (step 3) |
| A script header | Generated file | Yes: hook `--check`, `--write` regenerates |
| `AGENTS.md` line 198 | none (stays true; budget unaffected) | Yes |

## Open Questions

- None open. Part 1's two questions were settled by the merge.

## Estimated Scope

Single PR (`Closes #711` in the body): one F4-F7 commit, about 8 header commits over 74 files, one switch commit with the regenerated file, one test and docs commit.
