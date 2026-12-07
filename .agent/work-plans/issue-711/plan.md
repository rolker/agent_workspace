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

Part 1 merged as PR #712 (convention, generator with `--write`/`--check`/`--lint`/`--root`, `script_header_pending.txt` with 75 entries, the `script-header-check` hook, tests, follow-on edits). Part 2 is one PR (`Closes #711` in the PR body only; no closing keyword in any commit message). Every commit runs with `SKIP=validate-script-tests`, never `--no-verify`.

1. **F4-F7 fixes (one commit, with tests)** in `generate_script_reference.sh`, `tests/test_generate_script_reference.sh`, `script_header_convention.md`:
   - F4: the test helper `sgit` (line 349) only, as the owner deferred it: it runs with `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`. The generator's own git calls stay as they are (it already strips `GIT_*` via `GIT_ENV`, its calls are read-only with `-z`, and a global `safe.directory` must stay readable to it). Test: one sandbox-commit case runs with a `GIT_CONFIG_GLOBAL` file setting `core.hooksPath=/nonexistent` and `commit.gpgsign=true`; it fails without the fix. (Implemented through `HOME` and `XDG_CONFIG_HOME` holding that config, since `sgit` unsets every `GIT_*` variable, a `GIT_CONFIG_GLOBAL` set by the test would never reach it.)
   - F5: one wording for control characters in the file-name error (line ~399), the summary error (line ~416) and the convention (lines 20-21): "a control character (below 0x20, or 0x7f)", with the tab and newline-escape examples dropped from the messages; test expectations (lines 232-234) updated to match.
   - F6: refuse a summary that does not encode as UTF-8 (a lone surrogate from a Python docstring such as `"\ud800"`): try `summary.encode("utf-8")`, error "the summary is not valid UTF-8". Test with a `.py` docstring holding a lone surrogate; `--write` cannot crash on it.
   - F7: `--check` reads `script_reference.md` from the index (`git show :<path>`; the working file outside a git checkout), because the hook checks what is staged. Tests: a stale staged file with a matching working copy fails; the reverse passes.
2. **Verify, then migrate headers.** For each of the 75 pending entries (count taken from the file): read the script, write `# Summary:` (one line) after the shebang and `# Sourced: yes` where the script is sourced (the old table's **(source)** is a cross-check, not the source of truth), and keep or move detail into the header prose. A scratch diff script (kept in `.agent/scratchpad/`, committed with each batch together with its per-batch output, so a fresh agent can resume) diffs each old row's backticked tokens, flags, issue numbers and exit codes against the new header and lists what the header lacks; that detail moves into the header prose (not wholesale, much already duplicates). Rows that are not one file (`agent start-task <N>`) go into the `agent` header's usage text. Commit each area batch once verified, then record a checkpoint: worktree, project registration, review/progress, status/sitrep, hooks/checks, helpers (`_*.sh`) and `lib`, build/test/tests, identity/CLI (`adapter`, `agent`, detect, framework). Each entry leaves the pending list in the same commit as its header (the hook refuses a listed file that has a header); `--lint` runs after each batch.
   - **`--help` prints the header.** 13 pending scripts print their own header, and moved detail must not break the end marker. After each batch, run `--help` of every script in it and compare with the old output. Scripts printing `sed -n '2,/^set -u.../p'` (the new `# Summary:`/`# Sourced:` lines will show in help; accepted deliberately, end line kept): `skill_prefix.sh`, `register_session_root.sh`, `sitrep_root.sh`, `session_root.sh`, `user_tier_install.sh`, `agent_status.sh`. Scripts printing from `# Usage:` to a named end line (keep that line intact, put moved detail before it or after it outside the range): `register_project.sh` (`# Registering, in order`), `background_checks_timer.sh` (`# The units:`), `project_setting.sh` (`# Records keys`), `registration_verify.sh` (`# Checks,`), `background_checks.sh` (`# run:`), `project_integration_audit.sh` (`# Severity:`). `dashboard.sh` prints until `# Note: do not use`. That is 13 scripts (6 + 6 + `dashboard.sh`); the implementer re-checks each end line against the script's `--help` code, and re-derives the list by `grep -l -e '--help'` over each batch in case one was missed. `generate_script_reference.sh` itself prints lines 12-21 by number (line 43); step 3 edits that header, so its range is re-aimed in the same commit and its `--help` checked.
3. **Switch (one commit, only after all batches land).** Delete `script_header_pending.txt`, remove its code path in the generator (`read_pending`, the pending branches and messages, header lines 10-31 and the usage text), the pending cases in the generator tests and the pending mention in the convention, make the drift check unconditional, and run `--write` to regenerate `script_reference.md`, all together so the check is never half on. (Implemented with the last header, `framework_config.sh`, added with the owner's yes, in the same commit: the generator refuses a pending list that names no file, so the last entry and the list leave together.) The hook's `files:` pattern needs no edit (`\.agent/scripts/[^/]+` already covers the list); its comment at `.pre-commit-config.yaml` lines 83-84 drops "the pending list". (Changed after the round 1 pre-push review: the hook is `always_run: true` and has no `files:` filter. pre-commit passes no deleted paths, so with a `files:` filter a commit that only deletes a script ran no check and left its row in the reference; `validate.yml` does not run on pull requests to catch it. The check takes about 0.1 s. A test pins `always_run` in the config and one refuses a deletion-only commit in a sandbox.) Confirm `--check` is clean, every old row's path is present, and the 11 missing scripts and `lib/` appear.
4. **`test_skill_paths.sh`** (lines 937-939): the assertion greps the header of `tests/run_script_tests.sh` for `the host runs no full pass of its own (owner, 2026-12-04, issue #696)` (and the negative check for the removed wording) instead of the reference. Run that suite and the generator suite.
5. **Docs.** `audit-workspace/SKILL.md` step 3 (lines 75-84): drop the pending-list paragraph, keep the `--check` run; `docs/design.md` rule row (line 211): drop "its pending list" from the trigger list and the "Until issue 711 part 2" sentence, add a dated change-log line (ADR-0017); `knowledge/README.md` line 20: drop "Being moved to generation". Update this plan for any deviation.
6. **Verify.** In the implement pass only the generator suite and `test_skill_paths.sh` run (plus `pre-commit run script-header-check --all-files` and `--check`); `suites_for_files.sh` over these files returns ALL, and `validate.yml` runs on push to main, nightly and `workflow_dispatch`, never on pull requests. So the host runs `gh workflow run validate.yml --ref feature/issue-711` after pushing and reports the result before the merge question (a host decision, listed for the owner's veto). The hand-back says the other suites ran only there.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/generate_script_reference.sh` | F5-F7 fixes; remove the pending-list code; header and usage text; `--help` line range |
| `.agent/scripts/tests/test_generate_script_reference.sh` | F4-F7 tests; drop pending cases |
| `.agent/knowledge/script_header_convention.md` | Control-character wording (F5); drop pending mention |
| 75 files named in `script_header_pending.txt`; `.agent/scratchpad/` scratch diff and per-batch output | Add `Summary:` / `Sourced:` and moved detail |
| `.agent/scripts/script_header_pending.txt` | Deleted |
| `.agent/knowledge/script_reference.md` | Regenerated |
| `.pre-commit-config.yaml` | Comment at lines 83-84 drops "the pending list" (no `files:` edit) |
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

Single PR (`Closes #711` in the body): one F4-F7 commit, about 8 header commits over 75 files, one switch commit with the regenerated file, one test and docs commit.
