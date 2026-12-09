---
issue: 726
---

# Issue #726 — A project's home repository for project-wide records

## Issue Review
**Status**: complete
**When**: 2026-12-08 14:41 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #726

### Scope Assessment

**Well-scoped?** Yes, with one gap. One setting, one rule, one design edit: a single PR. The gap: the setting holds a repository *name*, but the issue does not say which code turns the name into a checkout path, and acceptance needs that ("resolves to the home repository's checkout"). No existing function does it: `worktree_repos` (adapter verb, ADR-0012) answers per issue, and `registry_repo_slugs` returns forge slugs of registered roots, not folder names inside a root. The plan has to say where "name -> checkout" lives (a function in `_project_registry.sh` fed by the root's manifest layout) and what it does when the folder is missing or is not a git repository.
**Right repo?** Yes: `.agent/scripts`, `docs/design.md`, workspace skills.
**Serves**: Flexibility (projects of several repositories, no forge assumed) — `docs/design.md#worktrees` (Target) and `docs/design.md#registry-and-adapters` (settings bullet)
**Design picture?** Changes `docs/design.md#worktrees` (Target: records) and the settings-file bullet of `docs/design.md#registry-and-adapters`. The issue states the owner's decision and names both edits, so no new question. `docs/design.md#research-and-inspiration` (from #723) says "decided in #726"; that sentence must change when this lands.
**Dependencies**: Depends on #393 (same files, see below). #723 and #728 wait on this. #723's research skill falls back to the inbox until `home_repo` is readable.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | OK | A per-project setting in the per-machine settings file, rule stated once in the design |
| Only what's needed | OK | No setting for a single-repository project; no `owner/repo` form; no per-record override beyond "about one repository goes there" |
| Keep one current design | OK | Owner's decision recorded; the Worktrees Target and the Registry bullet are named in the issue |
| Verify before claiming / no silent failure | Action needed | Define the failure cases of the lookup: setting names a folder that does not exist, exists but is not a git repository, or the root has no manifest layout. Each must refuse with the setting named, not fall back to the root or the inbox. Add tests for them, not only the two acceptance lines |
| Don't depend on a forge | OK | Name form chosen for this reason; keep validation free of any forge or `gh` call |
| Keep sequencing safe with parallel work | Action needed | #393 is being built in parallel and edits `_project_registry.sh` (the `_PROJECT_FILE_KEYS` list, the settings header, `project_records_default`), `project_setting.sh` (header, `set`/`check`/`get` paths, records-key grouping) and `_resolve_work_plans_dir.sh`, plus the same two design sections. Sequence this after #393 merges, or rebase on it; add `home_repo` as an independent key (not part of the records group `location location_path tracking` that is set and removed together) |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0011 / ADR-0012 (adapter contract, worktree composition) | Watch | If the name -> checkout step needs layout knowledge, it belongs behind an adapter verb or in the registry, not in a script branching on project type |
| ADR-0016 (session roots) | Watch | A project-wide record written from a session at the root lands in another repository's checkout; that is another bend of "a session works only under its root", like the `worktrees=` and records-location bends in #393. Name it |
| ADR-0017 (design is the current picture) | Yes | Same-change design edits, as in the issue |
| ADR-0022 (a part owns its inside) | No | |
| ADR-0013 | No | |

### Consequences

- `project_setting.sh` header, `_project_registry.sh` header and `_PROJECT_FILE_KEYS`, `docs/design.md` settings bullet and Worktrees Target.
- `.agent/knowledge/script_reference.md` if the lookup is a new function/script.
- `docs/design.md#research-and-inspiration` sentence "decided in #726" and the research skill's inbox fallback (owned by #723, but the sentence names this issue).
- Tests: `test_project_registry.sh` / project_setting tests for accept, validation (empty, `owner/repo`, path separators, control characters), unset, and the refusal cases.

### Recommendations

- Add an acceptance line for the lookup's failure cases (named folder missing, not a git repository) and for validation of the value: a bare folder name only, with `/`, `..`, whitespace and control characters refused.
- Say in the plan where "name -> checkout path" lives and how it finds the project's source tree (manifest layout), since no existing function does; check it against project11's real layout on the Jazzy test before claiming it.
- Sequence after #393: key-list, header and design-section edits collide with it. Keep `home_repo` outside the records group and outside `project_records_default`.
- Decide the single-repository case in code, not prose: with no setting, home = the root's own repository; with the setting present on a single-repository project, refuse or ignore, and test it.
- Leave the per-record "about one repository" choice to the callers (#723, #728); this issue provides only the setting and the default-resolution function.

### Actions
- [ ] Define the failure cases of the lookup: setting names a folder that does not exist, exists but is not a git repository, or the root has no manifest layout. Each must refuse with the setting named, not fall back to the root or the inbox. Add tests for them, not only the two acceptance lines
- [ ] #393 is being built in parallel and edits `_project_registry.sh` (the `_PROJECT_FILE_KEYS` list, the settings header, `project_records_default`), `project_setting.sh` (header, `set`/`check`/`get` paths, records-key grouping) and `_resolve_work_plans_dir.sh`, plus the same two design sections. Sequence this after #393 merges, or rebase on it; add `home_repo` as an independent key (not part of the records group `location location_path tracking` that is set and removed together)
- [ ] Add an acceptance line for the lookup's failure cases (named folder missing, not a git repository) and for validation of the value: a bare folder name only, with `/`, `..`, whitespace and control characters refused.
- [ ] Say in the plan where "name -> checkout path" lives and how it finds the project's source tree (manifest layout), since no existing function does; check it against project11's real layout on the Jazzy test before claiming it.
- [ ] Sequence after #393: key-list, header and design-section edits collide with it. Keep `home_repo` outside the records group and outside `project_records_default`.
- [ ] Decide the single-repository case in code, not prose: with no setting, home = the root's own repository; with the setting present on a single-repository project, refuse or ignore, and test it.
- [ ] Leave the per-record "about one repository" choice to the callers (#723, #728); this issue provides only the setting and the default-resolution function.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the actions keep the issue's scope)
**After**: issue-actions
**Decision**: proceed

The plan takes the Issue Review's rows: home_repo is its own key outside the records group; a name-to-checkout lookup with refusals (folder missing, not a git repository, no manifest layout, value not a bare folder name) and tests; the single-repository case decided and tested; the bend of "a session works only under its root" named in the design. Sequencing: #393 (records lookup) is implementing its first pull request in the same files; the plan builds on that lookup, and the host holds implementation until #393's first pull request merges, then rebases this branch on main.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-726/plan.md` at `7fc3a94d`

New key `home_repo` (bare folder name, outside the records group, refused on single_project) and a lookup `records_home_root [dir]` in `_resolve_work_plans_dir.sh` that resolves the name through the existing `adapter repos` verb and refuses, naming the setting, when unset on a non-git root, not found, ambiguous, or not a git top; plus `list` line, onboarding question and design edits. Implementation waits for #393 PR 1; the plan lists what it expects from it.

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #726 — A project's home repository for project-wide records
**Plan**: `.agent/work-plans/issue-726/plan.md` at `7fc3a94d`
**Branch**: `feature/issue-726`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One key, one lookup, a `list` line, an onboarding question, design edits: one PR. |
| Issue alignment | Needs work | Covers both acceptance lines and every Issue Review action (own key outside the records group, refusals named and tested, single-repository case in code, per-record choice left to callers). Serves: "Flexibility (projects of several repositories, no forge assumed), under `docs/design.md#worktrees` (Target) and `docs/design.md#registry-and-adapters`" (README `### Flexibility` line 62; design `## Registry and adapters` 458, `## Worktrees` 712). But what it expects from #393's first pull request does not match that branch (finding 1). |
| File targeting | Needs work | Onboarding question lettered wrong (finding 3); test paths and fixtures loose (finding 5). |
| Consequences | Needs work | Parent roots: settings belong to instances (finding 6). |
| Principle alignment | Needs work | `project_home_repo_get` duplicates `project_file_get` (finding 2); a machine-specific home path in a committed plan (finding 4). |
| ADR compliance | Good | 0011/0012: name to path through the existing `repos` verb, no type branching. 0016: the home checkout of a distro-dirs root lies under the root (`_rc_layer_dir`, adapter.sh 408-422), so no bend. 0017: design in the same PR. |
| ROS conventions | N/A | Workspace plan. |

Checked and confirmed against the code: `registry_repo_slugs` (`_project_registry.sh` 879), `_PROJECT_FILE_KEYS` (901), `_PROJECT_RECORDS_KEYS` (903), `_project_matches_in_c` (944), `_project_file_value_error` (951), name grammar (header line 19); `adapter_repos` in `ros2_colcon/adapter.sh` 2798-2816 (skips a folder git does not see as a repository, 2807; refuses with no repos found) and `single_project/adapter.sh` 147-157; `background_checks.sh` 338; the dispatcher's parent-root rule (`adapter` 258-272) and `--from` with its root guard (175-180); the several-distros refusal from the root (`_rc_tool_distro_select`, adapter.sh 1131-1146), which matches the Open Question's rule; `unused_settings` refusal and its `validate_adapter.sh` check. On the test machine project11's root is not a git repository, its layout is distro-dirs with one distro, and `unh_marine_autonomy` is at `<root>/rolling/core/src/unh_marine_autonomy`.

### Findings

1. **[Issue alignment]** The plan's expectations from #393 PR 1 do not match `feature/issue-393` (tip `bb2d9ba6`, implementation done, no PR open yet). There, `_resolve_work_plans_dir.sh` does not source `_project_registry.sh`; `records_root <issue> [dir]` (494-512) returns `git rev-parse --show-toplevel` and its comment says reading the registry "comes with honouring them (issue 393, second pull request)"; no ownership step, no `registry_main_checkout` read, and no `project_records_get` exist. #393's plan puts those in step 1 but its Estimated Scope makes PR 1 the pure refactor, and the build followed the latter. So "sequence after PR 1" leaves this plan with nothing to build on, and "PR 2 does not touch what this plan adds" is wrong: PR 2 brings the ownership step. Resolution: decide now and write it into the plan, not "check after the rebase": either sequence after #393 PR 2, or build the ownership step here as a shared helper (workspace by shared git common dir; registry read from `registry_main_checkout`; refuse on `registry_main_checkout_fallback` and on `registry_resolve_session_dir` rc 2; rc 1 the git top) with its own tests, and note on #393 that PR 2 uses it.
2. **[Principle alignment]** `project_home_repo_get <root> <name>` duplicates `project_file_get <root> <name> <key>` (`_project_registry.sh` 1543): same output, 1 when unset, 2 when the file is invalid. Resolution: use `project_file_get ... home_repo`; drop the new function and its `test_project_registry.sh` tests (the `get` test in `test_project_file.sh` covers the read).
3. **[File targeting]** `onboard-project` step 3 already has **b. Records** (489) and **c. Documents** (526). Resolution: the home-repository question is **d.** (or say where it goes and reletter), and name the parent-root case (finding 6).
4. **[Principle alignment]** Plan line 18 cites an absolute path under the owner's home folder on this machine. A committed plan should not carry a machine-specific home path. Resolution: write it generically, for example "project11's root on the test machine is not a git repository; layout distro-dirs, one distro; `unh_marine_autonomy` at `<root>/rolling/core/src/unh_marine_autonomy`".
5. **[File targeting]** Test expectations are loose. On the tool route a distro-dirs root lists `<root>/<distro>/<layer>/src/<repo>` (`test_ros2_colcon.sh` 4388, `make_tool_root`); the bootstrap route lists `layers/main/<layer>_ws/src/<repo>` (1558). Resolution: name the fixture and expected path per case; the "several distros from the root refuses" case needs a two-distro tool root, plus the same call from inside `<root>/<distro>/` resolving.
6. **[Consequences]** A parent root has no settings file; settings belong to its instances (`project_setting.sh` `parent_note` 195-203). Resolution: say `home_repo` is set per instance, that `list` on a parent prints no `home_repo` line, and that onboarding asks per instance.
7. **[Issue alignment]** Open Question decided by the host, open to the owner's veto: a root with several distros uses the calling directory's checkout of the home repository and refuses from the root itself; no guess of a distro. This is the adapter's own rule (`_rc_tool_distro_select` step 3). Resolution: move it from Open Questions into Approach step 3 as a host decision; its test is already listed.
8. **[Consequences]** (non-blocking) The lookup returns the home repository's main checkout. How a caller commits there (branch, pull request, never the default branch directly) is the caller's (#723, #728); say so in the design sentence so callers do not read it as "write on the main checkout".

### Summary

The approach is sound and its adapter and registry citations hold, but the #393 dependency it builds on is not in #393's first pull request as built, so the sequencing must be decided before implementation. The other items are small: reuse `project_file_get`, reletter the onboarding question, remove the machine path, tighten the tests, cover parent roots.

### Recommended Actions

- [ ] Rewrite Sequencing against `feature/issue-393` as built: sequence after #393 PR 2, or build the ownership step here as a shared helper with tests (finding 1).
- [ ] Replace `project_home_repo_get` with `project_file_get <root> <name> home_repo`; drop its tests (finding 2).
- [ ] Make the onboarding question **d.** in step 3 (finding 3).
- [ ] Replace the absolute home path on plan line 18 with a generic description (finding 4).
- [ ] Name fixture and expected path per lookup test, with a two-distro tool root for the from-root refusal and the from-distro success (finding 5).
- [ ] State the parent-root case: `home_repo` per instance, `list` and onboarding behaviour (finding 6).
- [ ] Move the several-distros rule from Open Questions into Approach as a host decision for the owner's veto (finding 7).
- [ ] Optional: the design sentence says the caller chooses how to commit in the home checkout (finding 8).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: must-fixes; revise is a host token at plan)
**After**: plan
**Decision**: revise

Revise per the Plan Review's seven findings, and take finding 8. Host decision for finding 1, for the owner's veto: this issue builds the ownership step itself as a shared helper (workspace by shared git common dir; registry read from registry_main_checkout; refuse on registry_main_checkout_fallback and on registry_resolve_session_dir rc 2; rc 1 the git top), with its own tests, and does not wait for #393's second pull request. The plan says #393's second pull request uses that helper; the host carries that into #393's next handoff (no comment on #393). Findings 2 to 7 as the review resolves them; the several-distros decision moves into Approach step 3 as a host decision.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-726/plan.md` at `96ad807b`

Revision per the Plan Review and the host's checkpoint. The ownership step is built here as `records_owner [dir]` in `_resolve_work_plans_dir.sh` (registered roots first through `registry_resolve_session_dir` on `registry_main_checkout`, then the workspace by shared git common dir; refuses on `registry_main_checkout_fallback`, returns 2 on rc 2, `none` with the git top on rc 1), with its own tests; #393's second pull request is to use it. `records_home_root` reads the key with `project_file_get` (no new reader) and runs the main checkout's `adapter repos`; the several-distros rule moved into Approach as a host decision. Also: onboarding question d, parent roots set `home_repo` per instance, the machine path removed, each lookup test names its fixture and expected path, and the design sentence leaves the commit route to callers.

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #726 — A project's home repository for project-wide records
**Plan**: `.agent/work-plans/issue-726/plan.md` at `96ad807b`
**Branch**: `feature/issue-726`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One key, an ownership helper, one lookup, a `list` line, onboarding question d, design edits: one PR. |
| Issue alignment | Needs work | All eight findings of the first Plan Review are taken, and both host decisions are written in (helper built here; calling directory's distro). Serves: "Flexibility (projects of several repositories, no forge assumed), under `docs/design.md#worktrees` (Target) and `docs/design.md#registry-and-adapters`". But #723's section is now on main and the plan still treats its edit as conditional (finding 2). |
| File targeting | Needs work | `records_owner`'s workspace root does not exist in the `test_ros2_colcon.sh` sandbox the lookup tests use (finding 1); onboarding placement (finding 4). |
| Consequences | Good | Headers, example, `unused_settings`, `script_reference.md`, design bullets, #393 hand-off by the host. Sourcing the registry in a widely sourced helper is a side effect to guard (finding 3). |
| Principle alignment | Good | `project_file_get` reused; no machine path; every unresolved case refuses naming the setting. |
| ADR compliance | Good | 0011/0012 through `repos`; 0016 no bend (home checkout under the root, `_rc_layer_dir`); 0017 same PR. |
| ROS conventions | N/A | Workspace plan. |

Checked against the code on this branch: `registry_resolve_session_dir` (724; rc 0/1/2 as the plan uses them, worktrees= match included), `registry_derive_type_from_dir` (762, registered roots first), `registry_main_checkout` (824) and `registry_main_checkout_fallback` (831; a non-git root prints itself), `registry_default_instance` (572), `project_file_get` (1543), `_PROJECT_FILE_KEYS` (901), `_PROJECT_RECORDS_KEYS` (903), `_project_file_value_error` (951); `_WPD_SCRIPT_DIR` (319) and the common-dir comparison in `_wpd_write_guard` (391-395); the dispatcher's `WORKSPACE_ROOT` from its script dir (81), its guard (`registry_require_root`, 175-180) and parent rule (258-272); `background_checks.sh` 338 runs `$WS_MAIN/.agent/scripts/adapter --project <name> repos`; `adapter_repos` (`ros2_colcon/adapter.sh` 2798-2816) and the several-distros refusal text ("holds several distros", 1141-1143); `make_tool_root` (2595: both distros clone `pkg_u pkg_a pkg_b pkg_c`, root registered as `toolsys` by absolute path); `make_colcon_project` (175), `populate_layer` (205), the `repos` test at 1545-1560; the separate-git-dir fixture in `test_worktree_main_root.sh` 278-300; `parent_note` (`project_setting.sh` 195-204). On `feature/issue-393` (`b1e11969`) `records_root` (494) still returns the git top and defers the registry to the second pull request, as the plan says; #393's first pull request is not open yet.

### Findings

1. **[File targeting]** `records_owner` takes `ws` as "the git top of `_WPD_SCRIPT_DIR`", but the `test_ros2_colcon.sh` sandbox (`make_sandbox`, 96-106) is a plain `mktemp -d` with no `git init`, so `ws` is empty there and `registry_main_checkout` gets nothing; every `records_home_root` case listed for `test_ros2_colcon.sh` would fail before reaching the adapter. The dispatcher itself does not need git: its `WORKSPACE_ROOT` is the script dir's grandparent (`adapter` 81), and `registry_main_checkout` prints a non-git root back. Resolution: take `ws` the way the dispatcher does (`dirname` of `dirname` of `_WPD_SCRIPT_DIR`) and let `registry_main_checkout` decide, keeping the git common-dir test only for the workspace branch; or `git init` the sandbox in these tests. Say which in step 2.
2. **[Issue alignment]** #723's section is on main (PR #725, `7c3dd8b8`; this branch is behind it). `docs/design.md#research-and-inspiration` line 1342 says "Which repository is a project's home repository is decided in #726. Until that lands, a project whose root is not a git repository keeps no public digest." Resolution: make the step 6 edit unconditional, and say what both sentences become: the first states the rule (`home_repo`, `records_home_root`); the second stays true only until the research skill writes there (#723/#728), so reword it to that rather than deleting it. Drop "if on main" from Design Picture and Consequences; the change-log line covers this section too.
3. **[Consequences]** (non-blocking) `_resolve_work_plans_dir.sh` is sourced by `progress_append.sh`, `review_progress.sh`, `dispatch_phase.sh`, `cross_model_review.sh`, `merge_pr.sh`, `issue_repo.sh` and their tests. Sourcing `_project_registry.sh` at load makes every one of them depend on it. Resolution: source it with the guard `_ci_wait_setting.sh` uses (43-46: only when `_project_file_parse` is not defined), or inside `records_owner` on first use; the sandboxes that copy `_resolve_work_plans_dir.sh` (`test_merge_pr.sh` 179/184, `test_dispatch_phase.sh` 41, `make_sandbox` in `test_ros2_colcon.sh`) already copy the registry.
4. **[File targeting]** (non-blocking) In `onboard-project` step 3 the paragraphs after c's question ("Quote `<key>=<value>`…", "After a value is stored, run `doc`…" at 616, "The project's roadmap…", "When a setting changed, run the audit again…" at 633) belong to c and the documents. Inserting d before 616 splits them. Resolution: put d after "When a setting changed…" (before `### 4.` at 638), and let that paragraph's audit re-run cover d too, or say so.
5. **[Consequences]** (non-blocking) `records_owner` matches a `worktrees=` directory outside the hosting dir (through `registry_resolve_session_dir`), but the dispatcher's guard uses `registry_resolve_from_dir` (`registry_require_root`), so `adapter --from <such a dir> repos` refuses "neither inside the workspace nor under a registered project root". No root on this machine sets `worktrees=` today. Resolution: say in step 3 that this case refuses with the adapter's message passed on (or pass `--from` the root for a non-distro-dirs layout); no new test needed beyond naming it.

### Summary

The revision answers every finding of the first review and its code citations hold. One must-fix stops the planned tests from running at all (`ws` from git in a non-git sandbox), and the #723 edit is now due, not conditional. Fix those two and the plan is ready; findings 3-5 are small and can be taken during implementation.

### Recommended Actions

- [ ] Define `ws` in `records_owner` so it works in the non-git `test_ros2_colcon.sh` sandbox (dispatcher's rule), or `git init` that sandbox; say which (finding 1).
- [ ] Make the `docs/design.md#research-and-inspiration` edit unconditional and say what both sentences at line 1342 become; rebase on main before implementing (finding 2).
- [ ] Guard the registry source in `_resolve_work_plans_dir.sh` (finding 3).
- [ ] Place onboarding question d after c's closing paragraphs (finding 4).
- [ ] Name the out-of-root `worktrees=` refusal (finding 5).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

Owner answered "Proceed, F1-F5 as directions". Implementation takes the second Plan Review's findings: F1 find the workspace's folder the way the adapter dispatcher does (the script dir's grandparent) and let registry_main_checkout decide, so the non-git test sandbox works; F2 the design edit at docs/design.md#research-and-inspiration is unconditional: "decided in #726" becomes the rule, and "Until that lands ... keeps no public digest" is reworded to wait on the research skill (#728), not deleted; F3 guard the new source of _project_registry.sh as _ci_wait_setting.sh does; F4 onboarding question d goes before step 4; F5 say that --from a worktrees= folder outside the root is refused by the adapter's guard. Implementation starts after #393's first pull request merges, on a branch rebased onto main.

## Implementation
**Status**: complete
**When**: 2026-12-08 15:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-726 at `70fc8b39`

Built on main with PR #733 (`records_root`, `records_dir`, `records_file` as on main; `records_root` unchanged). The owner's five directions:

- Key `home_repo` (`_project_registry.sh`): in `_PROJECT_FILE_KEYS`, outside the records keys; value checked against the registry name grammar in the C locale (no `/`, `owner/repo`, URL, leading `.`, blank); header paragraph. `single_project/unused_settings` lists it; `projects.local.example` describes it.
- `records_owner [dir]` and `records_home_root [dir]` in `_resolve_work_plans_dir.sh`. F1: the workspace is the scripts folder's grandparent (the dispatcher's rule) and `registry_main_checkout` decides; the git common-dir test is kept for the workspace branch only. F3: `_project_registry.sh` is sourced only when `registry_resolve_session_dir` is not defined (the `_ci_wait_setting.sh` guard), and only if the file is there; both functions return 2 when the helpers are not loaded. F5: the header and the design say a `worktrees=` folder outside the root is refused by the adapter's guard, with its message passed on. Summary line and `script_reference.md` regenerated.
- `project_setting.sh list` prints `# home_repo: <path>` or `# home_repo: not resolved: <reason>`; a parent root still prints only `parent_note`; header paragraph.
- F4: `onboard-project` step 3 question **d. Home repository**, after c's closing paragraphs and before step 4.
- F2: `docs/design.md`. The Worktrees Target gets the home repository rule (and says how a caller commits there is up to the caller). The settings bullet in Registry and adapters adds `home_repo` (also in `single_project`'s unused list) and names `records_owner` as the one ownership step. In Research and inspiration, "decided in #726" now states the rule, and "keeps no public digest" now waits on the research skill (#728). Change-log row added.

Suites (each run alone):
- `test_resolve_work_plans_dir.sh`: `=== Results: 57 passed, 0 failed ===`
- `test_project_file.sh`: `=== Results: 925 passed, 0 failed ===`
- `test_ros2_colcon.sh`: `=== Results: 1898 passed, 0 failed, 0 skipped ===` (the new tool-route tests ran, not skipped)
- every other suite naming a changed file, plus `test_project_registry.sh` and `test_skill_paths.sh` (41 suites, 4 at a time): all exit 0, 0 failed. Among them `test_adapter.sh` 267 passed, `test_project_registry.sh` 423, `test_skill_paths.sh` 298, `test_generate_script_reference.sh` 72, `test_design_anchors.sh` 82, `test_worktree_main_root.sh` 250, `test_ros2_colcon_test_limits.sh` 268 passed with 1 skipped.
- `validate_adapter.sh`: both types report all 14 verbs implemented.

Note: the first commit's `test_project_file.sh` asserts `list`'s `# home_repo:` line, which the second commit adds. The branch tip is green; that one intermediate commit is not.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 15:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-726 at `8eef883c`
**Base**: main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 2 | **Suggestions**: 4
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

Cross-model: codex completed (EXIT=0); 5a-5d skipped per the cold-read handoff. Lead checks: test_resolve_work_plans_dir.sh 57/57 and test_project_file.sh 925/925 pass at the tip; adapter_repos read to judge codex 1-3.

### Findings
- [x] (must-fix) Change-log row for issue 726 is appended after the Glossary, outside the `## Change log` table; move it into the table (codex 5) — `docs/design.md:1726`
- [x] (must-fix) Commit f2d9bce4 alone fails test_project_file.sh: its two `# home_repo:` list assertions need ad0e821a's list line; merge_pr.sh merges with --merge, so the red commit would land in main's history. Move those assertions into ad0e821a before publishing (lead) — `.agent/scripts/tests/test_project_file.sh`
- [x] (suggestion) `list` shows the generic "adapter ... failed (above)" refusal and drops the adapter's actionable line (e.g. run from a distro directory on a multi-distro root); show the adapter's first ERROR line too (codex 4) — `.agent/scripts/project_setting.sh:305`
- [x] (suggestion) A symlinked package dir in a layer's src passes `_wpd_is_git_top` (adapter_repos follows it), so the home can be a checkout outside the root; it is still the named repository, so refuse or document the case (codex 1, demoted) — `.agent/scripts/_resolve_work_plans_dir.sh:728`
- [x] (suggestion) A linked worktree at the home_repo path passes the git-top check, though the plan says the lookup returns the main checkout; check git-dir equals git-common-dir, or reword the promise (codex 2, demoted: branch is not checked for a main checkout either) — `.agent/scripts/_resolve_work_plans_dir.sh:728`
- [x] (suggestion) The lookup runs the main checkout's adapter, so before merge a home_repo setting makes main's adapter refuse the settings file and the lookup refuses (loudly) when tried from this worktree; note it for manual testing (codex 3, demoted: transitional, refuses rather than misanswers, and main-checkout dispatch is the plan's choice) — `.agent/scripts/_resolve_work_plans_dir.sh:704`

## Implementation
**Status**: complete
**When**: 2026-12-08 16:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-726 at `aad0d22b`
**Addressed**: Local Review (Pre-Push) at `8eef883c` (2026-12-08 15:46 -05:00)
**Commits**: f492f397, 1e907a71 (rewritten f2d9bce4, ad0e821a), 6729623e, 503aee76, aad0d22b

### Actions
- [x] Change-log row for issue 726 moved into the Change log table; its count kept equal to `wc -l docs/design.md` (1726, now 1728 after the design note) — `docs/design.md`
- [x] History rewritten (rebase with a scripted sequence editor, nothing pushed): f2d9bce4 -> f492f397 without the `list` assertions, ad0e821a -> 1e907a71 with them; later commits and progress entries replayed unchanged (tip tree identical to dedf1c16). test_project_file.sh at f492f397: 922 passed, 0 failed; at the tip: 925 passed, 0 failed — `.agent/scripts/tests/test_project_file.sh`
- [x] The refusal when `adapter repos` fails repeats the adapter's first ERROR line, so `project_setting.sh list` shows it; test_records_home_root_adapter_failure_named — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] A home path resolving outside the root (symbolic link) is refused; test_records_home_root_symlink_outside_root_refused — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] A linked worktree at the home_repo path is refused (git dir differs from common dir); test_records_home_root_linked_worktree_refused — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] Header and design say the lookup runs the main checkout's adapter, so a branch's adapter change is seen only after the merge — `.agent/scripts/_resolve_work_plans_dir.sh`, `docs/design.md`

### Suites
test_ros2_colcon.sh: 1911 passed, 0 failed, 0 skipped; test_project_file.sh: 925 passed, 0 failed; test_resolve_work_plans_dir.sh: 57 passed, 0 failed; test_merge_pr_gate.sh 259/0; test_dispatch_phase.sh 244/0; test_merge_pr_skill.sh 138/0; test_merge_pr.sh 187/0; test_cross_model_review.sh 891/0; test_issue_review_entry.sh 6/0; test_worktree_create.sh PASS 120, FAIL 0; test_package_issue_loop.sh 238/0; test_records_write_gate.sh 68/0; test_design_anchors.sh 82/0; test_discover_governance.sh 32/0; test_real_case_path.sh 10/0; test_skill_paths.sh 298/0; test_update_roadmap.sh 26/0; test_project_documents.sh 204/0; test_sitrep_root.sh 94/0; test_sitrep_checks.sh 312/0 (passed/failed).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 16:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-726 at `9993cdb0`
**Base**: main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 5
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Lead checks: the round-2 refusals do not refuse a valid home (the outside-root test compares physical paths with "$rootp"/*, and test_ros2_colcon.sh covers a link that stays under the root resolving, and main checkouts resolving on the bootstrap, distro-dirs and two-distro roots); `list` carries the adapter's reason. Tests run: test_project_file.sh at f492f397 (922 passed, 0 failed); at 9993cdb0 test_resolve_work_plans_dir.sh (57 passed, 0 failed) and test_ros2_colcon.sh (1911 passed, 0 failed, 0 skipped). Codex's must-fix items 1-3 were downgraded: no hook caller exists today (1), the unset-home rule is the documented one (2), and the refusal in (3) is fail-safe and the case is rare. Its item 6 was dropped: the grandparent lookup is deliberate and documented.

### Findings
- [ ] (suggestion) Strip GIT_DIR/GIT_WORK_TREE from the lookup's git calls (and the adapter run), as `_project_document_git` does; an inherited one makes `records_owner /` answer "workspace" — `.agent/scripts/_resolve_work_plans_dir.sh:624`
- [ ] (suggestion) Unset home_repo on a root registered at a linked worktree returns that worktree, while a set home_repo refuses a linked worktree; make the two consistent or document it — `.agent/scripts/_resolve_work_plans_dir.sh:710`
- [ ] (suggestion) In a git-backed root, `adapter repos` lists plain folders, so a plain `pkg_a` in one layer and a real `pkg_a` in another is refused as "names 2"; drop non-top paths before counting — `.agent/scripts/_resolve_work_plans_dir.sh:754`
- [ ] (suggestion) `list` runs records_home_root twice on failure; capture stdout, stderr and status from one run — `.agent/scripts/project_setting.sh:304`
- [ ] (suggestion) Onboarding question d's `list` check resolves from the root, which on a root of several distros always shows the adapter's refusal; say so, or verify from the distro folder — `.claude/skills/onboard-project/SKILL.md:665`

## Checkpoint
**Status**: complete
**When**: 2026-12-08 16:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: round 2 pre-push review approved, no must-fix)
**After**: publish
**Decision**: publish

Publish. Round 2's five suggestions (clear inherited GIT_DIR and GIT_WORK_TREE as _project_document_git does; the unset-key linked-worktree inconsistency; plain folders counted as repositories in adapter repos; list running the lookup twice; onboarding question d checking from the root of several distros) are carried into the integrated review and addressed at the findings checkpoint.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 16:16 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #735 at `5af3205`
**Sources**: 1 (Local Review (Pre-Push) @ `9993cdb`, covers head via bookkeeping)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ 9993cdb) Strip GIT_DIR/GIT_WORK_TREE from the lookup's git calls and the adapter run, as `_project_document_git` does — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion, Local Review (Pre-Push) @ 9993cdb) Make unset home_repo on a root registered at a linked worktree consistent with set home_repo (which refuses it), or document the difference — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion, Local Review (Pre-Push) @ 9993cdb) Drop non-top paths from `adapter repos` before counting so a plain folder in one layer and a real repo of the same name in another is not refused as "names 2" — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion, Local Review (Pre-Push) @ 9993cdb) Capture stdout, stderr and status from one records_home_root run in `list` instead of running it twice on failure — `.agent/scripts/project_setting.sh`
- [x] (suggestion, Local Review (Pre-Push) @ 9993cdb) Onboarding question d's `list` check on a multi-distro root always shows the adapter's refusal; say so or verify from the distro folder — `.claude/skills/onboard-project/SKILL.md`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 16:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: open findings; address is a host token at findings)
**After**: findings
**Decision**: address

Fix all five open findings, each with a test where it is code. For finding 2, make the two cases consistent: an unset home_repo on a root registered at a linked worktree refuses the same way a set one does, naming the setting, unless the design's rule says otherwise; say which in the entry.

## Implementation
**Status**: complete
**When**: 2026-12-08 16:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #735 at `0f58ae3f`
**Addressed**: Integrated Review at `5af3205` (2026-12-08 16:16 -05:00)
**Commits**: 672e6616, ae309332, 6f162281, 48560f56, 0f58ae3f

### Actions
- [x] records_owner and records_home_root run in a subshell that unsets GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE and GIT_COMMON_DIR (as `_project_document_git` does), so the registry helpers' git calls and the adapter run see none; tests with GIT_DIR set in test_resolve_work_plans_dir.sh and test_ros2_colcon.sh (both fail without the fix) — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] Unset home_repo on a root registered at a linked worktree now refuses, consistent with a set one. The design's rule says the answer is the home repository's main checkout and refuses a linked worktree, so refusing (not documenting a difference) follows it. A ros2_colcon/other root gets the home_repo refusal with the set command; a single_project root (which never reads home_repo, and set refuses it) is told to register its main checkout instead. Header, design (Worktrees, change-log row) updated; tests in test_resolve_work_plans_dir.sh — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] Lines of `adapter repos` whose path is not the top of its own repository are dropped before counting; when only such a path has the name, the refusal still says it is not the top of its own repository. Test test_records_home_root_plain_folder_not_counted (git-backed root; fails without the fix) — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] `list` captures stdout, stderr and status from one records_home_root run; test counts the runs through a wrapper appended to the sandbox helper (fails on the old code) — `.agent/scripts/project_setting.sh`
- [x] Question d says `list` resolves from the root, so on a root of several distros its line always shows the adapter's refusal, and checks the name with `adapter --project <settings-name> --from <distro-folder> repos`; also asks the question on a root at a linked worktree — `.claude/skills/onboard-project/SKILL.md`

Suites (each on its own, 4 jobs): test_resolve_work_plans_dir.sh 68 passed, 0 failed; test_ros2_colcon.sh 1917 passed, 0 failed, 0 skipped; test_project_file.sh 929 passed, 0 failed; test_skill_paths.sh 298 passed, 0 failed; test_adapter.sh 267/0; test_cross_model_review.sh 891/0; test_design_anchors.sh 82/0; test_discover_governance.sh 32/0; test_dispatch_phase.sh 244/0; test_issue_review_entry.sh 6/0; test_merge_pr_gate.sh 259/0; test_merge_pr.sh 187/0; test_merge_pr_skill.sh 138/0; test_package_issue_loop.sh 238/0; test_project_documents.sh 204/0; test_project_integration_audit.sh 286/0; test_real_case_path.sh 10/0; test_records_write_gate.sh 68/0; test_register_project.sh 456/0; test_sitrep_checks.sh 312/0; test_sitrep_root.sh 94/0; test_update_roadmap.sh 26/0; test_user_tier_guard.sh 69/0; test_validate_workspace_stale.sh 126/0; test_worktree_create.sh PASS 120, FAIL 0 (passed/failed).

## Local Review
**Status**: complete
**When**: 2026-12-08 16:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #735 at `f00db9c`
**Depth**: Deep (reason: 1355 changed lines across a shared lookup library, registry and design; fix-round re-review of 672e6616..0f58ae3f, cross-model dispatched; no cold read needed: the subshell leaks nothing and needs nothing outside it, and the counting filter compares physical tops of the adapter's absolute paths, so no real repository is dropped)
**Must-fix**: 1 | **Suggestions**: 5

### Findings
- [x] (must-fix) The unset rule still reads "the root's own checkout when the root is a git repository" in three places, without round 2's linked-worktree exception: `.agent/projects.local.example:161`, `.agent/scripts/_project_registry.sh:217`, `docs/design.md:1378` — say "and not a linked worktree" as design.md:900 and the lookup header do
- [x] (suggestion) A single_project root that is not a repository's top (plain folder or subfolder) gets "is not a git repository" and the `set home_repo` hint, which `set` refuses; give it the single_project message as the linked-worktree case does — `.agent/scripts/_resolve_work_plans_dir.sh:750`
- [x] (suggestion) Unset CDPATH in the two lookup subshells (codex reproduced an exported CDPATH plus a relative dir corrupting `abs`) — `.agent/scripts/_resolve_work_plans_dir.sh:614`
- [x] (suggestion) With only plain folders of the name, the refusal names just the last one seen — `.agent/scripts/_resolve_work_plans_dir.sh:786`
- [x] (suggestion) Guard an empty `rootp` before `"$rootp"/*`, which would match any absolute path — `.agent/scripts/_resolve_work_plans_dir.sh:810`
- [x] (suggestion) Question d sits after "When a setting changed, run the audit again" (the plan put it before), and its multi-distro check reads raw `repos`, which can list a linked worktree or outside link the lookup refuses — `.claude/skills/onboard-project/SKILL.md:638`

## Implementation
**Status**: complete
**When**: 2026-12-08 16:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #735 at `6af3963b`
**Addressed**: Local Review at `f00db9c` (2026-12-08 16:40 -05:00)
**Commits**: c53a1e60, 8be0b8d5, 0b2494c8, 11f6b605, 0eb40b99, 6af3963b

### Actions
- [x] The unset rule says "and not a linked worktree" in `.agent/projects.local.example`, the `_project_registry.sh` header and design.md's Research and inspiration (design.md stays 1730 lines); a grep found no other copy — `.agent/projects.local.example:161`, `.agent/scripts/_project_registry.sh:217`, `docs/design.md:1378`
- [x] A single_project root that is not a repository's top (plain folder or subfolder) is told to register the project at the top of its repository, with no `set home_repo` hint; a ros2_colcon root at a subfolder now reads "not the top of a git repository". Design (Worktrees, round-2 change-log row) and header updated, line count kept. Tests in test_resolve_work_plans_dir.sh (6 fail on the old code) — `.agent/scripts/_resolve_work_plans_dir.sh:735`
- [x] CDPATH unset in both lookup subshells; test with an exported CDPATH and a relative dir for records_owner and records_home_root (both fail on the old code) — `.agent/scripts/_resolve_work_plans_dir.sh:614`
- [x] With only plain folders of the name, one is named as before and several are counted and each named; test in test_ros2_colcon.sh (pkg_q plain in two layers) — `.agent/scripts/_resolve_work_plans_dir.sh:800`
- [x] An empty `rootp` is refused before the containment `case`; test with a stub adapter that removes the root and lists a checkout outside it (3 fail on the old code) — `.agent/scripts/_resolve_work_plans_dir.sh:825`
- [x] Question d now sits before "When a setting changed, run the audit again", and on a root of several distros runs `records_home_root` itself from the distro folder (sourcing the helper), so it refuses what the lookup refuses — `.claude/skills/onboard-project/SKILL.md:634`

Suites (each on its own, 4 jobs): test_resolve_work_plans_dir.sh 83 passed, 0 failed; test_ros2_colcon.sh 1921 passed, 0 failed, 0 skipped; test_project_file.sh 929/0; test_skill_paths.sh 298/0; test_adapter.sh 267/0; test_capture.sh 41/0; test_ci_wait_setting.sh 50/0; test_cross_model_review.sh 891/0; test_design_anchors.sh 82/0; test_discover_governance.sh 32/0; test_dispatch_phase.sh 244/0; test_fresh_clone_no_project.sh 26/0; test_gh_create_issue.sh PASS 88, FAIL 0; test_gh_create_pr.sh PASS 113, FAIL 0; test_issue_review_entry.sh 6/0; test_merge_pr.sh 187/0; test_merge_pr_gate.sh 259/0; test_merge_pr_skill.sh 138/0; test_package_issue_loop.sh 238/0; test_pr_status.sh 3/0; test_precommit_hook_path.sh 19/0; test_project_documents.sh 204/0; test_project_integration_audit.sh 286/0; test_project_registry.sh 423/0; test_real_case_path.sh 10/0; test_records_write_gate.sh 68/0; test_register_project.sh 456/0; test_ros2_colcon_test_limits.sh 268/0, 1 skipped; test_session_start_layer.sh 74/0; test_sitrep_checks.sh 312/0; test_sitrep_root.sh 94/0; test_status_line.sh 78/0; test_update_roadmap.sh 26/0; test_user_tier_guard.sh 69/0; test_validate_workspace_stale.sh 126/0; test_worktree_create.sh PASS 120, FAIL 0; test_worktree_enter_stderr.sh 35/0; test_worktree_main_root.sh 250/0; test_worktree_remove.sh 151/0.

## Local Review
**Status**: complete
**When**: 2026-12-08 17:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #735 at `da2bd2d`
**Depth**: Deep (reason: 1477 changed lines across a shared lookup library, registry and design; fix-round re-review of c53a1e60..6af3963b, cross-model dispatched (gemini, codex: both complete); no cold read needed: every unset-home case reaches its own refusal, a main-checkout root is still accepted, and the cross-model must-fix claims are pre-existing code or match the adapter's own behaviour)
**Must-fix**: 0 | **Suggestions**: 6

Checked: the four unset-home refusals (linked worktree / not a repository's top, single_project or not) each fit their case and none refuses a main-checkout root; plain-folder counting and the empty-root guard; the onboarding command sources a function-only helper in a subshell from the distro folder, where the instance resolves by longest prefix; `wc -l docs/design.md` = 1730, matching the change-log row. Suites, each on its own: test_resolve_work_plans_dir.sh 83 passed, 0 failed; test_ros2_colcon.sh 1921 passed, 0 failed, 0 skipped; test_skill_paths.sh 298/0; test_design_anchors.sh 82/0. shellcheck clean.

### Findings
- [ ] (suggestion) With WS_ROOT's `.` fallback, `(cd <distro-folder> && source "$WS_ROOT/...")` looks inside the distro folder; source before the cd, or make WS_ROOT absolute first — `.claude/skills/onboard-project/SKILL.md:671`
- [ ] (suggestion) `_wpd_is_linked_worktree` reads a git failure (git older than 2.31, no `--path-format`) as "not linked", so a linked worktree would pass as the home; the same pattern is used elsewhere in the workspace — `.agent/scripts/_resolve_work_plans_dir.sh:697`
- [ ] (suggestion) `_WPD_SCRIPT_DIR` is computed at source time with CDPATH still set (pre-existing line); with CDPATH exported and a relative source path the registry helper is not found and both lookups refuse — `.agent/scripts/_resolve_work_plans_dir.sh:388`
- [ ] (suggestion) From a parent root's own folder, home_repo set, the instance's adapter runs with `--from` the parent folder (as adapter discovery does there); untested, consider `--from` the instance's root in that case and a test — `.agent/scripts/_resolve_work_plans_dir.sh:779`
- [ ] (suggestion) The home_repo validator's comment says "no '..'" but the pattern accepts `pkg..core` (harmless as a folder name); fix the comment or the pattern — `.agent/scripts/_project_registry.sh:1191`
- [ ] (suggestion) An unreadable registry file reads as empty (rc 0), so records_owner can call a registered root unregistered; pre-existing reader, a follow-up issue — `.agent/scripts/_project_registry.sh:397`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 16:58 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #735 at `979abcf`
**Sources**: 1 (Local Review @ `979abcf`; no GitHub reviews, comments or check-runs on the head)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review) onboard-project: `(cd <distro-folder> && source "$WS_ROOT/...")` breaks when WS_ROOT falls back to `.`; resolve the helper path before the cd (source first in the subshell, or make WS_ROOT absolute) — `.claude/skills/onboard-project/SKILL.md`
- [x] (suggestion, Local Review) `_wpd_is_linked_worktree` returns "not linked" when git fails (no `--path-format`, git older than 2.31), so a linked worktree would pass as the home; make a git failure refuse or fall back to comparing `--git-dir` with `--git-common-dir` without that flag, and add a test — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion, Local Review) `_WPD_SCRIPT_DIR` is computed with CDPATH set (line 388, added to this file's source-time code); unset CDPATH for that `cd` (`CDPATH= cd ...`) and test a relative source path with CDPATH exported — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion, Local Review) with home_repo set on a parent root, the adapter runs with `--from` the calling folder; pass the instance's own root and add a test for that case — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion, Local Review) home_repo validator accepts `pkg..core` while its comment says no '..'; add the `..` rejection to the pattern check (matching parent/default_instance) or fix the comment, with a test — `.agent/scripts/_project_registry.sh`

### Out of scope (follow-up proposed, not opened)
- (suggestion, Local Review) An unreadable registry file reads as empty (rc 0), so records_owner can call a registered root unregistered. Pre-existing reader code, not added by this PR; propose a follow-up issue for the owner to open — `.agent/scripts/_project_registry.sh`

### False positives
- none

## Checkpoint
**Status**: complete
**When**: 2026-12-08 16:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: five open findings in this PR's own code; address is a host token at findings)
**After**: findings
**Decision**: address

Fix the five open findings, each code fix with a test. The out-of-scope item (an unreadable registry file reads as empty, older code) goes to the owner as a proposed follow-up issue.

## Implementation
**Status**: complete
**When**: 2026-12-08 17:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #735 at `6b26306`
**Addressed**: Integrated Review at `979abcf` (2026-12-08 16:58 -05:00)
**Commits**: 48f26bc, 8a45f90, 08a486f, 0845198, 6b26306

### Actions
- [x] onboard-project question d sources the helper before the `cd` (`(source "$WS_ROOT/..." && cd <distro-folder> && records_home_root)`), so a `WS_ROOT` of `.` still finds it; test runs that form from the workspace with `WS_ROOT=.` and checks the skill text — `.claude/skills/onboard-project/SKILL.md`
- [x] `_wpd_is_linked_worktree` resolves `--git-dir` and `--git-common-dir` from inside the path without `--path-format` and returns 2 when git cannot answer; both callers refuse on 2 ("git could not tell"); tests with a git wrapper lacking `--path-format` (linked worktrees still refused, a main checkout still taken) and one failing on `--git-common-dir` (unset and home_repo-set cases refused) — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] `_WPD_SCRIPT_DIR` is computed with `CDPATH=''`; test sources the helper by a relative path with CDPATH naming a decoy `.agent/scripts` — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] From a parent root's own folder, the default instance's adapter runs with `--from` the instance's root; test records the stub adapter's arguments from the parent root and from inside the instance; design Worktrees text and a change-log row updated (`wc -l docs/design.md` = 1732, the row's count) — `.agent/scripts/_resolve_work_plans_dir.sh`, `docs/design.md`
- [x] The `home_repo` validator refuses `..` anywhere, as parent= and default_instance= do, and its message says so; test adds `pkg..core` and `a..` to the refused forms — `.agent/scripts/_project_registry.sh`

Out-of-scope item (unreadable registry reads as empty) left alone, as the Checkpoint directs.

Each new test failed on the old code (checked by running the suite against the HEAD copy before each fix). Suites, each on its own at 4 jobs: test_resolve_work_plans_dir.sh 100 passed, 0 failed; test_project_file.sh 933/0; test_project_registry.sh 423/0; test_ros2_colcon.sh 1921 passed, 0 failed, 0 skipped; test_ros2_colcon_test_limits.sh 268 passed, 0 failed, 1 skipped (pytest-timeout not importable); test_skill_paths.sh 298/0; test_design_anchors.sh 82/0; test_adapter.sh 267/0; test_capture.sh 41/0; test_ci_wait_setting.sh 50/0; test_cross_model_review.sh 891/0; test_discover_governance.sh 32/0; test_dispatch_phase.sh 244/0; test_fresh_clone_no_project.sh 26/0; test_gh_create_issue.sh PASS 88 FAIL 0; test_gh_create_pr.sh PASS 113 FAIL 0; test_issue_review_entry.sh 6/0; test_merge_pr_gate.sh 259/0; test_merge_pr.sh 187/0; test_merge_pr_skill.sh 138/0; test_package_issue_loop.sh 238/0; test_precommit_hook_path.sh 19/0; test_project_documents.sh 204/0; test_pr_status.sh 3/0; test_records_write_gate.sh 68/0; test_session_start_layer.sh 74/0; test_sitrep_checks.sh 312/0; test_sitrep_root.sh 94/0; test_status_line.sh 78/0; test_user_tier_guard.sh 69/0; test_validate_workspace_stale.sh 126/0; test_worktree_create.sh PASS 120 FAIL 0; test_worktree_enter_stderr.sh 35/0; test_worktree_main_root.sh 250/0; test_worktree_remove.sh 151/0.

## Local Review
**Status**: complete
**When**: 2026-12-08 17:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #735 at `d8792d1`
**Depth**: Deep (reason: whole diff 1662 lines over 13 files, governance and design files; fix-round re-review scoped by the handoff to the five fixes 48f26bc, 8a45f90, 08a486f, 0845198, 6b26306 plus a regression pass; no cold read and no cross-model or adversarial subagent dispatched, nothing in the fixes warranted one)
**Must-fix**: 0 | **Suggestions**: 1

Checked: `_wpd_is_linked_worktree` on real repos (git 2.53): main checkout (`.git` relative) 1, linked worktree 0, submodule 1, submodule's linked worktree 0, `--separate-git-dir` clone 1, a symlink to a main checkout 1, a plain folder 2; it is only called inside `records_home_root`'s subshell, which unsets CDPATH and GIT_*. `--from`: a parent with no default and several (or zero) instances refuses through `registry_default_instance`; from inside a non-default instance `records_owner` returns that instance, so `inst = name` and `--from` stays the calling folder. Validator message names "no '..'" and matches the check. Change-log row's 1732 equals `wc -l docs/design.md`. test_resolve_work_plans_dir.sh 100 passed, test_project_file.sh 933 passed; shellcheck --severity=warning clean on the changed scripts.

### Findings
- [ ] (suggestion) The `--from` switch keys on `inst != name`, not on "called from the parent's own folder": from a parent root's `worktrees=` folder (outside the instance) the adapter now gets the instance's root and answers, where the design's "a `worktrees=` folder outside the root is refused by the adapter's own guard" implies a refusal; either compare `abs` against the parent's path or say so in the design sentence — `.agent/scripts/_resolve_work_plans_dir.sh:795`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 17:13 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #735 at `1282c50`
**Sources**: 2 (Local Review @ `d8792d1` (covers 1282c50 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review @ `d8792d1` via bookkeeping) The `--from` switch (`[ "$inst" = "$name" ] || from=$path`) keys on whether the lookup went to a different instance, not on being called from the parent's own folder. From a parent root's `worktrees=` folder the adapter now gets the instance's root and answers, while the comment above it says such a folder "is refused by the adapter's own guard". Read at 779-795: the code does what the first half of the comment says only for the instance's own folder; confirmed valid. Fix: make the comment match the behaviour (or compare `$abs` against the parent's path) and add a test for the parent-worktrees= case — `.agent/scripts/_resolve_work_plans_dir.sh:795`

### Out of scope (follow-up proposed, not opened)
- (suggestion, Local Review) An unreadable registry file reads as empty (rc 0), so records_owner can call a registered root unregistered. Pre-existing reader code, not added by this PR; propose a follow-up issue for the owner to open — `.agent/scripts/_project_registry.sh`

### False positives
- none

No PR reviews, inline comments or conversation comments exist; `gh pr checks` and the check-run fetch show no check has run on the head (ci_wait=never, nothing waited for).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 17:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: one open finding in this PR's own code; address is a host token at findings)
**After**: findings
**Decision**: address

Fix it by comparing the calling folder against the parent root's own path, so only a call from the parent's own folder switches --from to the instance's root; a call from the parent's worktrees= folder keeps --from and is refused by the adapter's guard, as the comment says. Add a test for that case.

## Implementation
**Status**: complete
**When**: 2026-12-08 17:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #735 at `c3d83a8`
**Addressed**: Integrated Review at `1282c50` (2026-12-08 17:13 -05:00)
**Commits**: c3d83a8

### Actions
- [x] The --from switch now compares the calling folder against the parent root's own path (physical): only a call from the parent's path or a folder under it switches --from to the default instance's root; a call from the parent's worktrees= folder outside its path keeps --from, which the adapter's guard refuses, as the comment now says. New test (parent worktrees= at $ws/famwt) fails on the old code and passes now; the parent-folder test still passes — `.agent/scripts/_resolve_work_plans_dir.sh:795`, `.agent/scripts/tests/test_resolve_work_plans_dir.sh`

Out of scope (unreadable registry file reads as empty) left alone.

Suites run, each on its own: test_resolve_work_plans_dir.sh 102 passed 0 failed; test_ros2_colcon.sh 1921 passed 0 failed; test_project_file.sh 933 passed 0 failed; test_merge_pr_skill.sh 138/0; test_dispatch_phase.sh 244/0; test_merge_pr.sh 187/0; test_package_issue_loop.sh 238/0; test_merge_pr_gate.sh 259/0; test_cross_model_review.sh 891/0; test_issue_review_entry.sh 6/0; test_worktree_create.sh rc 0; test_records_write_gate.sh 68/0.

## Local Review
**Status**: complete
**When**: 2026-12-08 22:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #735 at `c725c33`
**Depth**: Deep (reason: whole diff 1747 lines over 13 files, governance and design files; fix-round re-review scoped by the handoff to c3d83a8 and merge c725c33; Claude adversarial and cross-model (gemini, codex) dispatched, both completed; no cold read, nothing warranted one)
**Must-fix**: 1 | **Suggestions**: 4

Checked: c3d83a8 compares physical paths (`ppath` from `pwd -P`, taken before `path` becomes the instance's), with a `/` separator so a sibling prefix does not match. A probe in a copy of the test showed a parent registered at a symbolic link resolves the same as its target (from the link and from a folder under it: `--from` the instance's root), and a `worktrees=` folder inside the parent's path is the parent's and switches to the instance's root, as "its path or a folder under it" says. Merge c725c33: `git diff --numstat` base..^1 equals ^2..merge (this branch lost nothing); base..^2 equals ^1..merge except docs/design.md, whose one extra changed line is this branch's last change-log row; `--remerge-diff` shows both keys (`private_folder`, `home_repo`) in `_PROJECT_FILE_KEYS` and its test, both key tests kept, and main's #729 row before this branch's rows; the last row's 1736 equals `wc -l docs/design.md`. test_resolve_work_plans_dir.sh 102 passed, test_project_file.sh 954 passed; shellcheck --severity=warning clean on the changed scripts.

### Findings
- [x] (must-fix) The claim c3d83a8 relies on is false: a `worktrees=` folder outside a root must lie under the workspace root (`_project_registry.sh:407`), and `registry_require_root` accepts any folder inside the workspace (`_project_registry.sh:832-834`), so from a parent's `worktrees=` folder the adapter is not refused: it answers for the default instance with `--from` that folder (refused only on a root of several distros). Decide the behaviour (switch to the instance's root there too, or keep the calling folder) and make the code comment, the header, the test comment and design.md's "A `worktrees=` folder outside the root is refused by the adapter's own guard" say what happens — `.agent/scripts/_resolve_work_plans_dir.sh:787-792`, `.agent/scripts/_resolve_work_plans_dir.sh:125`, `.agent/scripts/tests/test_resolve_work_plans_dir.sh:589-591`, `docs/design.md:907`
- [x] (suggestion) `project_setting.sh list` resolves the home from the root itself, so on a root of several distros it always prints "not resolved: ... several distros", even with a correct `home_repo`; say so where `list` is described — `.agent/scripts/project_setting.sh:316`
- [x] (suggestion) `common`/`scommon` use `cd "$(git rev-parse --git-common-dir)"`, which runs `cd ""` (success, stays put) when git fails; check for an empty answer first as `_wpd_is_linked_worktree` does — `.agent/scripts/_resolve_work_plans_dir.sh:655-656`
- [x] (suggestion) An empty `lpath` from a malformed adapter line reaches `_wpd_is_git_top ""`, which inspects the current directory; skip or refuse empty paths — `.agent/scripts/_resolve_work_plans_dir.sh:812-822`
- [x] (suggestion) onboard-project offers every name `adapter repos` prints, plain folders included, which the home lookup then refuses; offer only checkouts that are their repository's top — `.claude/skills/onboard-project/SKILL.md:650`

### Out of scope (not this PR's code)
- (codex) `_registry_main_checkout_status` uses `--path-format=absolute`, which git older than 2.31 lacks, so from a linked workspace worktree the main checkout is not found; pre-existing registry code — `.agent/scripts/_project_registry.sh:883-898`

## Implementation
**Status**: complete
**When**: 2026-12-08 22:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #735 at `1936fcbf`
**Addressed**: Local Review at `c725c33` (2026-12-08 22:20 -05:00)
**Commits**: 57b8afe1, 2204b479, bf4a7ccd, 2d77a4c0, 1936fcbf

### Actions
- [x] (must-fix) A call from any folder that belongs to a parent root (its path, a folder under it, or its `worktrees=` folder) now runs the adapter with `--from` the default instance's root; the false guard claim is gone from the code comment, header, test comment and design.md (new change-log row, count 1738); the `worktrees=` test now expects the instance's root and fails on the old code — `.agent/scripts/_resolve_work_plans_dir.sh`, `.agent/scripts/tests/test_resolve_work_plans_dir.sh`, `docs/design.md`
- [x] (suggestion) `project_setting.sh list` on a root of several distros adds a line saying the home cannot resolve from the root and pointing to the check from inside a distro folder; header says so; test in test_ros2_colcon.sh — `.agent/scripts/project_setting.sh`
- [x] (suggestion) `common`/`scommon` treat an empty `git rev-parse --git-common-dir` answer as no answer, never `cd ""` (no test: the old fallback changed an answer only for a call from the scripts folder itself) — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) An adapter line of the home_repo name with no path (`name:` or `name`) is refused before the git-top check, with a test — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) onboard-project offers only names whose path is its repository's top and says which were left out (bootstrap-route roots list plain folders) — `.claude/skills/onboard-project/SKILL.md`

### Suites
test_resolve_work_plans_dir 107/0, test_ros2_colcon 1924/0, test_project_file 954/0, test_skill_paths 298/0, test_design_anchors 82/0, test_adapter 267/0, test_cross_model_review 891/0, test_dispatch_phase 244/0, test_issue_review_entry 6/0, test_merge_pr_gate 259/0, test_merge_pr 187/0, test_merge_pr_skill 138/0, test_package_issue_loop 238/0, test_project_documents 204/0, test_project_integration_audit 286/0, test_project_registry 431/0, test_records_write_gate 68/0, test_register_project 456/0, test_user_tier_guard 72/0, test_validate_workspace_stale 126/0, test_worktree_create (121 PASS, FAIL: 0).

## Local Review
**Status**: complete
**When**: 2026-12-08 22:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #735 at `9c3144f7`
**Depth**: Deep (reason: whole diff +1829/-10 over 13 files with governance paths; fix-round re-review of 57b8afe1, 2204b479, bf4a7ccd, 2d77a4c0, 1936fcbf by the lead; no cold read and no cross-model or Claude adversarial pass, per handoff: nothing in the fix diff warranted one)
**Must-fix**: 0 | **Suggestions**: 4

Checked: records_owner/registry_resolve_session_dir (path match, longest wins, before worktrees=) supports 57b8afe1's claim for instance paths; design.md is 1738 lines, matching the last change-log row, and the round-4 paragraph is +1 line as stated; adapter_repos read for 1936fcbf. Tests run, each alone: test_resolve_work_plans_dir.sh 107/0, test_project_file.sh 954/0, test_ros2_colcon.sh 1924/0; shellcheck --severity=warning clean on the four changed scripts.

### Findings
- [ ] (suggestion) records_owner matches registered paths before worktrees=, so an instance's worktrees= folder inside the parent's path (possible only for a parent under the workspace root) is named the parent; the 57b8afe1 comment holds for instance paths only. Pre-existing; narrow the comment or have the registry refuse that layout — `.agent/scripts/_resolve_work_plans_dir.sh:803`
- [ ] (suggestion) the list hint keys on the adapter's "holds several distros" text; the end-to-end test with the real adapter guards it, so this is adequate; a distinct adapter exit status or marker would be sturdier if a second adapter ever refuses that way — `.agent/scripts/project_setting.sh:332`
- [ ] (suggestion) bf4a7ccd has no test; the failgit shim (test line ~499) could pin it. With git failing, records_owner now prints `none <top>` rather than refusing; records_home_root's answer is the same top either way — `.agent/scripts/_resolve_work_plans_dir.sh:658`
- [ ] (suggestion) the onboard-project parenthetical ties plain folders to the bootstrap route, but adapter_repos lists any src folder where `git rev-parse --git-dir` succeeds (a layer inside a git repository, either route); also compare physical paths in the top check — `.claude/skills/onboard-project/SKILL.md:650`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 22:55 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #735 at `e15f96d4`
**Sources**: 1 (Local Review @ `e15f96d4`; no PR reviews, no conversation comments, no CI check-runs on the head)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, hardening, in this PR's code) onboard-project note and top check: the note ties plain folders to the bootstrap route, but `adapter repos` also lists any `src` folder inside a git repository on either route; reword it, and compare physical paths (`pwd -P` on both sides, as `_wpd_is_git_top` does) so a symlinked path is not wrongly left out — `.claude/skills/onboard-project/SKILL.md:650`
- [x] (suggestion, hardening, in this PR's code) bf4a7ccd has no test; the `failgit` stub (test file lines 496-509) can pin that a git failure gives `none <top>` from records_owner and the same home from records_home_root — `.agent/scripts/_resolve_work_plans_dir.sh:655`
- [x] (suggestion, hardening, in this PR's code) the `list` hint keys on the adapter's text "holds several distros"; the end-to-end test with the real adapter guards it today, a distinct exit status would be sturdier only if a second adapter refuses that way; optional — `.agent/scripts/project_setting.sh:332`
- [x] (suggestion, pre-existing layout, comment is this PR's) a parent root under the workspace whose instance's `worktrees=` folder lies inside the parent's path: `registry_resolve_session_dir` matches paths before `worktrees=`, so the folder is named the parent and the 57b8afe1 comment ("no folder inside an instance") is wrong for that layout. Narrow the comment (holds for instance paths only); the registry behaviour is not this PR's — `.agent/scripts/_resolve_work_plans_dir.sh:803`

### False positives
- none

### Out of scope (not this PR's code)
- (codex, earlier round) `_registry_main_checkout_status` uses `--path-format=absolute`, which git older than 2.31 lacks; pre-existing registry code — `.agent/scripts/_project_registry.sh:883-898`
- (earlier round) an unreadable registry file reads as empty; pre-existing registry behaviour, not changed by this PR
- (this round) the registry accepting a `worktrees=` folder inside its parent's path is pre-existing; only the wording of this PR's comment is in scope

## Checkpoint
**Status**: complete
**When**: 2026-12-09 05:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: address

Owner answered "Fix the 4, then merge": one fix pass on the four open findings of the newest Integrated Review, then a quick re-review; the owner's merge answer stands for after it unless that re-review finds a must-fix.

## Implementation
**Status**: complete
**When**: 2026-12-09 06:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #735 at `dc7e7e16`
**Addressed**: Integrated Review at `e15f96d4` (2026-12-08 22:55 -05:00)
**Commits**: 32e2815b, 3ac9dd0b, fc0b16e4, dc7e7e16

### Actions
- [x] The 57b8afe1 comment now says exactly when the switch happens: a folder inside an instance's registered path never switches; an instance's `worktrees=` folder inside the parent's path is named the parent and switches, by the registry's older path-before-`worktrees=` order — `.agent/scripts/_resolve_work_plans_dir.sh:800`
- [x] The `list` hint keeps the text match, with a comment saying why it is enough (ros2_colcon is the only type with distros, the hint is an extra line whose miss drops nothing else, test_ros2_colcon.sh pins the wording with the real adapter); the adapter's message says list depends on its words. The smaller complete change: a distinct status would need the adapter contract and records_home_root to carry it — `.agent/scripts/project_setting.sh:329`, `.agent/project_types/ros2_colcon/adapter.sh:1143`
- [x] Test for bf4a7ccd with the `failgit` stub: from the helper's own folder records_owner gives none with the top, records_home_root that top. This bash (5.3) refuses `cd ""` itself, so the test passes without the guard here; the comment says so — `.agent/scripts/tests/test_resolve_work_plans_dir.sh:512`
- [x] onboard-project note: plain folders are any `src` folder inside a git repository on either route; the top check compares physical paths (`pwd -P` both sides); a test pins the text and the check through a link — `.claude/skills/onboard-project/SKILL.md:650`

### Checks
Suites run, each on its own: test_resolve_work_plans_dir 113/0, test_project_file 954/0, test_skill_paths 298/0, test_adapter 267/0, test_ros2_colcon 1924/0, and every suite naming a changed file: project_integration_audit 286/0, project_documents 204/0, project_registry 431/0, user_tier_guard 72/0, validate_workspace_stale 126/0, register_project 456/0, records_write_gate 68/0, merge_pr_gate 259/0, worktree_create 120/0, issue_review_entry 6/0, cross_model_review 891/0, merge_pr 187/0, package_issue_loop 238/0, dispatch_phase 244/0, merge_pr_skill 138/0, background_checks 335/0, repos_manifest_install 73/0 (passed/failed). design.md unchanged.

### Note
`_wpd_write_guard` (`.agent/scripts/_resolve_work_plans_dir.sh:476-478`, from cf199ef2, older than this PR) still uses `cd "$(git rev-parse --git-common-dir)"`; it only picks the --type word in a refusal hint. Not changed here.

## Local Review
**Status**: complete
**When**: 2026-12-09 06:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #735 at `855359d2`
**Depth**: Deep (reason: whole-diff size; scoped per handoff to a quick re-review of the four fix commits 32e2815b, 3ac9dd0b, fc0b16e4, dc7e7e16 since e15f96d4; no cold read, no specialists dispatched)
**Must-fix**: 0 | **Suggestions**: 0

Checked: e15f96d4..HEAD touches only the four fix commits' files plus progress.md (38efa1d9, 2c9d6820, 855359d2 are progress-only). The records_home_root comment matches registry_resolve_session_dir (registered paths first, longest wins, then worktrees=). The list-hint comment holds: test_ros2_colcon.sh asserts the "holds several distros" text and list's hint. The onboard-project note matches adapter_repos (any folder in a layer's src that git -C sees inside a repository, route-independent) and the physical-path top check is pinned by a test. test_resolve_work_plans_dir.sh: 113 passed, 0 failed.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-09 06:13 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #735 at `46748112`
**Sources**: 1 (Local Review @ `855359d2`, covers the head via bookkeeping; no PR reviews, no conversation comments, no CI check-runs on the head; CI was not waited for, ci_wait=never)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- none open: the newest Local Review approved with no findings, and the four findings of the earlier Integrated Review were fixed and ticked.

### False positives
- none

### Out of scope (not this PR's code)
- (codex, earlier round) `_registry_main_checkout_status` uses `--path-format=absolute`, which git older than 2.31 lacks; pre-existing registry code, still out of scope
- (earlier round) an unreadable registry file reads as empty; pre-existing registry behaviour, still out of scope
- (earlier round) the registry accepting a `worktrees=` folder inside its parent's path is pre-existing; only the comment wording was in scope, and it is fixed
- (earlier round) `_wpd_write_guard` still uses `cd "$(git rev-parse --git-common-dir)"`; older than this PR, only picks a hint word, left alone

## Checkpoint
**Status**: complete
**When**: 2026-12-09 06:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner's answer at the findings checkpoint was "Fix the 4, then merge": the four are fixed (855359d2), the re-review approved with no findings (46748112) and the triage has no open findings, so the merge goes ahead on that answer.
