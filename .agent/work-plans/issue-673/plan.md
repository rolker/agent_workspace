# Plan: repos-manifest: a --version flag, and vcs found next to the tool when it is not on PATH

## Issue

https://github.com/rolker/agent_workspace/issues/673

## Context

Two changes in `tools/repos-manifest/` before the spin-out (#674). `cli.py` has no `--version`, and `__init__.py:8` holds a second hard-coded `__version__ = "0.1.0"` next to `pyproject.toml`'s version. `sync.require_tools` finds `vcs` with `shutil.which("vcs")` (PATH only) and `sync.vcs_import` (sync.py:140-144) runs a bare `"vcs"`, so a `vcs` installed in the tool's own environment (pipx, uv tool) is never found. `build.find_program`/`find_colcon` (build.py:307-328) already do PATH first, then beside `sys.executable`.

Owner decision (2026-12-03, "How should repos-manifest get its `vcs` command?"): "Extra [vcs] (Recommended)": plain install stays one dependency (PyYAML); `[vcs]` adds vcs2l. With pipx the extra must be named at install time (`pipx install 'repos-manifest[vcs]'`); the README and the refusal say so.

## Approach

1. **Move `find_program` to `gitenv.py`** (already imported by `sync`, `status`, `fetch`; no import cycle) and add `find_vcs() -> Optional[str]`: `find_program("vcs", [beside])`, `beside` = `os.path.dirname(os.path.abspath(sys.executable))`. `abspath`, not `realpath`: under pipx or uv tool the interpreter is a symlink into the base Python, and `realpath` would leave the tool's own `bin/`, where `vcs` is. `find_program` keeps its rule of skipping empty and relative PATH entries, but its docstring is rewritten generally when it moves: those entries would be read against whatever directory the program is later run from, not the directory the tool was started in (it no longer says "colcon"). `build.py` imports it from `gitenv` (`find_colcon` stays in build.py, unchanged in behaviour). One copy, not two.
2. **`sync.require_tools`** uses `find_vcs()`; the refusal names both places: "`vcs` is not found on PATH or in <beside dir> (empty and relative PATH entries are not searched)", hint: "Install vcs2l or vcstool, or install repos-manifest with the vcs extra (`pipx install 'repos-manifest[vcs]'`, `pip install 'repos-manifest[vcs]'`)". The `vcs --version` check runs the found absolute path (it already runs `vcs`; keep, now the resolved one).
3. **`sync.vcs_import`** runs the resolved path, not the bare name: call `find_vcs()` inside it (require_tools has run before every caller, sync.py:224 only; if it returns None raise Refusal, never fall back to `"vcs"`). `require_tools` keeps its `Env` return, so `init.py`, `add_distro.py` and the tests that patch `require_tools` (`test_show_system.py:256`) are unaffected.
4. **`__version__` from metadata**: `__init__.py` sets `__version__ = importlib.metadata.version("repos-manifest")`, falling back to `"0+unknown"` on `PackageNotFoundError` (uninstalled source tree). No other code reads it (grep: only `__init__.py`), so nothing else changes.
5. **`--version`** in `cli.build_parser`: `parser.add_argument("--version", action="version", version=__version__)`, exit 0. Bare version, no `%(prog)s`: the workspace adapter's version floor check (#675) parses the output.
6. **pyproject.toml**: add `vcs = ["vcs2l>=1.1.7"]` to optional-dependencies. `test` stays `["pytest>=7.0", "vcs2l>=1.1.7"]` (unchanged), so CI's `pip install -e tools/repos-manifest[test]` still installs vcs2l and the comment at `.github/workflows/validate.yml:47-49` ("kept in step with the vcs2l floor in ... [test] extra") stays true with no edit. The floor `>=1.1.7` is the same in both extras; `[vcs]` is the one the others follow (the user-facing one), and the implementer keeps `[test]` and the workflow pin equal to it. `dependencies` stays PyYAML only.
7. **Docs**: README (line 150 "on `PATH`" becomes "on `PATH` or beside the tool's Python"; install section for the `[vcs]` extra with the pipx line; line 268 test-extra note). `docs/design.md`: refusal row at 426 (where it looks, the extra in the remedy), the `sync` section (vcs found on PATH, then beside the Python running the tool; `--version`), and "What the tools rely on" at 2337 (vcs found as above; vcs2l comes with the `vcs` extra; PyYAML is the only required dependency).

## Files to Change

| File | Change |
|------|--------|
| `tools/repos-manifest/src/repos_manifest/gitenv.py` | add `find_program` (moved) and `find_vcs` |
| `tools/repos-manifest/src/repos_manifest/build.py` | import `find_program` from `gitenv`; drop the copy |
| `tools/repos-manifest/src/repos_manifest/sync.py` | `require_tools` and `vcs_import` use `find_vcs`; refusal text |
| `tools/repos-manifest/src/repos_manifest/__init__.py` | `__version__` from `importlib.metadata` |
| `tools/repos-manifest/src/repos_manifest/cli.py` | `--version` |
| `tools/repos-manifest/pyproject.toml` | `vcs` extra |
| `tools/repos-manifest/README.md`, `docs/design.md` | as step 7 |
| `tools/repos-manifest/tests/test_cli.py` | `--version` test |
| `tools/repos-manifest/tests/test_vcs_lookup.py` (new) | lookup tests |
| `tools/repos-manifest/tests/test_init_refusals.py` | `test_9_no_vcs_on_path` (:300): also point `sys.executable` at a folder with no `vcs`; update the message expectation |
| `tools/repos-manifest/tests/helpers.py` | add `no_vcs_beside_interpreter(monkeypatch, tmp)` shared by the three tests |
| `tools/repos-manifest/tests/test_manifest_in_git.py` | `test_git_and_vcs_are_checked_before_a_manifest_in_git_is_read` (:330): same `sys.executable` change |
| `tools/repos-manifest/tests/test_status.py` | `test_status_needs_git_and_not_vcs` (:403), the `sync` half: same `sys.executable` change |

## Tests

- `--version`: `main(["--version"])` exits 0 and prints exactly `importlib.metadata.version("repos-manifest")`; also check via `python -m`/subprocess if the console script is installed in `.venv`. A test of the uninstalled fallback (monkeypatch `importlib.metadata.version` to raise, reload the module).
- End to end, no `vcs` on PATH, a stub `vcs` beside `sys.executable` (monkeypatch `sys.executable` to a file in a tmp `bin/`, the stub delegating to the real vcs or recording argv): `init` and then `sync` clone from local git repos and the stub received `import`. Asserts the resolved path reached `vcs import`, not only the check.
- PATH-first: a `vcs` stub on PATH and another beside the interpreter; the PATH one runs.
- Empty and relative PATH entries are skipped (unit test of `find_program`, moved from any build test of it; build tests still pass).
- Neither place has one: refusal names both the PATH and the beside directory and the `[vcs]` extra.
- The three existing no-`vcs` tests, step by step (each runs in-process through `helpers.run`, and CI's `[test]` extra puts vcs2l's `vcs` beside `sys.executable`, so without this they stop refusing): (1) keep the test's `monkeypatch.setenv("PATH", <dir with git stub only>)`; (2) make a tmp dir holding a file named `python` (no `vcs`); (3) `monkeypatch.setattr(sys, "executable", str(that_python))`, so `find_vcs`'s beside folder has no `vcs`; (4) assert the refusal as before, matching the new message (it still contains "`vcs` is not found on PATH"). Put the three lines in one shared helper in `tests/helpers.py` (`no_vcs_beside_interpreter(monkeypatch, tmp)`) rather than three copies. Check each fails without step 3 in an environment where vcs2l is installed in `.venv`.
- Existing tests: `test_show_system.py:256` still holds (patches `require_tools`); `test_update_safety.py:591` asserts `require_tools` is not reached by status; confirm it still holds and that `find_vcs` is not reachable from status either (extend NEVER_REACHED if that walk lists tools).
Run `.venv/bin/pytest tools/repos-manifest/tests -k "vcs or version or refus or init or sync or build" -n 4` style subsets; full suite is left to CI.

## Prior Art

`build.find_program`/`find_colcon` (taken, moved and shared). pipx/uv tool environments put console scripts in the environment's `bin/`, which is why beside `sys.executable` is the place. Rejected: making vcs2l a required dependency (owner chose the extra); a second copy of the finder; storing a version string by hand.

## Serves

Workspace goals: "Easy to use" (install the tool alone, with a `--version` and its `vcs` found) and "Modular" (the spin-out, #674), both under `README.md#workspace-goals`; the manifest tool (Path 6, `docs/roadmap.md`); part design `tools/repos-manifest/docs/design.md#sync` and `tools/repos-manifest/docs/design.md#what-the-tools-rely-on`.

## Design Picture

Changes the part's design (ADR-0022, ADR-0017): the refusal row (line 426), the `sync` section and "What the tools rely on", in this PR. The root design does not change.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| One source of truth | version comes from package metadata only; the finder has one copy |
| Verify before claiming | tests run `init` and `sync` with the resolved path reaching `vcs import` |
| Only what's needed | no new module; the finder lives in the existing `gitenv.py` |
| Keep one current design | design and README updated with the code |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0022 | Yes | docs in the part's own `docs/design.md` |
| ADR-0017 | Yes | design rows updated in the same PR |
| ADR-0009 | Yes | tests run in `.venv`; no bare pip |
| ADR-0011 | No | `--version` prints a bare version because the adapter's version floor check (#675) parses it; not an ADR-0011 requirement |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| `find_program` location | `build.py` import; build tests | Yes |
| refusal text | `test_init_refusals.py` and any test asserting "not found on PATH" | Yes |
| `require_tools` internals | `init.py`, `add_distro.py` callers (signature unchanged); tests at `test_show_system.py:256`, `test_update_safety.py:591` | Yes, checked |
| pyproject extras | README install text; #676 PyPI publish | Yes |

## Open Questions

- None. The vcs2l decision is answered (the `[vcs]` extra).

## Estimated Scope

Single PR.
