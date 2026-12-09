---
issue: 731
---

# Issue #731 — done-not-closed check: git grep refuses --end-of-options after -e on git 2.43 (Ubuntu 24.04)

## Implementation

Light-level trial (issue 544): one review, no plan.

**Done:** `argv_grep` in `.agent/background_checks/done_not_closed_lib/readonly_exec.py` now builds
`git grep --no-color --no-textconv -z -n -I -i -E -e <pattern> <default sha> --`, without
`--end-of-options`. Tried by hand on git 2.43.0: `--end-of-options` after `-e` is refused, before
`-e` the `-e` is refused; `-e <pattern> <sha>` and `-e <pattern> <sha> --` both search. The pattern
stays after `-e` (check_argv still refuses one starting with `-`), and the sha goes through `_sha`
(40 hex digits), so no model value reaches an option position. The module docstring's command table
says why grep has no `--end-of-options`. `test_argv_forms` now pins the new form (no
`--end-of-options`, ends `[sha, "--"]`, options before `-e`).

**Suites:** `test_done_not_closed_unit.sh` OK (119 tests; main fails 8 on this machine's git 2.43.0).
`run_script_tests.sh --files <both changed files>`: all 68 suites passed (scoped run, 68 of 76).

**Not checked:** a git newer than 2.43 (none on this machine), so the new form is not run on the
newer git the issue expects on pickerel. Not done: the issue's other two fix directions (a recorded
minimum git version, tests on the oldest supported git).

## Local Review
**Status**: complete
**When**: 2026-12-09 12:00 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #745 at `88407472`
**Depth**: Light (reason: 48 changed lines, 3 files, no override-trigger files)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.
