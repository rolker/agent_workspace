# Plan: Workspace installs repos-manifest from rolker/repos-manifest at a pinned version and removes tools/repos-manifest

## Issue

https://github.com/rolker/agent_workspace/issues/675

## Context

The tool now lives in rolker/repos-manifest (tag v0.1.0, which already has `--version`). The workspace still carries `tools/repos-manifest/` (131 tracked files), installs it editable (`Makefile` stamp `repos-manifest.done`), tests it in CI (`validate-repos-manifest`), and points docs, skills and scripts at the path. This plan completes #674's move. Owner decisions (Checkpoint entry in progress.md): the Rules row's "not naming projects" is for client projects, not dependencies, so the workspace names rolker/repos-manifest where it installs it and links its docs; the CI change is an owner checkpoint.

## Approach

1. **Pin in one file.** New `.agent/repos-manifest.version` holds the tag version (`0.1.0`). The Makefile and CI both read it. The adapter's floor is a separate constant (`_RC_MANIFEST_MIN_VERSION=0.1.0` in `ros2_colcon/adapter.sh`), since floor and pin differ.
2. **Makefile.** `$(STAMP)/repos-manifest.done` depends on `.agent/repos-manifest.version` and `setup-dev.done` (replacing `tools/repos-manifest/pyproject.toml`), so a pin bump reinstalls. Recipe: uninstall `ros-manifest` (as now), then `pip uninstall -qq -y repos-manifest` (this moves an existing editable install off the removed path; pip exits 0 when absent, and it removes the old editable link so nothing dangles after `git pull`), then `pip install --quiet "git+https://github.com/rolker/repos-manifest@v$(cat the file)"`, then touch the stamp. `REPOS_MANIFEST_SRC=<path>` instead does `pip install -e <path>` for work that changes the tool and the adapter together (re-run with `make -B install-repos-manifest`; the help line says so). Rewrite the Makefile comment (no `tools/` path; the "installed from main checkout so any worktree finds `.venv/bin/repos-manifest`" reasoning stays). Until PyPI (rolker/repos-manifest#8) the pin is a git tag.
3. **Adapter floor.** In `adapter.sh`, a `_rc_check_resolver_version` runs `"$(_rc_resolver_bin)" --version` once per call path that uses the tool route, compares with the floor (sort -V), and on an older, missing or unparseable version stops with: installed version, version needed, and `run: make install-repos-manifest` in the main checkout. Header comment gains the line.
4. **Tests that ran the tool from the checkout's source** (`test_ros2_colcon.sh` 2398-2408, `test_register_project.sh` 1282-1287, `test_register_session_root.sh` 389): `MR_SRC` and PYTHONPATH go; they use the installed tool (PATH, else the main checkout's `.venv/bin/repos-manifest`), keeping the loud-skip-vs-fail rule. Every fake `repos-manifest` the suites write must answer `--version`, or the floor check refuses it as unparseable. A fresh grep lists them: `test_ros2_colcon.sh` 2675 and 5232 (heredoc stubs), `test_register_session_root.sh:313` (printf stub), `test_register_project.sh:732` (heredoc stub). Each gets a `--version` branch that prints `0.1.0` (the floor) before its other cases. The wrappers at `test_ros2_colcon.sh` 5558, 5629, 5697, 5785, 5886, 5989, `test_register_session_root.sh:404` and `test_register_project.sh:1298` exec the real module through `PYTHONPATH=$MR_SRC`; they now exec the installed tool's python and so answer `--version` for real. The implementer re-greps (`.venv/bin/repos-manifest` writes) and lists any other found in the progress entry. Fixture path mentions (`test_ros2_colcon.sh:2548`, `docs/fork_parity.md`) point at the tool's repository by URL.
5. **Tests for the version floor and the stamp** (new `test_repos_manifest_install.sh`, `chmod +x`; floor cases in `test_ros2_colcon.sh`):
   - floor: a fake `repos-manifest` printing `0.0.9` makes the adapter refuse with a message naming `0.1.0` and `make install-repos-manifest`; equal and newer (`0.1.0`, `0.2.0`, `0.10.0`) pass; garbage output and a missing binary refuse.
   - stamp: with `make -n` in a sandbox STAMP dir, the pin file is a prerequisite; touching it after the stamp makes the target stale; the recipe contains `pip uninstall ... repos-manifest` before the install and `@v<file contents>`; with `REPOS_MANIFEST_SRC` the recipe uses `-e`.
   - recipe order: the `make -n` assertion above also checks `pip uninstall ... repos-manifest` comes before the install in the recipe. No pip-based migration test (needs the network for build isolation, and mostly tests pip's own uninstall).
   - No shell test reaches the network. The real install check is in CI (step 6).
6. **CI** (`validate.yml`, owner checkpoint below). `validate-adapter-contract` installs `git+https://github.com/rolker/repos-manifest@v$(cat .agent/repos-manifest.version)`; the vcs2l comment stops citing the removed pyproject. The same job asserts `test "$(repos-manifest --version)" = "$(cat .agent/repos-manifest.version)"`, which fails when the tag or the pin is wrong. The `validate-repos-manifest` job (Python 3.10/3.14 matrix, colcon) is deleted; its tests run in rolker/repos-manifest. Verified: that repository's `test` workflow (jobs `tests (Python 3.10)`, `tests (Python 3.14)`, `pre-commit`) last ran green on main, main's ruleset requires those three checks and pull requests, and tag v0.1.0 exists (`git ls-remote`). That is what makes deleting the job safe.
7. **Live text, by a fresh `grep -rIn -E "tools/(repos|ros)-manifest"` (about 30 files outside the directory; the 131 inside go with it):**
   - Remove (dead after removal): `run-issue/SKILL.md` (517-565) and `address-findings/SKILL.md` (219-264) tool-suite steps; `dispatch_phase.sh:83` and the pass rule at ~628; `test_dispatch_phase.sh` 962-971; `test_skill_paths.sh` 1046-1063; `host_standing_rules.md:32`: the clause about the tool's pytest suite is dropped (an owner decision of 2026-11-30, issue 550), and the row's reason column says why: the condition cannot occur after #675, and the tool's repository runs its own required CI.
   - Rewrite: `docs/design.md` 212 (Rules row; owner's words, drop the `tools/repos-manifest/` prose exception), 615-619 (links to the tool's design and Commands by URL; drop "stays until #675" and the copy's roadmap), Direction pointer row `docs/roadmap.md:216` removed, `docs/roadmap.md:308`; `docs/manifest/design.md` 7, 8, 446, 701 (URLs; "installs the pinned release"); `docs/manifest/roadmap.md:28` (`file-exists` check becomes `gh-issue rolker/repos-manifest#N` or an installed-tool check; Path 6 lines in `docs/roadmap.md` get the same); `docs/fork_parity.md` 34, 83, 119, 167; `check_design_anchors.sh:79`; `_project_registry.sh:3111` (comment: drop the path, keep the point); `.gitignore:69` comment; `sitrep_checks.sh:113`, `sitrep/SKILL.md` 170, 495, 1573 and `test_sitrep_checks.sh:2402` (sub-roadmap example becomes a synthetic path such as `parts/example/docs/roadmap.md`); Serves-line example in `plan-task`, `review-issue`, `review-plan` SKILL.md becomes `docs/manifest/design.md#<section>`.
   - `host_standing_rules.md:48`, the row after it (deferred suggestions) and the `## Manifest work: the lighter review level` section stay as written: the rule ended when issue 436 closed as completed (checked: CLOSED / COMPLETED), and the final grep counts them as history. At most a dated note that it ended; no rewording.
   - Keep as history: all `.agent/work-plans/**`, `docs/decisions/0022-*.md` (Status note already marks the path historical), change-log rows in `docs/design.md` (1389-1532).
   - Moved issue numbers (#498, #510, #519, #532, #578, #653, #663, #676 to rolker/repos-manifest#1..#8, mapping in #674's newest comment): a fresh grep of live prose (design, roadmaps, skills, script comments) with each hit checked against the mapping, since the same numbers are also real workspace issues. History untouched.
8. **Remove `tools/repos-manifest/`** (`git rm -r`), then the acceptance grep: only history hits remain.
9. **Design (ADR-0017).** Same PR: `docs/design.md#registry-and-adapters` (manifest-tool paragraph, pointer row), `#rules` row, and a change-log row for this change (#675); `Documentation layers` if it names the copy.

## Files to Change

| File | Change |
|------|--------|
| `.agent/repos-manifest.version` | New: the pin |
| `Makefile` | Stamp input, recipe, `REPOS_MANIFEST_SRC`, help, comment |
| `.agent/project_types/ros2_colcon/adapter.sh` | Floor constant and check, header |
| `.github/workflows/validate.yml` | Install pinned tag; delete `validate-repos-manifest` |
| `.agent/scripts/tests/test_repos_manifest_install.sh` (new, exec bit) | Stamp, migration, install tests |
| `test_ros2_colcon.sh`, `test_register_project.sh`, `test_register_session_root.sh`, `test_dispatch_phase.sh`, `test_skill_paths.sh`, `test_sitrep_checks.sh` | As steps 4, 5, 7 |
| `dispatch_phase.sh`, `check_design_anchors.sh`, `_project_registry.sh`, `sitrep_checks.sh` | Step 7 |
| Skills: `run-issue`, `address-findings`, `sitrep`, `plan-task`, `review-issue`, `review-plan` | Step 7 |
| `docs/design.md`, `docs/roadmap.md`, `docs/manifest/{design,roadmap}.md`, `docs/fork_parity.md`, `.agent/knowledge/host_standing_rules.md`, `.gitignore` | Step 7, 9 |
| `tools/repos-manifest/` | Removed |

## Prior Art

The existing stamp rule already removes the old `ros-manifest` install; the same shape handles the editable `repos-manifest`. The adapter already has `_rc_resolver_bin`. Pinning by git tag with pip is standard until PyPI. Nothing new is invented.

## Serves

README workspace goals "Modular" (the tool is a separate repository the workspace installs) and "Light touch on projects", with the manifest goal of Path 6: `docs/design.md#registry-and-adapters`, `docs/manifest/design.md#two-routes`.

## Design Picture

Changes `docs/design.md#registry-and-adapters` (tool no longer in this repository; installed at a pin), the Rules row (dependencies may be named) and the change log, in this PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Put each thing at the level it applies to (principle) | Naming rolker/repos-manifest is allowed per the owner's reading; recorded in the row |
| Keep one current design | Step 9 |
| Enforce what matters, simply | One `--version` call, one offline test file; the install check is one CI line |
| Leave a trail | Live prose rewritten, history kept |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0009 | Yes | Install goes into `.venv`, no bare pip |
| 0007 | Yes | Stamp depends on the pin file |
| 0017 | Yes | Step 9 |
| 0022 | Yes | Left as history; examples replaced |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| Removing the path | tests that ran its source; dispatch/skills suite rules | Yes (4, 7) |
| Removing CI job | Owner checkpoint, with the tool repository's verified CI and protection | Yes (6) |
| Floor check | every fake `repos-manifest` in the suites answers `--version` | Yes (4) |
| Existing editable installs | `make setup` uninstalls them (2) | Yes |
| Standing rule "manifest work runs the tool's suite locally" | Dropped with the path; the tool's repository runs its own | Yes |

## Open Questions

- Owner checkpoint before publish: this PR deletes the `validate-repos-manifest` CI job and changes the adapter job's install (AGENTS.md "Changing CI" is Ask First). The plan's approval does not cover it unless the owner says so. For the checkpoint: rolker/repos-manifest's `test` workflow (3.10, 3.14, pre-commit) is green on main, main requires those three checks and pull requests, and tag v0.1.0 exists.

## Estimated Scope

Single PR, large (many small text edits, 131 deleted files).
