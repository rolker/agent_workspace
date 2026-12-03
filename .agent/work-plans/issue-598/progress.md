---
issue: 598
---

# Issue #598 — review viewer: a test fails in a session with no local display (unsearchable notes folder exits 2, not 1)

## Issue Review
**Status**: complete
**When**: 2026-12-03 16:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Issue**: #598

### Scope Assessment

**Well-scoped?** Yes — one script (`.agent/scripts/review_viewer.py`) and its test file; one PR. The cause is narrower than the title says, see below.
**Right repo?** Yes — workspace script and workspace test suite.
**Serves**: Quality of the work ("A safeguard has to earn its cost": a full pre-commit pass that always fails on pickerel makes the owner wave it through on every run) — `docs/design.md#review-loop-and-timeline`
**Design picture?** No change — the viewer's checks and exit codes stay as the script header describes them.
**Dependencies**: none blocking. Overlaps #637 (two suites fail on pickerel: this test, and a leak in `test_plugin_manifest.sh`): part 1 of #637 is this same failure; part 2 is unrelated.

**Cause, checked on pickerel today (Python 3.14.4, `DISPLAY=localhost:10.0`).** The display is not the cause; the Python version is. CI runs the lint job, which runs this suite, on Python 3.10.

- The test reproduces alone: `python3 -m unittest test_review_viewer.CliTest.test_unsearchable_notes_folder_exits_1_one_line` gives `2 != 1 ... couldn't connect to display ":0"`.
- A probe on 3.14.4 with a folder of mode 0: `Path(locked/sub/n.notes.md).resolve()` returns without error, and `is_dir()`, `exists()` and `is_file()` all return `False`, while `os.stat()` raises `PermissionError(13)`. So on 3.14, pathlib's predicates swallow the permission error and `check_paths` (`_check_paths`: `notes.is_dir()`, `wpath.is_dir()`, `_same_file` via `exists()`) finds nothing wrong. `main()` then goes on to the display check, and with `DISPLAY=:0` and no `:0` server, `Tk()` fails and the CLI exits 2.
- On 3.10 those predicates pass `PermissionError` on to the caller: pathlib's ignored-errno list then held only ENOENT, ENOTDIR, EBADF and ELOOP. This comes from the pathlib source; no 3.10 interpreter is installed here, so it was not run. `check_paths` turns the error into a `UsageError`, and the CLI exits 1. That would explain why CI passes.
- Consequence the issue does not name: on a desktop with Python 3.14 and a live `:0`, this test would not exit 2. It would open a real review window and wait until the test's 60-second `timeout`. So "passes on a desktop session" in the Acceptance is not true today either; the failure is "Python 3.14", not "no local display". Not checked: Python 3.11 to 3.13.
- The two neighbouring `DISPLAY=:0` tests pass for a reason that does not depend on the version: a notes path equal to the draft is caught by `samefile`, and a symlink loop is caught in `_resolve`. They still rely on `:0` failing whenever the check they test regresses.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Test what breaks | Action needed | The fix needs a test that fails without it on the Python that showed the bug (3.14): an unsearchable notes folder is refused with exit 1 on any Python version, with no display involved. |
| Verify before claiming | Watch | The issue reads the failure as display-dependent, and #637 repeats that. The fix's PR should state the Python-version cause and say which interpreters the suite was run on. |
| Know whether it works | Watch | CI checks only 3.10 for this suite, so a 3.14-only behaviour can come back without CI seeing it. Running the script suites under 3.14 in CI would be a CI change (Ask First). Raise it with the owner rather than putting it in this PR. |
| A change includes its consequences | OK | No documentation describes the check order, and the exit codes do not change. Read the header's exit-code text (`review_viewer.py` lines 55-62) again once the fix is in. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0009 (Python package management) | No | No new dependency. |
| ADR-0013 (progress.md entry types) | Yes (process) | This review is its `## Issue Review` entry. |
| ADR-0017 (design document is the current picture) | No | No change to the design picture. |

### Consequences

- #637: its part 1 is fixed by this issue; its part 2 (`test_plugin_manifest.sh` leak) remains. The PR for this issue should say `Part of #637`, not `Closes #637`.
- `.agent/scripts/review_viewer.py` header (exit codes): unchanged unless the refusal text changes.

### Recommendations

- Fix it in the script, not only in the test: make `check_paths` refuse a path it cannot check on every Python version, without relying on pathlib predicates (for example, `os.stat` on each written path and treat any error other than ENOENT/ENOTDIR as "cannot check"; the same in `_same_file`), so the CLI exits 1 for an unsearchable folder before it tries the display.
- In the three CLI tests that pass `DISPLAY=:0`, take away the chance of a real window: give them no `DISPLAY` and no `WAYLAND_DISPLAY`, or an unreachable one such as `:9999` as `test_unreachable_display_exits_2` already does. Then a regression shows as exit 2 at once on every machine, never as a window or a 60-second hang.
- Rewrite the Acceptance as: the suite passes under Python 3.10 and 3.14 (the interpreter on pickerel), with or without a display. Run it here with 3.14 and say in the PR which interpreters were run.
- Comment on #637 that its part 1 is the cause found here (Python 3.14 pathlib, not the display) and is handled by #598, so #637 narrows to the `test_plugin_manifest.sh` leak.
- Ask the owner whether CI should run the script test suites under 3.14 as well as 3.10. That is a CI change, so it needs his approval, and it would be a separate issue.

### Actions
- [ ] The fix needs a test that fails without it on the Python that showed the bug (3.14): an unsearchable notes folder is refused with exit 1 on any Python version, with no display involved.
- [ ] Fix it in the script, not only in the test: make `check_paths` refuse a path it cannot check on every Python version, without relying on pathlib predicates (for example, `os.stat` on each written path and treat any error other than ENOENT/ENOTDIR as "cannot check"; the same in `_same_file`), so the CLI exits 1 for an unsearchable folder before it tries the display.
- [ ] In the three CLI tests that pass `DISPLAY=:0`, take away the chance of a real window: give them no `DISPLAY` and no `WAYLAND_DISPLAY`, or an unreachable one such as `:9999` as `test_unreachable_display_exits_2` already does. Then a regression shows as exit 2 at once on every machine, never as a window or a 60-second hang.
- [ ] Rewrite the Acceptance as: the suite passes under Python 3.10 and 3.14 (the interpreter on pickerel), with or without a display. Run it here with 3.14 and say in the PR which interpreters were run.
- [ ] Comment on #637 that its part 1 is the cause found here (Python 3.14 pathlib, not the display) and is handled by #598, so #637 narrows to the `test_plugin_manifest.sh` leak.
- [ ] Ask the owner whether CI should run the script test suites under 3.14 as well as 3.10. That is a CI change, so it needs his approval, and it would be a separate issue.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 16:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review's recommendations are how the fix works, not its goal; the two outward actions are the owner's and do not block the plan)
**After**: issue-actions
**Decision**: proceed

Directions for the plan, from the Issue Review: fix review_viewer.py's check_paths and _same_file so a path they cannot check is refused on every Python version (not only the test); a test that fails on Python 3.14 without the fix; the three CLI tests that set DISPLAY=:0 use an unreachable display so a regression exits 2 at once instead of opening a window or hanging; acceptance: the suite passes on Python 3.10 and 3.14, with or without a display; the pull request says "Part of #637", not Closes, for that issue.
Left to the owner, not done: a comment on #637 narrowing it to the test_plugin_manifest.sh leak; whether CI should also run the script suites on Python 3.14 (a CI change, its own issue).

## Plan Authored
**Status**: complete
**When**: 2026-12-03 16:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-598/plan.md` at `2d84f8c0`

An `_stat` helper (os.stat; ENOENT/ENOTDIR mean "not there", any other OSError propagates) replaces pathlib's predicates in `_check_paths`, `_same_file` and `read_text`, so an unsearchable folder is refused with exit 1 before the display check on every Python version. New tests (one fails on 3.14 without the fix, mocked-stat ones run as any user); the three `DISPLAY=:0` CLI tests move to `:9999` with `skipIf(NATIVE_TK)`. 3.14.4 is run here; 3.10 is covered by CI's lint job (no other interpreter on this machine). Draft PR skipped: the host owns every push.
