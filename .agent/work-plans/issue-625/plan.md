# Plan: ros2_colcon: support a root without a directory per distro, and moving it to several distros later

## Issue

https://github.com/rolker/agent_workspace/issues/625

## Context

Part 1 (Wanted 1) is delivered: pull request 634, merged 2026-12-01. The workspace reads a flat root (`init` without `--distro-dirs`) and sets one up by default for one distro (owner: "Flat by default"). Its ten deferred suggestions are on the issue (comment 7314827572) and are not part of this plan.

This plan is part 2 (Wanted 2): "A flat system can be extended to more than one distro later, by moving what is there into a directory for its distro, without cloning the repos again." The owner: "start part 2 of 625". Build that and nothing beyond: no move back to flat, no other layouts, no new options. Revised after the plan review (needs-work) and the owner's answer on build output: "Remove them (Recommended)".

Current behaviour, checked on this branch:

- `add_distro.py:60` (`check_system`) refuses `config.layout == flat`; everything else in `_add_distro` (`:102`: manifest read, `resolve_for`, `plan_distros`, the question, the config re-read under `hold_config_lock`, `mkdir`, `sync_distros`) is layout-free.
- Paths come only from `system.py:337-361` (`distro_parts`, `layer_src_parts`, `resolved_parts`, `setup_parts`): flat puts layer `L` at `<root>/L`, the unnamed layer at `<root>` (sources in `<root>/src`, output in `<root>/build|install|log`), resolved files in `.repos-manifest/resolved/`, `setup.bash` at `<root>`.
- `config.manifest` (`system.py:110`) is a path stored as given to `init`, which runs in the root (`init.py:322, 340, 363`), so relative to the root or absolute, and read as `system / location` (`system.py:848`); or a git location whose `url` may be a local path or `file://` url. A manifest's `base` is a path taken from the directory of the manifest naming it, after links (`base.py:10-13, 76-78`). `fetch_from.prefix` may be a local path (`fetch_from.py:112`).
- Recorded without a path, so unchanged by a move: `state.yaml` records (layer, version, commit, url, `moving` from/to layer names; `system.py:415-420, 458`), `build-<d>.lock`, `config.lock`, `state.lock`, resolved files' text (repo names and urls, `output.py:58-104`). Recorded with an absolute path: `setup.bash` (`source <real install path>`, `build.py:244-253`), colcon's `build/` (CMake caches) and `install/`; `built-<d>.yaml` records what those hold.
- `sync_distro` (`sync.py:402-412`) and `build` (`build.py:1449-1459`) take the distro's lock after reading `config.yaml` and never read it again.
- Git checks available: `update.tracked_changes` (`:221`), `update.work_trees` (`:785`), unpushed by `rev-list --count ... --not --remotes=origin` (`update.py:1157`).
- Registry: a manifest root's line stores no manifest path and no `distro=` (`register_project.sh:1012`); `worktrees=` defaults to `<root>/worktrees`. `.worktree-repos` lists live package worktrees only, which the move refuses.
- Adapter: `_rc_tool_setup_distro` refuses a flat root's other distro (`adapter.sh:1264-1274`); `_rc_tool_usable` (`:1144`); `_rc_setup_already_refusal` (`:1681-1689`). Texts saying a flat system cannot gain a distro: adapter header (`:61-71, 160-171`), `register_project.sh:927`, `onboard-project/SKILL.md:307-309`, `docs/manifest/design.md:189-191, 474-477`, `docs/design.md:525-528`, `init.py` `FLAT_LAYOUT_LINE`, tool design `:86, 100-111, 220-226, 233-260, 303, 500-501`, tool `README.md:54`.

## Approach (part 2)

1. **`add-distro <name>` on a flat system with one recorded distro `d` moves it, then adds `<name>`.** A flat system recording no distro keeps today's refusal. The move list: each named layer's `<root>/L`; for the unnamed layer, `<root>/src` and any of `<root>/build|install|log`.
2. **Refusals before the question, nothing changed**, each naming every case found:
   - Targets: `<root>/<d>` or `resolved/<d>` exists. `<name>` names an entry of the tree as it will be after the move (anything at `<root>` not in the move list, e.g. `worktrees`, `.repos-manifest`, a user's file); a layer's name or `src` is free after the move and accepted.
   - Device: an entry to be moved whose `st_dev` differs from `<root>`'s (a rename would fail with EXDEV/EBUSY partway).
   - Git, for every `.git` (directory or file) found under each moving entry, not only repos the manifest or state names: tracked changes; commits on any local branch not on origin, a clone with no `origin` remote counted unpushed and named "no origin"; linked work trees (each path named: how package worktrees are found); itself a linked work tree; a `.git` file or `core.worktree` holding an absolute path inside a moving entry; a remote url that is a local path inside a moving entry; git cannot answer. The design says: untracked files and submodules (relative gitdir) move with their directory.
   - Paths recorded under the root (step 3) that cannot be mapped.
   - `d`'s lock held (non-blocking take).
3. **Recorded paths.** A local `config.manifest` (relative or absolute) whose lexical path starts in a moving entry is rewritten to `<d>/...` (absolute stays absolute); the same for a git location's local `url`. Refused as not mappable: the manifest's real path inside a moving entry while its recorded path is not (a link from outside); a `base` reference, followed from the mapped manifest, that would name another file after the move (an absolute path into a moving entry, or a relative path crossing between moved and unmoved); a local `fetch_from.prefix` inside a moving entry (the clones' remotes point there); a repo url of `d`'s resolved files that is a local path inside a moving entry. `state.yaml` and resolved text hold no path; `setup.bash`, `built-<d>.yaml` and colcon output are removed (step 5).
4. **Question.** The summary lists "will move" (from -> to) and the config change, and says plainly: "Removes build/, install/ and log/ of every layer, the build record and setup.bash: the next build of `d` is a full build of every layer." One question, `--yes` as today.
5. **The move**, order and stops in the table below, under `d`'s lock (`hold_build_lock(system, d, holder="add-distro")`); step 2's checks run again under the lock, and `config.yaml` re-read must equal what was read. Renames first; output is removed at its new place, so a resume looks in one place.
6. **Marker and resume.** `.repos-manifest/moving.yaml`, written whole by `replace_file`: `distro: d`, `adding: <name>`, `move: [entries]`, `config:` (the full `config.yaml` text to write, with the mapped manifest path). `add-distro` with a marker finishes the move from the marker alone, before any manifest read, tool check, resolve or question: it takes `d`'s lock, then each step looks at the disk (rename when only the source is there, done when only the target is there, a stop naming both paths when both are; remove what is there). Step 2's checks are not repeated. Then it adds the name given (the move does not depend on it), as today: if the manifest is unreachable, that fails with today's error and the system is a valid distro-dirs system of one distro. Every other command refuses while the marker exists: `read_config` raises "a move of this system into a directory per distro was stopped; run `repos-manifest add-distro <adding>` to finish it" (`add_distro` and `init`'s inside-a-system check read past it). `run_add_distro`'s stop line names the same command.
7. **Close the lock race.** `sync_distro` and `build` re-read `config.yaml` right after taking the distro's lock and refuse, nothing changed, when it differs from what they planned from or `moving.yaml` exists ("the system changed while this command started; run it again"). `hold_config_lock`'s docstring and the design say `add-distro` takes the config lock inside a distro's lock (no deadlock: its other holders take no other lock).
8. **Output.** After the move: "Moved distro d into <root>/d/. A shell or session started in <root> or a layer directory: start it again (in <root> or <root>/d/)." Then today's add-distro output.
9. **Adapter** (`adapter.sh`). The flat branch of `_rc_tool_setup_distro` for `<x>` other than the root's distro never runs the move: exit 1, saying the root holds one distro and that the move asks its own question and removes build output (a full rebuild follows), and printing `cd <root> && <tool> add-distro <x>` (`<tool>` is `_rc_resolver_bin`); the tool's add-distro syncs `<x>` itself, so no adapter call follows. `_rc_tool_usable` refuses every verb when `moving.yaml` exists, naming `cd <root> && <tool> add-distro <adding>` (`adding:` read by `grep`; `<distro>` if unreadable). `_rc_setup_already_refusal` on flat names `cd <root> && <tool> add-distro <distro>`. Header updated.
10. **Texts** (`register_project.sh:927`, `onboard-project/SKILL.md:307-309`, `docs/manifest/design.md`, `docs/design.md` + changelog row, `FLAT_LAYOUT_LINE`: "Adding a distro later with add-distro moves this one into a directory of its own; to have one from the start, set up with --distro-dirs.", tool `README.md:54`) and **tool design** (ADR-0017, ADR-0022): "More than one distro" (layout changes once, flat to distro-dirs, by `add-distro`), config table, `Layout:` line, "Adding a distro" gains "On a flat system" (what moves, recorded paths, what is removed, order, marker, resume, what moves with a directory, "no origin", the name check), refusals table, commands table, `moving.yaml` in the tree.

### Order of the move, and what a stop leaves

| # | Step | A stop after it leaves |
|---|---|---|
| 0 | Checks, question | Nothing changed |
| 1 | Lock of `d`; checks again; config re-read | Nothing changed (lock goes with the process) |
| 2 | Write `moving.yaml` | Flat config + marker; every command refuses naming `add-distro <adding>`; rerun finishes |
| 3 | Remove `built-<d>.yaml`, then `<root>/setup.bash` if the tool wrote it (else left, named) | As 2; `d` reads as not built |
| 4 | `mkdir <root>/<d>`; rename each `move` entry into it | As 3; some entries moved |
| 5 | `mkdir resolved/<d>`; rename every other entry of `resolved/` into it | As 3; all moved |
| 6 | Remove `build/`, `install/`, `log/` at the new place, each layer's then the unnamed layer's | As 5; some output removed |
| 7 | Write the marker's `config` (`layout: distro-dirs`, `distros: [d]`, mapped manifest) under the config lock | Distro-dirs config + marker; still refused; rerun finishes |
| 8 | `create_setup` at `<root>/<d>/`; remove `moving.yaml`; release lock | A valid distro-dirs system of one distro |
| 9 | Today's add-distro of `<name>`: manifest read, record, `mkdir`, sync | Today's: "`sync --distro <name>` to finish" |

## Files to Change

| File | Change |
|------|--------|
| `tools/repos-manifest/src/repos_manifest/add_distro.py` | steps 1-6, 8 |
| `.../system.py` | `MOVING_FILE`, `read_config` marker refusal, `hold_config_lock` docstring |
| `.../sync.py`, `.../build.py` | step 7 |
| `.../init.py` | `FLAT_LAYOUT_LINE` |
| `tools/repos-manifest/docs/design.md`, `README.md` | step 10 |
| `tools/repos-manifest/tests/test_add_distro_flat.py` (new), `test_add_distro.py`, `test_init.py`, `test_sync.py`, `test_build.py` | Tests |
| `.agent/project_types/ros2_colcon/adapter.sh` | step 9 |
| `.agent/scripts/register_project.sh`, `.claude/skills/onboard-project/SKILL.md`, `docs/manifest/design.md`, `docs/design.md` | step 10 |
| `.agent/scripts/tests/test_ros2_colcon.sh` | Tests |

## Tests

Tool, each by `PYTHONPATH=tools/repos-manifest/src /home/roland/agent_workspace/.venv/bin/pytest tools/repos-manifest/tests/<file>`. `test_add_distro_flat.py`:
- Move: named layers and the unnamed layer moved, resolved files under `resolved/<d>/`, config distro-dirs with both distros, no clone again (a file left in a clone and its inode survive; `vcs import` not run for `d`), output and `built-<d>.yaml` removed, a foreign `<root>/setup.bash` left; `<name>` equal to a layer name accepted.
- Manifest inside a layer's clone: path rewritten (relative and absolute), and `sync` reads it after the move; refusals for a link from outside, a `base` crossing out, a local `fetch_from` inside.
- Refusals, tree unchanged: tracked change, unpushed commit on a non-current branch, no origin ("no origin" in text), linked work tree, clone that is a linked work tree, an unnamed nested repo with a change, `d`'s lock held by sync and by build, `<root>/<d>` exists, `<name>` = `worktrees`, flat with no distro, answered no. Other filesystem: tested by monkeypatching the device lookup; a real second filesystem is not tested (needs root to mount).
- Stops (monkeypatched) after each of steps 2-8, between two layer renames, and partway through removing output: `sync`, `build`, `status` refuse naming `add-distro <adding>`; a rerun finishes and adds. Both source and target present: the stop names both, nothing more changed. Resume with the manifest unreachable (file moved away): the move finishes, the add fails with today's error, the system is distro-dirs of one distro.
- `test_add_distro.py::test_a_flat_system` replaced; `test_init.py` Layout line; `test_sync.py`, `test_build.py`: config changed between read and lock, and marker present, refused, nothing changed; `test_documents.py` as is.

Adapter, `bash .agent/scripts/tests/test_ros2_colcon.sh`: flat `setup --distro <other>` exits 1 with the `cd <root> && <tool> add-distro <other>` text and does not call the stub tool (replaces `:3138-3141`); `moving.yaml` present: every verb refuses naming `add-distro <adding>`; `_rc_setup_already_refusal` text on flat. New `test_tool_real_flat_root_add_distro` (after `test_tool_real_flat_root`; same vcs rule, stub colcon first on PATH): real tool `init` flat, adapter `build`, the tool's `add-distro <second> --yes` run in the root by the test, then for each distro adapter `sync`, `repos` and `build`, the first distro's clone being the same directory moved (a marker file inside survives).

Also `make lint`.

## Prior Art

The tool's own: `layer_moved` (`sync.py:314`) — not taken, the move here is the owner's ask; `output.py`'s set-aside swap fits replacing one directory by another of the same name, not renaming many into a new parent, so the per-step look-at-the-disk resume of `_discard_previous_output` is taken, with a marker. `update.work_trees` and `tracked_changes` reused. `git worktree repair` rejected: refusing is simpler and asked for.

## Serves

Workspace goals: manifest-driven project setup (README, Workspace goals); `docs/manifest/design.md#a-project-instance-is-a-system-directory`; the part's own `tools/repos-manifest/docs/design.md#more-than-one-distro`.

## Design Picture

Changes: the tool's design (layout no longer fixed at `init`; flat to distro-dirs by `add-distro`), `docs/manifest/design.md` (flat root can gain a distro, by the tool's command), `docs/design.md` ros2_colcon route bullet. ADR-0023 unchanged: after the move `<root>/<d>/` is a distro directory as it covers.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | One direction, one command, no option; no rollback or merge; deferred part-1 suggestions left out. |
| Keep one current design | Every "cannot gain" text corrected in this PR. |
| Put each thing at its level | Move inside the tool (ADR-0022); the adapter only names the command and reads the marker. |
| Verify before claiming | Real-tool adapter test proves no re-clone end to end. |
| Fail loud | Every unmappable path, other device and unclean clone refused before the question; a stop is resumable from the marker alone. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0017 | Yes | Step 10 |
| 0022 | Yes | Move and its design in `tools/repos-manifest` |
| 0011/0012 | Yes | Adapter verbs tested after the move; package worktrees refused, not rewritten |
| 0023/0024 | Checked | Session restart stated in output; one-distro rule then multi-distro rule apply as written |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| `add-distro` on flat | refusal row, tests, adapter refusal text, every "cannot gain" text | Yes |
| new marker file | `read_config`, adapter usability, tool design tree | Yes |
| lock re-check in sync/build | `hold_config_lock` docstring, design's lock sentence | Yes |
| paths recorded under the root | config manifest rewritten; `base`, `fetch_from`, repo urls, git paths refused when unmappable; registry and `.worktree-repos` hold none (checked) | Yes |

## Open Questions

Host (mechanism):
- A registered `worktrees=` inside a layer directory would move with the layer; the tool cannot see it. Leave (no default path does this), or have the adapter refuse it in the refusal text?

## Estimated Scope

One PR: splitting leaves either texts saying "cannot gain" after the tool can, or the adapter naming a command the tool refuses; the end-to-end real-tool test needs both. About 16 files; most of the size is `add_distro.py` and its tests.
