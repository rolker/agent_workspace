---
issue: 652
---

# Issue #652 — ros2_colcon adapter and registration from a manifest: defects and untrue sentences kept from the triage of deferred suggestions

## Issue Review
**Status**: complete
**When**: 2026-12-02 13:57 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #652

### Scope Assessment

**Well-scoped?** Yes, with a split: twelve boxes in one pull request is too many under the lighter level, which allows one code review round and one fix pass. Two pull requests: (1) the first three boxes (adapter layout reading and the token print) plus the matching tests and `docs/manifest/design.md` sentence; (2) the other nine (refusals, registration, onboarding, untrue sentences). The first three change adapter behaviour that can destroy build output and need the real-tool test; the other nine are mostly small guards and wording that a reviewer reads in one pass. The split keeps a must-fix in group 2 from holding up the data-loss fix.
**Right repo?** Yes. Workspace: `.agent/project_types/ros2_colcon/adapter.sh`, `.agent/scripts/register_project.sh`, the onboard-project skill, `docs/manifest/design.md`.
**Serves**: A safeguard has to earn its cost; manifest-based project setup (the `ros2_colcon` adapter and registration) — `docs/design.md#the-design` (manifest section; the part's own design is `tools/repos-manifest/docs/design.md`, read only).
**Design picture?** No change to how the parts fit. Box 1's fix makes the code match what the adapter header and `docs/manifest/design.md` already say (the adapter never runs the move). The acceptance line already requires the design text to be updated where the code changes.
**Dependencies**: none identified. Issue 436 is open, so the manifest-work lighter review level applies (`.agent/knowledge/host_standing_rules.md`).

### Verification of the first box (read, and run against stubs)

The claim holds, with one qualification.
- `_rc_tool_layout` (adapter.sh:874-896) answers `flat` only when `resolved/layers.txt` exists, `flat-aside` for a set-aside copy, and otherwise `dirs`. A flat root whose `resolved/` is gone therefore reads as `dirs`.
- `_rc_tool_setup_distro` (adapter.sh:1268-1308) takes the flat refusal path only when the layout is not `dirs` (adapter.sh:1286). With `dirs`, `_rc_tool_distros` finds no `resolved/*/` (adapter.sh:801-823), so it falls to `add-distro <x> --yes` (adapter.sh:1303-1305). The adapter header says the adapter never runs the move (adapter.sh:176-181).
- The tool reads the layout from `config.yaml`, not from `resolved/`: `_add_distro` (add_distro.py:1159-1206) takes the move branch when `config.layout == LAYOUT_FLAT` (line 1177-1179, `plan_move`). `--yes` skips only the question (line 1202, `if not yes and not ask(question)`) and the not-a-terminal refusal (line 1189). After that `start_move` runs and removes `build/`, `install/` and `log/` of each moved layer (module docstring, lines 12-17; `OUTPUT_DIRS`).
- Run, not only read: a scratch copy of `test_ros2_colcon.sh` with a flat root (`make_tool_root --flat`), `resolved/` removed, `setup --distro fakefox2` through the existing stub tool gave exit 0 and the tool log `ARGS:add-distro fakefox2 --yes`. The probe file was removed afterwards. The stub does not move anything, so the data loss itself is read from add_distro.py, not shown.
- Qualification: `plan_move` still refuses on its own checks (a link, another filesystem, linked work trees, a `<root>/<distro>/` that exists). It takes the layers to move from `layers.txt` and from `state.yaml` (`recorded_layers`, add_distro.py:210-235); with `layers.txt` gone, only layers `state.yaml` records move, so what happens on a root that lost both is for the plan to check with the real tool (`test_tool_real_flat_root_add_distro` is the place).

Other boxes checked against the code at HEAD (no change on main since f9b6e597): the cited lines in adapter.sh (765-768 token print vs 1950 mask; 895-899 hidden read error and 1116 message; 958 `-f` gate; 116-117 and `docs/manifest/design.md`:242 wording), register_project.sh (R:901, 909, 925, 974, 978), `.agent/projects.local.example`:55-59 and onboard-project SKILL.md:300-302 all read as the issue says. None was found already fixed; none was found not to hold. Boxes 5 to 12 were read, not run; the plan confirms each before fixing, as the Acceptance section says.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Verify before claiming | Action needed | Box 1 is confirmed at the adapter side by a stub run and at the tool side by reading; the plan must add the test the issue asks for (`setup --distro` on a flat root with no resolved files runs no `add-distro`) and confirm the data loss with the real-tool flat-root test before the fix is called done. |
| A safeguard has to earn its cost | Watch | The "refuse when any parent holds `.repos-manifest`" guard (box 8) and the `-e \|\| -L` gate (box 12) each need a test; keep each to the smallest check that closes the stated failure. |
| Keep one current design | OK | The acceptance line names `docs/manifest/design.md`; box 12 and the header at adapter.sh:116-117 change together. |
| Only what's needed | OK | Items are real defects or untrue sentences, per the owner's triage rule. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0017 (design kept current) | Yes | `docs/manifest/design.md` updated in the same change. |
| ADR-0013 (progress timeline) | Yes | This entry. |
| ADR-0022 (part with its own design) | Watch | The tool is read, not changed; if a fix needs a tool change, it goes to the tool's design and its own pull request. |

### Consequences

- Tests in `.agent/scripts/tests/test_ros2_colcon.sh` (and a register test for boxes 8 to 11) for each fix; `docs/manifest/design.md` text; the adapter header comment at adapter.sh:176-181 and 116-117; the messages that name `setup --distro` (adapter.sh:1798-1800) stay consistent with the new refusal.

### Recommendations

- Split into two pull requests: boxes 1 to 3 (flat-root misreading, the sync-swap re-check, the token print) first, then boxes 4 to 12.
- For box 1, when the layout reads as distro directories and nothing is resolved, print the sync step (`cd <root> && <tool> sync --distro <x>`) and do not run `add-distro`; add the stub test, and keep the existing `TOOL_ADD_REFUSE` test (a stray directory) passing, since that case has `resolved/` present.
- For box 2, re-test `layers.txt` once more just before the swap-dependent read at adapter.sh:889 rather than caching the first reading across the swap.
- For box 3, pass the printed `init` command's values through `mask_url_userinfo` and `printf %q`, with a test that a URL carrying `user:token@` prints masked.
- For boxes 5 to 12, confirm each by a stub or small run first and tick a box with the reason when it does not hold.

### Actions
- [ ] Box 1 is confirmed at the adapter side by a stub run and at the tool side by reading; the plan must add the test the issue asks for (`setup --distro` on a flat root with no resolved files runs no `add-distro`) and confirm the data loss with the real-tool flat-root test before the fix is called done.
- [ ] Split into two pull requests: boxes 1 to 3 (flat-root misreading, the sync-swap re-check, the token print) first, then boxes 4 to 12.
- [ ] For box 1, when the layout reads as distro directories and nothing is resolved, print the sync step (`cd <root> && <tool> sync --distro <x>`) and do not run `add-distro`; add the stub test, and keep the existing `TOOL_ADD_REFUSE` test (a stray directory) passing, since that case has `resolved/` present.
- [ ] For box 2, re-test `layers.txt` once more just before the swap-dependent read at adapter.sh:889 rather than caching the first reading across the swap.
- [ ] For box 3, pass the printed `init` command's values through `mask_url_userinfo` and `printf %q`, with a test that a URL carrying `user:token@` prints masked.
- [ ] For boxes 5 to 12, confirm each by a stub or small run first and tick a box with the reason when it does not hold.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:58 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: the review's actions change nothing the owner asked for; how the issue is cut into pull requests is the host's)
**After**: issue-actions
**Decision**: proceed

The owner started this drive on 2026-12-02: "yes" to "open two issues holding the kept items ..., comment on each of the seven ..., and close the seven. Then the adapter one can be driven first. Shall I?"

### Decisions made (owner may veto)
- The issue is delivered in two pull requests, as the review recommends. Part 1: boxes 1 to 3 (the flat root read as distro directories and the move the adapter then runs unasked; the second look at `layers.txt` around sync's swap; the token printed in the removed-route refusal). Part 2: boxes 4 to 12. Part 1's pull request says "Part of", part 2's "Closes". Undoing it: fold part 2 into part 1 before it is published.
- Manifest work: the lighter review level applies (issue 436 is open). One plan review, one code review round, suggestions deferred to one follow-up issue per pull request.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 14:03 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-652/plan.md` at `41027e12`

Two named parts in one plan. Part 1 (implement now): boxes 1 to 3. Step 0 confirms the tool half of box 1 with the real tool in a temporary root. The adapter then asks the tool for the layout through `status --json` (the tool's own parsed `layout`) only on the path about to run `add-distro`, and refuses unless the answer is a directory per distro. Box 2 adds a second `layers.txt` test before `echo dirs`, with a test seam. Box 3 masks and quotes the `init` command in the removed-route refusal. Part 2 (boxes 4 to 12) is planned in one or two lines per box.
