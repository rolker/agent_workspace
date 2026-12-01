---
issue: 625
---

# Issue #625 — ros2_colcon: support a root without a directory per distro, and moving it to several distros later

## Issue Review
**Status**: complete
**When**: 2026-12-01 12:00 -05:00
**By**: Claude Code Agent (claude-fable-5-2)

**Issue**: #625

### Scope Assessment

**Well-scoped?** No, as one pull request. Wanted 1 (the workspace supports a flat root) stands alone and is what a Jazzy system on one distro needs. Wanted 2 (move a flat system into a distro directory without re-cloning) is a different mechanism and carries open questions 2 and 3. Deliver in two parts: part 1 flat root support, part 2 the move. A first test on a 24.04 machine exercises part 1 only; it could already be run today with `--distro-dirs`, so part 1 is a preference for fewer directory levels, not a blocker.
**Right repo?** Yes for the workspace side (`register_project.sh`, `ros2_colcon/adapter.sh`, `onboard-project`). The move itself, if built as a tool command, belongs to `tools/repos-manifest` (ADR-0022: the part owns its inside); that is part 2.
**Serves**: Workspace goals: the manifest-driven setup of a project root (design section "A project instance is a system directory" in `docs/manifest/design.md`); `docs/design.md#the-design` ros2_colcon route text (docs/design.md:520-535); part's own design `tools/repos-manifest/docs/design.md#more-than-one-distro`.
**Design picture?** Changes `docs/manifest/design.md` "A project instance is a system directory" (:422, "`setup` passes `--distro-dirs` ... so that adding a distro later moves nothing"), `docs/design.md:520` ("a system directory the manifest tool set up with `--distro-dirs`") and, for part 2, `tools/repos-manifest/docs/design.md:100-111` ("The layout is chosen at `init` and cannot be changed afterwards"). The owner's 2026-11-30 request reverses a reasoned choice; the issue records the request, not the new design.
**Dependencies**: none open. Related and not blocking: #631 (setup --distro suggestions), #624 (add-distro suggestions).

Claims in the issue body, checked against source: all three "stands in the way" points hold. `register_project.sh:1167` appends `--distro-dirs --distro` unconditionally; `adapter.sh:1644` does the same for `setup`; `adapter.sh:1005` refuses a root with `resolved/layers.txt`; `add_distro.py:72-76` refuses a flat system; the tool design says the layout cannot change (line 100).

### Open questions: what the docs already answer

1. **Default layout and how it is asked.** Docs answer the current state: `docs/manifest/design.md:422` fixes distro directories for any project with a distro; the tool's default is flat (`tools/repos-manifest/docs/design.md:100`). Left: which default for the workspace (owner, goal: one less directory level against cheap later growth). How it is asked (one layout option on `register_project.sh`, one question in `onboard-project`): host.
2. **Move as tool command or workspace step.** Not answered; the tool design says "cannot be changed afterwards". Wanted 2 already says the move must exist. Host decides: the tool owns the layout and the config's `layout` key, so a tool command (conversion, or `add-distro` doing it on a flat system) is the natural place.
3. **What the move does with old paths.** Not answered for this case. Precedent for worktrees on an old layout: `docs/manifest/design.md:113-117` (worktrees keep the old env script; unpushed work is pushed first, then they are made again). Host: refuse while any clone is dirty or ahead, or while package worktrees exist; regenerate build/install/log and `setup.bash`. Refuse-first is the smallest answer and avoids data-loss cases.
4. **Where a session starts.** Largely answered. ADR-0023 (line 21) concerns "one directory per ROS distro, `<root>/<distro>/`"; a flat root has no subdirectory, so the session starts at the root and ADR-0023 is not triggered. ADR-0024 (line 17): a call on a root with one distro chooses that distro, which covers flat. Left (host): after a part-2 move, a session started at the root keeps working; one started in the old place needs restarting.
5. **Does the registry need the layout.** Answered by the tool design: `status --json` carries `"layout": "flat|distro-dirs"` (`tools/repos-manifest/docs/design.md:1765`) and `config.yaml` records it. Host: the adapter reads it from `.repos-manifest/`; no registry field. (The adapter today infers flat from `layers.txt`, `adapter.sh:1005`; read the config instead.)

Owner-only: question 1's default. Everything else is a mechanism question.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Action needed | The change reverses "distro directories always" in `docs/manifest/design.md:422`, `docs/design.md:520` and the tool design's layout rule; the owner's decision on the default (question 1) is to be recorded and the three design sections updated in the same change (ADR-0017). |
| Only what's needed | Watch | Open questions 3 and 5 invite more than the two Wanted points; keep part 1 to flat support, and part 2 to refuse-first with no merge, rollback or partial-move handling unless he asks. |
| Put each thing at the level it applies to | Watch | The move belongs inside the tool (ADR-0022), not in `register_project.sh`. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0011 / 0012 (adapter contract, worktree composition) | Yes | Adapter verbs and package worktrees must work on a flat root; `env.sh` paths differ. |
| ADR-0022 (a part owns its inside) | Yes | The move command and its design text live in `tools/repos-manifest`. |
| ADR-0023 | Watch | Not triggered by a flat root; part 2 should state that a converted root's session start changes. |
| ADR-0024 | Watch | `session_distro` must answer on a flat root (the one-distro case); needs a test. |
| ADR-0017 | Yes | Design updates listed above. |

### Consequences

- Update `docs/manifest/design.md` (instance section, `setup` row), `docs/design.md:520-535`, the adapter header (`adapter.sh:27-37`), the refusal text at `adapter.sh:578, 725, 802`, and the `register_project.sh:338` message ("--manifest needs --distro").
- Tests for the adapter on a flat root (every verb, package worktrees) and for `register_project.sh` and `onboard-project` with the layout option.
- The tool's flat `Layout:` line (`init.py:58-60`: "A distro cannot be added to this system later") becomes false once part 2 lands.

### Recommendations

- Split into two parts: part 1 flat root support (Wanted 1), part 2 moving a flat system (Wanted 2); a Jazzy test on one machine needs part 1 only.
- Put one question to the owner: the default layout for a one-distro setup (question 1); decide questions 2 to 5 as mechanism, listed for his veto.
- Build part 2 refuse-first (refuse when a clone is dirty or ahead, or a package worktree exists) and nothing more, in line with his direction not to build beyond what he asked.
- Have the adapter read the layout from `.repos-manifest/config.yaml` (or `status --json`), not from `layers.txt` and not from the registry.

### Actions
- [ ] The change reverses "distro directories always" in `docs/manifest/design.md:422`, `docs/design.md:520` and the tool design's layout rule; the owner's decision on the default (question 1) is to be recorded and the three design sections updated in the same change (ADR-0017).
- [ ] Split into two parts: part 1 flat root support (Wanted 1), part 2 moving a flat system (Wanted 2); a Jazzy test on one machine needs part 1 only.
- [ ] Put one question to the owner: the default layout for a one-distro setup (question 1); decide questions 2 to 5 as mechanism, listed for his veto.
- [ ] Build part 2 refuse-first (refuse when a clone is dirty or ahead, or a package worktree exists) and nothing more, in line with his direction not to build beyond what he asked.
- [ ] Have the adapter read the layout from `.repos-manifest/config.yaml` (or `status --json`), not from `layers.txt` and not from the registry.

## Checkpoint

**When**: 2026-12-01 08:15 -05:00
**After**: issue-actions
**Decision**: proceed
**Decided-by**: owner

Asked which layout the workspace uses when it sets up a ros2_colcon root for one distro and nothing is said (options: keep distro directories; flat by default; flat default after part 2; not now), the owner answered: "Flat by default". He was told that until part 2 (the move) is merged, a flat root cannot gain a distro.

Host decisions, listed for his veto: the issue is delivered in two parts (part 1: the workspace supports a flat root and uses it by default for one distro; part 2: moving a flat system into distro directories without cloning again); the move lives in the manifest tool; the adapter reads the layout from the tool (config.yaml / status --json), not from the registry; part 2 refuses first (dirty or ahead clones, package worktrees) and builds no merge, rollback or partial-move handling.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 13:10 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Plan**: `.agent/work-plans/issue-625/plan.md` at `221d2163`

Two parts. Part 1 (this PR, 12 files, no tool change): the adapter reads the layout from config.yaml and makes its four path helpers layout-aware, drops the flat refusal, refuses `setup --distro <other>` on a flat root until part 2; `--distro-dirs` becomes an explicit flag on register_project/register_session_root/adapter setup and one onboard-project question; session_root.sh unchanged; design text updated in the same change. Part 2 (later): `add-distro` moves a flat system, refuse-first.
