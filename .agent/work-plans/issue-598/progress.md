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

## Plan Review
**Status**: complete
**When**: 2026-12-03 16:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #598 — review viewer: a test fails in a session with no local display (unsearchable notes folder exits 2, not 1)
**Plan**: `.agent/work-plans/issue-598/plan.md` at `2d84f8c0`
**Branch**: `feature/issue-598`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One script, one test file, one PR. |
| Issue alignment | Good | Covers every host direction in the Checkpoint: script fix in `check_paths`/`_same_file`, a test that fails on 3.14 without it, the three `DISPLAY=:0` CLI tests moved to `:9999`, `Part of #637`. The two outward actions (comment on #637, CI on 3.14) are left to the owner as the Checkpoint says. Serves: Quality of the work ("A safeguard has to earn its cost") — `docs/design.md#review-loop-and-timeline`; the goal is a section of `README.md#workspace-goals` (line 33) and the anchor exists (docs/design.md line 836). |
| File targeting | Good | `review_viewer.py` lines 623-678 hold every pathlib predicate the plan names; `Session`'s `snapshot.is_file()` and `NotesWriter`'s `exists()` act on paths `_check_paths` has already stat'ed (the snapshot and notes are both in `written`), so leaving them is right. |
| Consequences | Good | Exit-code header (lines 55-62) is re-read in step 7; it already says a usage error is exit 1. |
| Principle alignment | Needs work | Verify before claiming: the 3.10 coverage claim does not hold for a PR (finding 1). Test what breaks: met by the unsearchable-folder `check_paths` test. |
| ADR compliance | Good | ADR-0009 (no install), ADR-0013, ADR-0017 handled as the plan says. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle alignment / Verify before claiming]** (medium) — Step 6 and the self-check say Python 3.10 "is covered by CI: the `validate-scripts` lint job runs `make lint`". `.github/workflows/validate.yml` triggers only on `push` to `main`, a daily `schedule` and `workflow_dispatch`, with no `pull_request` trigger (`.pre-commit-config.yaml` lines 93-95: "not on pull requests (issue 550)"). So CI never runs this suite on 3.10 before the merge, and the Checkpoint's acceptance ("passes on 3.10 and 3.14") cannot be shown from the PR as planned. Resolution: once the host has pushed, run the workflow on the branch (`gh workflow run validate.yml --ref feature/issue-598`) and cite that run in the PR, or say plainly in the PR that 3.10 is checked only after the merge. The `_stat` logic itself does not depend on the version, so the risk is in the claim, not the code.
2. **[Issue alignment]** (low) — Step 3 makes `_same_file` let a `PermissionError` from the *input* path (draft or `--previous`) through, and `check_paths` reports it as "cannot check the --notes path ...". Case: an existing notes file and a `--previous` under an unsearchable folder. Today `_same_file` swallows that error and `read_text` reports "cannot read --previous file ...". With the plan it would name the wrong path. Still exit 1, but the message is misleading. Resolution: either word the `check_paths` refusal so it names the path whose stat failed (the `OSError`'s `filename`), or accept and note it. A CLI or `check_paths` test for this case would pin the chosen behaviour.
3. **[File targeting / tests]** (low) — `mock.patch("review_viewer.os.stat")` patches the global `os.stat`, because `review_viewer.os` is the `os` module itself. The two mocked tests need a `side_effect` that raises only for the target path and calls the real `os.stat` for all other paths. Otherwise `tempfile`/`TempDirTest` cleanup and pathlib calls inside the test also fail. Step 5 says "for the notes path" for one test but not for the `_same_file` one.

### Summary

The plan is sound: it fixes the cause in the script on every Python version, uses the existing `:9999` pattern for the CLI tests and stays to two files. The one claim to correct is that CI checks 3.10 on the PR; it does not. The two low items can be handled during implementation.

### Recommended Actions

- [ ] Show a pre-merge 3.10 run (workflow_dispatch on the branch after the host pushes), or state in the PR that 3.10 is checked only after the merge; fix the plan's wording in either case.
- [ ] Decide how `check_paths` reports a stat error on the draft or `--previous` path (name the failing path, or accept the "--notes path" wording) and pin it with a test.
- [ ] Make the mocked `os.stat` in the new tests raise only for the target path and delegate to the real `os.stat` otherwise.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 16:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review ready; its three findings are directions for the implementation, none changes the goal)
**After**: plan
**Decision**: proceed

Directions for the implementation, from the Plan Review at c6b06af7:
1. Python 3.10: CI has no pull-request trigger, so 3.10 is not shown before the merge by CI alone. After the push the host dispatches validate.yml on feature/issue-598 and cites that run in the pull request; if it cannot run, the pull request says 3.10 is checked only after the merge. The implementation does not claim 3.10 passed.
2. A permission error names the path that failed (not always --notes), pinned by a test, including the case of an existing notes file with --previous under an unsearchable folder.
3. Mocked os.stat raises only for the target path and calls the real os.stat for everything else, in both mocked tests.

## Implementation
**Status**: complete
**When**: 2026-12-03 16:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-598 at `dd285f6b`

- `dd285f6b` `review_viewer.py`: `_stat` helper (os.stat; FileNotFoundError/NotADirectoryError give None, any other OSError is raised) and `_is_dir`; `_check_paths`, `_same_file` (compares st_dev/st_ino, no longer swallows OSError) and `read_text` use it. `check_paths` names the path that failed through `_failed_path` (the exception's `filename`): "cannot check the draft ...", "cannot check the --previous file ...", otherwise "cannot check the --notes path ...". Exit-code header lists "a given path that cannot be checked" among the usage errors (step 7). `test_review_viewer.py`: nine new tests (CheckPathsTest: unsearchable folder, stat error on notes, `_same_file` propagation, stat error on --previous and on the draft with an existing notes file, --previous under an unsearchable folder; SessionTest: `read_text` under an unsearchable folder and with a mocked stat error; CliTest: existing notes file with --previous under an unsearchable folder exits 1 naming it). The three `DISPLAY=:0` CLI tests use `:9999` and `skipIf(NATIVE_TK)`.
- Checkpoint directions applied: (2) the failing path is named, pinned by the CheckPathsTest and CliTest --previous/draft tests; (3) `stat_denied_for` raises only for the target path and calls the real os.stat otherwise, used by all mocked tests; (1) no Python 3.10 claim: only 3.14.4 was run here, no interpreter installed.
- Departure from the plan: `test_stat_error_names_the_draft` uses an existing notes file, because `_same_file` stops at a missing notes file and never stats the draft (the draft is then refused by `read_text` as "cannot read draft").
- Without the fix (script at HEAD, new tests in place), on 3.14.4: 10 failures, all nine new tests plus `test_unsearchable_notes_folder_exits_1_one_line` ("2 != 1 ... couldn't connect to display \":9999\"", at once, no window or hang). The mocked tests fail there too ("UsageError not raised", "PermissionError not raised", "draft not found").
- Tests (Python 3.14.4): `bash .agent/scripts/tests/test_review_viewer.sh` with DISPLAY=localhost:10.0: "Ran 99 tests ... OK (skipped=1)"; with DISPLAY and WAYLAND_DISPLAY unset: "Ran 99 tests ... OK (skipped=1)" (the skip is the xvfb window smoke test: xvfb-run not installed). `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: "test_script_tests_hook_scope: 419 passed, 0 failed". `test_skill_paths.sh` not run: no text under .claude/skills/ or .agent/knowledge/ changed. Python 3.10 not run. The full pre-commit pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 16:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-598 at `67822147`
**Base**: main
**Depth**: Deep (reason: 462 changed lines, over the 200 threshold; about 200 of them code and tests, the rest plan and progress)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Specialists: static analysis (pre-commit black, flake8, pylint on both changed .py files: passed); governance (no ADR or doc consequence missed; exit-code header updated); plan drift (nine tests instead of four and `_failed_path`, both from the plan-review checkpoint; `_same_file` stops at a missing written path instead of statting both, see finding 1); Claude adversarial (no must-fix; probed loops, ENAMETOOLONG, relative symlinks, Windows); gemini (complete); codex (complete). Tests run on Python 3.14.4: `bash .agent/scripts/tests/test_review_viewer.sh` with DISPLAY set and with DISPLAY/WAYLAND_DISPLAY unset, both "Ran 99 tests ... OK (skipped=1)". Python 3.10 not run.

Not taken: gemini and codex both rated finding 1 must-fix. It is a suggestion here: when the notes path does not exist it cannot overwrite an input, and an unsearchable draft or --previous is still refused before the display, by `read_text` in the same `Session` constructor ("cannot read draft/--previous file ...: [Errno 13]", exit 1; the adversarial reviewer ran this). Codex's `--notes /root/../tmp/x` finding is not taken: `main()` uses the resolved path everywhere, that path can be checked and written, and the behaviour is the same on every Python version.

### Findings
- [x] (suggestion) `_same_file` returns at a missing written path without statting the input, a departure from plan step 3; stat both or record the departure, and add a check_paths test with no notes file and an unsearchable --previous/draft to pin which message wins (gemini, codex) — `.agent/scripts/review_viewer.py:650`
- [x] (suggestion) `_failed_path` guesses the role from `exc.filename`: a defaulted notes path (`<draft>.notes.md`, no `--notes` given) under an unsearchable draft folder is reported as "cannot check the --notes path", and a filename-less error falls back to --notes; say "notes path" or carry the role from the failing check (adversarial, gemini, codex) — `.agent/scripts/review_viewer.py:681`

## Checkpoint
**Status**: complete
**When**: 2026-12-03 16:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two suggestions, one of them raised as must-fix by both outside reviewers; both small, cheaper fixed before the push than after it)
**After**: publish
**Decision**: address

Boxes of the Local Review (Pre-Push) at 8baaae9c: review_viewer.py:650, _same_file returns early when the notes path is missing (stat both paths as plan step 3 says, with a no-notes-file test pinning which message wins); review_viewer.py:681, _failed_path names "--notes" when the flag was not given or the error has no filename (carry the role from the check that failed).

## Implementation
**Status**: complete
**When**: 2026-12-03 16:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a16d133b18c6a09b4, resume 1 of 3)

**Branch**: feature/issue-598 at `425cc58e`
**Addressed**: Local Review (Pre-Push) at `67822147` (2026-12-03 16:28 -05:00)
**Commits**: 6947e653, 425cc58e

### Actions
- [x] `_same_file` stats both paths before deciding, as plan step 3 says, so with no notes file an input that cannot be checked is refused by check_paths naming it ("cannot check the --previous file ..." / "cannot check the draft ..."), before read_text's "cannot read". Test `test_no_notes_file_and_unchecked_input_names_the_input` pins that message; it failed on the previous code ("UsageError not raised") (6947e653) — `.agent/scripts/review_viewer.py:650`
- [x] The role comes from the check that failed: `_failed_path` removed; `_stat_as`/`_resolve_as` refuse naming the role their caller passes (draft, --previous file, notes .prev file, .reviewed snapshot, notes path); `_check_paths` folded into `check_paths`, which takes `notes_what` ("--notes path" by default, "notes path" when main defaulted it; passed through `Session`). `_same_file` now takes the two roles. Tests: `test_error_without_a_file_name_names_the_role`, `test_default_notes_path_is_not_called_the_flag`, `test_default_notes_path_named_without_the_flag` (main in-process, runs as root), `test_draft_in_unsearchable_folder_names_the_notes_path` (CLI, non-root); all four failed on the previous code, as did the renamed `test_same_file_refuses_a_path_it_cannot_check` (TypeError on the new signature). The test module passed 1000 lines: `too-many-lines` disabled at module level, as review_viewer.py does (425cc58e) — `.agent/scripts/review_viewer.py:681`

### Tests (Python 3.14.4)
- `bash .agent/scripts/tests/test_review_viewer.sh`, DISPLAY=localhost:10.0: "Ran 104 tests ... OK (skipped=1)"; with DISPLAY and WAYLAND_DISPLAY unset: "Ran 104 tests ... OK (skipped=1)" (skip: xvfb-run not installed).
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: "test_script_tests_hook_scope: 419 passed, 0 failed".
- Python 3.10 not run. The full pre-commit pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 16:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ace7f2c4729ff8c0e, resume 1 of 3)
**Verdict**: changes-requested

**Branch**: feature/issue-598 at `e7d45971`
**Base**: main
**Depth**: Deep (reason: whole-branch diff over 200 changed lines; fix-round rule, scope the fix diff 67822147..e7d45971 and its effect on the whole change)
**Must-fix**: 2 | **Suggestions**: 1
**Round**: 2 | **Ship**: continue — round 2: must-fix rising (0 -> 2). Both must-fix are precise and mechanical, introduced by the fix round itself.

The two round 1 boxes are addressed: `_same_file` stats both paths (pinned by `test_no_notes_file_and_unchecked_input_names_the_input`), and the role comes from the failing check (`_stat_as`/`_resolve_as`, `notes_what`). Specialists: static analysis (pre-commit black, flake8, pylint and the scripts tests hook on both .py files: passed); governance (no ADR or doc consequence missed); plan drift (`_check_paths`/`_failed_path` folded into `check_paths` with per-call-site roles; follows the round 1 checkpoint); Claude adversarial (two must-fix, both below); gemini (complete); codex (complete). Tests on Python 3.14.4: `bash .agent/scripts/tests/test_review_viewer.sh` with DISPLAY set and with DISPLAY/WAYLAND_DISPLAY unset, both "Ran 104 tests ... OK (skipped=1)". Python 3.10 not run.

Not taken: codex's newline-in-path must-fix (every UsageError in the script already puts the path in verbatim; this change did not introduce it, and it would be its own change across all messages); codex's "stat before the resolved-equal shortcut" (equal resolved paths are refused as an overwrite, exit 1, which is the real problem); gemini's `_resolve_as` vs `_resolve` duplication (they name different message shapes for main and check_paths; small).

### Findings
- [x] (must-fix) `test_default_notes_path_named_without_the_flag` calls `rv.main()` in-process with the real environment: a regression reaches `Tk()` on the live display and hangs instead of failing. On macOS the temp dir is under a symlink (`/var` -> `/private/var`), so `stat_denied_for(notes)` misses the resolved path and the test opens a real window even without a regression. Patch `rv.check_display` to return a reason (a regression then returns 2 at once) and take the notes path from `draft.resolve()` (adversarial, gemini) — `.agent/scripts/tests/test_review_viewer.py:765`
- [x] (must-fix) "--notes names a folder, not a file" ignores `notes_what`, so a defaulted `<draft>.notes.md` folder still names a flag the user never typed, against the fix's own claim; use `notes_what` and add a test for the defaulted case (adversarial, gemini, codex) — `.agent/scripts/review_viewer.py:693`
- [x] (suggestion) The overwrite refusal ends "choose another --notes path" when --notes was not given; word it as advice that fits both cases, e.g. "pass --notes with another path" (adversarial) — `.agent/scripts/review_viewer.py:712`

## Implementation
**Status**: complete
**When**: 2026-12-03 16:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a16d133b18c6a09b4, resume 2 of 3)

**Branch**: feature/issue-598 at `f774c40c`
**Addressed**: Local Review (Pre-Push) at `e7d45971` (2026-12-03 16:40 -05:00)
**Commits**: 44839366, 430549f2, f774c40c

### Actions
- [x] (must-fix) A `run_main` helper in CliTest patches `rv.check_display` to return a reason, so an in-process `main()` that gets past the path checks returns 2 at once and never reaches `Tk()`; the notes path is built from `draft.resolve()`, as `main()` does (macOS /var -> /private/var). Checked: with `check_paths` stubbed out, the test fails at once with "2 != 1 : review_viewer: no display (test)" (44839366) — `.agent/scripts/tests/test_review_viewer.py:765`
- [x] (must-fix) The folder refusal is "the <notes_what> is a folder, not a file": "the --notes path ..." or "the notes path ...". New `test_default_notes_folder_named_without_the_flag` (main in-process, no --notes, `<draft>.notes.md` a folder) failed before the fix ("--notes names a folder ..."); `test_folders_refused` takes the new wording (430549f2) — `.agent/scripts/review_viewer.py:693`
- [x] (suggestion) The overwrite refusal ends "pass --notes with another path". `test_notes_is_the_draft` checks the advice; new `test_default_notes_on_previous_advises_passing_notes` (defaulted notes path would overwrite --previous); both failed before the fix (f774c40c) — `.agent/scripts/review_viewer.py:712`

### Tests (Python 3.14.4)
- `bash .agent/scripts/tests/test_review_viewer.sh`, DISPLAY=localhost:10.0: "Ran 106 tests ... OK (skipped=1)"; with DISPLAY and WAYLAND_DISPLAY unset: "Ran 106 tests ... OK (skipped=1)" (skip: xvfb-run not installed).
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: "test_script_tests_hook_scope: 419 passed, 0 failed".
- Python 3.10 not run. The full pre-commit pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 16:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ace7f2c4729ff8c0e, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-598 at `41964ff0`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: the round 2 findings and the fix diff e7d45971..41964ff0. Cross-model: skipped (round-3 convergence check, per handoff). All three round 2 boxes are fixed as asked: `run_main` patches `rv.check_display`, so an in-process `main()` that gets past the path checks returns 2 at once, and the notes path comes from `draft.resolve()`; it is the only in-process `rv.main(` call in the test file (grep). The folder refusal uses `notes_what`, and the overwrite advice is "pass --notes with another path", each pinned by a test. No other text in the repository quotes the old messages (grep outside work-plans). Static analysis: pre-commit black, flake8, pylint on both .py files passed. Tests on Python 3.14.4: `bash .agent/scripts/tests/test_review_viewer.sh` with DISPLAY set and with DISPLAY/WAYLAND_DISPLAY unset, both "Ran 106 tests ... OK (skipped=1)". Python 3.10 not run.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 16:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved with no findings; the full pass's one failure is a timing test outside this change that passes on its own)
**After**: publish
**Decision**: publish

Full pass on 31c7f149cbcff9c8e80fad05953b83e535d7ef00 (contains main): 57 of 58 script suites passed; test_background_checks.sh failed one timing case ("long: cut by the run limit") while another full pass ran beside it. This branch changes only review_viewer.py and its test. Rerun alone on this branch: 221 passed, 0 failed; on main: 221 passed. test_review_viewer.sh passed in the full pass.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 17:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #686 at `68b66e1`
**Sources**: 3 (Local Review (Pre-Push) @ `41964ff0` (covers 68b66e1 via bookkeeping: 31c7f149 and 68b66e1a touch only progress.md), PR conversation comment, CI rollup)
**Cross-source confirmations**: 0
**CI**: all-pass

The pull request has no reviews and no inline comments; no Copilot review was requested. Round 3's pre-push review approved with no findings, and `review_progress.sh sources` returned no open local findings and no dropped entries. The one conversation comment (the host's note) records a hand-started validate.yml run, 47212134029, on head 68b66e1a: all five check-runs on the head concluded success (Lint (pre-commit), Validate Documentation, Validate Adapter Contract, repos-manifest tests on Python 3.10 and 3.14). The Lint job sets up Python 3.10 and runs `make lint` (pre-commit on all files), so the script-suite hook ran on 3.10; its log does not name test_review_viewer.sh, as the comment says. Informational, no action. This root's ci_wait is `never`; CI has no pull-request trigger, and the value above is what the fetch showed on the head.

### Findings
None.

### False positives
None.

## Local Review
**Status**: complete
**When**: 2026-12-03 18:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #686 at `a4f8c169`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2

### Findings
- [ ] (suggestion) A non-strict `resolve()` collapses `..` past a folder that may not be searched (`/root/../tmp/x.md` becomes `/tmp/x.md` on 3.14.4, while `os.stat` on the given path is refused), so the CLI accepts a path that 3.10 refuses. Benign, because all I/O uses the resolved path, and the order predates this PR. Codex rated it must-fix; downgraded by the lead after reproducing it. Fix: check the given spelling before resolving, and add a CLI test for the `..` case. — `.agent/scripts/review_viewer.py:1189-1192`
- [ ] (suggestion) A draft inside a folder that may not be searched is reported as a failure to check the derived notes path, because `check_paths` stats the notes path first. Check the draft first so the message names the argument to fix. — `.agent/scripts/review_viewer.py:691`

## Integrated Review
**Status**: complete
**When**: 2026-12-03 18:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #686 at `fb8043ef`
**Sources**: 3 (Local Review @ `a4f8c169` (covers fb8043ef via bookkeeping: fb8043ef touches only progress.md), PR conversation comment, CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The pull request still has no reviews and no inline comments; no Copilot review was requested. The pushed head a4f8c169 has no check-runs (CI has no pull-request trigger); the hand-started validate run 47212134029 passed all five checks at 68b66e1a, and every commit since touches only progress.md. Recorded as none because nothing ran on this head; ci_wait is `never`.

The cold read's first suggestion was checked against CPython 3.10.14's own source (Lib/pathlib.py `resolve` and Lib/posixpath.py `_joinrealpath`, fetched with gh api): non-strict `resolve()` on 3.10 calls `realpath`, which pops `..` lexically, treats an lstat error as "not a link", and swallows every stat error except ELOOP. So `/root/../tmp/x.md` becomes `/tmp/x.md` on 3.10 exactly as on 3.14.4 (reproduced here), and the checks then stat the resolved path on both. It is not a 3.10-versus-3.14 divergence and not what issue 598 is about.

### Findings
- [x] (suggestion, Local Review @ `a4f8c169` (covers fb8043ef via bookkeeping)) A draft inside a folder that may not be searched is refused (exit 1) with "cannot check the notes path <draft>.notes.md", naming the derived path the owner never typed, because `check_paths` stats the notes path before the draft. Stat the draft (and the --previous file) first in `check_paths`, so the message names the draft; add a test that a draft under an unsearchable folder with no --notes gives "cannot check the draft". Use the existing patched-`os.stat` style, no permission changes. — `.agent/scripts/review_viewer.py`

### False positives
- (Local Review @ `a4f8c169`) Non-strict `resolve()` in `main()` collapses `..` past an unsearchable folder, so "the CLI accepts a path that 3.10 refuses" — 3.10 does the same: its `Path.resolve()` uses non-strict `realpath`, which collapses `..` lexically and ignores the lstat/stat errors, so both versions resolve `/root/../tmp/x.md` to `/tmp/x.md` and accept it. The order predates this PR and is version-independent, so it is outside issue 598. No wrong file can be written: every read and write uses the resolved path, and `check_paths` stats each of those paths, so an unreadable or unsearchable resolved target is still refused.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 18:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one valid suggestion in scope: the refusal names the derived notes path instead of the draft the user typed; small fix with a test)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-03 18:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #686 at `652b1c23`
**Addressed**: Integrated Review at `fb8043ef` (2026-12-03 18:32 -05:00)
**Commits**: 652b1c23

### Actions
- [x] `check_paths` now stats the draft and the `--previous` file before the notes path, so a draft in a folder that may not be searched is refused with "cannot check the draft <draft>", not the derived notes path. Tests: a new `stat_denied_under(folder)` helper patches `os.stat` (no mode change); `CliTest.test_draft_in_unsearchable_folder_names_the_draft` (in-process `main`, no --notes) replaces the chmod-based test that asserted the old message, and `CheckPathsTest.test_no_notes_file_and_unchecked_input_names_the_input` gains the case where the notes path and an input both cannot be checked (draft and --previous). Both fail on the old code (2 failures) and pass on the new. — `.agent/scripts/review_viewer.py:690`

### Checks
- `bash .agent/scripts/tests/test_review_viewer.sh` with DISPLAY=localhost:10.0: `Ran 106 tests`, `OK (skipped=1)` (xvfb-run not installed)
- same with DISPLAY and WAYLAND_DISPLAY unset: `Ran 106 tests`, `OK (skipped=1)`
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: `test_script_tests_hook_scope: 419 passed, 0 failed`
- Commits made with `SKIP=validate-script-tests`; the full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 18:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ace7f2c4729ff8c0e, resume 3 of 3)
**Verdict**: approved

**PR**: #686 at `e3c79207`
**Depth**: Deep (reason: whole-PR diff over 200 changed lines; narrow re-review of a4f8c169..e3c79207 per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the fix 652b1c23 and its effect on the change. Cross-model: skipped (the cold read already ran, per handoff). check_paths now stats the draft and --previous first, so a draft in a folder that may not be searched is named instead of the notes path derived from it. A missing input still returns None there and is reported by read_text as "not found", as before. The removed real-chmod CLI test for the draft case is replaced by an in-process main() test through run_main (check_display patched, so a regression returns 2 at once) with a mocked stat under the folder, built from self.dir.resolve(); the subprocess tests with a real mode-0 folder for the notes path and --previous are unchanged. The PR body's description of the messages still holds. No chmod was run. Static analysis: pre-commit black, flake8, pylint on both .py files passed. Tests on Python 3.14.4: bash .agent/scripts/tests/test_review_viewer.sh with DISPLAY set and with DISPLAY/WAYLAND_DISPLAY unset, both "Ran 106 tests ... OK (skipped=1)".

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 18:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #686 at `9ecb4c4a`
**Sources**: 3 (Local Review @ `e3c79207` (covers 9ecb4c4a via bookkeeping: 9ecb4c4a touches only progress.md), PR conversation comment, CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews and no inline comments; no Copilot review was requested. Its one conversation comment is the owner's note that the hand-started validate run 47212134029 passed at 68b66e1a on Python 3.10 (CI has no pull-request trigger); it asks for nothing. The fetch shows no check-runs on the pushed head 9ecb4c4a and printed no fetch warning, so CI is recorded as none; ci_wait is `never`.

The one open box of the Integrated Review at fb8043ef (the draft in an unsearchable folder was reported through its derived notes path) was fixed in 652b1c23 and the PR-mode Local Review at e3c79207 approved the fix with no findings. The sources helper returns no open local findings at this head; the only dropped entry is the stale Local Review at a4f8c169, whose two suggestions were ruled on at fb8043ef (one fixed, one dismissed as a false positive).

### Findings
None.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 20:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner chose "Merge (Recommended)" for PR #686.
