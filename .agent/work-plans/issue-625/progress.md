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

## Plan Review
**Status**: complete
**When**: 2026-12-01 08:21 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Verdict**: needs-work

**Issue**: #625 — ros2_colcon: support a root without a directory per distro, and moving it to several distros later
**Plan**: `.agent/work-plans/issue-625/plan.md` at `221d2163`
**Branch**: `feature/issue-625`

Repository: rolker/agent_workspace. Part 1 reviewed as the pull request; part 2 read only for whether part 1 blocks it (it does not: a flat root's worktrees record `distro=<its one distro>`, which stays true after a move).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, part 2 deferred. Cut: the `config.yaml` refusal tests (go with finding 1), the stub tool's flat `add-distro` (the adapter refuses before calling it). |
| Issue alignment | Good | Wanted 1 and the owner's "Flat by default" covered. Serves: manifest-driven setup; `docs/design.md#the-design`, `docs/manifest/design.md#a-project-instance-is-a-system-directory` (checked). |
| File targeting | Needs work | Missed files and messages, findings 3-4. |
| Consequences | Needs work | Findings 2-4. |
| Principle alignment | Concern | The config read breaks a written boundary rule (finding 1). |
| ADR compliance | Good | 0023/0024 hold for flat: sessions at the root or `<root>/<layer>` (subdir=<layer>), `session_distro` answers the one distro; `worktree_enter.sh` exit 3 cannot fire on a flat root. 0022: finding 1. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle/ADR-0022]** Step 1 imports the tool's `read_config` through its venv. `docs/design.md:532` and `adapter.sh:21-22` say the tool is "called by CLI only"; `docs/manifest/design.md:169` and `adapter.sh:54` say the adapter "does not read `config.yaml` or `state.yaml`". Nothing in `.agent/` imports the tool's Python today; the status reader (`adapter.sh:1143`) uses the venv's python3 only for stdlib JSON. No CLI is cheap: `status --json` runs git on every repo and reads a git manifest over the network (`status.py:5`), and `show` resolves. Recommendation: read the layout from the resolved files the adapter already reads, the tool's stated output. Flat means `resolved/layers.txt` exists (`tools/repos-manifest/docs/design.md:315`). The distro comes from its `# distro:` head comment (`design.md:640`, `output.py:68`); `(none)` is refused. This needs no Python and no design change. Nothing resolved means the layout is unknown, and that path already exists (`--sync` runs the tool's sync with no `--distro`).
2. **[Consequences]** In a flat system the tool sets resolved/ aside as `.repos-manifest/.resolved.new-*`/`.old-*` (`output.py` docstring). `_rc_tool_distros` (`adapter.sh:760-779`) sees only `resolved/.<d>.*`. The flat case must count these, or a call during a sync sees no layout.
3. **[File targeting]** Messages that state `<root>/<distro>/` and that a flat root can still reach: `adapter.sh:737, 827-830, 861, 872, 876, 968-970, 578` and the header `:25-60, 349-352`. `.agent/WORKTREE_GUIDE.md:289, 326-339`; `.agent/projects.local.example:51, 56`; `.agent/knowledge/script_reference.md:28` (`init --distro-dirs`); `onboard-project/SKILL.md:302-327` (not only 316); `docs/manifest/roadmap.md:29` ("with a directory per distro").
4. **[Consequences]** Flat puts layer `L` at `<root>/L`, and the default worktrees directory is `<root>/worktrees`. Refuse a flat root that has a layer named `worktrees` (rule 1 already reserves the name for distros).
5. **[Consequences]** `register_project.sh:916` runs before registration and cannot know the layout without a second reader. Word it for both layouts, not "when flat".
6. **[Scope]** The onboarding question (step 6) asks every user about an option the owner did not ask to be offered. Alternative: the dry run states the layout and the `--distro-dirs` way to ask for distro directories. Host's call.
7. **[Tests]** Add flat cases only where the code differs: the four helpers, distro selection, `setup --distro` same/other, the unnamed layer at `<root>`, the set-aside case and finding 4. Run them in one loop over the 14 verbs with one fixture; do not duplicate the distro-dirs suite.

### Summary

Sound split and approach. The layout reader contradicts the adapter's stated boundary, and an easier, conforming source exists. Fix findings 1-4 in the plan, then implement.

### Recommended Actions

- [ ] Read the layout and distro from `resolved/layers.txt` and its `# distro:` head, not `config.yaml` (finding 1)
- [ ] Handle flat set-aside directories (finding 2)
- [ ] Add the missed files and messages (finding 3) and the `worktrees` layer refusal (finding 4)
- [ ] Use layout-neutral wording at `register_project.sh:916` (finding 5); decide the onboarding question (finding 6)

## Checkpoint

**When**: 2026-12-01 08:21 -05:00
**After**: plan
**Decision**: revise
**Decided-by**: host (the plan review's five must-change items and two decisions are mechanism)

Host directions for the revision: (1) the adapter reads the layout from the resolved files it already reads (resolved/layers.txt present means flat; the distro from that file's "# distro:" head comment, "(none)" refused), not from config.yaml and not through the tool's Python; this replaces the host's earlier "reads the layout from config.yaml / status --json", because docs/design.md and the adapter's header say the tool is called by CLI only and the adapter does not read config.yaml. (2) The set-aside resolve directories of a flat system are recognised during a sync. (3) Every place the review lists that states <root>/<distro>/ or init --distro-dirs is corrected. (4) A flat root with a layer named "worktrees" is refused. (5) The note at register_project.sh:916 is worded to hold for both layouts. Scope: the config.yaml refusal tests and the stub tool's flat add-distro are cut. Onboarding asks no new question: its dry run states the layout the root will get and names --distro-dirs as the way to get a directory per distro.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 13:55 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Plan**: `.agent/work-plans/issue-625/plan.md` at `b85582b5`

Revision after the plan review and checkpoint. The adapter reads the layout from `resolved/layers.txt` and its `# distro:` head comment (no config.yaml, no tool Python); flat set-aside `.repos-manifest/.resolved.new-*`/`.old-*` recognised in `_rc_tool_distros`; every `<root>/<distro>/` and `init --distro-dirs` text listed in Files to Change (15 files); a flat layer named `worktrees` refused; `register_project.sh:916` worded for both layouts; onboarding asks nothing new (dry run states layout, names `--distro-dirs`); tests trimmed to one fixture and one 14-verb loop. Part 2 unchanged.

## Checkpoint

**When**: 2026-12-01 08:22 -05:00
**After**: plan
**Decision**: proceed
**Decided-by**: host (manifest-work rule: one plan review)

The revised plan (b85582b5) takes the plan review's must-change items as the host directed; it is not sent to a second plan review.

## Implementation
**Status**: complete
**When**: 2026-12-01 08:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-625 at `c92bae61`

Part 1 of the plan at `b85582b5` (the pull request will say "Part of #625"). Commits: `0401109e` adapter, `bc4093df` registration, `f2cdcc2e` session-root test, `611351a7` docs, `c92bae61` adapter message fix.

- `adapter.sh`: `_rc_tool_layout` (`resolved/layers.txt` means flat; no `resolved/` with `.resolved.new|old-<pid>-<8>` means flat-aside; otherwise distro directories), `_rc_tool_flat_distro` (the `# distro:` line of the head comment), `_rc_tool_flat_select` (one distro for every call; `(none)`, no such line, an invalid name and a layer named `worktrees` refused naming the file; a worktree `distro=` naming another distro refused; flat-aside: `--sync` runs a bare sync, anything else refused). `_rc_manifest_dir`, `_rc_layer_dir` and `_rc_tool_distros` read the layout. `_rc_tool_distro_select` hands a flat root to that function. The flat refusal and `_rc_tool_unusable`'s `init` case are removed. `setup --distro <other>` on a flat root exits 1 before the tool runs. `setup --manifest ... [--distro-dirs]` is passed to `init` only when given. The header and the messages that named `init --distro-dirs` or `<root>/<distro>/` are updated. No config.yaml read, no tool Python, no change under `tools/repos-manifest/`.
- `register_project.sh` and `register_session_root.sh` take `--distro-dirs` (it needs `--manifest`). The dry-run init line has no `--distro-dirs` by default. The repeated-`--distro` message and the set-up note cover both layouts. `registration.conf` comment updated.
- Docs (ADR-0017): `docs/manifest/design.md` (instance section with the owner's "Flat by default", 2026-12-01, both trees and what waits for part 2; a flat-root bullet; setup row; tool-route text), `docs/design.md` (tool-route bullet and a change-log row), `roadmap.md:29`, `WORKTREE_GUIDE.md`, `projects.local.example`, `script_reference.md` rows 28 and 29, and `onboard-project` (asks nothing new; it states the layout and names `--distro-dirs`; a session at a flat root starts at the root or in a layer directory).
- Tests: `test_tool_flat_root` (a flat fixture in `make_tool_root --flat`; a loop over the 14 verbs; the helpers, distro selection, `setup --distro` for the same and another distro, the unnamed layer at the root, set-aside, `worktrees`), `test_tool_real_flat_root` (the real tool), and `--distro-dirs` cases in the register suites. A flat root and its layer directory are tested in `test_session_root.sh`. The old flat-refusal test is removed. The only existing assertions changed are those that stated the old default or the old message text.

Suites, each run with bash:
- `test_ros2_colcon.sh`: 1601 passed, 0 failed, 0 skipped (vcs present, so the real-tool tests ran)
- `test_register_project.sh`: 426 passed, 0 failed. `test_register_session_root.sh`: 100 passed, 0 failed. `test_session_root.sh`: 105 passed, 0 failed. `test_adapter.sh`: 267 passed, 0 failed. `test_skill_paths.sh`: 266 passed, 0 failed.
- Suites that name the changed scripts:
  - `test_script_tests_hook_scope.sh`: 383 passed, 0 failed after `c92bae61`. Before it, 3 failed on the hub guard, because `adapter.sh` named `register_project.sh`.
  - Run before `c92bae61`, which changed only a message: `test_project_registry` 423/0, `test_worktree_create` 113/0, `test_fresh_clone_no_project` 26/0, `test_project_integration_audit` 286/0 and `test_validate_workspace_stale` 126/0.
  - `test_project_file`: one run had 1 failure ("interrupt: temporary file removed"). A second run passed 701/0, as the base commit does. This change does not touch it.
- `pre-commit run --files` on every changed file, with `SKIP=validate-script-tests`: passed (adapter contract, design anchors, shellcheck). The full pass is left to the host.

Found beyond the plan: `docs/manifest/design.md` :111, :169, :267, :361, :410, :448-451, :470, :574 and :608. In `adapter.sh`: `_rc_refuse_removed_source` (where `init` clones), and the comments on `_rc_tool_sync`, `_rc_tool_build` and `adapter_test`. Also `register_project.sh`'s `M_OPTS` list, `register_session_root.sh`'s "go with --manifest" message, and the `script_reference.md` row 29. Left as they are: ADR-0023 and ADR-0024 (records); `worktree_enter.sh:340` (exit 3 cannot fire on a flat root); `WORKTREE_GUIDE.md:289` and the adapter's several-distro messages (only distro-directory roots reach them); `projects.local.example`'s sentence that `--manifest` takes only a local file, out of date since issue 615 and not this issue's.

Deviations: the refusal says "register a new, empty <dir> with --manifest <file> --distro <x>" and does not give the script's name (see the hook-scope result above). The set-up refusal puts its layout sentence before "To add a distro...: <cmd>", so the command stays last on its line, where a test runs it. The real-tool flat test was added beyond the plan. Identity: my runtime model ID instead of the one in the handoff.

### Open
- Only the layer name `worktrees` is checked for a clash at a flat root's top level, as planned.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 09:00 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Verdict**: changes-requested

**Branch**: feature/issue-625 at `b2408ac9`
**Base**: main
**Depth**: Standard (reason: manifest-work lighter level, one review round; 17 files, ~1050 lines, skill and design docs touched)
**Must-fix**: 2 | **Suggestions**: 9
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix (both mechanical); first round always re-reviews after fixes

Cross-model: codex complete; gemini complete. Claude adversarial: complete (read-only, ran nothing). Static: shellcheck --severity=warning clean on the 7 changed shell files. Confirmed by running fixtures built from test_ros2_colcon.sh (scratchpad driver); the full suite was not run.

### Findings
- [x] (must-fix) The flat `worktrees`-layer refusal also fires in `--sync` mode and names no sync step: after the layer is renamed in the manifest, `adapter sync` and `setup` still refuse (ran: tool not called). Skip the check for `--sync`, or name `_rc_tool_sync_step` in the message (codex, gemini, confirmed) — `.agent/project_types/ros2_colcon/adapter.sh:1119-1122`
- [x] (must-fix) The `--flat` fixture writes `layout: flat1` (`${flat:+flat}${flat:-distro-dirs}`; ran: grep shows flat1) — `.agent/scripts/tests/test_ros2_colcon.sh:2602`
- [x] (suggestion) `_rc_setup_already_refusal` on a flat root still prints `setup --distro <distro>` as the way to add a distro, which that root refuses; the adapter can read the layout here — `.agent/project_types/ros2_colcon/adapter.sh:1675`
- [x] (suggestion) `resolved/layers.txt` beside `resolved/<d>/` is silently read as flat (ran: `repos` says "no package repos found (run: adapter setup)"); refuse both together — `.agent/project_types/ros2_colcon/adapter.sh:_rc_tool_layout` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) Swap race in `_rc_tool_layout`: re-check `resolved/layers.txt` before falling back to `dirs` (codex, gemini) — `.agent/project_types/ros2_colcon/adapter.sh:_rc_tool_layout` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) A flat root whose first resolve never finished reads as `dirs`: refusal says "no directory under resolved/", and `setup --distro <its distro>` goes to add-distro, which gives the wrong advice — `.agent/project_types/ros2_colcon/adapter.sh:_rc_tool_setup_distro` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) The `worktrees` collision check uses the literal name, not the registered worktrees directory — `.agent/project_types/ros2_colcon/adapter.sh:1119` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) An unreadable `layers.txt` is reported as having no `# distro:` line (gemini) — `.agent/project_types/ros2_colcon/adapter.sh:_rc_tool_flat_distro` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) A user naming several distros should get `--distro-dirs` (docs/manifest/design.md step 4 says so); the skill passes it only on an explicit ask — `.claude/skills/onboard-project/SKILL.md:286` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) "What it reads" bullet still names only `resolved/<distro>/` and `<root>/<distro>/<layer>`; and a list continuation line lost its indent — `docs/manifest/design.md:170,656` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) The `--manifest` takes only a local file sentence is out of date since issue 615 (left on purpose, pre-existing) — `.agent/projects.local.example:55` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)

## Implementation
**Status**: complete
**When**: 2026-12-01 09:07 -05:00
**By**: Claude Code Agent (claude-fable-5-2)

**Branch**: feature/issue-625 at `b690126b`
**Addressed**: Local Review (Pre-Push) at `b2408ac9` (2026-12-01 09:00 -05:00)
**Commits**: 40568a27, dda924a4, b690126b

### Actions
- [x] (must-fix) The flat `worktrees`-layer refusal no longer runs for `--sync` (adapter `sync` and `setup` reach the tool's sync), and it now says: rename the layer in the manifest, then run `cd <root> && <tool> sync`. Test: worktrees layer in layers.txt, manifest changed, `sync` and `setup` reach the stub tool; the printed command run as printed reaches it too — `.agent/project_types/ros2_colcon/adapter.sh:_rc_tool_flat_select`
- [x] (must-fix) The tool-root fixture writes `layout: flat` or `layout: distro-dirs` and a `distros:` mapping, matching `repos_manifest.system.config_text` (checked by calling it for both layouts) — `.agent/scripts/tests/test_ros2_colcon.sh:make_tool_root`
- [x] (suggestion, raised to must-fix by the host) `_rc_setup_already_refusal` prints `setup --distro <distro>` only on a root with a directory per distro (the existing test runs that printed command: sync --distro fakefox2, and add-distro fakefox2 on a one-distro root); on a flat root it prints no command and says the root holds one distro and cannot gain another (tested for `setup --distro fakefox2 --role dev` and `setup --manifest ... --distro fakefox2`; `setup --distro fakefox2` on that root is refused, tested above it) — `.agent/project_types/ros2_colcon/adapter.sh:_rc_setup_already_refusal`
- [x] `resolved/layers.txt` beside `resolved/<d>/` — `adapter.sh:_rc_tool_layout` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] Swap race in `_rc_tool_layout` — `adapter.sh:_rc_tool_layout` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] Flat root whose first resolve never finished reads as `dirs` — `adapter.sh:_rc_tool_setup_distro` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] `worktrees` collision check uses the literal name — `adapter.sh:1119` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] Unreadable `layers.txt` reported as no `# distro:` line — `adapter.sh:_rc_tool_flat_distro` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] Several distros should get `--distro-dirs` — `.claude/skills/onboard-project/SKILL.md:286` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] "What it reads" bullet and a lost indent — `docs/manifest/design.md:170,656` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] `--manifest` local-file sentence out of date — `.agent/projects.local.example:55` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)

### Checks
- `bash .agent/scripts/tests/test_ros2_colcon.sh`: Results: 1617 passed, 0 failed, 0 skipped (run once, on the final content before it was split into the three commits)
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: 383 passed, 0 failed
- `pre-commit run --files adapter.sh test_ros2_colcon.sh` (SKIP=validate-script-tests): all passed
- Full pre-commit pass over the branch left to the host.

## Checkpoint

**When**: 2026-12-01 09:22 -05:00
**After**: publish
**Decision**: publish
**Decided-by**: owner

The full pre-commit pass (no SKIP) at b9abb470 passed 53 of 54 script suites; the one failure is test_plugin_manifest.sh, marked as leaving an entry behind in TMPDIR (its "claude plugin validate" step leaves a claude-1000 folder). It fails the same way on main and the branch does not touch it. Asked "Publish issue 625 part 1 with this one unrelated failure?", the owner answered: "Publish, and open an issue (Recommended)" (publish; the host opens an issue for the leftover folder; a full pass whose only failure is that test counts as passed for the rest of this session). After the pass, main (pull request 633, files under tools/repos-manifest and issue 624's records only) was merged into the branch; the pass was not run again.

The fix pass (40568a27, dda924a4, b690126b) fixed the review's two must-fix items and a third the host raised from suggestion (the set-up refusal printed a command a flat root refuses). It is not sent to a second review round (manifest-work rule: fix pass, no second round). Outside reviewers in the round: Gemini ran, Codex ran, both with findings of substance. Copilot: not requested (owner, 2026-11-30).

Suggestions, deferred by the fix pass, for the owner at the merge question:

- **S1** resolved/layers.txt beside resolved/<d>/ is read as flat without a word; refuse both together — .agent/project_types/ros2_colcon/adapter.sh:_rc_tool_layout
- **S2** Swap race in _rc_tool_layout: check resolved/layers.txt again before falling back to distro directories — .agent/project_types/ros2_colcon/adapter.sh:_rc_tool_layout
- **S3** A flat root whose first resolve never finished reads as distro directories, and setup --distro <its distro> then gives the wrong advice — .agent/project_types/ros2_colcon/adapter.sh:_rc_tool_setup_distro
- **S4** The worktrees collision check uses the literal name, not the registered worktrees directory — .agent/project_types/ros2_colcon/adapter.sh:1119
- **S5** An unreadable layers.txt is reported as having no "# distro:" line — .agent/project_types/ros2_colcon/adapter.sh:_rc_tool_flat_distro
- **S6** A user naming several distros should get --distro-dirs; the skill passes it only on an explicit ask — .claude/skills/onboard-project/SKILL.md:286
- **S7** The "What it reads" bullet still names only the per-distro paths, and a list line lost its indent — docs/manifest/design.md:170,656
- **S8** The "--manifest takes only a local file" sentence is out of date since issue 615 (older than this branch) — .agent/projects.local.example:55

## Local Review
**Status**: complete
**When**: 2026-12-01 09:25 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Verdict**: approved

**PR**: #634 at `276af67e`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 5

Cross-model: codex complete (EXIT=0; title, URL and diff only). Lead checked each Codex must-fix against the source and rated both suggestions (below). Lead also read the unreviewed fix pass (40568a27, dda924a4, b690126b): no must-fix. Ran: `test_ros2_colcon.sh` at 276af67e, 1617 passed, 0 failed.

### Findings
- [ ] (suggestion) The flat collision check covers only a layer named `worktrees`, not a registered `--worktrees` path that is a layer's directory (`--worktrees <root>/core`). Codex rated it must-fix; downgraded: register_project.sh has no overlap check for either layout (`--worktrees <root>/<distro>` on a root with a directory per distro is the same case), so it is not a regression, and the default path is guarded. Fixing it means checking the registered path against every layer directory — `.agent/project_types/ros2_colcon/adapter.sh:1122`
- [ ] (suggestion) Swap race in `_rc_tool_layout`: when `layers.txt` is missing mid-swap and `resolved/` is back by the next test, a flat root reads as `dirs` (code read at 867-879; not reproduced, the window is two renames). Codex rated it must-fix; downgraded: the call then fails loud (a layer taken as a distro, refused by the tool or by `_rc_tool_read_layers`), with no write, and a rerun works. Re-check `layers.txt` before printing `dirs` — `.agent/project_types/ros2_colcon/adapter.sh:867`
- [ ] (suggestion) The worktrees-layer refusal says rename then sync; if init already cloned into `<root>/worktrees`, the tool will not move those checkouts by itself, so say to follow the tool's move instructions (codex) — `.agent/project_types/ros2_colcon/adapter.sh:1125`
- [ ] (suggestion) Fix pass 40568a27: `--sync` now skips the worktrees-layer check even before the manifest is renamed, so the adapter's sync runs the tool, which writes that layer into `<root>/worktrees`; the same as running the tool by hand, but the adapter no longer stops it (lead) — `.agent/project_types/ros2_colcon/adapter.sh:1122`
- [ ] (suggestion) Fix pass b690126b: a flat root whose first resolve never finished reads as `dirs`, so the set-up refusal prints `setup --distro <distro>`, which that root then cannot use for another distro (lead) — `.agent/project_types/ros2_colcon/adapter.sh:1684`

## Integrated Review
**Status**: complete
**When**: 2026-12-01 09:29 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Reviews-read**: none

**PR**: #634 at `4a11663f`
**Sources**: 3 (Local Review @ `276af67e` (covers 4a11663f via bookkeeping), Local Review (Pre-Push) @ `b2408ac9` deferred suggestions S1-S8 via the Checkpoint, CI rollup); no PR reviews or comments
**Cross-source confirmations**: 3 (pre-push and cold read raise the same swap race, unfinished first resolve, and worktrees collision check)
**CI**: pending

Verdict: approved, 0 must-fix. Ran `test_ros2_colcon.sh` at 4a11663f: 1617 passed, 0 failed. Checked: first setup from a manifest with a layer named `worktrees` is the tool's init, which the adapter never gated before or after 40568a27, so init clones into `<root>/worktrees/src` either way; the check reads resolved/layers.txt, so before the fix it stopped only a sync of a root already holding that layer. Package worktrees (`issue-*`, `skill-*` globs in worktree_list/remove/_worktree_helpers) and colcon (explicit --base-paths) do not collide with the layer's src/build/install, and every verb but sync/setup still refuses. Not worse than before; suggestion. Unfinished first resolve: reachable only when init is stopped between writing config.yaml and resolved/; the printed `setup --distro` goes to add-distro, which the tool refuses for a flat config (add_distro.py:73), no write; wrong advice, harmless; suggestion. Codex downgrades upheld.

### Findings
- [x] (cross-confirmed, suggestion) Swap race: re-check resolved/layers.txt before printing `dirs` — `.agent/project_types/ros2_colcon/adapter.sh:867` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (cross-confirmed, suggestion) Flat root whose first resolve never finished reads as `dirs`; set-up refusal prints `setup --distro <distro>` (tool refuses it); the way out is `setup`/sync — `.agent/project_types/ros2_colcon/adapter.sh:1684` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (cross-confirmed, suggestion) Worktrees collision check uses the literal name, not the registered worktrees path (`--worktrees <root>/core`); pre-existing for distro dirs too — `.agent/project_types/ros2_colcon/adapter.sh:1122` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (suggestion, Local Review) `--sync` skips the worktrees-layer check before rename too; adapter no longer stops the tool writing `<root>/worktrees` — `.agent/project_types/ros2_colcon/adapter.sh:1122` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (suggestion, Local Review) Worktrees-layer refusal should say the tool will not move checkouts already in `<root>/worktrees` — `.agent/project_types/ros2_colcon/adapter.sh:1125` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (suggestion, Pre-Push S1) resolved/layers.txt beside resolved/<d>/ read as flat silently — `.agent/project_types/ros2_colcon/adapter.sh:867` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (suggestion, Pre-Push S5) Unreadable layers.txt reported as no '# distro:' line — `.agent/project_types/ros2_colcon/adapter.sh:886` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (suggestion, Pre-Push S6) Several distros should get --distro-dirs — `.claude/skills/onboard-project/SKILL.md:286` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (suggestion, Pre-Push S7) "What it reads" bullet and a lost indent — `docs/manifest/design.md:170` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))
- [x] (suggestion, Pre-Push S8) --manifest local-file sentence out of date — `.agent/projects.local.example:55` (deferred: owner said merge; recorded on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572))

### False positives
- (Codex) Worktrees path vs layer directory is must-fix — not a regression: register_project.sh has no overlap check for either layout, the default path is guarded; kept as a suggestion above
- (Codex) Swap race is must-fix — the misread fails loud (a layer taken as a distro is refused by the tool or _rc_tool_read_layers), writes nothing, and a rerun works; kept as a suggestion above

## Checkpoint

**When**: 2026-12-01 09:47 -05:00
**After**: merge
**Decision**: merge
**Decided-by**: owner

Told that triage found no must-fix and ten open suggestions on pull request 634 and that the host was waiting for CI before the merge question, the owner said: "CI has been flakey so merge without ci". The merge is run with merge_pr.sh --no-wait on his word for this merge; at that moment 6 of 10 checks had passed and 4 were pending (Lint in one run, the tool's tests on Python 3.10 and 3.14). The ten suggestions were not listed to him one by one before his answer; they are deferred and recorded as a comment on issue 625 itself (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7314827572), which stays open for part 2, and are listed in the hand-back.

## Checkpoint

**When**: 2026-12-01 10:02 -05:00
**After**: plan
**Decision**: revise
**Decided-by**: host (part 1 merged as pull request 634; the plan names part 2 in one line only, so it is not a reviewed plan to implement)

The owner started this part: "start part 2 of 625". Part 2: a flat system is moved into a directory for its distro without cloning again, in the manifest tool, so that a flat root can gain a second distro. Host directions for the plan: the tool's add-distro does the move when run on a flat system (it shows what will move and asks, with --yes as today), then adds the distro; it refuses first, with nothing changed, when a clone has uncommitted or unpushed work or when the workspace's package worktrees exist under the root; no rollback, merge or partial-move handling beyond leaving a stopped move resumable or plainly reported; build, install and log directories and setup.bash are not moved but made again; the adapter's flat-root refusal for setup --distro <other> is replaced by calling the tool; the texts that say a flat root cannot gain a distro are corrected.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 10:15 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Plan**: `.agent/work-plans/issue-625/plan.md` at `bcf9ca99`

Revision for part 2 (part 1 marked delivered, pull request 634). The tool's add-distro, run on a flat system with one distro, refuses first (tracked changes, unpushed commits, linked work trees in a clone, a held distro lock, an existing target), then under the distro's lock moves each layer directory and the resolved files into <root>/<distro>/, removes build/install/log and the build record, flips config.yaml's layout, and adds the distro; a marker file (.repos-manifest/moving.yaml) makes a stopped move resumable by running add-distro again and makes every other command refuse meanwhile. sync and build re-read config.yaml under their lock. The adapter calls add-distro instead of refusing; every "cannot gain a distro" text is corrected. One PR.

## Plan Review
**Status**: complete
**When**: 2026-12-01 10:11 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Verdict**: needs-work

**Issue**: #625 — ros2_colcon: support a root without a directory per distro, and moving it to several distros later
**Plan**: `.agent/work-plans/issue-625/plan.md` at `bcf9ca99`
**Branch**: `feature/issue-625`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Wanted 2 only; one PR is right (the end-to-end test needs tool and adapter). The adapter's marker routing to add-distro goes with finding 1. |
| Issue alignment | Needs work | Serves: "manifest-driven project setup (README, Workspace goals); `docs/manifest/design.md#a-project-instance-is-a-system-directory`; `tools/repos-manifest/docs/design.md#more-than-one-distro`". Adapter step 7 contradicts the host's decision (finding 1). |
| File targeting | Good | Every "cannot gain" text listed. |
| Consequences | Needs work | Manifest path inside a moved layer missed (finding 2). |
| Principle alignment | Needs work | Resume depends on the manifest (finding 3); removal order makes resume look in two places (finding 5). |
| ADR compliance | Good | 0017, 0022, 0023 handled. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment]** plan.md:32, :71, :120 — the host decided that on a flat root `setup --distro <other>` refuses and prints `cd <root> && <tool> add-distro <other>`, never `--yes`. Replace step 7: refuse exit 1 with that command; with `moving.yaml`, `_rc_tool_usable` refuses every verb naming the same command (no routing of `setup --distro` to the tool). `_rc_setup_already_refusal` on flat names the tool command. Adapter tests: refusal text; the real-tool test runs the tool's `add-distro` directly, then adapter `sync`/`repos`/`build` in each distro. Drop open question :120.
2. **[Consequences]** `config.manifest` is a path relative to `<root>` or absolute (`cli.py:126`, `init.py:147`); a manifest inside a layer's clone (likely for project11) is unreadable after the move. Refuse before the question when the recorded path resolves inside a moving entry (or rewrite it in step 6; refusing is simpler).
3. **[Principle]** plan.md:29 — resume must finish the move from the marker alone, before any manifest read, tool check, resolve or question; otherwise an offline git manifest leaves the system refused by every command with no way forward. Record the new name in the marker (`adding: <name>`) so every refusal names the exact command.
4. **[Safety]** Rename fails on a mount point (EBUSY) or across devices; a stop there is permanent. Before the question, refuse an entry whose `st_dev` differs from `<root>`'s or that cannot be renamed (parent not writable).
5. **[Order]** Rename first, then remove `build/ install/ log/` at the new place: removal then looks in one place on resume, and nothing is deleted before the renames are known to work. Keep `built-<d>.yaml` removed first.
6. **[Checks]** Check every `.git` found under each moving entry, not only manifest/state repos (covers user-added and nested repos, :122). Say in the design: untracked files and submodules (relative gitdir) move fine; `--remotes=origin` with no origin counts every commit as unpushed, so name "no origin" in the refusal. Name what happens when `<name>` equals a layer name or `src` (free after the move; check against the post-move tree).
7. **[Tests]** Add a stop between two layer renames and a stop mid-removal; the target-and-source-both-exist report; the manifest-inside-layer refusal; resume with the manifest unreachable.

### Summary

The marker is the least correct machinery: without it a pre-move flat `sync` would re-clone into half-moved paths; the re-read of config under the distro lock in sync/build is required too. Locks are sound (lock of `d` taken non-blocking first, config lock inside, nothing takes them the other way; `state.lock` untouched). Revise for findings 1-5 before implementing.

### Recommended Actions

- [ ] Rewrite step 7 and its tests per the host's decision (finding 1).
- [ ] Add the manifest-path and same-device refusals (2, 4).
- [ ] Resume from the marker alone; record `adding:` (3).
- [ ] Reorder: renames, then output removal (5); update the stop table.
- [ ] Checks and tests of findings 6-7.

## Checkpoint

**When**: 2026-12-01 10:12 -05:00
**After**: plan
**Decision**: revise
**Decided-by**: host (the plan review's items are mechanism; the one question about deleting data was the owner's and is answered below)

Owner's answer. Asked what the move should do with the existing build/, install/ and log/ directories (options: remove them; move them along; refuse if they exist; not now), told that they hold absolute paths to the old location and that a full rebuild follows either way, the owner answered: "Remove them (Recommended)": the move deletes them after its checks pass and after its question, which says so plainly and says a full rebuild follows.

Host directions for the revision. (1) Adapter: on a flat root, setup --distro <other> does not run the move; it exits 1 and prints the tool command for the user to run (cd <root> && <tool> add-distro <other>); while the marker exists the adapter refuses every verb and names the same command. (2) The manifest's recorded path: when it lies inside a directory that moves, the same config rewrite records its new location; when it cannot be mapped, the move refuses before the question. This replaces the review's "refuse", which would block a root whose manifest file is kept in one of its own repos. (3) A rerun finishes the move from the marker alone, before any manifest read, resolve or question; the marker records the distro being added so every refusal names the exact command. (4) Before the question, refuse any entry to be moved that is on another filesystem than the root. (5) Renames first, then build/, install/ and log/ are removed at their new place; the built record is removed first. (6) Every .git under each moving directory is checked, not only the repos the manifest or state names; the design states that untracked files and submodules move, that a clone with no origin counts as unpushed and the refusal says "no origin", and that the new distro's name is checked against the tree after the move. (7) The tests the review lists are added.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 10:24 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Plan**: `.agent/work-plans/issue-625/plan.md` at `034e4228`

Part 2 revised to the plan review and the checkpoint's seven directions. The adapter never runs the move: on a flat root `setup --distro <other>` exits 1 naming `cd <root> && <tool> add-distro <other>`, and every verb refuses so while `moving.yaml` exists. The tool's add-distro refuses before the question for an existing target, a name taken in the post-move tree, an entry on another device, any `.git` under a moving entry with tracked changes, unpushed commits ("no origin" named), linked work trees or absolute paths inside a moving entry, and paths recorded under the root that cannot be mapped; a local `config.manifest` inside a moving entry is rewritten. The question says build/install/log are removed and a full rebuild follows. Order: marker (holds distro, adding, move list, the config to write), built record and setup.bash, renames, output removed at its new place, config, setup. A rerun finishes from the marker alone before any manifest read. Tests added for each stop, both-paths, manifest in a layer, resume with the manifest unreachable; other filesystem only by monkeypatch.

## Checkpoint

**When**: 2026-12-01 10:16 -05:00
**After**: plan
**Decision**: proceed
**Decided-by**: host (manifest-work rule: one plan review)

The revised part 2 plan (034e4228) takes the plan review's items as the host directed and the owner's "Remove them (Recommended)"; it is not sent to a second plan review. On the planner's open question (a registered worktrees path inside a layer would move with that layer): not handled in this part; existing package worktrees are git worktrees of the clones and are refused by the linked-worktree check.

## Implementation
**Status**: complete
**When**: 2026-12-01 10:47 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Branch**: feature/issue-625 at `0480ae9f`

Part 2 of the plan at `034e4228`.

- `b7af7418` repos-manifest: `add-distro <name>` on a flat system with one distro moves it into `<system>/<distro>/` by renames, then adds `<name>`; refusals before the one question list every case found (targets, the name in the tree after the move, links, other filesystem, not writable, every `.git` below a moving entry: tracked changes, commits not on origin or "no origin", linked work trees, a linked work tree itself, git paths and remote urls that would name another place, unmappable recorded paths, the distro's lock). The manifest's path is rewritten when it moves. Order: lock, checks again, `moving.yaml`, record and tool `setup.bash`, renames, resolved, output removal, `config.yaml`, `setup.bash`, marker removed; then today's add. A rerun finishes from the marker alone; `read_config` refuses every other command (init included), naming `add-distro <adding>`. `sync` and `build` read `config.yaml` again under the distro's lock. `FLAT_LAYOUT_LINE`, init's set-up refusal, tool design ("On a flat system", refusals, commands, config table, tree) and README.
- `0480ae9f` repos-manifest: the move's refusals mask urls (found by `test_url_messages.py` in the full run).
- `b9d89a1c` ros2_colcon: flat `setup --distro <other>` exits 1 and prints `cd <root> && <tool> add-distro <other>`, never running it; `moving.yaml` makes every verb that reads the root refuse naming `add-distro <adding>`; flat set-up refusal names `add-distro <distro>`; header, registration text, onboard-project, `docs/manifest/design.md`, `docs/design.md` (+ changelog row).

### Stop points and their tests (`test_add_distro_flat.py`)
Each stops, checks `sync`, `build`, `status`, `show`, `init` and `add-distro humble` refuse naming `add-distro rolling` with nothing changed, reruns, and compares the end state with an uninterrupted run:
- after steps 2-7: `test_a_stop_after_a_step_is_finished_by_add_distro[_write_marker|_remove_record_and_setup|_move_entries|_move_resolved|_remove_output|_write_config]`
- after step 8: `test_a_stop_after_the_last_step_leaves_a_system_add_distro_adds_to` (marker gone: no refusal; rerun adds)
- between two renames: `test_a_stop_between_two_renames`
- partway through a removal: `test_a_stop_partway_through_the_removal`
- source and target both there: `test_both_a_source_and_its_target_stop_the_resume`
- resume with the manifest unreachable: `test_a_resume_reads_no_manifest_before_the_move_is_finished`
- before the marker (steps 0-1): the refusal tests and `test_the_question_names_the_move_and_no_changes_nothing`.

A link named `build` (in a layer and at the root) pointing outside: refused before the question, target untouched (`test_a_link_named_build_is_refused_and_not_followed`); one that appears during a stopped move stops the resume without following it (`test_a_link_that_appears_at_build_during_a_stopped_move_is_not_followed`). Chosen: refuse-first.

### Checks
Tool tests ran the branch's code (`repos_manifest.__file__` is this worktree's `src/`); pytest-xdist is not installed, so the whole suite ran once without `-n`.
- `PYTHONPATH=tools/repos-manifest/src pytest tools/repos-manifest/tests` (whole suite): 2205 passed, 1 failed (`test_url_messages.py` on `add_distro.py`), fixed in `0480ae9f`; then `test_url_messages.py` + `test_add_distro_flat.py` + `test_add_distro.py`: 126 passed, and `test_url_messages.py` + `test_add_distro_flat.py` again after the line wrap: 94 passed. The other files were not rerun after that commit (message text only).
- `test_add_distro_flat.py` (new): 34 tests in that count, all passed.
- `bash .agent/scripts/tests/test_ros2_colcon.sh`: 1689 passed, 0 failed, 0 skipped (before `0480ae9f`, which changes only tool message text), `test_tool_real_flat_root_add_distro` among them.
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh`: 383 passed, 0 failed.
- `test_register_project.sh`: 426 passed, 0 failed; `test_skill_paths.sh`: 266 passed, 0 failed.
- `pre-commit run --files <changed files>` (SKIP=validate-script-tests): passed. Full pre-commit pass left to the host.

### Deviations
- `add-distro` of a name other than the marker's is refused (naming the marker's), per the host's brief; the plan's step 6 had it add the name given.
- `init` with a marker refuses naming `add-distro <adding>` (the plan said its check reads past the marker).
- `install`, `scope_for_pr` and `project_root` are not refused while `moving.yaml` is there: they do not go through `_rc_tool_usable` and read nothing of the tool's (`project_root` keeps a session startable at the root). Documented in the adapter header and both design docs.
- Added refusals not in the plan's list: an entry that is a link, a directory that is not writable (renaming a directory into another needs it), the system directory not writable.

### Places corrected beyond the plan's list
init's set-up refusal now names `add-distro <name>` for a flat system with a distro; `docs/manifest/design.md`'s verb table `setup` cell; tool design "More than one distro" advice, `Adding a distro` first sentence, the lock sentence, the `sync` and `build` lock paragraphs, "What is built".

### Wanted points
Both delivered: Wanted 1 by pull request 634; Wanted 2 by these commits. The pull request can say "Closes #625".

### Open
- A layer named as the distro (`<root>/<d>` is then a layer directory) is refused as "exists"; renaming through a temporary name would allow it.
- A registered `worktrees=` inside a layer directory moves with it (host: not handled in this part).
- `sync` now refuses a distro when any change was made to `config.yaml` between its read and the lock, such as another distro added by `add-distro` meanwhile (the plan's step 7 as written).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 10:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-625 at `0e93bc55`
**Base**: origin/main
**Depth**: Deep (reason: moves a user's source trees and deletes directories; 21 files, +2269 -196; host asked for the deepest level)
**Must-fix**: 5 | **Suggestions**: 9
**Round**: 1 | **Ship**: continue — round 1: 5 must-fix; first round always re-reviews after fixes

Specialists: static (pre-commit ran on the changed files by the implementer; not rerun), governance, plan drift, Claude adversarial (fresh subagent, ran probes), cross-model gemini (completed, EXIT=0) and codex (completed, EXIT=0). Tests at the head: `test_add_distro_flat.py`, `test_add_distro.py`, `test_url_messages.py`, `test_sync.py`, `test_build.py`, `test_init.py`, `test_init_refusals.py`: 505 passed; `test_ros2_colcon.sh`: 1689 passed, 0 failed, 0 skipped. Probes (scratch tests, not committed) confirmed findings 1, 3 and 4 by running them.

### Findings
- [x] (must-fix) False "Nothing was changed." after this run moved the system: declining the question after a resume (ran it: "Moved distro jazzy ..." then "Nothing was changed."), `_planned`'s resolve failure after a resume or after the move, and `_record_and_sync`'s refusals after the move; word them from `run.moved`, set it on resume too, and test resume-then-decline — `tools/repos-manifest/src/repos_manifest/add_distro.py:956`, `:903`, `:979`
- [x] (must-fix) The resume replays a marker read before the distro's lock: a second run that read `moving.yaml` while the first was finishing takes the lock after it and replays the steps on the finished system (renames `resolved/<added>` into `resolved/<distro>/`, deletes build output made since, rewrites `config.yaml` without the added distro, then fails unlinking the marker); read and compare the marker again under the lock (codex; confirmed by reading) — `tools/repos-manifest/src/repos_manifest/add_distro.py:832-840`, `:917-925`
- [x] (must-fix) The manifest's path is mapped when the move breaks it: an absolute link inside a moving layer to a file inside it (ran it: the move completes, config.yaml names `jazzy/core/m.yaml`, a dangling link, and `sync` of jazzy then fails "not found"; the design says a manifest reached through a link is refused), and a manifest below a layer's `build/`, `install/` or `log/` (mapped, then deleted at step 6; codex, by reading); refuse both before the question — `tools/repos-manifest/src/repos_manifest/add_distro.py:401-418`, `:476-483`
- [x] (must-fix) A non-directory at a named layer's path passes the checks, is moved, and step 6 stops with "Not a directory" on every rerun, while the message says the rerun finishes it (ran it: two runs, same stop; gemini); refuse a non-directory layer entry before the question — `tools/repos-manifest/src/repos_manifest/add_distro.py:578-608`, `:695-710`
- [x] (must-fix) The other-filesystem check covers only the top entries: a mount below a layer's `build/`, `install/` or `log/` is emptied by `shutil.rmtree` across the mount, then the rmdir fails EBUSY on every rerun; refuse an output directory with a mount below it (codex; by reading) — `tools/repos-manifest/src/repos_manifest/add_distro.py:592`, `:707-708`
- [x] (suggestion) The resume trusts `moving.yaml`'s `move` list: a hand-added name (adversary ran it) is renamed into `<distro>/` and its `build/` deleted; keep only recorded layers and reserved names — `add_distro.py:196-207`, `:747-763`
- [x] (suggestion) `git_problems` walks into `build/`, `install/`, `log/` (removed anyway), so a `.git` in colcon output (FetchContent) can refuse the move — `add_distro.py:384-392` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) `.repos-manifest/resolved` as a link or non-directory is not checked before the question; the move stops at step 5 — `add_distro.py:570`, `:736-744` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) Stop line: `run.moving` is set before the marker is written and cleared after it is removed, so a signal there reports a stopped move that is not — `add_distro.py:825`, `:795` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) `unchanged_under_lock` compares the whole config: a concurrent `add-distro` of another distro makes the later distros of a plain `sync` report ERROR; compare layout, manifest and the run's own distro, and "while this command started" is not true mid-run — `system.py:281-292` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) Adapter: `setup --manifest ...` and `setup --distro <x>` with other options reach `_rc_setup_already_refusal` without the marker check, printing a generic `add-distro <distro>` — `.agent/project_types/ros2_colcon/adapter.sh:1701-1709` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) Adapter: `sed 's/^adding: *//'` keeps YAML quotes (`'yes'`, `'on'`), so the command shows `<distro>` — `.agent/project_types/ros2_colcon/adapter.sh:1163` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) Run from inside a layer's `build/`: step 6 removes the current directory before the add's sync — `add_distro.py:747-763` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] (suggestion) "a add-distro of distro ..." in the lock refusal; `lock_problem`'s "Nothing is written" is false when the lock frees between the probe and `hold_build_lock` — `system.py:627`, `add_distro.py:514-536` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)

## Implementation
**Status**: complete
**When**: 2026-12-01 11:24 -05:00
**By**: Claude Code Agent (claude-fable-5-2)

**Branch**: feature/issue-625 at `4d5c9936`
**Addressed**: Local Review (Pre-Push) at `0e93bc55` (2026-12-01 10:58 -05:00)
**Commits**: db66fc3c, ab0cac5b, da0d60a1, 2c17ed8d, 9c43e267, 4d5c9936, 6d19b480

### Actions
- [x] False "Nothing was changed." after this run moved the system: the decline, `_planned`'s resolve failure and `_record_and_sync`'s config refusal now word it from `run.moved` (set by `_steps`, a resume's too); test `test_a_resume_then_no_says_the_move_was_done` — `add_distro.py` `_unchanged` (db66fc3c). Reproduction (stop after `_move_entries`, rerun, answer n), last line before: `Add distro rolling to the system in <tmp>/sys? [y/N] Nothing was changed.`; after: `Add distro rolling to the system in <tmp>/sys? [y/N] Distro jazzy is moved into <tmp>/sys/jazzy/, and nothing more was changed.` (both preceded by `Moved distro jazzy into <tmp>/sys/jazzy/. ...`)
- [x] Stale marker replayed: `resume_move` reads `moving.yaml` again under the distro's lock, does nothing when it is gone, refuses another `adding` or `distro`; test `test_a_marker_read_before_another_run_finished_the_move_is_not_replayed` (before the fix: `resolved/rolling` renamed into `resolved/jazzy/`, config.yaml rewritten) — `add_distro.py` `resume_move` (ab0cac5b)
- [x] Manifest mapped when the move breaks it: refused when reached through a link below the system directory, or below a `build/`, `install/` or `log/` the move removes; design list updated; tests `test_a_manifest_reached_through_a_link_inside_a_moved_directory_is_refused`, `test_a_manifest_below_output_the_move_removes_is_refused` (3 cases) — `add_distro.py` `_map_path` (da0d60a1)
- [x] Non-directory layer refused before the question; step 6 and `_make_dir` stops that a rerun alone cannot finish now say "Move it out of the way"; tests `test_a_layer_that_is_not_a_directory_is_refused`, `test_a_file_at_a_place_the_resume_needs_is_named_and_then_finished` (2 cases) — `add_distro.py` `plan_move`, `_remove_output`, `_make_dir` (2c17ed8d)
- [x] Other-filesystem check below output: a directory on another device below (or at) a `build/`, `install/` or `log/` the move removes is refused before the question; the removal (`_remove_tree`, replacing `shutil.rmtree`) follows no link and stops before removing anything in a directory on another device; tests `test_a_mount_below_output_the_move_removes_is_refused`, `test_the_removal_does_not_cross_into_another_filesystem`, `test_a_layers_build_on_another_filesystem_is_refused`, `test_a_link_inside_build_is_removed_not_followed` (the last passes without the fix too: rmtree did not follow links either) — `add_distro.py` `output_device_problems`, `_remove_tree` (9c43e267, 4d5c9936)
- [x] (host-raised suggestion) Resume trusts `move`: a name that is neither a recorded layer of the distro nor src/build/install/log is refused with nothing changed; test `test_a_resume_moves_only_recorded_layers_and_reserved_entries` (2 cases) — `add_distro.py` `resume_move`, `recorded_layers(moved=True)` (6d19b480)
- [x] `git_problems` walks into output — `add_distro.py:384-392` (deferred: manifest-work rule: suggestions are collected for follow-up, not fixed in the unreviewed fix pass)
- [x] `resolved` as a link or non-directory — `add_distro.py:570` (deferred: same rule)
- [x] Stop line around marker write/removal — `add_distro.py:825` (deferred: same rule)
- [x] `unchanged_under_lock` compares the whole config — `system.py:281-292` (deferred: same rule)
- [x] Adapter `setup --manifest` marker check — `adapter.sh:1701-1709` (deferred: same rule)
- [x] Adapter `sed` keeps YAML quotes — `adapter.sh:1163` (deferred: same rule)
- [x] Run from inside a layer's `build/` — `add_distro.py:747-763` (deferred: same rule)
- [x] "a add-distro" wording; `lock_problem`'s "Nothing is written" — `system.py:627` (deferred: same rule)

### Checks
- Each new test was run against the source with its fix stashed and failed, then passed with it (except the link-inside-build test noted above).
- Whole tool suite, `PYTHONPATH=tools/repos-manifest/src .venv/bin/pytest` (one job) at `4d5c9936`: `2221 passed in 814.06s`.
- `test_ros2_colcon.sh` not run: the adapter and the messages it matches were not touched.

### Noticed, not fixed
- A relative `base` from a moved manifest into a `build/`, `install/` or `log/` the move removes is not refused (same class as finding 3b, not in this pass's list).

## Checkpoint

**When**: 2026-12-01 11:28 -05:00
**After**: publish
**Decision**: publish
**Decided-by**: host (manifest-work rule: fix pass, no second round)

The full pre-commit pass (no SKIP) at a139ccf3 passed every hook but the script suites, where 53 of 54 passed; the one failure is test_plugin_manifest.sh leaving an entry in TMPDIR (issue 635, fails on main too). The owner said on 2026-12-01 ("Publish, and open an issue (Recommended)") that a full pass whose only failure is that test counts as passed for this session. The fix pass (db66fc3c, ab0cac5b, da0d60a1, 2c17ed8d, 9c43e267, 4d5c9936, 6d19b480) fixed the review's five must-fix items and a sixth the host raised from a suggestion (a resume trusted the marker's list of names); the whole tool suite passed at 4d5c9936 (2221). It is not sent to a second review round; the host told the owner he could ask for one on this pull request and he did not. Outside reviewers in the round: Gemini ran, Codex ran, both with must-fix findings. Copilot: not requested (owner, 2026-11-30).

Suggestions, deferred by the fix pass, for the owner at the merge question:

- **S1** The git checks walk into build/, install/ and log/ (removed anyway), so a .git in colcon output can refuse the move — tools/repos-manifest/src/repos_manifest/add_distro.py:384-392
- **S2** .repos-manifest/resolved as a link or non-directory is not checked before the question; the move stops at step 5 — tools/repos-manifest/src/repos_manifest/add_distro.py:570
- **S3** A signal just before the marker is written or just after it is removed reports a stopped move that is not one — tools/repos-manifest/src/repos_manifest/add_distro.py:825
- **S4** sync and build compare the whole config after taking the lock, so an add-distro of another distro meanwhile makes a plain sync report ERROR for its later distros; and "while this command started" is not true mid-run — tools/repos-manifest/src/repos_manifest/system.py:281-292
- **S5** Adapter: setup --manifest and setup --distro with other options reach the set-up refusal without the marker check — .agent/project_types/ros2_colcon/adapter.sh:1701-1709
- **S6** Adapter: a distro named like a YAML word (yes, on) shows as <distro> in the printed command — .agent/project_types/ros2_colcon/adapter.sh:1163
- **S7** Run from inside a layer's build/: the move removes the current directory before the add's sync — tools/repos-manifest/src/repos_manifest/add_distro.py:747-763
- **S8** "a add-distro of distro ..." in the lock refusal, and a docstring's "Nothing is written" is not always true — tools/repos-manifest/src/repos_manifest/system.py:627
- **S9** (noticed by the fix pass) A relative base from a moved manifest into a build/, install/ or log/ the move removes is not refused — tools/repos-manifest/src/repos_manifest/add_distro.py

## Local Review
**Status**: complete
**When**: 2026-12-01 11:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #640 at `cb21a7d0`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 4 | **Suggestions**: 5

Codex ran (EXIT=0) on the final diff cold; the lead also read the seven unreviewed fix commits and ran `test_add_distro_flat.py` (49 passed) plus scratch runs: a flat system, `add-distro rolling`, then `sync` and `status` in both distros (all exit 0), and the edge cases below.

### Findings
- [x] (must-fix) A bind mount of the same filesystem below a layer's build/, install/ or log/ passes both the refuse-first walk and `_remove_tree`, which compare `st_dev` only, so its contents are deleted; check `os.path.ismount` too (Codex 1; confirmed by source, not run: unshare denied here) — `tools/repos-manifest/src/repos_manifest/add_distro.py:599`, `:784`
- [x] (must-fix) A read-only directory below build/ (mode 555) passes every check, the move stops mid-way at `Permission denied`, and the printed `run repos-manifest add-distro rolling to finish it` fails identically until the user chmods it (run: rerun exit 1, same error; after chmod exit 0); check writability in the pre-walk or make directories writable before unlinking — `tools/repos-manifest/src/repos_manifest/add_distro.py:596`, `:795`
- [x] (must-fix) A relative manifest `base` inside a moved layer's build/ (e.g. `../../../build/base.yaml` from `core/src/c/pkg/`) passes `base_problems`; the move deletes it, finishes, and add-distro then fails with "base ... not found", leaving a moved system whose manifest no longer reads (Codex 3; run) — `tools/repos-manifest/src/repos_manifest/add_distro.py:461`
- [x] (must-fix) False refusal of a healthy flat root: a clone pinned to a tag whose commit is on no origin branch is refused as "has 1 commit on its branches or HEAD not on origin", though origin holds it via the tag (run) — `tools/repos-manifest/src/repos_manifest/add_distro.py:348`
- [x] (suggestion) `_remove_tree` checks a directory by path, then `scandir`s it: a same-user swap to a link in between is followed; directory fds with O_NOFOLLOW would close it (Codex 2, downgraded: no privilege boundary, build lock held) — `tools/repos-manifest/src/repos_manifest/add_distro.py:789` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion) The distro's plan is resolved again after the move and may differ from the one confirmed (Codex 4, downgraded: sync applies the current manifest anyway) — `tools/repos-manifest/src/repos_manifest/add_distro.py:1092` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion) `start_move` does not re-read `moving.yaml` under the lock; another run's marker with nothing renamed yet is overwritten with this run's `adding` — `tools/repos-manifest/src/repos_manifest/add_distro.py:903` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion) A file that vanishes between `scandir` and `unlink` stops the move (resumable); ignore ENOENT there — `tools/repos-manifest/src/repos_manifest/add_distro.py:795` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion) The adapter's set-up refusal during a stopped move says `add-distro <distro>` instead of naming the pending distro (Codex 5) — `.agent/project_types/ros2_colcon/adapter.sh:1701` (deferred: manifest-work rule: suggestions are collected for follow-up)

## Implementation
**Status**: complete
**When**: 2026-12-01 11:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #640 at `746e376a`
**Addressed**: Local Review at `cb21a7d0` (2026-12-01 11:31 -05:00)
**Commits**: b2122f36, bc6fffbd, fff446d0, 746e376a

### Actions
- [x] A mount point (a same-filesystem bind mount too) below a layer's build/, install/ or log/ is refused before the question, and `_remove_tree` stops at one with nothing in it removed (`test_a_mount_point_below_output_on_the_same_filesystem_is_refused`, `test_the_removal_does_not_descend_into_a_mount_point`; both fail without the fix) — `tools/repos-manifest/src/repos_manifest/add_distro.py` `output_device_problems`, `_remove_tree`
- [x] A directory to be removed that the user cannot read, write and search is refused before the question with `chmod u+rwx` as the step; a permission error during the removal names the directory and the chmod, then the resume command (`test_a_directory_below_output_the_user_cannot_empty_is_refused`, `test_a_permission_denied_during_the_removal_names_the_directory`; both fail without the fix; skipped as root) — `add_distro.py` `_permission_problem`, `_remove_tree`
- [x] A manifest `base` at or below a build/, install/ or log/ the move removes is refused before the question (`test_a_base_below_output_the_move_removes_is_refused`, 2 cases; fail without the fix) — `add_distro.py` `_removed_output`, `base_problems`
- [x] Host decision: the tracked-change and not-on-origin / no-origin refusals removed; linked work trees still refused. `test_local_work_moves_with_its_clone` (modified tracked file, local commit, tag-pinned HEAD on no origin branch; fails without the fix); the two refusal tests removed; the nested-repo test now uses a linked work tree. Texts corrected: `tools/repos-manifest/docs/design.md`, `tools/repos-manifest/README.md`, `docs/manifest/design.md`; `.agent/work-plans/issue-625/plan.md` left as the plan's record — `add_distro.py` `repo_problems`
- [x] `_remove_tree` checks a path then scandirs it — `add_distro.py:789` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] The plan is resolved again after the move — `add_distro.py:1092` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] `start_move` does not re-read `moving.yaml` under the lock — `add_distro.py:903` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] ENOENT between scandir and unlink — `add_distro.py:795` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] The adapter's refusal during a stopped move names `<distro>` — `adapter.sh:1701` (deferred: manifest-work rule: suggestions are collected for follow-up)

### Checks
- `PYTHONPATH=tools/repos-manifest/src .venv/bin/pytest tools/repos-manifest/tests` at `746e376a`, one job: 2226 passed in 849 s.
- `test_ros2_colcon.sh` not run: the adapter was not touched.
- End-to-end at `746e376a` (scratch): flat jazzy system, clone with a modified BRANCH and a commit on branch `local`; `init`=0, `add-distro rolling --yes`=0, `sync --distro jazzy`=0 (clone left alone for its change), `sync --distro rolling`=0, `status --distro jazzy`=0, `status --distro rolling`=0; after: ` M BRANCH`, `local` at the same commit.
- The full pre-commit pass is left to the host.

## Checkpoint

**When**: 2026-12-01 11:52 -05:00
**After**: publish
**Decision**: publish
**Decided-by**: host (manifest-work rule: fix pass, no second round)

The cold read of pull request 640 (Codex ran) found four must-fix items; the fix pass (b2122f36, bc6fffbd, fff446d0, 746e376a) fixed them and is not sent to the PR-mode re-review. For the fourth (a healthy root refused for a tag-pinned clone) the host decided to remove the two refusals for tracked changes and for commits not on origin, since a rename carries a clone's work along unchanged; the linked-work-trees refusal stays. The owner was told of the change and may veto it. The whole tool suite passed at 746e376a (2226), and one end-to-end run on a fixture with a locally modified and locally committed clone exited 0 at every step. The full pre-commit pass was not run again; only files under tools/repos-manifest/ and two design texts changed, and CI runs on the push. Copilot: not requested (owner, 2026-11-30).

Suggestions open for the owner at the merge question (the pre-push round's S1-S9 in the earlier publish checkpoint still stand, except S9, fixed here as the cold read's third must-fix; and S1's git checks now look for linked work trees only):

- **C1** A directory swapped for a link between the check and the removal's scan, by the same user while the build lock is held — tools/repos-manifest/src/repos_manifest/add_distro.py:789
- **C2** The plan is resolved again after the move and can differ from the one confirmed — tools/repos-manifest/src/repos_manifest/add_distro.py:1092
- **C3** start_move does not read moving.yaml again under the lock, so a marker of a run that stopped before renaming anything can be overwritten — tools/repos-manifest/src/repos_manifest/add_distro.py:903
- **C4** A file that disappears during the removal stops the move (resumable); ENOENT could be ignored — tools/repos-manifest/src/repos_manifest/add_distro.py:795
- **C5** Adapter: during a stopped move the set-up refusal says add-distro <distro>, not the distro in progress — .agent/project_types/ros2_colcon/adapter.sh:1701

## Integrated Review
**Status**: complete
**When**: 2026-12-01 11:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #640 at `5c144f1`
**Sources**: 3 (integrator read of b2122f36, bc6fffbd, fff446d0, 746e376a at `5c144f1`; the timeline's Local Review / Pre-Push suggestions S1-S8 and C1-C5 carried in the checkpoints; CI rollup); no PR reviews or comments
**Cross-source confirmations**: 0
**CI**: pending

Tests: `tools/repos-manifest/tests/test_add_distro_flat.py` and `test_add_distro.py` at the head: 86 passed (run as a non-root user, so the permission tests ran).

### Findings
- [x] (must-fix, integrator) `os.path.ismount` does not see a bind mount of the same filesystem: it compares `st_dev` with `path/..` and the inode with the parent's, and a bind of a directory of the same filesystem has the same `st_dev` and its own inode, so it returns False (CPython's posixpath.ismount source; Python's docs say it cannot reliably detect bind mounts on the same filesystem). The case b2122f36 names (a bind mount of the system's own filesystem below `build/`) still passes the pre-walk and `_remove_tree` still empties it: data loss outside the system. The tests monkeypatch `os.path.ismount`, so they cannot see this. Fix: read the mount points from `/proc/self/mountinfo` (field 5, octal escapes decoded), refuse any at or below a removed `build/`, `install/` or `log/` before the question and check the set again in `_remove_tree`; one test that feeds a mountinfo line instead of patching ismount — `tools/repos-manifest/src/repos_manifest/add_distro.py:613,640,830`
- [x] (must-fix, integrator) False statement from the same cause: "(a bind mount of the same filesystem among them)" — `tools/repos-manifest/docs/design.md:313-315` and the docstring at `tools/repos-manifest/src/repos_manifest/add_distro.py:587-592`; true once the fix above lands
- [x] (suggestion, integrator) The permission refusal and stop advise `chmod u+rwx`, which does not work for a directory the user does not own (a `sudo colcon build` leaves root-owned output) or one marked immutable (EPERM also reaches the PermissionError branch); name the owner when it is not the user — `tools/repos-manifest/src/repos_manifest/add_distro.py:576-585,848-853` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S1, adjusted) The git checks still walk into `build/`, `install/` and `log/` (removed anyway), so a `.git` with linked work trees (or a `.git` file naming a moved path) in colcon output refuses the move; only the work-tree and path checks remain to trip it — `tools/repos-manifest/src/repos_manifest/add_distro.py:360-369` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S2) `.repos-manifest/resolved` as a link or non-directory is not checked before the question — `tools/repos-manifest/src/repos_manifest/add_distro.py` (start_move path) (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S3) A signal just before the marker is written or just after it is removed reports a stopped move that is not one — `tools/repos-manifest/src/repos_manifest/add_distro.py:859` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S4) sync and build compare the whole config after the lock; an add-distro of another distro meanwhile makes a plain sync report ERROR — `tools/repos-manifest/src/repos_manifest/system.py:281-292` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S5) Adapter: setup --manifest / --distro with other options reach the set-up refusal without the marker check — `.agent/project_types/ros2_colcon/adapter.sh:1701-1709` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S6) Adapter: a distro named like a YAML word shows as <distro> in the printed command — `.agent/project_types/ros2_colcon/adapter.sh:1163` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S7) Run from inside a layer's build/: the move removes the current directory before the add's sync — `tools/repos-manifest/src/repos_manifest/add_distro.py` (the move's removal step) (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Pre-Push S8) "a add-distro of distro ..." in the lock refusal; a docstring's "Nothing is written" — `tools/repos-manifest/src/repos_manifest/system.py:627` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Local Review C1) A directory swapped for a link between the check and the removal's scan — `tools/repos-manifest/src/repos_manifest/add_distro.py:836` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Local Review C2) The plan is resolved again after the move and can differ from the one confirmed — `tools/repos-manifest/src/repos_manifest/add_distro.py` (after the move) (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Local Review C3) start_move does not read moving.yaml again under the lock — `tools/repos-manifest/src/repos_manifest/add_distro.py:959` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Local Review C4) A file that disappears during the removal stops the move; ENOENT could be ignored — `tools/repos-manifest/src/repos_manifest/add_distro.py:836-842` (deferred: manifest-work rule: suggestions are collected for follow-up)
- [x] (suggestion, Local Review C5) Adapter: during a stopped move the set-up refusal names add-distro <distro>, not the distro in progress — `.agent/project_types/ros2_colcon/adapter.sh:1707` (deferred: manifest-work rule: suggestions are collected for follow-up)

### False positives
- (host question) The writability pre-walk refuses a healthy root — it checks directories only (`os.access` R|W|X), so read-only files in `install/` (unlink needs only the parent's write bit) pass; a directory the user cannot write would stop `rmdir`/`unlink` anyway, so refusing it before the question changes no healthy outcome. The walk does not follow links (`os.walk` default, links skipped before the check) and does not descend across a device change (`dirs.remove`).
- (host question) Removing the tracked-change and not-on-origin refusals broke something — no code, message or doc depended on them: `count`, `counted`, `tracked_changes` imports removed, the "Deal with each" message is generic, the remaining "commits not on origin" text in README/design.md is about `sync`/`status`; the two renamed tests test what their names say (local work moves; nested repo checked via a linked work tree).
- (host question) The `base` refusal misses a case — `_removed_output` checks the joined path as written and after links, for the unnamed layer's and named layers' outputs; a URL base cannot land below an output unless the manifest is there, which is refused separately.

## Checkpoint

**When**: 2026-12-01 11:55 -05:00
**After**: findings
**Decision**: address
**Decided-by**: host (two must-fix from one cause: os.path.ismount does not see a bind mount of the same filesystem, so the case b2122f36 claims to fix still deletes the mount's contents, and the design text and a docstring say otherwise)

Direction: mount points are read from /proc/self/mountinfo (falling back to os.path.ismount where that file cannot be read); any at or below output to be removed is refused before the question, and the removal checks again; the test feeds mountinfo text. The false sentence is corrected to what the code does. Nothing else is changed in this pass; the suggestions stay deferred. After this pass the pull request goes to the owner with the merge question whatever a further read finds.

## Implementation
**Status**: complete
**When**: 2026-12-01 12:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #640 at `acb79fbb`
**Addressed**: Integrated Review at `5c144f1` (2026-12-01 11:55 -05:00)
**Commits**: 9bc0a773, acb79fbb, b864e416

### Actions
- [x] Mount points are read from /proc/self/mountinfo (field 5, octal escapes decoded; `mount_points`); the pre-walk refuses an output to be removed that is a mount point or has one below it, naming it, and the removal checks the same set before descending into or removing any directory; os.path.ismount and the st_dev checks stay, ismount as the fallback where the file cannot be read. Tests feed mountinfo text, and a mount set to the pre-walk and the removal; each failed with the fix taken out (6 set tests with the set checks replaced by ismount; the parse test with the escape decoding removed). Not run against a real mount: `unshare -rm` denied (uid_map write not permitted) — `tools/repos-manifest/src/repos_manifest/add_distro.py` `mount_points`, `output_device_problems`, `_remove_output_dir`, `_remove_tree` (9bc0a773)
- [x] The false sentence rewritten to what the code does, with the fallback's limit — `tools/repos-manifest/docs/design.md` (acb79fbb), docstring of `output_device_problems` (9bc0a773)
- [x] Indices 2-15 (suggestions) — (deferred: manifest-work rule: suggestions are collected for follow-up)

Tests: `pytest test_add_distro_flat.py test_add_distro.py test_url_messages.py`: 154 passed. pre-commit on the changed files with SKIP=validate-script-tests: passed. The full pass is left to the host and CI.

## Checkpoint

**When**: 2026-12-01 12:00 -05:00
**After**: publish
**Decision**: publish
**Decided-by**: host (manifest-work rule: fix pass, no second round)

The fix pass for the integrated review's two must-fix items (9bc0a773, acb79fbb: mount points read from /proc/self/mountinfo, the false sentence rewritten) is not sent to a PR-mode re-review. Its tests were seen to fail with the fix taken out; it was not run against a real mount (unshare was denied in the sandbox). The fourteen suggestions in the integrated review stay deferred for the owner at the merge question. Triage reads the two commits and the pull request then goes to the owner.

## Integrated Review
**Status**: complete
**When**: 2026-12-01 12:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #640 at `c7b42c5`
**Sources**: 2 (integrator read of 9bc0a773 and acb79fbb at `c7b42c5`; CI rollup); no PR reviews or comments; the previous Integrated Review's deferred suggestions carried forward
**Cross-source confirmations**: 0
**CI**: pending

Tests: `tools/repos-manifest/tests/test_add_distro_flat.py` at the head: 62 passed. The parser was run on this machine's real `/proc/self/mountinfo` (36 mount points, identical to a reference parser splitting on `\n`) and on hand-written lines: no optional fields, three optional fields, `\012` (newline) and `\040` decoded; `_mounts_below("/s/build")` does not take `/s/build2/x`, `/s/build` or `/s`. A real mount was not tried: `unshare -Urm` was denied (uid_map write not permitted).

Checked and sound: field 5 is read by position before the optional fields, so the ` - ` separator does not matter; mount points and the compared paths are both real paths (realpath of the output), so a root under a symlinked home matches; the prefix test adds a separator, so `build2` is not below `build`; only `build/`, `install/`, `log/` and what is below them are checked, so the system directory or a parent being a mount point refuses nothing; a mount of a file below an output is found by `_mounts_below` before the removal starts (`_remove_output_dir`), and `_remove_tree` checks each directory again. The rewritten design sentence (`tools/repos-manifest/docs/design.md:314-318`) and the `output_device_problems` docstring (`add_distro.py:629-634`) say what the code does, the fallback's limit included.

### Findings
- [x] (must-fix, integrator) `mount_points` splits the file with `bytes.splitlines()`, which also breaks at `\r`; the kernel escapes only space, tab, newline and backslash in a mount point (`fs/proc_namespace.c` show_mountinfo, `seq_path_root(..., " \t\n\\")`, from the kernel source, not seen live), so a mount whose path holds a `\r` above the output (for example `/home/me\r/sys/core/build/c`) is read as `/home/me` and missed: the pre-walk passes and the removal empties it. Shown with the hand-written line `b"22 1 8:1 / /s/build/x\ry rw - ext4 /dev/x rw\n"` → `{'/s/build/x', '/dev/x'}`. Unlikely, but a path to data loss with a one-token fix: `text.split(b"\n")`, and a test with that line — `tools/repos-manifest/src/repos_manifest/add_distro.py:256`
- [x] (suggestion, integrator, carried) `chmod u+rwx` advice does not help a directory the user does not own or one marked immutable; name the owner — `tools/repos-manifest/src/repos_manifest/add_distro.py:615-624,902-915` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S1, carried) git checks walk into `build/`, `install/`, `log/` (removed anyway) — `tools/repos-manifest/src/repos_manifest/add_distro.py:399-412` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S2, carried) `.repos-manifest/resolved` as a link or non-directory not checked before the question — `tools/repos-manifest/src/repos_manifest/add_distro.py:704` (plan_move) (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S3, carried) a signal just before the marker is written or just after it is removed reports a stopped move that is not one — `tools/repos-manifest/src/repos_manifest/add_distro.py:918,987` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S4, carried) sync and build compare the whole config after the lock; another distro's add-distro meanwhile makes a plain sync report ERROR — `tools/repos-manifest/src/repos_manifest/system.py:281-292` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S5, carried) adapter `setup --manifest/--distro` with other options reach the set-up refusal without the marker check — `.agent/project_types/ros2_colcon/adapter.sh:1701-1709` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S6, carried) a distro named like a YAML word shows as `<distro>` in the printed command — `.agent/project_types/ros2_colcon/adapter.sh:1163` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S7, carried) run from inside a layer's `build/`, the move removes the current directory before the add's sync — `tools/repos-manifest/src/repos_manifest/add_distro.py:952` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S8, carried) "a add-distro of distro ..." in the lock refusal; a docstring's "Nothing is written" — `tools/repos-manifest/src/repos_manifest/system.py:627` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C1, carried) a directory swapped for a link between the check and the removal's scan — `tools/repos-manifest/src/repos_manifest/add_distro.py:893-900` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C2, carried) the plan is resolved again after the move and can differ from the one confirmed — `tools/repos-manifest/src/repos_manifest/add_distro.py:1159` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C3, carried) start_move does not read moving.yaml again under the lock — `tools/repos-manifest/src/repos_manifest/add_distro.py:1019` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C4, carried) a file that disappears during the removal stops the move; ENOENT could be ignored — `tools/repos-manifest/src/repos_manifest/add_distro.py:893-900` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C5, carried) adapter: during a stopped move the set-up refusal names `add-distro <distro>`, not the distro in progress — `.agent/project_types/ros2_colcon/adapter.sh:1707` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)

### False positives
- (host question) The new check refuses a healthy root when the system directory, a parent, or a prefix-sharing path such as `build2` is a mount point — `_is_mount` is asked only of each output and the directories below it, and `_mounts_below` matches `realpath(output) + "/"`; tested with `{"/s/build2/x", "/s/build", "/s"}` → nothing below `/s/build`.
- (host question) The check misses a mount at or below an output through a symlinked root — both sides are real paths: mountinfo is written by the kernel without links and the output is passed through `os.path.realpath`.

## Checkpoint

**When**: 2026-12-01 12:27 -05:00
**After**: findings
**Decision**: address
**Decided-by**: owner

Shown the one open must-fix (F1: the mount-table reader's line split mis-reads a mount whose path contains a carriage return, so such a mount above build output could be missed and emptied), the review history (four passes, each finding something further into corner cases) and the count of fourteen open suggestions, and asked "What now?" (options: fix F1, then merge; fix F1, second cold read; merge as is; hold), the owner answered: "Fix F1, then merge (Recommended)": one small fix pass for F1, the host checks the diff is that one change and its test, then merges without another review round or another question. The suggestions are deferred to a comment on issue 625.

## Implementation
**Status**: complete
**When**: 2026-12-01 12:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #640 at `ece6ad6b`
**Addressed**: Integrated Review at `c7b42c5` (2026-12-01 12:20 -05:00)
**Commits**: ece6ad6b

### Actions
- [x] F1: `mount_points` splits mountinfo on `b"\n"` only, so a `\r` in a mount point is kept; new test `test_mount_points_keep_a_carriage_return_in_a_mount_point` (failed without the fix) — `tools/repos-manifest/src/repos_manifest/add_distro.py:256`
- [x] Findings 1-14 (suggestions, carried) — (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)

Checks: `pytest tools/repos-manifest/tests/test_add_distro_flat.py -q` 63 passed; pre-commit on the two changed files passed. No script suite touched; the full pass is left to the host.

## Checkpoint

**When**: 2026-12-01 12:29 -05:00
**After**: publish
**Decision**: publish
**Decided-by**: host (manifest-work rule: fix pass, no second round; the owner's "Fix F1, then merge (Recommended)")

The F1 fix (ece6ad6b) was checked by the host as the owner's answer asked: it changes one line of tools/repos-manifest/src/repos_manifest/add_distro.py (text.splitlines() to text.split(b"\n") in mount_points) and adds one five-line test to tests/test_add_distro_flat.py, and nothing else outside progress.md. It is not sent to a re-review. Triage runs once more only to record an integrated review at the head, which the merge gate needs; the fourteen suggestions stay deferred.

## Integrated Review
**Status**: complete
**When**: 2026-12-01 12:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #640 at `3db18e9`
**Sources**: 2 (integrator check of the F1 fix ece6ad6b at `3db18e9`; CI rollup); no PR reviews or comments; the previous Integrated Review's deferred suggestions carried forward
**Cross-source confirmations**: 0
**CI**: pending

Scope: the owner answered "Fix F1, then merge", so this entry checks only the F1 fix and does not re-review the rest of the pull request. `git show ece6ad6b -- tools/` changes one line, `text.splitlines()` to `text.split(b"\n")` in `mount_points` (`tools/repos-manifest/src/repos_manifest/add_distro.py:256`), and adds `test_mount_points_keep_a_carriage_return_in_a_mount_point`. The fix is correct. The kernel escapes a newline in a mount point as `\012`, so a literal `\n` always ends a record. The empty piece after the last newline splits into one field and is skipped by the existing `len(fields) > 4` check. Tests: `tools/repos-manifest/tests/test_add_distro_flat.py` at the head: 63 passed. CI: all five checks were still pending when this was written. Nobody waited for them.

### Findings
- [x] (must-fix, integrator, prior entry) F1 `mount_points` split on `\r` — fixed in ece6ad6b; verified correct and tested — `tools/repos-manifest/src/repos_manifest/add_distro.py:256`
- [x] (suggestion, integrator, carried) `chmod u+rwx` advice does not help a directory the user does not own or one marked immutable; name the owner — `tools/repos-manifest/src/repos_manifest/add_distro.py:615-624,902-915` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S1, carried) git checks walk into `build/`, `install/`, `log/` (removed anyway) — `tools/repos-manifest/src/repos_manifest/add_distro.py:399-412` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S2, carried) `.repos-manifest/resolved` as a link or non-directory not checked before the question — `tools/repos-manifest/src/repos_manifest/add_distro.py:704` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S3, carried) a signal just before the marker is written or just after it is removed reports a stopped move that is not one — `tools/repos-manifest/src/repos_manifest/add_distro.py:918,987` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S4, carried) sync and build compare the whole config after the lock; another distro's add-distro meanwhile makes a plain sync report ERROR — `tools/repos-manifest/src/repos_manifest/system.py:281-292` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S5, carried) adapter `setup --manifest/--distro` with other options reach the set-up refusal without the marker check — `.agent/project_types/ros2_colcon/adapter.sh:1701-1709` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S6, carried) a distro named like a YAML word shows as `<distro>` in the printed command — `.agent/project_types/ros2_colcon/adapter.sh:1163` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S7, carried) run from inside a layer's `build/`, the move removes the current directory before the add's sync — `tools/repos-manifest/src/repos_manifest/add_distro.py:952` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Pre-Push S8, carried) "a add-distro of distro ..." in the lock refusal; a docstring's "Nothing is written" — `tools/repos-manifest/src/repos_manifest/system.py:627` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C1, carried) a directory swapped for a link between the check and the removal's scan — `tools/repos-manifest/src/repos_manifest/add_distro.py:893-900` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C2, carried) the plan is resolved again after the move and can differ from the one confirmed — `tools/repos-manifest/src/repos_manifest/add_distro.py:1159` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C3, carried) start_move does not read moving.yaml again under the lock — `tools/repos-manifest/src/repos_manifest/add_distro.py:1019` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C4, carried) a file that disappears during the removal stops the move; ENOENT could be ignored — `tools/repos-manifest/src/repos_manifest/add_distro.py:893-900` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)
- [x] (suggestion, Local Review C5, carried) adapter: during a stopped move the set-up refusal names `add-distro <distro>`, not the distro in progress — `.agent/project_types/ros2_colcon/adapter.sh:1707` (deferred: owner answered: fix F1, then merge; suggestions go to issue 625)

### False positives
- None this round.

## Checkpoint

**When**: 2026-12-01 12:31 -05:00
**After**: merge
**Decision**: merge
**Decided-by**: owner

The owner's answer at the findings checkpoint was "Fix F1, then merge (Recommended)": merge once the F1 fix is in and the host has checked it is that one change and its test, with no further question. The fix is ece6ad6b, checked by the host and confirmed by the integrated review at the head (0 must-fix). The fourteen deferred suggestions are recorded as a comment on issue 625 (https://github.com/rolker/agent_workspace/issues/625#issuecomment-7319438469). The merge is run without relaxing flags, so merge_pr.sh waits for CI.

## Checkpoint

**When**: 2026-12-01 13:06 -05:00
**After**: merge-refused
**Decision**: address
**Decided-by**: host (the refusal is a merge conflict, not a gate or CI refusal; the owner's "Fix F1, then merge (Recommended)" stands and the host does not ask him again for a mechanical step; he is told, and may veto)

merge_pr.sh passed the review gate and the CI wait at 57524403 (all five checks passed) and then refused: the pull request conflicts with main. Pull request 639 (issue 550, changes to run-issue) merged from another session while CI ran; the one conflicting file is docs/design.md. Main is merged into the branch by a dispatched agent, which resolves that file keeping both sides; the host then runs the full pre-commit pass on the merged tree, pushes, waits for CI and merges with no relaxing flag.

## Checkpoint

**When**: 2026-12-01 13:11 -05:00
**After**: merge
**Decision**: merge
**Decided-by**: owner

The owner's "Fix F1, then merge (Recommended)" stands. Main (9defef4f, pull request 639) was merged into the branch in da5c4844; the one conflict, a change-log row in docs/design.md, was resolved keeping both rows. The full pre-commit pass (no SKIP) on the merged tree at da5c4844 passed (exit 0). The merge is run with no relaxing flag after CI on the new head.

## Checkpoint

**When**: 2026-12-01 13:31 -05:00
**After**: publish
**Decision**: publish
**Decided-by**: host (the merge gate refused: its newest review entry is at 3db18e9 and the head now holds the merge of main, da5c4844; the remedy is the loop's own, a triage entry at the head, not a relaxing flag)

merge_pr.sh refused at its review gate after CI passed on the merged head (all checks pass at 43c9b0bc). No relaxing flag is passed. Triage runs once more to read the merge commit (the docs/design.md resolution) and record an integrated review at the head; the owner's "Fix F1, then merge (Recommended)" then applies.

## Integrated Review
**Status**: complete
**When**: 2026-12-01 13:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #640 at `de915f1`
**Sources**: 2 (integrator check of the merge of main da5c4844 at `de915f1`; CI rollup); no PR reviews or conversation comments; the previous Integrated Review's deferred suggestions carried forward
**Cross-source confirmations**: 0
**CI**: pending

Scope: the owner's "Fix F1, then merge (Recommended)" stands; this entry reads only what changed since the Integrated Review at `3db18e9`, the merge of main (9defef4f, pull request 639) in da5c4844, and does not re-review the pull request. Commits after it (43c9b0bc, de915f1c) touch only `.agent/work-plans/issue-625/progress.md`. The `docs/design.md` resolution keeps both change-log rows whole (main's issue 550 row, then this pull request's issue 625 part 2 row), with no conflict markers in the file. `git diff origin/main...HEAD --stat` lists only this pull request's 21 files. Main's side touched nothing under `tools/` or `.agent/project_types/` (`git diff 57524403..da5c4844 --stat -- tools/ .agent/project_types/` is empty). It changed `.claude/skills/onboard-project/SKILL.md` in a hunk near line 91 (the Copilot sentence), disjoint from this pull request's hunk near line 307. Tests: `tools/repos-manifest/tests/test_add_distro_flat.py` at the head: 63 passed. CI: all checks passed at 43c9b0bc, the merged code; at de915f1 (a progress-only commit) Validate Documentation passed and the other checks were still pending when this was written.

### Findings
- [x] (suggestion, integrator, carried) `chmod u+rwx` advice does not help a directory the user does not own or one marked immutable; name the owner — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S1, carried) git checks walk into `build/`, `install/`, `log/` (removed anyway) — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S2, carried) `.repos-manifest/resolved` as a link or non-directory not checked before the question — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S3, carried) a signal just before the marker is written or just after it is removed reports a stopped move that is not one — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S4, carried) sync and build compare the whole config after the lock; another distro's add-distro meanwhile makes a plain sync report ERROR — `tools/repos-manifest/src/repos_manifest/system.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S5, carried) adapter `setup --manifest/--distro` with other options reach the set-up refusal without the marker check — `.agent/project_types/ros2_colcon/adapter.sh` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S6, carried) a distro named like a YAML word shows as `<distro>` in the printed command — `.agent/project_types/ros2_colcon/adapter.sh` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S7, carried) run from inside a layer's `build/`, the move removes the current directory before the add's sync — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Pre-Push S8, carried) "a add-distro of distro ..." in the lock refusal; a docstring's "Nothing is written" — `tools/repos-manifest/src/repos_manifest/system.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Local Review C1, carried) a directory swapped for a link between the check and the removal's scan — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Local Review C2, carried) the plan is resolved again after the move and can differ from the one confirmed — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Local Review C3, carried) start_move does not read moving.yaml again under the lock — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Local Review C4, carried) a file that disappears during the removal stops the move; ENOENT could be ignored — `tools/repos-manifest/src/repos_manifest/add_distro.py` (deferred: owner answered: fix F1, then merge; recorded on issue 625)
- [x] (suggestion, Local Review C5, carried) adapter: during a stopped move the set-up refusal names `add-distro <distro>`, not the distro in progress — `.agent/project_types/ros2_colcon/adapter.sh` (deferred: owner answered: fix F1, then merge; recorded on issue 625)

### False positives
- None this round.

## Checkpoint

**When**: 2026-12-01 13:33 -05:00
**After**: merge
**Decision**: merge
**Decided-by**: owner

The owner's "Fix F1, then merge (Recommended)" stands. The integrated review at de915f1 (0 must-fix; the merge of main read, both change-log rows whole) is the record the gate asked for. All checks passed at 43c9b0bc; the commits since change progress.md only. The merge is run with no relaxing flag.
