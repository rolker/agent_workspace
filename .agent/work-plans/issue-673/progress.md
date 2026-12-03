---
issue: 673
---

# Issue #673 — repos-manifest: a --version flag, and vcs found next to the tool when it is not on PATH

## Issue Review
**Status**: complete
**When**: 2026-12-03 13:29 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #673

### Scope Assessment

**Well-scoped?** Yes. Two small code changes plus a dependency decision fit one PR. Two facts the issue does not state: `sync.py:144` runs a bare `["vcs", "import", ...]`, so finding `vcs` beside the tool means `require_tools` (`sync.py:68`, used also by `add_distro.py:1179-1188`) must hand the resolved path to that call, not only check it; and `src/repos_manifest/__init__.py:8` already holds a hard-coded `__version__ = "0.1.0"` beside `version = "0.1.0"` in `pyproject.toml`, which is the drift the acceptance says to avoid.
**Right repo?** Yes. Both changes are in `tools/repos-manifest/`, which still lives in the workspace repo until #674 moves it. Doing them first, as the issue says, is the right order.
**Serves**: "A safeguard has to earn its cost" does not apply; the work serves Path 6 (the manifest tool, `docs/roadmap.md`), inside the part `tools/repos-manifest` (ADR-0022) — `tools/repos-manifest/docs/design.md#commands` (the `sync` section and the refusal row for a missing `vcs`).
**Design picture?** Changes the part's design: the refusal row "No `vcs` or no `git` on `PATH`" (`tools/repos-manifest/docs/design.md:426`) and the `sync` description must say where `vcs` is looked for. The issue already names this update, so it is not a new question. The vcs2l dependency choice is a decision for the owner and touches the part's "What the tools rely on" section. The root design does not change.
**Dependencies**: Part of #674 (spin-out); precedes #676 (PyPI publish). The `ros2_colcon` adapter's version check depends on `--version`.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | OK | The issue names the design row to update; carry the `sync` section and "What the tools rely on" with it. |
| Only what's needed | Watch | Reuse `build.py`'s `find_program` / `find_colcon` pattern (PATH first, then beside `sys.executable`) instead of a second copy; it is in `build.py`, so it may need to move to a shared module (`gitenv.py` or `base.py`) for `sync.py` to import it. |
| Verify before claiming / completeness | Action needed | The resolved `vcs` path must reach the `vcs import` call at `sync.py:144` and any `vcs --version` check, not just `require_tools`. Otherwise the check passes and the import still fails with the bare name. Test with no `vcs` on `PATH` and one beside `sys.executable`, through `init` and `sync` end to end. |
| One source of truth | Action needed | `__version__` in `__init__.py` is a second hard-coded copy of the version. Either derive it from `importlib.metadata.version("repos-manifest")` (with a fallback for an uninstalled source tree) or remove it, and check what else reads it, so `--version` and the code cannot disagree. |
| Owner decision | Action needed | The vcs2l dependency (extra, required, or user-installed) is open for the owner at planning. Recommended in the issue: an `[vcs]` extra. Note a consequence: with pipx, an extra must be requested at install (`pipx install 'repos-manifest[vcs]'`), so the README and the refusal hint should say so. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0022 (a part owns its inside) | Yes | Design and README updates go in the part's own `docs/design.md`, not the root's. |
| ADR-0017 (design is the current picture) | Yes | The refusal row and `sync` text change in the same PR. |
| ADR-0009 (Python package management) | Yes | Any dev install for tests goes through `.venv`, not bare pip. |
| ADR-0011 (adapter contract) | Watch | The `ros2_colcon` adapter's use of `--version` (a minimum-version check) is a later change; keep the output a bare version string so it parses. |

### Consequences

- Update `tools/repos-manifest/docs/design.md` (refusal row, `sync`, "What the tools rely on") and `README.md` line 150 ("`vcs` ... on `PATH`") and the test-extra note at line 268.
- `pyproject.toml`: the chosen vcs2l dependency; the `test` extra keeps what the tests need.
- Add tests in `tools/repos-manifest/tests/` for `--version`, PATH-first, and beside-interpreter; `tests/test_show_system.py:256` and `tests/test_update_safety.py:591` patch or assert on `require_tools`, so check they still hold.

### Recommendations

- Put the owner's vcs2l decision at the head of the plan, with the recommended `[vcs]` extra and the pipx-extras consequence stated.
- Share one program-finder between `build.py` and `sync.py`/`gitenv.py` rather than copying `find_program`; keep its rule of skipping empty and relative `PATH` entries.
- Make `--version` read package metadata and retire or derive the duplicate `__version__`; test that the printed string equals the metadata version.
- Make the refusal message for a missing `vcs` name both places searched, as `find_colcon`'s does.

### Actions
- [ ] The resolved `vcs` path must reach the `vcs import` call at `sync.py:144` and any `vcs --version` check, not just `require_tools`. Otherwise the check passes and the import still fails with the bare name. Test with no `vcs` on `PATH` and one beside `sys.executable`, through `init` and `sync` end to end.
- [ ] `__version__` in `__init__.py` is a second hard-coded copy of the version. Either derive it from `importlib.metadata.version("repos-manifest")` (with a fallback for an uninstalled source tree) or remove it, and check what else reads it, so `--version` and the code cannot disagree.
- [ ] The vcs2l dependency (extra, required, or user-installed) is open for the owner at planning. Recommended in the issue: an `[vcs]` extra. Note a consequence: with pipx, an extra must be requested at install (`pipx install 'repos-manifest[vcs]'`), so the README and the refusal hint should say so.
- [ ] Put the owner's vcs2l decision at the head of the plan, with the recommended `[vcs]` extra and the pipx-extras consequence stated.
- [ ] Share one program-finder between `build.py` and `sync.py`/`gitenv.py` rather than copying `find_program`; keep its rule of skipping empty and relative `PATH` entries.
- [ ] Make `--version` read package metadata and retire or derive the duplicate `__version__`; test that the printed string equals the metadata version.
- [ ] Make the refusal message for a missing `vcs` name both places searched, as `find_colcon`'s does.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 13:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the seven actions refine how the asked behaviours work and change no scope; the vcs2l choice stays the owner's, as the issue says)
**After**: issue-actions
**Decision**: proceed

The Issue Review's actions go to plan-task as directions: the found vcs path reaches the vcs import call and the version check, not only the tool check; __version__ comes from the package metadata; find_program is shared, not copied; the refusal names both places; README, pyproject and the tests that touch require_tools are updated. The owner is asked the vcs2l question before plan-task is dispatched, and his answer goes into its handoff.

## Plan Authored
**Status**: complete
**When**: 2026-12-03 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-673/plan.md` at `22a409a3`

Share find_program in gitenv.py with a find_vcs (PATH, then beside sys.executable); require_tools and vcs_import both use the resolved path; refusal names both places and the vcs extra (owner's choice, pyproject gains it, PyYAML stays the only dependency); __version__ from importlib.metadata feeds a bare --version; README and the part's design (refusal row, sync, what the tools rely on) updated; end-to-end init/sync tests with a vcs beside sys.executable, PATH-first, and --version.
