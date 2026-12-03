# Plan: review viewer: a test fails in a session with no local display (unsearchable notes folder exits 2, not 1)

## Issue

https://github.com/rolker/agent_workspace/issues/598

## Context

The failing test is caused by the Python version, not the display (Issue Review, 7a9bfa03).
From Python 3.14, pathlib's `is_dir()`, `exists()` and `is_file()` return `False` for a path
under a folder that may not be searched. Before 3.14 they raised `PermissionError`, which
`check_paths` turned into a `UsageError` (exit 1). On 3.14 `check_paths` finds nothing wrong,
`main()` goes on to the display, and `Tk()` on the unreachable `:0` exits 2. On a desktop
with a live `:0`, the same test would open a real window and hang until its 60 s timeout.
Checked here: on 3.14.4, `Path(locked/sub/n).is_dir()` and `.exists()` are `False`, and
`os.stat` raises errno 13.

## Approach

1. **A stat helper that does not swallow errors.** Add `_stat(path) -> Optional[os.stat_result]`
   to `review_viewer.py`. It calls `os.stat(path)`, returns `None` on `FileNotFoundError` or
   `NotADirectoryError` (the path is not there), and lets every other `OSError` through.
   This gives the same result on every Python version, because it does not depend on
   pathlib's list of ignored errors.
2. **`_check_paths` uses it.** `notes.is_dir()` and `wpath.is_dir()` become
   `st is not None and stat.S_ISDIR(st.st_mode)`. `check_paths` already turns an `OSError`
   into `UsageError("cannot check the --notes path ...")`, so an unsearchable folder exits 1
   before the display check.
3. **`_same_file` uses it.** Replace `a.exists() and b.exists() and os.path.samefile(a, b)`
   and the bare `except OSError: return False` with: stat both paths; if either is `None`,
   return `False`; otherwise compare `st_dev`/`st_ino` (the same test `samefile` makes). A
   `PermissionError` now reaches `check_paths` and is refused. Before, it was read as "not
   the same file" on every version.
4. **`read_text` uses it.** Its `is_file()` check would report an unsearchable draft or
   `--previous` file as "not found" on 3.14 (still exit 1, but the wrong reason). With the
   helper: `None` gives "not found", a non-regular file gives "not found" as now, and an
   `OSError` gives "cannot read ...". `Session`'s `self.snapshot.is_file()` sits beside the
   notes path, which `check_paths` has already checked, so it stays as it is.
5. **Tests in `test_review_viewer.py`.**
   - `CheckPathsTest.test_unsearchable_folder_refused`: a notes path under a mode-0 folder
     raises `UsageError` containing "cannot check the --notes path". Skipped for root and
     non-POSIX, like the CLI test. It fails on 3.14 without steps 1-3.
   - `CheckPathsTest.test_stat_error_refused_on_any_python`: patch `review_viewer.os.stat`
     to raise `PermissionError` for the notes path and expect the same `UsageError`. It runs
     as root too, and the result does not depend on how pathlib behaves.
   - `CheckPathsTest.test_same_file_permission_error_propagates`: `_same_file` with `os.stat`
     patched to raise `PermissionError` raises it instead of returning `False`.
   - A `read_text` test: a draft under a mode-0 folder gives "cannot read", not "not found".
   - The three CLI tests that pass `DISPLAY=:0` (`test_notes_on_the_draft_exits_1`,
     `test_symlink_loop_exits_1_one_line`, `test_unsearchable_notes_folder_exits_1_one_line`)
     pass `DISPLAY=:9999` instead, as `test_unreachable_display_exits_2` already does. Then a
     regression shows at once as exit 2, never as a window or a 60 s hang. Each also gets
     `skipIf(NATIVE_TK)`, because on macOS or Windows a regression there would open a window.
6. **Run and record.** Run `bash .agent/scripts/tests/test_review_viewer.sh` here on Python
   3.14.4, with `DISPLAY` set and with `DISPLAY`/`WAYLAND_DISPLAY` unset. Before the fix, run
   the new tests to show they fail. Python 3.10 is covered by CI: the `validate-scripts` lint
   job runs `make lint`, which runs this suite under `python-version: '3.10'`. This machine
   has no uv, pyenv or other interpreter (checked: `which uv pyenv python3.10` finds nothing),
   and none is installed for this. The PR names the interpreters each run used.
7. **Header check.** Read the exit-code paragraph in `review_viewer.py`'s docstring again. A
   "cannot check" refusal is already a usage error (exit 1). Reword it only if the fix
   changes what it says.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/review_viewer.py` | `_stat` helper; `_check_paths`, `_same_file` and `read_text` use it; add the `stat` import |
| `.agent/scripts/tests/test_review_viewer.py` | Four new tests; three CLI tests move to `DISPLAY=:9999` with `skipIf(NATIVE_TK)` |

## Prior Art

The test already does what the fix needs: `test_unreachable_display_exits_2` uses `:9999`
as a display that is sure to be unreachable. `_resolve` already deals with how pathlib differs
between versions (a symlink loop is `RuntimeError` up to 3.12). `os.path.samefile` compares
`st_dev`/`st_ino`, and step 3 makes the same comparison on stat results the code already has.
Not taken: `Path.stat()` with `try/except PermissionError` at each call site. One helper keeps
the "not there" and "cannot check" cases in one place.

## Serves

Quality of the work ("A safeguard has to earn its cost": a full pre-commit pass that always
fails on pickerel gets waved through) — `docs/design.md#review-loop-and-timeline`

## Design Picture

No change to the design picture. The viewer's checks, exit codes and place in the loop stay
as the script header and that section describe them.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Test what breaks | The unsearchable-folder `check_paths` test fails on 3.14 without the fix. The mocked-`stat` tests pin the behaviour on every version and for root |
| Verify before claiming | The PR gives the Python-version cause and names the interpreters actually run (3.14.4 here, 3.10 through CI) |
| Know whether it works | CI covers only 3.10 for this suite. Adding 3.14 to CI is a CI change, so it stays with the owner (see Open Questions) |
| A change includes its consequences | The exit-code header is read again in step 7, and the PR comments on #637 |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0009 (Python packages) | No | Standard library only; no interpreter installed |
| ADR-0013 (progress entries) | Yes | This plan's `## Plan Authored` entry |
| ADR-0017 (design document current) | No | No change to the design picture |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `check_paths` / `_same_file` / `read_text` | `review_viewer.py` exit-code header | Yes: read again, step 7 |
| Fix for #637's part 1 | PR body says `Part of #637`, not `Closes` | Yes |
| #637's scope | Comment narrowing it to the `test_plugin_manifest.sh` leak | No: left to the owner (Checkpoint) |

## Open Questions

- For the owner, not blocking: should CI also run the script suites on Python 3.14? That is a
  CI change (Ask First) and would be its own issue.
- Python 3.11-3.13 behaviour was not checked. The fix does not depend on it, because the
  helper never relies on pathlib's predicates.

## Estimated Scope

Single PR (one script, one test file).
