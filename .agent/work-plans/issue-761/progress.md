---
issue: 761
---

# Issue #761 — Add the Apache-2.0 license to agent_workspace

## Issue Review
**Status**: complete
**When**: 2026-12-16 11:25 -05:00
**By**: claude-code (claude-sonnet-5-5)

**Issue**: #761

### Scope Assessment

**Well-scoped?** Yes. Two files change (a new `LICENSE`, a license statement in `README.md`) and one check precedes them; one pull request.
**Right repo?** Yes. The files sit at the root of `agent_workspace`.
**Serves**: Workspace goals, the README goal that others can clone and set the workspace up (and "A safeguard has to earn its cost" for the minimal form) -- `docs/design.md#the-design`: no design section is touched, a license is a repository fact.
**Design picture?** No change. `docs/design.md` mentions license headers only as an `audit-project` hygiene item (line 339); no design text needs updating.
**Dependencies**: none identified. Decision settled by the owner 2026-12-16: Apache-2.0, line "Copyright 2026 Roland Arsenault and contributors".

### Copied-material check (the issue's "What to check first")

**Result: no copied material from any third-party project found. Every shared run is with `ros2_agent_workspace`, the owner's own earlier project. No notice beyond the standard Apache-2.0 text is required.**

Method. Compared every tracked file of this worktree (657 listed, 314 text files read; `.agent/work-plans/` left out, the inspiration digests included) with the local copies in `.agent/scratchpad/inspiration/` (14 clones: agent-orchestrator, cc-harness-skills, ccswarm, claude-code, diffx, engram, gstack, harness, harness-starter-kit, overstory, project-codeguard, ros2_agent_workspace, superpowers, worktrunk). The clones were treated as data: read only, nothing run from them, Python run with `-I` from outside them. Lines were whitespace-normalised. Three tests:
- shared runs: any 5 consecutive non-blank lines that also appear consecutively in another project's file (at least 4 of the 5 being non-trivial: 20 or more characters, containing letters, not a shebang, import, `set -`, or comment-only starter);
- share: files with 8 or more distinct identical non-trivial lines making up over 30% of the file;
- single long lines: any identical line of 60 or more characters, excluding `ros2_agent_workspace`.
The digests were also searched for blockquotes or quoted strings over 150 characters.

Results.
- Shared runs with any project other than `ros2_agent_workspace`: **none**. Share test: **none** for any project.
- Single long-line matches against the other 13 clones: 22, all comment dividers (`# -----...`, `# =====...`) in `review_viewer.py`, `session_start_project_layer.sh` and `Makefile` against gstack `bin/gstack-skill-start` and superpowers `scripts/sync-to-codex-plugin.sh`. Boilerplate, not matches.
- Digests: no long verbatim quotes (no blockquote line or quoted string over 150 characters).
- `ros2_agent_workspace` (the owner's own earlier project; its local copy has no `LICENSE` file, so there is no third-party license to comply with): 89 file pairs share runs, as expected of a fork. Our file:line ~ their file:line of the first run, with the number of shared 5-line windows:
- `.agent/AGENT_ONBOARDING.md:93` ~ `.agent/AGENT_ONBOARDING.md:109` (1 shared 5-line windows)
- `.agent/AI_IDENTITY_STRATEGY.md:1` ~ `.agent/AI_IDENTITY_STRATEGY.md:1` (40 shared 5-line windows)
- `.agent/AI_RULES.md:1` ~ `.agent/AI_RULES.md:1` (3 shared 5-line windows)
- `.agent/WORKFORCE_PROTOCOL.md:1` ~ `.agent/WORKFORCE_PROTOCOL.md:1` (11 shared 5-line windows)
- `.agent/hooks/check-branch-updates.py:13` ~ `.agent/hooks/check-branch-updates.py:13` (10 shared 5-line windows)
- `.agent/hooks/verify-issue-branch.py:15` ~ `.agent/hooks/verify-issue-branch.py:21` (8 shared 5-line windows)
- `.agent/knowledge/principles_review_guide.md:1` ~ `.agent/knowledge/principles_review_guide.md:1` (7 shared 5-line windows)
- `.agent/knowledge/review_depth_classification.md:23` ~ `.agent/knowledge/review_depth_classification.md:49` (5 shared 5-line windows)
- `.agent/knowledge/vscode_setup.md:93` ~ `.agent/knowledge/vscode_setup.md:168` (11 shared 5-line windows)
- `.agent/project_types/single_project/sync.py:42` ~ `.agent/scripts/sync_repos.py:102` (4 shared 5-line windows)
- `.agent/scripts/_agy_review.sh:5` ~ `.agent/scripts/_agy_review.sh:5` (122 shared 5-line windows)
- `.agent/scripts/_agy_review.sh:133` ~ `.agent/scripts/_cli_review.sh:144` (2 shared 5-line windows)
- `.agent/scripts/_cli_review.sh:172` ~ `.agent/scripts/_agy_review.sh:107` (2 shared 5-line windows)
- `.agent/scripts/_cli_review.sh:15` ~ `.agent/scripts/_cli_review.sh:12` (217 shared 5-line windows)
- `.agent/scripts/_plan_approach.py:1` ~ `.agent/scripts/_plan_approach.py:1` (75 shared 5-line windows)
- `.agent/scripts/_resolve_default_branch.sh:6` ~ `.agent/scripts/_resolve_default_branch.sh:5` (39 shared 5-line windows)
- `.agent/scripts/_resolve_work_plans_dir.sh:6` ~ `.agent/scripts/_resolve_work_plans_dir.sh:5` (27 shared 5-line windows)
- `.agent/scripts/_worktree_helpers.sh:1333` ~ `.agent/scripts/_worktree_helpers.sh:305` (13 shared 5-line windows)
- `.agent/scripts/_worktree_helpers.sh:575` ~ `.agent/scripts/worktree_enter.sh:137` (4 shared 5-line windows)
- `.agent/scripts/_worktree_helpers.sh:575` ~ `.agent/scripts/worktree_remove.sh:157` (4 shared 5-line windows)
- `.agent/scripts/agent:96` ~ `.agent/scripts/agent:107` (1 shared 5-line windows)
- `.agent/scripts/check_branch_updates.sh:108` ~ `.agent/scripts/check_branch_updates.sh:38` (40 shared 5-line windows)
- `.agent/scripts/configure_git_identity.sh:35` ~ `.agent/scripts/configure_git_identity.sh:25` (6 shared 5-line windows)
- `.agent/scripts/configure_git_identity.sh:35` ~ `.agent/scripts/set_git_identity_env.sh:29` (3 shared 5-line windows)
- `.agent/scripts/cross_model_review.sh:3` ~ `.agent/scripts/cross_model_review.sh:3` (533 shared 5-line windows)
- `.agent/scripts/dashboard.sh:12` ~ `.agent/scripts/dashboard.sh:12` (49 shared 5-line windows)
- `.agent/scripts/detect_agent_identity.sh:9` ~ `.agent/scripts/detect_agent_identity.sh:10` (24 shared 5-line windows)
- `.agent/scripts/detect_cli_env.sh:10` ~ `.agent/scripts/detect_cli_env.sh:9` (29 shared 5-line windows)
- `.agent/scripts/discover_governance.sh:43` ~ `.agent/scripts/discover_governance.sh:24` (10 shared 5-line windows)
- `.agent/scripts/fetch_pr_reviews.sh:11` ~ `.agent/scripts/fetch_pr_reviews.sh:6` (37 shared 5-line windows)
- `.agent/scripts/framework_config.sh:16` ~ `.agent/scripts/framework_config.sh:6` (3 shared 5-line windows)
- `.agent/scripts/generate_make_skills.sh:12` ~ `.agent/scripts/generate_make_skills.sh:12` (30 shared 5-line windows)
- `.agent/scripts/gh_create_issue.sh:12` ~ `.agent/scripts/gh_create_issue.sh:9` (13 shared 5-line windows)
- `.agent/scripts/gh_create_pr.sh:306` ~ `.agent/scripts/gh_create_issue.sh:221` (3 shared 5-line windows)
- `.agent/scripts/lib/git_helpers.sh:13` ~ `.agent/scripts/lib/git_helpers.sh:10` (11 shared 5-line windows)
- `.agent/scripts/lib/workspace.py:43` ~ `.agent/scripts/lib/workspace.py:51` (6 shared 5-line windows)
- `.agent/scripts/lock.sh:14` ~ `.agent/scripts/lock.sh:4` (7 shared 5-line windows)
- `.agent/scripts/pr_status.sh:101` ~ `.agent/scripts/pr_status.sh:156` (38 shared 5-line windows)
- `.agent/scripts/progress_append.sh:9` ~ `.agent/scripts/progress_append.sh:6` (22 shared 5-line windows)
- `.agent/scripts/progress_read.py:25` ~ `.agent/scripts/progress_read.py:21` (62 shared 5-line windows)
- `.agent/scripts/revert_feature.sh:4` ~ `.agent/scripts/revert_feature.sh:4` (28 shared 5-line windows)
- `.agent/scripts/set_git_identity_env.sh:52` ~ `.agent/scripts/configure_git_identity.sh:21` (5 shared 5-line windows)
- `.agent/scripts/set_git_identity_env.sh:34` ~ `.agent/scripts/set_git_identity_env.sh:17` (38 shared 5-line windows)
- `.agent/scripts/tests/test_cross_model_review.sh:31` ~ `.agent/scripts/tests/test_cross_model_review.sh:32` (1863 shared 5-line windows)
- `.agent/scripts/tests/test_progress_append.sh:37` ~ `.agent/scripts/tests/test_progress_append.sh:25` (74 shared 5-line windows)
- `.agent/scripts/tests/test_progress_read.py:32` ~ `.agent/scripts/tests/test_progress_read.py:18` (146 shared 5-line windows)
- `.agent/scripts/tests/test_sync_gitbug.sh:25` ~ `.agent/scripts/tests/test_cross_model_review.sh:16` (4 shared 5-line windows)
- `.agent/scripts/unlock.sh:4` ~ `.agent/scripts/unlock.sh:4` (2 shared 5-line windows)
- `.agent/scripts/worktree_create.sh:1201` ~ `.agent/scripts/worktree_create.sh:784` (20 shared 5-line windows)
- `.agent/scripts/worktree_enter.sh:509` ~ `.agent/scripts/worktree_enter.sh:203` (5 shared 5-line windows)
- `.agent/scripts/worktree_enter.sh:513` ~ `.agent/scripts/worktree_remove.sh:238` (1 shared 5-line windows)
- `.agent/scripts/worktree_list.sh:97` ~ `.agent/scripts/worktree_list.sh:74` (25 shared 5-line windows)
- `.agent/scripts/worktree_remove.sh:459` ~ `.agent/scripts/worktree_remove.sh:242` (1 shared 5-line windows)
- `.agent/templates/knowledge_update_issue.md:1` ~ `.agent/templates/knowledge_update_issue.md:1` (18 shared 5-line windows)
- `.agent/templates/project_agents_guide.md:5` ~ `.agent/templates/project_agents_guide.md:25` (19 shared 5-line windows)
- `.agent/templates/project_governance.md:1` ~ `.agent/templates/project_governance.md:1` (22 shared 5-line windows)
- `.agent/templates/testing/launch_test_template.py:19` ~ `.agent/templates/testing/launch_test_template.py:19` (99 shared 5-line windows)
- `.agent/templates/testing/pytest_template.py:48` ~ `.agent/templates/testing/pytest_template.py:48` (64 shared 5-line windows)
- `.claude/skills/address-findings/SKILL.md:60` ~ `.claude/skills/address-findings/SKILL.md:28` (2 shared 5-line windows)
- `.claude/skills/audit-project/SKILL.md:575` ~ `.claude/skills/audit-project/SKILL.md:471` (2 shared 5-line windows)
- `.claude/skills/audit-workspace/SKILL.md:14` ~ `.claude/skills/audit-workspace/SKILL.md:14` (9 shared 5-line windows)
- `.claude/skills/brainstorm/SKILL.md:121` ~ `.claude/skills/brainstorm/SKILL.md:42` (16 shared 5-line windows)
- `.claude/skills/gather-project-knowledge/SKILL.md:6` ~ `.claude/skills/gather-project-knowledge/SKILL.md:6` (24 shared 5-line windows)
- `.claude/skills/inspiration-tracker/SKILL.md:549` ~ `.claude/skills/inspiration-tracker/SKILL.md:152` (33 shared 5-line windows)
- `.claude/skills/issue-triage/SKILL.md:56` ~ `.claude/skills/issue-triage/SKILL.md:164` (33 shared 5-line windows)
- `.claude/skills/plan-task/SKILL.md:57` ~ `.claude/skills/plan-task/SKILL.md:21` (37 shared 5-line windows)
- `.claude/skills/research/SKILL.md:24` ~ `.claude/skills/research/SKILL.md:17` (3 shared 5-line windows)
- `.claude/skills/review-code/SKILL.md:347` ~ `.claude/skills/review-code/SKILL.md:417` (5 shared 5-line windows)
- `.claude/skills/review-issue/SKILL.md:145` ~ `.claude/skills/review-issue/SKILL.md:93` (22 shared 5-line windows)
- `.claude/skills/review-plan/SKILL.md:334` ~ `.claude/skills/review-plan/SKILL.md:126` (31 shared 5-line windows)
- `.claude/skills/skill-importer/SKILL.md:14` ~ `.claude/skills/skill-importer/SKILL.md:14` (67 shared 5-line windows)
- `.claude/skills/test-engineering/SKILL.md:250` ~ `.claude/skills/test-engineering/SKILL.md:192` (3 shared 5-line windows)
- `.claude/skills/triage-reviews/SKILL.md:75` ~ `.claude/skills/triage-reviews/SKILL.md:30` (80 shared 5-line windows)
- `.claude/skills/…-brand-guidelines/SKILL.md:48` ~ `.claude/skills/brand-guidelines/SKILL.md:23` (65 shared 5-line windows)
- `.github/ISSUE_TEMPLATE/feature_track.md:40` ~ `.github/ISSUE_TEMPLATE/feature_track.md:40` (1 shared 5-line windows)
- `.github/PULL_REQUEST_TEMPLATE.md:39` ~ `.github/PULL_REQUEST_TEMPLATE.md:20` (2 shared 5-line windows)
- `.github/workflows/validate.yml:85` ~ `.github/workflows/validate.yml:27` (1 shared 5-line windows)
- `.pre-commit-config.yaml:21` ~ `.pre-commit-config.yaml:14` (14 shared 5-line windows)
- `AGENTS.md:36` ~ `AGENTS.md:21` (2 shared 5-line windows)
- `docs/decisions/0001-adopt-architecture-decision-records.md:10` ~ `docs/decisions/0001-adopt-architecture-decision-records.md:10` (19 shared 5-line windows)
- `docs/decisions/0002-worktree-isolation-over-branch-switching.md:15` ~ `docs/decisions/0002-worktree-isolation-over-branch-switching.md:18` (1 shared 5-line windows)
- `docs/decisions/0004-enforcement-hierarchy-for-agent-compliance.md:7` ~ `docs/decisions/0004-enforcement-hierarchy-for-agent-compliance.md:10` (23 shared 5-line windows)
- `docs/decisions/0005-layered-enforcement-strategy.md:7` ~ `docs/decisions/0005-layered-enforcement-strategy.md:7` (30 shared 5-line windows)
- `docs/decisions/0006-adopt-agents-md-as-shared-instruction-file.md:7` ~ `docs/decisions/0006-adopt-agents-md-as-shared-instruction-file.md:8` (58 shared 5-line windows)
- `docs/decisions/0007-retain-make-with-dependency-tracking.md:7` ~ `docs/decisions/0007-retain-make-with-dependency-tracking.md:7` (38 shared 5-line windows)
- `docs/decisions/0008-permit-cross-reference-addendums-in-adrs.md:5` ~ `docs/decisions/0012-permit-cross-reference-addendums-in-adrs.md:5` (33 shared 5-line windows)
- `docs/decisions/0009-python-package-management-policy.md:7` ~ `docs/decisions/0009-python-package-management-policy.md:7` (31 shared 5-line windows)
- `docs/decisions/0013-progress-md-entry-type-vocabulary.md:58` ~ `docs/decisions/0013-progress-md-entry-type-vocabulary.md:47` (29 shared 5-line windows)
- `docs/decisions/0025-backport-entry-type.md:42` ~ `docs/decisions/0013-progress-md-entry-type-vocabulary.md:47` (3 shared 5-line windows)

Limits. Only exact line matches after whitespace normalisation: reworded or reordered copies, a translated or renamed-identifier copy, and copied ideas without copied text are not seen. Binary and image files, and files over 2 MB, were not compared. The clones are their current state, so material that existed only in an earlier version of a followed project is not seen. Only the followed projects with a local copy were compared; a source copied from anywhere else is not covered (a text search on 2026-12-16 found no other named source).

Not checked (digests exist, no local copy, not in the registry): `gastown` and `microsoft-skills`. Every source in `.agent/knowledge/inspiration_registry.yml` (nine repositories) has a local copy and was checked. Five local clones (agent-orchestrator, cc-harness-skills, diffx, harness-starter-kit, overstory) are not in the registry but were compared anyway.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Only what's needed | OK | LICENSE plus a short README statement; no per-file headers asked for. |
| Look for prior art before building | OK | Standard Apache-2.0 text, unmodified, from the canonical source. |
| Verify before claiming | OK | Copied-material check done above with method and limits stated. |
| A change includes its consequences | Watch | `audit-project` checks "license headers" (`docs/design.md:339`). With a LICENSE added, that check may start reporting every file; decide whether it applies to this repository (see Recommendations). |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| none | No | Adding a license is neither a decision recorded in an ADR nor in conflict with one. |

### Consequences

- `README.md` gets the statement; no other document links to a license today (searched `docs/`, `README.md`, `AGENTS.md`).
- Contributors: Apache-2.0 section 5 covers contributions submitted to the project, so no separate contributor agreement is needed.

### Recommendations

- Add `LICENSE` with the unmodified Apache-2.0 text, verified against the canonical text, and a README line with the license name, a link to `LICENSE` and "Copyright 2026 Roland Arsenault and contributors".
- Do not add per-file headers in this pull request. Check what `audit-project`'s license-header item expects and, if it would flag every file, open a separate issue rather than widen this one.
- Record the copied-material result (no third-party matches) in the pull request description.

### Actions
- [ ] Add `LICENSE` with the unmodified Apache-2.0 text, verified against the canonical text, and a README line with the license name, a link to `LICENSE` and "Copyright 2026 Roland Arsenault and contributors".
- [ ] Do not add per-file headers in this pull request. Check what `audit-project`'s license-header item expects and, if it would flag every file, open a separate issue rather than widen this one.
- [ ] Record the copied-material result (no third-party matches) in the pull request description.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the actions stay inside the owner's decision)
**After**: issue-actions
**Decision**: proceed

Read the Issue Review at 55c891ac: no copied third-party material found, within the limits it states. Its actions go into the plan. No per-file headers are added: the owner chose that for repositories in general on 2026-12-16 ("each project's choice"), and this issue does not ask for them.

## Plan Authored
**Status**: complete
**When**: 2026-12-16 11:19 -05:00
**By**: claude-code (claude-sonnet-5-5)

**Issue**: #761

### Plan

One pull request, three changes: a new `LICENSE`, one new `README.md` section, one `license` field in `.claude-plugin/plugin.json`. No per-file headers, no `NOTICE`, no design text. Nothing about employers or ownership is written.

**1. `LICENSE`.** The full Apache-2.0 text including the appendix, whose `Copyright [yyyy] [name of copyright owner]` placeholder stays as published (the owner's copyright line goes in the README only). Source: `gh api licenses/apache-2.0 --jq .body` (GitHub's copy), checked against https://www.apache.org/licenses/LICENSE-2.0.txt. I fetched both on 2026-12-16 (each 11358 bytes). They differ in exactly two places: the apache.org file starts with one blank line, and GitHub's body ends with one extra blank line; every other line is identical (`diff` of apache.org minus its first line against GitHub minus its last line prints nothing). Neither file has trailing spaces or tabs. Pre-commit: `trailing-whitespace` (excluded only for `.md`) finds nothing to change; `end-of-file-fixer` would strip GitHub's extra final blank line, so the committed file is the GitHub body with that one trailing blank line removed, which is the apache.org text without its leading blank line. Implementation writes it as `gh api ... --jq .body | sed '$d' > LICENSE` and the proof is repeated in the PR description: re-fetch both, run `diff <(tail -n +2 apache.txt) LICENSE` (no output) and show `git diff --check` clean and a pre-commit run that leaves the file unchanged. Any difference beyond those two blank lines stops the change.

**2. `README.md`.** A new final section after `## History` (the last section; the goals text and the owner's history are untouched, the diff only appends). Verbatim:

```
## License

agent_workspace is licensed under the Apache License, Version 2.0. The full text is in [`LICENSE`](LICENSE).

Copyright 2026 Roland Arsenault and contributors
```

The `check-design-anchors` hook runs on `README.md` but cites no anchor here, so it stays quiet.

**3. `.claude-plugin/plugin.json`.** Add `"license": "Apache-2.0"` (SPDX id). `plugin.json` is partly generated: `make generate-user-tier-skills` (`user_tier_install.sh --generate-plugin-manifest`, line 869) runs `jq '.skills = $s'`, so it rewrites only `skills` and keeps other keys. The `license` field is therefore a one-time hand edit the generator preserves; no generator change. `test_plugin_manifest.sh` forbids only the keys commands, agents, hooks, mcpServers, lspServers, outputStyles, so `license` passes; that suite runs `claude plugin validate` when the CLI exists, which is the check that the format accepts the field. If validate rejects `license`, drop this change and say so. `marketplace.json` gets nothing (its plugin entry is not a license carrier here).

**4. No `NOTICE`.** Apache-2.0 section 4(d) applies only to a work that ships a NOTICE; there is none and the copied-material check found no third-party material needing attribution. `audit-project` does not look for a license file in a workspace-level check: its metadata step (`SKILL.md:266`, "Does it have a license?") is per component, and the hygiene row "License headers" (`SKILL.md:303`, `docs/design.md:339`) is always "open issue or queue", never auto-fixed, so a root `LICENSE` creates no false finding. It stays as is. No headers are added, which matches the owner's choice. `docs/design.md` is not edited (no design change).

### Checks to run
- `bash .agent/scripts/tests/test_plugin_manifest.sh`
- `bash .agent/scripts/tests/test_design_anchors.sh`
- `pre-commit run --files LICENSE README.md .claude-plugin/plugin.json` (the `validate-script-tests` hook fires because of `plugin.json`: `suites_for_files.sh` maps it to many suites; per the interim rule agents run touched suites only and the host runs the full pass once before publishing). `LICENSE` alone maps to no suite and is outside that hook's `files:`.
- `jq -e .license .claude-plugin/plugin.json`

### Open question
None blocking. Placement is the end of the README (after History); say if the owner prefers it before "Workspace goals".

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the phase left out its main output; the content is there and only needs to go in the right file)
**After**: phase-failed
**Decision**: retry
**Phase**: plan-task

The Plan Authored entry at 6c94fc99 reports complete and the exit check passed, but no plan.md was committed: the plan's text is in the progress entry itself. Review-plan and implement read plan.md. The same agent writes the file and appends a new Plan Authored entry that points to it.

## Plan Authored
**Status**: complete
**When**: 2026-12-16 11:20 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-761/plan.md` at `e14aee5d`
**Dispatch**: resumed (agent a21e31613da448ba1, resume 1 of 3)

The plan is now in plan.md: add `LICENSE` (Apache-2.0, verified against apache.org), append a README license section, and set `license` in `.claude-plugin/plugin.json`. No NOTICE, no per-file headers. The earlier entry carried the same plan text inside the entry only.

## Plan Review
**Status**: complete
**When**: 2026-12-16 11:22 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: ready

**Issue**: #761 — Add the Apache-2.0 license to agent_workspace
**Plan**: `.agent/work-plans/issue-761/plan.md` at `e14aee5d`
**Branch**: `feature/issue-761`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One new file, one README section, one manifest field; a single pull request. |
| Issue alignment | Needs work (small) | Every item of the issue is covered. One Issue Review action is not in the plan (finding 1). Serves: the goal is real but quoted inexactly (finding 2). |
| File targeting | Good | A search for "license" over the tracked files outside `.agent/work-plans` found no statement of this repository's own license, or of the lack of one, and no other package metadata file that should carry it. |
| Consequences | Good | README anchors, manifest suite and hooks are covered. |
| Principle alignment | Good | Minimal; no headers, no `NOTICE`. No test is needed: no behaviour changes. |
| ADR compliance | Good | None triggered. |
| ROS conventions | N/A | Workspace plan. |

### Checks run

Run on 2026-12-16 in a scratch clone of this branch with the planned change applied:

- License text: fetched both copies, 11358 bytes each. `sed '$d'` on GitHub's copy gives the apache.org text without its leading blank line; `diff` prints nothing. No tabs, carriage returns or trailing spaces.
- `trailing-whitespace`, `end-of-file-fixer`, `mixed-line-ending` and `check-design-anchors` pass on the three files and leave `LICENSE` unchanged; `git diff --cached --check` is clean.
- `license` in `plugin.json`: `claude plugin validate` accepts the string. It rejects a number in that field and only warns on an unknown field, so `license` is a field it knows. The value survives `user_tier_install.sh --generate-plugin-manifest`.
- `test_plugin_manifest.sh`: 12 passed. `test_design_anchors.sh`: 82 passed.
- README: the proposed text is accurate and nothing in the README contradicts it. `## History` is the last section, as the plan says.
- Quoted lines `user_tier_install.sh:869`, `docs/design.md:339`, `audit-project/SKILL.md:266` and `:303` are as described. GitHub reports Apache-2.0 for `repos-manifest`. The license of the ROS packages was not checked.

### Findings

1. **[Issue alignment]** (suggestion) The Issue Review asks for the copied-material result to be recorded in the pull request description. The plan lists only the license `diff` proof for that description. Fix: add to step 5, "The PR description also records the copied-material result (no third-party matches) with the limits given in the Issue Review."
2. **[Principle alignment]** (suggestion) Two citations are inexact. "Others can clone and set the workspace up" comes from the README's "Getting started" section and is not a goal; the goal it fits is "Easy to use". "A safeguard has to earn its cost" is a README goal line, not a principle; the principle for that table row is "Only what's needed". Fix: correct both names in `## Serves` and `## Principles Self-Check`. The "Design Picture" section also counts two license mentions in `audit-project/SKILL.md`; there are four (lines 3, 266, 303, 421), and its conclusion still holds.

### Summary

The plan is ready. The planned change was applied in a scratch clone and its checks pass. Both findings are wording or pull request description items and do not need another plan review.

### Recommended Actions

- [ ] Record the copied-material result and its limits in the pull request description.
- [ ] Correct the goal and principle names in the plan's `## Serves` and `## Principles Self-Check`.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review says ready; both suggestions come with their exact fix)
**After**: plan
**Decision**: proceed

Read the Plan Review at dd45be9e (ready, two suggestions). Both are accepted: the implement pass corrects the plan's citations in its first commit, and the pull request description records the copied-material result with its limits.

Host decision, open to the owner's veto: the License section goes at the end of the README. Undoing this: move the section.

## Implementation
**Status**: complete
**When**: 2026-12-16 11:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-761 at `9efe76eb`

What changed:

- `5fb7fdf3`: plan.md corrected per Plan Review findings 1 and 2 (copied-material result goes in the pull request description; goal and principle names; the four license mentions in `audit-project/SKILL.md`).
- `9efe76eb`: new `LICENSE`, a `## License` section at the end of `README.md`, and `"license": "Apache-2.0"` in `.claude-plugin/plugin.json`.

LICENSE comparison: apache.org's LICENSE-2.0.txt was fetched again after the file was written. `diff <(tail -n +2 apache.txt) LICENSE` prints nothing, and the same diff against the committed file prints nothing. The only difference from the apache.org copy is its leading blank line. `git diff --cached --check` is clean.

Checks:

- `test_plugin_manifest.sh`: "12 passed, 0 failed", including "claude plugin validate passes".
- `test_design_anchors.sh`: "82 passed, 0 failed".
- `pre-commit run --files LICENSE README.md .claude-plugin/plugin.json` with `SKIP=validate-script-tests`: exit 0; `LICENSE` has the same sha256 before and after. Run from the workspace's `.venv`, because `pre-commit` is not on `PATH`.
- `jq -e .license .claude-plugin/plugin.json`: `"Apache-2.0"`, exit 0.

Skipped: the `validate-script-tests` hook, per the hook rule; the other suites were not run. No script changed.

Still to do at publish: the pull request description carries the LICENSE comparison and the copied-material result with the limits given in the Issue Review.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 11:25 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-761 at `8897409b`
**Base**: origin/main
**Depth**: Deep (reason: 598 changed lines, over the 200-line threshold; 208 of them outside the work-plan records)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 1 | **Ship**: recommended — no must-fix findings

### Findings
- [ ] No issues found. LGTM.

### Checks

- LICENSE: fetched https://www.apache.org/licenses/LICENSE-2.0.txt again. The only difference is the leading blank line of the apache.org copy; `diff <(tail -n +2 apache.txt) LICENSE` prints nothing.
- README: the statement matches `LICENSE` and the manifest, and the relative link resolves to the file at the root.
- `claude plugin validate .` passes with warnings, none about `license`. `test_plugin_manifest.sh`: 12 passed. `test_design_anchors.sh`: 82 passed.
- `pre-commit` on the three changed files passes with `validate-script-tests` skipped. The full script-test suite was not run.
- Plan adherence: the three files match the plan. No ADR is triggered.
- Claude adversarial pass: ran, no findings.
- Gemini: ran, no findings; it saw only the diff and the plan's Approach section.
- Codex: ran, no findings; its read-only sandbox stopped it from running `claude plugin validate`, which passes here.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (approved with no findings)
**After**: publish
**Decision**: publish

Read the Local Review (Pre-Push) at 3b13150f: approved, no findings from any reviewer. Its summary says a full script-test run and CI come before the merge. Neither applies to this repository's pull requests (owner, 2026-12-04), so the pull request body leaves that out and says what was run.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 11:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #765 at `d1d5076c`
**Sources**: 1 (Local Review (Pre-Push) @ `8897409b`, covers `d1d5076c` via bookkeeping)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews, inline comments or conversation comments. Only this issue's `progress.md` changed between `8897409b` and `d1d5076c`, so the reviewed `LICENSE`, `README.md` and `.claude-plugin/plugin.json` are what the pull request contains.

### Findings
None open.

## Local Review
**Status**: complete
**When**: 2026-12-16 11:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #765 at `d1d5076c`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Codex ran (`EXIT=0`) and reported no issues. Its prompt held the title, the URL, the diff of `LICENSE`, `README.md` and `.claude-plugin/plugin.json`, and the plan's Approach section, which `cross_model_review.sh` adds; it held no review findings. Lead check: `LICENSE` matches the GitHub license API text apart from its final blank line.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 11:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a577eff13a26176dd, resume 1 of 3)
**Reviews-read**: none

**PR**: #765 at `d1d5076c`
**Sources**: 2 (Local Review (Pre-Push) @ `8897409b`, covers `d1d5076c` via bookkeeping; Local Review @ `d1d5076c`, the Codex cold read)
**Cross-source confirmations**: 0
**CI**: none

The Codex cold read approved the change with no findings, as the pre-push review did. The pull request still has no reviews, inline comments or conversation comments. Only this issue's `progress.md` changed between `8897409b` and the local head `05e7a658`.

### Findings
None open.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 12:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"yes to Q12 and Q13" (Q12: merge pull request 765, which puts agent_workspace under Apache-2.0)
