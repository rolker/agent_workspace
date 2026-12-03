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

## Plan Review
**Status**: complete
**When**: 2026-12-03 13:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #673 — repos-manifest: a --version flag, and vcs found next to the tool when it is not on PATH
**Plan**: `.agent/work-plans/issue-673/plan.md` at `98211ae8`
**Branch**: `feature/issue-673`

### Earlier findings (Plan Review at `22a409a3`)

1. Three no-vcs tests: addressed. All three (`test_init_refusals.py:300`, `test_manifest_in_git.py:330`, `test_status.py:403`) are in the file table and point `sys.executable` at a vcs-free folder through one `tests/helpers.py` helper.
2. ADR-0011 citation: addressed. Dropped; `--version` is bare because of the #675 floor check; `%(prog)s` decided against.
3. `test` extra: addressed. Stays `["pytest>=7.0", "vcs2l>=1.1.7"]`; `[vcs]` is the floor the others follow; the `validate.yml:47-49` pin comment stays true.
4. Serves: addressed. Names "Easy to use" and "Modular" (both exist under `README.md#workspace-goals`, README.md:90, :71).
5. `find_program` docstring and `abspath`: addressed.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: six source/config files, two docs, six test files (one new). |
| Issue alignment | Good | Every Issue Review action and the owner's `[vcs]` decision are carried. Serves (as checked): "Workspace goals: "Easy to use" ... and "Modular" (the spin-out, #674), both under `README.md#workspace-goals`; the manifest tool (Path 6, `docs/roadmap.md`); part design `tools/repos-manifest/docs/design.md#sync` and `tools/repos-manifest/docs/design.md#what-the-tools-rely-on`." Both part anchors exist (design.md:846, :2335). |
| File targeting | Good | `vcs_import` has one caller (sync.py:224); `gitenv.py` imports only `yamlload`, so `build.py` importing from it adds no cycle. |
| Consequences | Good | Callers of `require_tools` and the status walk (`test_update_safety.py:591`) are covered; `find_vcs` uses `shutil.which`, not `subprocess.run`, so the gitenv walk's two-command count holds. |
| Principle alignment | Needs work | "Verify before claiming": the plan's test command would run against the main checkout's code (finding 1). |
| ADR compliance | Good | ADR-0022, ADR-0017, ADR-0009 addressed; ADR-0011 correctly marked not triggered. |
| ROS conventions | N/A | Workspace tool, no ROS interfaces. |

### Findings

1. **[Principle alignment: Verify before claiming]** (medium) — The plan's test line (`.venv/bin/pytest tools/repos-manifest/tests ... -n 4`) does not test this branch's code. The workspace `.venv` has repos-manifest as an editable install pointing at the main checkout (`.venv/.../__editable__.repos_manifest-0.1.0.pth` holds `/home/roland/agent_workspace/tools/repos-manifest/src`; `import repos_manifest` from the worktree loads the main tree's `__init__.py`), and the tests add no `src` to `sys.path`. So they would run against the unchanged code. Also: `.venv` has no pytest-xdist (`-n 4` fails), and no vcs2l, so its `bin/` (the beside folder) holds no `vcs` and the step "check each fails without step 3 where vcs2l is installed in `.venv`" cannot be done there. Resolution: run the tests in a throwaway venv in the session scratchpad with the worktree installed the way CI does (`python -m venv <scratch>/venv && <scratch>/venv/bin/pip install -e 'tools/repos-manifest[test]'` from the worktree), without `-n`; that puts vcs2l's `vcs` beside `sys.executable`, so the three no-vcs tests can be shown to fail without the helper, and `importlib.metadata` reads this branch's install. Remove the venv afterwards.
2. **[Principle alignment]** (low) — Step 1's `beside = os.path.dirname(os.path.abspath(sys.executable))` has no guard for an empty `sys.executable` (Python allows it); `os.path.abspath("")` is the current directory, so the lookup would search the parent of wherever the tool was run, the relative lookup the PATH rule avoids, and the refusal would name that folder. `find_colcon` (build.py:318) already guards it (`if sys.executable else ""`, then no `also`). Share one helper for the beside folder (for example `gitenv.beside_python()`) used by both `find_vcs` and `find_colcon`, so the formula and its guard have one copy, as the finder does.
3. **[File targeting / Tests]** (low) — The end-to-end "no `vcs` on PATH" test must build a PATH holding only `git` (a link to the real one in a tmp `bin/`): this machine has `/usr/bin/vcs` (vcstool from apt), so a PATH that keeps `/usr/bin` for `git` also finds `vcs` there and the test passes without the beside lookup. The conftest `vcs` fixture (tests/conftest.py:42) sets PATH to the full `_TEST_PATH` including `dirname(sys.executable)`; the new test must not use it unchanged. Same care for the PATH-first test (the PATH stub must be the only `vcs` on PATH, or the assertion is on which one ran, not only that one ran).

### Summary

The revision addresses all five earlier findings, and the approach is sound. One medium remains: as written, the tests would run against the main checkout's code through the `.venv` editable install, so a "tests pass" claim would not be about this branch; the fix is a scratch venv installed from the worktree with the `[test]` extra, which also makes the planned fail-without-the-helper check possible. Two lows tidy the beside-folder guard and the test PATH.

### Recommended Actions

- [ ] Replace the test-run line: a scratch venv with `pip install -e 'tools/repos-manifest[test]'` from the worktree, no `-n`; show the three no-vcs tests fail without the helper there; remove the venv after.
- [ ] Guard an empty `sys.executable` in `find_vcs` as `find_colcon` does, through one shared beside-folder helper.
- [ ] In the end-to-end and PATH-first tests, build PATH from a tmp `bin/` holding only `git` (and the PATH stub), not `/usr/bin` or the conftest `vcs` fixture's `_TEST_PATH`.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 13:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the second review found the approach sound; its three findings are about how the tests are run and set up, fully stated below, so they go to the implement pass as directions rather than a third plan review; wall-clock time before tokens)
**After**: plan
**Decision**: proceed

Directions for the implement pass, from the second Plan Review:
- Run the tool's tests in a throw-away venv under the session scratchpad, installed from this worktree with pip install -e 'tools/repos-manifest[test]' as CI does, without -n (pytest-xdist is not installed); never with the main checkout's .venv, whose editable install points at the main checkout's src. Remove the venv afterwards.
- One shared helper gives the folder beside the interpreter, with find_colcon's guard against an empty sys.executable (build.py:318); find_vcs and find_colcon both use it.
- The end-to-end no-vcs-on-PATH test and the PATH-first test use a PATH holding only a temporary bin/ with a link to git: this machine has /usr/bin/vcs, so keeping /usr/bin would let them pass without the new lookup. They do not use the conftest vcs fixture as it is.

## Implementation
**Status**: complete
**When**: 2026-12-03 13:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-673 at `6c9badef`

- `gitenv.py`: `find_program` moved here from build.py (docstring made general), new `beside_python()` (abspath, not realpath; "" for an empty `sys.executable`) and `find_vcs()`; `build.find_colcon` uses both, build.py drops its copy and its unused `shutil`/`sys` imports.
- `sync.py`: new `require_vcs()` refuses naming PATH and the beside folder, with the `[vcs]` extra in the remedy; `require_tools` uses it; `vcs_import` runs the resolved absolute path (a Refusal, never a bare `vcs`).
- `__init__.py`: `__version__` from `importlib.metadata`, `0+unknown` when not installed; `cli.py`: `--version` prints the bare version.
- `pyproject.toml`: `vcs = ["vcs2l>=1.1.7"]` extra; `test` extra unchanged, so the validate.yml pin comment holds.
- README (install with `[vcs]` and the pipx line, `--version`, where `vcs` is found, test-extra note) and `docs/design.md` (refusal row, Commands, sync, "What the tools rely on"). A `pipx inject` line was left out: pipx is not on this machine to verify it.
- Tests: new `tests/test_vcs_lookup.py` (find_program skips empty/relative entries; beside_python guard and no symlink following; find_vcs beside; vcs_import refuses; init+sync clone through a recording `vcs` beside `sys.executable` with PATH holding only a git link; PATH-first). `test_cli.py`: `--version` and the uninstalled fallback. `helpers.no_vcs_beside_interpreter` used by the three no-vcs tests; `test_build.py` patches `sys.executable` directly; `test_update_safety.py` also asserts `require_vcs`/`find_vcs` are not reached by status.
- Venv: throw-away venv in the session scratchpad, `pip install -e 'tools/repos-manifest[test]'` from the worktree; `repos_manifest.__file__` pointed into this worktree. Its removal (and the suite log's) was denied by the permission classifier, so both are still in the session scratchpad.
- Checks: the three no-vcs tests (test_init_refusals::test_9_no_vcs_on_path, test_manifest_in_git::test_git_and_vcs_are_checked_before_a_manifest_in_git_is_read, test_status::test_status_needs_git_and_not_vcs) failed with the new lookup before the helper ("3 failed in 1.00s"), passed with it ("3 passed in 0.52s"). With the beside lookup disabled, test_vcs_lookup gave "2 failed, 5 passed" (the end-to-end and find_vcs tests), so they depend on it.
- Full tool suite, no `-n`: "2244 passed in 828.27s (0:13:48)".
- No `.agent/scripts/` file changed, so no script suite was run; the full pre-commit pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 14:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-673 at `88be35ba`
**Base**: main
**Depth**: Standard (reason: ~310 code/doc lines across 16 tool files, plus the Python dependency surface (pyproject extras))
**Must-fix**: 2 | **Suggestions**: 5
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

### Findings
- [x] (must-fix) The refusal hint, README and design row tell the user to run `pipx install 'repos-manifest[vcs]'` / `pip install 'repos-manifest[vcs]'`, but the package is not on PyPI (README:246 "not published yet"; pypi.org/pypi/repos-manifest returns 404; #676 open). Today that fails, and it would install a stranger's package if someone registers the name. `pip` in the tool's venv would also replace the editable install. And `pipx install` on a tool pipx already has does nothing ("already seems to be installed"). The owner asked for the pipx line, so ask him: name what works now (`pip install -e '<dir>[vcs]'`, `pipx inject repos-manifest vcs2l`, "install vcs2l where the tool runs"), or keep the PyPI line only once #676 publishes. Change test_init_refusals.py:312 with it. (Claude adversarial, confirmed) — `tools/repos-manifest/src/repos_manifest/sync.py:76`, `tools/repos-manifest/README.md:263`, `tools/repos-manifest/docs/design.md:426`
- [x] (must-fix) `find_program` returns `os.path.abspath(found)`. `abspath` collapses `..` without following links, so for a PATH entry like `/opt/link/../bin` it can name a different file from the one `shutil.which` found, and that file is then run. The entries are already absolute, so `found` already is: drop the `abspath`, and add a test with a symlink followed by `..`. This was moved from build.py, so it was there before, but it now covers `vcs` too. (Codex) — `tools/repos-manifest/src/repos_manifest/gitenv.py:34`
- [x] (suggestion) `vcs_import` looks `vcs` up again for every repo instead of taking the path that `require_tools` checked with `--version`. Its docstring ("the one `require_tools` found") overstates that. If `vcs` disappears partway through a run, a Refusal comes from inside the per-repo loop, after earlier repos were cloned. Pass the resolved path down, or reword the docstring. (Codex, Claude adversarial) — `tools/repos-manifest/src/repos_manifest/sync.py:159`
- [x] (suggestion) The workspace install (`make install-repos-manifest`) does not use the new extra, and validate.yml installs vcs2l separately. Its pin comment names only the `[test]` extra, though `[vcs]` is now the floor the others follow. Decide here or in the adapter issue (#675) whether `Makefile:209` installs `[vcs]`. `docs/manifest/design.md:444` ("Installing the resolver") would then say where `vcs` comes from. The real-tool test gates (`test_register_session_root.sh:444`, `test_ros2_colcon.sh:5510`) check only `command -v vcs`. — `Makefile:209`, `.github/workflows/validate.yml:48` (deferred: to #675 (the workspace installs a pinned version and the adapter checks it), whose scope covers the Makefile and CI installs and the adapter-side texts and test gates)
- [x] (suggestion) For an editable install, `metadata.version` reads the version recorded at install time, so `--version` goes stale after a bump in pyproject.toml until the tool is reinstalled. The adapter's floor check (#675) reads this value, so the README's Installing section should say to reinstall after a bump. — `tools/repos-manifest/src/repos_manifest/__init__.py:12`
- [x] (suggestion) With an empty `sys.executable`, the refusal says "not found on PATH or in the directory of this Python", but nothing was searched beside Python. Name only PATH in that case. This branch has no test. — `tools/repos-manifest/src/repos_manifest/sync.py:75`
- [x] (suggestion) `test_version_prints_the_installed_version_alone` does not assert that stderr is empty. (Gemini) — `tools/repos-manifest/tests/test_cli.py:281`

## Implementation
**Status**: complete
**When**: 2026-12-03 14:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-673 at `984bb12e`
**Addressed**: Local Review (Pre-Push) at `88be35ba` (2026-12-03 14:00 -05:00)
**Commits**: f3d8d23e, 270c52fc, 6f0645ed, 9db8d7e0, b9c2f513, 87107d97, 984bb12e

### Actions
- [x] (must-fix) The vcs hint named a PyPI install that does not exist yet: the refusal (`sync.VCS_HINT`), README and design row now name vcs2l in the tool's own environment (`pip install vcs2l`, `pipx inject repos-manifest vcs2l`, `pip install -e '<checkout>/tools/repos-manifest[vcs]'`); the README says PyPI install lines come with the first release (#676 not edited) — `tools/repos-manifest/src/repos_manifest/sync.py`, `README.md`, `docs/design.md:426`, `tests/test_init_refusals.py`
- [x] (must-fix) `find_program` no longer collapses the found path with `abspath`; test with a symlink then `..` and a decoy where the collapse would point (fails on the old code) — `tools/repos-manifest/src/repos_manifest/gitenv.py`, `tests/test_vcs_lookup.py`
- [x] (suggestion) `require_tools` returns `Tools(vcs, env)`; the checked path goes down through `sync_distros`/`sync_distro`/`clone_repo` to `vcs_import`, which no longer looks vcs up per repo (init, sync, add-distro callers updated; new test that `vcs_import` runs the path given, not one on PATH) — `tools/repos-manifest/src/repos_manifest/sync.py`
- [x] (suggestion) Makefile and validate.yml do not use the [vcs] extra — `Makefile:209`, `.github/workflows/validate.yml:48` (deferred: to #675, whose scope covers the Makefile and CI installs and the adapter-side texts and test gates)
- [x] (suggestion) README says an editable install keeps the recorded version until installed again after a bump — `tools/repos-manifest/README.md`
- [x] (suggestion) With an empty `sys.executable` the refusal names only PATH; new test — `tools/repos-manifest/src/repos_manifest/sync.py`, `tests/test_vcs_lookup.py`
- [x] (suggestion) `--version` test asserts empty stderr — `tools/repos-manifest/tests/test_cli.py`

### Tests
Run in the throw-away venv (`repos_manifest.__file__` checked to be this worktree's), no `-n`:
- test_vcs_lookup, test_interrupted, test_sync, test_init, test_add_distro, test_update_safety, test_show_system, test_init_refusals, test_sync_distros: `1 failed, 262 passed` (the new vcs_import test lacked its target directory; fixed before commit, then test_vcs_lookup + test_interrupted: `27 passed`)
- test_vcs_lookup, test_init_refusals, test_cli after the last two fixes: `95 passed`
- test_build, test_vcs_lookup, test_init_refusals, test_cli, test_interrupted, test_sync_distros at the final code: `430 passed in 321.17s`

No `.agent/scripts/` file changed, so no script suite was run. The full pre-commit pass and the full tool suite were left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 14:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested
**Dispatch**: resumed (agent afd0a8372e7f1572b, resume 1 of 3)

**Branch**: feature/issue-673 at `4ad32340`
**Base**: main
**Depth**: Standard (reason: whole-branch diff about 400 code and doc lines across the tool's src, tests and pyproject extras; fix round classified as a first review)
**Must-fix**: 1 | **Suggestions**: 3
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 2), not rising — fix and ship rather than another full round

Round 1's findings are fixed and match the host's decisions. The refusal names no PyPI install line until #676. The Makefile and CI `[vcs]` change is deferred to #675. `find_program` no longer collapses the path it found, and `require_tools` returns `Tools(vcs, env)`, whose checked path goes down to `vcs_import`. Every caller and stand-in was checked. Focused tests in venv673 (`repos_manifest.__file__` in this worktree), with test_vcs_lookup, test_show_system, test_init, test_cli, test_update_safety and test_add_distro: 198 passed. The adversarial reviewer ran test_vcs_lookup, test_cli, test_init_refusals, test_interrupted and test_build: 401 passed, 2 deselected. The full suite was not run in this round.

### Findings
- [x] (must-fix) `find_program` joins the folder beside Python into one PATH string, so a `:` in that folder splits it and `shutil.which` searches the pieces. Reproduced: with `PATH=/nonexistent` and `sys.executable=/nonexistent:/usr/bin/python`, `find_vcs()` returns `/usr/bin/vcs`. A relative piece would be searched against the current directory too. Search PATH's usable entries first, then check each `also` folder literally (`shutil.which(name, path=folder)` only when `os.pathsep` is not in it, or `os.path.join` plus an `os.access(X_OK)` and is-file check). Add a test with a `:` in the beside folder. The same fix covers `find_colcon`. (Codex, Gemini) — `tools/repos-manifest/src/repos_manifest/gitenv.py:35`
- [x] (suggestion) `beside_python` still uses `os.path.abspath(sys.executable)`, which collapses `..` the way `find_program` no longer does. Use `os.path.dirname(sys.executable)` when it is already absolute. (Gemini) — `tools/repos-manifest/src/repos_manifest/gitenv.py:43`
- [x] (suggestion) The hint and README cover an existing pip or pipx install but not uv tool (whose environment has no pip; `uv tool install --with vcs2l <source>`), and the editable line does not say whose pip runs it ("with the tool's environment's pip"). (Claude adversarial, Gemini, Codex) — `tools/repos-manifest/src/repos_manifest/sync.py:69`, `tools/repos-manifest/README.md:263`
- [x] (suggestion) The pyproject comment on the `vcs` extra names `init` and `sync` but not `add-distro`, which also runs `vcs`. No end-to-end test runs `add-distro` with the `vcs` beside Python. (Gemini) — `tools/repos-manifest/pyproject.toml:17`, `tools/repos-manifest/tests/test_vcs_lookup.py:147`

## Implementation
**Status**: complete
**When**: 2026-12-03 14:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a03092ca71d7dc95d, resume 1 of 3)

**Branch**: feature/issue-673 at `f195b1c5`
**Addressed**: Local Review (Pre-Push) at `4ad32340` (2026-12-03 14:19 -05:00)
**Commits**: 92ab9b32, 11df8f64, f195b1c5

### Actions
- [x] (must-fix) `find_program` searches PATH's absolute entries, then checks each `also` folder as one literal absolute path (join, is-file, X_OK), never split at `os.pathsep`; `find_colcon` gets it through `find_program`. Tests: a `:` in the beside folder with a decoy in the split-off piece (fails on the old code), `find_colcon` in that folder, relative and non-executable folders passed over — `tools/repos-manifest/src/repos_manifest/gitenv.py:35`, `tests/test_vcs_lookup.py`
- [x] (suggestion) `beside_python` no longer uses `abspath`: an absolute `sys.executable` is used as given, a relative one joined to the current directory without collapsing. Test with `link/../bin/python` (fails on the old code). Same commit as the must-fix: both change gitenv's lookup of that folder — `tools/repos-manifest/src/repos_manifest/gitenv.py:43`
- [x] (suggestion) The hint, README and design row cover a uv tool install (`uv tool install --with vcs2l <what the tool was installed from>`, checked against uv's docs: `--with` adds packages and a later `uv tool install` re-creates the tool environment; uv is not installed here, so not run) and say the pip lines mean the pip of the environment the tool is installed in — `tools/repos-manifest/src/repos_manifest/sync.py:69`, `README.md:263`, `docs/design.md:426`, `tests/test_init_refusals.py`
- [x] (suggestion) pyproject's `vcs` extra comment names `add-distro`; new end-to-end test: init with `--distro-dirs`, then `add-distro rolling`, both cloning with the `vcs` beside Python — `tools/repos-manifest/pyproject.toml:17`, `tests/test_vcs_lookup.py`

### Tests
Throw-away venv (`repos_manifest.__file__` in this worktree), no `-n`:
- test_vcs_lookup against the old gitenv.py: `2 failed, 11 passed` (the two new tests, as intended); with the fix: `13 passed`
- test_init_refusals + test_vcs_lookup after the hint change: `47 passed`
- test_vcs_lookup after the add-distro test: `14 passed`
- test_vcs_lookup, test_init_refusals, test_build, test_add_distro, test_cli at the final code: `421 passed in 297.86s`

No `.agent/scripts/` file changed, so no script suite was run. The full pre-commit pass and the full tool suite were left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 14:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent afd0a8372e7f1572b, resume 2 of 3)

**Branch**: feature/issue-673 at `eed30a3a`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 3 | **Ship**: recommended — no must-fix findings

The scope is round 2's findings and the diff 4ad32340..f195b1c5. Cross-model: skipped (round-3 convergence check, per handoff). All four round-2 findings are fixed. `find_program` checks each folder beside Python as one literal absolute path after PATH, and `find_colcon` follows the same rule. `beside_python` drops `abspath`. The hint covers uv tool and says whose pip runs the pip lines. The pyproject comment names `add-distro`, and a new end-to-end `add-distro` test clones with the `vcs` beside Python. flake8 is clean on the changed files. The fresh Claude adversarial check ran tests/test_vcs_lookup.py and tests/test_init_refusals.py in venv673: 48 passed. It found no must-fix.

### Findings
- [ ] (suggestion) The uv line `uv tool install --with vcs2l <what the tool was installed from>` replaces the tool's recorded `--with` set and install options (`-e`, `--python`), unless they are given again; the words could say "with the options it was installed with". Whether older uv rebuilds without `--reinstall` is unchecked, because uv is not on this machine. — `tools/repos-manifest/src/repos_manifest/sync.py:69`, `tools/repos-manifest/README.md:263`, `tools/repos-manifest/docs/design.md:426`

## Checkpoint
**Status**: complete
**When**: 2026-12-03 14:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved with no must-fix and the full pass passed; the one open suggestion goes to triage)
**After**: publish
**Decision**: publish

Full pass: passed on 0c866c4033126c27d21d69b3dfd0a5993f283960, contains main 08fe9ea642196522a6549893cbc6696764a41c3e

Open suggestion from round 3, left for triage: sync.py:69 (also README.md:263, docs/design.md:426): the hint's uv line, `uv tool install --with vcs2l <what the tool was installed from>`, replaces earlier --with packages and install options (-e, --python) unless they are given again; wording such as "with the options it was installed with" would cover it.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 14:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #678 at `d6b5c50`
**Sources**: 2 (Local Review (Pre-Push) @ `eed30a3` (covers d6b5c50 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No GitHub review or conversation comment exists on the pull request (0 reviews, 0 comments), and no check-run ran on the head (ci_wait is `never` for this root). The one open item is round 3's suggestion, read against the code at the head.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `eed30a3` (covers d6b5c50 via bookkeeping)) Valid. The uv line in the vcs hint, `uv tool install --with vcs2l <what the tool was installed from>`, installs the tool's environment again from the options given on that command line, so a uv tool install made with `-e`, `--python` or other `--with` packages loses them if the user types only the source. Fix: say "with the options it was first installed with (such as `-e`, `--python` or other `--with` packages)" in `VCS_HINT`, in the README paragraph and in the design row, and adjust the hint test in `tests/test_init_refusals.py` if it matches the text. — `tools/repos-manifest/src/repos_manifest/sync.py:69`, `tools/repos-manifest/README.md:263`, `tools/repos-manifest/docs/design.md:426`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 14:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one valid suggestion, a wording fix in three places; fixing it is small, and merging past an open finding is the owner's answer only)
**After**: findings
**Decision**: address

The Integrated Review's one open box: the uv line in the vcs hint rebuilds the tool's environment from only the options given, so it should say to repeat the options the tool was first installed with (such as -e, --python or other --with packages). Places: VCS_HINT in tools/repos-manifest/src/repos_manifest/sync.py:69, tools/repos-manifest/README.md:263, tools/repos-manifest/docs/design.md:426, and tests/test_init_refusals.py where it matches the text.

## Implementation
**Status**: complete
**When**: 2026-12-03 14:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a03092ca71d7dc95d, resume 2 of 3)

**PR**: #678 at `63238550`
**Addressed**: Integrated Review at `d6b5c50` (2026-12-03 14:30 -05:00)
**Commits**: 63238550

### Actions
- [x] (suggestion) The uv line now says to give `uv tool install --with vcs2l <what the tool was installed from>` with the options the tool was first installed with (such as `-e`, `--python` or other `--with` packages), since it builds the environment from only the options given — `tools/repos-manifest/src/repos_manifest/sync.py:69` (VCS_HINT), `tools/repos-manifest/README.md:263`, `tools/repos-manifest/docs/design.md:426`, `tools/repos-manifest/tests/test_init_refusals.py`

### Tests
Throw-away venv (`repos_manifest.__file__` in this worktree), no `-n`:
- test_init_refusals + test_vcs_lookup: `48 passed in 5.37s`

No `.agent/scripts/` file changed, so no script suite was run. The full pre-commit pass and the full tool suite were left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 14:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent afd0a8372e7f1572b, resume 3 of 3)

**PR**: #678 at `11e2b308`
**Depth**: Standard (reason: whole PR, about 1070 lines across 23 files, including the tool's source, tests and pyproject extras; the scope was the fix diff d6b5c50c..11e2b308 and its effect on the whole change)
**Must-fix**: 0 | **Suggestions**: 3

The fix (63238550) makes the uv line say to repeat the options the tool was first installed with. VCS_HINT, the README and the design row now agree. The joined message reads correctly and matches the test expectation. tests/test_init_refusals.py and tests/test_vcs_lookup.py passed in venv673 (`repos_manifest.__file__` in this worktree): 48 passed. flake8 is clean. The PR has no reviews, comments or CI checks.

Cross-model ran on the whole PR diff. Gemini (EXIT=0) and Codex (EXIT=0) found no must-fix. Their notes that the code departs from the plan (`Tools` return, shared finder changing `find_colcon`, no PyPI lines) are dropped: the PR body already records each one. Gemini's `test_show_system.py:256` worry is dropped because that stand-in raises before returning. Its `pip install --user` case is dropped because `~/.local/bin` is normally on PATH. The fresh Claude adversarial check of the fix diff found nothing of substance.

### Findings
- [ ] (suggestion) The test's `REAL_VCS` joins PATH and the interpreter folder into one string, unlike `find_program`. A `:` in that folder or a relative PATH entry can pick a path the stub later cannot run. The stub also writes paths into the shell script without quoting them (use `shlex.quote`). Resolve it with `gitenv.find_vcs()` before PATH or `sys.executable` is changed. (Codex, Gemini) — `tools/repos-manifest/tests/test_vcs_lookup.py:23`
- [ ] (suggestion) The README says "One on `PATH` is used first" but leaves out that only absolute PATH entries are searched, which the refusal and design say. A shell with `PATH=bin:...` would run a `vcs` the tool skips. (Codex) — `tools/repos-manifest/README.md:255`
- [ ] (suggestion) The PR body still says "One suggestion is open for triage" about the uv line, which 63238550 has fixed. Update that line. — PR #678 body

## Integrated Review
**Status**: complete
**When**: 2026-12-03 14:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ae60d142274a93a8e, resume 1 of 3)
**Reviews-read**: none

**PR**: #678 at `3c5b845`
**Sources**: 2 (Local Review @ `11e2b30` (covers 3c5b845 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

This is triage round 2. The PR still has no GitHub reviews or comments, and there are 0 check-runs (the remote head is 11e2b308; ci_wait is `never`). The round-1 uv finding is fixed in 63238550, and the PR-mode Local Review confirmed it. That review's three suggestions are ruled on below.

### Findings
- [x] (suggestion, Local Review @ `11e2b30` (covers 3c5b845 via bookkeeping)) Valid, low. `REAL_VCS` resolves with `shutil.which` over the raw PATH joined with the interpreter folder. Unlike `gitenv.find_program`, it does not skip relative PATH entries, so a test runner whose PATH has a relative entry gets a relative `vcs` that the stub's `exec` later runs from another cwd. `_recording_vcs` also puts `log` and `REAL_VCS` into the shell script inside double quotes without escaping. Fix: set `REAL_VCS = gitenv.find_vcs()` at import (before any monkeypatch), and build the stub line with `shlex.quote`. — `tools/repos-manifest/tests/test_vcs_lookup.py:23`
- [x] (suggestion, Local Review @ `11e2b30` (covers 3c5b845 via bookkeeping)) Valid, low. The README says "One on `PATH` is used first" but leaves out that only absolute PATH entries count, which `find_program`, the refusal and the design say. With `PATH=bin:...`, the shell would run a `vcs` that the tool passes over. Fix: say "One in an absolute `PATH` entry is used first". — `tools/repos-manifest/README.md:255`
- [x] (suggestion, Local Review @ `11e2b30` (covers 3c5b845 via bookkeeping)) Resolved. The PR body's stale "one suggestion open" line is gone. The host's edit is verified with `gh pr view 678 --json body`: it now says triage found one suggestion, fixed in 63238550, and that the PR-mode re-review approved at 11e2b308. — PR #678 body

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 14:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two valid low suggestions, a test-helper lookup and one README phrase; both small, and merging past open findings is the owner's answer only)
**After**: findings
**Decision**: address

Open boxes of the Integrated Review at b404cf0f: (1) tests/test_vcs_lookup.py:23, REAL_VCS found with shutil.which over the raw PATH; use gitenv.find_vcs() at module load and quote the stub's paths with shlex.quote. (2) README.md:255, say only absolute PATH entries are searched.

## Implementation
**Status**: complete
**When**: 2026-12-03 14:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a03092ca71d7dc95d, resume 3 of 3)

**PR**: #678 at `d5f19d79`
**Addressed**: Integrated Review at `3c5b845` (2026-12-03 14:37 -05:00)
**Commits**: 9a827045, d5f19d79

### Actions
- [x] (suggestion) `REAL_VCS = gitenv.find_vcs()` at module load, before any test narrows PATH or moves `sys.executable`; the stub script's label, log path and `REAL_VCS` are quoted with `shlex.quote` — `tools/repos-manifest/tests/test_vcs_lookup.py:23`
- [x] (suggestion) README says a `vcs` in an absolute `PATH` entry is used first (empty and relative entries are not searched), as the refusal and the design say — `tools/repos-manifest/README.md:255`

### Tests
Throw-away venv (`repos_manifest.__file__` in this worktree), no `-n`:
- test_vcs_lookup: `14 passed in 1.81s`

No `.agent/scripts/` file changed, so no script suite was run. The full pre-commit pass and the full tool suite were left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 14:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #678 at `79f6793`
**Depth**: Standard (reason: whole PR, about 1070 lines across 23 files, including the tool's source, tests and pyproject extras; the scope was the fix diff 11e2b308..79f67932 and its effect on the whole change)
**Must-fix**: 0 | **Suggestions**: 1

The fix diff (9a827045, d5f19d79) resolves both triage-round-2 suggestions. `REAL_VCS = gitenv.find_vcs()` runs at import, before any fixture narrows PATH or moves `sys.executable`; conftest and helpers change neither at import. The stub's `echo 'label' "$*"` writes the same line as before, so the tests' `split()` asserts still hold, and the label, log path and `REAL_VCS` are shlex-quoted. The README sentence now matches `find_program` (only non-empty absolute PATH entries, then beside Python). tests/test_vcs_lookup.py passed in venv673 (`repos_manifest.__file__` in this worktree): 14 passed. flake8 (max-line-length 100) is clean. The PR has no reviews, comments or CI checks.

Cross-model ran on the whole PR diff. Gemini (EXIT=0) and Codex (EXIT=0) found no must-fix. Dropped: plan departures (`Tools` return, shared finder for `find_colcon`, no PyPI or local pipx line), already recorded in the PR body; `test_show_system.py:256`, whose stand-in raises before returning; argparse wrapping the `--version` text, which needs COLUMNS narrower than the version string; the missing `>=1.1.7` floor in the install hint, which installs the latest vcs2l into an environment that has none; a `vcs` with an `env`-based shebang under the narrowed test PATH, and conftest's `shutil.which` over `_TEST_PATH`, both in place before this PR (conftest is unchanged) and outside it. The fresh Claude adversarial check of the fix diff found nothing.

### Findings
- [ ] (suggestion) The PR body's Reviews line ends at the PR-mode approval at 11e2b308; add that triage round 2 found two suggestions (test `REAL_VCS` lookup and quoting, README absolute PATH entries), fixed in 9a827045 and d5f19d79 — PR #678 body

## Integrated Review
**Status**: complete
**When**: 2026-12-03 14:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ae60d142274a93a8e, resume 2 of 3)
**Reviews-read**: none

**PR**: #678 at `63357bc`
**Sources**: 2 (Local Review @ `79f6793` (covers 63357bc via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

This is triage round 3. The PR still has no GitHub reviews or comments, and there are 0 check-runs (the remote head is 79f67932; ci_wait is `never`). Round 2's two suggestions are fixed in 9a827045 and d5f19d79, and the PR-mode Local Review at 79f6793 confirmed them and approved. Its one suggestion is ruled on below.

### Findings
- [x] (suggestion, Local Review @ `79f6793` (covers 63357bc via bookkeeping)) Resolved. The PR body's Reviews line stopped at the approval at 11e2b308. The host's edit is verified with `gh pr view 678 --json body`: it now adds triage round 2's two suggestions, fixed in 9a827045 and d5f19d79, and the re-review approval at 79f67932. — PR #678 body

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-03 14:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #678 at `79f6793`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 1

Codex ran (EXIT=0) on the PR title, URL and final diff only. It raised four suggestions; one survives the lead's judgment. Dropped: version tests needing installed metadata (CI runs the suite against `pip install -e`, and the second test covers the `0+unknown` fallback); the colcon lookup no longer collapsing `..` or splitting the beside-Python folder at `:` (deliberate, documented in the docstring, tested in test_vcs_lookup.py); `require_tools` returning `Tools` and passing the checked vcs path through, which differs from the plan but is an improvement, not a defect.

### Findings
- [ ] (suggestion) README shows a first-time install only into a .venv; add a first-time pipx (or uv tool) install of the checkout with the `[vcs]` extra, since the hint and README name those installers — `tools/repos-manifest/README.md:259`

## Integrated Review
**Status**: complete
**When**: 2026-12-03 14:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ae60d142274a93a8e, resume 3 of 3)
**Reviews-read**: none

**PR**: #678 at `565bfce`
**Sources**: 2 (cold-read Local Review (Codex) @ `79f6793` (covers 565bfce via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

This is triage round 4, the cold read. The PR still has no GitHub reviews or comments, and there are 0 check-runs (the remote head is 79f67932; ci_wait is `never`). The cold read approved with one suggestion kept, ruled on below.

### Findings
- [x] (suggestion, cold-read Local Review (Codex) @ `79f6793` (covers 565bfce via bookkeeping)) Valid, low. The README's Installing section (README.md:248-262) shows a first install only into `.venv`, with `[vcs]` added through that venv's pip. A pipx or uv tool user gets only the after-the-fact repair lines (`pipx inject`, `uv tool install --with`). Issue #673 records the owner decision that, with pipx, the extra is named at install time and that "the README and the refusal say so". The PyPI form of that line is held back until the first release (#676), but nothing holds back the local-checkout form, so the owner's README requirement is not yet met. Fix: after the `.venv` block, add a first-time install of this directory with the extra for pipx and for uv tool, for example `pipx install --editable '.[vcs]'` and `uv tool install --editable '.[vcs]'`, or `uv tool install --from . --with vcs2l repos-manifest` if uv does not take extras on a path. No PyPI line. Neither pipx nor uv is installed on this machine, so the exact spelling must be checked against their docs (or run where they exist) and that check named in the commit. — `tools/repos-manifest/README.md:259`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 14:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one valid suggestion from the cold read that meets a requirement in the issue body; a README addition, and merging past an open finding is the owner's answer only)
**After**: findings
**Decision**: address

Open box of the Integrated Review at f36eee75: tools/repos-manifest/README.md:259 shows a first install only into .venv; add a first-time pipx and uv tool install of the checkout with the [vcs] extra, spelled as each tool's documentation gives it, with no PyPI line (#676).

## Implementation
**Status**: complete
**When**: 2026-12-03 14:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #678 at `c0797a0`
**Addressed**: Integrated Review at `565bfce` (2026-12-03 14:47 -05:00)
**Commits**: c0797a0

### Actions
- [x] First-time install with the `vcs` extra for pipx: README now shows `pipx install -e '.[vcs]'` after the `.venv` block, with the sentence that with pipx the extra is named at install time. Spelling from pipx's own docs: `pipx install -e ./mypkg` (docs/explanation/comparisons.rst, "Install editable from path"), `pipx install 'black[d]'` and `pipx install --lock pylock.toml .` (reference/examples.rst), and the changelog's fix for "installing from a local path with package extras". No PyPI line (#676). — `tools/repos-manifest/README.md:262`
- [x] uv tool line left out (deferred: uv's own docs, docs/guides/tools.md, docs/concepts/tools.md and the `uv tool install` CLI reference, show only names, version specifiers and git URLs as the package, and no extras on `uv tool install`; a local path with an extra is unverified, so no line is guessed; the existing `uv tool install --with vcs2l` repair line stays) — `tools/repos-manifest/README.md:262`

Docs-only change: no tool tests or script suites run, none touched; the full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 14:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a26676bb7980c4c6d, resume 1 of 3)

**PR**: #678 at `117e842`
**Depth**: Standard (reason: whole PR, about 1075 lines across 23 files, including the tool's source, tests and pyproject extras; the scope was the fix diff 79f67932..117e842c and its effect on the whole change)
**Must-fix**: 0 | **Suggestions**: 4

The fix (c0797a0d) adds `pipx install -e '.[vcs]'` to the README. That line is correct. pipx's `package_specifier.py` (main branch) splits a trailing `[extras]` off a local path and keeps `--editable` only for a local path. The adversarial reviewer read the same in the pipx 1.7.1 wheel, along with `-e` as the short form of `--editable` in `main.py`. The package name `repos-manifest` matches the `pipx inject` repair line. The line meets the issue's pipx-at-install-time decision. The PR has no reviews, comments or CI checks.

The uv repair line still stands (`uv tool install --with vcs2l <what the tool was installed from>`, with the first install's options, in the hint, the README and the design row). uv's own CLI source (`crates/uv-cli/src/lib.rs`, ToolInstallArgs) gives `uv tool install` an `--editable` flag that installs "the target package in editable mode, such that changes in the package's source directory are reflected". uv's own test `tool_install_editable` (`crates/uv/tests/tool/tool_install.rs:1693`) installs `-e <local directory>`. `--with` is in docs/concepts/tools.md. So a local-path source plus `--with` is supported. The implementation's premise came from the prose guides only and is too narrow. The same sources would support a first uv install line (finding 4). No uv test shows extras on a path, so `--with vcs2l` is the spelling uv supports, not `'.[vcs]'`.

Cross-model ran on the whole PR diff. Gemini (EXIT=0) and Codex (EXIT=0) found no must-fix that holds up.

Codex rated the argparse `--version` wrap a must-fix. I reproduced it: `COLUMNS=20` splits `1.2.3+abcdefghijklmnop` onto two lines. argparse's text width never drops below 11, so `0.1.0` and `0+unknown` cannot wrap, which is why it is a suggestion. A longer version could, and the fix is small.

The env-shebang test point is raised by both Codex and Gemini (round before). It corrects my 14:44 entry, which dropped it as older than this PR. `tests/test_vcs_lookup.py` is new in this PR (6c9badef).

Dropped:
- the plan departures (`Tools` return, shared finder, hint without PyPI lines), already recorded in the PR body;
- `test_show_system.py:256`, whose stand-in raises before it returns;
- `beside_python` joining a relative `sys.executable` to the current directory, which is deliberate and documented: that path is where Python is.

The fresh Claude adversarial check of the fix diff found one wording point (finding 1).

### Findings
- [ ] (suggestion) "for the install above, `.venv/bin/pip`" now sits under the new pipx block, so "the install above" reads as the pipx one. Say "for the `.venv` install above". (Claude adversarial) — `tools/repos-manifest/README.md:270`
- [ ] (suggestion) argparse's `action="version"` wraps the version to the terminal width (reproduced with COLUMNS=20 and a 22-character version). 0.1.0 cannot wrap, but a version over 11 characters can, which breaks "prints the installed version alone". Print `__version__` with a small custom action and add a narrow-COLUMNS test. (Codex; Gemini the round before) — `tools/repos-manifest/src/repos_manifest/cli.py:219`
- [ ] (suggestion) `only_git` narrows PATH to git alone, and the recording stub then runs the real `vcs` under that PATH. A `vcs` whose first line is `#!/usr/bin/env python3`, or a pyenv/asdf shim, fails there. Have the stub restore the runner's original PATH just for its `exec` (quoted with shlex). (Codex, Gemini the round before) — `tools/repos-manifest/tests/test_vcs_lookup.py:53`
- [ ] (suggestion) A first uv install line can be shown, as the pipx one is: `uv tool install -e . --with vcs2l`. `-e` with a local directory is in uv's CLI and its `tool_install_editable` test, and `--with` is in docs/concepts/tools.md. Check the spelling where uv is installed, or cite these sources in the commit. — `tools/repos-manifest/README.md:262`

## Integrated Review
**Status**: complete
**When**: 2026-12-03 14:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #678 at `117e842`
**Sources**: 2 (Local Review @ `117e842` (covers `73c1c82` via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review @ `117e842`) "for the install above, `.venv/bin/pip`" now follows the pipx block, so "the install above" reads as the pipx install. Say "for the `.venv` install above". — `tools/repos-manifest/README.md:270`
- [x] (suggestion, Local Review @ `117e842`) argparse's `action="version"` fills the version to the terminal width with long words broken: reproduced here on Python 3.14 with COLUMNS=20, `0.1.0.dev12+gabcdef1` printed over two lines. Output to a pipe takes its width from COLUMNS, so only a narrow COLUMNS in the environment and a version over 11 characters trigger it; 0.1.0 cannot. Print `__version__` with a small custom action (print, `parser.exit()`) and add a narrow-COLUMNS test with a long monkeypatched version. — `tools/repos-manifest/src/repos_manifest/cli.py:219`
- [x] (suggestion, Local Review @ `117e842`) The recording stub `exec`s the real `vcs` under `only_git`'s PATH, which holds only git; a `vcs` with an `#!/usr/bin/env python3` shebang or a pyenv/asdf shim cannot start there, so the tests fail on such machines (a pip console script has an absolute shebang and works). Have the stub set PATH back to the runner's original value (captured at import, shlex-quoted) for its `exec` only. — `tools/repos-manifest/tests/test_vcs_lookup.py:53`
- [x] (suggestion, Local Review @ `117e842`) Optional: a first uv install line from this checkout beside the pipx one, e.g. `uv tool install -e . --with vcs2l` (uv is not installed on this machine, so the spelling rests on the reviewer's cited uv CLI source and its `tool_install_editable` test; cite them in the commit). A checkout line only: no PyPI line before the first release (#676). — `tools/repos-manifest/README.md:262`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 14:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (four valid suggestions, each small; merging past open findings is the owner's answer only)
**After**: findings
**Decision**: address

Open boxes of the Integrated Review at 6ea9812d: README.md:270 wording; cli.py:219 --version printed without argparse wrapping, with a narrow-COLUMNS test; test_vcs_lookup.py:53 the stub restores the runner's PATH for its exec; README.md:262 a uv first install from the checkout, citing uv's sources, no PyPI line.

## Implementation
**Status**: complete
**When**: 2026-12-03 15:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a698b632140a5cf24, resume 1 of 3)

**PR**: #678 at `0e44cbe`
**Addressed**: Integrated Review at `117e842` (2026-12-03 14:58 -05:00)
**Commits**: 3751b99, 07d6101, b253d29, 0e44cbe

### Actions
- [x] The pip repair line says "for the `.venv` install above", now that the pipx block sits between them (3751b99) — `tools/repos-manifest/README.md:270`
- [x] `--version` prints `__version__` through a small `_Version` action (print, `parser.exit()`) instead of argparse's `version` action, which fills to COLUMNS; new test `test_a_long_version_is_printed_on_one_line_under_a_narrow_terminal` (COLUMNS=20, monkeypatched 30-character version) failed on the old action (1 failed, 2 passed with `-k version`) and passes on the new one (b253d29) — `tools/repos-manifest/src/repos_manifest/cli.py:219`
- [x] The recording stub sets PATH back to the runner's PATH captured at import (shlex-quoted, exported) before its `exec` of the real `vcs` only (0e44cbe). Not exercised here with an env-shebang `vcs` (this venv's `vcs` has an absolute shebang; the ad hoc check was denied) — `tools/repos-manifest/tests/test_vcs_lookup.py:53`
- [x] uv first install from the checkout, `uv tool install -e . --with vcs2l`, beside the pipx line (07d6101). Checked on github.com/astral-sh/uv: `crates/uv-cli/src/lib.rs` ToolInstallArgs `editable` (`#[arg(short, long)]`), `crates/uv/tests/tool/tool_install.rs` `tool_install_editable` (`-e` with a local dir; relative `./demo` in others), `docs/concepts/tools.md` `uv tool install --with <extra-package> <tool-package>`; cited in the commit. No PyPI line (#676) — `tools/repos-manifest/README.md:262`

Tests, in the scratchpad venv673 (`repos_manifest.__file__` in this worktree), no `-n`: `tests/test_cli.py` 52 passed in 0.78s; `tests/test_vcs_lookup.py` 14 passed in 1.77s. No script suites touched; the full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 15:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a26676bb7980c4c6d, resume 2 of 3)

**PR**: #678 at `05e6eec`
**Depth**: Standard (reason: whole PR, about 1110 lines across 23 files, including the tool's source, tests and pyproject extras; the scope was the fix diff 117e842c..05e6eece and its effect on the whole change)
**Must-fix**: 0 | **Suggestions**: 1

All four suggestions from the 14:56 review are fixed:
- 3751b99a: the README says "for the `.venv` install above".
- 07d6101d: the README has a first uv line, `uv tool install -e . --with vcs2l`.
- b253d29e: a `_Version` action prints `__version__` unwrapped, with a COLUMNS=20 test.
- 0e44cbe7: the recording stub sets the runner's PATH, shlex-quoted, before it execs the real `vcs`.

Tests in venv673 (`repos_manifest.__file__` in this worktree): test_cli.py and test_vcs_lookup.py, 66 passed. flake8 reports only E203 at cli.py:395, outside the diff (black style).

The stub change was exercised, not only read. A scratch `vcs` with `#!/usr/bin/env bash` was put first on PATH, so `REAL_VCS` resolved to it:
- test_vcs_lookup.py at 05e6eece: 14 passed.
- The same file at 117e842c: 4 failed (the clone tests).

The fresh Claude adversarial check confirmed:
- `_Version`: stdout only, exit 0, `-h` lists it, no `version` attribute on the namespace, `--version` before a subcommand still prints it.
- The stub's PATH applies only after the tool picked the stub, so the lookup tests prove what they did before.
- The new test would have failed before the change.

Cross-model ran on the whole PR diff. Gemini (EXIT=0) and Codex (EXIT=0) found no must-fix.

Dropped:
- the plan departures (`Tools` return) and `test_show_system.py:256` again, for the reasons recorded before;
- a relative `sys.executable` (deliberate and documented);
- the unversioned vcs2l in the repair and uv lines. A fresh install resolves the newest vcs2l; ruled the same way at 14:44.
- `~/.local/bin` for a `--user` install, which is normally on PATH;
- the argument order of `env` and `vcs` across functions: every call site matches, so it is style only;
- `metadata.version` answering for another installed copy when a checkout runs through PYTHONPATH: the README documents only installed use;
- the version tests needing installed metadata, already ruled on by the cold read;
- a smoke test of the `[vcs]` extra's entry point in a clean environment. It belongs with #675, which covers installing the extra in CI. The stub exec'd `REAL_VCS` by absolute path before this round too, so this round does not weaken the tests.

### Findings
- [ ] (suggestion) "and with uv tool vcs2l is named with `--with`" runs "uv tool" into "vcs2l"; a comma after "uv tool" fixes the reading. (Claude adversarial) — `tools/repos-manifest/README.md:263`

## Integrated Review
**Status**: complete
**When**: 2026-12-03 15:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ace375be72696021f, resume 1 of 3)
**Reviews-read**: none

**PR**: #678 at `05e6eec`
**Sources**: 2 (Local Review @ `05e6eec` (covers `7beeea4` via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The four suggestions of the previous Integrated Review are fixed at `05e6eec` (checked in the code: README "for the `.venv` install above" and the uv line, `_Version` action in cli.py with a test_cli.py test, `RUNNER_PATH` given back to the real `vcs` in test_vcs_lookup.py).

### Findings
- [x] (suggestion, Local Review @ `05e6eec`) "and with uv tool vcs2l is named with `--with`" runs "uv tool" into "vcs2l"; put a comma after "uv tool". — `tools/repos-manifest/README.md:263`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 15:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one valid wording suggestion, a comma; merging past an open finding is the owner's answer only)
**After**: findings
**Decision**: address

Open box of the Integrated Review at 174b8609: tools/repos-manifest/README.md:263, a comma after "uv tool" in "and with uv tool vcs2l is named with --with".

## Implementation
**Status**: complete
**When**: 2026-12-03 15:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a698b632140a5cf24, resume 2 of 3)

**PR**: #678 at `db439cb`
**Addressed**: Integrated Review at `05e6eec` (2026-12-03 15:08 -05:00)
**Commits**: db439cb

### Actions
- [x] Comma after "uv tool" in "and with uv tool, vcs2l is named with `--with`" (db439cb) — `tools/repos-manifest/README.md:263`

README only: no tests run, none needed; the full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 15:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a26676bb7980c4c6d, resume 3 of 3)

**PR**: #678 at `aef8b16`
**Depth**: Standard (reason: whole PR, about 1110 lines across 23 files, including the tool's source, tests and pyproject extras. The fix diff 05e6eece..aef8b168 is one README line, but a fix round is classified on the whole diff and never lowered below it (review_depth_classification.md, Fix-Round Re-Reviews). The handoff did not name a round-3 convergence check, so cross-model ran.)
**Must-fix**: 0 | **Suggestions**: 0

db439cbd adds the comma: "and with uv tool, vcs2l is named with `--with`". The sentence now reads correctly and agrees with the two commands under it and with the repair paragraph after them. The fresh Claude adversarial check found nothing. The PR has no reviews, comments or CI checks. No tests were run for this docs-only line.

Cross-model ran on the whole PR diff. Gemini (EXIT=0) and Codex (EXIT=0) found no must-fix.

Dropped:
- the `Tools` plan departure and `test_show_system.py:256`, and a relative `sys.executable`, all ruled on before;
- conftest's lookup, unchanged by this PR, as ruled at 14:44;
- one `vcs` path per run: deliberate, documented at `vcs_import`, and recorded in the PR body;
- `shutil.which` returning an executable FIFO named `vcs` on PATH, which is not a real setup;
- docs/design.md:923-925 saying the `vcs` extra installs vcs2l "under pipx, uv tool or a virtual environment", while the README's uv line uses `--with vcs2l`. The sentence is about where vcs2l lands (beside Python), which holds either way, so this is a wording nit.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 15:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ace375be72696021f, resume 2 of 3)
**Reviews-read**: none

**PR**: #678 at `aef8b16`
**Sources**: 2 (Local Review @ `aef8b16` (covers `4ebc719` via bookkeeping), approved with no findings; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The previous Integrated Review's one suggestion (comma after "uv tool", `tools/repos-manifest/README.md:263`) is fixed at `db439cb`, checked in the file. No open findings remain.

### Findings

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 15:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner's answer to the merge question: "Merge (Recommended)". Full pass before the question: passed on 12d5425314bc5d2db0c99e8279c46240813f7174, contains main 08fe9ea642196522a6549893cbc6696764a41c3e (pre-commit 13 hooks passed; repos-manifest suite 2252 passed in 801.20s). Cold read: Codex, approved.
