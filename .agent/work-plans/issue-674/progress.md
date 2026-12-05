---
issue: 674
---

# Issue #674 — Spin repos-manifest out to rolker/repos-manifest, with its history

## Issue Review
**Status**: complete
**When**: 2026-12-05 12:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #674

### Scope Assessment

**Well-scoped?** Mostly. One extraction, but it bundles four outward steps (create repo, protect branch, register project, transfer issues) and the acceptance includes #675, which is its own issue. Treat #675 as a dependency that follows this one, not as part of its PR, and say so in the plan. `git log --oneline -- tools/repos-manifest tools/ros-manifest` shows 462 commits, near the issue's "about 440".
**Right repo?** Yes. The workspace issue tracks the move; the work after it happens in `rolker/repos-manifest`, which does not exist yet (`gh repo view` fails).
**Serves**: the manifest path of the roadmap (Path 6) -- `docs/design.md#registry-and-adapters`; none of the README goal sections names it more closely
**Design picture?** Changes `docs/design.md#registry-and-adapters` and ADR-0022 (a part owns its inside; the part becomes a separate repo). Also `docs/manifest/design.md` and `docs/manifest/roadmap.md`, which sit in the workspace beside the tool's own docs: the issue does not say which copy stays. Bring this to the owner as its own question.
**Dependencies**: #673 closed (done). #675 follows. #676 follows (out of scope). Open tool issues to transfer: #498, #510, #519, #532, #578, #653, #663, #676, all open and all about the tool. #447, #481, #473, #517 stay (verified open).

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | OK | The tool does not refer to the workspace; its own repo is the right level. |
| Keep one current design | Action needed | The move changes how the parts fit. Update `docs/design.md`, ADR-0022's example, and settle which copy of the manifest design and roadmap (`docs/manifest/` vs `tools/repos-manifest/docs/`) is kept, in the same change (ADR-0017). |
| Verify before claiming | Watch | "About 1,750 tests pass with real git, vcs2l and colcon" is not shown here; the new repo's CI must run them before acceptance is claimed. |
| Only what's needed | OK | PyPI and ROS path correctly left out. |
| A safeguard has to earn its cost | Watch | Pre-commit and CI on the new repo should be the tool's own needs, not a copy of the workspace's hooks. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0022 (part owns its inside) | Yes | The part leaves the repo; the ADR names `tools/repos-manifest`. Needs updating. |
| ADR-0017 (design doc updated with change) | Yes | See the design row. |
| ADR-0009 (no bare pip install) | Yes | `git-filter-repo` is not installed here (`which` finds nothing); install it in `.venv` or run it from a scratch clone's own venv. |
| ADR-0013 (progress timeline) | Yes | Normal. |

### Consequences

- About 30 files in the workspace name `tools/repos-manifest`: `Makefile`, `.gitignore`, `.github/workflows/validate.yml`, `.agent/scripts/` (`sitrep_checks.sh`, `check_design_anchors.sh`, `dispatch_phase.sh`, `_project_registry.sh`) with their tests, `.agent/knowledge/host_standing_rules.md`, `docs/roadmap.md`, `docs/design.md`, `docs/fork_parity.md`, ADR-0022, and six skills. That is #675's scope; the plan should say the workspace keeps working in between (copy stays until #675 merges, or the two land together).
- Transferred issues get new numbers; every `#498`-style mention in the workspace, in the tool's docs and in commit messages then points at the wrong repo. Plan a rewrite list, and note that history commit messages cite workspace numbers: leave them (they are records) or rewrite with `--message-callback`, decided before extraction, since it cannot be redone without changing every commit hash.
- Work plans of the tool's past issues stay in the workspace, as the issue says.
- Open PRs or branches touching the tool must land or rebase first; check for them before extracting.

### Recommendations

- Put an owner checkpoint before each outward step, none to be done by an agent unasked: (1) creating `rolker/repos-manifest` on GitHub; (2) branch protection on `main` (AGENTS.md "Ask First"); (3) pushing the extracted history; (4) `gh issue transfer` of the eight issues (not undoable, and it changes numbers); (5) registering the project with the workspace.
- Do the extraction in a scratch clone outside the workspace tree, check `git log --follow` reaches pre-#505 commits and that `git filter-repo` kept both paths, and show the owner the result before anything is pushed.
- Decide and record up front whether history commit messages are rewritten, and where `docs/manifest/` goes.
- Order: extract and verify locally, owner approves repo creation and push, CI green on `main`, then protection, then registration, then transfers, then #675. Transfer last so issue links are updated once.
- Split the acceptance: this issue's PR closes when the repo, CI, protection, registration and transfers are done; "#675 merged" is tracked by #675 and not a condition of this PR.
- Give the new repo a README with install instructions that work before PyPI (install from the git URL at a tag), since #675 pins a version and #676 is later; add a first tag.

### Actions
- [ ] The move changes how the parts fit. Update `docs/design.md`, ADR-0022's example, and settle which copy of the manifest design and roadmap (`docs/manifest/` vs `tools/repos-manifest/docs/`) is kept, in the same change (ADR-0017).
- [ ] Put an owner checkpoint before each outward step, none to be done by an agent unasked: (1) creating `rolker/repos-manifest` on GitHub; (2) branch protection on `main` (AGENTS.md "Ask First"); (3) pushing the extracted history; (4) `gh issue transfer` of the eight issues; (5) registering the project with the workspace.
- [ ] Do the extraction in a scratch clone outside the workspace tree, check `git log --follow` reaches pre-#505 commits, and show the owner the result before anything is pushed.
- [ ] Decide and record up front whether history commit messages are rewritten, and where `docs/manifest/` goes.
- [ ] Order: extract and verify locally, owner approves repo creation and push, CI green on `main`, then protection, then registration, then transfers, then #675.
- [ ] Split the acceptance: this issue's PR closes when the repo, CI, protection, registration and transfers are done; "#675 merged" is tracked by #675.
- [ ] Give the new repo a README with install instructions that work before PyPI (install from the git URL at a tag), and add a first tag.

## Checkpoint
**When**: 2026-12-05 12:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: issue-actions
**Decision**: proceed
**Decided-by**: host (the actions are mechanism or are already owner-gated; none changes scope)

Host decisions for the plan (owner may veto):
- Docs: the two sets are not copies. `tools/repos-manifest/docs/` (spec, design, roadmap of the tool, which never mention the workspace) moves with the tool. `docs/manifest/` (how the workspace uses the tool) stays in the workspace. Its links to the tool's docs are updated in #675, together with the other workspace references. `docs/design.md` and ADR-0022's example are updated in this issue's PR.
- History commit messages are kept as written (no `--message-callback`): they are records, and their `#NNN` refer to workspace issues, which stay in the workspace.
- Acceptance stays as the issue writes it (no split): the PR delivers this issue's part, and the issue closes once #675 is merged, as an issue delivered in parts.
- Each outward step waits for the owner's yes at the time: creating the repo, pushing the history, branch protection, registering the project, transferring the issues. The extraction is done and checked in a scratch clone first.
- `git-filter-repo` goes into a venv (ADR-0009), not a bare pip install.

## Plan Authored
**Status**: complete
**When**: 2026-12-05 12:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-674/plan.md` at `e3b90eac`

Three parts: (A) agent extracts in a scratch clone with filter-repo from a venv, verifies history and tests, and commits the new repo's CI, pre-commit and README in the extract; (B) six owner checkpoints with exact commands (create repo, push and v0.1.0 tag, CI green, protection, register, transfer the eight issues); (C) this PR edits docs/design.md and ADR-0022 only, the tools/repos-manifest copy stays until #675. Open questions: public or private, where the registered checkout lives, labels on transfer, hold the PR until the push.

## Plan Review
**Status**: complete
**When**: 2026-12-05 04:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #674 — Spin repos-manifest out to rolker/repos-manifest, with its history
**Plan**: `.agent/work-plans/issue-674/plan.md` at `e3b90eac`
**Branch**: `feature/issue-674`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Small workspace PR (design.md, ADR-0022) plus the extraction in a scratch clone and six owner-gated outward steps; #675 kept separate, as the Checkpoint decided. |
| Issue alignment | Good | Covers every issue step and acceptance item; every Issue Review action is addressed or settled by the Checkpoint (docs split, messages kept, acceptance unsplit, owner yes per outward step, venv for filter-repo). Serves: "Roadmap Path 6, the manifest path; `docs/design.md#registry-and-adapters`" plus the tool roadmap's line; the anchor exists (`## Registry and adapters`, line 457). |
| File targeting | Needs work | `docs/design.md` Rules row at line 212 (the project-names exception for "`tools/repos-manifest/` prose") is in neither Part C nor the #675 list (finding 3). |
| Consequences | Good | Interim coexistence, issue renumbering, drift window and registration are all in the table. |
| Principle alignment | Needs work | New repo's pre-commit drops black and flake8, which check the tool's Python today (finding 1); tag cut before CI is known green (finding 4). |
| ADR compliance | Needs work | ADR-0022 edit treats the tool as a part in another repo; once registered at B5 it is a root of its own, which the design text should say (finding 2). ADR-0009 (venv), ADR-0013, ADR-0017 addressed. |
| ROS conventions | N/A | Workspace plan; the tool has no ROS path in scope. |

### Findings

1. **[Principle alignment]** A6's `.pre-commit-config.yaml` lists only generic hooks. Today the workspace's `black` (`--line-length=100`) and `flake8` (`--max-line-length=100 --extend-ignore=E203,W503,E402`) hooks run over `tools/repos-manifest/**/*.py` (`.pre-commit-config.yaml` lines 116-126, no `files:` filter). Dropping them removes checks the tool's code already meets, so they are its own needs, not workspace ones. Keep both with the same versions and args. Consider also running pre-commit in the new repo's CI, since nothing else enforces it there.
2. **[ADR compliance / design]** C1/C2 describe the tool as "a part in another repository, cited by URL" (ADR-0022 decision 8). B5 registers it as a project, which makes it a root with its own goals, design and roadmap, not a part of the workspace. The Registry and adapters text should say which it is from then on: an external dependency installed by `make install-repos-manifest`, and a registered project. ADR-0022's Context and the decision 6 example should keep `tools/repos-manifest` only as history. Also say that the roadmap's Direction pointer row for the tool's roadmap must go in #675, because decision 8 does not support cross-repo roadmap pointers. #675's list says only "roadmap".
3. **[File targeting]** `docs/design.md` line 212 (Rules, project-names row) exempts "`tools/repos-manifest/` prose". The exemption stays true while the copy exists, but give it an owner: either #675 removes or retargets it, or Part C notes it. Lines 653 and 1301 (setup stamps) stay true until #675 changes the Makefile; list them under #675 too.
4. **[Principle alignment]** B2 pushes `main` and tags `v0.1.0` in the same step, and B3 then checks CI. A red first run leaves the release tag on a broken commit, and the README's install line points at it. Tag after B3 is green, or say that the tag is moved before anyone installs from it.
5. **[File targeting]** A6 says to copy the Apache-2.0 text from the workspace, but the workspace has no `LICENSE` file (`ls LICENSE*` finds nothing). Name the source instead: `gh api licenses/apache-2.0 --jq .body`, or the SPDX text.
6. **[Scope]** C1 says both "hold the merge until B2" and "'is moving to' until #675 lands, and #675 flips the links". Pick one wording rule for the implementer. Holding until B2 and writing "lives in rolker/repos-manifest (the copy here stays until #675)" is consistent with the links staying relative until #675.
7. **[Minor]** A5 reads "`REPOS_MANIFEST_REQUIRE_COLCON=1 pytest -j`-free (`pytest` single process)", which is garbled; it should say "`REPOS_MANIFEST_REQUIRE_COLCON=1 pytest` (single process)". Verified: the 10 remote branches named in A1 all exist; `git log --follow` on `cli.py` reaches the #267 prototype commit `1eabc24c` (37 commits); 462 commits touch the two paths; the tool's `docs/*.md` hold no `#NNN` references, and README line 6 holds the only one (#497).

### Summary

The plan is sound and matches the issue, the Issue Review and the Checkpoint. Its outward steps are correctly gated on the owner, and the extraction is verified before anything is pushed. Before implementation, fix the dropped Python lint hooks, settle whether the tool is a part or a registered root in the design and ADR text, and order the tag after CI is green. The rest are small corrections.

### Recommended Actions

- [ ] Add black and flake8, with the workspace's versions and args, to the new repo's pre-commit; consider a pre-commit CI job.
- [ ] Reword C1/C2: after B5 the tool is a registered project and an external dependency, not a workspace part. Note the Direction pointer row removal for #675.
- [ ] Assign `docs/design.md` line 212 (and the stamp rows 653/1301) to Part C or to #675 explicitly.
- [ ] Move the `v0.1.0` tag after B3 (CI green on `main`).
- [ ] Name the source of the Apache-2.0 LICENSE text.
- [ ] Settle C1's wording rule (hold until B2 vs "is moving to").
- [ ] Fix the garbled pytest line in A5.

## Checkpoint
**When**: 2026-12-05 12:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: plan
**Decision**: revise
**Decided-by**: host (the plan review's seven findings are all fixable in the plan; none changes scope)

Revise the plan for every finding of the Plan Review, with these host decisions (owner may veto):
- C1: one rule. This PR's merge is held until the owner's push step (B2) has happened, so the design text states a fact ("lives in rolker/repos-manifest"), not "is moving to".
- The tool is described as an external dependency that is also a registered project (its own root), not as a part cited by URL. #675 removes the roadmap's Direction pointer row to the tool's roadmap; this PR does not.
- The new repo keeps black and flake8 with the same versions and arguments as the workspace's config, and CI runs pre-commit.
- The tag v0.1.0 is made after CI is green on main, not before.
- The Apache-2.0 text comes from `gh api licenses/apache-2.0 --jq .body`.
- The design.md rows the review lists (the Rules exemption for `tools/repos-manifest/` prose, the stamp rows) go to #675, which removes the directory; this PR leaves them, since the copy stays until then.
- Whether the repo is public or private is asked of the owner at B1.

## Plan Authored
**Status**: complete
**When**: 2026-12-05 13:05 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-674/plan.md` (revision answering the Plan Review and the revise Checkpoint)

Revised for all seven findings: new repo keeps black 23.12.1 and flake8 7.0.0 with the workspace args and CI runs pre-commit; C1/C2 describe the tool as an external dependency and registered project, one wording rule (merge held until B2, "lives in rolker/repos-manifest"); design.md line 212 and stamp rows 653/1301 and the roadmap Direction pointer row go to #675; tag v0.1.0 moves after CI green (B3); LICENSE from `gh api licenses/apache-2.0 --jq .body`; A5 pytest line fixed; public or private asked at B1.

## Plan Review
**Status**: complete
**When**: 2026-12-05 04:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #674 — Spin repos-manifest out to rolker/repos-manifest, with its history
**Plan**: `.agent/work-plans/issue-674/plan.md` at `c1047c27`
**Branch**: `feature/issue-674`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged: small workspace PR plus owner-gated outward steps; #675 separate. |
| Issue alignment | Good | Serves: "Roadmap Path 6, the manifest path; `docs/design.md#registry-and-adapters`" (anchor checked). Follows the revise Checkpoint's seven decisions point by point. |
| File targeting | Good | design.md line 212 and stamp rows 653/1301 assigned to #675 (C4), plus a comment on #675 listing them when the PR opens. |
| Consequences | Good | Consequences row names the Direction pointer row and the design.md rows for #675. |
| Principle alignment | Good | black 23.12.1 / flake8 7.0.0 with the workspace args, and a pre-commit CI job; the tag comes after CI is green (B3). |
| ADR compliance | Good | ADR-0022 example kept as history; the tool is described as an external dependency and registered project, not a part cited by URL. |
| ROS conventions | N/A | Workspace plan. |

### Findings

Each finding of the previous review (plan `e3b90eac`) is answered: 1 black/flake8 and a CI pre-commit job (A6); 2 dependency and registered project, Direction row to #675 (C1, C2, C4); 3 rows 212/653/1301 to #675 (C4); 4 tag after CI green (B2, B3); 5 LICENSE from `gh api licenses/apache-2.0 --jq .body` (A6); 6 one wording rule, merge held until B2, "lives in" (Part C intro); 7 pytest line fixed (A5).

Two minor notes for the implementer. Neither blocks the plan:
1. **[Consequences]** C1 calls the tool a registered project "after B5", but the PR's merge is held only until B2. If it merges between B2 and B5, the text would claim a registration that has not happened. Either hold the merge until B5, or word the registration as planned until B5 is done.
2. **[Principle alignment]** B4's required status checks name "the test jobs of step A6". Also require the new pre-commit job, so the hooks it runs are enforced on PRs.

### Summary

The revision answers all seven findings and follows the revise Checkpoint. Ready for implementation; the two notes can be settled while implementing.

### Recommended Actions

- [ ] Align the C1 registration wording with the merge point (hold until B5, or word it as planned).
- [ ] Include the pre-commit CI job in B4's required status checks.

## Checkpoint
**When**: 2026-12-05 13:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: plan
**Decision**: proceed
**Decided-by**: host (plan review verdict ready; its two notes are taken as below)

Host decisions on the plan review's two notes (owner may veto):
- The PR's merge is held until registration (B5), not only the push (B2), so the design text's "registered project" is a fact when it merges.
- Branch protection (B4) also requires the new repo's pre-commit CI job.

## Implementation
**Status**: complete
**When**: 2026-12-05 05:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-674 at `765f2122`

Part C (this branch, commit `765f2122`):
- `docs/design.md`: Registry and adapters says the tool lives in `rolker/repos-manifest`, an external dependency (`make install-repos-manifest`) and a registered project, not a part, so ADR-0022's rule for parts does not apply; the `tools/repos-manifest` copy, its links, the Direction pointer row, the Rules exemption (line 212) and the stamp rows stay until #675. Documentation layers' citation example is now `docs/manifest/design.md#<section>`. Change-log row added (1583 lines). No Status-key row for the tool exists, so C3 had nothing to change.
- ADR-0022: a Status note (ADR-0008 addendum) that its `tools/repos-manifest` example is a historical path; Context and Decision text untouched.
- `check_design_anchors.sh`: exit 0. No `.agent/scripts/` file changed, so no script suite applies.
- The merge is held until B5 (Checkpoint 13:05).

Part A (extract, nothing pushed, no tag): `/home/roland/agent_workspace/worktrees/workspace/issue-workspace-674/.agent/scratchpad/repos-manifest-extract/extract` (kept for the owner; venvs `venv/` (git-filter-repo a40bce548d2c), `testvenv-3.14/`, `lintvenv/` beside it).
- Pre-checks: no open PR touches `tools/`; the ten named remote branches no longer exist on GitHub and their stale local refs diff empty on the tool paths. Extracted from `main` at `1eb408e9` (cloned from GitHub; the main checkout was not touched).
- `git filter-repo --path tools/repos-manifest/ --path tools/ros-manifest/ --path-rename ...:` with messages kept: 477 commits = 454 non-merge (equal to the workspace's `git log --no-merges` count on the two paths) + 23 merges filter-repo kept (the 462 of the plan is git log's simplified count: 454 + 8 merges). `git log --follow src/repos_manifest/cli.py` reaches 37 commits back to `df42977` "Add ros-manifest own-resolver prototype for #267" (2026-09-16), before #505's rename (`fc8f4f2`). First commit adding README.md: `df42977`. `git ls-files`: README.md, pyproject.toml, docs/ (3), src/ (22), tests/ (104). Token-pattern grep over `git log -p --all`: no hits; gitleaks not installed. No `../../docs` or `../../.agent` links in the docs.
- Tests, Python 3.14.4, git, vcs2l 1.1.7, real colcon, `REPOS_MANIFEST_REQUIRE_COLCON=1 pytest` single process: before the new files `2252 passed in 730.43s`; after them `2252 passed in 738.74s` (0 skipped, 0 failed). Python 3.10: skipped, not installed on this machine (only 3.14); the new repo's CI matrix runs it at B3.
- black 23.12.1 and flake8 7.0.0 with the workspace args: clean, no reformatting. `pre-commit run --all-files` (SKIP=no-commit-to-branch, since the extract is on `main`): all passed after one fix.
- Commits on the extract's `main` after the history: `90e54c2` .gitignore, `62b58d3` LICENSE (gh api licenses/apache-2.0), `0d5fa83` .pre-commit-config.yaml, `1d2fe89` .github/workflows/test.yml (tests 3.10/3.14 + pre-commit job), `16234d5` README install from the git URL at v0.1.0 with and without `[vcs]`, git/colcon needs, the #497 mention cited as "the rename of 2026-11-18", `337eb55` LICENSE end-of-file fix. Folding that last fix into `62b58d3` by rewriting the extract's commits was denied, so it is its own commit.
- B4 ruleset body prepared at `.agent/scratchpad/repos-manifest-extract/b4-ruleset.json`: the workspace uses ruleset `require_pr` (no classic branch protection; `branches/main/protection` returns 404), copied with required checks `tests (Python 3.10)`, `tests (Python 3.14)`, `pre-commit`.

Part B, pending owner checkpoints (none run):
1. `gh repo create rolker/repos-manifest --public --description "Manifest resolver and system manager for ROS 2 projects made of many repos" --disable-wiki` (public or private asked first).
2. In the extract: `git remote add origin git@github.com:rolker/repos-manifest.git && git push -u origin main` (no tag).
3. `gh run list -R rolker/repos-manifest --branch main` and `gh run watch`; when green: `git tag -a v0.1.0 -m "First release from the workspace" && git push origin v0.1.0`, then the README install line from a clean venv.
4. `gh api -X POST repos/rolker/repos-manifest/rulesets --input .agent/scratchpad/repos-manifest-extract/b4-ruleset.json` (body shown to the owner first).
5. `.agent/scripts/register_project.sh <path> --name repos-manifest`, then `project_setting.sh set repos-manifest build="pip install -e .[test]" test=pytest`; checkout location open; `/onboard-project` there.
6. `for n in 498 510 519 532 578 653 663 676; do gh issue transfer $n rolker/repos-manifest -R rolker/agent_workspace; done` after a dry list of titles and labels; mapping table afterwards.
Also pending at PR time: the #675 comment listing the rows left to it (plan C4).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-05 05:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-674 at `e2e17d47`
**Base**: main
**Depth**: Standard (reason: ADR file changed, a governance override trigger)
**Must-fix**: 2 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

Scope: the branch diff (docs/design.md, ADR-0022) and, at the host's request, the extract at `.agent/scratchpad/repos-manifest-extract/extract` (the six commits on top of the history), `b4-ruleset.json` and the pending owner commands. Specialists: governance, plan drift, a Claude adversarial subagent on the extract, cross-model gemini and codex on the branch (both complete). `check_design_anchors.sh`: exit 0. No drift: `origin/main` has no commit on the tool paths since `1eb408e9`.

### Findings
- [x] (must-fix) Branch: design.md now names the project `rolker/repos-manifest` in current prose, which the Rules row "Nothing committed to the workspace names a particular project" does not allow (its exceptions are history, comments, fixtures and `tools/repos-manifest/` prose). Needs a decision: add a narrow exception to that row (the manifest tool's repository, as a dependency), or word the text so it stays within the row; if B1 makes the repo private, the row's "public repository only" also bites (codex) — `docs/design.md:611`, `docs/design.md:212`
- [x] (must-fix) Extract: the hint users see still says `pip install -e '<checkout>/tools/repos-manifest[vcs]'`, a path that does not exist in the new repo; v0.1.0 would ship it. Fix before the push as a commit in the extract: `src/repos_manifest/sync.py:75` (`VCS_HINT`), `tests/test_init_refusals.py:319`, `docs/design.md:426` (the tool's), and `pip install -e tools/repos-manifest[test]` in `tests/conftest.py:49` and `tests/test_vcs_lookup.py:52` — `src/repos_manifest/sync.py:75`
- [x] (suggestion) Branch: the replaced sentence dropped that the Direction section points at `manifest/roadmap.md` (still true, `docs/roadmap.md:217`); say both pointer rows (gemini) — `docs/design.md:614`
- [x] (suggestion) Plan: Part C's intro still says the merge is held until B2; the Checkpoint of 13:05 moved it to B5. Update the plan line so a later reader is not misled (gemini read it as a contradiction) — `.agent/work-plans/issue-674/plan.md`
- [x] (suggestion) Extract: README paragraph about an ignored `tools/ros-manifest/` directory after pulling is monorepo-only; drop it — `README.md:307`
- [x] (suggestion) Extract: workspace-specific mentions in the tool's own text: "the workspace's issue 503" (`docs/design.md:1950`), "the workspace this tool is used from" (`docs/design.md:1167`), "the workspace adapter's version check" (`src/repos_manifest/cli.py:230`); generalize or cite `rolker/agent_workspace#503` — `docs/design.md:1950`
- [x] (suggestion) Extract history: 333 commit subjects carry workspace `#NNN` numbers that will link to the wrong items in the new repo. The host kept messages as decided (Checkpoint); noted only because it cannot change after the push — history (deferred: host decision: commit messages kept as decided at the Checkpoint)
- [x] (suggestion) Extract: the README's `git+https://...@v0.1.0` lines work without credentials only if B1 makes the repo public; if private, the install section needs another line — `README.md:252` (deferred: host decision: the owner decides public or private at B1)
- [x] (suggestion) Extract: `license = { text = "Apache-2.0" }` is setuptools' deprecated table form; `license = "Apache-2.0"` with `setuptools>=77` — `pyproject.toml:12` (deferred: host decision: a packaging change that belongs with the PyPI release, issue 676)

Checked and fine (extract): the ruleset's three contexts match the workflow (`tests (Python 3.10)`, `tests (Python 3.14)`, `pre-commit`); the test job copies the workspace's `validate-repos-manifest` job, green on `main` for these same files (extract base tree equals `origin/main:tools/repos-manifest`); no 3.11+ syntax or APIs in src/tests for the 3.10 leg; no test reads outside the repo root or needs network; black/flake8/generic hooks clean; history holds no real secrets, no `/home/roland`, no host names, only test-fixture passwords; author emails already public in agent_workspace; the private `CCOMJHC/ccomjhc_project11` URL in fixtures is already public in agent_workspace. Rejected: gemini's "registered project before B5" (the Checkpoint holds the merge until B5) and "#675 flips rather than removes the links" (wording, no fact wrong).

## Implementation
**Status**: complete
**When**: 2026-12-05 05:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-674 at `0d7a6507`
**Addressed**: Local Review (Pre-Push) at `e2e17d47` (2026-12-05 05:36 -05:00)
**Commits**: 6a68b3cc, 549bac8a, 91bf8ad4, 0d7a6507; extract (scratchpad, not pushed): ac0b1b6, 8da6b08, c3fbddf
**Decided-by**: host, owner may veto (rewording over an exception to the Rules row; which suggestions to take; three deferrals)

### Actions
- [x] (must-fix) design.md no longer names the tool's repository: the Registry and adapters bullet and its change-log row say it lives in a repository of its own that is registered as a project; the ADR-0022 note reworded the same way; no exception added to the Rules row — `docs/design.md:610`, `docs/design.md:1529`, `docs/decisions/0022-a-part-owns-its-inside.md:11`
- [x] (must-fix) Extract: the five `tools/repos-manifest` install hints now say `pip install -e '<checkout>[vcs]'` / `pip install -e '.[test]' in the checkout`; a re-grep of the extract tree finds no `tools/repos-manifest` or `tools/ros-manifest` left — `src/repos_manifest/sync.py:75`, `tests/test_init_refusals.py:319`, `docs/design.md:426`, `tests/conftest.py:49`, `tests/test_vcs_lookup.py:52`
- [x] (suggestion) Direction pointer to both roadmaps restored — `docs/design.md:619`
- [x] (suggestion) Plan Part C: merge held until B5, and the wording rule no longer names the repository — `.agent/work-plans/issue-674/plan.md:48`
- [x] (suggestion) Extract README: the `tools/ros-manifest/` paragraph dropped — `README.md:307`
- [x] (suggestion) Extract: "the workspace this tool is used from", the workspace's validate and issue 503, and the cli.py comment now read without the workspace — `docs/design.md:1167`, `docs/design.md:1950`, `src/repos_manifest/cli.py:230`
- [x] (suggestion) Workspace #NNN in extract commit subjects — history (deferred: host decision, messages kept as decided at the Checkpoint)
- [x] (suggestion) git+https install lines if private — `README.md:252` (deferred: host decision, owner decides public or private at B1)
- [x] (suggestion) pyproject license form — `pyproject.toml:12` (deferred: host decision, belongs with the PyPI release, issue 676)

### Checks
- Extract, testvenv-3.14, single process, REPOS_MANIFEST_REQUIRE_COLCON=1: `2252 passed in 725.48s (0:12:05)`, 0 skipped, 0 failed. black rejoined one line of tests/test_vcs_lookup.py while the suite ran (c3fbddf, formatting only).
- Extract `pre-commit run --all-files` (SKIP=no-commit-to-branch, extract on main): all passed after that black fix.
- Workspace: docs and plan only, no script changed, so no script suite; check-design-anchors passed in the commit hooks.
- Nothing pushed, tagged or created on GitHub; the main checkout untouched.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-05 05:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-674 at `37a55fea`
**Base**: main
**Depth**: Standard (reason: ADR file changed, a governance override trigger; fix round classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 2 | **Ship**: recommended — no must-fix findings

Scope: the branch diff and, as in round 1, the extract (new commits `ac0b1b6`, `8da6b08`, `c3fbddf`; tree clean) and `b4-ruleset.json` (unchanged, contexts still match). Cross-model gemini and codex on the branch, both complete.

Round 1 findings checked against the fixes:
- Project-name rule: no added line in the branch names `rolker/` (grep of the diff); design.md, its change-log row and the ADR-0022 note say "a repository of its own". Fixed.
- Install hint: `VCS_HINT`, the tool's design table, `test_init_refusals.py`, `conftest.py`, `test_vcs_lookup.py` now say `'<checkout>[vcs]'` / `'.[test]' in the checkout`; a grep of src, tests, docs and README finds no `tools/repos-manifest` or `tools/ros-manifest` (only the ignored, untracked `egg-info`). The implementer's run: 2252 passed, pre-commit clean. Fixed.
- Direction pointer, plan B5 wording, README paragraph, workspace mentions in the tool: fixed as listed in the Implementation entry.
- History `#NNN`, private-repo install lines, `pyproject` license form: deferred by host decision; accepted.

Rejected from cross-model: gemini's four wording suggestions (transitional wording already says the copy stays until #675; the Direction sentence is the one round 1 asked for; registration is held to B5 by the Checkpoint).

### Findings
- [ ] (suggestion) The #674 change-log row records 1583 lines; `wc -l docs/design.md` is 1584 (codex) — `docs/design.md:1530`

## Checkpoint
**When**: 2026-12-05 14:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: publish
**Decision**: publish
**Decided-by**: host (round 2 approved, 0 must-fix; the one suggestion, a line count in the change-log row, goes to triage)

## Integrated Review
**Status**: complete
**When**: 2026-12-05 05:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #709 at `8302c0d`
**Sources**: 2 (Local Review (Pre-Push) @ `37a55fe` and its round 2, covering `8302c0d` via bookkeeping; CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

No pull-request reviews or conversation comments (no Copilot review requested, as the loop intends). The CI rollup had no check-run on the head when read, about a minute after the pull request opened; recorded as pending, and the merge gate checks CI.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `37a55fe`, covers `8302c0d` via bookkeeping) The #674 change-log row records 1583 lines; `wc -l docs/design.md` gives 1584 at the head. Commit `549bac8a` (the Direction-pointer sentence) added a line without updating the count. Fix: change the row's Lines cell to 1584 — `docs/design.md`

### False positives

## Implementation
**Status**: complete
**When**: 2026-12-05 06:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #709 at `32f80771`
**Addressed**: Integrated Review at `8302c0d` (2026-12-05 05:56 -05:00)
**Commits**: 32f80771

### Actions
- [x] The #674 change-log row's line count is now 1584, matching `wc -l docs/design.md` — `docs/design.md:1530`

### Checks
- check-design-anchors passed on the commit; docs only, no script suite applies. The extract was not touched; nothing pushed.

## Local Review
**Status**: complete
**When**: 2026-12-05 06:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #709 at `973909a5`
**Depth**: Standard (reason: ADR file changed, a governance override trigger; fix round classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 2

Since the round-2 pre-push review (`37a55fea`) only `32f80771` changed a doc: the #674 change-log row now says 1584, which `wc -l docs/design.md` confirms. The rest is progress entries. The extract is out of scope (pushed). PR: no reviews, no comments, no checks (the workspace's validate workflow runs on `main` and on schedule, not on pull requests). Cross-model gemini and codex on the PR (`--issue 674`, since the body says "part of #674"), both complete. Rejected: gemini's must-fix on the Direction sentence (true until #675, and the line before already says the pointer row stays until #675; round 1 asked for it), its "historical path" wording and B5 points (merge held to B5 by the Checkpoint).

### Findings
- [ ] (suggestion) "#675 removes it and these references with it" groups the links into the tool's design and Commands with the Direction pointer row; the plan says #675 points the links at the tool's repository and removes the row. Say the two outcomes separately (codex, gemini) — `docs/design.md:619`
- [ ] (suggestion) The links called "its own design" go to the copy in `tools/repos-manifest`, which can fall behind the tool's repository until #675; say they are the copy's (codex, gemini) — `docs/design.md:615`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 06:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #709 at `47cd770`
**Sources**: 2 (Local Review @ `973909a`, covering `47cd770` via bookkeeping; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments (no Copilot review requested). No check-run on the head: the workspace's validate workflow runs on pushes to main, not on pull requests. The pre-push round-2 finding (change-log row 1583 vs 1584) was fixed in `32f80771` and its entry is now stale.

### Findings
- [x] (suggestion, Local Review @ `973909a`, covers `47cd770` via bookkeeping) "#675, which removes it and these references with it" lumps two different outcomes: per the plan (Consequences, line 75; Risks, line 100), #675 repoints the links to the tool's design and Commands at the tool's repository and removes the roadmap's Direction pointer row and the copy. Fix: say the two outcomes separately, links repointed, the copy and the pointer row removed — `docs/design.md`
- [x] (suggestion, Local Review @ `973909a`, covers `47cd770` via bookkeeping) "Its format, its commands ... are in its own design" links to `tools/repos-manifest/docs/design.md`, the workspace copy, which can fall behind the tool's repository until #675 (plan Risks, line 102: changes in that window land in the new repo). Fix: say the links go to the copy's design, kept until #675 — `docs/design.md`

### False positives

## Checkpoint
**When**: 2026-12-05 06:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (two wording findings in docs/design.md, both valid)

## Implementation
**Status**: complete
**When**: 2026-12-05 06:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #709 at `068b516a`
**Addressed**: Integrated Review at `47cd770` (2026-12-05 06:53 -05:00)
**Commits**: 068b516a

### Actions
- [x] #675's two outcomes said separately: it points the links to the tool's design and Commands at the tool's repository, and removes the copy and the Direction pointer row; the #674 change-log row now says the same — `docs/design.md:619`, `docs/design.md:1531`
- [x] The links are said to go to the design of the copy in `tools/repos-manifest`, which stays until #675 and can fall behind the tool's repository — `docs/design.md:615`

### Checks
- The paragraph grew by one line; the #674 change-log row counts 1585, matching `wc -l docs/design.md`. check-design-anchors passed on the commit; docs only, no script suite applies. Extract and main checkout untouched; nothing pushed.

## Local Review
**Status**: complete
**When**: 2026-12-05 06:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #709 at `ec830d4b`
**Depth**: Standard (reason: ADR file changed, a governance override trigger; fix round classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 3

New since the last entry: `068b516a` (docs/design.md). Both suggestions of that entry are answered: #675's two outcomes are stated separately (links repointed; copy and Direction row removed), and the links are said to go to the copy's design. The unrequested change-log row rewording was checked: it says the same as the bullet (links until #675 repoints them, the rest until #675 removes them) and is needed, since the old row said #675 removes the links. `wc -l docs/design.md` = 1585, as the row says; `check_design_anchors.sh` exit 0; local HEAD equals the PR head. Cross-model gemini and codex on the PR, both complete. Rejected: gemini's must-fix on #675 linking the tool's repository against the project-names Rules row (that is #675's design question, not a claim this PR makes wrong; carried below as a note for #675), its must-fix that #675's list omits repointing `make install-repos-manifest` (the text states today's install source correctly; the Makefile is in #675's list in the plan; carried as a suggestion), and the repeated "historical path" wording.

### Findings
- [ ] (suggestion) "points at both roadmaps, manifest support's and the tool's": the Direction row points at the copy's roadmap in `tools/repos-manifest`, as the links now say for the design (codex, gemini) — `docs/design.md:620`
- [ ] (suggestion) The list of what #675 does could also name repointing `make install-repos-manifest` off the copy (gemini) — `docs/design.md:619`
- [ ] (suggestion) For #675, not this PR: links "at the tool's repository" name the project in workspace prose; #675 needs either a Rules-row exception for it or links that avoid the name. Add to the #675 comment (gemini) — `docs/design.md:212`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 06:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #709 at `79a566f`
**Sources**: 2 (Local Review @ `ec830d4`, covering `79a566f` via bookkeeping; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments (no Copilot review requested). No check-run on the head: the workspace's validate workflow does not run on pull requests. The two findings of the previous Integrated Review were fixed in `068b516a`.

### Findings
- [x] (suggestion, Local Review @ `ec830d4`, covers `79a566f` via bookkeeping) "points at both roadmaps, manifest support's and the tool's": the Direction pointer row (`docs/roadmap.md:216`) names `tools/repos-manifest/docs/roadmap.md`, the copy's roadmap, not the tool repository's. Fix: say the row points at the copy's roadmap, as the design links now say — `docs/design.md`
- [x] (suggestion, Local Review @ `ec830d4`, covers `79a566f` via bookkeeping) The sentence on what #675 does names repointing the links and removing the copy and the pointer row, but not `make install-repos-manifest`, which the previous sentence says installs from the copy and which has to change once the copy is removed. Fix: add that #675 repoints `make install-repos-manifest` off the copy — `docs/design.md`

### False positives
- (Local Review @ `ec830d4`) Links "at the tool's repository" name the project in workspace prose, so #675 needs a Rules-row exception or links that avoid the name — out of scope for this PR, not a false positive: the links this PR writes point at the in-workspace copy, so the concern arises only in #675's change; the host parked it in the inbox for #675.

## Checkpoint
**When**: 2026-12-05 06:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (two wording findings in docs/design.md, both valid; the third is parked for #675)

## Implementation
**Status**: complete
**When**: 2026-12-05 06:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #709 at `50e943f3`
**Addressed**: Integrated Review at `79a566f` (2026-12-05 06:57 -05:00)
**Commits**: 50e943f3

### Actions
- [x] The Direction section is said to point at manifest support's roadmap and the copy's roadmap in `tools/repos-manifest`, and the pointer row #675 removes is the copy's roadmap's — `docs/design.md:621`
- [x] What #675 does now includes repointing `make install-repos-manifest` off the copy — `docs/design.md:620`

### Checks
- The paragraph grew by one line; the #674 change-log row counts 1586, matching `wc -l docs/design.md`; the tool's repository is not named. check-design-anchors passed on the commit; docs only, no script suite applies. Extract and main checkout untouched; nothing pushed.

## Local Review
**Status**: complete
**When**: 2026-12-05 07:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #709 at `a93c7aff`
**Depth**: Standard (reason: ADR file changed, a governance override trigger; fix round classified on the whole diff)
**Must-fix**: 2 | **Suggestions**: 3

New since the last entry: `50e943f3` (docs/design.md); both suggestions of the previous Integrated Review are answered (Direction row named as the copy's roadmap; #675 repoints `make install-repos-manifest`). Checked: ADR-0022 decisions 6 and 8 say what the note and bullet claim; Makefile installs from the copy (`pip install -e tools/repos-manifest`); `wc -l docs/design.md` = 1586 as the row says; `check_design_anchors.sh` exit 0; the tool's repository is not named. Not yet registered in `.agent/projects.local` (merge held to B5 by the Checkpoint, so not a finding). Cross-model gemini and codex on the PR (`--issue 674`), both complete; Claude adversarial subagent complete. Rejected: gemini's must-fix that #675 linking the tool's repository breaks the Rules row (parked for #675), its install-source qualifier and the line-count and ADR checks (verified).

### Findings
- [x] (must-fix) "Until then the roadmap's Direction section points at two roadmaps": the pointer table (`docs/roadmap.md:214-218`) has three, `docs/agent-cli/roadmap.md` included; say the two manifest pointers without a total (codex) — `docs/design.md:621`
- [x] (must-fix) Change-log row says "the setup-stamp rows stay until #675 removes them": #675 keeps the `repos-manifest.done` stamp (it changes what it installs), so the rows at `docs/design.md:661` and `:1309` stay true; drop them from the list (Claude adversarial, lead) — `docs/design.md:1532`
- [x] (suggestion) The row also says #675 removes the Rules project-names exception, which #675's body does not list, and no comment on #675 lists it or the other design.md rows the plan (line 53) promised to add when the PR opened; post that comment — `docs/design.md:1532` (deferred: row reworded as a fact about the copy (the exemption is moot once the copy goes); the comment on #675 is the owner's to post)
- [x] (suggestion) "Its order of work is in its own roadmap (#486)" does not say it is the copy's roadmap, as the design links now say — `docs/design.md:618`
- [x] (suggestion) ADR-0022 note "named in the Context": the Context names `tools/ros-manifest/docs/` with `tools/repos-manifest` only in a parenthesis; accurate but loose (wording only) — `docs/decisions/0022-a-part-owns-its-inside.md:11`

## Implementation
**Status**: complete
**When**: 2026-12-05 07:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #709 at `5fa9f48f`
**Addressed**: Local Review at `a93c7aff` (2026-12-05 07:03 -05:00)
**Commits**: c7e7bf13, 5fa9f48f

### Actions
- [x] The pointer-table sentence names the two manifest roadmaps without a total — `docs/design.md:622`
- [x] Change-log row drops the setup-stamp rows (#675 keeps the `repos-manifest.done` step) — `docs/design.md:1532`
- [x] Change-log row: the Rules project-names exception is worded as a fact about the copy (moot once the copy goes), not a claim about #675 — `docs/design.md:1532` (deferred: the comment on #675 is the owner's to post)
- [x] "its own roadmap (#486)" now says it is the copy's roadmap, `tools/repos-manifest/docs/roadmap.md` — `docs/design.md:618`
- [x] ADR-0022 note says the Context names `tools/ros-manifest/docs/` (later `tools/repos-manifest`) and decision 6's example cites it — `docs/decisions/0022-a-part-owns-its-inside.md:11`

Final read: the manifest-tool paragraph and the #674 row were checked against `docs/roadmap.md` (pointer table, three rows), the `Makefile` (`repos-manifest.done` installs editable from the copy), and #675's body (repoints the install, removes the copy and the pointer row, links by URL); no other wrong fact found. Change-log line count equals `wc -l docs/design.md` (1586). Suites: none run (doc-only change; anchor hook passed on both commits).

## Local Review
**Status**: complete
**When**: 2026-12-05 07:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #709 at `0125150c`
**Depth**: Standard (reason: ADR file changed, a governance override trigger; fix round classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 1

New since the last entry: `c7e7bf13` (docs/design.md) and `5fa9f48f` (ADR-0022). Both must-fixes are answered: the pointer-table sentence names the two manifest roadmaps without a total (the table has three rows), and the change-log row no longer says #675 removes the setup-stamp rows. The suggestions are answered too: the copy's roadmap is named, the ADR note says what the Context names, and the Rules exception is worded as moot once the copy goes. The #675 comment is deferred to the owner. Checked: `wc -l docs/design.md` = 1586 as the row says; `check_design_anchors.sh` exit 0; local HEAD equals the PR head; the tool's repository is still not named. Cross-model gemini and codex on the PR (`--issue 674`), both complete. Rejected from gemini: the #675 repository-link must-fix (parked for #675), the install-source qualifier (rejected in earlier rounds), the B5 precondition (the Checkpoint holds the merge until B5), and the Status-key row (none exists, verified in an earlier round). Also rejected from gemini: the change-log scope point (the row now states a true fact about the Rules row) and the "registered, so not a part" wording (defensible, since a registered project is a root).

### Findings
- [ ] (suggestion) "that repository is registered as a project": the registry is per machine (`docs/design.md:463`), so a fresh clone does not have it registered; consider "registered as a project where it is used" or similar (codex; wording only) — `docs/design.md:612`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 07:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #709 at `385c509`
**Sources**: 2 (Local Review @ `0125150`, covering `385c509` via bookkeeping; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments (no Copilot review requested). No check-run on the head: the workspace's validate workflow does not run on pull requests. The previous Integrated Review's two findings were fixed in `c7e7bf13`; its out-of-scope item stays parked for #675.

### Findings
- [x] (suggestion, wording, Local Review @ `0125150`, covers `385c509` via bookkeeping) "that repository is registered as a project" reads as a fact true everywhere, but the registry is per machine (`.agent/projects.local`, gitignored, `docs/design.md:463`), so a fresh clone or another machine does not have it registered. The point the sentence needs, that the tool is a root of its own and not a part, holds either way. Fix: say it is a project, registered where it is used (or similar) — `docs/design.md`

### False positives

## Checkpoint
**When**: 2026-12-05 07:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (one wording finding: the registry is per machine)

## Implementation
**Status**: complete
**When**: 2026-12-05 07:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #709 at `ed32cbc1`
**Addressed**: Integrated Review at `385c509` (2026-12-05 07:08 -05:00)
**Commits**: ed32cbc1

### Actions
- [x] "that repository is registered as a project" reworded: a project of its own, registered where it is used (the registry is per machine), still a root and not a part; the same wording fixed in the #674 change-log row and ADR-0022's Status note — `docs/design.md:612`, `docs/design.md:1532`, `docs/decisions/0022-a-part-owns-its-inside.md:14`

Change-log line count still equals `wc -l docs/design.md` (1586). Suites: none run (doc-only change).

## Local Review
**Status**: complete
**When**: 2026-12-05 07:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #709 at `24e4d0e7`
**Depth**: Standard (reason: ADR file changed, a governance override trigger; fix round classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 1

New since the last entry: `ed32cbc1` rewords "registered as a project" to "a project of its own, registered where it is used" in docs/design.md:612, the #674 change-log row and the ADR-0022 note, answering the last entry's suggestion. Checked: `wc -l docs/design.md` = 1586 as the row says; `check_design_anchors.sh` exit 0; local HEAD equals the PR head; the tool's repository is not named. Cross-model gemini and codex on the PR (`--issue 674`), both complete. Rejected as repeats of earlier rounds (gemini): the #675 repository-link must-fix (parked for #675), the change-log Rules clause, the install-source qualifier and the B5 precondition. Rejected as new but not worth a change: gemini's point on marking `tools/ros-manifest/docs/` historical (the note already says "later `tools/repos-manifest`"), and codex's point on documenting the sit-rep's handling of the interim pointer (true until #675, and the text already says the row stays until then).

### Findings
- [ ] (suggestion) "registered where it is used" reads as if a workspace that only installs the tool through `make install-repos-manifest` registers its repository; registration is for a checkout where the tool is worked on (plan B5). "registered where it is developed" or "where it is worked on" says that (gemini and codex both) — `docs/design.md:612`, `docs/design.md:1532`, `docs/decisions/0022-a-part-owns-its-inside.md:14`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 07:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #709 at `ae808ff`
**Sources**: 2 (Local Review @ `24e4d0e` (covers ae808ff via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No GitHub reviews or conversation comments on the PR; no check-runs on the head (the workspace validate workflow does not run on pull requests). The four older Local Review entries the helper lists as stale (37a55fe, 973909a, ec830d4, 0125150) were followed by fix rounds and re-reviews; the latest Local Review re-read the whole diff and rejected their repeats. The parked item (naming the tool's repository, a #675 matter) stays out of scope.

### Findings
- [x] (suggestion, Local Review @ 24e4d0e; gemini and codex agree) "registered where it is used" can be read as every workspace that installs the tool through `make install-repos-manifest` registering its repository; registration (plan B5) is for the checkout where the tool is worked on. Replace with "registered where it is worked on" at `docs/design.md:613`, the #674 change-log row `docs/design.md:1532`, and `docs/decisions/0022-a-part-owns-its-inside.md:14`; recheck the row's line count after the edit — `docs/design.md`, `docs/decisions/0022-a-part-owns-its-inside.md`

### False positives

## Checkpoint
**When**: 2026-12-05 07:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: findings
**Decision**: address
**Decided-by**: host (one wording finding: registered where it is worked on)

## Implementation
**Status**: complete
**When**: 2026-12-05 07:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #709 at `3b9f0a46`
**Addressed**: Integrated Review at `ae808ff` (2026-12-05 07:12 -05:00)
**Commits**: 3b9f0a46

### Actions
- [x] "registered where it is used" replaced with "registered where it is worked on" — `docs/design.md:613`, `docs/design.md:1532`, `docs/decisions/0022-a-part-owns-its-inside.md:14`

Change-log line count still equals `wc -l docs/design.md` (1586). Suites: none run (doc-only change).

## Local Review
**Status**: complete
**When**: 2026-12-05 07:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #709 at `94d3f4df`
**Depth**: Standard (reason: ADR file changed, a governance override trigger; fix round classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 1

New since the last entry: `3b9f0a46` changes "registered where it is used" to "registered where it is worked on" in all three places (two in docs/design.md, one in ADR-0022; no "where it is used" left), answering the last entry's suggestion. Checked: `wc -l docs/design.md` = 1586 as the row says; `check_design_anchors.sh` exit 0; local HEAD equals the PR head; the tool's repository is not named. Cross-model gemini and codex on the PR (`--issue 674`), both complete, no fact found wrong. Rejected as repeats of earlier rounds (gemini): #675's repository links (parked for #675), the change-log Rules clause, the install-source qualifier, and the `tools/ros-manifest/docs/` historical-path point. Codex's point on the #675 checklist comment is already known (deferred to the owner).

### Findings
- [ ] (suggestion) The note calls itself "an addendum under ADR-0008", but ADR-0008's permitted list is a Status note naming a related ADR, a References section, and link/typo fixes; this note is a status fact with a design link, with no precedent in docs/decisions. It passes ADR-0008's "how to tell" test (the decision is unchanged), so this is a fit question rather than a wrong fact; drop the label or keep it as the owner prefers (codex; wording only) — `docs/decisions/0022-a-part-owns-its-inside.md:11`

## Integrated Review
**Status**: complete
**When**: 2026-12-05 07:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #709 at `75f45c0`
**Sources**: 2 (Local Review @ `94d3f4d` (covers 75f45c0 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No GitHub reviews or conversation comments on the PR; no check-runs on the head (the workspace validate workflow does not run on pull requests). The previous Integrated Review's one finding ("registered where it is used") is fixed in `3b9f0a46` and confirmed by the Local Review @ 94d3f4d. The older stale Local Review entries were ruled on in earlier rounds. The #675 checklist comment stays deferred to the owner; naming the tool's repository stays with #675.

### Findings
- [x] (suggestion, Local Review @ 94d3f4d; codex) Whether the ADR-0022 note keeps the label "an addendum under ADR-0008" — decided, no change: keep the label. The note passes ADR-0008's test (the decision is unchanged); host decision, the owner may veto — `docs/decisions/0022-a-part-owns-its-inside.md`

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-05 07:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #709 at `5ea54966`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Codex (EXIT=0) raised one suggestion: confirm the full cutover checklist (CI, scripts, tests) is recorded on #675 before merge. Lead checked #675's body: it lists the Makefile, adapter, CI job, roadmaps, the scripts and tests that name the path, and the removal, so the finding is already met and was dropped. Codex reported check_design_anchors.sh passing; lead confirmed docs/manifest/design.md exists and design.md is 1586 lines (matches the change-log row).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-05 08:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #709 at `6f704c5`
**Sources**: 2 (Local Review @ `5ea5496` (cold read, codex; covers 6f704c5 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No GitHub reviews or conversation comments on the PR; no check-runs on the head (the workspace validate workflow does not run on pull requests). The cold read approves with no findings: its one suggestion (record the cutover checklist on #675) was dropped by the reviewer because #675's body already lists it. The previous Integrated Review's decision (keep the ADR-0008 addendum label) stands. Step B5, which this PR's merge was held for, is done: the tool's repository is cloned at ~/src/repos-manifest (origin rolker/repos-manifest) and registered as project repos-manifest (`.agent/projects.d/repos-manifest` exists). The #675 checklist comment stays deferred to the owner.

### Findings

### False positives

## Checkpoint
**When**: 2026-12-05 15:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: merge
**Decision**: merge
**Decided-by**: owner

Owner answered "Merge (Recommended)" for PR 709. Owner steps done before it: repo created public and history pushed, CI green, v0.1.0 tagged, main protected, registered at ~/src/repos-manifest. Still to do: transfer the eight tool issues (B6), and #675.
