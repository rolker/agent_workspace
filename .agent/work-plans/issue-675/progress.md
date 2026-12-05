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
