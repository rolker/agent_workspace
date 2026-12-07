---
issue: 675
---

# Issue #675 — Workspace installs repos-manifest from rolker/repos-manifest at a pinned version and removes tools/repos-manifest

## Issue Review
**Status**: complete
**When**: 2026-12-05 16:35 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #675

### Scope Assessment

**Well-scoped?** Mostly. One PR can hold it, but the issue's list of what changes is shorter than what `grep -rn tools/repos-manifest` finds. Beyond the listed files, hits remain in `.claude/skills/run-issue`, `address-findings`, `sitrep`, `review-issue`, `plan-task` and `review-plan` (the tool's own test step, the sub-roadmap examples), `.agent/scripts/dispatch_phase.sh` and its test, `test_register_project.sh`, `test_register_session_root.sh`, `test_skill_paths.sh`, `.gitignore:69`, `docs/design.md` (the manifest-tool paragraph at 606-622, the Rules row at 212, Table 2 and the CI line), `docs/manifest/design.md` (lines 7, 8, 446, 701), `docs/fork_parity.md`, `docs/roadmap.md` (216, 308) and ADR-0022 (a historical note, probably left alone). The acceptance grep ("nothing but history notes") is the right test; the plan should start from its output, not from the issue's list.
**Right repo?** Yes, workspace.
**Serves**: A safeguard has to earn its cost / the manifest goal of Path 6 -- `docs/design.md#registry-and-adapters` (manifest-tool paragraph) and `docs/manifest/design.md#two-routes`
**Design picture?** Changes Registry and adapters (the paragraph that says "which stays until #675" and the pointer table row) and Rules (project-names row). The design text for the move was merged in PR 709; this issue completes it and must update those lines and add a change-log row (ADR-0017). The Rules question below goes to the owner.
**Dependencies**: #674 done apart from this issue; rolker/repos-manifest has tag v0.1.0. #676 (now rolker/repos-manifest#8, PyPI release) follows; the pinned install is a git tag until then. The old issue numbers moved: 498 to rolker/repos-manifest#1, 510 to #2, 519 to #3, 532 to #4, 578 to #5, 653 to #6, 663 to #7, 676 to #8.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to (Rules row: nothing committed to the workspace names a particular project) | Action needed | The issue needs the tool's repository named in committed files: the pinned install URL in the Makefile, the CI install, links to its design and Commands, `gh-issue rolker/repos-manifest#N` roadmap checks. The row's exceptions list `tools/repos-manifest/` prose, which this issue removes, and a public repository is allowed only for new mentions since 2026-10-12, which is arguably already met (rolker/repos-manifest is public). The owner decides between a narrow exception and avoiding the name; options in Recommendations. |
| Keep one current design | Action needed | Update the manifest-tool paragraph (docs/design.md ~606-622: links, "stays until #675", the copy's roadmap and the pointer row), the Rules row if its exception text changes, `docs/manifest/design.md` lines 7, 8, 446, 701, and add a change-log row. |
| Enforce what matters, as simply as possible | Watch | The version floor check in the adapter should be one `repos-manifest --version` call with a clear message, with a test that fakes an older version; the acceptance case names it. |
| Leave a trail | Watch | Old issue numbers in workspace prose (`#498`, `#510`, `#519`, `#532`, `#578`, `#653`, `#663`, `#676`) now point at different workspace issues. Live prose (design, roadmaps, skills, script comments) should be rewritten as `rolker/repos-manifest#N`; history (work plans, progress files, change-log rows) is left as written. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0022 (a part owns its inside) | Yes | The tool is no longer a part; sub-roadmap pointer row and the Serves-line example (`tools/repos-manifest/docs/design.md#<section>` in review-issue, plan-task, review-plan) need a different example. Keep the ADR text as history. |
| ADR-0017 (design kept current) | Yes | Same-change design update and change-log row. |
| ADR-0009 (venv for dev tools) | Yes | The pinned install goes into `.venv`, no bare pip. |
| ADR-0007 (Make with stamps) | Yes | The `repos-manifest.done` stamp depends on `tools/repos-manifest/pyproject.toml`; once that is gone it needs a new input (the pinned version in a file or variable) so a version bump reinstalls. |
| ADR-0013 | No | |

### Consequences

- The stamp must depend on the pinned version, or a bump never reinstalls.
- `run-issue` and `address-findings` steps for the tool's test suite (path trigger `tools/repos-manifest/`, PYTHONPATH, `conftest.py` skip text) are dead after removal; remove them, with `dispatch_phase.sh` and `test_dispatch_phase.sh` if they name the path.
- `dispatch_phase.sh` (header line 83 and the pass-rule text at ~628) tells dispatched agents to run the tool's pytest suite when a file under `tools/repos-manifest/` changed; that rule goes with the directory.
- `sitrep` and `sitrep_checks.sh` use the tool's roadmap as the sub-roadmap example; pick another or a synthetic one, and `test_sitrep_checks.sh` follows.
- `validate.yml` jobs lose `validate-repos-manifest`; the adapter jobs install the tag. Changing CI is Ask First under AGENTS.md; the owner's approval of this issue's plan covers it only if the plan says so.
- Existing `.venv` editable installs of the removed path break on the next `git pull`; `make setup` must replace them (the stamp rule already uninstalls the old `ros-manifest`; do the same for the editable `repos-manifest`).
- `.gitignore:69` names `tools/repos-manifest` in a comment.
- The editable-install variable for local work (issue text) needs a test and a line in the Makefile help.

### Recommendations

- Ask the owner the project-names question before the plan is written. Option A: a narrow Rules exception, "the manifest tool's repository, an external dependency the workspace installs", so the Makefile, CI, design links and roadmap checks name it plainly. Option B: avoid the name in committed prose by reading the repository URL and pinned version from one config file (for example a `tools.conf` or a Makefile variable block) and linking design pages through it; this still names the repository once, in the config, so it only moves the question, and links in markdown cannot use config. Option C: none; the repository is public and the row already allows a public repository for new mentions, so record that reading in the row instead of adding an exception. Recommend C or A; B costs more than it buys.
- Start the plan from `grep -rn "tools/repos-manifest"` and the old-number grep, and list every hit with its action (rewrite, remove, keep as history).
- Pin the version in one place (Makefile variable or a small file) used by both the Makefile and CI, and have the adapter's floor read separately, since floor and pin differ.
- Include a test for the older-tool refusal that names the needed version, and a test or check that a fresh `make setup` installs the pinned tag; v0.1.0 exists on the remote.
- Rewrite live references to the moved issues (498, 510, 519, 532, 578, 653, 663, 676) as `rolker/repos-manifest#N`, using the mapping in the newest comment on #674; leave history alone.

### Actions
- [ ] The issue needs the tool's repository named in committed files: the pinned install URL in the Makefile, the CI install, links to its design and Commands, `gh-issue rolker/repos-manifest#N` roadmap checks. The row's exceptions list `tools/repos-manifest/` prose, which this issue removes, and a public repository is allowed only for new mentions since 2026-10-12, which is arguably already met (rolker/repos-manifest is public). The owner decides between a narrow exception and avoiding the name; options in Recommendations.
- [ ] Update the manifest-tool paragraph (docs/design.md ~606-622: links, "stays until #675", the copy's roadmap and the pointer row), the Rules row if its exception text changes, `docs/manifest/design.md` lines 7, 8, 446, 701, and add a change-log row.
- [ ] Ask the owner the project-names question before the plan is written (options A narrow exception, B config file, C record that the public-repository clause already covers it; recommend C or A).
- [ ] Start the plan from `grep -rn "tools/repos-manifest"` and the old-number grep, and list every hit with its action (rewrite, remove, keep as history).
- [ ] Pin the version in one place (Makefile variable or a small file) used by both the Makefile and CI, and have the adapter's floor read separately, since floor and pin differ.
- [ ] Include a test for the older-tool refusal that names the needed version, and a test or check that a fresh `make setup` installs the pinned tag; v0.1.0 exists on the remote.
- [ ] Rewrite live references to the moved issues (498, 510, 519, 532, 578, 653, 663, 676) as `rolker/repos-manifest#N`, using the mapping in the newest comment on #674; leave history alone.

## Checkpoint
**When**: 2026-12-05 16:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: issue-actions
**Decision**: proceed
**Decided-by**: owner (naming question); host (the rest)

Owner, asked how the design Rules row on naming projects (docs/design.md ~212) treats the tool's repository, chose "Already allowed" with: "the not naming projects is for client projects, not dependencies."
So: the workspace names rolker/repos-manifest where it installs it (Makefile pin, CI) and links to its docs. The PR records this reading in the Rules row's text in the owner's words (projects the workspace serves, not its dependencies), and replaces the row's `tools/repos-manifest/` prose exception, which goes with the copy.

Host decisions for the plan (owner may veto):
- Start from the full grep for `tools/repos-manifest` and `tools/ros-manifest` (the acceptance check); live text is updated, history (work plans, progress files, change-log rows, ADR context) stays as written.
- Live mentions of the transferred issues (#498, #510, #519, #532, #578, #653, #663, #676) become rolker/repos-manifest#1..#8 per the mapping on #674; history stays.
- The Makefile stamp gets the pinned version as an input, `make setup` uninstalls an old editable install of the removed path, and the version floor gets a test.
- Removing the tool's test job from CI is "Changing CI" (AGENTS.md Ask First): the plan names it as an owner checkpoint before the PR is published.
- docs/design.md and a change-log row change in the same PR (ADR-0017).

## Plan Authored
**Status**: complete
**When**: 2026-12-05 16:50 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-675/plan.md` at `25059808`

Pin repos-manifest to v0.1.0 (git tag on rolker/repos-manifest) in `.agent/repos-manifest.version`; the stamp depends on it and `make setup` uninstalls the old editable install before the pinned install. The adapter gets a separate version floor with a `--version` check; tests cover floor, stamp, migration and install. Live mentions of the path and moved issue numbers are rewritten, history kept, `tools/repos-manifest/` removed, design and change log updated. CI job removal is an owner checkpoint before publish.

## Plan Review
**Status**: complete
**When**: 2026-12-05 16:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #675 — Workspace installs repos-manifest from rolker/repos-manifest at a pinned version and removes tools/repos-manifest
**Plan**: `.agent/work-plans/issue-675/plan.md` at `25059808`
**Branch**: `feature/issue-675`

Repository: rolker/agent_workspace

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: many small text edits plus the 131-file removal. A fresh grep for `tools/(repos|ros)-manifest` outside the directory and work plans lists the same files the plan names (26 files, ADR-0022 kept as history). |
| Issue alignment | Needs work | Covers the issue's Makefile, adapter, CI, roadmap, script and removal items and every Issue Review action, and the Checkpoint's naming reading. Serves line: "Workspace goal 'Put each thing at the level it applies to' and the manifest goal of Path 6: `docs/design.md#registry-and-adapters`, `docs/manifest/design.md#two-routes`". Both anchors resolve (design.md:457, manifest/design.md:61), but "Put each thing at the level it applies to" is a principle (docs/principles.md:50), not a goal under README.md#workspace-goals (Quality of the work, Trust..., Flexibility, Modular, Light touch on projects, Easy to use, The long view). |
| File targeting | Needs work | Existing `repos-manifest` stubs that do not answer `--version` (test_ros2_colcon.sh ~2675, test_register_session_root.sh:313) will hit the new floor check and refuse; not listed. |
| Consequences | Needs work | The ended manifest-work rule (host_standing_rules.md:48) is handled wrongly (finding 1). rolker/repos-manifest's CI is called "not verified here" but it is verified (finding 4). |
| Principle alignment | Needs work | "Enforce what matters, as simply as possible": the network-gated install test and the editable-migration test are heavier and less hermetic than needed (findings 2, 3). Design picture stated with sections (Good). Prior art stated (Good). |
| ADR compliance | Good | 0007 (stamp input = pin file), 0009 (.venv), 0017 (same-PR design + change-log row), 0022 (history kept, examples replaced) all addressed. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences]** host_standing_rules.md:48 (the manifest-work lighter review level) has already ended: its end condition, issue 436 closed as completed, is met (`gh issue view 436` gives CLOSED / COMPLETED). The plan's Open Question says it is "reworded, not ended (its end condition is issue 436)", which is wrong, and rewording it (step 7, "the tool's repository") would edit an ended owner-decision record as if it were live. The row says itself the relaxed rows apply again "with no further edit". Resolution: leave line 48's text as written and treat it as history for the acceptance grep (as with work plans and change-log rows); the same for the row after it (the deferred-suggestions authorization, "until it ends") and the `## Manifest work: the lighter review level` section. If the plan wants the file to read correctly, add only a dated note that the rule ended when issue 436 closed, not a rewording; the host decides whether even that note goes in this PR.
2. **[Principle alignment]** The network-gated install test (step 5) has no stated gate. A probe-then-install in the shell suite runs on every CI `make lint`, the daily run and nightly checks; a transient network failure after a passing probe fails the suite (flaky), and a failing probe that skips cannot be told from a missing tag. The suite has no network-gating convention today (no existing test reaches the network; `test_repo_pin_kinds_online` uses local bare repos). Resolution: keep the shell suite offline. Put the real check in CI where the network is already used: the `validate-adapter-contract` job installs the pinned tag and can assert `repos-manifest --version` equals `.agent/repos-manifest.version` (one line, fails when the tag or pin is wrong). If a shell test is kept, make it opt-in by an explicit environment variable (default skip, printed), never auto-detected.
3. **[Principle alignment]** The editable-migration test (`pip install -e` of a stub in a temp venv) is not hermetic: pip's build isolation fetches setuptools from the network, and a fresh venv may have no setuptools. It also mainly tests pip's own uninstall. Resolution: drop it in favour of the `make -n` recipe-order assertion already planned (uninstall before install), or run it with `--no-index --no-build-isolation` and skip loudly when setuptools is absent.
4. **[Consequences]** Step 6 says the repos-manifest repository's CI is "that repository's matter, not verified here". It is verified: rolker/repos-manifest has workflow `test` (jobs `tests (Python 3.10)`, `tests (Python 3.14)`, `pre-commit`), the last run on main succeeded, and main's ruleset requires those three checks plus pull requests. State that in the plan and in the CI owner checkpoint: it is what makes deleting `validate-repos-manifest` safe. Tag v0.1.0 exists (`git ls-remote`).
5. **[File targeting]** The adapter floor check calls `"$(_rc_resolver_bin)" --version`; test stubs that write a fake `repos-manifest` (test_ros2_colcon.sh ~2675, test_register_session_root.sh:313, and any others found by grep for `.venv/bin/repos-manifest` writes) answer nothing to `--version` and would be refused as unparseable. List them and make each stub print a version at or above the floor, or scope the check so stubbed paths are covered by one deliberate test.
6. **[Issue alignment]** Serves line names a principle as the workspace goal. Name a README goal (for example "Modular" or "Light touch on projects") and keep the two design anchors.
7. **[Consequences, minor]** host_standing_rules.md:32's clause about the tool's pytest suite is an owner decision (2026-11-30, issue 550). Dropping it is right (the condition can no longer occur), but say so in that row's reason column (moot after #675; the tool's repository runs its own required CI) rather than deleting the clause silently.

### Summary

The plan is thorough and its file list matches a fresh grep; pin, stamp, floor and history handling are sound. It needs the ended manifest-work rule left as history instead of reworded, the network-dependent tests replaced by an offline suite plus a CI version assertion, the existing tool stubs added to the floor-check consequences, and the repos-manifest CI stated as verified.

### Recommended Actions

- [ ] Leave host_standing_rules.md:48, the deferred-suggestions row and the lighter-review section as written (history; issue 436 closed as completed); at most a dated "ended" note. Remove the Open Question that says it is reworded.
- [ ] Replace the network-gated shell install test with a CI assertion in `validate-adapter-contract` that `repos-manifest --version` equals the pin file; if a shell test stays, gate it on an explicit opt-in variable.
- [ ] Drop the editable-migration venv test or make it hermetic (`--no-index --no-build-isolation`, loud skip without setuptools).
- [ ] Record in step 6 and the CI checkpoint that rolker/repos-manifest's `test` workflow (3.10, 3.14, pre-commit) is required on its protected main.
- [ ] List the existing `repos-manifest` stubs in tests and update them for the `--version` floor check.
- [ ] Serves: name a README workspace goal instead of the principle.
- [ ] host_standing_rules.md:32: note why the tool-suite clause is dropped.

## Checkpoint
**When**: 2026-12-05 16:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: plan
**Decision**: revise
**Decided-by**: host (seven fixable findings; none changes scope)

Revise for every Plan Review finding, with these host decisions (owner may veto):
1. The lighter-review rows and section in host_standing_rules.md stay as written (history); add at most a dated note that the rule ended when issue 436 closed. The final grep counts them as history.
2. No network in workspace shell tests: CI's adapter job, which installs the pinned tag, checks `repos-manifest --version` equals the pin file.
3. Drop the pip-based migration test; keep the check that the recipe uninstalls before it installs.
4. State the tool repository's own CI and protection as verified (test workflow green on main; main requires tests (Python 3.10), tests (Python 3.14), pre-commit and PRs; tag v0.1.0 exists), in the plan and in the owner checkpoint on CI.
5. List and fix the fake repos-manifest scripts that must answer `--version` (test_ros2_colcon.sh ~2675, test_register_session_root.sh:313, and any others).
6. Serves line names a README goal.
7. host_standing_rules.md:32: the reason column says why the clause is dropped.

## Plan Authored
**Status**: complete
**When**: 2026-12-05 17:05 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Dispatch**: resumed (agent a64dea1120fee563c, resume 1 of 3)
**Plan**: `.agent/work-plans/issue-675/plan.md` at `d2468e63`

Revised for the seven plan-review findings: the lighter-review rows stay as history (no rewording); no network in shell tests, with a CI assertion that `repos-manifest --version` equals the pin file; the pip migration test dropped, recipe-order check kept; the tool repository's CI and protection stated as verified, in the plan and the CI checkpoint; the fake repos-manifest scripts listed (test_ros2_colcon.sh 2675 and 5232, test_register_session_root.sh:313, test_register_project.sh:732) and made to answer `--version`; Serves names the README goals Modular and Light touch on projects; host_standing_rules.md:32's reason column says why the clause is dropped.

## Plan Review
**Status**: complete
**When**: 2026-12-05 16:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent af66e45a0dda7dc5b, resume 1 of 3)
**Verdict**: ready

**Issue**: #675 — Workspace installs repos-manifest from rolker/repos-manifest at a pinned version and removes tools/repos-manifest
**Plan**: `.agent/work-plans/issue-675/plan.md` at `d2468e63`
**Branch**: `feature/issue-675`
**Serves**: README workspace goals "Modular" and "Light touch on projects", with the manifest goal of Path 6: `docs/design.md#registry-and-adapters`, `docs/manifest/design.md#two-routes`

Repository: rolker/agent_workspace

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged: one PR, many small text edits plus the folder removal. |
| Issue alignment | Good | Serves now names README goals (both exist under Workspace goals); anchors resolve (design.md:457, manifest/design.md:61). Issue Review actions and Checkpoint decisions covered. |
| File targeting | Good | Fake tools listed: test_ros2_colcon.sh 2675 and 5232, test_register_project.sh:732 (confirmed by grep), test_register_session_root.sh:313 (printf stub, confirmed earlier); the PYTHONPATH wrappers switch to the installed tool; implementer re-greps. |
| Consequences | Good | Ended manifest-work rule left as history; tool repo CI and protection stated as verified; floor-check row added. |
| Principle alignment | Good | No network in shell tests; the install check is one CI line. The `--version` equality check matches the tool: v0.1.0's cli.py prints the bare `__version__` ("The bare version, which the workspace adapter's version check reads"). |
| ADR compliance | Good | 0007, 0009, 0017, 0022 as before. |
| ROS conventions | N/A | Workspace plan. |

### Findings

Previous round's seven findings, checked against plan d2468e63 and the 16:39 plan-revise Checkpoint:

1. Ended lighter-review rule (host_standing_rules.md:48, the next row, the section): resolved. Step 7 keeps them as written; at most a dated note; no rewording. Open Question removed.
2. Network-gated test: resolved. No shell test reaches the network; CI asserts `repos-manifest --version` equals the pin file.
3. pip migration test: resolved. Dropped; the `make -n` recipe-order check stays.
4. Tool repo CI: resolved. Stated as verified in step 6 and in the CI owner checkpoint.
5. Fake tools and `--version`: resolved. Listed with a `--version` branch printing the floor.
6. Serves: resolved.
7. host_standing_rules.md:32 reason column: resolved.

No new findings.

### Summary

All seven findings are resolved. The plan is ready to implement. The CI job deletion still waits for the owner checkpoint before publish, as the plan says.

### Recommended Actions

- [ ] None before implementation; the CI owner checkpoint stays before publish.

## Checkpoint
**When**: 2026-12-05 16:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: plan
**Decision**: proceed
**Decided-by**: host (plan review verdict ready, no new findings)

## Implementation
**Status**: complete
**When**: 2026-12-05 17:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-675 at `c25341de`

Commits (8): 9240cd2a pin and Makefile; a5d98787 adapter floor and tests; cb5ceacb tool-suite step dropped from dispatched passes; 75fed369 live text and design; cd5122b6 `tools/repos-manifest` removed (131 files); **ce09d7ea CI (owner checkpoint before publish)**; dd96c79c design Makefile line refs; c25341de hook-scope declaration for the new suite.

- Pin: `.agent/repos-manifest.version` = `0.1.0`. Makefile stamp depends on it and `setup-dev.done`; recipe removes the stamp first, uninstalls `ros-manifest` and any `repos-manifest` (the old editable install), installs `git+https://github.com/rolker/repos-manifest@v<pin>`. Departure from plan step 2: `REPOS_MANIFEST_SRC=<path>` adds a FORCE prerequisite and leaves no stamp, instead of `make -B` (which rebuilds `setup-dev` too, reinstalling the venv's requirements and hook); a plain run goes back to the pin. Help line says so.
- Adapter: `_RC_MANIFEST_MIN_VERSION=0.1.0` and `_rc_check_resolver` (once per run, `sort -V`) at the five places that run the tool (sync, setup --distro, setup --manifest, build, validate's status); refuses missing, unparseable, failing or older with installed version, needed version and `make install-repos-manifest`. Validate's ❌ text changed to "status cannot be read: <why>" (test updated).
- Tests: new `test_repos_manifest_install.sh` (offline, stub venv python; order, pin URL, stamp, pin bump, SRC, failing uninstall/install leave no stamp, help); `test_tool_version_floor` in `test_ros2_colcon.sh` (0.0.9, garbage, exit 2, missing refuse; 0.1.0, 0.2.0, 0.10.0, 1.0.0.dev1 pass). `MR_SRC`/PYTHONPATH gone from `test_ros2_colcon.sh`, `test_register_project.sh`, `test_register_session_root.sh`: they use the installed tool (PATH's repos-manifest python, then main venv, then python3), loud skip/fail kept. Fake tools answering `--version`: re-grep found exactly the four the plan lists (ros2_colcon 2675-ish and 5232-ish, register_project 732, register_session_root 313); the six plus two PYTHONPATH wrappers now exec the installed module.
- Text: dispatch_phase.sh hook rule, run-issue and address-findings step 4 lose the tool pytest step (tests: test_dispatch_phase, test_skill_paths now assert its absence); host_standing_rules row 32 clause dropped, reason column says why (moot after #675; tool repo requires its suite on PRs); rows at line 48 and the lighter-review section left as history, no note added. design.md: manifest-tool paragraph (links to rolker/repos-manifest design and Commands, pin, SRC, floor), Rules row (owner's words, copy exception gone), Review loop and Merge gate lines no longer name the tool's suite, change-log row (1592 lines); roadmap: copy's pointer row gone, Path 6 links the tool's roadmap, line 2 check `gh-issue rolker/repos-manifest#8 closed`, step 4 row; manifest/design, manifest/roadmap (add_distro check now `file-contains adapter.sh _RC_MANIFEST_MIN_VERSION=0.1.0`), fork_parity; examples in plan-task/review-issue/review-plan (`docs/manifest/design.md#<section>`), sitrep skill, sitrep_checks.sh, test_sitrep_checks.sh, check_design_anchors.sh (`parts/example/...`), `_project_registry.sh` comment, `.gitignore` comment.
- Moved issue numbers: live-prose grep found none to rewrite (the hits are upstream ros2_agent_workspace numbers, history, or change-log rows).
- CI (ce09d7ea, separate commit, not pushed): adapter-contract job installs the pinned tag and asserts `repos-manifest --version` equals the pin; `validate-repos-manifest` deleted; vcs2l comment follows the tool's `vcs` extra (`vcs2l>=1.1.7` at v0.1.0). `test_validate_workflow.sh` updated (three jobs, install and version lines pinned, no `tools/repos-manifest`).
- Acceptance grep `tools/(repos|ros)-manifest` outside work plans: only history (ADR-0022, change-log rows, host_standing_rules:48) and the tests that assert absence.

Suites (each on its own, `bash .agent/scripts/tests/<suite>`; the tool-using ones with PATH led by a scratch venv at `.agent/scratchpad/rm-venv` holding `repos-manifest[vcs] @ git+https://github.com/rolker/repos-manifest@v0.1.0`, removed afterwards; main checkout untouched): test_repos_manifest_install 11/0; test_ros2_colcon 1828 passed, 0 failed, 0 skipped; test_register_project 450/0; test_register_session_root 100/0; test_dispatch_phase 244/0; test_skill_paths 298/0; test_validate_workflow 31/0; test_sitrep_checks 312/0; test_sitrep_ci_main 131/0; test_script_tests_hook_scope 474/0 (failed 471/1 first: the new suite had no ROOT_READERS entry; fixed in c25341de); and every suite naming adapter.sh, dispatch_phase.sh, sitrep_checks.sh, check_design_anchors.sh, _project_registry.sh or Makefile, all exit 0: test_adapter 267/0, test_background_checks 308/0, test_capture 41/0, test_checkpoint_269 43/0, test_ci_wait_setting 50/0, test_design_anchors 82/0, test_discover_governance 32/0, test_fresh_clone_no_project 26/0, test_gh_create_issue (exit 0, no summary line), test_gh_create_pr (exit 0, no summary line), test_merge_pr_gate 259/0, test_merge_pr 187/0, test_merge_pr_skill 138/0, test_package_issue_loop 228/0, test_precommit_hook_path 19/0, test_project_documents 204/0, test_project_file 895/0, test_project_integration_audit 286/0, test_project_registry 423/0, test_pr_status 3/0, test_records_write_gate 68/0, test_review_code_convergence 54/0, test_ros2_colcon_test_limits 259 passed, 0 failed, 3 skipped, test_run_script_tests 170/0, test_session_start_layer 74/0, test_sitrep_carried 78/0, test_sitrep_root 94/0, test_status_line 78/0, test_update_roadmap 26/0, test_user_tier_guard 69/0, test_validate_workspace_stale 126/0, test_worktree_create (exit 0, no summary line), test_worktree_enter_stderr 35/0, test_worktree_main_root 250/0, test_worktree_remove 153/0. `check_design_anchors.sh` exit 0. No real install through the Makefile was run (offline tests only; the real pinned install is CI's).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-05 17:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-675 at `60265143`
**Base**: main
**Depth**: Deep (reason: CI workflow change and governance files, 163 files)
**Must-fix**: 2 | **Suggestions**: 6
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

Specialists: static (new suites run: test_repos_manifest_install 11/0, test_validate_workflow 31/0, test_skill_paths 298/0), governance, plan drift, Claude adversarial (no must-fix), cross-model gemini (complete), codex (failed: input 1.74M chars over its 1.05M limit, the deleted directory's diff).

### Findings
- [x] (must-fix) CI Lint job (`make lint`, CI=true) installs no repos-manifest; with tools/ gone, test_ros2_colcon, test_register_project and test_register_session_root find no python importing repos_manifest and FAIL under CI, so main goes red on merge. Install the pinned tool in that job too (and update test_validate_workflow) — `.github/workflows/validate.yml:15`, `.agent/scripts/tests/test_ros2_colcon.sh:2434`
- [x] (must-fix) `_rc_tool_status` runs `_rc_check_resolver` before its `$py` check: with a dangling `.venv/bin/python3`, `--version` exits 127 and the user is told `make install-repos-manifest` (which cannot rebuild the venv) instead of the existing remove-.venv-and-stamps message; check `$py` first (same order in setup --distro) and add a test with a stub whose shebang is the venv python — `.agent/project_types/ros2_colcon/adapter.sh:1627`
- [x] (suggestion) `REPOS_MANIFEST_SRC` unquoted inside `sh -c` (spaces, metacharacters), not `$(strip)`ped or made absolute; `FORCE` not in `.PHONY` — `Makefile:220`
- [x] (suggestion) version parse: a pre-release of the floor (`0.2.0rc1` once the floor is 0.2.0) passes; `0.1` fails vs `0.1.0`; any output starting with a digit passes — `.agent/project_types/ros2_colcon/adapter.sh:1852`
- [x] (suggestion) test probes use `python3 -I`, which hides a `pip install --user` tool that the PATH check then counts as present (hard FAIL); `-E` would do — `.agent/scripts/tests/test_ros2_colcon.sh:2427`
- [x] (suggestion) roadmap check `file-contains ... _RC_MANIFEST_MIN_VERSION=0.1.0` turns false when the floor is raised; match the constant name only — `docs/manifest/roadmap.md:28`
- [x] (suggestion) design links point at the tool's `blob/main` docs while the workspace installs v0.1.0; link the tag or say the links follow main — `docs/design.md:616`
- [x] (suggestion) machine install has no `[vcs]` extra (as on main, not a regression); `repos-manifest[vcs]` would make setup complete — `Makefile:223` (deferred: behaviour change beyond 675 (make setup would install vcs2l on every machine; the adapter checks vcs where it needs it); not a regression, as the review says; for the owner to decide in an issue of its own)

## Implementation
**Status**: complete
**When**: 2026-12-05 17:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-675 at `6f7ee3e5`
**Addressed**: Local Review (Pre-Push) at `60265143` (2026-12-05 17:31 -05:00)
**Commits**: 707e20e8, 710b53d3, b3f949a1, 2bc345af, bf4c596d (CI, owner checkpoint), 97694f04, c446f6ea, 6f7ee3e5
**Decided-by**: host, owner may veto (must-fix 1 scope incl. nightly and local runs; must-fix 2 approach; which suggestions to take)

### Actions
- [x] (must-fix) CI Lint job had no tool — `.github/workflows/validate.yml`: bf4c596d (CI commit of its own) installs the pin and checks its version in the Lint job too; test_validate_workflow pins both jobs' lines, plus a case for the Lint install dropped alone. Other runners of the suites (2bc345af): the nightly test_suite check's copy has no venv, so the three suites would have skipped quietly inside a passing run; the check now passes the workspace command REPOS_MANIFEST_TEST_PYTHON=<main>/.venv/bin/python3 (a project's command does not get it), and the suites use that alone and FAIL naming it and make install-repos-manifest when it cannot import the tool. Local make lint / validate-script-tests: find the main venv through git-common-dir; once main's editable install points at the removed tools/ (after pulling, before make setup) they FAIL with that fix named, not skip. make test: project tests go through the adapter's floor check, which refuses with the install step. Documented in background_checks.md and design.md (97694f04). Real nightly service, settings and state untouched.
- [x] (must-fix) venv Python gone gets the wrong advice — `adapter.sh`: 707e20e8 + b3f949a1. _rc_venv_python_why holds the make-the-venv-again message; _rc_tool_status and the layout read (both run that Python) ask it first; _rc_check_resolver asks it when `--version` fails (asking before refused tools that run without it), so setup --distro and the other paths name it. Tests: a tool whose shebang is the venv's python3, in validate and setup --distro.
- [x] (suggestion) REPOS_MANIFEST_SRC and FORCE — `Makefile`: c446f6ea; read with $(value), stripped, passed through the environment, made absolute, refused before any uninstall when not a directory; FORCE on a .PHONY line of its own (generate_make_skills reads only the first). 4 new cases in test_repos_manifest_install.
- [x] (suggestion) version parse — `adapter.sh`: 710b53d3; whole-line PEP 440 version, trailing .0 dropped before sort -V, a/b/rc or .dev of the floor's release is older; tests for 0.1, 0.1.0.0, rc/a/dev of the floor (refused), .post/+local/.post.dev (pass), 1abc / "0.1.0 extra" / 0.1.0-1 (no version).
- [x] (suggestion) probes -I to -E — test suites: 2bc345af.
- [x] (suggestion) roadmap check — `docs/manifest/roadmap.md:28`: 6f7ee3e5, matches `_RC_MANIFEST_MIN_VERSION=`; sitrep_checks reads it true.
- [x] (suggestion) blob/main links — `docs/design.md`: 6f7ee3e5 says they follow the tool's main branch.
- [x] (suggestion) [vcs] extra — `Makefile` (deferred: changes what make setup installs on every machine, beyond 675 and not a regression; the adapter checks for vcs where it needs it (adapter.sh:2279); for the owner in an issue of its own)

### Suites (each on its own; PATH led by a scratch venv .agent/scratchpad/rm-venv with repos-manifest[vcs] at v0.1.0)
test_ros2_colcon 1861 passed, 0 failed, 0 skipped; test_register_project 450/0; test_register_session_root 100/0 (also with REPOS_MANIFEST_TEST_PYTHON=/usr/bin/python3: 91/1, the intended FAIL naming it); test_test_suite_check 422/0; test_validate_workflow 32/0; test_repos_manifest_install 15/0; test_adapter 267/0; test_background_checks 308/0; test_checkpoint_269 43/0; test_precommit_hook_path 19/0; test_project_file 895/0; test_project_integration_audit 286/0; test_project_registry 423/0; test_run_script_tests 170/0; test_script_tests_hook_scope 474/0; test_sitrep_background 121/0; test_skill_paths 298/0; test_worktree_create exit 0 (no summary line); test_sitrep_checks 312/0. Removing the scratch venv and logs under .agent/scratchpad/ (git-ignored) was denied; they remain for the host to remove.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-05 18:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a77eac346cea05da7, resume 1 of 3)
**Verdict**: approved

**Branch**: feature/issue-675 at `0a0dd5dd`
**Base**: main
**Depth**: Deep (reason: CI workflow change and governance files, 163 files)
**Must-fix**: 0 | **Suggestions**: 4
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Round 1's findings checked: both must-fix resolved (Lint job installs the pin and asserts its version, bf4c596d; venv-python check first in status and the layout read, and named on a failed `--version`, 707e20e8/b3f949a1, with shebang-is-venv-python tests); suggestions taken as listed in the Implementation entry; `[vcs]` deferred to its own issue (host). Nightly: test_suite passes `REPOS_MANIFEST_TEST_PYTHON=$BG_WORKSPACE/.venv/bin/python3` to the workspace command only (BG_WORKSPACE is WS_MAIN in background_checks.sh), and the three suites use it alone and FAIL naming it and the install step; test_test_suite_check asserts it. Main checkout right after merge, before `make setup`: its `.venv/bin/repos-manifest` is the editable install of the removed `tools/` path, so `--version` fails and the adapter refuses naming `make install-repos-manifest`; local suites and the nightly FAIL with that fix named; the new pin file is newer than the old stamp, so `make setup` reinstalls (uninstalling the editable first). Nothing runs on merge automatically (merge_pr.sh calls no make). Suites run: test_repos_manifest_install 15/0, test_validate_workflow 32/0, test_test_suite_check 422/0. Cross-model: gemini complete; codex failed again (input 1.76M chars over its 1.05M limit; cross_model_review.sh has no pathspec option, so the diff without tools/ could not be given). Gemini's other points dropped: sort|head SIGPIPE (two short lines, not reachable), PATH-shebang parsing (pre-existing fallback), host_standing_rules:48 (kept as history by host decision).

### Findings
- [ ] (suggestion) `REPOS_MANIFEST_SRC_CHECK`: with `CDPATH` set (or SRC `-`), `cd` prints a path, `$src` gets two lines, the check passes and the recipe uninstalls the tool before `pip install -e` fails; use `CDPATH= cd -- ... >/dev/null` and anchor relative paths with `./` — `Makefile:227`
- [ ] (suggestion) change-log row for #675 says 1592 lines; the file is now 1599 — `docs/design.md:1545`
- [ ] (suggestion) no test checks the tracked `.agent/repos-manifest.version` is a bare version at or above `_RC_MANIFEST_MIN_VERSION` (CI runs only after merge) — `.agent/scripts/tests/test_repos_manifest_install.sh:40`
- [ ] (suggestion) `test_ros2_colcon.sh` takes `REPOS_MANIFEST_TEST_PYTHON` without the `-x` path check the other two suites apply; a bare name links `python3 -> python3` — `.agent/scripts/tests/test_ros2_colcon.sh:2420`

## Checkpoint
**When**: 2026-12-05 18:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: publish
**Decision**: publish
**Decided-by**: owner

Owner answered "Yes, publish (Recommended)" to the CI change (AGENTS.md Ask First): ce09d7ea and bf4c596d install repos-manifest at the pin in the Lint and adapter-contract jobs and delete the job that tested the copy. The round-2 suggestions (CDPATH in the REPOS_MANIFEST_SRC check, change-log line count, a test of the pin file against the floor, the executable check in test_ros2_colcon.sh) go to triage.

## Integrated Review
**Status**: complete
**When**: 2026-12-05 18:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #710 at `2b46b6d`
**Sources**: 2 (Local Review (Pre-Push) @ `0a0dd5d` (covers 2b46b6d via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or comments (no Copilot review requested). No check ran on the head (the workspace validate workflow does not run on pull requests). The round-1 pre-push entry's findings were all closed in the round-2 review. The four round-2 suggestions were checked against the code at the head; all four hold.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ 0a0dd5d) `REPOS_MANIFEST_SRC_CHECK` runs `cd -- "$REPOS_MANIFEST_SRC_PATH" && pwd -P` with CDPATH honoured: with CDPATH exported and a relative path it matches, `cd` prints the path, `$src` holds two lines, the check passes and the recipe uninstalls the tool before `pip install -e` fails (reproduced: `CDPATH=/home` gives a two-line value). Fix: `CDPATH= cd -- ... >/dev/null`, and prefix a relative path with `./` so `-` is not read as OLDPWD; add a test case with CDPATH set — `Makefile`
- [x] (suggestion, Local Review (Pre-Push) @ 0a0dd5d) the #675 change-log row records 1592 lines; `docs/design.md` is 1599 at the head. Fix: update the count (after any other design.md edit in this round) — `docs/design.md`
- [x] (suggestion, Local Review (Pre-Push) @ 0a0dd5d) no test reads the tracked `.agent/repos-manifest.version`: `test_repos_manifest_install.sh` writes its own `0.1.0`, and `test_validate_workflow.sh` checks only the workflow text, so a malformed pin (leading `v`, blank or extra line) or a pin below `_RC_MANIFEST_MIN_VERSION` would surface only after merge. Fix: assert the tracked file is one bare version line at or above the adapter's floor, and add the file to that test's hook-scope readers — `.agent/scripts/tests/test_repos_manifest_install.sh`
- [x] (suggestion, Local Review (Pre-Push) @ 0a0dd5d) `mr_pick_python` takes `REPOS_MANIFEST_TEST_PYTHON` without the `[ -x ]` path check that `test_register_project.sh` and `test_register_session_root.sh` apply; a bare name such as `python3` passes the import check and later `ln -s "$MR_PY"` makes a `python3 -> python3` link in the sandbox. Fix: require an executable path (`[ -x "$REPOS_MANIFEST_TEST_PYTHON" ]`) as the other two suites do — `.agent/scripts/tests/test_ros2_colcon.sh`

### False positives

## Checkpoint
**When**: 2026-12-05 18:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (four small valid findings)

## Implementation
**Status**: complete
**When**: 2026-12-05 18:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a566540ec6eb41b84, resume 1 of 3)

**PR**: #710 at `7ad37dc8`
**Addressed**: Integrated Review at `2b46b6d` (2026-12-05 18:24 -05:00)
**Commits**: 4dcfdfc3, 4f6023dc, 320f2e52, 7ad37dc8

### Actions
- [x] CDPATH in REPOS_MANIFEST_SRC's check — `Makefile`: 4dcfdfc3; a relative path is read as ./<path> with CDPATH empty and cd's output dropped. Tests: CDPATH exported with the same relative path present (taken from make's directory), present only under CDPATH (refused, nothing uninstalled, stamp kept), and `-` as a directory name.
- [x] the tracked pin — `test_repos_manifest_install.sh`: 4f6023dc; tracked, one bare version line, at or above the adapter's `_RC_MANIFEST_MIN_VERSION` (compared as the adapter does). Hook-scope readers now `Makefile .agent/repos-manifest.version .agent/project_types`, the pin a literal file prefix; suites_for_files selects the suite for the pin.
- [x] REPOS_MANIFEST_TEST_PYTHON an executable path — `test_ros2_colcon.sh`: 320f2e52; checked with `python3` as the value: the loud FAIL, then the skips.
- [x] change-log line count — `docs/design.md`: 7ad37dc8, done last; 1599 lines, and the row names where the suites find the tool.

### Suites (each on its own)
test_repos_manifest_install 21 passed, 0 failed; test_script_tests_hook_scope 479/0; test_ros2_colcon 1861 passed, 0 failed, 0 skipped (scratch venv .agent/scratchpad/rm-venv first on PATH); test_design_anchors 82/0; suites naming Makefile: test_checkpoint_269 43/0, test_project_integration_audit 286/0, test_run_script_tests 170/0, test_register_session_root 100/0, test_precommit_hook_path 19/0, test_register_project 450/0, test_skill_paths 298/0. The scratch venv and logs under .agent/scratchpad/ (git-ignored) are still there: removing them was denied in round 1.

## Local Review
**Status**: complete
**When**: 2026-12-05 18:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a77eac346cea05da7, resume 2 of 3)
**Verdict**: approved

**PR**: #710 at `418b6722`
**Depth**: Deep (reason: CI workflow change and governance files, 166 files)
**Must-fix**: 0 | **Suggestions**: 4

The four round-2 suggestions are resolved at the head: 4dcfdfc3 (relative SRC read as ./<path> with CDPATH empty and cd's output dropped; tests for CDPATH both ways and `-`), 4f6023dc (tracked pin: tracked, one bare line, at or above the adapter floor; hook-scope readers and literal prefix updated), 320f2e52 (`[ -x ]` on REPOS_MANIFEST_TEST_PYTHON), 7ad37dc8 (row count 1599 = `wc -l`; the added clause matches design.md's suite paragraph). Suites run: test_repos_manifest_install 21/0, test_script_tests_hook_scope 479/0. No PR reviews, comments or CI checks (fetch_pr_reviews). Cross-model: PR mode could not get the diff (GitHub 406, over 20,000 lines), so it ran in branch mode on the same head (418b6722): gemini complete; codex failed (input 1.76M chars over its 1.05M limit). Gemini points dropped: leading-zero release segments (packaging normalizes the version the tool prints), sort|head SIGPIPE (two short lines), $(strip) collapsing double spaces inside a path, a duplicate helper call, floor tests per verb (status path covered by the venv tests), host_standing_rules:48 (history by host decision).

### Findings
- [ ] (suggestion) the suites try the Python of a `repos-manifest` on PATH before the main checkout's venv, so with a pipx/user install on PATH they test that copy, not the one the adapter runs (and `REPOS_MANIFEST_SRC` work is bypassed); try the venv first (CI has no venv tool, so unchanged there) — `.agent/scripts/tests/test_ros2_colcon.sh:2430`, `test_register_project.sh:1293`, `test_register_session_root.sh:396`
- [ ] (suggestion) `REPOS_MANIFEST_SRC_CHECK` accepts any directory: a wrong one (no `pyproject.toml`) uninstalls the working tool and removes the stamp before `pip install -e` fails; check for `pyproject.toml` too — `Makefile:229`
- [ ] (suggestion) `register_project.sh --manifest --dry-run` checks only that the tool is executable, so after the merge and before `make setup` it reports success where the real run fails in the adapter's floor check and rolls back — `.agent/scripts/register_project.sh:1041`
- [ ] (suggestion) stale comment "written by THIS checkout's resolver" — `.agent/scripts/tests/test_register_project.sh:1646`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 18:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 1 of 3)
**Reviews-read**: none

**PR**: #710 at `7720f48`
**Sources**: 2 (Local Review @ `418b672` (covers 7720f48 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The PR has no reviews or comments, and no check ran on the head. Commits 4dcfdfc3, 4f6023dc, 320f2e52 and 7ad37dc8 fixed the previous round's four suggestions (the round-2 pre-push entry is now stale). I checked the newest Local Review's four suggestions against the code at the head, and all four hold.

### Findings
- [x] (suggestion, Local Review @ 418b672) The three suites look for a `repos-manifest` on PATH and use its Python before the main checkout's `.venv/bin/python3`. If a pipx or user-local install is on PATH, they test that copy instead of the one the adapter runs, and a `REPOS_MANIFEST_SRC` editable install in the venv is skipped. Fix: try the main venv's Python before the one found on PATH. CI is unaffected because it has no venv tool — `.agent/scripts/tests/test_ros2_colcon.sh`, `.agent/scripts/tests/test_register_project.sh`, `.agent/scripts/tests/test_register_session_root.sh`
- [x] (suggestion, Local Review @ 418b672) `REPOS_MANIFEST_SRC_CHECK` accepts any directory that `cd` can enter. If the directory is wrong, the recipe removes the stamp and uninstalls the working tool, and only then does `pip install -e` fail. Fix: also require `$src/pyproject.toml` before anything is uninstalled, and add a test case for it — `Makefile`
- [x] (suggestion, Local Review @ 418b672) `register_project.sh --manifest --dry-run` checks only that `$TOOL_BIN` is executable (line ~1041), not the adapter's version floor. After merge and before `make setup`, the dry run reports success while the real run fails at the floor check and rolls back. Fix: run the same version-floor check, reusing the adapter's check rather than a second copy — `.agent/scripts/register_project.sh`
- [x] (suggestion, Local Review @ 418b672) The comment "written by THIS checkout's resolver (MR_PY, found above)" is stale, because the resolver is no longer in this checkout. Fix: say "by the installed resolver (MR_PY, found above)" — `.agent/scripts/tests/test_register_project.sh`

### False positives

## Checkpoint
**When**: 2026-12-05 18:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (four valid findings, all small)

## Implementation
**Status**: complete
**When**: 2026-12-05 18:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a566540ec6eb41b84, resume 2 of 3)

**PR**: #710 at `f1c6fa7f`
**Addressed**: Integrated Review at `7720f48` (2026-12-05 18:43 -05:00)
**Commits**: 9fbcb0d2, 330d84a1, 323ec8b0, f1c6fa7f

### Actions
- [x] main venv's Python before a repos-manifest on PATH — the three suites: 9fbcb0d2 (candidate order and comments).
- [x] REPOS_MANIFEST_SRC needs a pyproject.toml — `Makefile`: 323ec8b0; refused before anything is uninstalled, stamp kept; test added, the other SRC cases now make a stand-in pyproject.toml.
- [x] `register_project.sh --manifest` dry run checks the version floor — f1c6fa7f: the ros2_colcon adapter defines `registration_manifest_tool_check` (its `_rc_check_resolver`); register_project.sh sources the type's adapter.sh in a subshell and calls it when the type defines it, so no second copy and the script still names no type. Test: a 0.0.9 tool refused in the real run and the dry run (no line, no root, tool not run), a 0.1.0 tool passes the dry run. script_reference.md and design.md say so; change-log row 1600 lines.
- [x] stale comment — `test_register_project.sh`: 330d84a1.

### Suites (each on its own)
test_ros2_colcon 1861 passed, 0 failed, 0 skipped; test_register_project 453/0; test_register_session_root 100/0; test_repos_manifest_install 22/0; test_adapter 267/0; test_background_checks 308/0; test_fresh_clone_no_project 26/0; test_project_file 895/0; test_project_integration_audit 286/0; test_project_registry 423/0; test_script_tests_hook_scope 479/0; test_skill_paths 298/0; test_validate_workspace_stale 126/0; test_design_anchors 82/0; test_worktree_create exit 0 (no summary line). The scratch venv under .agent/scratchpad/ (git-ignored) is still there; its removal was denied in round 1.

## Local Review
**Status**: complete
**When**: 2026-12-05 19:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a77eac346cea05da7, resume 3 of 3)
**Verdict**: approved

**PR**: #710 at `f5e961c1`
**Depth**: Deep (reason: CI workflow change and governance files, 166 files)
**Must-fix**: 0 | **Suggestions**: 3

The four previous suggestions are resolved at the head: 9fbcb0d2 (main venv Python before a PATH copy, all three suites), 323ec8b0 (`REPOS_MANIFEST_SRC` needs a `pyproject.toml` before anything is uninstalled; test added), f1c6fa7f (`register_project.sh --manifest` runs the type's `registration_manifest_tool_check`, the adapter's `_rc_check_resolver`, in a subshell, a dry run too; tests for 0.0.9 refused both ways and the floor passing), 330d84a1 (comment). Suites run: test_repos_manifest_install 22/0, test_register_project 453/0, test_adapter 267/0. Cross-model: branch mode on the same head (GitHub refuses the PR diff, over 20,000 lines): gemini complete; codex failed (input 1.78M chars over its 1.05M limit). Gemini's must-fix (a `<type>` argument with `../` makes the dry run source an `adapter.sh` outside `.agent/project_types`) is taken as a suggestion: TYPE was already unvalidated (line 834 tests and a real run's setup sources the same path), and the path is named by the user running the command, with that user's rights, so no boundary is crossed. Dropped: leading-zero release segments (the tool prints a canonical version), `host_standing_rules.md:48` (history by host decision), a directory at the tool path (exit 126 is still refused).

### Findings
- [ ] (suggestion) validate `<type>` as a plain name (`^[A-Za-z0-9_][A-Za-z0-9_-]*$`) before any `.agent/project_types/$TYPE/...` path is read or sourced; the new floor check sources the type's `adapter.sh` on a dry run too — `.agent/scripts/register_project.sh:819`
- [ ] (suggestion) a failing `--version` drops the tool's stderr, so an import or syntax error in a `REPOS_MANIFEST_SRC` checkout shows only "did not print its version" and the advice to reinstall the pin; keep its first stderr line in the message — `.agent/project_types/ros2_colcon/adapter.sh:1879`
- [ ] (suggestion) `$(strip ...)` also collapses runs of blanks inside `REPOS_MANIFEST_SRC`, so a path with two spaces in a row is refused; strip only for the emptiness test and trim ends in the shell — `Makefile:228`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 19:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 2 of 3)
**Reviews-read**: none

**PR**: #710 at `026a6a4`
**Sources**: 2 (Local Review @ `f5e961c` (covers 026a6a4 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The PR has no reviews or comments, and no check ran on the head. The earlier local entries (0a0dd5d, 418b672) are stale. I checked the newest Local Review's three suggestions against the head, and all three hold. Gemini rated finding 1 must-fix, and the reviewer downgraded it. I agree with the downgrade. The type comes from the operator's own command line, and that operator can already run any file, so no privilege boundary is crossed. The fix is still cheap, and it closes a path this PR widened: on a dry run, `adapter.sh` is now sourced from a path built from that argument.

### Findings
- [x] (suggestion, Local Review @ f5e961c; Gemini rated it must-fix, the reviewer downgraded it) `TYPE="$TYPE_ARG"` takes the argument as given. The files `.agent/project_types/$TYPE/adapter.sh` (existence check at 834, `source` at ~1052, new in this PR and run on dry runs too) and `registration_refused` are then read from a path built from it. A value such as `../x` reaches outside `project_types`. Fix: after the type is chosen, refuse a `TYPE` that does not match `^[A-Za-z0-9_][A-Za-z0-9_-]*$`, and add a test with a `../` type — `.agent/scripts/register_project.sh`
- [x] (suggestion, Local Review @ f5e961c) `_rc_check_resolver` runs `"$bin" --version 2>/dev/null`. An import or syntax error in a `REPOS_MANIFEST_SRC` checkout therefore shows only "did not print its version" and the advice to reinstall the pin. Fix: capture stderr and put its first line, or its last line (where a traceback names the error), into `_RC_RESOLVER_WHY`, and add a test with a tool that fails on stderr — `.agent/project_types/ros2_colcon/adapter.sh`
- [x] (suggestion, Local Review @ f5e961c) `$(strip $(value REPOS_MANIFEST_SRC))` also collapses runs of blanks inside the value. I reproduced this: `' a  b '` becomes `[a b]`. A path with two spaces in a row is refused, which contradicts the Makefile comment that a space "is taken as it is". Fix: use `$(strip ...)` only to test whether the value is empty, export the raw `$(value ...)`, and trim the ends in the recipe's shell. Add a test with a double-space path — `Makefile`

### False positives

## Checkpoint
**When**: 2026-12-05 19:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (three valid findings, all small)

## Implementation
**Status**: complete
**When**: 2026-12-05 19:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a566540ec6eb41b84, resume 3 of 3)

**PR**: #710 at `b54223db`
**Addressed**: Integrated Review at `026a6a4` (2026-12-05 19:09 -05:00)
**Commits**: 81f78f35, e0433c38, b54223db

### Actions
- [x] a type that is not a plain name — `register_project.sh`: 81f78f35; `^[A-Za-z0-9_][A-Za-z0-9_-]*$` checked once the type is chosen, before any path is built from it. Test: `../escape` (an adapter.sh outside project_types that marks being sourced) refused in the real run and the dry run, nothing sourced, no line.
- [x] the tool's stderr in a failed `--version` — `adapter.sh`: b54223db; stderr kept in a temp file, its last non-blank line (cut at 300 characters) named as "its last line on stderr". Test: a stub failing with a traceback ending in ModuleNotFoundError.
- [x] blanks inside REPOS_MANIFEST_SRC — `Makefile`: e0433c38; the raw $(value) is exported, the $(if)s strip it only to test for empty, the recipe's shell trims the ends (`#` escaped as `\#` in the Makefile). Test: a path with two blanks in a row, padded.

### Suites (each on its own)
test_ros2_colcon 1863 passed, 0 failed, 0 skipped; test_register_project 455/0; test_repos_manifest_install 23/0; test_register_session_root 100/0; test_adapter 267/0; test_background_checks 308/0; test_fresh_clone_no_project 26/0; test_project_file 895/0; test_project_integration_audit 286/0; test_project_registry 423/0; test_script_tests_hook_scope 479/0; test_skill_paths 298/0; test_validate_workspace_stale 126/0; test_checkpoint_269 43/0; test_run_script_tests 170/0; test_precommit_hook_path 19/0; test_worktree_create exit 0 (no summary line). The scratch venv under .agent/scratchpad/ (git-ignored) is still there; its removal was denied in round 1.

## Local Review
**Status**: complete
**When**: 2026-12-05 19:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #710 at `0dfdcaf0`
**Depth**: Deep (reason: CI workflow change and governance files; whole-diff classification for a fix round)
**Must-fix**: 1 | **Suggestions**: 2

The three previous suggestions are resolved at the head: 81f78f35 (type name checked before any path is built; `../escape` test, real run and dry run), b54223db (last non-blank stderr line in the failed `--version` message; traceback test), e0433c38 (raw `$(value)` exported, ends trimmed in the shell; double-blank test). But e0433c38 regressed the blank-only case (must-fix below). Checks run: shellcheck --severity=warning on the changed shell files, clean; test_repos_manifest_install 23/0; test_register_project 455/0 (adversarial agent). Cross-model: branch mode on the same head (GitHub refuses the PR diff, over 20,000 lines): gemini complete; codex failed (input 1.79M chars over its 1.05M limit). Gemini's must-fix reproduced with a stand-alone Makefile: `$(if)` strips its condition text before expanding it, so a value of only blanks from the environment is "set". Dropped as in earlier rounds: leading-zero release segments, `sort -V | head` SIGPIPE, a directory at the tool path, `host_standing_rules.md:48`; also dropped: the `../escape` test not using `--manifest` (the refusal fires before any type path is used, which the test asserts), and a stricter `REPOS_MANIFEST_SRC` check than `pyproject.toml` (the agreed fix from round 1).

### Findings
- [x] (must-fix) `REPOS_MANIFEST_SRC` of only blanks from the environment (`REPOS_MANIFEST_SRC="   " make install-repos-manifest`) now counts as set: `$(if)` strips the condition's text, not its expanded value, so the comment "The $(if)s below strip it to test for empty" is wrong. The check trims it to empty, `src=./` resolves to the make cwd, and the run refuses with "has no pyproject.toml" instead of installing the pin; under `make -f <ws>/Makefile` from a directory holding a `pyproject.toml`, it uninstalls repos-manifest and installs that directory editable. Fix: `REPOS_MANIFEST_SRC_SET := $(strip $(REPOS_MANIFEST_SRC_PATH))` used in every `$(if)` (export stays raw), and a test with a blank-only value in the environment — `Makefile:230-236`
- [x] (suggestion) the pinned path uninstalls repos-manifest before `pip install git+...@v<pin>`; a pin bump pulled while offline (or GitHub down) leaves the venv with no tool, where it had a working one. Uninstall only on the `REPOS_MANIFEST_SRC` path, or after a failed install, or say in the recipe comment why the order is kept — `Makefile:236`
- [x] (suggestion) validate.yml has no pull_request trigger (predates this PR), so the new pinned-install CI steps first run after merge; run workflow_dispatch on `feature/issue-675` before merging — `.github/workflows/validate.yml` (deferred: no CI change in this PR (CI changes need the owner's yes); the host runs validate.yml on feature/issue-675 by workflow_dispatch before the merge question. Decided-by: host, owner may veto)

## Implementation
**Status**: complete
**When**: 2026-12-05 19:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #710 at `9eb7229c`
**Addressed**: Local Review at `0dfdcaf0` (2026-12-05 19:34 -05:00)
**Commits**: 500ca755, 9eb7229c

### Actions
- [x] (must-fix) a REPOS_MANIFEST_SRC of blanks alone counted as set: the $(if)s now test REPOS_MANIFEST_SRC_SET, a stripped copy; the exported value stays raw; comment fixed; tests with a blank-only value in the environment (failed before the fix) and on the command line (make already strips that one) — `Makefile:228-234` (500ca755)
- [x] (suggestion) pinned path now installs first: pip install of the pin runs before anything is removed; repos-manifest is uninstalled first only when it is an editable install whose source directory is gone (a python probe of direct_url.json), ros-manifest after the install; the comment says why; the REPOS_MANIFEST_SRC path is unchanged. Tests: order with a stale editable, order with none, a failed pin-bump install uninstalls nothing, a failing ros-manifest uninstall leaves no stamp. The suite drives the real recipe with a logging python3 stub, as its existing cases do (not make -n). The probe was also run by hand with a real python against fake dist-info: stale editable, stale with a %20 path -> uninstall; live editable and VCS install -> no uninstall. Decided-by: host, owner may veto — `Makefile:236-251` (9eb7229c)
- [x] (suggestion) no pull_request trigger in validate.yml — `.github/workflows/validate.yml` (deferred: no CI change in this PR; the host runs the workflow on feature/issue-675 by workflow_dispatch before the merge question. Decided-by: host, owner may veto)

### Checks
- test_repos_manifest_install.sh: 28 passed, 0 failed
- test_register_project.sh: 455 passed, 0 failed
- test_register_session_root.sh: 100 passed, 0 failed
- No manifest-tool files changed, so no pytest run.

### Notes
- Denied: an empirical pip probe in a scratch venv (editable replaced by a same-version install; failed install keeps the old one); the recipe relies on pip's documented replace-after-build and rollback instead.
- Denied: removing the scratch venv and sandbox at .agent/scratchpad/tmp.69todiUkau and .agent/scratchpad/tmp.U80up4bWRv (git-ignored); left for the host to remove.

## Local Review
**Status**: complete
**When**: 2026-12-05 19:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 1 of 3)
**Verdict**: approved

**PR**: #710 at `446b53e6`
**Depth**: Deep (reason: CI workflow change and governance files; whole-diff classification for a fix round)
**Must-fix**: 0 | **Suggestions**: 3

The previous entry's must-fix and two suggestions are resolved at the head. 500ca755: `REPOS_MANIFEST_SRC_SET`, a stripped copy, is now the test in every `$(if)`, and the exported value stays raw. 9eb7229c: the pinned install runs first, and ros-manifest is dropped after it. The CI suggestion was handled by the host with workflow_dispatch run 47588625717; it was still in progress at the time of this entry (Validate Documentation and Validate Adapter Contract passed, Lint still running).

On pip's behaviour, I read pip 26.3's resolver.py and `install_given_reqs` (read only, no install run):
- An installed copy is reinstalled when its version differs, or when it or the new candidate is editable. An editable install (as from tools/repos-manifest or `REPOS_MANIFEST_SRC`) and an older pin are therefore replaced.
- Building happens during resolution, before anything is uninstalled. The uninstall rolls back on an install error. An offline run fails while resolving the git URL, so nothing is removed.
- The assumption holds for every supported route. The exception is suggestion 1.

I ran the stale-editable probe, taken from make, against the main venv read only. That venv's editable install points to tools/repos-manifest, which still exists there, so the probe exits 1 (keep). That is correct.

Suites: test_repos_manifest_install passed 28 of 28.

Cross-model ran in branch mode on the same head. Gemini completed. Codex failed: its input was 1.79M characters against a limit of 1.05M. Gemini's other points were dropped:
- the probe missing a tools/ directory that git left behind: pip replaces an editable copy anyway, so the pre-uninstall is only belt and braces;
- a directory at the tool path: dropped as in earlier rounds.

### Findings
- [ ] (suggestion) A non-editable repos-manifest of the pin's own version from another source (`pip install ~/src/repos-manifest`, or a git install of main) is not replaced: pip says "already satisfied" and the recipe stamps it as the pin. Before 9eb7229c, the uninstall forced the pinned build. The comment "replaces the installed repos-manifest" overclaims. Either extend the probe to compare direct_url.json's `vcs_info.requested_revision` with `v<pin>` and add `--force-reinstall --no-deps` on a mismatch, or say in the comment that such a copy is kept — `Makefile:204-208,249`
- [ ] (suggestion) Make the probe robust and test it for real. `x.metadata["Name"]` warns on Python 3.14 for a dist-info without a Name, and will raise KeyError in a later Python; use `.get`. Run it with `python3 -I` so `PYTHONPATH` cannot shadow the venv. The suite's python3 stub never runs the probe, so add a hermetic case that runs the probe text from make with real python3 against a fake dist-info: stale editable, live editable, vcs, none — `Makefile:243`, `.agent/scripts/tests/test_repos_manifest_install.sh`
- [ ] (suggestion) The `REPOS_MANIFEST_SRC` path still removes the stamp and uninstalls repos-manifest before `pip install -e`. That install can fail: build isolation fetches setuptools from PyPI, and the checkout may be broken. The comment "a local install, no network to lose" is wrong. Install first there too; pip replaces any copy with an editable candidate — `Makefile:245-247`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 19:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 3 of 3)
**Reviews-read**: none

**PR**: #710 at `eec8684`
**Sources**: 2 (Local Review @ `446b53e` (covers eec8684 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

The PR has no reviews or comments. No check-run is on the head. The CI value comes from the `workflow_dispatch` run 47588625717 on the branch at 446b53e, which differs from the head only in bookkeeping files. At 19:48 it was in progress: Validate Documentation passed, Validate Adapter Contract passed (3m25s), and Lint (pre-commit) was still running. The earlier local entries (0a0dd5d, 418b672, f5e961c) are stale. I checked the newest Local Review's three suggestions against the head's Makefile, and all three hold.

### Findings
- [x] (suggestion, Local Review @ 446b53e) Since 9eb7229c the pin path installs without uninstalling first. Suppose a non-editable repos-manifest of the pin's version is installed from another source, such as a local `pip install <checkout>` or a git install of main. For a VCS URL of the same version, pip's resolver keeps that copy ("already satisfied"); it reinstalls only when the version differs or one side is editable. The recipe then touches the stamp as if the pin were installed, and the comment "replaces the installed repos-manifest" overclaims. Fix: have the probe also read `direct_url.json`, and when its `vcs_info.requested_revision` (or URL) is not `v<pin>` from the tool's repository, install with `--force-reinstall --no-deps`. Add a test case for it. Correcting the comment is the minimum — `Makefile`
- [x] (suggestion, Local Review @ 446b53e) The `REPOS_MANIFEST_STALE_EDITABLE` probe reads `x.metadata["Name"]`. Python 3.12+ warns when that key is missing, and a later Python raises KeyError there, so use `.get("Name")`. Also run the probe with `python3 -I`, so `PYTHONPATH` or a file in the cwd cannot shadow it. The suite's python3 stub exits 0 on every call, so the probe's own logic is never run. Fix: add a hermetic case that runs the probe text, taken from make, with a real python3 against fake dist-info directories: a stale editable, a live editable, a vcs install and none — `Makefile`, `.agent/scripts/tests/test_repos_manifest_install.sh`
- [x] (suggestion, Local Review @ 446b53e) The `REPOS_MANIFEST_SRC` path still removes the stamp and uninstalls repos-manifest before `pip install -e "$src"`. That install can fail: build isolation fetches its build backend from PyPI, and the checkout may be broken. When it fails, the venv is left with no tool, and the comment "a local install, no network to lose" is wrong. pip already reinstalls when the candidate is editable, so drop the uninstall and install first (dropping the old ros-manifest name after), as the pin path does. Add a test where `pip install -e` fails and the tool is kept — `Makefile`

### False positives

## Checkpoint
**When**: 2026-12-05 19:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (three valid findings in the install recipe)

## Implementation
**Status**: complete
**When**: 2026-12-05 19:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 1 of 3)

**PR**: #710 at `47c63cf7`
**Addressed**: Integrated Review at `eec8684` (2026-12-05 19:52 -05:00)
**Commits**: 302063c2, b3bbb843, 47c63cf7

### Actions
- [x] (suggestion) a copy of the pin's version from another source kept as "already satisfied": the probe (REPOS_MANIFEST_PROBE) now reads the installed version and direct_url.json against the tool's URL and v<pin> and prints stale, force or keep; force installs with --force-reinstall --no-deps; a failing probe stops the recipe before anything changes; comment corrected. Stub tests: force path, failing probe — `Makefile` (47c63cf7)
- [x] (suggestion) probe uses metadata.get("Name") and runs as python3 -I; the suite runs the probe, as make passes it, in a real python3 (a venv made --without-pip, fake dist-info written by the test, no pip install) with a nameless distribution and a json.py in make's directory that would shadow it without -I (checked: without -I the keep cases fail). Cases: stale editable (also %20), live editable, pinned tag (also .git URL), another revision, a fork, a local non-editable install, another version, none — `Makefile`, `.agent/scripts/tests/test_repos_manifest_install.sh` (b3bbb843, cases extended in 47c63cf7)
- [x] (suggestion) REPOS_MANIFEST_SRC path installs first: no uninstall of repos-manifest, ros-manifest dropped after the editable install; comment corrected (the install can need the network); test where pip install -e fails and nothing is uninstalled — `Makefile` (302063c2)

### Checks
- test_repos_manifest_install.sh: 41 passed, 0 failed
- test_register_project.sh: 455 passed, 0 failed
- test_register_session_root.sh: 100 passed, 0 failed
- No manifest-tool files changed, so no pytest run.

### Notes
- The scratch folders left by the last pass (.agent/scratchpad/tmp.69todiUkau, .agent/scratchpad/tmp.U80up4bWRv, git-ignored) are still there; their removal was denied then and is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-05 20:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 2 of 3)
**Verdict**: approved

**PR**: #710 at `491b23dd`
**Depth**: Deep (reason: CI workflow change and governance files; whole-diff classification for a fix round)
**Must-fix**: 0 | **Suggestions**: 3

The previous entry's three suggestions are resolved at the head:
- 302063c2: the `REPOS_MANIFEST_SRC` install now runs first, with no uninstall before it.
- b3bbb843: the probe runs as `python3 -I`, reads Name with `.get`, and is tested with a real python.
- 47c63cf7: `REPOS_MANIFEST_PROBE` answers stale, force or keep from direct_url.json against `v<pin>`.

The probe matches what pip writes, checked in pip 26.3's source (read only):
- `direct_url_from_link` drops the `git+` prefix and the `@rev`, so a pinned install records `url` https://github.com/rolker/repos-manifest with `requested_revision` v0.1.0.
- The resolver reinstalls an installed copy whose version differs, or when it or the new candidate is editable; for a same-version non-editable copy it reports "already satisfied".
- So "force" is needed exactly where the probe gives it, and the editable `REPOS_MANIFEST_SRC` install needs no prior uninstall.
- `install_given_reqs` rolls back on a failed install.
- Quoting inside `sh -c '...'` is sound: the probe text holds no `'`, `$`, backtick or `#`, and the real-python cases run the text from make.

Suites: test_repos_manifest_install passed 41 of 41. Branch CI run 47588625717 on 446b53e passed all three jobs, as the host reported.

Cross-model ran in branch mode on the same head. Gemini completed with "approve with suggestions". Codex failed: its input was 1.80M characters against a limit of 1.05M.

Dropped as in earlier rounds: leading zeros in version segments, a directory at the tool path, and the `../escape` test not using `--manifest`. Also dropped: a relative `REPOS_MANIFEST_TEST_PYTHON`, because the nightly check passes an absolute path.

### Findings
- [ ] (suggestion) The probe compares versions as strings (`d[0].version != rev[1:]`). A pin written `0.1` against an installed `0.1.0` from another source gives "keep", pip then says "already satisfied", and the copy gets stamped. Either compare normalized versions or require three-part pins in the pin test. Also, on Python 3.10 `x.metadata` is None for a dist-info without METADATA, so `.get` raises and every run stops; guard it with `(x.metadata or {})` — `Makefile:255`
- [ ] (suggestion) The force path uses `--force-reinstall --no-deps`. If the copy from another source had been installed without its dependencies, they stay missing and the stamp is still written. Drop `--no-deps`, or let pip check dependencies after the install — `Makefile:264`
- [ ] (suggestion) The `--manifest` tool check sources the type's `adapter.sh` without the documented contract variables `WORKSPACE_ROOT` and `ADAPTER_TYPE_DIR`, under `set -u`. Today's adapters do not read them at source time, but one that did would fail as "could not be read". Set both inside the subshell — `.agent/scripts/register_project.sh:1059`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 20:12 -0500
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #710 at `f7f6fcb`
**Sources**: 2 (Local Review @ `491b23d` (covers f7f6fcb via bookkeeping), CI rollup: workflow_dispatch run 47590387007 on 491b23d)
**Cross-source confirmations**: 0
**CI**: pending

No GitHub reviews or comments (no Copilot, by design). No check-runs on the head itself; run 47590387007 on 491b23d had Validate Documentation and Validate Adapter Contract passed and Lint (pre-commit) still running at triage time. Earlier run 47588625717 on 446b53e passed all three jobs. All three findings are valid, all suggestions, none must-fix; the likelihood notes are for the host's fix-now-or-follow-up call.

### Findings
- [x] (suggestion, Local Review @ 491b23d) The probe compares versions as text (`d[0].version != rev[1:]`): a pin of `0.1` against an installed `0.1.0` from another source gives "keep", pip says "already satisfied", and the copy is stamped. Likelihood: very low. The pin file holds `0.1.0` and the tag is `v0.1.0`; it needs a pin written in a form other than the tool's own version string (a tag like `v0.2` on a tool whose pyproject says `0.2.0`) and a copy from another source at that version in the workspace venv. Cheap fix: have the pin test require a three-part `X.Y.Z` pin — `Makefile:255`
- [x] (suggestion, Local Review @ 491b23d) The force path's `--force-reinstall --no-deps` can leave missing dependencies with the stamp written. Likelihood: none today, very low later. The tool's only runtime dependency is PyYAML, which pre-commit and yamllint (requirements.txt, installed by the setup-dev prerequisite) already bring into the venv. It would take a future pin that adds a dependency, plus a copy of that version installed from another source without its dependencies (`pip install --no-deps`). Fix: run `pip check` after the force install, or drop `--no-deps` — `Makefile:264`
- [x] (suggestion, Local Review @ 491b23d) The `--manifest` tool check sources the type's `adapter.sh` under `set -u` without `WORKSPACE_ROOT` and `ADAPTER_TYPE_DIR`. Likelihood: none today. Neither adapter reads them at source time, and `registration_manifest_tool_check` → `_rc_check_resolver` uses neither (checked). A future adapter that reads them at source time would be refused with a misleading "could not be read". Fix: set both inside the subshell — `.agent/scripts/register_project.sh:1059`

### False positives
- (Local Review @ 491b23d) "On Python 3.10 `x.metadata` is None for a dist-info without METADATA, so `.get` raises." The probe uses the stdlib `importlib.metadata`, not the importlib_metadata backport. In CPython 3.10, `metadata` parses `read_text(...) or ...` with `email.message_from_string`, and that accepts None (StringIO(None) is empty), so the result is an empty Message whose `.get("Name")` is None, which the probe's `or ""` handles. On 3.14 here, a bare `broken-1.0.dist-info` gave an empty `_adapters.Message` (tested). 3.10 was reasoned from its source, not run: no 3.10 on this machine.

## Checkpoint
**When**: 2026-12-05 20:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (three valid, unlikely findings; each is a small fix, so fixed now rather than deferred, per the Quality Standard)

## Implementation
**Status**: complete
**When**: 2026-12-05 20:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 2 of 3)

**PR**: #710 at `972c7b17`
**Addressed**: Integrated Review at `f7f6fcb` (2026-12-05 20:12 -0500)
**Commits**: 2c25c728, f25bd54c, 972c7b17

### Actions
- [x] (suggestion) the probe compares versions as text: the pin test now requires a three-part X.Y.Z pin, and the Makefile comment says why — `.agent/scripts/tests/test_repos_manifest_install.sh`, `Makefile` (f25bd54c)
- [x] (suggestion) the force path's --no-deps could leave a dependency missing: dropped --no-deps (the simpler of the two fixes), so pip resolves and installs dependencies; the test asserts the exact install line, --force-reinstall without --no-deps — `Makefile` (972c7b17)
- [x] (suggestion) the --manifest tool check now sets WORKSPACE_ROOT and ADAPTER_TYPE_DIR in the subshell, as the adapter dispatcher does, before sourcing adapter.sh; a test appends a source-time read of both to the sandbox adapter and checks the values (it fails without the fix) — `.agent/scripts/register_project.sh` (2c25c728)

### Checks
- test_repos_manifest_install.sh: 41 passed, 0 failed
- test_register_project.sh: 456 passed, 0 failed
- test_adapter.sh: 267 passed, 0 failed
- test_register_session_root.sh: 100 passed, 0 failed
- test_fresh_clone_no_project.sh: 26 passed, 0 failed
- test_project_integration_audit.sh: 286 passed, 0 failed
- test_project_registry.sh: 423 passed, 0 failed
- test_validate_workspace_stale.sh: 126 passed, 0 failed
- test_script_tests_hook_scope.sh: 479 passed, 0 failed
- test_worktree_create.sh: FAIL: 0 (exit 0)
- test_project_file.sh: 895 passed, 0 failed
- test_skill_paths.sh: 298 passed, 0 failed
- No manifest-tool files changed, so no pytest run.

## Local Review
**Status**: complete
**When**: 2026-12-05 20:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 3 of 3)
**Verdict**: approved

**PR**: #710 at `50f0ff73`
**Depth**: Deep (reason: CI workflow change and governance files; whole-diff classification for a fix round)
**Must-fix**: 0 | **Suggestions**: 2

The previous entry's suggestions are resolved at the head:
- f25bd54c: the pin test requires X.Y.Z, and the comment says the probe compares versions as text.
- 972c7b17: the force path no longer passes `--no-deps`.
- 2c25c728: `WORKSPACE_ROOT` and `ADAPTER_TYPE_DIR` are set before adapter.sh is sourced. A test reads both at source time.

The Python 3.10 `metadata` guard, the second half of the previous S1, was not addressed. It is carried below.

Checks:
- Suites: test_repos_manifest_install passed 41 of 41, test_register_project 456 of 456.
- shellcheck --severity=warning on the changed shell files: clean.
- Branch CI run 47590387007 on 491b23dd passed all three jobs, as the host reported.
- The Claude adversarial pass for this delta was the lead's own read of the three commits, since they are small; no separate subagent was dispatched.

Cross-model ran in branch mode on the same head. Gemini completed and found no must-fix. Codex failed: its input was 1.80M characters against a limit of 1.05M.

Gemini points dropped, as in earlier rounds: leading zeros in version segments, the `pyproject.toml` check, host_standing_rules.md:48, and the temp file left on a signal. Also dropped: a test failure message that names no diagnostics (nit).

### Findings
- [ ] (suggestion; low likelihood: a Python 3.10 venv holding a dist-info without METADATA, e.g. after an interrupted pip; it fails safe, because the probe stops the recipe before anything changes, but every run then fails until the venv is fixed by hand) `x.metadata` is None there, so `.get` raises AttributeError. Use `(x.metadata or {}).get("Name")`. CI and Ubuntu 22.04 use 3.10 — `Makefile:258`
- [ ] (suggestion; very low likelihood and impact: only the force case, a same-version copy from another source) `--force-reinstall` without `--no-deps` makes pip treat every dependency as not installed (factory.py `_get_installed_candidate`), so PyYAML is reinstalled at its newest version from the index. That is harmless today, because requirements.txt does not pin PyYAML. If that changes, add `--no-deps` back and follow it with a plain install to fill in missing dependencies — `Makefile:267`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 20:38 -0500
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 1 of 3)
**Reviews-read**: none

**PR**: #710 at `b5c5d63`
**Sources**: 2 (Local Review @ `50f0ff7` (covers b5c5d63 via bookkeeping), CI rollup: workflow_dispatch run 47592607211 on 50f0ff7)
**Cross-source confirmations**: 0
**CI**: pending

There are no GitHub reviews or comments, and no check runs on the head itself. Run 47592607211 (on 50f0ff7): Validate Documentation and Validate Adapter Contract passed, and Lint (pre-commit) was still in progress at triage time. Of the prior round's three findings, two were fixed in f25bd54c (three-part pin test) and 972c7b17 (`--no-deps` dropped); the third (register_project.sh adapter variables) was not re-raised by the new review.

### Findings
- [ ] (suggestion, Local Review @ 50f0ff7) `--force-reinstall` without `--no-deps` reinstalls PyYAML at the newest version on the index. Confirmed in pip: `factory.py` `_get_installed_candidate` returns None under `--force-reinstall`, so the installed version is ignored. Likelihood: very low. It needs the force case (a copy of the pin's version from another source), and the result is harmless today, because requirements.txt does not pin PyYAML and pre-commit/yamllint accept any 6.x. Either keep it as it is and note it, or use `--no-deps` followed by a plain install to fill in missing dependencies — `Makefile:267`

### False positives
- (Local Review @ 50f0ff7) "On Python 3.10, a dist-info without METADATA makes `x.metadata` None, so `.get` raises AttributeError" (`Makefile:258`). The CPython 3.10 source (Lib/importlib/metadata/__init__.py, branch 3.10, lines 598-612) shows `metadata` returning `_adapters.Message(email.message_from_string(text))`, where `text` is `read_text('METADATA') or read_text('PKG-INFO') or read_text('')`. `PathDistribution.read_text` suppresses FileNotFoundError/IsADirectoryError and returns None, so `text` is None. 3.10's `Parser.parsestr` is `self.parse(StringIO(text))`, and `StringIO(None)` is an empty buffer, so the result is an empty Message and `.get("Name")` is None, which the probe's `or ""` handles. Run here: `email.message_from_string(None)` gives an empty Message, and a bare `broken-1.0.dist-info` gives an empty Message from `importlib.metadata` on 3.14. I did not run 3.10 itself, but its source settles the question. A None `metadata` belongs to the third-party importlib_metadata backport, which the probe does not import (it runs `python3 -I` with the stdlib module). A `(x.metadata or {})` guard would do no harm but fixes nothing that can happen.

## Local Review
**Status**: complete
**When**: 2026-12-05 20:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #710 at `4beb09f`
**Depth**: Deep (reason: cold read, cross-model only: gemini, per handoff; 168 files, +1990 -35140. GitHub refuses the PR diff (over 20,000 lines), so the Gemini read ran in branch mode on feature/issue-675 at 4beb09f against origin/main)
**Must-fix**: 1 | **Suggestions**: 3

### Findings
- [x] (must-fix) `make install-repos-manifest` cannot repair a broken or missing `.venv/bin/repos-manifest` when the pinned tag from the tool's repository is already installed: the probe prints `keep`, pip reports "already satisfied" without rewriting the console script, and the stamp is written. After a workspace rename (`make repair` does not reinstall the tool) the script's shebang is dead, the adapter says to run `make install-repos-manifest`, and that does not fix it. Have the probe return `force` for an installed non-editable copy at the pin's version (or when the venv's console script is missing or its shebang is not the venv's Python), and consider reinstalling the tool from `make repair` — `Makefile` (REPOS_MANIFEST_PROBE, REPOS_MANIFEST_PIN_INSTALL, repair)
- [x] (suggestion) REPOS_MANIFEST_PROBE fails (loudly, stopping the recipe) on a corrupt `direct_url.json` or a dist-info without METADATA (Python 3.10), which blocks the reinstall that would heal it; guard `x.metadata`, `dir_info`/`vcs_info`, and fall back to `force` on a JSON error — `Makefile` (REPOS_MANIFEST_PROBE)
- [x] (suggestion) The version-floor refusal is tested only through `setup --manifest`; sync, setup-distro, status/validate and build call `_rc_check_resolver` too with no test of an under-floor tool — `.agent/scripts/tests/test_ros2_colcon.sh` (test_tool_version_floor)
- [x] (suggestion) The manifest-work standing rule still defines manifest work as "the tool at `tools/repos-manifest`", which this PR removes — `.agent/knowledge/host_standing_rules.md:48` (deferred: no change: the line is history (an ended rule), as decided at the plan. Decided-by: host, owner may veto)

## Implementation
**Status**: complete
**When**: 2026-12-05 20:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 3 of 3)

**PR**: #710 at `8bb6f22c`
**Addressed**: Local Review at `4beb09f` (2026-12-05 20:46 -05:00)
**Commits**: eb95aaab, 817238fb, 8bb6f22c

### Actions
- [x] (must-fix) install-repos-manifest could not repair a missing or dead .venv/bin/repos-manifest at the pin: the probe answers force when the command is missing or its Python (the #! line's, or the one pip's #!/bin/sh wrapper execs) is not beside the venv's; make repair reruns the pinned install (make -W on the pin). Tests: real-python probe cases (missing command, stale #! line, wrapper to the venv's Python, wrapper to a gone Python, none installed with no command); make -n repair shows the install after the dev tools (fails without the -W line). Decided-by: host, owner may veto — `Makefile` (eb95aaab)
- [x] (suggestion) a probe that cannot read the installed copy now answers force: metadata, dir_info and vcs_info guarded against None, and a failing probe makes the recipe say so and reinstall. Tests: stub (failing probe → --force-reinstall, stamp written), real python (corrupt direct_url.json, a list, dir_info null on the pinned tag → keep, vcs_info null, a dist-info with no METADATA beside the pinned tag → keep). Decided-by: host, owner may veto — `Makefile` (817238fb)
- [x] (suggestion) table-driven under-floor test for sync, setup --distro (set up and new), validate and build: each fails naming version, floor and install step, and runs neither the tool's verb nor its status — `.agent/scripts/tests/test_ros2_colcon.sh` (8bb6f22c)
- [x] (suggestion) host_standing_rules.md:48 — `.agent/knowledge/host_standing_rules.md:48` (deferred: no change, the line is history (an ended rule), as decided at the plan. Decided-by: host, owner may veto)

### Checks
- test_repos_manifest_install.sh: 52 passed, 0 failed
- test_precommit_hook_path.sh: 19 passed, 0 failed
- test_ros2_colcon.sh: 1878 passed, 0 failed, 0 skipped
- test_register_project.sh: 456 passed, 0 failed
- test_register_session_root.sh: 100 passed, 0 failed
- No manifest-tool files changed, so no pytest run.

### Notes
- Scratch folders left in this worktree's .agent/scratchpad/ (git-ignored): tmp.69todiUkau and tmp.U80up4bWRv (removal denied in round 5), and tmp.eMMfTbzTgy (a make -n sandbox from this round); left for the host to remove.

## Local Review
**Status**: complete
**When**: 2026-12-05 21:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #710 at `0d6b266`
**Depth**: Deep (reason: 168 files, +2127 -35142, Makefile and adapter; fix-round re-review of eb95aaab, 817238fb, 8bb6f22c, classified on the whole diff)
**Must-fix**: 1 | **Suggestions**: 3

Re-review after the fix pass for the cold read's must-fix. GitHub refuses the PR diff, so the cross-model read ran in branch mode on feature/issue-675 at 0d6b266 against origin/main (the PR head). Gemini completed. Codex was not run: it fails on its input limit for this diff (1.80M characters against 1.05M), recorded as failed for that reason. The Claude adversarial pass was the lead's own read of the three fix commits.

Checks run here: test_repos_manifest_install.sh 52 passed, 0 failed; test_ros2_colcon.sh 1878 passed, 0 failed, 0 skipped (the new every-entry-point floor test included); shellcheck --severity=warning on both changed test files clean; pip's distlib `_build_shebang` read to confirm the `#!/bin/sh` wrapper shape the probe parses.

The probe changes (command missing or another Python → force; unreadable install → force) and `make repair`'s rerun are correct as far as they reach. The must-fix is that the probe is reached only when the stamp rebuilds.

Dropped: host_standing_rules.md:48 (deferred at the plan, decided), line 44's project-names wording, and a test failure message without diagnostics (nit), as in earlier rounds.

### Findings
- [x] (must-fix; likelihood low to moderate in real use: a renamed or moved workspace (the venv's python3 symlink still works, so the adapter does not take the "make the venv again" branch) or a deleted `.venv/bin/repos-manifest`) The adapter's way out for a missing or failing tool is still `run: make install-repos-manifest`, and that is a no-op whenever `.make/repos-manifest.done` is newer than the pin and setup-dev.done (a rename keeps mtimes): the new probe never runs. The suite's own "unchanged pin: the stamp is up to date, pip is not called" case shows it. Only `make repair` (-W on the pin) reaches the probe. Either make `install-repos-manifest` always run the pin recipe (the probe already makes the plain case right, at the cost of a pip/git check each run), or have `_rc_check_resolver`'s fix text name a step that does rebuild (`make repair`, or `make -W .agent/repos-manifest.version install-repos-manifest`); add a test that a missing command with an up-to-date stamp is reinstalled by the step the adapter names — `Makefile:121`, `.agent/project_types/ros2_colcon/adapter.sh:1874`
- [x] (suggestion; very low likelihood: the command's #! names a Python inside the venv's bin that is gone, e.g. python3.10 after a system Python upgrade, where the venv is broken anyway and the adapter already says to remake it) `ok` checks only that the #! interpreter's directory is the venv's bin, not that the interpreter exists and is executable; add `os.access(i[0], os.X_OK)` — `Makefile` (REPOS_MANIFEST_PROBE)
- [x] (suggestion; certain, trivial) The fix round's four added lines in `repair` moved `user-tier-install:` to Makefile line 178; docs/design.md still says line 174 — `docs/design.md:679`
- [x] (suggestion; low likelihood: only a dev machine where the main checkout's venv lacks the tool and the repos-manifest on PATH lives in a venv whose path is long or has a space) The test suites' `_onpath` shebang read takes line 1 only, so pip's `#!/bin/sh` wrapper yields `/bin/sh` and the suite fails hard instead of finding the Python — `.agent/scripts/tests/test_ros2_colcon.sh:2436` (same in test_register_project.sh and test_register_session_root.sh)

## Implementation
**Status**: complete
**When**: 2026-12-05 21:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #710 at `2de90dc`
**Addressed**: Local Review at `0d6b266` (2026-12-05 21:09 -05:00)
**Commits**: c35c26d, a9d8059, 7818b76, 2de90dc

### Actions
- [x] must-fix: `make install-repos-manifest` always runs the pinned install (FORCE on the stamp when it is a goal), so the step the adapter names repairs a missing or broken command; the probe decides keep, force or stale; `make setup` still goes by the stamp. Tests: over a current stamp it probes and reinstalls with --force-reinstall (stub probe answers force), and runs a plain install when the probe answers keep; the stamp target alone (setup's route) still calls no pip — `Makefile:121`, `.agent/scripts/tests/test_repos_manifest_install.sh`
- [x] suggestion: the probe also requires the command's interpreter to exist and be executable (`os.access(..., os.X_OK)`); real-python probe case for a #! naming a gone python3.0 in the venv's bin answers force — `Makefile` (REPOS_MANIFEST_PROBE)
- [x] suggestion: docs/design.md's `user-tier-install` citation is now Makefile line 182 (line 100 for `setup` still right); the Registry and adapters text and the #675 change-log row say `make install-repos-manifest` always runs; line count unchanged at 1600 — `docs/design.md:679`
- [x] suggestion: the three suites' PATH shebang read follows pip's #!/bin/sh wrapper to the Python its second line execs; no suite test added (the read is inline ahead of the main-checkout venv candidate, so not cheap to drive), checked by hand on a wrapper, a plain #!, an env #! and a file with no newline — `.agent/scripts/tests/test_ros2_colcon.sh:2436`, `test_register_project.sh`, `test_register_session_root.sh`

### Suites
- test_repos_manifest_install.sh: 55 passed, 0 failed
- test_ros2_colcon.sh: Results: 1878 passed, 0 failed, 0 skipped
- test_register_project.sh: 456 passed, 0 failed
- test_register_session_root.sh: 100 passed, 0 failed
- manifest pytest suite: not run, no file under tools/repos-manifest/ changed

## Local Review
**Status**: complete
**When**: 2026-12-05 21:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 1 of 3)
**Verdict**: approved

**PR**: #710 at `87cc2ce`
**Depth**: Deep (reason: 168 files, Makefile and adapter; fix-round re-review of c35c26d9, a9d80596, 7818b761, 2de90dc7, classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 2

The previous must-fix is fixed. `make install-repos-manifest` now always runs the pinned install (FORCE on the stamp when it is among the make goals), so the step the adapter names reaches the probe over a current stamp; `make setup` still goes by the stamp, and `make repair`'s -W sub-make is unaffected. The fixer's choice of FORCE over a -W sub-make is sound: it keeps the one recipe, the cost is a pip/git check on each explicit run (asked for by name), and an offline run fails loudly while leaving the working tool in place (the install runs before anything is removed). The X_OK check and the design.md line refs (Makefile line 182 confirmed) are right.

Cross-model ran in branch mode on feature/issue-675 at 87cc2ce against origin/main (GitHub refuses the PR diff). Gemini completed. Codex was not run: it fails on its input limit for this diff (1.80M characters against 1.05M), recorded as failed for that reason. The Claude adversarial pass was the lead's own read of the four commits.

Checks run here: test_repos_manifest_install.sh 55 passed, 0 failed; test_ros2_colcon.sh 1878 passed, 0 failed, 0 skipped; test_register_project.sh 456 passed; test_register_session_root.sh 100 passed; shellcheck --severity=warning on the four changed test files clean; pip's distlib `enquote_executable` read (quotes only a path with a space).

Gemini points dropped: the SRC install removing the stamp before pip -e (a later `make setup` reinstalls, harmless), leading zeros in version segments and the copy-pasted test failure message (both dropped in earlier rounds).

### Findings
- [ ] (suggestion; low likelihood: a dev machine where the main checkout's venv lacks the tool and the repos-manifest on PATH lives in a venv whose Python path is over ~124 characters with no space; tests only) The suites' wrapper read matches only the quoted form `'''exec' "<python>"`, but distlib quotes the path only when it has a space; a long path without one is written unquoted, so the read still yields /bin/sh. Handle the unquoted form too (first word after `'''exec' `), and add `line2` to mr_pick_python's locals (it leaks a global). Also found by Gemini — `.agent/scripts/tests/test_ros2_colcon.sh:2440`, `test_register_project.sh:1330`, `test_register_session_root.sh:404`
- [ ] (suggestion; very low likelihood: `.venv/bin/repos-manifest` present but not executable, e.g. a manual chmod, with the pinned install intact) The probe checks the interpreter is executable but not the command itself, so it answers keep and pip leaves the mode as is; the adapter's `[ -x ]` check then still fails. Add `os.access(c, os.X_OK)` to `ok`. From Gemini — `Makefile` (REPOS_MANIFEST_PROBE)

## Integrated Review
**Status**: complete
**When**: 2026-12-05 21:31 -0500
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 2 of 3)
**Reviews-read**: none

**PR**: #710 at `28e16ca`
**Sources**: 2 (Local Review @ `87cc2ce` (covers 28e16ca via bookkeeping; it cites Gemini as a second reader), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

CI: the newest workflow_dispatch run of validate.yml on feature/issue-675 is 47592607211 on 50f0ff7 (completed, success), two code rounds behind the head. The head 28e16ca has run 47598338505 (Validate Documentation, Lint (pre-commit), Validate Adapter Contract), none of them concluded at triage time. There are no GitHub reviews or comments.

### Findings
- [x] (suggestion, Local Review @ 87cc2ce + Gemini) The test suites' wrapper read accepts only the quoted form `'''exec' "<python>"`. pip's distlib quotes the path only when it has a space (`enquote_executable`, scripts.py:73-74; the wrapper is written at :183), so a long path with no space is unquoted, and the read falls back to /bin/sh as the candidate. Also, `line2` is missing from `mr_pick_python`'s `local` line (test_ros2_colcon.sh:2416), so it leaks a global. Tests only: the Makefile probe parses the wrapper with `shlex.split` and handles both forms. Likelihood: low. It needs a dev machine where the main checkout's venv lacks the tool and the repos-manifest on PATH sits in a venv whose Python path is over ~127 characters with no space; the suite would then skip or pick the wrong Python, never touching production. Fix: take the first shell word after `'''exec' ` (quoted or not), and add `line2` to the locals — `.agent/scripts/tests/test_ros2_colcon.sh:2440`, `.agent/scripts/tests/test_register_project.sh:1330`, `.agent/scripts/tests/test_register_session_root.sh:404`
- [x] (suggestion, Local Review @ 87cc2ce + Gemini) The probe's `ok` checks that the command's interpreter is executable (`os.access(i[0], os.X_OK)`), but not `.venv/bin/repos-manifest` itself, so a non-executable command still gets "keep" and pip leaves its mode alone. The adapter's own `[ -x "$bin" ]` (ros2_colcon adapter.sh:1629) still refuses it, and `make install-repos-manifest` would not repair it. Likelihood: very low. It needs a manual chmod or a copy that drops modes, with the pinned install otherwise intact. Fix: add `os.access(c, os.X_OK)` to `ok` — `Makefile` (REPOS_MANIFEST_PROBE, line 275)

### False positives
- none

## Checkpoint
**When**: 2026-12-05 21:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (two valid, unlikely findings, each a line or two; fixed now per the Quality Standard)

## Implementation
**Status**: complete
**When**: 2026-12-05 21:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 1 of 3)

**PR**: #710 at `e76875e`
**Addressed**: Integrated Review at `28e16ca` (2026-12-05 21:31 -0500)
**Commits**: d291331, e76875e

### Actions
- [x] suggestion: the three suites' pip-wrapper read takes the first word after `'''exec' `, quoted (a path with a space) or not (a long path with none); `line2` added to mr_pick_python's locals. Checked by hand, running the block copied from test_register_session_root.sh and test_register_project.sh on a quoted wrapper, an unquoted one and a plain #!: each gave its Python — `.agent/scripts/tests/test_ros2_colcon.sh:2440`, `test_register_project.sh:1330`, `test_register_session_root.sh:404`
- [x] suggestion: the probe's `ok` also requires `os.access(c, os.X_OK)` on the command itself; new real-python probe case, a pinned tag whose command is mode 644, answers force (the other cases' commands are now written 755, as pip writes them) — `Makefile` (REPOS_MANIFEST_PROBE)

### Suites
- test_repos_manifest_install.sh: 56 passed, 0 failed
- test_ros2_colcon.sh: Results: 1878 passed, 0 failed, 0 skipped
- test_register_project.sh: 456 passed, 0 failed
- test_register_session_root.sh: 100 passed, 0 failed
- manifest pytest suite: not run, no file under tools/repos-manifest/ changed

## Local Review
**Status**: complete
**When**: 2026-12-05 21:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 2 of 3)
**Verdict**: approved

**PR**: #710 at `32412f6`
**Depth**: Deep (reason: 168 files, Makefile and adapter; fix-round re-review of d2913318 and e76875e1, classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 0

Both suggestions from the previous entry are fixed. The probe's `ok` now also requires `os.access(c, os.X_OK)`, with a noexec case and the other cases' commands written 755. The three suites' wrapper read takes the first word after `'''exec' `, with or without quotes, which matches distlib's `enquote_executable` (it quotes only a path with a space); `line2` is local in mr_pick_python. I compared the test_ros2_colcon.sh copy line by line with the other two: the same logic.

Cross-model ran in branch mode on feature/issue-675 at 32412f6 against origin/main (GitHub refuses the PR diff). Gemini failed: its quota was exhausted (RESOURCE_EXHAUSTED 429, "Individual quota reached", reset in about 43 minutes). Codex was not run: it fails on its input limit for this diff (1.80M characters against 1.05M). Both are recorded as failed. So this round has no cross-model read; the delta is two small commits answering this reviewer's own suggestions, and the Claude adversarial pass was the lead's read of them.

Checks run here: test_repos_manifest_install.sh 56 passed, 0 failed; test_ros2_colcon.sh 1878 passed, 0 failed, 0 skipped; test_register_project.sh 456 passed; test_register_session_root.sh 100 passed; shellcheck --severity=warning on the four test files clean.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-05 21:39 -0500
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (resume 3 of 3)
**Reviews-read**: none

**PR**: #710 at `dee2860`
**Sources**: 2 (Local Review @ `32412f6` (covers dee2860 via bookkeeping), CI rollup: workflow_dispatch run 47598734645 on 32412f6)
**Cross-source confirmations**: 0
**CI**: pending

The newest Local Review approves with no findings, and the `sources` helper lists no open local findings covering the head. That round had no cross-model read: Gemini failed on quota (429) and Codex on its input limit (1.80M characters against 1.05M). The last cross-model read was the Gemini cold read in the Local Review at 87cc2ce (committed in 663e31b9). Its findings were triaged in the previous Integrated Review and fixed since: d2913318 (the probe requires the command itself to be executable) and e76875e1 (the wrapper read takes the first word after `'''exec'`, quoted or not; `line2` is local). There are no GitHub reviews or comments.

CI: run 47598734645 on 32412f6 (the head's code; dee2860 adds only progress.md), still in progress at triage time. Validate Adapter Contract and Validate Documentation succeeded; Lint (pre-commit) was still running.

### Findings
- none

### False positives
- none

## Checkpoint
**When**: 2026-12-07 04:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: merge
**Decision**: merge
**Decided-by**: owner ("Merge (Recommended)": merge, run make setup in the main checkout, close #674, post the #398 logs)
