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

## Plan Review
**Status**: complete
**When**: 2026-12-02 14:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #652 — ros2_colcon adapter and registration from a manifest: defects and untrue sentences kept from the triage of deferred suggestions
**Plan**: `.agent/work-plans/issue-652/plan.md` at `41027e12`
**Branch**: `feature/issue-652`

Part 1 (boxes 1 to 3) reviewed in full; part 2 checked only for anything that would mislead its implementer (nothing found).

### What was run

The real tool (this branch's `tools/repos-manifest/src`, the workspace `.venv` Python, `vcs`) in temporary roots under the session scratchpad, with the two-repo, one-named-layer manifest of `test_tool_real_flat_root_add_distro`, each flat root given `core/build`, `core/install`, `core/log` and a root `build/`:

| Root state | `status --json` exit | `layout` printed | time |
|---|---|---|---|
| flat, `resolved/` removed | 0 | `flat` | 0.11 s |
| flat, `resolved/` and `state.yaml` removed | 0 | `flat` | 0.10 s |
| flat, `config.yaml` removed | 1 | none (no document; "config.yaml: not found") | 0.06 s |
| `init` cut short (`.repos-manifest/config.yaml` only, flat) | 1 | `flat` | 0.07 s |
| distro-dirs, nothing resolved for any distro | 0 | `distro-dirs` | 0.10 s |
| distro-dirs, a repo of the recorded distro missing | 1 | `distro-dirs` | 0.08 s |
| distro-dirs, manifest in a git repo that can no longer be reached | 1 | `distro-dirs` (the distro's `problem` names the manifest) | 0.07 s |
| `moving.yaml` present | 1 | none (the stopped-move refusal) | — |

Step 0, `add-distro fakefox2 --yes` on the flat roots:
- (a) `resolved/` removed, `state.yaml` kept: exit 0, no question; moved `core/`, `src/`, `build/` into `fakefox/` and removed every `build/`, `install/`, `log/`. The tool half of box 1 holds.
- (b) `resolved/` and `state.yaml` removed: exit 0, no question; moved `src/` and `build/` (the reserved names, `plan_move` adds them whatever is recorded) and changed `config.yaml` to distro-dirs, but left `core/`, its clone and its `build/`, `install/`, `log/` in the root beside `fakefox/` and `fakefox2/`. A half-moved root, not a refusal.
- (c) `config.yaml` removed: exit 1, "config.yaml: not found", nothing changed.

Also: on a flat root with `resolved/` removed, `sync --distro fakefox2` exits 1 ("this system does not record it (it records: fakefox)"); a bare `sync` exits 0 and writes `resolved/layers.txt` again.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Part 1 touches three files (adapter, its test file, `docs/manifest/design.md`), about 150 lines; small enough for the one code review round of the lighter level. |
| Issue alignment | Needs work | Boxes 1 to 3 covered; the issue review's actions are addressed (split, stub test, `TOOL_ADD_REFUSE` kept, mask and quote). Two parts of box 1's design are wrong against the real tool (findings 1, 2). Serves, as written: "Goal "A safeguard has to earn its cost" and manifest-based project setup, under `docs/design.md#the-design` (manifest section)" (finding 4). |
| File targeting | Good | `status_stub.py` lives inside the test file (heredoc at test_ros2_colcon.sh:2749), so no file is missing. |
| Consequences | Good | The flat refusal text and the stub status are listed; the design sentence is listed (finding 3 corrects what it must say). |
| Principle alignment | Needs work | Verify before claiming: two claims in step 1-2 are refuted by the runs above. Test what breaks: one test missing (finding 1). Only what's needed and Keep one current design: fine. |
| ADR compliance | Good | ADR-0017 (design text in the same change), ADR-0013, ADR-0022 (tool read only) handled. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment, must change]** The plan reads a failed `status` as no answer ("Failure of `status` (for example a manifest in a git repo that cannot be fetched offline) refuses"; test (iii) "status fails"). `status` exits 1 whenever any repo of any recorded distro is missing or unusable, or a distro cannot be resolved, and still prints the whole document with `layout` (table above: missing repo, unreachable git manifest, cut-short init all exit 1 with `layout`). `status.py` catches the manifest read's `ManifestError` per distro (`_plan`, status.py:186-193), so the git-manifest example is false. A guard that refuses on exit 1 would block a legitimate `setup --distro <new>` on a distro-dirs root with any missing repo. Resolution: read the document on exit 0 and 1, as `_rc_tool_status` does (A:1455-1459); refuse only when the exit is neither, or the reader finds no format-1 document or no `layout` of `flat`/`distro-dirs`. Add a stub test: `status` exits 1 with a `distro-dirs` document, and `add-distro fakefox2 --yes` still runs. Correct the step 2 sentence.
2. **[Issue alignment, must change]** The flat-case next step is wrong. Step 1 says print "`cd <root> && <tool> sync --distro <x>`-style next step ... the existing flat refusal text, A:1286-1295, reused". With `<x>` the new distro, `sync --distro <x>` fails on a flat root ("does not record it"), and the existing text interpolates `$_RC_TOOL_DISTRO`, which is empty on this path (layers.txt is gone, so no flat distro was read). What works: the tool's bare `sync` (or `sync --distro <recorded>`, the name taken from the document's `recorded_distros`), which writes `resolved/layers.txt` again, after which the adapter's existing flat refusal (with the add-distro move command) applies. Resolution: the refusal says the root is flat by the tool's own config with no resolved files, names the recorded distro from `recorded_distros`, and gives the sync step through `_rc_tool_sync_step` (or equivalent) for that distro; test (i) asserts that text and not `sync --distro fakefox2`.
3. **[Principle alignment, must change]** Step 0 (b)'s expected outcome and the open question ("moves nothing and refuses") are refuted: on a root that lost both `layers.txt` and `state.yaml`, `add-distro --yes` still moves the reserved entries (`src`, `build`, `install`, `log`; `plan_move`, add_distro.py:708-711), switches `config.yaml` to distro-dirs, and leaves every unrecorded named layer with its clone and build output in the root. The corrected sentence in the issue and `docs/manifest/design.md` says this, and the guard is still the fix on the adapter side. The half-move itself is a tool defect (question for the owner, below), outside this plan (ADR-0022).
4. **[Issue alignment, must change]** Serves line: "A safeguard has to earn its cost" is a bullet under the goal section "Quality of the work" (README.md:33-37), not a goal section, and `docs/design.md#the-design` with "(manifest section)" names no section. Name the goal section ("Quality of the work"; arguably "Trust, control and information" for the data loss) and the design section `docs/manifest/design.md#the-tool-route`, which step 6 edits.
5. **[Suggestion]** `printf %q` of a masked URL prints `https://\*\*\*@host/...`; mask first and either leave the masked URL unquoted or assert on the quoted form, and keep the placeholders (`<manifest>`, `<distro>`, `[--role <role>]`) unquoted so `${init/"<manifest>"/...}` still matches.
6. **[Suggestion]** The layout reader is a separate small reader (format 1, `layout` in `flat`/`distro-dirs`), not `_RC_STATUS_READER`, which requires one entry for a named distro.
7. **[Suggestion]** Cost: 0.07-0.11 s on these two-repo roots; it grows with the git calls per repo of every recorded distro (run from the root with no `--distro`) and adds one fetch for a manifest in a git repo. On the path that then runs `add-distro` (which clones) this is acceptable. No cheaper command prints the layout (`show` does not); calling the tool's `read_config` through its Python would be cheaper but binds the adapter to the tool's internals, so `status` stays the right choice.
8. **[Suggestion]** States the guard never sees: `moving.yaml` is refused earlier by `_rc_tool_usable` (A:1156-1167; `status` would exit 1 with no document there anyway). A cut-short `init` always has `config.yaml` (`make_system_dir` renames it in with `.repos-manifest/`), so `status` reads `flat` and the guard refuses as it should. Say so in the comment; a stub test of the cut-short case is cheap.
9. **[Suggestion]** The real-tool adapter case: also run (b)'s state through the adapter, since it is the worse outcome.

### Summary

The central choice (ask the tool's `status --json` for the layout only on the path to `add-distro`) holds: it prints `layout` in every state the guard must handle except a missing `config.yaml`, where refusing is right and `add-distro` refuses too. The plan needs its failure rule changed to read the document on exit 1, its flat-case next step changed to the recorded distro's sync, the step 0 (b) expectation and Serves line corrected; then part 1 is ready and fits one review round. Part 2 has nothing misleading.

### Recommended Actions

- [ ] Read the `status` document on exit 0 and 1; refuse only on another exit or no `layout`; add the exit-1 `distro-dirs` stub test; correct step 2's git-manifest sentence.
- [ ] Flat-case refusal: name the recorded distro (from `recorded_distros`) and give its sync step, not `sync --distro <x>`; do not reuse text that interpolates the empty `$_RC_TOOL_DISTRO`.
- [ ] Correct step 0 (b) and the open question to the observed half-move; the docs sentence says it.
- [ ] Fix the Serves line: goal section and `docs/manifest/design.md#the-tool-route`.

### Question for the owner

- `add-distro --yes` on a flat root that lost `layers.txt` and `state.yaml` half-moves it (finding 3). Open a tool issue for `plan_move` to refuse when named layers on disk are not recorded?

## Checkpoint
**Status**: complete
**When**: 2026-12-02 14:04 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: the review upholds the plan's central choice and its four must-change items are each a stated fix; under the lighter review level for manifest work this is the one plan review)
**After**: plan
**Decision**: proceed

The plan review at cf7950c1 was needs-work with four must-change items and no change of approach. The host proceeds with them as binding directions; the implementer brings `plan.md` in line in its first commit.

### Binding directions for the implementer
1. The layout guard reads the `status --json` document on exit 0 or 1, as `_rc_tool_status` does. It refuses only on another exit, or when there is no format-1 document whose `layout` is `flat` or `distro-dirs`. A stub test: `status` exits 1 with a distro-dirs document, and `add-distro` still runs.
2. On a flat answer the refusal names the recorded distro (from the document's `recorded_distros`) and gives that distro's sync step, not `sync --distro <new>`, which the tool refuses on a flat root. It does not reuse text that inserts an empty `$_RC_TOOL_DISTRO`.
3. Step 0 is settled by the plan review's run with the real tool, and the plan, the issue's first box (by a comment, not an edit) and `docs/manifest/design.md` say what it showed: with `resolved/` removed, `add-distro <other> --yes` exits 0 with no question, moves the root and removes every `build/`, `install/` and `log/`; with `resolved/` and `state.yaml` both removed it exits 0 and leaves a half-moved root (a named layer left in the root beside the distro directories); with `config.yaml` removed it exits 1 and changes nothing. The real-tool test runs both of the first two states through the adapter.
4. The plan's Serves line names real sections: the "Quality of the work" section of `docs/principles.md` and `docs/manifest/design.md#the-tool-route`.

The review's suggestions are taken where they cost nothing in the same lines: mask the url first and keep placeholders unquoted; a separate small reader for the layout; the code comment says the guard never sees `moving.yaml` (`_rc_tool_usable` refuses first) and that a cut-short init reads `flat`.

### Decisions made (owner may veto)
- Proceed on a needs-work plan review with its four items as directions, with no second plan review (the lighter level allows one). Undoing it: a `revise` here and one more review, about 10 minutes.

### For the owner
- The review's run found a tool fault outside this issue: `add-distro` on a flat root that has lost `resolved/` and `state.yaml` half-moves the root where it should refuse. Whether it goes into issue 653 (the kept manifest-tool defects) is his.

## Implementation
**Status**: complete
**When**: 2026-12-02 14:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-652 at `52737e9d`

Part 1 (boxes 1 to 3), five commits:
- `934bf6c2` plan.md brought in line with the checkpoint's four directions (step 0 settled with its three outcomes; the document read on exit 0 or 1; the flat refusal names the recorded distro's sync; the Serves line) and the review's suggestions.
- `aaf06bb6` box 1: `_rc_tool_config_layout` and a separate reader, `_RC_LAYOUT_READER`, read `layout` and `recorded_distros` from the tool's `status --json` (run in the root, no `--distro`, on exit 0 or 1), only on the path that is about to run `add-distro`. Only distro-dirs goes on. A flat answer is refused (exit 1), naming the recorded distro and its `_rc_tool_sync_step` (a bare sync when none is recorded). No answer (another exit, no format-1 document, no layout, the venv's Python missing) is refused (exit 1). Tests: `test_tool_setup_distro_asks_the_tool_for_the_layout` (stub: flat with resolved/ removed, its own distro, no distro recorded, init cut short, no config.yaml, distro-dirs, exit 1 with a distro-dirs document runs add-distro, exit 2, four bad documents, the venv's Python gone, a resolved distro not asking). `test_tool_real_flat_root_lost_resolve` (real tool and vcs: states (a) and (b) refused with the tree and build output unchanged; the printed sync step run as printed, after which the flat refusal's add-distro command applies). The stub status gains `layout`, `recorded_distros` and a call with no `--distro`.
- `1038f407` box 2: `_rc_tool_layout` looks at `resolved/layers.txt` once more before `dirs`. Test `test_tool_layout_second_look_across_a_swap`; it fails without the change.
- `1cf9ce9a` box 3: `_rc_shown_word` (as it is, or in single quotes); the source is masked with `mask_url_userinfo` before it is quoted, and the placeholders are left as they are. Tests are in `test_source_without_tool_root_refused`; they fail without the change.
- `52737e9d` docs: `docs/manifest/design.md` (the tool route, and "A root that sets source"), the adapter header, and the tool-route bullet in `docs/design.md` with a change-log row.

Differences from the plan and the directions:
- Serves: the "Quality of the work" section is in `README.md`, not `docs/principles.md` as the checkpoint says. plan.md names `README.md#quality-of-the-work`.
- Box 2: no production seam function. The test overrides `[`, the method `test_tool_distros_counts_each_name_globbed` already uses (prior art), so the adapter gains no no-op function.
- Box 3: the settings file already refuses a `source` with a user name or password (`_project_registry.sh`), so a token cannot reach this refusal today. The mask is defence in depth, tested by calling `_rc_refuse_removed_source` directly. The quoting fixes a real case: an https source holding `$` or `;` passes the settings check and was printed unquoted.
- Step 0 run again by the implementer with the real tool (temporary directory under the session scratchpad, removed): (a) exit 0, every build/install/log removed; (b) exit 0, `core/` left with its build output, config switched to distro-dirs; (c) exit 1, nothing changed. Issue comment: https://github.com/rolker/agent_workspace/issues/652#issuecomment-7355842986

Suites, each run on its own with bash: test_ros2_colcon.sh 1770 passed, 0 failed, 0 skipped; test_adapter.sh 267/0; test_register_project.sh 426/0; test_project_registry.sh 423/0; test_project_file.sh 815/0; test_background_checks.sh 221/0; test_worktree_create.sh 113/0. Commits used SKIP=validate-script-tests. The full pass is left to the host. shellcheck passed on the changed scripts.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 14:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-652 at `bf2258e7`
**Base**: main
**Depth**: Standard (reason: 6 files, +804 -24, a guard on a destructive path; part 1 of 2, boxes 1 to 3)
**Must-fix**: 2 | **Suggestions**: 5
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes (the lighter level for manifest work allows this one round only, so the host decides; both must-fix are mechanical)

Specialists: static analysis (shellcheck --severity=warning on adapter.sh and test_ros2_colcon.sh: clean); governance; plan drift (only docs/design.md beyond the plan's files, required by ADR-0017; the `[` override in place of the planned seam is stated in the Implementation entry); Claude adversarial (fresh subagent); cross-model: Gemini completed; Codex first failed on its usage limit, then completed on a retry after the limit reset. Run: test_ros2_colcon.sh, 1770 passed, 0 failed, 0 skipped (vcs present, so the real-tool tests ran). The guard holds: one call site runs add-distro (adapter.sh:1460); the layout reader refuses text before the document, trailing text, a top-level array, format 1.0 or 2, and a `layout` held only in a nested object (probed); a distro-dirs answer on status exit 1 goes on to add-distro (stub test); the status and add-distro both run from `cd "$root"`, so a relative or linked root gives both commands the same directory.

Dismissed: Gemini's two must-fix items (`_rc_shown_word` breaks on a single quote; `&` in `$git_form` under patsub_replacement). Neither reproduces on bash 5.3 or under BASH_COMPAT 50, 51 and 52: `a'b` prints `'a'\''b'` and evaluates back to `a'b`; the replacement is quoted, so `&` stays literal. Also dismissed: Gemini's bare-`layout` reader line (the reader never prints one); Codex's resolver path holding `<manifest>`; Codex's window after the second look (the status guard refuses a flat root that is misread this way).

### Findings
- [x] (must-fix) The comment says "an init cut short always has config.yaml, and reads flat"; an `init --distro-dirs` cut short reads distro-dirs (init.py:366 records `LAYOUT_DISTRO_DIRS if distro_dirs`). Say a flat init cut short reads flat — `.agent/project_types/ros2_colcon/adapter.sh:1347`
- [x] (must-fix) `mask_url_userinfo` masks up to the last `@`, so an https source with `@` in its path, which the settings file accepts (`_project_registry.sh:977`, and it refuses any `@` in the authority), now prints `init 'https://***@v2.git' ...` for `https://example.invalid/team/repo@v2.git`, a wrong command (it printed correctly before). The design sentence "the URL with any user name and password masked" (`docs/manifest/design.md:104`) is then untrue. Mask only an `@` in the authority, and add a test with `@` in the path — `.agent/project_types/ros2_colcon/adapter.sh:786`
- [ ] (suggestion) Between status and add-distro, a root changed to a flat config would still be moved under `--yes`. Only the tool can close this under its lock (for example, add-distro refusing to move under `--yes`, or an expected-layout option). It goes with issue 653's tool items (ADR-0022) — `.agent/project_types/ros2_colcon/adapter.sh:1460`
- [ ] (suggestion) When the venv's python3 is missing, the next step printed is still "Deal with what the tool reports (… status)", which reports nothing there. Name `make install-repos-manifest` as the step for that cause — `.agent/project_types/ros2_colcon/adapter.sh:1443`
- [x] (suggestion) The design text says a flat answer names the recorded distro's `sync --distro <recorded>`. When no distro is recorded, the code prints a bare `sync`; say so — `docs/manifest/design.md:209`
- [x] (suggestion) The design text groups "an init cut short" with the outcome the real tool showed (asks nothing, exits 0, moves the root). The plan review ran add-distro on the two populated states only, so split the cut-short case from the verified outcome — `docs/manifest/design.md:199`
- [ ] (suggestion) The `[` override in `test_tool_layout_second_look_across_a_swap` depends on `_rc_tool_layout` testing with `[` rather than `[[`. Note this in the test's comment, so a later switch to `[[` does not silently disable the test — `.agent/scripts/tests/test_ros2_colcon.sh:4621`

## Implementation
**Status**: complete
**When**: 2026-12-02 14:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-652 at `8e22f436`
**Addressed**: Local Review (Pre-Push) at `bf2258e7` (2026-12-02 14:29 -05:00)
**Commits**: 7e638e83, 8ff45006, 5fcea29e, 8e22f436

### Actions
- [x] (must-fix) The comment on an init cut short now says it reads the layout init was given: flat, or distro-dirs for `init --distro-dirs` (init.py records it in config.yaml, written before any clone) — `.agent/project_types/ros2_colcon/adapter.sh:1347` (7e638e83)
- [x] (must-fix) The URL source in the refusal's init command is masked only in the part before its path, as the settings check reads it; an `@` in the path is printed as it is. The fault is not in `mask_url_userinfo`: it masks up to the last `@` by design (more, never less, as the tool's `mask_url`, for values the other callers take unchecked), so the call site masks itself and the shared function is unchanged. Tests: a token with an `@` in the path (masked, path kept) and an accepted source with `@` in the path (printed whole); `docs/manifest/design.md:104` says what is masked — `.agent/project_types/ros2_colcon/adapter.sh:786` (8ff45006)
- [ ] (suggestion) Between status and add-distro, a root changed to flat would still be moved under `--yes` — `.agent/project_types/ros2_colcon/adapter.sh:1460` (left open: deferred by the host to a follow-up issue)
- [ ] (suggestion) A missing venv `python3` still names `status` as the next step — `.agent/project_types/ros2_colcon/adapter.sh:1443` (left open: deferred by the host to a follow-up issue)
- [x] (suggestion) With no distro recorded the flat refusal names a bare `sync`; the design text says so — `docs/manifest/design.md:209` (8e22f436)
- [x] (suggestion) The cut-short init is split from the add-distro outcome the real tool showed, says no real-tool run covered it, and says an `init --distro-dirs` cut short records a directory per distro — `docs/manifest/design.md:199` (5fcea29e)
- [ ] (suggestion) The `[` override's dependence in `test_tool_layout_second_look_across_a_swap` — `.agent/scripts/tests/test_ros2_colcon.sh:4621` (left open: deferred by the host to a follow-up issue)

### Checks
- `bash .agent/scripts/tests/test_ros2_colcon.sh`: Results: 1775 passed, 0 failed, 0 skipped (run on the code of 8ff45006; the later commits change docs only). No shared function changed, so no other suite was needed. The full pre-commit pass is left to the host.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 14:39 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: a first full-pass failure before publish goes to a fix pass; manifest-work rule, the fix pass for the one review's must-fix is not sent to a second round)
**After**: publish
**Decision**: address

The fix pass for the one code review round ended at fcfcb2a8. Main moved while it ran (pull request 651, issue 550, CI runs after the merge, landed as ccd6c96a), so the pass before publish is owed on a trial merge, and the trial merge conflicts:

Full pass: failed on fcfcb2a8ae32dba680568e9ebd23bcb0fe613e98, trial-merged with main ccd6c96a1c703514ef42c1fb05935765557f5ca9

```text
Auto-merging docs/design.md
CONFLICT (content): Merge conflict in docs/design.md
```

(read with `git merge-tree --write-tree --name-only HEAD origin/main`; no trial worktree was made.) A pass run in the issue's worktree on fcfcb2a8 alone, main not merged in, exited 0 with every hook passed; it does not stand, since main is not in it.

The fix pass merges ccd6c96a1c703514ef42c1fb05935765557f5ca9 into the branch, keeps both sides in `docs/design.md`, and changes nothing else.

## Implementation
**Status**: complete
**When**: 2026-12-02 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-652 at `aca0bb16`
**Addressed**: Checkpoint (After: publish, Decision: address) at 2026-12-02 14:39 -05:00 — the trial merge with main ccd6c96a conflicting in `docs/design.md`
**Commits**: aca0bb16 (merge of ccd6c96a1c703514ef42c1fb05935765557f5ca9)

### Actions
- [x] (must-fix) Merge main ccd6c96a into the branch, keeping both sides in `docs/design.md` — `docs/design.md:1409` (aca0bb16). One hunk conflicted: the change log, where main added three #550 rows (the triggers part, pull request 651, and two "Main merged into issue 550's branch" rows) and this branch added its #652 row at the same place. Both kept word for word, main's three (already on main) before #652's, as earlier merges ordered them. Main's other `docs/design.md` changes (the Rules paragraph, the Hooks row, the Merge gate `never` text, the 0004 and 0005 register rows) merged without conflict, as did the branch's tool-route bullet.

### Checks
- `git diff ccd6c96a HEAD --stat`: 6 files, only this branch's: `.agent/project_types/ros2_colcon/adapter.sh`, `.agent/scripts/tests/test_ros2_colcon.sh`, `.agent/work-plans/issue-652/plan.md`, `.agent/work-plans/issue-652/progress.md`, `docs/design.md` (4 +-: the tool-route bullet and the #652 row), `docs/manifest/design.md`; 904 insertions, 24 deletions. Nothing of main's is lost.
- Neither the branch's lines in `docs/design.md` nor its `docs/manifest/design.md` text mentions CI or pull requests, so main's change makes none of them untrue.
- `bash .agent/scripts/tests/test_ros2_colcon.sh` on aca0bb16: Results: 1775 passed, 0 failed, 0 skipped.
- `SKIP=validate-script-tests pre-commit run --files docs/design.md docs/manifest/design.md`: every hook passed or had no files; "Check docs/design.md anchors resolve" passed. The full pre-commit pass is left to the host.
- The three open suggestions of the Local Review (Pre-Push) entry stay open.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 14:47 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass and full-pass fix, no second round)
**After**: publish
**Decision**: publish

Full pass: passed on 9f4a77e5f1a2df05609fc9a36c18ac9eb096e355, contains main ccd6c96a1c703514ef42c1fb05935765557f5ca9

Run in the issue's worktree with `pre-commit run --files` over the branch's changed files: exit 0, every hook passed or had no files, the script-tests suite hook included.

The one code review round (81fe5aa9) had two must-fix items, both fixed by the one fix pass (7e638e83, 8ff45006), which also corrected two sentences in `docs/manifest/design.md` that the host raised from suggestions (5fcea29e, 8e22f436). The trial merge with main then conflicted in `docs/design.md`; main ccd6c96a was merged in as aca0bb16, both sides kept. No second review round reads the fix pass or the merge: the cold read, this pass and CI on main after the merge do.

### Suggestions left open, deferred to one follow-up issue at the merge
- `.agent/project_types/ros2_colcon/adapter.sh` (the `add-distro --yes` call in `_rc_tool_setup_distro`, 1460 at the review): the gap between the `status` call and `add-distro --yes` can only be closed inside the tool, under its lock. Already noted in issue 653's half-move box on the owner's yes.
- `.agent/project_types/ros2_colcon/adapter.sh` (1443 at the review): when the venv's `python3` is missing, the printed next step ("... status") does not help; it should name `make install-repos-manifest`.
- `.agent/scripts/tests/test_ros2_colcon.sh` (4621 at the review): the `[` override works only while `_rc_tool_layout` tests with `[` and not `[[`; a comment should say so.

Outside reviewers: Gemini ran in the review round, its two must-fix claims checked by running the code and rejected; Codex failed once on a usage limit, ran on a retry and found the masking must-fix. Copilot was not requested.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 14:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #655 at `a622870c`
**Sources**: 2 (Local Review (Pre-Push) @ `bf2258e7`, stale: code changed since, its boxes carried by the Checkpoint at 9f4a77e5; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No reviews, inline comments or conversation comments on the pull request. No check ran on the head: pull requests no longer start CI (pull request 651); CI runs on main after the merge. Copilot was not requested.

The review round's two must-fix items hold at the head:
- 7e638e83: the comment above `_rc_tool_config_layout` (`.agent/project_types/ros2_colcon/adapter.sh:1357`) now says an init cut short has the layout init was given, flat or distro-dirs for `init --distro-dirs`.
- 8ff45006: the refusal's git-form init command (`adapter.sh:783-796`) masks only an `@` in the authority (`src_auth="${src_rest%%/*}"`), so `https://user:tok@host/team/repo@v2.git` prints `https://***@host/team/repo@v2.git`; tests at `.agent/scripts/tests/test_ros2_colcon.sh:2999-3012` cover a token with `@` in the path and an accepted source with `@` in the path; `docs/manifest/design.md:106` says what is masked.

The merge aca0bb16 (main ccd6c96a): `git diff ccd6c96a HEAD -- docs/design.md` shows only the branch's tool-route bullet and its #652 change-log row; main's three #550 rows are kept word for word before it. Nothing of main's is lost. One gap, below: no change-log row for the merge itself.

### Findings
- [ ] (suggestion, carried from Local Review (Pre-Push) @ `bf2258e7`; deferred by the host to a follow-up issue) Between the `status` call and `add-distro --yes`, a root changed to a flat config would still be moved; only the tool can close this under its lock (already noted in issue 653's half-move box) — `.agent/project_types/ros2_colcon/adapter.sh` (`_rc_tool_setup_distro`, the `add-distro --yes` call, 1460 at the review)
- [ ] (suggestion, carried from Local Review (Pre-Push) @ `bf2258e7`; deferred by the host to a follow-up issue) When the venv's `python3` is missing, the printed next step ("... status") reports nothing there; name `make install-repos-manifest` for that cause — `.agent/project_types/ros2_colcon/adapter.sh` (1443 at the review)
- [ ] (suggestion, carried from Local Review (Pre-Push) @ `bf2258e7`; deferred by the host to a follow-up issue) The `[` override in `test_tool_layout_second_look_across_a_swap` works only while `_rc_tool_layout` tests with `[`, not `[[`; a comment should say so — `.agent/scripts/tests/test_ros2_colcon.sh` (4621 at the review)
- [ ] (suggestion, this triage) The merge of main ccd6c96a added no change-log row, though the change log's rule is one row per change to the file with the document's line count after it, and every earlier merge into an issue branch that touched the log added a "Change log | Main merged into issue N's branch ..." row (#644, #643, #550 twice, #551, #488, #459, #429). The last row (#652) says 1458, the branch file before the merge; the file is now 1466. Add the row (count 1467 with it), or the #652 row gets its count fixed at the merge — `docs/design.md:1412`

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-02 14:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #655 at `a622870c`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 3

Codex ran on the title, URL and final diff (EXIT=0). Its one must-fix was checked against the code and the tool at the head and reclassed as a suggestion: the gap is a concurrent outside change between two commands, the tool never writes a distro-dirs to flat change (add_distro.py only goes flat to dirs; only a fresh init writes flat), add-distro has no option to state an expected layout (cli.py: --yes only), and before this PR add-distro --yes ran with no check at all. The first script run refused (no Closes keyword, as part 1 of 2) and was re-run with --issue 652.

### Findings
- [ ] (suggestion) Codex 1: the status --json layout check and add-distro --yes are two processes; an outside restore that turns a distro-dirs root flat between them would still be moved. Closing it needs the tool to take an expected layout on add-distro (a tool change, not this adapter) — `.agent/project_types/ros2_colcon/adapter.sh:1472`
- [ ] (suggestion) Codex 2: the URL form replaces the first literal `<manifest>` in the whole init string, so a resolver path holding a directory named `<manifest>` would be rewritten; the replacement predates this PR (same line on main) and needs that directory name; build the command from an explicit manifest slot — `.agent/project_types/ros2_colcon/adapter.sh:799`
- [ ] (suggestion) Codex 3: _RC_LAYOUT_READER drops recorded distro names outside [a-z0-9_]+ that the tool accepts (manifest.py NAME allows '-', e.g. ros-jazzy), so the flat refusal names no distro and a bare sync; nothing is destroyed and nothing false is said, but naming the recorded name and the adapter's rule would save a round trip — `.agent/project_types/ros2_colcon/adapter.sh:1337`

## Integrated Review
**Status**: complete
**When**: 2026-12-02 14:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #655 at `a622870c`
**Sources**: 3 (Integrated Review @ `a622870c` (covers the local head 4f258b87 via bookkeeping); Local Review @ `a622870c` (Codex cold read, covers 4f258b87 via bookkeeping); CI rollup)
**Cross-source confirmations**: 1
**CI**: none

Second triage. No reviews, inline comments or conversation comments on the pull request; no check ran on the head (pull requests no longer start CI); no Copilot review was requested. No code changed since the first triage: `git diff a622870c HEAD` touches only this issue's progress.md.

The reclassing of Codex's must-fix (the gap between `status --json` and `add-distro --yes`) to a suggestion is upheld. No path in the tool or the adapter turns a root the tool just reported as distro-dirs flat a moment later. The tool's writers of config.yaml are three: `init` (`init.py`), which builds the system directory aside and refuses when `.repos-manifest/` exists (`init.py:267`), so it never rewrites a set-up root; the move (`add_distro.py` `plan_move`/`_write_config`), which goes flat to distro-dirs only; and `_record_and_sync`, which writes `wanted`, built from the layout already recorded plus the new distro. `cli.py` has no other command that writes it. In the adapter (`.agent/project_types/ros2_colcon/adapter.sh`), nothing runs between `_rc_tool_config_layout` (1453) and `add-distro "$x" --yes` (1472) but echo, and the adapter's own init route refuses a root that holds `.repos-manifest/` (1960). What is left is an outside actor in that window (a hand restore of config.yaml, or removing `.repos-manifest/` and running init flat), which no check in the adapter can close: add-distro takes no expected layout (`cli.py:311`, `--yes` only), and before this pull request `add-distro --yes` ran with no check at all. The first triage's suggestion 1 and Codex 1 are that one gap, recorded once below.

### Findings
- [x] (cross-confirmed: Integrated Review @ `a622870c` carrying Local Review (Pre-Push) @ `bf2258e7` + Local Review @ `a622870c` Codex 1; suggestion, Codex's must-fix reclassed, upheld here) Between the tool's `status --json` layout read and `add-distro --yes`, an outside change that turns the root flat would still be moved, with no question under --yes. Closing it needs the tool's add-distro to take an expected layout and check it under its lock (a tool change; issue 653's half-move box notes it) — `.agent/project_types/ros2_colcon/adapter.sh:1472` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Integrated Review @ `a622870c`, from Local Review (Pre-Push) @ `bf2258e7`) When the venv's `python3` is missing, the printed next step ("Deal with what the tool reports (... status)") runs a status that reports nothing about it; name `make install-repos-manifest` for that cause — `.agent/project_types/ros2_colcon/adapter.sh:1455` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Integrated Review @ `a622870c`, from Local Review (Pre-Push) @ `bf2258e7`) The `[` function override in `test_tool_layout_second_look_across_a_swap` works only while `_rc_tool_layout` tests with `[`, not `[[`; a comment should say so — `.agent/scripts/tests/test_ros2_colcon.sh:4637` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Integrated Review @ `a622870c`) The merge of main ccd6c96a added no change-log row; the last row (#652) says 1458 lines, the file is now 1466. Add the merge row (1467 with it), or fix the #652 row's count at the merge — `docs/design.md:1412` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review @ `a622870c` Codex 2; older than this pull request) The URL form replaces the first literal `<manifest>` in the whole init string, so a resolver path holding a directory named `<manifest>` would be rewritten; build the command from an explicit manifest slot — `.agent/project_types/ros2_colcon/adapter.sh:799` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review @ `a622870c` Codex 3) `_RC_LAYOUT_READER`'s filter `[a-z0-9_]+` drops recorded distro names the tool accepts (with `-`, e.g. ros-jazzy), so the flat refusal names no distro and a bare sync; nothing is destroyed and nothing false is said, but naming the recorded name would save a round trip — `.agent/project_types/ros2_colcon/adapter.sh:1337` (deferred: deferred to issue 656 by the owner's merge answer)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-02 14:58 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"Merge, defer F1-F4 (Recommended)"

Asked as the findings checkpoint for pull request 655 after the Integrated Review at 2d638804: no must-fix open, six suggestions open. On his answer the six boxes were ticked as deferred to issue 656 (ros2_colcon setup --distro guard: six suggestions deferred from pull request 655), opened under the standing authorization for manifest work; with no box open `next` names this checkpoint `merge`, and his one answer is recorded here. The Codex cold read had already run (4f258b87, approved), so the answer was asked once with its result shown. The pass before the question stands:

Full pass: passed on 9f4a77e5f1a2df05609fc9a36c18ac9eb096e355, contains main ccd6c96a1c703514ef42c1fb05935765557f5ca9

(main still ccd6c96a when asked; `git diff --name-only 9f4a77e5 HEAD` lists only this timeline.)

The dialog gave: what the change does; the checks (the full pass, the adapter suite's 1775 passed and 0 failed, no CI on pull requests since pull request 651, one code review round whose fix pass no second round read, the cold read approved); F1, that Codex classed the gap between the layout check and `add-distro` must-fix and two reviewers made it a suggestion, with the reasons; F2, a recorded distro name with a hyphen dropped from the refusal; F3, no change-log row for the merge of main; F4, the three small ones; F5, that nothing was run on a real project root. The option he chose read: "Merges into main now. I open one follow-up issue holding F1 to F4 first, as the lighter level gives. Issue 652 stays open for part 2." The other choices were to fix F2 and F3 first, hold, and stop.

Outside reviewers: Gemini and Codex ran in the one review round, Codex after one failure on a usage limit; Codex ran as the cold read and raised one point of substance, classed a suggestion on review. Copilot was not requested.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 14:59 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: the plan changed after its review, so proceed is not open; revise is the only host answer)
**After**: plan
**Decision**: revise

Pull request 655 (part 1 of 2, boxes 1 to 3) merged as fd83ef95 on the owner's answer. The issue is still open because that pull request said "Part of #652": part 2, boxes 4 to 12, is not delivered. `plan.md` was changed after the plan review at cf7950c1 (the implementer's alignment commit 934bf6c2), and its part 2 gives only one or two lines per box, so the plan is refreshed for part 2 and gets its one plan review.

### Directions for the revised plan
- Mark part 1 delivered (pull request 655). Plan part 2 in full: boxes 4 to 12 of the issue, each confirmed by a stub or a small run before it is fixed, and ticked with the reason if it does not hold. Its pull request says "Closes #652".
- Fold in two boxes of issue 656 (the six suggestions deferred from pull request 655) that touch the same files and are a few lines each: the recorded distro name with a hyphen dropped by `_RC_LAYOUT_READER`, and the missing change-log row and line count in `docs/design.md`. The pull request body names them as "Part of #656". The other four boxes of issue 656 stay there.

### Decisions made (owner may veto)
- The two small boxes of issue 656 ride with part 2 (the lighter level folds a trivial part into the next real pull request). Undoing it: drop them from the plan before implementation.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 15:12 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-652/plan.md` at `c2483f42`

Part 1 marked delivered (pull request 655, fd83ef95). Part 2 planned in full as eleven commits (issue boxes 4 to 12 plus two boxes of issue 656: the hyphenated distro name and the change-log row), each with a confirm step, fix and test; the riskiest are boxes 9, 4, 6 and 12, in that order. Box 9 was settled against the tool's own check (`check_git_location`, run on this branch): `https:///x`, `ssh://host`, `user@host:` and a control character after `gh:` are all refused by init, so the dry run must refuse them; the plan mirrors the simple rules in bash and tests them with the tool as oracle, leaving the invisible-Unicode set to init. No box was found not to hold. Open for the plan review: box 9 mirror versus asking the tool.

## Plan Review
**Status**: complete
**When**: 2026-12-02 15:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #652 — ros2_colcon adapter and registration from a manifest: defects and untrue sentences kept from the triage of deferred suggestions
**Plan**: `.agent/work-plans/issue-652/plan.md` at `c2483f42`
**Branch**: `feature/issue-652`

Part 2 only (part 1 delivered in pull request 655). Commit numbers below are the plan table's "Commit" column; box numbers are the issue's.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Needs work | Eleven commits over eight files fit one code review round only if commit 9's bash mirror is cut (finding 1); otherwise commit 9 is the one to move to a later pull request. |
| Issue alignment | Needs work | Every box is covered and each has a confirm step. Commit 1 (656's hyphen box) does not hold as a useful change (finding 2). |
| File targeting | Good | `test_register_session_root.sh` also registers with `--manifest` and should be run for commits 5, 8 and 9 (suggestion). |
| Consequences | Good | design.md sentences ride with each commit; change-log row last. |
| Principle alignment | Needs work | "A safeguard has to earn its cost" and "Only what's needed" against commit 9's mirror; "Test what breaks" against commit 10's text check (finding 4). Serves: "Quality of the work" (`README.md#quality-of-the-work`, anchor at README.md:33) and `docs/manifest/design.md#the-tool-route` (:134): checked, present. |
| ADR compliance | Good | ADR-0017 (design text with each commit), ADR-0013, ADR-0022 (no tool change; finding 1 keeps it so). |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle alignment / Scope] Commit 9 (box 9): keep the one URL rule, drop the bash mirror of the tool's URL checks.** The defect the box states is the contradiction: run here, `user@host:` gives `manifest_is_remote`=true and `manifest_is_url`=false, so it is told to add `--manifest-path` and then to drop it. Part (a), one rule, fixes that. Part (b) mirrors a subset of `_Checker.url_path`/`ssh_address`/`authority` (manifest.py:299-410), which also refuses the `<transport>::<address>` form, misplaced brackets and a `%` anywhere in an ssh url; the planned list leaves these out, so the mirror is partial on day one (run here: the tool refuses `ext::sh`; `manifest_is_url` accepts it). The oracle table checks only rows chosen by hand, so it catches a tool rule loosened, never a rule added: it does not keep the copy from drifting. The real run already refuses each of these at init and rolls back, and the dry run passes an unreachable repo or a missing `--manifest-path` the same way, so this is a dry-run preview gap, not harm; R:951's comment already says "the rest of the URL is init's". Resolution: (a) alone, plus one design.md sentence that the dry run checks the scheme and `--manifest-path`, and init the rest of the location. If the owner wants the dry run to match init, the way is to ask the tool through a command that checks a location without fetching (a tool change under ADR-0022, its own pull request), not a module import of `check_git_location` and not a bash copy.
2. **[Issue alignment] Commit 1 (656, hyphenated distro): widening `_RC_LAYOUT_READER` to the tool's NAME rule names a distro the adapter refuses everywhere else.** The adapter's distro rule is `^[a-z0-9_]+$` at A:464, A:1025, A:1133, A:1176 (`_rc_tool_flat_select`: "invalid ROS distro name" for a `# distro:` line), A:1413 (`setup --distro`) and A:850; a ROS distro is `/opt/ros/<name>`. Printing `sync --distro ros-jazzy` leads to a root whose next call is refused at A:1176. Resolution: tick 656's box with that reason and change nothing, or, if anything, say in the flat refusal that the recorded distro is not one the adapter can use; do not widen the filter.
3. **[Principle alignment] Commit 3 (box 12): `-e || -L` then `head` blocks on a FIFO.** With the gate widened, a `.worktree-repos` that is a named pipe reaches `head -n1` and hangs the call (today `-f` skips it). Resolution: keep reading only a regular file; refuse any other existing entry (`-e || -L` but not `-f`) by name without reading it ("is not a regular file"), and let `head` fail only for an unreadable regular file. The test adds the FIFO row (`mkfifo`) with a timeout.
4. **[Principle alignment] Commit 10 (box 5): the text check is no test of the sequence; test the sequence.** A grep that two sentences are in SKILL.md shows they are there, not that they work. The sequence itself is testable and has no test: the existing stub test (ii) covers `add-distro` on a distro-dirs root, and the real-tool tests init distro-dirs with one distro only (`test_tool_real_init_and_sync`, test_ros2_colcon.sh:5446). Run here with the real tool (scratchpad, manifest listing fakefox and fakefox2): `init --distro-dirs --distro fakefox` exit 0; `status --json` (no `--distro`) exit 0, `layout` distro-dirs, `recorded_distros` [fakefox]; `add-distro fakefox2 --yes` exit 0, both distro directories and resolves present. So the sequence works through the tool on a fresh root; add the adapter half (`setup --distro fakefox2` after that init) as a real-tool test beside test_tool_real_init_and_sync. The skill text must also say whether the one yes covers the later `setup --distro <next>` calls, each of which fetches repos; the plan's wording ("after the yes for the first setup") leaves it open.
5. **[File targeting] Commit 8 (box 6): walk the physical path, as `find_system` does.** `find_system` (system.py:334) walks `Path(os.getcwd())` and every parent to `/`, with `os.path.lexists`: physical, and it does not stop early. R's `abs_path` (R:685) gives a physical path only when the root exists; for a new root it is lexical, so a `dirname` walk of `/a/link/new` (link to `<system>/sub`) checks `/a`, not `<system>`, and the dry run passes where init refuses. Resolution: resolve the nearest existing ancestor with `pwd -P` and walk from there, `-e || -L` on each `.repos-manifest`, to `/`; add a test row with a link in the path.

### Answers to the host's six points

1. Box 9: see finding 1. The mirror is not right; one URL rule plus a stated residual is. Asking the tool is right only through a tool command (not available today; the dry run already requires the tool installed at R:~995, so calling it would add no dependency).
2. Box 6: the check sits inside `if [ -n "$MANIFEST" ]`, so only registrations that run init are affected; init under such a parent always refuses today (run here: init in `<system>/inner` gives "a system is already set up in <system>"), so nothing that works is refused. No worktree or test sandbox registers a manifest root under a holder (test_register_project.sh:865's `mroots/setup` is used only as a root; no `.repos-manifest` in `$HOME`, `/tmp`, `/` or the workspace). The walk must be physical and run to `/` (finding 5).
3. Box 4: `_rc_tool_usable` (A:1207) returns 0 on a usable root, so the "set up already" text is unchanged there; on an unusable one both old and new paths return 1, and the new text (stopped move naming `adding:`, or `_rc_tool_unusable`'s "fix or remove") is truer than "set up already". Registration never reaches these calls (it refuses a root holding `.repos-manifest` first). No new refusal, no worse message found.
4. Box 5: the sequence works on a fresh root through the tool (run above) and through part 1's guard (status's `layout` is distro-dirs right after init); a text check is not a real test (finding 4).
5. Box 12: the reading is right: A:123-124 and design.md:266 speak of `.worktree-repos`. `-e || -L` refuses nothing that works today (no code writes a directory or link there; no test builds one), but opens a hang on a FIFO (finding 3).
6. Hyphen: does not work in the rest of the adapter (finding 2).

### Summary

Nine of the eleven commits are sound as planned. Drop commit 1 (tick 656's box), cut commit 9 to its one URL rule, and tighten commits 3, 8 and 10 as above; the result fits one code review round.

### Recommended Actions

- [ ] Commit 9: one URL rule only; design.md says what the dry run leaves to init; no bash mirror, no oracle table (finding 1)
- [ ] Commit 1: tick 656's hyphen box with the reason (the adapter's distro rule), no code change (finding 2)
- [ ] Commit 3: refuse a non-regular `.worktree-repos` without reading it; FIFO test row (finding 3)
- [ ] Commit 10: real-tool adapter test of init distro-dirs then `setup --distro <next>`; skill says whether the one yes covers the adds (finding 4)
- [ ] Commit 8: physical walk from the nearest existing ancestor to `/`; test with a link in the path (finding 5)
- [ ] Suggestion: run `test_register_session_root.sh` with commits 5, 8 and 9

## Checkpoint
**Status**: complete
**When**: 2026-12-02 15:06 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: nine of eleven commits are upheld and each of the five must-change items is a stated fix; under the lighter review level this is part 2's one plan review)
**After**: plan
**Decision**: proceed

The plan review at 6ac57c11 was needs-work with five must-change items. The host proceeds with them as binding directions; the implementer brings `plan.md` in line in its first commit.

### Binding directions for the implementer
1. Commit 9 (box 9, location patterns): keep part (a) only, the one rule that ends the contradictory advice for `user@host:` (a remote form needs a character after the colon, as `manifest_is_url` asks). Drop part (b), the bash mirror of the tool's URL rules and its oracle table. Add one sentence to `docs/manifest/design.md` saying that registration's dry run checks the form of the location only and leaves the rest of the URL to `init`, whose refusal rolls the registration back. The box's second half (the dry run passing locations `init` refuses) is ticked with that reason.
2. Commit 1 (issue 656's hyphenated distro name): change no code. The adapter allows only `^[a-z0-9_]+$` for a distro name everywhere else, and `_rc_tool_flat_select` refuses a `# distro:` line with a hyphen, so naming such a distro in the refusal would point at a root the next call refuses. The reason goes into the implementation entry for the host to carry to issue 656; do not edit or comment on issue 656.
3. Commit 3 (box 12, the `.worktree-repos` gate): refuse any existing entry that is not a regular file without reading it (a named pipe must never reach `head`). A test row with a FIFO, under a timeout, beside the dangling link and the directory.
4. Commit 10 (box 5, onboarding with several distros): add a real-tool adapter test that sets up a first distro with `--distro-dirs` and then runs `setup --distro <next>`, beside the text check. The skill text says that each later `setup --distro` fetches repos and is covered by its own yes, shown with the first (every write waits for a yes).
5. Commit 8 (box 6, a parent holding `.repos-manifest`): resolve the nearest existing parent of the root physically (`pwd -P`) and walk from there to `/`, as the tool's `find_system` does. A test row with a link in the path.

Also: run `test_register_session_root.sh` with the register suites for commits 5, 8 and 9.

### Decisions made (owner may veto)
- Registration's dry run stays a preview of the location's form and says so; it does not copy the tool's URL rules. Making it refuse everything `init` refuses needs a tool command that checks a location without fetching, a pull request of its own. Undoing it: that tool command, later.
- The hyphenated distro name is closed with no code change, for the reason in direction 2.
- Proceed on a needs-work plan review with its items as directions, no second plan review (the lighter level allows one).

## Implementation
**Status**: complete
**When**: 2026-12-02 15:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-652 at `656bf568`

Part 2 (issue boxes 4 to 12 and issue 656's change-log row), the plan brought in line with the checkpoint's five directions in its first commit (94fbc027). Each box's fault was first shown by its new test failing on the unchanged code.

- Box 11 (45eb7318): an unreadable flat `layers.txt` was reported as having no `# distro:` line (confirmed with `chmod 000`). `_rc_tool_flat_select` now tests `-r` first and says "cannot be read (permissions)". Test in test_tool_flat_root; skipped with a message when run as root.
- Box 12 (67ef271a): a `.worktree-repos` that was a dangling link, a directory or a named pipe fell through as no record (confirmed). Any existing entry that is not a regular file is now refused by name without being read, so a pipe never reaches `head`. Test rows: dangling link, directory, FIFO under `timeout 20`, and a link to a regular file still read.
- Box 10 (66f77ca6): `.agent/projects.local.example` said to run `init` by hand for a manifest in a git repo. It now names `--manifest <repo url> --manifest-path <file> [--manifest-ref ...]`. No test reads that text; it was checked against register's usage text.
- Box 6 (e0d67891): registering under a parent that holds `.repos-manifest` passed the dry run, and the real run then registered and rolled back (confirmed). The dry run now walks the physical parents (`pwd -P` from the nearest existing directory) to `/`, like the tool's `find_system`. Test rows: dry and real runs refuse and write nothing, including a root reached through a link into the holder's tree; a sibling passes.
- Box 8 (27ca40ad): an existing directory `a:b` given as `--manifest` got the URL message (confirmed). Anything on disk by that name is now refused as not a regular file before the URL check. A missing `a:b` keeps the URL message.
- Box 7 (1e966cff): `adapter setup --manifest <relative non-file>` reached `init` relative to the root (confirmed with the stub's argument log). A path by the tool's own rule (no `:` before the first `/`) is now made absolute from the calling directory, lexically. A location such as `a:b` is passed as given.
- Box 4 (399e9df1): with `moving.yaml` present, both "set up already" entry points printed that message and a `<distro>` placeholder (confirmed). Each now runs `_rc_tool_usable` first, so the stopped-move refusal names `add-distro fakefox2`. The case with no `moving.yaml` is unchanged.
- Box 9 (84d49d46), direction 1: `user@host:` was told to add `--manifest-path` and then to drop it (confirmed). Both uses now go through `manifest_is_url`. There is no bash mirror of the tool's other URL rules. design.md and the register header say the dry run checks the location's form only and leaves the rest of the URL to `init`, whose refusal rolls the registration back. The box's second half is to be ticked with that reason.
- Box 5 (0c9879b8), direction 4: when the user names several distros, the onboard-project skill sets up the first with `--distro-dirs`. After `STATUS=registered` it adds each other distro with the adapter's `setup --distro <next>`. Each of those fetches repos and has its own yes, which the first yes does not cover. A single distro stays flat. Tests: a real-tool adapter test (`test_tool_real_distro_dirs_then_setup_distro`) and a text check in test_skill_paths.sh.
- Issue 656, hyphenated distro name (direction 2): no code change. The adapter accepts only `^[a-z0-9_]+$` as a distro name everywhere else, and `_rc_tool_flat_select` refuses a `# distro:` line with a hyphen. Naming such a distro in the flat refusal would point at a root that the next call refuses. For the host to carry to issue 656; neither issue was edited or commented on.
- Issue 656, change log (656bf568): added the missing row "Main merged into issue 652's branch" (aca0bb16 of main ccd6c96a, count 1466, the merged file's at the time) and this part's row (count 1468 = `wc -l docs/design.md` at that commit).

Suites, each run in full with bash at 656bf568:
- test_ros2_colcon 1810 passed, 0 failed, 0 skipped
- test_register_project 447/0
- test_register_session_root 100/0
- test_skill_paths 293/0
- test_adapter 267/0
- test_project_file 815/0
- test_project_registry 423/0
- test_ros2_colcon_test_limits 268/0, 1 skipped
- test_background_checks 221/0
- test_worktree_create 113/0
- test_project_integration_audit 286/0
- test_merge_pr_skill 138/0
- test_merge_pr 187/0
- test_fresh_clone_no_project 26/0
- test_validate_workspace_stale 126/0
- test_script_tests_hook_scope 419/0
- test_session_root 105/0
- test_design_anchors 82/0
- test_sitrep_checks 305/0
- test_sitrep_root 93/0
- test_discover_governance 32/0
- test_project_documents 204/0
- test_update_roadmap 26/0
- test_real_case_path 10/0

The full pre-commit pass is left to the host.

Differs from the plan's order: box 6 (the plan's commit 8) was committed before boxes 8, 7 and 4 (commits 5 to 7). Each commit stands alone.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 15:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-652 at `c8104588`
**Base**: origin/main
**Depth**: Standard (reason: 547 lines over 11 files, registration and adapter refusals; the only code review round under the lighter level)
**Must-fix**: 2 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes (both are one-sentence text fixes; under the lighter level no second round reads the fix)

Part 2 only (boxes 4 to 12 and issue 656's change-log row). The six points (a) to (f): no new refusal blocks anything that worked. (a) The parent walk runs only with --manifest, where init's find_system (physical getcwd, every parent, lexists) refuses the same roots; it now refuses before anything is written and in the dry run. (b) Nothing in the workspace writes .worktree-repos other than by redirection (_worktree_helpers.sh:481), and a link to a regular file is still read. (c) _rc_tool_usable runs no tool; exit 1 either way, and only a stopped move or an unusable .repos-manifest gets a different (truer) message. (d) Only a value with no ':' before its first '/' is made absolute, the tool's own is_path rule; URL and host:path forms pass as given. (e) With --manifest-path the location branch runs first, so a name on disk never shadows a location; without it every location was refused anyway, only the message differs. (f) The skill matches the adapter (one --distro per setup; add-distro --yes behind the skill's own yes per distro), but one sentence about init is false (finding 1).

Outside reviewers: Gemini ran (one must-fix claim taken as a suggestion: a cd into an unsearchable directory skips the walk, but mkdir and init fail there anyway). Codex failed: usage limit until 19:26 local, so no retry within this phase. Copilot not requested. Claude adversarial subagent ran.

### Findings
- [x] (must-fix) "registration and `init` take one `--distro`" is false: the tool's init takes several with --distro-dirs (cli.py:286, init.py _init); say registration and the adapter's setup take one — `.claude/skills/onboard-project/SKILL.md:304`
- [x] (must-fix) "an existing file by its own physical path" is not what the adapter does: an absolute name is passed as given and a relative one gets its directory resolved physically, its basename kept (a link file stays a link) — `docs/manifest/design.md:157`
- [ ] (suggestion) The several-distros block runs `cd '<root>' && "$WS_ROOT/..."`, so the `|| echo .` fallback resolves inside the root; drop the cd (--project suffices) or make WS_ROOT absolute first — `.claude/skills/onboard-project/SKILL.md:373`
- [ ] (suggestion) `[ ! -r "$file" ]` also fires for a layers.txt removed by a concurrent sync and then says "(permissions)"; test -e first — `.agent/project_types/ros2_colcon/adapter.sh:1179`
- [ ] (suggestion) The parent walk is skipped when cd into the nearest existing directory fails (no search permission); refuse or keep walking up — `.agent/scripts/register_project.sh:947`
- [ ] (suggestion) An existing non-file a:b given straight to the adapter's setup is passed relative and read as a URL by init, while registration now refuses it as not a regular file; check -e/-L before the colon rule — `.agent/project_types/ros2_colcon/adapter.sh:2118`
- [ ] (suggestion) The "example.invalid:" and "a:b|a:b" rows pass on the old code too (guards, not proof); the user@ row and the others do fail on it — `.agent/scripts/tests/test_register_project.sh:1003`
- [ ] (suggestion) $margs holds $sb unquoted, so a sandbox path with a space splits — `.agent/scripts/tests/test_ros2_colcon.sh:5313`
- [ ] (suggestion) docs/design.md's "asks one yes before anything is fetched" stays true of the first fetch; a half-sentence on the per-distro yes would keep it in step with the skill — `docs/design.md:571`

## Implementation
**Status**: complete
**When**: 2026-12-02 15:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-652 at `0b71a092`
**Addressed**: Local Review (Pre-Push) at `c8104588` (2026-12-02 15:38 -05:00)
**Commits**: 16caf2f5, 0b71a092

### Actions
- [x] "registration and `init` take one `--distro`" now reads "registration and the adapter's `setup` take one `--distro`"; the text check in test_skill_paths.sh did not pin the old words — `.claude/skills/onboard-project/SKILL.md:304`
- [x] "an existing file by its own physical path" now says an absolute name is passed as given, and a relative existing file has its directory resolved physically from the calling directory and its basename kept (a link stays a link); no comment in the adapter or register_project.sh repeated the wrong wording — `docs/manifest/design.md:157`
- [ ] The seven suggestions (indexes 2 to 8) are left open, unticked and unfixed: the host defers them.

Checks: test_skill_paths 293 passed, 0 failed; pre-commit on the two files with SKIP=validate-script-tests, every hook run passed (design-anchor hook included). docs/design.md is unchanged, so its change log needs no row. The full pre-commit pass is left to the host.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 15:44 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass, no second round)
**After**: publish
**Decision**: publish

Full pass: passed on da43408ed0197b37d7465d6154df647b30b30c64, contains main fd83ef95d787e787fb0591f8ce07d2a204270ec1

Run in the issue's worktree with `pre-commit run --files` over the branch's changed files: exit 0, every hook passed or had no files, the script-tests suite hook included.

Part 2's one code review round (37f02c53) had two must-fix items, both sentences, fixed by the one fix pass (16caf2f5, 0b71a092). No second review round reads the fix pass: the cold read and this pass do.

### Suggestions left open, deferred to one follow-up issue at the merge
- `.claude/skills/onboard-project/SKILL.md:373`: `cd '<root>' && "$WS_ROOT/..."` turns the `|| echo .` fallback into a path inside the root; drop the cd (`--project` is enough) or make WS_ROOT absolute first.
- `.agent/project_types/ros2_colcon/adapter.sh:1179`: `[ ! -r ]` is also true when a concurrent sync has removed `layers.txt`, and the message then says "(permissions)"; test `-e` first.
- `.agent/scripts/register_project.sh:947`: the parent walk is skipped silently when `cd` into the nearest existing directory fails (no search permission); `mkdir` and `init` fail there anyway, so nothing is registered.
- `.agent/project_types/ros2_colcon/adapter.sh:2118`: given straight to the adapter's `setup`, an existing directory or link named `a:b` is passed relative and `init` reads it as a URL, where registration now refuses it as not a regular file.
- `.agent/scripts/tests/test_register_project.sh:1003`: the `example.invalid:` row, and the `a:b|a:b` row in `test_ros2_colcon.sh`, also pass on the old code; they are guards, not proof.
- `.agent/scripts/tests/test_ros2_colcon.sh:5313`: `$margs` carries `$sb` unquoted, so a sandbox path with a space would split.
- `docs/design.md:571`: "asks one yes before anything is fetched" could add the yes per extra distro, to keep in step with the skill.

Outside reviewers: Gemini ran in the review round and found one of the two must-fix items; Codex failed on a usage limit ("try again at 7:26 PM") and is skipped for the rest of 2026-12-02, so the cold read's agent is Gemini. Copilot was not requested.

## Local Review
**Status**: complete
**When**: 2026-12-02 15:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #658 at `8d7abd21`
**Depth**: Deep (reason: cold read, cross-model only: gemini, per handoff)
**Must-fix**: 1 | **Suggestions**: 2

Gemini ran (EXIT=0) on the title, URL and final diff only. Its four findings were checked against the head by the lead: one confirmed must-fix, two confirmed suggestions, one rejected.

### Findings
- [x] (must-fix) The ancestor walk for a root inside a system the tool set up is skipped silently when the nearest existing directory of the root cannot be entered (no search permission): `cd` fails, `|| _m_up=""` empties the start, and the loop never runs, so a dry run passes for a root under `<holder>/.repos-manifest`, against the "refused ... a dry run too" sentence in docs/manifest/design.md and the script's header. Refuse (or walk the lexical path) when `cd` fails, with a test — `.agent/scripts/register_project.sh:947`
- [ ] (suggestion) The adapter's `setup --manifest a:b` with an existing directory or dangling link named `a:b` in the calling directory passes `a:b` to init as a location (only `[ -f ]` is taken as the file), where registration refuses the same value as "not a regular file"; init still refuses, but with a location message — `.agent/project_types/ros2_colcon/adapter.sh:2118`
- [ ] (suggestion) "With one distro the root stays flat, as below" reads as overriding the earlier "`--distro-dirs` when the user asks for a directory per distro"; add "unless the user asks for `--distro-dirs`" — `.claude/skills/onboard-project/SKILL.md:309`
- [x] (rejected) Gemini: the new `cd '<root>' && "$WS_ROOT/.agent/scripts/adapter"` breaks when `~/.claude/agent-workspace-root` is absent. The `|| echo .` fallback is the pattern of every snippet in this skill (20 of them), all equally unusable without the user tier in a project session, and onboarding runs in the session folder that is the root, so the `cd` changes no directory; no new failure — `.claude/skills/onboard-project/SKILL.md:373`

## Implementation
**Status**: complete
**When**: 2026-12-02 15:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #658 at `ab2bafb4`
**Addressed**: Local Review at `8d7abd21` (2026-12-02 15:51 -05:00)
**Commits**: ab2bafb4

### Actions
- [x] (must-fix) A root whose nearest existing directory cannot be entered is now refused, naming that directory, a dry run and a real run alike, nothing written; no lexical fallback. Header and docs/manifest/design.md say so. Test: a `chmod 000` directory under a `.repos-manifest` holder, skipped as root; on the old code both rows fail (the dry run exited 0 with STATUS=dry-run) — `.agent/scripts/register_project.sh:947`
- [ ] (suggestion) adapter `setup --manifest a:b` with a directory named `a:b` — left open by the host's scope — `.agent/scripts/register_project.sh` / `.agent/project_types/ros2_colcon/adapter.sh:2118`
- [ ] (suggestion) onboard-project "With one distro the root stays flat" wording — left open by the host's scope — `.claude/skills/onboard-project/SKILL.md:309`

Suites run: `test_register_project.sh` 450 passed, 0 failed; `test_register_session_root.sh` 100 passed, 0 failed. The full pre-commit pass is left to the host; the other suites that name register_project.sh were not run here. The seven suggestions of the earlier pre-push review stay open, as the host scoped.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 16:03 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (manifest-work rule: fix pass for the cold read's must-fix, no second round)
**After**: publish
**Decision**: publish

Full pass: passed on d58ea384127227bb627376cb0abf80ecfe7f09f1, contains main fd83ef95d787e787fb0591f8ce07d2a204270ec1

Run in the issue's worktree with `pre-commit run --files` over the branch's changed files: exit 0, every hook passed or had no files, the script-tests suite hook included. The head was pushed before this entry.

The Gemini cold read of pull request 658 (6e94d9d8) was changes-requested with one must-fix: the parent walk in `register_project.sh` was skipped silently when the nearest existing directory could not be entered. The one fix pass (ab2bafb4) refuses there, with a test that fails on the old code. No PR-mode re-review is dispatched; the must-fix and its fix go to the owner with the merge question.

### Suggestions left open, deferred to one follow-up issue at the merge
From the cold read:
- `.agent/project_types/ros2_colcon/adapter.sh:2118`: `adapter setup --manifest a:b` treats only a regular file as local, so an existing directory or dangling link of that name goes to `init` as a location, where registration refuses it as not a regular file. (Also raised by the pre-push review.)
- `.claude/skills/onboard-project/SKILL.md:309`: "With one distro the root stays flat" can be read as overriding `--distro-dirs` when the user asks for it; add "unless the user asks for `--distro-dirs`".
From the pre-push review (37f02c53), unchanged:
- `.claude/skills/onboard-project/SKILL.md:373`: `cd '<root>' && "$WS_ROOT/..."` with the `|| echo .` fallback.
- `.agent/project_types/ros2_colcon/adapter.sh:1179`: `[ ! -r ]` is also true when a concurrent sync removed `layers.txt`; the message then says "(permissions)".
- `.agent/scripts/tests/test_register_project.sh:1003` and the `a:b|a:b` row in `test_ros2_colcon.sh`: rows that also pass on the old code.
- `.agent/scripts/tests/test_ros2_colcon.sh:5313`: `$margs` carries `$sb` unquoted.
- `docs/design.md:571`: "asks one yes before anything is fetched" could add the yes per extra distro.
(The pre-push review's suggestion on `register_project.sh:947` is the cold read's must-fix, now fixed.)

Outside reviewers: Gemini ran in the review round and as the cold read, and found things of substance in both; Codex failed on a usage limit in the review round and is skipped for 2026-12-02. Copilot was not requested.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 16:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #658 at `d58ea384`
**Sources**: 4 (Local Review (Pre-Push) @ `c8104588`, stale; Local Review @ `8d7abd21` (Gemini cold read), stale; this triage's own reading of the fix `ab2bafb4`; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Pull request 658 has no reviews, no inline comments and no conversation comments; no check ran on `d58ea384` (none expected here). Copilot was not requested. The `sources` helper keeps no local finding at this head: both earlier entries are stale, as `ab2bafb4` touches `register_project.sh`; their open boxes were checked against the head here and are carried below.

Reading of `ab2bafb4` (the cold read's must-fix fix, read by no review before this one): sound, no must-fix.
- The refusal fires only when `cd` into the nearest existing directory of the root fails; `pwd -P` after a successful `cd` is never empty, so the `-z` guard is belt and braces. `cd` fails there only without search permission, and then `mkdir` and `init` fail there too, so no registration that worked before is refused now.
- Nothing is written before it: the only earlier side effect is the registry lock file, taken by every real-run refusal and skipped in a dry run (`register_project.sh:529`). The dry run and the real run take the same branch and print the same refusal.
- The test locks `<holder>/locked` (chmod 000), checks both runs exit 1 with STATUS=refused, the named directory, an empty tool log and no registry line, then restores 755 and checks nothing was made; skipped as root. The rows match the new message, which the old code never printed, so they fail on it. Run here: `test_register_project.sh` 450 passed, 0 failed, the three new rows among them.
- The exit trap (`chmod -R u+rwx "$SANDBOX"; rm -rf "$SANDBOX"`) cannot remove anything outside the sandbox: `rm -rf` does not follow links, and the recursive chmod does not follow them either (checked with this machine's chmod, uutils 0.10.0: a link to a 644 file outside stayed 644, a locked directory inside was opened). With `SANDBOX` empty (mktemp failed) both commands get `""` and do nothing.
- The header (`register_project.sh:66-71`) and `docs/manifest/design.md:149-151` say what the code does.

The three earlier must-fix fixes hold at the head: `.claude/skills/onboard-project/SKILL.md:304` reads "registration and the adapter's `setup` take one `--distro`"; `docs/manifest/design.md:157-161` describes the adapter's absolute name as given, the relative existing file's directory resolved physically with its basename kept, matching `adapter.sh:2115-2117`; and the walk refusal above. The pre-push suggestion on `register_project.sh:947` is that same must-fix and is closed by it.

### Findings
- [x] (suggestion, Local Review @ `8d7abd21` and Local Review (Pre-Push) @ `c8104588`) `adapter setup --manifest a:b` treats only a regular file as local, so an existing directory or dangling link of that name goes to `init` as a location, where registration refuses it as not a regular file; check `-e`/`-L` before the colon rule — `.agent/project_types/ros2_colcon/adapter.sh:2118` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review @ `8d7abd21`) "With one distro the root stays flat" can be read as overriding `--distro-dirs` when the user asks for it; add "unless the user asks for `--distro-dirs`" — `.claude/skills/onboard-project/SKILL.md:309` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review (Pre-Push) @ `c8104588`) `cd '<root>' && "$WS_ROOT/..."` with the `|| echo .` fallback resolves the fallback inside the root; drop the cd (`--project` is enough) or make WS_ROOT absolute first — `.claude/skills/onboard-project/SKILL.md:373` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review (Pre-Push) @ `c8104588`) `[ ! -r ]` is also true when a concurrent sync has removed `layers.txt`, and the message then says "(permissions)"; test `-e` first — `.agent/project_types/ros2_colcon/adapter.sh:1179` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review (Pre-Push) @ `c8104588`) the `example.invalid:` row, and the `a:b|a:b` row in `test_ros2_colcon.sh`, also pass on the old code (guards, not proof) — `.agent/scripts/tests/test_register_project.sh:1003` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review (Pre-Push) @ `c8104588`) `$margs` carries `$sb` unquoted, so a sandbox path with a space would split — `.agent/scripts/tests/test_ros2_colcon.sh:5313` (deferred: deferred to issue 656 by the owner's merge answer)
- [x] (suggestion, Local Review (Pre-Push) @ `c8104588`) "asks one yes before anything is fetched" could add the yes per extra distro, to keep in step with the skill — `docs/design.md:571` (deferred: deferred to issue 656 by the owner's merge answer)

### False positives
- (Gemini, in Local Review @ `8d7abd21`) the new `cd '<root>' && "$WS_ROOT/.agent/scripts/adapter"` breaks without `~/.claude/agent-workspace-root` — ruled there: every snippet in the skill shares the fallback, and onboarding runs in the root, so the `cd` changes no directory; not re-ruled here.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 08:13 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"Merge, defer F3 (Recommended)"

Asked as the findings checkpoint for pull request 658 (part 2 of 2) after the Integrated Review at 8dac3c73: no must-fix open, seven suggestions open. On his answer the seven boxes were ticked as deferred and added to issue 656 (ros2_colcon and registration from a manifest: suggestions deferred from pull requests 655 and 658), as the option he chose said; with no box open `next` names this checkpoint `merge`, and his one answer is recorded here. The cold read had run (6e94d9d8, Gemini). The pass before the question stands:

Full pass: passed on d58ea384127227bb627376cb0abf80ecfe7f09f1, contains main fd83ef95d787e787fb0591f8ce07d2a204270ec1

(main still fd83ef95 when asked; `git diff --name-only d58ea384 HEAD` lists only this timeline.)

The dialog gave: what the change does and that merging closes issue 652; the checks (the full pass, registration's suite at 450 passed and the adapter's at 1810, 0 failed, no CI on pull requests); F1, the cold read's must-fix (the parent walk skipped silently when a directory cannot be entered), its fix, and that no review round read the fix, the triage and the full pass did; F2, that Codex did not review this part (usage limit) and Gemini ran in the review round and as the cold read; F3, the seven suggestions, the two nearest named; F4, that nothing was run on a real project root. The option he chose read: "Merges into main now and closes issue 652. I add the seven suggestions to issue 656 first." The other choices were to wait for Codex and ask again, hold, and stop.

Issue 656 also has its hyphenated-distro-name box ticked with the reason no code changed, and its change-log box ticked as added by this pull request.

Outside reviewers: Gemini ran in the review round and as the cold read, and found things of substance in both; Codex failed on a usage limit in the review round and was skipped for the day. Copilot was not requested.
