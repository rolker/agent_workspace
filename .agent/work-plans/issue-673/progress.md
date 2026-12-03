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

## Plan Review
**Status**: complete
**When**: 2026-12-03 13:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #673 — repos-manifest: a --version flag, and vcs found next to the tool when it is not on PATH
**Plan**: `.agent/work-plans/issue-673/plan.md` at `22a409a3`
**Branch**: `feature/issue-673`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: six source/config files, docs, three test files. |
| Issue alignment | Good | Every Issue Review action is taken up: resolved path reaches `vcs import` and the `--version` check, `__version__` from metadata, one shared finder, refusal names both places and the extra, owner's `[vcs]` decision at the head. Serves (as written): "Workspace goal: the manifest tool (Path 6, `docs/roadmap.md`); part design `tools/repos-manifest/docs/design.md#sync` and `tools/repos-manifest/docs/design.md#what-the-tools-rely-on`." Both part anchors exist (design.md:846, :2335); no section of `README.md#workspace-goals` is named (finding 4). |
| File targeting | Needs work | Two tests that turn on "no `vcs` found" are missing (finding 1). |
| Consequences | Needs work | Finding 1; the test extra's wording is left open (finding 3). |
| Principle alignment | Good | One source of truth (version, finder), test what breaks (end-to-end with the stub beside `sys.executable`, PATH-first, refusal), design kept current, prior art named. |
| ADR compliance | Good | ADR-0022, ADR-0017, ADR-0009 addressed; the ADR-0011 citation for a bare version string is not in ADR-0011 (finding 2). |
| ROS conventions | N/A | Workspace tool, no ROS interfaces. |

### Findings

1. **[Consequences / File targeting]** (medium) — Three in-process tests narrow `PATH` to a directory with no `vcs` and expect the missing-`vcs` refusal: `tests/test_init_refusals.py:300` (`test_9_no_vcs_on_path`), `tests/test_manifest_in_git.py:330` (`test_git_and_vcs_are_checked_before_a_manifest_in_git_is_read`) and `tests/test_status.py:403` (`test_status_needs_git_and_not_vcs`, the `sync` half). After this change `find_vcs` also looks beside `sys.executable`, and CI installs `pip install -e tools/repos-manifest[test]` (`.github/workflows/validate.yml:88`), which puts vcs2l's `vcs` in exactly that directory, so all three stop refusing and fail in CI (locally only where the `.venv` has vcs2l). The plan lists only `test_init_refusals.py`, and only for the message text; the last two still match on the substring "`vcs` is not found on PATH" and so look unaffected. Each must also point the beside-directory at one without `vcs` (they run in-process through `helpers.run`, so `monkeypatch.setattr(sys, "executable", ...)` works), and the plan's file table should name all three.
2. **[ADR compliance]** (low) — Step 5 and the ADR table say ADR-0011 wants a bare version string; `docs/decisions/0011-project-type-adapter-contract.md` says nothing about versions. The bare-string requirement comes from the adapter's floor check (#675). Cite that instead, and drop step 5's leftover `%(prog)s` question so the step states one decision.
3. **[Consequences]** (low) — Step 6 leaves the `test` extra open ("may instead be ..."). Decide it: keeping `test = ["pytest>=7.0", "vcs2l>=1.1.7"]` keeps the pin note in `.github/workflows/validate.yml:47-49` ("kept in step with the vcs2l floor in ... [test] extra") true; if `test` is changed to refer to `[vcs]`, that comment must change too. Either way the floor now lives in two extras and the workflow pin; say which is the one the others follow.
4. **[Issue alignment]** (low) — The Serves line names Path 6 and the part's sections but no goal section from `README.md#workspace-goals` (e.g. "Easy to use" or "Modular", whichever the spin-out serves). Add it.
5. **[Principle alignment]** (low) — When `find_program` moves to `gitenv.py`, its docstring's reason for skipping relative PATH entries ("read against the layer's directory colcon runs in") is build-specific; restate it generally (any program run from another directory). Keep `os.path.abspath`, not `realpath`, on `sys.executable`: under pipx/uv tool the interpreter is a symlink into the base Python, and resolving it would leave the environment's `bin/`.

### Summary

The approach is sound and covers every Issue Review action, but it misses that the new beside-the-interpreter lookup breaks three existing "no vcs" tests in CI, where the test extra installs `vcs` beside `sys.executable`. With finding 1 added to the plan (and the low findings tidied), it is ready.

### Recommended Actions

- [ ] Add `tests/test_manifest_in_git.py` and `tests/test_status.py` to the file table, and have all three no-vcs tests (`test_init_refusals.py:300`, `test_manifest_in_git.py:330`, `test_status.py:403`) also move the beside-directory to one with no `vcs`.
- [ ] Replace the ADR-0011 citation for a bare `--version` string with the #675 floor check; make step 5 one decision (`version=__version__`).
- [ ] Decide the `test` extra's contents in step 6 and keep the `validate.yml:47-49` pin comment true.
- [ ] Name a `README.md#workspace-goals` section in the Serves line.
- [ ] Generalize `find_program`'s docstring when it moves; keep `abspath` (not `realpath`) for the beside-directory.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 13:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (needs-work with a medium finding: three existing tests would stop refusing once vcs is also looked for beside sys.executable; first host revise on this plan)
**After**: plan
**Decision**: revise

Revise for the Plan Review's five findings: the three tests that narrow PATH (tests/test_init_refusals.py:300, tests/test_manifest_in_git.py:330, tests/test_status.py:403) also point sys.executable at a folder with no vcs; drop the ADR-0011 citation and give --version's reason as the adapter's version floor (#675), deciding the %(prog)s question; say what the test extra holds and keep the validate.yml pin comment true; name a README goal on the Serves line; make find_program's docstring general and keep abspath, not realpath, for the folder beside the interpreter.

## Plan Authored
**Status**: complete
**When**: 2026-12-03 14:40 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-673/plan.md` at `98211ae8`

Revised for the Plan Review's five findings: the three no-vcs tests (test_init_refusals, test_manifest_in_git, test_status) also point sys.executable at a vcs-free folder through one shared helper; --version is bare because of the #675 floor check (ADR-0011 dropped); the test extra stays unchanged so the validate.yml pin comment holds, with [vcs] as the floor the others follow; Serves names "Easy to use" and "Modular"; find_program's docstring is general and the beside folder uses abspath, not realpath. The owner's [vcs] extra decision stays at the head.
