# Plan: ros2_colcon: support a root without a directory per distro, and moving it to several distros later

## Issue

https://github.com/rolker/agent_workspace/issues/625

## Context

Part 1 (Wanted 1) is delivered: pull request 634, merged 2026-12-01. The workspace reads a flat root (`init` without `--distro-dirs`) and sets one up by default for one distro (owner: "Flat by default"). Its ten deferred suggestions are on the issue (comment 7314827572) and are not part of this plan.

This plan is part 2 (Wanted 2): "A flat system can be extended to more than one distro later, by moving what is there into a directory for its distro, without cloning the repos again." The owner: "start part 2 of 625". Build that and nothing beyond: no move back to flat, no other layouts, no new options.

Current behaviour, checked on this branch:

- `add_distro.py:72-77` (`check_system`) refuses `config.layout == flat` with "set up a new directory with `init --distro-dirs`"; everything else in `_add_distro` (manifest read, `resolve_for`, `plan_distros`, the question, the config re-read under `hold_config_lock`, `mkdir`, `sync_distros`) is layout-free.
- Paths come only from `system.py:337-361` (`distro_parts`, `layer_src_parts`, `resolved_parts`, `setup_parts`): flat puts layer `L` at `<root>/L`, the unnamed layer at `<root>` (`<root>/src`), resolved files in `.repos-manifest/resolved/`, `setup.bash` at `<root>`.
- Keyed by distro name, not by path, so unchanged by a move: `state.yaml` (`state_key`, records hold layer, version, commit, url, `moving` commits), `build-<d>.lock`, `built-<d>.yaml`, `config.lock`, `state.lock` (`system.py:428, 519-526, 615-660`). The resolved files' text holds no layout (`output.py:58-104`).
- colcon's output is `<layer dir>/build|install|log` (`build.py:89-90, 496-500`); `setup.bash` sources `install/setup.bash` by its real absolute path (`build.py:236-256`), and `build/` keeps CMake caches with absolute source paths. A layer counts as built only with its `install/setup.bash` (`why_not_built`, `build.py:186-201`).
- `sync_distro` (`sync.py:402-412`) and `build` (`build.py:1449-1459`) take the distro's lock after reading `config.yaml` and never read it again.
- Package worktrees: the workspace makes them with `git worktree add` from a clone (`_worktree_helpers.sh:898, 942`); git records them in the clone (`git worktree list`), which the tool already reads (`update.work_trees`, `update.py:785-799`). Uncommitted: `update.tracked_changes` (`update.py:220`). Unpushed: `rev-list --count ... --not --remotes=origin` (`update.py:1157`, `status.py:356`).
- Registry: a manifest root's line carries no `distro=` (`register_project.sh:1012` refuses one); `worktrees=` defaults to `<root>/worktrees`, not a layer directory; `subdir=` is printed per session start (`session_root.sh:20, 255`), not stored. `.worktree-repos` holds clone paths and `distro=`, but only for live package worktrees, which the move refuses.
- Adapter: `_rc_tool_setup_distro` refuses a flat root's other distro before calling the tool (`adapter.sh:1258-1274`); `_rc_setup_already_refusal` (`:1681-1689`), header (`:61-71, 160-171`), `register_project.sh:927`, `onboard-project/SKILL.md:307-309`, `docs/manifest/design.md:189-191, 474-477`, `docs/design.md:525-528`, `init.py:58-61` (`FLAT_LAYOUT_LINE`), tool design `:86, 100-111, 220-226, 233-260, 303, 500-501` and `README.md:54` all say a flat system cannot gain a distro.

## Approach (part 2)

1. **`add-distro <name>` on a flat system with one recorded distro `d` moves it, then adds `<name>`.** A flat system recording no distro keeps today's refusal (no distro directory to move into). Before the question, with nothing changed, it refuses: `<root>/<d>` or `.repos-manifest/resolved/<d>` exists; a clone (every repo of `d` in its resolved files and every `state.yaml` record of `d` whose place exists) has tracked changes (`tracked_changes`), commits on any local branch not on origin (`rev-list --count --branches --not --remotes=origin`), a linked work tree (`work_trees` lists more than one, each path named: this is how package worktrees are found without knowing the workspace), or is itself a linked work tree (`--git-dir` differs from `--git-common-dir`); git cannot answer one of these. The new distro is resolved as today, with `layout: distro-dirs`. The summary adds "will move" (each layer directory, `src/` for the unnamed layer, the resolved files, as from -> to) and "will remove, made again by the next build" (each `build/`, `install/`, `log/`, `built-<d>.yaml`, a `setup.bash` this tool wrote); one question, `--yes` as today.
2. **The move** (order below), under `d`'s lock taken with `hold_build_lock(system, d, holder="add-distro")`, so a sync or build of `d` in progress is the existing refusal. Checks of step 1 run again under the lock, and `config.yaml` is re-read and must equal what was read (existing rule).
3. **Build output is removed, not moved.** A moved `build/` fails its next CMake run (cache paths), a moved `install/` sources old paths, and left at the old place it would keep a working but stale install beside the new tree. Removed: each layer's `build/`, `install/`, `log/`, `built-<d>.yaml`, and `<root>/setup.bash` when it starts with `SETUP_MARKER` (another file there is left and named). `create_setup` writes the "nothing built" `setup.bash` at `<root>/<d>/`.
4. **A stopped move resumes.** `.repos-manifest/moving.yaml` (written whole by `replace_file`: `distro: d`, `move: [<top-level names>]`) marks it. Each step looks at the disk first (rename when the source is there and the target is not, done when only the target is there, a stop naming both when both are). Every other command refuses while it exists: `read_config` raises "a move of this system into a directory per distro was stopped; run `repos-manifest add-distro <name>` to finish it" (`add_distro` and `init`'s inside-a-system check read past it). Rerunning `add-distro` with any name finishes the move (step 1's git checks are not repeated; the lock check is), then adds that name.
5. **Close the lock race.** `sync_distro` and `build` re-read `config.yaml` right after taking the distro's lock, and refuse with nothing changed when it differs from what they planned from, or when `moving.yaml` exists ("the system changed while this command started; run it again"). The docstring of `hold_config_lock` and the design say the config lock may now be taken inside a distro's lock by `add-distro` (no deadlock: its holders take no other lock).
6. **Output.** After the move: "Moved distro d into <root>/d/. A shell or session started in <root> or a layer directory: start it again (in <root> or <root>/d/)." Then the existing add-distro output. The stop line of `run_add_distro` names `add-distro <name>` while the marker exists.
7. **Adapter** (`adapter.sh`): the flat branch of `_rc_tool_setup_distro` for `<x>` other than the root's distro calls the tool's `add-distro <x> --yes` in the root (the existing call below it), output and status passed through. `_rc_tool_usable` refuses when `.repos-manifest/moving.yaml` exists, naming `setup --distro <the distro to add>`; `_rc_tool_setup_distro` sends that case to `add-distro` too. `_rc_setup_already_refusal` gives `setup --distro <distro>` for both layouts. Header `:61-71, 160-171` updated.
8. **Texts**: `register_project.sh:927`, `onboard-project/SKILL.md:307-309`, `docs/manifest/design.md:189-191, 474-477`, `docs/design.md:525-528` and a changelog row, `init.py` `FLAT_LAYOUT_LINE` ("Adding a distro later with add-distro moves this one into a directory of its own; to have one from the start, set up with --distro-dirs."), tool `README.md:54`, tool design (step 9).
9. **Tool design (ADR-0017, ADR-0022)**: `tools/repos-manifest/docs/design.md` "More than one distro" (`:100-111`: layout changes once, flat to distro-dirs, by `add-distro`), config table `:86`, the `Layout:` line `:220-226`, "Adding a distro" `:233-260` gains "On a flat system" (what moves, what is removed, order, `moving.yaml`, resume), refusals table `:303` replaced by the new rows, commands table `:500-501`, the system-directory tree gains `moving.yaml`.

### Order of the move, and what a stop leaves

| # | Step | A stop after it leaves |
|---|---|---|
| 0 | Checks, question | Nothing changed |
| 1 | Lock of `d`; config re-read | Nothing changed (lock goes with the process) |
| 2 | Write `moving.yaml` | Flat config + marker; every command refuses, naming `add-distro`; rerun finishes |
| 3 | Remove `built-<d>.yaml`, then outputs, then `<root>/setup.bash` | As 2; `d` reads as not built |
| 4 | `mkdir <root>/<d>`; rename each `move` entry into it | As 2; some layers moved |
| 5 | `mkdir resolved/<d>`; rename every other entry of `resolved/` into it | As 2 |
| 6 | `config.yaml` replaced: `layout: distro-dirs`, `distros: [d]` (config lock) | Distro-dirs config + marker; still refused; rerun finishes |
| 7 | `create_setup` at `<root>/<d>/`; remove `moving.yaml`; release lock | A valid distro-dirs system of one distro; `add-distro <name>` runs as today |
| 8 | Today's add-distro: record `<name>`, `mkdir`, sync | Today's: "`sync --distro <name>` to finish" |

## Files to Change

| File | Change |
|------|--------|
| `tools/repos-manifest/src/repos_manifest/add_distro.py` | steps 1-4, 6 |
| `.../system.py` | `MOVING_FILE`, `read_config` marker refusal, `hold_config_lock` docstring |
| `.../sync.py`, `.../build.py` | step 5 |
| `.../init.py` | `FLAT_LAYOUT_LINE` |
| `tools/repos-manifest/docs/design.md`, `README.md` | step 9, `:54` |
| `tools/repos-manifest/tests/test_add_distro_flat.py` (new), `test_add_distro.py`, `test_init.py`, `test_sync.py`, `test_build.py` | Tests |
| `.agent/project_types/ros2_colcon/adapter.sh` | step 7 |
| `.agent/scripts/register_project.sh`, `.claude/skills/onboard-project/SKILL.md`, `docs/manifest/design.md`, `docs/design.md` | step 8 |
| `.agent/scripts/tests/test_ros2_colcon.sh` | Tests |

## Tests

Tool, each by `PYTHONPATH=tools/repos-manifest/src /home/roland/agent_workspace/.venv/bin/pytest tools/repos-manifest/tests/<file>`:
- `test_add_distro_flat.py`: named layers and the unnamed layer moved, resolved files under `resolved/<d>/`, `config.yaml` distro-dirs with both distros, no clone again (a file left in a clone and its inode survive; `vcs import` not run for `d`), outputs and `built-<d>.yaml` removed, a foreign `<root>/setup.bash` left; each refusal with the tree unchanged (tracked change, unpushed commit on a non-current branch, linked work tree, clone that is a linked work tree, `d`'s lock held by sync and by build, `<root>/<d>` exists, flat with no distro, answered no); a stop injected after each of steps 2-7 (monkeypatched), then `sync`, `build`, `status` refuse naming `add-distro`, and a rerun finishes and adds the distro.
- `test_add_distro.py::test_a_flat_system` replaced; `test_init.py` Layout line; `test_sync.py` and `test_build.py`: config changed between read and lock is refused, nothing changed.
- `test_documents.py` (design-doc checks) run as is.

Adapter, `bash .agent/scripts/tests/test_ros2_colcon.sh`: flat `setup --distro <other>` calls the stub tool's `add-distro <other> --yes` (replaces `:3138-3141`); `moving.yaml` present refuses verbs and routes `setup --distro`; `_rc_setup_already_refusal` text on flat. New `test_tool_real_flat_root_add_distro` (after `test_tool_real_flat_root`, `:5237`; same vcs rule, stub colcon first on PATH as `:5323`): real tool `init` flat, adapter `build`, adapter `setup --distro <second>`, then for each distro adapter `sync`, `repos` and `build`, checking the clone of the first is the same directory moved (a marker file inside survives).

Also `make lint`.

## Prior Art

The tool's own: `layer_moved` (a repo the manifest moved is never moved by `sync`, `sync.py:314`) — not taken, the move here is the owner's ask; `output.py`'s set-aside swap (`_put_back_the_previous_output`) is for replacing one directory with another of the same name and does not fit renaming many directories into a new parent, so the per-step look-at-the-disk resume of `_discard_previous_output` is taken instead, with a marker file. `update.work_trees` and `tracked_changes` reused. `git worktree repair` (fixes moved work trees) rejected: refusing is simpler and asked for.

## Serves

Workspace goals: manifest-driven project setup (README, Workspace goals); `docs/manifest/design.md#a-project-instance-is-a-system-directory`; the part's own `tools/repos-manifest/docs/design.md#more-than-one-distro`.

## Design Picture

Changes: the tool's design (layout no longer fixed at `init`; flat to distro-dirs by `add-distro`), `docs/manifest/design.md` (flat root can gain a distro), `docs/design.md` ros2_colcon route bullet. ADR-0023 unchanged: after the move `<root>/<d>/` is a distro directory as it covers.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | One direction, one command, no option; no rollback or merge; deferred part-1 suggestions left out. |
| Keep one current design | Every "cannot gain" text corrected in this PR (step 8-9). |
| Put each thing at its level | Move inside the tool (ADR-0022); adapter only calls it and reads the marker's presence. |
| Verify before claiming | Real-tool adapter test proves no re-clone end to end. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0017 | Yes | Steps 8-9 |
| 0022 | Yes | Move and its design in `tools/repos-manifest` |
| 0011/0012 | Yes | Adapter verbs tested after the move; package worktrees refused, not rewritten |
| 0023/0024 | Checked | Session restart stated in output; one-distro rule then multi-distro rule apply as written |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| `add-distro` on flat | refusal row, tests, adapter call, every "cannot gain" text | Yes |
| new marker file | `read_config`, adapter usability, tool design tree | Yes |
| lock re-check in sync/build | `hold_config_lock` docstring, design's lock sentence | Yes |
| clone paths after the move | registry: nothing stored is stale (no `distro=`, default `worktrees=` not a layer); `.worktree-repos`: none live (refused) | Yes (checked) |

## Open Questions

Owner (goal):
- The move removes each layer's `build/`, `install/`, `log/`, so the first build after it is a full build (project11: long). Acceptable, or should it be said more loudly in the question?

Host (mechanism):
- The adapter passes `--yes`, so `setup --distro <other>` on a flat root moves without the tool's question; the adapter's call is itself the ask. Keep, or drop `--yes` when stdin is a terminal?
- A registered `worktrees=` inside a layer directory would move with the layer; the tool cannot see it. Leave (no default path does this), or have the adapter refuse it before calling?
- Repos on disk in a layer's `src/` that the manifest and `state.yaml` never named are moved but not checked.

## Estimated Scope

One PR (recommended): the adapter change is one branch plus texts, and splitting leaves either texts saying "cannot gain" after the tool can, or the adapter refusing what the tool does; the end-to-end real-tool test needs both. About 16 files; most of the size is `add_distro.py` and its tests.
