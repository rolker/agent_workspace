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
- The tool's flat layout (`system.py:337-361`, `docs/design.md:315`): resolved files in `.repos-manifest/resolved/` (no distro level), layer `L` at `<root>/L/` and the unnamed layer at `<root>` (repos in `<root>/src/`), `setup.bash` at `<root>`. `config.yaml` has a required `layout:` key (`system.py:223`); a flat config records at most one distro under `distros:`. `status --json` carries `layout` and `recorded_distros` (`status.py:433-434`) but runs git over every repo, too heavy to ask on every verb.
- `add_distro.py:72-76` refuses a flat system. The tool's `--distro` accepts several only with `--distro-dirs` (`init.py:334-336`).
- Both entry points already take one distro at setup: `register_project.sh` (`DUP_FIELD`, line 340) and the adapter's `setup` (`adapter.sh` `_rc_setup_from_manifest`: "one --distro only"). So "more than one distro at setup" is already refused flat or not; this part keeps that and does not add multi-distro setup.
- `session_root.sh` names no distro and accepts any plain subdirectory `<root>/<x>/` of a root outside git (ADR-0023); `adapter session_distro` answers the distro (ADR-0024). Neither reads the layout.

## Approach (part 1)

1. **Layout and distro reader in the adapter.** One helper `_rc_tool_layout` reads `.repos-manifest/config.yaml` once per call through the tool's own venv Python (`$(dirname "$bin")/python3 -I`, the one the status reader already uses) and the tool's `read_config`, giving `layout` and the recorded distros. A config it cannot read, or a `layout` it does not know, is refused naming the file. Not `layers.txt`, not the registry. The tool's own interface is `config.yaml`'s documented shape; `status --json` is not used because validate is its only caller and it is slow.
2. **Make the four path helpers layout-aware.** Flat: `_rc_manifest_dir` is `resolved/`; `_rc_layer_dir` is `<root>/<layer>` and `<root>` for `_unnamed`; `_rc_tool_distros` lists the one recorded distro (those with a resolve); `_rc_tool_distro_select` skips rule 1 (a directory is not a distro), keeps rule 1a (the worktree header's `distro=`) only to check it agrees, and chooses the one recorded distro. A flat root recording no distro is refused with a message that the adapter cannot name the ROS underlay without one (setup always passes `--distro`, so this is a hand-made root only). Distro-dirs roots keep the present code path unchanged.
3. **Stop refusing a flat root.** Delete the `layers.txt` refusal in `_rc_tool_usable`; the `init` step of `_rc_tool_unusable` and its callers' wording drop the "(a flat layout)" case. The remaining `_rc_tool_unusable` refusals stay.
4. **`setup --distro <x>` on a flat root** (`_rc_tool_setup_distro`): if `<x>` is the recorded distro, run the tool's sync as now; if not, refuse before calling the tool, plainly: a flat root holds one distro and cannot gain one yet; set up a new directory with `--distro-dirs` (moving a flat root to distro directories is not built yet, issue 625 part 2). Exit 1. `_rc_setup_already_refusal` (`adapter.sh:1509`) and the "set up already" note at `register_project.sh:916`, which both say `setup --distro <distro>` adds a distro, say the flat version when the root is flat.
5. **Setup passes `--distro-dirs` only when asked.** New flag `--distro-dirs` on `register_project.sh` (with `--manifest`), `register_session_root.sh` (pass-through list, `:112`), and the adapter's `setup --manifest ... --distro D [--distro-dirs]`; it goes to `init` only when given, and the dry-run `INIT_LINE` (`register_project.sh:1167`) shows the flat line otherwise. `--distro-dirs` without `--manifest` is a usage error like `--with`. One `--distro` stays the rule; the "one --distro only" and `DUP_FIELD` messages gain: "for several distros set up with --distro-dirs and add the rest with setup --distro". Messages `register_project.sh:338` and the `registration.conf` / header comments drop "init --distro-dirs".
6. **`onboard-project`** (`.claude/skills/onboard-project/SKILL.md`, the empty-folder questions near line 280): one more question, asked with the distro: "Should the folder have a directory for each distro? It makes adding a second distro later possible now; the default, no, keeps one level less." Default answer flat; "yes" adds `--distro-dirs` to the dry run and the real run. The session-start paragraph (line 316) says a flat root has no distro directory and the session starts at the root.
7. **Session start (ADR-0023, ADR-0024): no change to `session_root.sh`.** A flat root's subdirectories are layer directories, which ADR-0023's plain-subdirectory rule already accepts (subdir=<layer>); `session_distro` answers the one recorded distro from the root or from a layer directory. Added tests prove both; the ADRs stand as written (ADR-0023's context sentence describes distro-dir roots and stays true of them).
8. **Tests.** In `test_ros2_colcon.sh`, extend `make_tool_root` with a flat mode (resolved files in `resolved/`, clones at `<root>/<layer>/src`, `config.yaml` with `layout: flat` and `distros:`; `status_stub.py` and the stub tool's `add-distro` handle flat), then for the flat root: every one of the 14 verbs (`setup`, `sync`, `build`, `test`, `validate`, `install`, `env`, `repos`, `repo_pin`, `worktree_repos`, `worktree_env`, `session_distro`, `scope_for_pr`, `project_root`), a package worktree create and its env, `setup --distro <other>` refused with the message and no tool call, `config.yaml` unreadable and unknown layout refused. Replace the old flat-refusal test (`:3017-3028`). Distro-dirs cases stay as they are. `test_register_project.sh` / `test_register_session_root.sh`: the default `init` line has no `--distro-dirs`, `--distro-dirs` passes through, usage error without `--manifest`. `test_session_root.sh`: flat root start at root and in a layer directory.
9. **Design text in the same change (ADR-0017).** `docs/manifest/design.md`: the "adding a distro later moves nothing" sentence (`:422`) and its tree, the setup row (`:440`), the first-session steps (`:410`), the tool-route text (`:54, 85-87, 132-155, 331-333`); `docs/design.md:520-535`; `docs/manifest/roadmap.md` row 29 if its check text changes. The tool's own design needs no change: its layout rule and `Layout:` line stay true until part 2.

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | steps 1-4 and its header/messages |
| `.agent/scripts/register_project.sh` | step 5 (flag, `INIT_LINE`, messages, note at `:916`) |
| `.agent/scripts/register_session_root.sh` | pass `--distro-dirs` through |
| `.agent/project_types/ros2_colcon/registration.conf` | comment (init no longer always `--distro-dirs`) |
| `.claude/skills/onboard-project/SKILL.md` | step 6 |
| `docs/manifest/design.md`, `docs/design.md` (+ `docs/manifest/roadmap.md` if needed) | step 9 |
| `.agent/scripts/tests/test_ros2_colcon.sh`, `test_register_project.sh`, `test_register_session_root.sh`, `test_session_root.sh` | step 8 |

No change to `tools/repos-manifest`. 12 files, most of the size in the adapter and `test_ros2_colcon.sh`.

## Part 2 (later PR, planned in detail after part 1 merges)

Will do: moving a flat system into a directory for its distro without cloning again, inside the tool (ADR-0022). Recommendation: `add-distro` does it on a flat system (it already is the command for "this system gains a distro"), asking once, rather than a separate conversion command. Refuses first when any clone is dirty or ahead, or a package worktree exists; no merge, rollback or partial-move handling. Then it moves the layers' directories under `<distro>/`, regenerates build, install, log and `setup.bash`, and rewrites `config.yaml`'s `layout`. Depends on part 1 (the adapter reading a flat root) and changes the tool's design ("The layout is chosen at `init`", `design.md:100-111`, the `Layout:` line at `init.py:58-60`, the `add-distro` refusal row `:302`), plus the workspace's step-4 refusal message. A session started in the old place needs restarting at the root.

## Prior Art

The tool already has the flat layout and the path functions (`system.py:337-361`); the adapter reads them rather than recomputing. The status reader's use of the venv Python is reused for the config read. Rejected: reading `layout` from `status --json` (slow, per verb), parsing YAML in bash (fragile), a registry field (second record).

## Serves

Workspace goals: manifest-driven project setup (README, Workspace goals); `docs/design.md#the-design` (ros2_colcon route, `:520`) and `docs/manifest/design.md#a-project-instance-is-a-system-directory`; the tool's `tools/repos-manifest/docs/design.md#more-than-one-distro` for part 2.

## Design Picture

Changes: `docs/manifest/design.md` (instance section, setup row, tool-route text), `docs/design.md` ros2_colcon route text. Tool design: no change in part 1.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Step 9 updates the three texts that say "always `--distro-dirs`" in this PR. |
| Only what's needed | Two Wanted points only; no multi-distro setup, no layout in the registry, no `status --json` read. |
| Put each thing at the level it applies to | The layout is the tool's; the adapter reads its record. The move is the tool's (part 2). |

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
| adapter flat acceptance | adapter header, refusal texts `:578, 725, 802` | Yes |
| "setup --distro adds a distro" notes | flat wording | Yes |
| existing distro-dirs roots | unchanged path, existing tests | Yes |

## Open Questions

- None for the owner's goal beyond his decision.
- Host/mechanism: see the report (config read, flag name, multi-distro at setup).

## Estimated Scope

Part 1: one PR, 12 files, no tool change. Part 2: a second PR.

Suites for part 1: `bash .agent/scripts/tests/test_ros2_colcon.sh`, `test_register_project.sh`, `test_register_session_root.sh`, `test_session_root.sh`, `test_adapter.sh`, and `make lint`. Tool suite is not needed (no tool change).
