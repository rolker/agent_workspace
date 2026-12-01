# Plan: ros2_colcon: support a root without a directory per distro, and moving it to several distros later

## Issue

https://github.com/rolker/agent_workspace/issues/625

## Context

The owner (2026-12-01) chose "Flat by default": a ros2_colcon root set up for one distro with nothing said has no directory per distro, and can gain a second distro later. Two parts, two pull requests:

- **Part 1 (this PR)**: the workspace supports a flat root and sets one up by default for one distro.
- **Part 2 (later PR)**: move a flat system into a directory for its distro without cloning again, in the manifest tool.

Checked against source on this branch (all as the issue review said):

- `register_project.sh:1167` and `adapter.sh:1644` pass `--distro-dirs --distro <d>` to `init` unconditionally; `register_project.sh:338` words `--manifest` as needing `--distro` "for init --distro-dirs".
- `adapter.sh:1004-1006` (`_rc_tool_usable`) refuses a root whose `resolved/layers.txt` exists; layout is inferred, never read. Text naming the refusal is at `adapter.sh:27-37, 578, 716-725, 794-802`.
- The adapter hard-codes the distro-dir shape in four places: `_rc_manifest_dir` (`:227`, `resolved/<d>`), `_rc_layer_dir` (`:353`, `<root>/<d>/<layer>`), `_rc_tool_distros` (`:760`, lists `resolved/*/`) and `_rc_tool_distro_select` (`:895`, rule 1 takes `<root>/<x>/` as the distro). Every verb goes through these (`_rc_layer_dir` is called from build, test, sync, validate, install, repos, worktree_repos, worktree_env, repo_pin).
- The tool's flat layout (`system.py:337-361`, `docs/design.md:315`): resolved files in `.repos-manifest/resolved/` (no distro level), layer `L` at `<root>/L/` and the unnamed layer at `<root>` (repos in `<root>/src/`), `setup.bash` at `<root>`. Every resolved file starts with `# distro: <name|(none)>` (`output.py:68`). The adapter's boundary: it does not read `config.yaml`/`state.yaml` and calls the tool by CLI only (`adapter.sh:21-22, 54`, `docs/design.md:532`), so the layout comes from `layers.txt` and its head comment.
- `add_distro.py:72-76` refuses a flat system. The tool's `--distro` accepts several only with `--distro-dirs` (`init.py:334-336`).
- Both entry points already take one distro at setup: `register_project.sh` (`DUP_FIELD`, line 340) and the adapter's `setup` (`adapter.sh` `_rc_setup_from_manifest`: "one --distro only"). So "more than one distro at setup" is already refused flat or not; this part keeps that and does not add multi-distro setup.
- `session_root.sh` names no distro and accepts any plain subdirectory `<root>/<x>/` of a root outside git (ADR-0023); `adapter session_distro` answers the distro (ADR-0024). Neither reads the layout.

## Approach (part 1)

1. **Layout and distro read from the resolved files.** One helper `_rc_tool_layout` in the adapter, reading only what the adapter reads already (its stated boundary: it never reads `config.yaml` or `state.yaml`, imports none of the tool's Python, runs no `status --json`). `.repos-manifest/resolved/layers.txt` present means flat (`tools/repos-manifest/docs/design.md:315`); otherwise `resolved/<d>/` directories mean distro-dirs. A flat root's distro is the value of the `# distro:` head comment of `layers.txt` (written by `head_comment()`, `output.py:68`, as `# distro: <name>` or `# distro: (none)`); `(none)` is refused, naming the file, since the adapter cannot name the ROS underlay without a distro. Nothing resolved yet means the layout is unknown, and the existing `--sync` path runs the tool's sync without `--distro`.
2. **Make the four path helpers layout-aware.** Flat: `_rc_manifest_dir` is `resolved/`; `_rc_layer_dir` is `<root>/<layer>` and `<root>` for `_unnamed`; `_rc_tool_distros` lists the one distro from the head comment; `_rc_tool_distro_select` skips rule 1 (a directory is not a distro), keeps rule 1a (the worktree header's `distro=`) only to check it agrees, and chooses that one distro. `_rc_tool_distros` also recognises a flat system's set-aside resolve directories during a sync: `.repos-manifest/.resolved.new-<pid>-<8 of [a-z0-9_]>` and `.old-...` (`output.py:133-138`: `.<name>.new|old-<pid>-<random>` with `<name>` = `resolved`), counted as flat when no `resolved/` is there to read; the distro is then unknown until the swap finishes, and the call says a sync is running or was killed (the tool's next run restores it). A flat root that has a layer named `worktrees` is refused (its `<root>/worktrees` would be the layer's directory; rule 1 already reserves the name for distros), naming the layer. Distro-dirs roots keep the present code path.
3. **Stop refusing a flat root.** Delete the `layers.txt` refusal in `_rc_tool_usable` (`adapter.sh:1004-1006`); `_rc_tool_unusable` and its callers' wording drop the "(a flat layout)" case.
4. **`setup --distro <x>` on a flat root** (`_rc_tool_setup_distro`): if `<x>` is the flat root's distro, run the tool's sync as now; if not, refuse before calling the tool, plainly: a flat root holds one distro and cannot gain one yet; set up a new directory with `--distro-dirs` (moving a flat root is not built yet, issue 625 part 2). Exit 1. `_rc_setup_already_refusal` (`adapter.sh:1509`) and the note at `register_project.sh:916` are worded to hold for both layouts ("to add a distro to a root with a directory per distro: `setup --distro <distro>`; a flat root holds one distro"), with no layout read in `register_project.sh`.
5. **Setup passes `--distro-dirs` only when asked.** New flag `--distro-dirs` on `register_project.sh` (with `--manifest`), `register_session_root.sh` (pass-through list, `:112`) and the adapter's `setup --manifest ... --distro D [--distro-dirs]`; it goes to `init` only when given, and the dry-run `INIT_LINE` (`register_project.sh:1167`) shows the flat line otherwise. `--distro-dirs` without `--manifest` is a usage error like `--with`. One `--distro` stays the rule; the "one --distro only" and `DUP_FIELD` messages gain: "for several distros set up with --distro-dirs and add the rest with setup --distro".
6. **`onboard-project`** asks no new question. Its dry run states the layout the root will get (flat for one distro) and names `--distro-dirs` as the way to get a directory per distro; the session-start paragraph says a flat root has no distro directory and the session starts at the root. Edits at `SKILL.md:302-327`.
7. **Session start (ADR-0023, ADR-0024): no change to `session_root.sh`.** A flat root's subdirectories are layer directories, accepted by ADR-0023's plain-subdirectory rule (subdir=<layer>); `session_distro` answers the one distro from the root or a layer directory. Tests prove both.
8. **Texts that state `<root>/<distro>/` or `init --distro-dirs`** (each changed to name both layouts or the flag): see Files to Change.
9. **Tests** (`test_ros2_colcon.sh`): flat cases only where the code differs; one flat fixture in `make_tool_root` (resolved files in `resolved/` with `layers.txt` carrying `# distro: <d>`, clones at `<root>/<layer>/src`), and one loop over the 14 verbs (`setup`, `sync`, `build`, `test`, `validate`, `install`, `env`, `repos`, `repo_pin`, `worktree_repos`, `worktree_env`, `session_distro`, `scope_for_pr`, `project_root`). Separate cases: the four path helpers; distro selection (head comment, `(none)` refused, rule 1a disagreement); `setup --distro` same distro and another distro (refused, no tool call); the unnamed layer at `<root>`; the set-aside case (`.repos-manifest/.resolved.new-*` only); a layer named `worktrees` refused. Replace the old flat-refusal test (`:3017-3028`). No copy of the distro-directories suite; no `config.yaml` refusal tests; the stub tool gets no flat `add-distro`. `test_register_project.sh` / `test_register_session_root.sh`: default `init` line has no `--distro-dirs`, the flag passes through, usage error without `--manifest`. `test_session_root.sh`: flat root start at root and in a layer directory.
10. **Design text in the same change (ADR-0017).** `docs/manifest/design.md`: "adding a distro later moves nothing" (`:422`) and its tree, the setup row (`:440`), first-session steps (`:410`), tool-route text (`:54, 85-87, 132-155, 331-333`); `docs/design.md:520-535`; `docs/manifest/roadmap.md:29`. The tool's own design needs no change.

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | steps 1-4, 5 (setup flag); header `:25-60` (tool route no longer refuses flat; reads `layers.txt` and its `# distro:` comment, `<root>/<distro>/<layer>` becomes "or `<root>/<layer>` when flat") and `:349-352` (layer directory, flat form); messages `:578, 737, 827-830, 861, 872, 876, 968-970` (each states `<root>/<distro>/` or the flat refusal: layout-neutral or flat-aware text) |
| `.agent/scripts/register_project.sh` | step 5 (flag, `INIT_LINE`, `:338` wording); note at `:916` worded for both layouts |
| `.agent/scripts/register_session_root.sh` | pass `--distro-dirs` through |
| `.agent/project_types/ros2_colcon/registration.conf` | comment (init no longer always `--distro-dirs`) |
| `.claude/skills/onboard-project/SKILL.md` | `:302-327`: dry run states the layout, names `--distro-dirs`; session start for a flat root |
| `.agent/WORKTREE_GUIDE.md` | `:289, 326-339`: `<root>/<distro>/` paths gain the flat form; `init --distro-dirs` only when asked |
| `.agent/projects.local.example` | `:51, 56`: layout wording and `--distro-dirs` as an option |
| `.agent/knowledge/script_reference.md` | `:28`: `init --distro-dirs` becomes the optional flag |
| `docs/manifest/design.md`, `docs/design.md`, `docs/manifest/roadmap.md` | step 10 (`roadmap.md:29` "with a directory per distro" made layout-neutral) |
| `.agent/scripts/tests/test_ros2_colcon.sh`, `test_register_project.sh`, `test_register_session_root.sh`, `test_session_root.sh` | step 9 |

No change to `tools/repos-manifest`. 15 files; most of the size is the adapter and `test_ros2_colcon.sh`.

## Part 2 (later PR, planned in detail after part 1 merges)

Will do: moving a flat system into a directory for its distro without cloning again, inside the tool (ADR-0022). Recommendation: `add-distro` does it on a flat system (it already is the command for "this system gains a distro"), asking once, rather than a separate conversion command. Refuses first when any clone is dirty or ahead, or a package worktree exists; no merge, rollback or partial-move handling. Then it moves the layers' directories under `<distro>/`, regenerates build, install, log and `setup.bash`, and rewrites `config.yaml`'s `layout`. Depends on part 1 (the adapter reading a flat root) and changes the tool's design ("The layout is chosen at `init`", `design.md:100-111`, the `Layout:` line at `init.py:58-60`, the `add-distro` refusal row `:302`), plus the workspace's step-4 refusal message. A session started in the old place needs restarting at the root.

## Prior Art

The tool already has the flat layout and the path functions (`system.py:337-361`); the adapter reads them rather than recomputing. The adapter already reads `layers.txt` and the `.repos` files, so the layout and distro come from them. Rejected: reading `config.yaml` or importing the tool's Python (breaks the adapter's boundary), `status --json` (runs git on every repo, per verb), a registry field (second record).

## Serves

Workspace goals: manifest-driven project setup (README, Workspace goals); `docs/design.md#the-design` (ros2_colcon route, `:520`) and `docs/manifest/design.md#a-project-instance-is-a-system-directory`; the tool's `tools/repos-manifest/docs/design.md#more-than-one-distro` for part 2.

## Design Picture

Changes: `docs/manifest/design.md` (instance section, setup row, tool-route text), `docs/design.md` ros2_colcon route text. Tool design: no change in part 1.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Step 9 updates the three texts that say "always `--distro-dirs`" in this PR. |
| Only what's needed | Two Wanted points only; no multi-distro setup, no layout in the registry, no `status --json` read. |
| Put each thing at the level it applies to | The layout is the tool's; the adapter reads the tool's stated output, not its config. The move is the tool's (part 2). |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0011/0012 | Yes | Adapter contract and worktree composition tested on a flat root. |
| 0017 | Yes | Step 9. |
| 0022 | Yes | No tool change in part 1; the move is in the tool. |
| 0023, 0024 | Checked | Stand as written; tests only (step 7). |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| default `init` line | tests asserting `--distro-dirs` (test_register_project, test_register_session_root) | Yes |
| adapter flat acceptance | adapter header and every message stating `<root>/<distro>/` (Files to Change), WORKTREE_GUIDE, projects.local.example, script_reference, onboard-project, roadmap | Yes |
| a flat layer named `worktrees` | refused by the adapter (step 2), with a test | Yes |
| "setup --distro adds a distro" notes | flat wording | Yes |
| existing distro-dirs roots | unchanged path, existing tests | Yes |

## Open Questions

- None for the owner's goal beyond his decision.
- Host/mechanism: see the report (config read, flag name, multi-distro at setup).

## Estimated Scope

Part 1: one PR, 15 files, no tool change. Part 2: a second PR.

Suites for part 1: `bash .agent/scripts/tests/test_ros2_colcon.sh`, `test_register_project.sh`, `test_register_session_root.sh`, `test_session_root.sh`, `test_adapter.sh`, and `make lint`. Tool suite is not needed (no tool change).
