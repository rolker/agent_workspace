---
issue: 724
---

# Issue #724 — Install repos-manifest from PyPI (0.2.0) instead of the git tag

## Issue Review
**Status**: complete
**When**: 2026-12-08 13:50 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #724

### Scope Assessment

**Well-scoped?** Yes. One PR: pin, Makefile probe and install, two CI steps, one test file, text. The acceptance lines are checkable.
**Right repo?** Yes. Workspace infrastructure (Makefile, CI, `docs/design.md`).
**Serves**: "A safeguard has to earn its cost" (the keep/force probe must stop reinstalling a good copy) - `docs/design.md#rules`
**Design picture?** No change to how the parts fit. The tool is still installed into the shared venv at the pin; only its source changes. `docs/design.md` line 632 needs its "git tag until PyPI" clause reworded. Line 1557 is a dated history row (a record) and stays as written.
**Dependencies**: PyPI holds 0.2.0 (host-checked). rolker/repos-manifest#8 lists this as its last acceptance line.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | OK | Only the design.md line 632 clause changes; the history row at 1557 is left alone. |
| Verify before claiming | Action needed | The probe keeps a copy today only when `direct_url.json` names the git tag. A PyPI index install writes no `direct_url.json`, so the new "keep" rule must be written from what pip really writes for an index install (inspect a real install's dist-info), and tested against a real pip install, not only fabricated metadata. |
| Only what's needed | OK | The editable `REPOS_MANIFEST_SRC` path stays unchanged. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0016 (session roots and user tier) | No | The venv location is unchanged. |
| Others | No | No ADR governs how the tool is installed. |

### Consequences

- `.agent/scripts/tests/test_repos_manifest_install.sh` (544 lines) fakes the git-tag copy; it needs cases for a PyPI copy at the pin (kept), a PyPI copy at another version (forced), and a git-tag copy at the pin (forced, the migration).
- `REPOS_MANIFEST_URL` and the CI comment at validate.yml lines 54-56 ("the check fails when the tag...") go stale.
- Tests that run the install offline now need the network or a pip mirror; check how the test file isolates pip today.

### Recommendations

- Keep the migration test explicit: a git-tag copy (0.1.0 or 0.2.0) is replaced by the PyPI copy, and a second run is a no-op.
- Reword the validate.yml comment ("tag" to "release") with the two install steps, and drop `REPOS_MANIFEST_URL` if nothing else uses it.

### Actions
- [ ] The probe keeps a copy today only when `direct_url.json` names the git tag. A PyPI index install writes no `direct_url.json`, so the new "keep" rule must be written from what pip really writes for an index install (inspect a real install's dist-info), and tested against a real pip install, not only fabricated metadata.
- [ ] Keep the migration test explicit: a git-tag copy (0.1.0 or 0.2.0) is replaced by the PyPI copy, and a second run is a no-op.
- [ ] Reword the validate.yml comment ("tag" to "release") with the two install steps, and drop `REPOS_MANIFEST_URL` if nothing else uses it.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 13:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (issue-actions: the open action is implementation direction inside the issue's scope)
**After**: issue-actions
**Decision**: proceed

The one Action-needed row (derive the probe's keep rule from what pip records for an index install, tested against a real pip install, not fabricated metadata) is carried into the plan as a requirement. No scope change.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-724/plan.md` at `83decd24`

Pin to 0.2.0 and install `repos-manifest==<pin>` from PyPI in the Makefile and both CI jobs. The probe keeps a copy at the pin only when it has no `direct_url.json` (what a real PyPI install records, checked by a real pip install) and forces any copy with one (the git-tag migration). Tests get explicit PyPI/migration cases plus a real-pip section (skipped offline, failing under CI); design.md line 632 reworded.

## Plan Review
**Status**: complete
**When**: 2026-12-08 13:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #724 — Install repos-manifest from PyPI (0.2.0) instead of the git tag
**Plan**: `.agent/work-plans/issue-724/plan.md` at `83decd24`
**Branch**: `feature/issue-724`

Repository: rolker/agent_workspace

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: pin, Makefile probe and install, two CI steps, tests, text. |
| Issue alignment | Good | All four acceptance lines are covered (fresh install and no-reinstall in step 6a/b, git-tag migration in 6c, CI in step 4, text in step 7). The review-issue actions are carried: the keep rule comes from a real PyPI install's dist-info (no `direct_url.json`), real-pip tests are planned, the migration test is explicit, the CI comment is reworded and `REPOS_MANIFEST_URL` dropped. Serves: "Goal "Easy to use" (installing the tool by a plain release pin) and "Quality of the work" (a safeguard that does not reinstall a good copy); design section `docs/design.md#registry-and-adapters`" — both goals are sections under README.md#workspace-goals ("A safeguard has to earn its cost" is a line under Quality of the work), the anchor resolves. |
| File targeting | Needs work | `.agent/scripts/tests/test_validate_workflow.sh` is missing (finding 1); the Decision register row for ADR-0009 is missing (finding 2). |
| Consequences | Needs work | Same two items; the rest of the table holds (adapter floor 0.1.0 stays valid under a 0.2.0 pin; `make repair` reuses the pin install). |
| Principle alignment | Good | Verify before claiming: keep rule taken from a real install, checked here too (PyPI lists only 0.2.0; tags v0.1.0 and v0.2.0 exist on github, so case 6c is installable). Keep one current design: line 632 reworded, history row 1557 untouched. Prior art named (existing probe and harness reused; requirements.txt and `INSTALLER` parsing rejected with reasons). |
| ADR compliance | Good | ADR-0009: install stays a make target into the venv, tests use their own venvs. No other ADR triggered. CI change is Ask-First; the issue itself is the owner's request for it. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences / File targeting] must-fix** — `.agent/scripts/tests/test_validate_workflow.sh` pins the workflow's install line exactly: `EXPECTED_INSTALL='pip install "git+https://github.com/rolker/repos-manifest@v$(cat .agent/repos-manifest.version)"'` (line 61), and its mutation cases (about lines 270-281: commented-out install, install dropped from the Lint job alone, the old editable replacement) find that line by a `git\+https://github.com/rolker/repos-manifest` pattern. Step 4 changes both lines in `validate.yml`, so this suite fails, and once `EXPECTED_INSTALL` alone is updated, the mutations stop matching and their `expect_bad` cases test nothing or fail for the wrong reason. Add the file to Files to Change: new `EXPECTED_INSTALL` (`pip install "repos-manifest==$(cat .agent/repos-manifest.version)"`), mutation patterns rewritten to match the new line, and add the suite to step 8's touched suites (dispatched passes skip the suite hook, so otherwise it first fails in CI on main after the merge).
2. **[Consequences] medium** — `docs/design.md` line 1335, the Decision register row for ADR-0009 (current-state text, not history), says repos-manifest is installed "at the tag pinned in `.agent/repos-manifest.version`". It becomes untrue, and step 7's grep for "git tag"/"not on PyPI" does not hit "the tag pinned". Reword it (for example "at the version pinned in ..., from PyPI") and name Decision register in the change-log row's Section column. Makefile lines 259 and 263 ("the pinned tag") sit in the probe's doc comment, which step 3 already rewrites; a grep for "tag" over the Makefile, validate.yml, the two test files and design.md (current-state rows) catches all of them.
3. **[Principle alignment: Test what breaks / cost] low** — The real-pip section turns a suite whose header says "Hermetic: mktemp -d sandboxes only" and "no pip, no network" into one that creates real venvs and downloads from PyPI and github on every run, including through the `validate-script-tests` hook whenever the Makefile or `.agent/` changes. Rewrite the header (and line 35-36, "the real install of the pinned tag is checked in CI") to say so, and gate the section on a short reachability check (for example a bounded `curl` or `pip download --timeout`) so an unreachable network SKIPs quickly instead of waiting out pip's default timeout and retries; keep the CI-set-fails rule.
4. **[Issue alignment] low** — The issue review's consequence note says "a PyPI copy at another version (forced)"; the plan answers keep. The plan is right (version != pin is already keep today, and a plain `pip install repos-manifest==<pin>` moves any other version, which the test asserts by no `--force-reinstall`), but say this departure from the review record in the PR body so the reviewer does not flag it.
5. **[File targeting] low** — Step 7 puts the new dated row "under the design-change table (the Registry and adapters section)". The table is `docs/design.md#change-log`, whose rows carry the document's line count after the change; Registry and adapters (with Decision register, finding 2) goes in the row's Section column.

### Summary

The approach is sound: the keep rule rests on a real PyPI install, the migration and no-reinstall cases are tested against real pip, and the probe change is minimal. One missed consequence would break a suite: `test_validate_workflow.sh` pins the CI install line the plan changes. With that file and the ADR-0009 register row added, the plan is ready.

### Recommended Actions

- [ ] Add `.agent/scripts/tests/test_validate_workflow.sh` to Files to Change: new `EXPECTED_INSTALL`, mutation patterns matching the new install line, and run it in step 8.
- [ ] Reword the ADR-0009 Decision register row (`docs/design.md` line 1335, "at the tag pinned in") and name Decision register in the new change-log row.
- [ ] Rewrite the test file's "Hermetic"/"no network" header lines and gate the real-pip section on a short reachability check so offline runs SKIP fast.
- [ ] Note in the PR body why a PyPI copy at another version is keep, not force (departure from the issue review's note).
- [ ] In step 7, place the new row in the Change log table (`docs/design.md#change-log`) with its line count.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 13:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan: needs-work with a must-fix; all five findings are mechanical, none changes scope)
**After**: plan
**Decision**: revise

Revise the plan for all five findings of the Plan Review: F1 add test_validate_workflow.sh (EXPECTED_INSTALL and the mutation cases' match pattern) and run it; F2 reword the ADR-0009 Decision register row in docs/design.md; F3 rewrite the suite header and add a fast reachability check so an offline run skips at once; F4 explain in the PR body why a PyPI copy at another version is kept; F5 put the new dated row in the change-log table.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-724/plan.md` at `1655a48e`

Revision after the plan review: F1 adds test_validate_workflow.sh (new EXPECTED_INSTALL, mutation patterns, run in step 8); F2 rewords the ADR-0009 Decision register row; F3 rewrites the suite header and gates the real-pip section on a fast reachability check; F4 records in Open Questions that the PR body must explain why a PyPI copy at another version is kept; F5 puts the dated row in the Change log table with Section "Registry and adapters, Decision register" and line count.

## Plan Review
**Status**: complete
**When**: 2026-12-08 13:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #724 — Install repos-manifest from PyPI (0.2.0) instead of the git tag
**Plan**: `.agent/work-plans/issue-724/plan.md` at `1655a48e`
**Branch**: `feature/issue-724`

Repository: rolker/agent_workspace

Second review, of the plan revised after the first Plan Review (needs-work, F1-F5).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: pin, Makefile probe and install, two CI steps, two test suites, text. |
| Issue alignment | Needs work | Acceptance lines 1-3 are covered (6a/6b, 6c, step 4). Line 4 ("No text says the tool is not on PyPI") misses `docs/manifest/design.md` (finding 1). The review-issue actions are carried. Serves: "Goal "Easy to use" (installing the tool by a plain release pin) and "Quality of the work" (a safeguard that does not reinstall a good copy); design section `docs/design.md#registry-and-adapters` (tool install paragraph, line ~632)" — both are sections under README.md#workspace-goals, the anchor resolves (design.md line 458). |
| File targeting | Needs work | `docs/manifest/design.md` missing (finding 1). Checked F1's targets: `test_validate_workflow.sh` line 61 (`EXPECTED_INSTALL`) and the git-URL patterns at 267, 275, 280, 320 are as the plan says; its header (lines 9-11, "at the pinned version") stays true. `REPOS_MANIFEST_URL` is used only at Makefile 246 and 284. |
| Consequences | Good | F1 and F2 rows added; adapter floor 0.1.0 stays valid; `make repair` reuses the pin install. |
| Principle alignment | Good | Verify before claiming: keep rule from a real PyPI install's dist-info, real-pip tests planned. Keep one current design: line 632 and the ADR-0009 register row reworded, history rows 1557/1560 left. Test what breaks: explicit migration and keep cases, real pip. Prior art named. Probe logic checked against Makefile line 275: version != pin is keep today, so the PyPI-at-other-version answer is unchanged behaviour. |
| ADR compliance | Good | ADR-0009: install stays a make target into the venv; tests use their own venvs. ADR-0022: `docs/manifest/design.md` is a part design whose install section changes (finding 1). CI change is Ask-First, covered by the owner's issue. |
| ROS conventions | N/A | Workspace plan. |

### First review's findings

- F1 (must-fix, `test_validate_workflow.sh`): addressed — step 5a, Files to Change, step 8; line numbers verified.
- F2 (medium, ADR-0009 register row): addressed — step 7 and the Consequences row; Section column names Decision register.
- F3 (low, suite header and offline cost): addressed — step 5 rewrites the header and line 35-36; step 6 adds a bounded `curl` reachability check (separate for github), `--retries 1 --timeout 15`, fail under `CI`.
- F4 (low, PyPI copy at another version is keep): addressed — Open Questions carries the PR-body note.
- F5 (low, Change log placement): addressed — step 7 names `docs/design.md#change-log`, the Section column and the line-count column.

### Findings

1. **[Issue alignment / File targeting] medium** — `docs/manifest/design.md` lines 701-705 ("Installing the tool", current-state text of the manifest part's design) say the tool is installed "from its own repository" and "The pin is a git tag until the tool is published as a package (rolker/repos-manifest#8); the workspace then installs it from there." After this change that is untrue and breaks acceptance line 4. The file is not in Files to Change, step 7's grep scope (Makefile, validate.yml, test files, design.md, `.agent/knowledge`, skills) does not name `docs/`, and the Design Picture line says only `docs/design.md` changes. Reword those lines (installed from PyPI, `repos-manifest==<pin>`), add the file to Files to Change and the Design Picture line (`docs/manifest/design.md#installing-the-tool`), and run the final "git tag"/"not on PyPI"/"until the tool is" grep over the whole tree, not the listed folders only.
2. **[Principle alignment: Test what breaks] low** — The real-pip migration case (6c) starts from a git-tag copy at 0.2.0. Every existing machine holds the git-tag copy at 0.1.0 with a stamp at the old pin, and reaches 0.2.0 through `make setup`'s stamp route (pin newer than stamp, probe: version != pin, keep, plain install). That is acceptance line 2's real path and is covered only by the stub probe case. Add a real-pip case (or extend 6c): `pip install git+https://github.com/rolker/repos-manifest@v0.1.0`, stamp older than a 0.2.0 pin, run the stamp target; expect 0.2.0 with no `direct_url.json`, then a second run that calls no pip.
3. **[File targeting] low** — Step 7 names `docs/design.md` line 632, but the install spec `git+https://github.com/rolker/repos-manifest@v<version>` is on line 630 of the same sentence (629-632). Reword the whole sentence, lines 629-632.

### Summary

All five findings of the first review are addressed, and the probe rule, CI, test and register-row changes check out against the source. One more stale current-state statement was missed: the manifest part's design says the pin is a git tag until the tool is a package, which breaks acceptance line 4. The plan is ready for implementation with the three actions below done during implementation; none changes scope or approach.

### Recommended Actions

- [ ] Reword `docs/manifest/design.md` lines 701-705 (installed from PyPI at the pin), list it in Files to Change and the Design Picture line, and run the final stale-text grep over the whole tree.
- [ ] Add a real-pip case for the 0.1.0 git-tag copy moved to the PyPI 0.2.0 copy through the stamp route (`make setup`'s), then a no-pip second run.
- [ ] In step 7, reword `docs/design.md` lines 629-632 as one sentence (the `git+...@v<version>` spec on line 630 included).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 13:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan: verdict ready; the three new findings are directions, none changes scope)
**After**: plan
**Decision**: proceed

The implement handoff carries N1 (reword docs/manifest/design.md lines 701-705, list it, run the stale-text grep over the whole tree), N2 (a real-pip case from a git v0.1.0 copy to the PyPI 0.2.0 copy through the make setup route, then a second run with no pip call), and N3 (reword docs/design.md lines 629-632 as one sentence).

## Implementation
**Status**: complete
**When**: 2026-12-08 14:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-724 at `99b5d37f`

Commits: `ad53bba6` (pin, Makefile, install suite), `6f20a012` (CI install steps, workflow suite), `99b5d37f` (design docs).

- Pin `.agent/repos-manifest.version` 0.1.0 -> 0.2.0.
- Makefile: install is `pip install --quiet [--force-reinstall] "repos-manifest==<pin>"`; the probe takes the bare pin; `REPOS_MANIFEST_URL` removed; comment blocks rewritten (PyPI, the no-`direct_url.json` rule, PEP 610).
- Probe rule: stale unchanged; keep = none, version != pin, or version == pin with no `direct_url.json` and a working command; force = version == pin with any `direct_url.json`, or a broken command, or a probe failure.
- Deviation from plan step 2: a live editable copy at the pin's version now answers **force**, not keep. Checked with a real pip in a scratchpad venv: `pip install repos-manifest==0.2.0` over an editable 0.2.0 says "Requirement already satisfied" and leaves the editable copy, so the plan's "editable -> keep" would have broken "a plain run goes back to the pin" after `REPOS_MANIFEST_SRC`. An editable copy at another version still answers keep (a plain install replaces it). Real-pip case (e) below covers it.
- `.github/workflows/validate.yml`: both install steps are `pip install "repos-manifest==$(cat .agent/repos-manifest.version)"`; the adapter-contract comment says "the release or the pin is wrong". Nothing else in the file changed. PyPI 0.2.0 declares `requires_python >=3.10`, which CI's Python 3.10 meets.
- `test_validate_workflow.sh`: `EXPECTED_INSTALL` and the four mutation patterns follow the new line; each `expect_bad` message unchanged and still matched (the counts in each message show the mutation hit).
- `test_repos_manifest_install.sh`: header rewritten; stub expectations use `repos-manifest==<pin>`; probe cases rewritten (index copy keep/force by command state, index copy at another version keep, git tag at the pin force, git tag at another version keep, fork/revision/local force, live editable at the pin force and at another version keep, null/corrupt json cases). New real-pip section in mktemp venvs (5-second curl reachability check per source, SKIP offline, FAIL under `CI`; pip with `PIP_RETRIES=1 PIP_TIMEOUT=15`): (a) fresh venv gets 0.2.0 from PyPI, no `direct_url.json`; (b) a second run has no `--force-reinstall`, and `make setup` over the stamp calls no pip; (c) git tag v0.2.0 is replaced with `--force-reinstall`, then a further run is plain; (d) N2: git tag v0.1.0 with its old stamp, pin bumped, `make setup` does a plain install to the PyPI 0.2.0 copy, then a second `make setup` calls no pip; (e) an editable v0.2.0 checkout via `REPOS_MANIFEST_SRC` is replaced by the PyPI copy on the next plain run.
- N1: `docs/manifest/design.md` "Installing the tool" reworded (PyPI, `repos-manifest==<version>`). N3: `docs/design.md` lines 629-632 reworded as one sentence; ADR-0009 register row says "the version pinned ..., from PyPI" (Re-examined cell unchanged); Change log row 2026-12-08 (Registry and adapters, Decision register; 1616 lines).
- Whole-tree stale-text grep (git tag until / not on PyPI / until the tool is / repos-manifest#8 / git+https URL / tag pinned / pinned tag / REPOS_MANIFEST_URL), work-plans excluded: only dated Change log rows 1557 and 1560 (left as history) and `docs/roadmap.md` line 132, the Path line "installs as a package" checked by `gh-issue rolker/repos-manifest#8 closed` (that issue is still OPEN; a roadmap check, not a stale statement, left as is).

Suites run (each on its own):
- `bash .agent/scripts/tests/test_repos_manifest_install.sh`: `test_repos_manifest_install: 67 passed, 0 failed` (online, 28 s). Also run offline through a dead proxy: `59 passed, 0 failed` with `SKIP: real pip cases: PyPI (pypi.org) is unreachable` in 2.6 s; with `CI=1` offline: `59 passed, 1 failed` (the expected network failure).
- `bash .agent/scripts/tests/test_validate_workflow.sh`: `test_validate_workflow: 32 passed, 0 failed`.
- No script under `.agent/scripts/` changed (only suite files and the Makefile), so no further suites; `test_ros2_colcon.sh` and `test_script_tests_hook_scope.sh` name the pin file but test neither changed line, left to CI.

Leftover: the scratchpad experiment venv `/tmp/claude-1000/s/735525624232/scratchpad/tmp.NB6CFUFIWo` could not be removed (the delete was denied by the permission system).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 14:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-724 at `137fd95a`
**Base**: main
**Depth**: Deep (reason: 200+ changed lines outside the work plan; CI workflow touched)
**Must-fix**: 1 | **Suggestions**: 3
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

Deviation from plan step 2 checked: a live editable copy at the pin's version answers force. A real pip 24.0 shows that a plain `pip install repos-manifest==0.2.0` over an editable 0.2.0 keeps the editable copy (its .pth file and dist-info are unchanged), and that `--force-reinstall` replaces it with the index copy (no .pth file, no direct_url.json). The rule is right, and real-pip case (e) covers it. Probe rule otherwise sound.

Verified: test_repos_manifest_install.sh 67 passed, 0 failed (the real-pip cases ran, none skipped); test_validate_workflow.sh 32 passed, 0 failed; yamllint clean on validate.yml; docs/design.md change-log line count 1616 matches the file. pre-commit's suite hook failed 4 of 73 suites (test_ros2_colcon, test_register_project, test_register_session_root, test_done_not_closed_unit). test_ros2_colcon and test_done_not_closed_unit fail the same way (8 FAILs each) in the main checkout. The other two were not compared against main, but they fail on the same tool-route registration steps as test_ros2_colcon, which points to the same cause: the main checkout's .venv holds a stale editable repos-manifest 0.1.0 from the removed tools/ copy. That is machine state, not this branch.

### Findings
- [x] (must-fix) Real-pip cases run pip with the caller's pip config, environment and cache (PIP_CONFIG_FILE, PIP_INDEX_URL, PIP_TARGET, ~/.cache/pip), so the header's "nothing outside them is touched" is untrue and a mirror or target setting changes or fails the "from PyPI" cases; isolate pip in real_make/real_pip or narrow the claim (Codex, Claude adversarial) — `.agent/scripts/tests/test_repos_manifest_install.sh:589-595,50-51`
- [x] (suggestion) Probe compares the version as text, so a copy pip counts as matching ==<pin> (0.2.0+local, 0.2.0.0) answers keep and stays (Codex reproduced it); a known text-compare choice, edge case — `Makefile:281`
- [x] (suggestion) Real-pip network handling: no `command -v curl` (missing curl reads as "unreachable" and FAILs under CI), curl without -f counts an HTTP error page as reachable, the git clone and pip's git clones have no overall deadline, and real_pip discards pip's output on failure (Gemini, Codex, Claude adversarial) — `.agent/scripts/tests/test_repos_manifest_install.sh:588,594,725`
- [x] (suggestion) Case (e) does not assert that the `__editable__*repos_manifest*.pth` file is gone after the force reinstall (verified by hand that it is) — `.agent/scripts/tests/test_repos_manifest_install.sh:731`

## Implementation
**Status**: complete
**When**: 2026-12-08 14:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-724 at `7e150f73`
**Addressed**: Local Review (Pre-Push) at `137fd95a` (2026-12-08 14:15 -05:00)
**Commits**: c310a37b, b8c3db2c, 7fb46182, 7e150f73

### Actions
- [x] (must-fix) Real-pip cases used the caller's pip config, environment and cache: new `real_env` runs make, pip and the clone with PIP_CONFIG_FILE=/dev/null, every other PIP_* and PYTHONPATH/PYTHONHOME/PYTHONUSERBASE unset, PYTHONNOUSERSITE=1 and the cache in `<sb>/pip-cache`; header and section comment say so. Shown by a run with a bad PIP_CONFIG_FILE, PIP_INDEX_URL, PIP_TARGET and PIP_CACHE_DIR set: 67 passed, no target or cache directory created — `.agent/scripts/tests/test_repos_manifest_install.sh` real_env/real_make/real_pip, header (c310a37b)
- [x] (suggestion) Probe compared versions as text: fixed, small. The probe reads both versions as pip's `==<pin>` does (local label and epoch dropped, numbers as numbers, trailing zeros ignored); keep needs the pin's exact text from the index with its command, so 0.1.0+local, 0.1.0.0, 0.1 and 0!0.1.0 answer force; another version (0.0.9, 0.1.0rc1, 0.1.0.1) still answers keep for a plain install, as the plan's rule says. Six new probe cases; the four force ones fail against the previous Makefile — `Makefile` REPOS_MANIFEST_PROBE and its comment (7e150f73)
- [x] (suggestion) Real-pip network handling: `command -v curl` check (no curl skips with its own reason, fails under CI), `curl -fsS` (HTTP error = unreachable), every make, pip and git clone under `timeout 180` where timeout exists plus GIT_TERMINAL_PROMPT=0, and `real_shown` prints the last 20 lines of a failing direct pip install or git clone. Shown by a PATH without curl (SKIP), a curl shim exiting 22 (SKIP; FAIL with CI=1) and a 2-second deadline on `sleep 5` (exit 124, "out of time") — `.agent/scripts/tests/test_repos_manifest_install.sh` real_reach/real_shown/real_env, case (e) clone (b8c3db2c)
- [x] (suggestion) Case (e) now finds `__editable__*repos_manifest*.pth` in site-packages after the REPOS_MANIFEST_SRC install and checks it is gone after the force reinstall — `.agent/scripts/tests/test_repos_manifest_install.sh` case (e) (7fb46182)

### Checks
- `bash .agent/scripts/tests/test_repos_manifest_install.sh`: `test_repos_manifest_install: 73 passed, 0 failed` (real-pip cases ran, network up)
- Changed script with no suite of its own: none (Makefile is not under `.agent/scripts/`; the suite file above is the one changed). `test_fresh_clone_no_project.sh` and `test_ros2_colcon.sh` name the stamp, not the probe; not run.
- Leftovers: the deletes of the scratchpad directories `/tmp/claude-1000/s/735525624232/scratchpad/nocurl` (symlink PATH without curl) and `/tmp/claude-1000/s/735525624232/scratchpad/curlshim` (a curl shim) were refused; both remain.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 14:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent: the round-1 reviewer of this branch, its id not visible to itself; resume 1 of 3)

**Branch**: feature/issue-724 at `f2f2ec58`
**Base**: main
**Depth**: Deep (reason: whole-diff classification, 200+ changed lines and the CI workflow; fix round re-reviewed at the same tier)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Round-1 findings all addressed. The must-fix is closed: real_env cuts pip off from the caller's config, PIP_* settings and cache. The test run left ~/.cache/pip untouched (no entry newer than the run).

The version comparison added to the probe is correct for every form a build backend writes. Compared with packaging's SpecifierSet("==0.2.0") over 21 strings: local labels, trailing zeros, 0!, leading zeros, rc, dev and post all agree. Only "v0.2.0" and strings with surrounding whitespace go the harmful way (keep where pip matches). Real METADATA never holds those. A non-zero epoch over-forces, which is harmless. Its cost is small, but so is what it buys: a local build at the pin's version comes in with a direct_url.json and takes the force path anyway (see the first suggestion).

Codex's shared-stamp point was weighed and not filed. The pin and stamp are the main checkout's, so a worktree made before the merge can run its old recipe, install git tag v0.2.0 and refresh the stamp; main's `make setup` then keeps that copy. It is the same code as the PyPI 0.2.0. The next pin bump or `make install-repos-manifest` moves it. Nothing in this branch can change an old worktree's recipe. Codex's other point, that production follows a pip index the caller configured, was also not filed: it is the user's own setting, the same for every pip install here.

Verified: test_repos_manifest_install.sh 73 passed, 0 failed (the real-pip cases ran); test_validate_workflow.sh 32 passed, 0 failed; shellcheck --severity=warning clean on the test file.

### Findings
- [x] (suggestion) The probe comment claims "compared as pip's ==<pin> matches them": a non-zero epoch over-forces, and "v0.2.0" or whitespace would keep where pip matches. Narrow the claim to the forms build backends write, or, since the realistic trigger already carries a direct_url.json, go back to the text comparison (Gemini, Codex, Claude adversarial) — `Makefile:274-279`
- [x] (suggestion) git in the real-pip cases still reads the caller's global and system gitconfig (a url.insteadOf for github.com would change the git+ and clone source), so the header's "neither changes the source" is pip-only. Add GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 to real_env, or narrow the claim (Claude adversarial) — `.agent/scripts/tests/test_repos_manifest_install.sh:52-56,633-636`

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (publish: two small suggestions, both make a stated claim true; fixing before the push keeps the pushed head final)
**After**: publish
**Decision**: address

Fix both round-2 suggestions before the push: (1) Makefile:274-279, keep the pip-style version comparison and narrow its comment to the version forms build backends write (no claim to match pip for a non-zero epoch, a v prefix or blanks); (2) test_repos_manifest_install.sh real_env: add GIT_CONFIG_GLOBAL=/dev/null and GIT_CONFIG_NOSYSTEM=1 so the header's claim that the caller's config does not change the source holds for git as well as pip.

## Implementation
**Status**: complete
**When**: 2026-12-08 14:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (the round-1 address-findings agent of this branch, resume 1 of 3)

**Branch**: feature/issue-724 at `182219b4`
**Addressed**: Local Review (Pre-Push) at `f2f2ec58` (2026-12-08 14:35 -05:00)
**Commits**: e7dbac70, 182219b4

### Actions
- [x] (suggestion) The probe comment claimed a match with pip's `==<pin>` for every form: narrowed, comparison unchanged (host decision). The comment now says the comparison is pip's for the forms build backends write and names where it is not: a non-zero epoch answers force where a plain install would do, a v prefix or blanks answer keep though pip matches them. It also fixes a comment line the round-1 edit had run together — `Makefile:274-285` (e7dbac70)
- [x] (suggestion) git in the real-pip cases read the caller's gitconfig: `real_env` sets `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`, and also unsets the caller's `GIT_CONFIG*` variables (GIT_CONFIG_COUNT/KEY/VALUE, GIT_CONFIG_PARAMETERS), which can pass the same config; header and helper comment say so. Shown by a run with a global gitconfig and a GIT_CONFIG_COUNT entry both sending github.com to 127.0.0.1 (plain `git ls-remote` fails under it): 73 passed — `.agent/scripts/tests/test_repos_manifest_install.sh` header, real_env (182219b4)

### Checks
- `bash .agent/scripts/tests/test_repos_manifest_install.sh`: `test_repos_manifest_install: 73 passed, 0 failed` (real-pip cases ran, network up)
- Makefile change is a comment only; it has no suite of its own under the rule.
- Leftovers from round 1, still present (deletes refused then, not retried): `/tmp/claude-1000/s/735525624232/scratchpad/nocurl` and `/tmp/claude-1000/s/735525624232/scratchpad/curlshim`. This pass's scratch file is removed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 14:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (the round-1 reviewer of this branch, resume 2 of 3)

**Branch**: feature/issue-724 at `37a61f39`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: the round-2 entry's two suggestions and the fix diff since it (e7dbac70, 182219b4). Cross-model: skipped (round-3 convergence check, per handoff). A fresh Claude adversarial subagent read the fix diff and found nothing of substance.

Both round-2 suggestions are closed:
- The probe comment now says exactly what N does. It matches pip for the forms build backends write. It names where N departs from pip: a non-zero epoch over-forces, and a `v` prefix or surrounding blanks keep. Checked against the lambda on the line below the comment.
- `real_env` now hides the caller's gitconfig from git. It sets GIT_CONFIG_GLOBAL=/dev/null and GIT_CONFIG_NOSYSTEM=1, and drops every caller GIT_CONFIG* variable; with GNU env the unsets are applied before those two assignments.

The fix pass also drops GIT_CONFIG_COUNT/KEY/VALUE and GIT_CONFIG_PARAMETERS, one step past the host's decision. That is in scope: those variables carry the same config, so without them the header's claim would not hold. One side effect, not filed: a git proxy set only in the caller's gitconfig no longer applies to the editable case's clone, which would then FAIL rather than SKIP. HTTPS_PROXY is still honoured.

Verified: test_repos_manifest_install.sh 73 passed, 0 failed (the real-pip cases ran); shellcheck --severity=warning clean on the test file.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (publish: round 3 approved, no findings, Ship recommended)
**After**: publish
**Decision**: publish

Round 3 convergence check approved with no findings; publish.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 14:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #732 at `a0d5cb0`
**Sources**: 2 (Local Review (Pre-Push) @ `37a61f39` (covers a0d5cb0 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews, no conversation comments and no inline comments; no Copilot review was requested (ci_wait is `never`). No check ran on the head: `validate.yml` runs on push to main, on a schedule and by hand, never on a pull request.

The local timeline holds three pre-push rounds. Round 1 (`137fd95a`) had one must-fix and three suggestions, and round 2 (`f2f2ec58`) had two suggestions; every one is ticked, with its fix commit named in the Implementation entries. Round 3 (`37a61f39`) is approved with no findings, and the only change since it is `progress.md` (bookkeeping). `review_progress.sh sources` returns no open local findings and no dropped entries.

Carried as a note, not a finding: round 3 observed that a git proxy set only in the caller's gitconfig no longer reaches the editable case's clone, so that case would FAIL rather than SKIP on such a machine. The failure is loud, not silent, and HTTPS_PROXY still applies; the reviewer chose not to file it.

### Findings
None open.

### False positives
None.

## Local Review
**Status**: complete
**When**: 2026-12-08 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #732 at `a0d5cb0`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2

### Findings
- [ ] (suggestion) A worktree branched before this change still runs the old git-tag recipe against the shared venv and stamp: its `make install-repos-manifest` (or a `make setup` before main's) installs tag v0.2.0 (it exists) and writes the shared stamp, so main's next `make setup` keeps the git copy. Same release, tool works, and main's own `make install-repos-manifest` heals it; worth a line in the PR or the Makefile comment (Codex rated must-fix; lowered: no functional break) — `Makefile:300`
- [ ] (suggestion) `real_state` runs `.venv/bin/repos-manifest --version` outside `real_env`, so a caller's PYTHONPATH or user site could shadow the installed package in the real-pip checks; run it under `real_env` like the install — `.agent/scripts/tests/test_repos_manifest_install.sh:678`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 14:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (the first triage agent of this pull request, resume 1 of 3)
**Reviews-read**: none

**PR**: #732 at `a0d5cb0`
**Sources**: 2 (Local Review @ `a0d5cb0` (cold read, Codex cross-model) (covers 46cc8d8 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Still no pull-request reviews, conversation comments or inline comments; no check ran on the head (`validate.yml` never runs on a pull request). The only new source since the previous Integrated Review is the cold-read `## Local Review` at `a0d5cb0`, approved with two suggestions. I checked both against the code. Both are valid, and neither is must-fix.

- Stale-worktree stamp. Confirmed. `REPOS_MANIFEST_PIN`, `STAMP` and `VENV_DIR` all resolve under `WS_ROOT`, the main checkout (Makefile lines 41-46, 249). So a worktree branched before this change reads main's 0.2.0 pin but runs its own old recipe. That installs the v0.2.0 git tag into the shared venv and touches the shared stamp. Main's next `make setup` then finds the stamp newer than the pin and keeps the git copy. The probe would answer force for it (it has a direct_url.json), but the recipe does not run. The release and the tool are the same, and `make install-repos-manifest` from main heals it.
- `real_state` `--version` outside `real_env`. Confirmed. The metadata read uses `python-real -I`, but `"$sb/.venv/bin/repos-manifest" --version` runs with the caller's PYTHONPATH and user site. Under such a caller, another `repos_manifest` package could answer and make a real-pip case pass or fail wrongly.

### Findings
- [x] (suggestion, Local Review @ `a0d5cb0`) A worktree branched before this change runs the old git-tag recipe against the shared venv and stamp: it installs tag v0.2.0 and writes the shared stamp, so main's next `make setup` keeps the git copy. Same release, the tool works, and main's `make install-repos-manifest` heals it. Say so in one line in the Makefile comment above the recipe or in the PR body (no code change needed) — `Makefile:300`
- [x] (suggestion, Local Review @ `a0d5cb0`) `real_state` runs `"$sb/.venv/bin/repos-manifest" --version` outside `real_env`, so a caller's PYTHONPATH or user site could shadow the installed package in the real-pip checks; run it as `real_env "$sb" "$sb/.venv/bin/repos-manifest" --version` — `.agent/scripts/tests/test_repos_manifest_install.sh:678`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (findings: two valid suggestions, each a one-line change; fixing beats deferring)
**After**: findings
**Decision**: address

F1 (Makefile:300): add one line to the Makefile comment saying a worktree branched before this change still runs the git-tag recipe against the shared venv and stamp, and that make install-repos-manifest from the main checkout moves it to the PyPI copy; no code change. F2 (test_repos_manifest_install.sh:678): run real_state's repos-manifest --version through real_env.

## Implementation
**Status**: complete
**When**: 2026-12-08 14:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (the round-1 address-findings agent of this branch, resume 2 of 3)

**PR**: #732 at `9bb61e9f`
**Addressed**: Integrated Review at `a0d5cb0` (2026-12-08 14:44 -05:00)
**Commits**: 34537708, 9bb61e9f

### Actions
- [x] (suggestion) A worktree branched before this change runs the git-tag recipe against the shared venv and stamp: one comment line added above the pin recipe (host decision, no code change). It says such a worktree installs the same release from the tag v<pin> (it reads the main checkout's pin through WS_ROOT), so make setup keeps that copy, and `make install-repos-manifest` from the main checkout moves it to the PyPI one — `Makefile:298-302` (34537708)
- [x] (suggestion) `real_state` ran `repos-manifest --version` outside `real_env`: it now runs through `real_env`, with a comment saying why. With a PYTHONPATH holding a shadowing `repos_manifest` package, the old line failed 4 cases (67 passed, 4 failed) and the new one passes all 73 — `.agent/scripts/tests/test_repos_manifest_install.sh:674-681` (9bb61e9f)

### Checks
- `bash .agent/scripts/tests/test_repos_manifest_install.sh`: `test_repos_manifest_install: 73 passed, 0 failed` (real-pip cases ran, network up)
- Makefile change is a comment only; it has no suite of its own under the rule.
- Leftovers from round 1, still present (deletes refused then, not retried): `/tmp/claude-1000/s/735525624232/scratchpad/nocurl` and `/tmp/claude-1000/s/735525624232/scratchpad/curlshim`. This pass's scratch is removed.

## Local Review
**Status**: complete
**When**: 2026-12-08 14:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (the round-1 reviewer of this branch, resume 3 of 3)

**PR**: #732 at `5e37f9f4`
**Depth**: Deep (reason: whole-PR classification, 900+ changed lines and the CI workflow; fix-round re-review after the cold read, same tier)
**Must-fix**: 0 | **Suggestions**: 0

Both suggestions of the Integrated Review at `a0d5cb0` are closed:
- The Makefile comment above the pin recipe now says that a worktree branched before this change runs the git-tag recipe against the shared venv and stamp. A fresh Claude adversarial check confirmed each claim against main's old recipe. The pin, stamp and venv are all under WS_ROOT; the old probe forces a PyPI copy over to the tag; FORCE plus the new probe moves it back.
- `real_state` runs `repos-manifest --version` through `real_env`. The timeout wrapper cannot turn a failure into a pass: on timeout the output is empty, the exit is 124, and the compared string no longer matches.

Outside reviewers: Gemini and Codex both ran and completed. No new finding of substance; each point was weighed and not filed:
- Repeats of points already decided: Codex's configured-index and old-worktree-stamp must-fixes, the second now documented in the Makefile comment by the host's decision; Codex's `v` prefix and epoch point, documented in the probe comment by the host's decision; Gemini's plan deviation, the editable copy that answers force, justified and tested.
- A false positive: Gemini's line-count doubt. design.md has 1616 lines, as its change-log row says.
- Too small to file:
  - Codex: cases (c) and (e) need a git tag at each future pin. Releases come from tags, so the dependency holds.
  - Gemini: real_make failure messages show the start of make's output rather than its end.
  - Gemini: the .pth name assumes setuptools. Round 2 confirmed the 0.2.0 sdist builds with setuptools, and a change of build backend would fail the test loudly.

Verified at `5e37f9f4`: test_repos_manifest_install.sh 73 passed, 0 failed (the real-pip cases ran); test_validate_workflow.sh 32 passed, 0 failed; shellcheck --severity=warning clean on the test file. The pull request has no reviews or comments, and no checks ran: validate.yml does not run on pull requests.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 14:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (the first triage agent of this pull request, resume 2 of 3)
**Reviews-read**: none

**PR**: #732 at `5e37f9f`
**Sources**: 2 (Local Review @ `5e37f9f4` (PR mode, Gemini and Codex cross-model), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Still no pull-request reviews, conversation comments or inline comments; no check ran on the head (`validate.yml` never runs on a pull request). Both suggestions of the Integrated Review at `a0d5cb0` are fixed; I checked the two fix commits.
- `34537708` adds a comment above `REPOS_MANIFEST_PIN_INSTALL` (`Makefile:298-302`). It says what an older worktree's git-tag recipe does to the shared venv and stamp, and that `make install-repos-manifest` from the main checkout moves the copy to PyPI.
- `9bb61e9f` runs `real_state`'s `repos-manifest --version` through `real_env` (`.agent/scripts/tests/test_repos_manifest_install.sh:674-681`).

`review_progress.sh sources` lists the cold-read Local Review at `a0d5cb0` as stale (its two boxes were triaged in the previous Integrated Review and fixed since). It returns no open local findings. The PR-mode Local Review at `5e37f9f4` is approved with no findings: 73/73 and 32/32 test cases, shellcheck clean.

### Findings
None open.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"yes" (to "Merge pull request 732 into main?")

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: address

merge_pr.sh refused with no entry: "ERROR: PR #732 has merge conflicts (mergeable: CONFLICTING) — resolve them before merging". The one conflict is docs/design.md's Change log: main (pull request 725, issue 723) added its own 2026-12-08 row where this branch added one. Asked "Send it back to resolve the conflict and re-review it?", the owner answered: "yes".

## Implementation
**Status**: complete
**When**: 2026-12-08 15:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (the round-1 address-findings agent of this branch, resume 3 of 3)

**PR**: #732 at `0913da4b`
**Addressed**: merge conflict at `4b62dd23` (Checkpoint 2026-12-08 15:00 -05:00)
**Commits**: 0913da4b (merge of origin/main at `7c3dd8b8`)

### Actions
- [x] merge_pr.sh refused: "ERROR: PR #732 has merge conflicts (mergeable: CONFLICTING) — resolve them before merging". Merged origin/main; the one conflict was the Change log table at the end of `docs/design.md`. Resolved as the earlier main merges (pull requests 461, 467, 496, 566) record it: main's 2026-12-08 "Research and inspiration" row for #723 first (count 1688, as on main), then this branch's 2026-12-08 "Registry and adapters, Decision register" row for #724 (count 1616, as on the branch), then a new 2026-12-08 "Change log" row saying main was merged into issue 724's branch after #723 landed (pull request 732), both rows kept, #723's first, counts each side's own; its count 1690 is the merged file's `wc -l`. No other change — `docs/design.md:1634-1636` (0913da4b)

### Checks
- Hooks on the merge commit (merge-conflict files only, `SKIP=validate-script-tests`): all that ran passed, including "Check docs/design.md anchors resolve (issue #335)" and "check for merge conflicts".
- No suite run: the only file changed by this pass is documentation.
- Leftovers from round 1, still present (deletes refused then, not retried): `/tmp/claude-1000/s/735525624232/scratchpad/nocurl` and `/tmp/claude-1000/s/735525624232/scratchpad/curlshim`. This pass made no scratch.

## Local Review
**Status**: complete
**When**: 2026-12-08 15:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #732 at `8972f88`
**Depth**: Deep (reason: 1122 changed lines; CI workflow and Makefile)
**Must-fix**: 0 | **Suggestions**: 2

Merge of origin/main (0913da4b) checked: it brought in only #723's files (`docs/design.md` Research and inspiration section and Change log row, `docs/roadmap.md`, `.agent/work-plans/issue-723/`), none of which mention the manifest tool's install. The one conflict, the Change log, is resolved right: #723's row (1688) then #724's (1616), then a merge row whose count 1690 equals `wc -l docs/design.md`, worded as the earlier main-merge rows. `git diff origin/main...HEAD` holds only #724's nine files. Static: shellcheck 0.9.0 clean on both changed suites; yamllint shows only the pre-existing document-start warning on an untouched line. The adversarial pass ran `test_validate_workflow.sh` (32 passed) and `test_repos_manifest_install.sh` (73 passed, real-pip cases ran against PyPI). Gemini: 3 suggestions, none kept (one plan divergence already accepted, a git-missing order that cannot arise in a git checkout, and a setuptools .pth name that would fail loudly). Codex: 2 must-fix and 2 suggestions. Its extra-index source concern was dropped: the install follows the caller's pip config, as every requirements.txt package does, and a `+local` build answers force, not keep. Its tag-at-pin coupling was dropped: every release is tagged (v0.1.0, v0.2.0, v0.2.1), and the case exists to test a git copy at the pin. The two below are kept, the timeout one lowered from must-fix because it is a cancel-path leftover that ends by its own deadline.

### Findings
- [ ] (suggestion) `timeout 180` sends TERM only and, as GNU timeout leaves the caller's process group, a cancelled run_script_tests.sh does not reach the make/pip/git under it; those run on into the removed sandbox until the 180 s deadline. Add `-k 10` and say in the comment that the group escape is bounded by the deadline (the same pattern as `timeout 20` in test_capture.sh and test_ros2_colcon.sh) — `.agent/scripts/tests/test_repos_manifest_install.sh:614`
- [ ] (suggestion) `python3 -m venv` in `mk_real_ws` and the `import ensurepip` check run outside `real_env`, so the caller's PYTHONPATH, PYTHONHOME or user site still reach them (a ROS shell sets PYTHONPATH), unlike the installs and the `--version` read fixed last round; run both with the same isolation — `.agent/scripts/tests/test_repos_manifest_install.sh:661`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 15:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (the first triage agent of this pull request, resume 3 of 3)
**Reviews-read**: none

**PR**: #732 at `8972f88`
**Sources**: 2 (Local Review @ `8972f88` (PR mode after the main merge, Gemini and Codex cross-model), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Still no pull-request reviews, conversation comments or inline comments; no check ran on the head (`validate.yml` never runs on a pull request). The merge of main and its Change log resolution were checked by the Local Review at `8972f88`, and nothing in them is open. That review's two suggestions are both in the test harness only, not in the Makefile or CI; I checked both against the code. Both are valid, and both are edge cases, not failures in ordinary use.

- S1, timeout without `-k`. Confirmed. `REAL_DEADLINE=(timeout 180)` (line 614). GNU timeout (coreutils 9.4 here) puts itself and the command in their own process group unless `--foreground` is given. So a Ctrl-C or a cancelled run of the suite does not reach the make, pip or git under it. They run on, against a sandbox the EXIT trap is removing, until the 180-second deadline. That deadline sends TERM, and nothing ends one that ignores TERM. Only the cancel path is affected: a run that is not cancelled is unchanged, and the leftovers end by their own deadline. `-k 10` bounds the TERM-ignoring case; the comment should say that a cancel still leaves them running up to the deadline.
- S2, venv creation and the ensurepip check outside the isolation. Confirmed in part. `python3 -m venv` (line 661) and `python3 -c 'import ensurepip'` (line 688) run without `real_env` or `-I`. The reviewer's ROS example does not bite, though. When venv bootstraps pip into the new environment, it already drops PYTHONPATH and PYTHONHOME (`venv.EnvBuilder._call_new_python`, gh-98251, checked on Python 3.12.3), and a venv's own Python reads no user site. What remains: a module named `venv` or `ensurepip` on the caller's PYTHONPATH (those entries precede the standard library) would shadow these two commands. The likely result is a SKIP or FAIL, not a wrong pass. It is worth fixing for consistency with the rest of the harness: `python3 -I` on both lines is enough.

### Findings
- [x] (suggestion, Local Review @ `8972f88`) `timeout 180` sends TERM only, and GNU timeout leaves the caller's process group. So a cancelled suite run leaves the make, pip and git under it running into the removed sandbox until the 180-second deadline. Use `timeout -k 10 180`, and say in the comment above it that a cancel's leftovers last until the deadline. Edge case: the cancel path only — `.agent/scripts/tests/test_repos_manifest_install.sh:614`
- [x] (suggestion, Local Review @ `8972f88`) `python3 -m venv` in `mk_real_ws` and the `import ensurepip` check run without isolation. venv already drops PYTHONPATH and PYTHONHOME for its pip bootstrap, so only a `venv` or `ensurepip` module on the caller's PYTHONPATH could shadow them. Run both as `python3 -I`, as the probe and the metadata read do. Edge case — `.agent/scripts/tests/test_repos_manifest_install.sh:661,688`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (findings: two valid suggestions, each a one- or two-line test change; fixing beats deferring)
**After**: findings
**Decision**: address

S1 (test_repos_manifest_install.sh:614): timeout -k 10 180, with a comment that a cancelled run's leftovers end at the deadline. S2 (:661 and :688): run python3 -m venv in mk_real_ws and the ensurepip check as python3 -I.

## Implementation
**Status**: complete
**When**: 2026-12-08 15:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #732 at `56c24283`
**Addressed**: Integrated Review at `8972f88` (2026-12-08 15:06 -05:00)
**Commits**: c6fa52fa, 56c24283

### Actions
- [x] S1: the real-pip deadline is `timeout -k 10 180`; the comment says a cancelled run's leftovers end at the deadline (at most 190 s) — `.agent/scripts/tests/test_repos_manifest_install.sh:614`
- [x] S2: `mk_real_ws` runs `python3 -I -m venv`, and the ensurepip check runs `python3 -I -c 'import ensurepip'` — `.agent/scripts/tests/test_repos_manifest_install.sh:664,691`

### Checks
- `bash .agent/scripts/tests/test_repos_manifest_install.sh`: test_repos_manifest_install: 73 passed, 0 failed (real pip cases ran)

## Local Review
**Status**: complete
**When**: 2026-12-08 15:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (the PR-mode reviewer of 8972f88, resume 1 of 3)
**Verdict**: approved

**PR**: #732 at `620600d`
**Depth**: Deep (reason: round 4 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the round at `8972f88` (S1, S2) and the fix diff since it (c6fa52fa, 56c24283; only `test_repos_manifest_install.sh` outside progress.md). Round 4 counts this pull request's three complete PR-mode reviews (`a0d5cb0`, `5e37f9f4`, `8972f88`) plus one; the merge answer at the conflict was disarmed by the address checkpoint after it, so no boundary moved. Cross-model: skipped (round-4 convergence check, per handoff). S1 is done: `REAL_DEADLINE=(timeout -k 10 180)`, and the comment's "at most 190 seconds" is right. S2 is done: `python3 -I -m venv` and `python3 -I -c 'import ensurepip'`. The venv's own ensurepip subprocess drops PYTHONPATH and PYTHONHOME itself (`EnvBuilder._call_new_python`, checked), so the -I on the parent is sufficient. shellcheck is clean on the file; the fix pass ran the suite, 73 passed with the real-pip cases. The flagged side effect is judged not worth a change. With -k, a command that outlives the TERM exits 137, and `real_shown` (line 622) then prints "exit 137" without ", out of time". That is a wording gap in a failure message only. The test still fails, the exit code is shown, and make, pip and git all exit on TERM, so the KILL path is not an ordinary case. The `**When**` of the previous entry (15:12) was set ahead of the clock; that review ran about 15:03.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 15:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #732 at `620600d`
**Sources**: 2 (Local Review @ `620600d` (PR mode, round-4 convergence check), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Still no pull-request reviews, conversation comments or inline comments, and no check ran on the head (`ci_checks` empty, no fetch warning; the root's ci_wait is `never`). The `sources` helper returns no open local finding covering `620600d`. It lists the Local Reviews at `a0d5cb0` and `8972f88` as stale: the first round's two suggestions were ruled on by the Integrated Review at `a0d5cb0`, the second's (S1 `timeout -k 10 180`, S2 `python3 -I` for the venv and the ensurepip check) by the Integrated Review at `8972f88`. I checked both fixes in the code: `.agent/scripts/tests/test_repos_manifest_install.sh` lines 617, 664 and 691. The Local Review at `620600d` approved with no findings; the "exit 137" wording gap it mentions in a failure message is judged there as not worth a change and carries no box, and I agree (the test still fails and shows the exit code). Nothing is open. The pull request body already carries a `## Decision summary`.

### Findings
None.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"yes" (to "Merge pull request 732 into main?", after main was merged in and the two test fixes were made)
