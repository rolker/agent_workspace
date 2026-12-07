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

Two PRs. PR 1 (`Part of #711`) is steps 1-6; PR 2 (`Closes #711`) is steps 7-9.

1. **Convention** — write `.agent/knowledge/script_header_convention.md`, the one place the rule lives, linked from the generated banner, the hook's failure message and `knowledge/README.md`. Rules:
   - Scope: every file directly in `.agent/scripts/` and in `.agent/scripts/lib/`, executable or not (`pr_start.py`, `lib/__init__.py`), except dot files, `*.pyc`, `__pycache__` and the pending list, plus `tests/run_script_tests.sh` and `tests/suites_for_files.sh`. Excluded: `tests/test_*` suites (the runner lists them), `tests/fixtures`, `tests/live`, `__pycache__`.
   - Shell and extensionless scripts (kind found by shebang): the first comment block after the shebang carries a line `# Summary: <one line, no wrapping>` and, for a file that must be sourced, a line `# Sourced: yes`. Everything else in the header is free prose and holds the long detail. The summary is that one line verbatim; there is no sentence splitting, so the header and the generated line cannot disagree.
   - Python: the first line of the cleaned module docstring (`inspect.cleandoc` semantics) is the summary (PEP 257). A Python file is never marked sourced (`lib/*.py` are imported).
   - `lib/git_helpers.sh` (has a `#!/bin/bash` shebang, sourced) follows the shell rule with `Sourced: yes`.
   - A file with no readable header, an empty or multi-line `Summary`, or a `Sourced` value other than `yes` is an error.
   - Sorted, deterministic output; a merge conflict in the generated file is resolved by re-running the generator.
2. **Generator** — `.agent/scripts/generate_script_reference.sh` (bash, with the parsing in one embedded `python3 -I` block, since Python docstrings need `ast`). `--write` rewrites `.agent/knowledge/script_reference.md`; `--check` exits non-zero on drift and prints the exact regenerate command; `--lint` only validates headers and lists each failing file with the convention link. Output: banner (generated, do not edit, command, convention link, `scripts/` symlink note), then `| path | summary |` rows with ` **(source)**` appended where `Sourced: yes`, sorted by path. `chmod +x` it.
3. **Pending list for the split** — because PR 1 does not migrate headers, add `.agent/scripts/script_header_pending.txt` (the scripts still without a header). The check fails for a missing header unless the file is listed, and fails for a listed file that has a header, does not exist, is out of scope or is listed twice, so the list can only shrink (a deletion-only commit runs neither `script-header-check` nor `validate-script-tests`, since pre-commit passes no deleted paths; the new suite's `--check` of the real tree catches a stale entry on the next commit that runs the suites, and CI's all-files run on `main` is the backstop). PR 2 empties it and deletes the file and its code path. PR 1 does not yet check drift of `script_reference.md` (the file is still hand-written); `--check` of drift turns on in PR 2 together with the switch.
4. **Hook** — `.pre-commit-config.yaml`: `script-header-check` (`bash .agent/scripts/generate_script_reference.sh --check`, `language: system`, `pass_filenames: false`), `files:` limited to files directly in `.agent/scripts/` and `lib/` (the generator and the pending list included), `tests/run_script_tests.sh`, `tests/suites_for_files.sh`, `script_reference.md`, the convention and the config, so ordinary commits do not pay (the `agents-md-line-budget` pattern). `make lint` and CI run it again (CI on `main` after the merge and daily, not on pull requests).
5. **Tests** — `.agent/scripts/tests/test_generate_script_reference.sh` (`chmod +x`), over a temp tree via a `--root <dir>` option: a good bash header, a `#!/usr/bin/env bash` header, an extensionless script, a Python docstring, a `lib/` file, the `Sourced: yes` marker (and `Sourced: maybe` refused), a header with no `Summary` (refused), a multi-line summary (refused), a pending-listed file (accepted) and a stale pending entry (refused), `--check` clean and drifted, output sorted and byte-identical on a second run, excluded paths absent. Run it plus `test_skill_paths.sh`.
6. **Follow-on edits** — `principles_review_guide.md` line 69: the script row reads "Give it a header per `script_header_convention.md` (the `script-header-check` hook enforces it); `Makefile` if it has a target" (this row only; no other edits there, to stay clear of #402); `.claude/skills/audit-workspace/SKILL.md` line 75 (drop the table-versus-scripts comparison) and line 158 (replace the `script_reference.md` example); `.agent/knowledge/README.md` line 20 ("generated from script headers; do not edit") plus a link to the convention; `docs/design.md` rule table (near line 210) gets a `script-header-check` row and a dated change-log line (ADR-0017); the old table's preamble gets a one-line note that a header, not a row, is now what a new script needs, until PR 2 replaces it.
7. **Diff the old table against the headers (PR 2)** — a scratchpad script (not committed) takes each old row, extracts its script path, every backticked token, flag (`--x`), issue number and exit code, and checks each against that script's header text. Output: a per-script list of old-row content missing from the header. Review the list; the rows are not copied wholesale (a large share duplicates headers already).
8. **Header migration (PR 2)** — for each script add `Summary:` (and `Sourced: yes` where the old row said **(source)**; the generator `--lint` cross-checks against the old table before it goes), and move the missing detail from step 7 into the header prose, in several commits grouped by area (worktree, project registration, review/progress, status/sitrep, hooks/checks, lib and Python, tests). Rows that are not one file (`agent start-task <N>`) go into the `agent` header's Usage text. Empty and delete the pending list.
9. **Switch (PR 2)** — run the generator `--write`; `script_reference.md` becomes generated. Change the `test_skill_paths.sh` assertion (lines 937-939) to grep the header of `tests/run_script_tests.sh` for the same text, then run that suite. Confirm `--check` is clean and that every old row's path appears in the new file (the missing 11 plus `lib/` now appear).

## Files to Change

| File | Change |
|------|--------|
| `.agent/knowledge/script_header_convention.md` | New: the convention (PR 1) |
| `.agent/scripts/generate_script_reference.sh` | New: generator, `--write`, `--check`, `--lint`, `--root` (PR 1) |
| `.agent/scripts/script_header_pending.txt` | New in PR 1, deleted in PR 2 |
| `.pre-commit-config.yaml` | `script-header-check` hook (PR 1) |
| `.agent/scripts/tests/test_generate_script_reference.sh` | New tests (PR 1) |
| `.agent/knowledge/principles_review_guide.md`, `.claude/skills/audit-workspace/SKILL.md`, `.agent/knowledge/README.md`, `docs/design.md` | Follow-on edits (PR 1) |
| about 80 files in `.agent/scripts/`, `lib/`, `tests/` (two) | Header migration (PR 2) |
| `.agent/knowledge/script_reference.md` | Regenerated (PR 2) |
| `.agent/scripts/tests/test_skill_paths.sh` | Assertion moves to the script header (PR 2) |

## Prior Art

`check_agents_md_budget.sh` and its hook: the scoped `files:` pattern and the failure-message style. `generate_make_skills.sh`: the existing generated-file pattern in this repo. PEP 257 for Python docstring summaries. Considered and rejected: taking the first sentence of free prose (ambiguous on "e.g." and path lines, so the line and the header can disagree); detecting "(source)" from a "Source it" phrase (silent drop when the wording differs); a `make` target for the generator (adds a `/make_*` skill for little use; the hook prints the command).

## Serves

README goal "Quality of the work" (`README.md#quality-of-the-work`); design section `docs/design.md#rules` (a hook row is added there).

## Design Picture

No change to how the parts fit. `docs/design.md#rules` gains one hook row and the change log one line, in PR 1.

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
| Script reference table | Consequences-map row, audit-workspace lines 75 and 158, knowledge README line 20, test_skill_paths.sh 937-939 | Yes (PR 1 and PR 2) |
| A script header | Generated file | Yes: hook `--check`, `--write` regenerates |
| `AGENTS.md` line 198 | none (stays true; budget unaffected) | Yes |
| Rows in principles_review_guide.md | #402 edits other rows there | Only the script row; rebase conflicts resolved by keeping both |

## Open Questions

- Summary shape: a `# Summary:` tag line (chosen) against taking the first prose sentence. The tag costs one added line per script; say if you want the prose rule instead.
- `tests/run_script_tests.sh` and `suites_for_files.sh` are in scope and the other `test_*` suites are not; the old table lists only the two. Confirm that boundary.

## Estimated Scope

Two PRs: PR 1 about 10 files; PR 2 about 80 headers plus the regenerated file.
