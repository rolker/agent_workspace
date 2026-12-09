---
issue: 728
---

# Issue #728 — Research and inspiration-tracker run for projects as well as the workspace

## Issue Review
**Status**: complete
**When**: 2026-12-09 12:19 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #728

### Scope Assessment

**Well-scoped?** Mostly, with one sizing watch. The issue lists five pieces: the inspiration-tracker project route, the research home-repository route, the worktree allowlist and `AGENTS.md` rule, the end-of-run summaries, and the design Target-to-Now move. Checked against main now: `research` already supports project sessions (`$WS_ROOT`, `session_root.sh`, a Project digest section, private-folder calls with `--dir`) but still sends a project whose root is not a git repository to the inbox (SKILL.md Project digest, lines ~208-222), and does not call `records_home_root`. `inspiration-tracker` has `$WS_ROOT` and private-folder handling for the workspace, but its worktree step is `--skill inspiration-tracker --type workspace` and it reads and writes `.agent/knowledge/inspiration_*` only. `ALLOWED_SKILLS` / `skill_worktree_type` in `_worktree_helpers.sh` return `workspace` for both skills. Neither skill has an end-of-run summary step. It is one PR if the two skill rewrites are kept to the route and summary changes; if the tracker's per-root list and digests grow large, split the tracker from the research half.
**Right repo?** Yes. Skills, `worktree_create.sh`, `_worktree_helpers.sh`, `AGENTS.md` and `docs/design.md` are workspace files.
**Serves**: the workspace's goal that agents learn from outside work and keep what they find (README Workspace goals; the Research and inspiration section) — `docs/design.md#research-and-inspiration`; the worktree change also touches `docs/design.md#worktrees`.
**Design picture?** Changes `docs/design.md#research-and-inspiration` (the Target bullets move to Now; Status `decided, not built` is revised) and the skill-worktree text in `#worktrees`. The owner decided the design on #723 (2026-12-08); no new design question.
**Dependencies**: #726 (home repository) merged as PR #735 and #729 (private folder per root) merged as PR #736, so the dependency is met. `records_home_root` exists (`_resolve_work_plans_dir.sh`, used by `project_setting.sh`). #730 (sources beyond git repositories) and #378 (diplomatic public digests) are adjacent, not blockers.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | OK | The issue names the design update (Target to Now) and the owner decided the Target on #723. Record the Now text in the same PR (ADR-0017), including the Decision register row. |
| Put each thing at the level it applies to | OK | Public entries go to the root's own repository, private ones to the root's private folder; matches the Target. |
| Ask first for instruction files | OK | The `AGENTS.md` change was approved by the owner on 2026-12-09 ("yes" to reopening #728 and running it, including the AGENTS.md change to that rule). Limit the edit to the skill-worktree line (`AGENTS.md` line 140) and the allowlist sentence; the file has a 200-line budget hook. |
| Enforcement over documentation | Watch | The "one type per skill" rule is enforced in code (`skill_worktree_type`). Change the code and the `AGENTS.md` sentence together, and extend the tests that name the allowlist (`test_merge_pr_skill.sh` line 344 and any worktree_create test of `--skill research --type project`). |
| Private stays private | Watch | The tracker's per-root list and digests for a project must keep private sources out of the public registry and out of any public summary. The end-of-run summary is for the owner: say in each skill that a summary drawing on a private item stays in the conversation or the private folder and is not committed. |
| Only what's needed | Watch | Do not build #730 pieces (forge accounts, websites, suggestions) here. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0017 (design document) | Yes | `docs/design.md` Research and inspiration section and Worktrees skill text change with the behavior. |
| ADR-0013 (progress timeline) | Yes | This review is the entry. |
| ADR-0016 (user-tier install, `$WS_ROOT`) | Yes | The tracker's project-session support uses the `$WS_ROOT` idiom with the `|| echo .` fallback, as `research` does. |
| ADR-0022 (parts with own design) | No | No part-level design involved. |

### Consequences

- `worktree_create.sh` header comment (line 24), `--help` text and `_worktree_helpers.sh` comment on "one type per skill" change with the allowlist.
- `.claude/skills/start-task/SKILL.md` line 265 (skill allowlist description) and any `/start-task --skill` handling of `--type`.
- `AGENTS.md` line 140 (owner-approved), and the `merge_pr.sh` skill-PR text and its test (`test_merge_pr_skill.sh` line 344) if the allowlist names change.
- `docs/design.md`: Now/Target of Research and inspiration, the "Until the research skill writes there (#728)" sentence, the Worktrees skill text and a Decision register row.
- `sitrep_root.sh` reads the workspace digest's dates; a project digest in a home repository may want the same read (check, or file a follow-up).
- Skill-worktree branch naming `skill/{name}-{timestamp}` for a project worktree: confirm `worktree_create.sh --skill ... --type project --project <name>` already works for `onboard-project` and reuse that path.

### Recommendations

- Have `skill_worktree_type` accept a type for `research` and `inspiration-tracker` per root (workspace root: workspace worktree; project root: project worktree of the home repository from `records_home_root`), reusing the `onboard-project` route, and add a test for each skill with `--type project --project <name>`.
- In `research`, replace the inbox fallback for a root that is not a git repository with a write to the home repository's `.agents/workspace-context/research_digest.md` through `records_home_root`, and keep the inbox only when `records_home_root` itself fails (say so, as the skill does for a failed inbox write).
- In `inspiration-tracker`, keep the per-root tracked list and digests in the root's records place (home repository for a project, `.agent/knowledge/` for the workspace), with a project's private list in its private folder as today for the workspace.
- Add an end-of-run summary step to both skills: what is new and what it means for the root's work, written for the owner; a run that drew on a private item keeps that text out of any commit.
- Acceptance check to add to the PR: in a project session each skill commits only to that project's repository and nothing to the workspace's (a dry-run or script test, not only a skill read-through).
- Update `AGENTS.md` line 140 only on the approved change, and note the approval date in the commit message.

### Actions
- [ ] In `research`, replace the inbox fallback for a root that is not a git repository with a write to the home repository's digest through `records_home_root`
- [ ] Let `skill_worktree_type` (and `worktree_create.sh`) give `research` and `inspiration-tracker` a project worktree for a project root, reusing the `onboard-project` route, with tests
- [ ] In `inspiration-tracker`, keep the per-root tracked list and digests in the root's records place; project-session support (`$WS_ROOT`, `session_root.sh`)
- [ ] Add an end-of-run summary step to both skills; keep private-drawn text out of any commit
- [ ] Add an acceptance test: in a project session each skill commits only to that project's repository
- [ ] Update `AGENTS.md` line 140 (owner approved 2026-12-09), `start-task` skill text, `worktree_create.sh` comments, and `docs/design.md` (Target to Now, Worktrees text, Decision register row)

## Checkpoint
**Status**: complete
**When**: 2026-12-09 12:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (issue-actions: the six Actions are the issue's own "What to build" plus tests and dependent text; none changes scope)
**After**: issue-actions
**Decision**: proceed

Read the Issue Review entry (verdict ready to plan, six open Actions). The AGENTS.md line 140 change was approved by the owner on 2026-12-09 ("yes" to reopening 728 and running it, including the AGENTS.md change to that rule).

## Plan Authored
**Status**: complete
**When**: 2026-12-09 12:40 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-728/plan.md` at `c6601482`

Single PR: let research and inspiration-tracker take a project worktree in the project's home repository (types per skill and root in `_worktree_helpers.sh`, `worktree_create.sh`, `merge_pr.sh`), rewrite the research Project digest and the tracker for project sessions, add an end-of-run summary to both (private-drawn text never committed), and update AGENTS.md (owner-approved), start-task and design.md. Tests cover worktree creation, skill-PR classification and a project-only commit acceptance case. Open question: tracker registry location in a project (assumed `.agents/workspace-context/` of the home repository).

## Plan Review
**Status**: complete
**When**: 2026-12-09 12:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #728 — Research and inspiration-tracker run for projects as well as the workspace
**Plan**: `.agent/work-plans/issue-728/plan.md` at `c6601482`
**Branch**: `feature/issue-728`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, nine files plus two tests; the split fallback (tracker apart) is named. 730 pieces stay out. |
| Issue alignment | Good | All six Issue Review Actions map to plan steps. Serves: "The workspace goal that agents learn from outside work and keep what they find: `docs/design.md#research-and-inspiration` (and `docs/design.md#worktrees`)". Both anchors exist; the goal is paraphrased rather than named (closest is `README.md#quality-of-the-work`, "Agents learn from what's already there"). Host decision on the open question (`.agents/workspace-context/` in the home repository for the tracker's project list and digests) matches the plan's assumption; record it as decided. |
| File targeting | Needs work | The non-git-root route reaches past the files and lines named: `worktree_create.sh` ~909-916 (skill+project refuses a root that is not a git top), ~744-750 (origin and `GH_REPO_SLUG` read from `$PROJECT_DIR`), and `merge_pr.sh` ~414/435 (`PJ_REPO_ROOT` is the registered root, `PJ_REMOTE` its origin). `worktree_enter.sh`/`worktree_remove.sh` are in step 2 but not the Files table. |
| Consequences | Needs work | A skill PR from a non-git root's home repository cannot be merged by `merge_pr.sh` as planned (finding 2). Design Now bullet for `research` (design.md ~1351-1356, "has no digest ... inbox") must be rewritten, not only the Target sentence. |
| Principle alignment | Needs work | "Private stays private": commits in a project's repository are not covered by the `check-private-sources` hook (design.md ~1385, "rely on the rule alone"), yet the plan claims tests assert no private name reaches the public registry, with no mechanism a test could exercise. "Keep one current design": the Target sub-clause "or to another of the project's repositories when the item is about that one" is not built here and must not move to Now. |
| ADR compliance | Good | ADR-0017 (design + register row), ADR-0013, ADR-0016 (`$WS_ROOT` with `|| echo .`) addressed. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[File targeting]** must-fix — Step 2 resolves the home checkout with `records_home_root`, but `worktree_create.sh` still reads the origin/`GH_REPO_SLUG` from `$PROJECT_DIR` (~744-750) and the skill+project block (~909-916) checks and builds `REPO_LINES` from `$PROJECT_DIR`. Name each place that must take the home checkout instead (repo check, `REPO_LINES` first field, origin/slug for the push and any draft PR, `wt_ensure_exclusion`), keep `onboard-project` on the root, and cover the non-git root with `home_repo` set in `test_worktree_create.sh` including the slug.
2. **[Consequences]** must-fix — `merge_pr.sh` finds a project PR through `PJ_REPO_ROOT`/`PJ_REMOTE` from `wt_resolve_project_repo_root` (the registered root). For a non-git root `PJ_REMOTE` is empty, so the home repository's skill PR is reachable only via `--repo`, which classes it `package` and refuses skill PRs (~768); the skill-worktree cleanup (~2811) also looks in `PJ_REPO_ROOT`. Plan the home-repository route (e.g. resolve the project side through `records_home_root` for skill PRs) and add a `test_merge_pr_skill.sh` case for a non-git root's home-repo skill PR.
3. **[Principle alignment]** should-fix — Private sources in a project's committed tracker list or digests are not caught by any hook. Have the tracker (and research) run `check_private_sources.sh` on the files before a project-repo commit, or drop the "tests assert" claim and say the rule alone holds, matching design.md ~1385.
4. **[Consequences]** should-fix — When moving "One set of skills for every root" to Now, keep "or to another of the project's repositories when the item is about that one" in Target (not built), and rewrite the Now `research` bullet that still says a non-git root's entry goes to the inbox.
5. **[File targeting]** minor — List `worktree_enter.sh`/`worktree_remove.sh` in Files to Change, or state no change is needed (neither checks a skill's type today; `find_worktree_by_skill` keys on `REPO_SLUG`).
6. **[Issue alignment]** minor — Name the goal section in Serves (`README.md#quality-of-the-work`) instead of a paraphrase; replace the Open Question with the host's decision (`.agents/workspace-context/` in the home repository). `AGENTS.md` is at exactly 200 lines: the replacement sentence must not add a line.

### Summary

Approach and scope are right and match the host's decision on where a project's tracker records live. The non-git-root case, which is the point of step 2, is not carried through `worktree_create.sh`'s remote detection or `merge_pr.sh`'s project resolution, so a skill PR from such a root could be made but not merged. Revise those two before implementing.

### Recommended Actions

- [ ] Name every `worktree_create.sh` place that must read the home checkout (repo check, `REPO_LINES`, origin/slug) and test the non-git root with `home_repo`
- [ ] Plan `merge_pr.sh`'s route for a skill PR in a non-git root's home repository, with a test
- [ ] Decide how private names are kept out of a project-repo commit (script check, or state rule-only)
- [ ] Keep the "another of the project's repositories" clause in Target; rewrite the Now research bullet
- [ ] List or rule out `worktree_enter.sh`/`worktree_remove.sh`; name the README goal; record the host's decision on the open question

## Checkpoint
**Status**: complete
**When**: 2026-12-09 12:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review verdict needs-work with two must-fix findings; first host revise)
**After**: plan
**Decision**: revise

Revise per the Plan Review: both must-fix items (worktree_create.sh and merge_pr.sh for a root that is not a git repository, with tests), the should-fix items, and the minor ones. Record the tracker location (.agents/workspace-context/ in the home repository) as decided by the host, open to the owner's veto.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 13:05 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-728/plan.md` at `e8b2b960`

Revision answering the latest Plan Review. worktree_create.sh now names each place that reads the home checkout (ROOT_NOT_GIT test, origin/GH_REPO_SLUG, skill+project block and REPO_LINES, worktree add, exclusion); merge_pr.sh resolves PJ_REPO_ROOT through records_home_root for a non-git root, with a test_merge_pr_skill.sh case. Skills run check_private_sources.sh before a project-repo commit (tested); design text keeps the "another repository" clause in Target and rewrites the Now research bullet; worktree_enter/remove stated unchanged; Serves names README.md#quality-of-the-work; AGENTS.md change adds no line. Host decision recorded: a project's tracker list and digests live in .agents/workspace-context/ in the home repository (open to owner veto).

## Plan Review
**Status**: complete
**When**: 2026-12-09 12:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #728 — Research and inspiration-tracker run for projects as well as the workspace
**Plan**: `.agent/work-plans/issue-728/plan.md` at `e8b2b960`
**Branch**: `feature/issue-728`

Second review, after the revision. Every finding of the first Plan Review is answered; the items below are new or residual and can be settled during implementation.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR; the split fallback is kept. 730 pieces stay out. |
| Issue alignment | Good | All six Issue Review Actions map to steps. Serves: "`README.md#quality-of-the-work` (agents learn from what is already there); design sections `docs/design.md#research-and-inspiration` and `docs/design.md#worktrees`". Host decision on the tracker location is recorded as decided, open to veto. |
| File targeting | Needs work | Earlier finding 1 answered: the `ROOT_NOT_GIT` test (worktree_create.sh 727-731), origin read (744-750) and skill+project block (909-918) are named. Missed: `PROJECT_GH_SLUG` (786-790), which is what the skill draft PR targets (1600), and `research/SKILL.md` 279-295 (finding 2). `wt_ensure_exclusion` should stay on the root (finding 3). Earlier finding 5 answered (enter/remove unchanged; checked: `worktree_enter.sh` 266-274 finds skill worktrees by `REPO_SLUG`, which stays `$PROJECT_NAME`). |
| Consequences | Needs work | Earlier finding 2 answered: `PJ_REPO_ROOT` becomes `records_home_root` for a non-git root before the `.git`/`PJ_REMOTE` read (merge_pr.sh 414/434), which feeds the lookup (567), skill classification (629-648) and cleanup (2812). New: the substitution is not limited to skill PRs (finding 1). Earlier finding 4 answered (Now research bullet rewritten, "another repository" clause kept in Target). |
| Principle alignment | Good | Earlier finding 3 answered: both skills run `check_private_sources.sh` on staged files before a project-repo commit, tested; design.md ~1385 updated to say so. Commit message not covered (finding 4). |
| ADR compliance | Good | ADR-0017 (design + register row), ADR-0013, ADR-0016 addressed. AGENTS.md is at 200 lines (checked); the plan keeps the change to one line. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences]** should-fix — Step 3 swaps `PJ_REPO_ROOT` for the home checkout for every PR of a non-git root, not only skill PRs. Auto-detection (merge_pr.sh 567-608) will then find a package worktree's owning PR in the home repository without `--repo` and set `WORKTREE_TYPE=project`; the gate (1020), roadmap worktree lookup (885), cleanup (`worktree_remove.sh --issue --type project`, 2852) and the home checkout's `pull --ff-only` (2888) then run on it. Package detection is by manifest scan (688-760), so it may still be caught, but the plan's "keeps its present behaviour" is unverified. Add a `test_merge_pr_skill.sh` (or package-merge test) case: an issue PR in a non-git root's home repository, no `--repo`, is still merged as a package PR (or refused naming `--repo`), and state which.
2. **[File targeting]** should-fix — `research/SKILL.md` Worktree setup, Project scope (279-295) says a project digest needs a project issue and that `worktree_create.sh` rejects `--skill research --type project`. Both become false; rewrite it with step 4 (the plan names only 208-222). Check line ~364's "has no issue" wording too.
3. **[File targeting]** should-fix — `PROJECT_GH_SLUG` (worktree_create.sh 786-790) is read from `$PROJECT_DIR`'s origin and is the slug `create_draft_pr` uses for a project skill worktree (1600). Name it among the `$SKILL_HOME` reads and assert it in the non-git-root test; `GH_REPO_SLUG` alone does not cover the draft PR.
4. **[File targeting]** minor — Step 2 says `wt_ensure_exclusion` takes the home repository. It takes `<root> <name>` and excludes the worktree folder in the root's own git, which is where `wt_project_base` puts the worktree; it should stay as is (a no-op for a non-git root). List it as unchanged.
5. **[Principle alignment]** minor — A project repository has no `check-private-sources-msg` hook, so the commit message is unchecked. Have the skills also run `check_private_sources.sh --text <message file>` before committing, or say the message is rule-only.

### Summary

The revision answers both earlier must-fix items at the code level, and the should-fix and minor items. No new must-fix: the remaining gaps are a merge_pr scope check that needs one test, two missed references (`PROJECT_GH_SLUG`, research's Project scope worktree text) and a wrong note on `wt_ensure_exclusion`. Ready to implement with these taken in.

### Recommended Actions

- [ ] Test (and state) what a non-skill PR in a non-git root's home repository does after the `PJ_REPO_ROOT` substitution
- [ ] Rewrite research SKILL.md Worktree setup, Project scope (279-295)
- [ ] Read `PROJECT_GH_SLUG` from `$SKILL_HOME` for the two skills and assert it in the test
- [ ] Leave `wt_ensure_exclusion` on the root; list it unchanged
- [ ] Check the commit message with `--text`, or state it is rule-only

## Checkpoint
**Status**: complete
**When**: 2026-12-09 12:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (second plan review verdict ready, no must-fix; its five findings go to the implement pass as directions)
**After**: plan
**Decision**: proceed

Directions for implement, from the second Plan Review: (1) test that a package worktree's pull request on a non-git root keeps its present behaviour under the merge_pr.sh home swap; (2) rewrite research SKILL.md's Project scope worktree text (lines 279-295); (3) PROJECT_GH_SLUG in worktree_create.sh comes from the home repository, checked in the test; (4) wt_ensure_exclusion stays on the root; (5) run check_private_sources.sh --text on the commit message before a project-repository commit.

## Implementation
**Status**: complete
**When**: 2026-12-09 12:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-728 at `1f806ad3`

- `_worktree_helpers.sh`: `skill_worktree_types` / `skill_worktree_type_ok` (research and inspiration-tracker: workspace or project; onboard-project: project) and `skill_uses_home_repo`.
- `worktree_create.sh`: research and inspiration-tracker `--type project` make the worktree in the home repository (`records_home_root`, asked from the caller's directory when under the root); `PROJECT_GIT_DIR` feeds the ROOT_NOT_GIT test, both origin reads, `PROJECT_GH_SLUG` (direction 3, tested) and the skill block; `wt_ensure_exclusion` stays on the root (direction 4). A refused lookup stops before anything is made.
- `merge_pr.sh`: asks the home repository's origin when it is another checkout than the root's; only a research or inspiration-tracker PR found there is merged (cleanup, branch delete and sync then on the home checkout; ci_wait from the registered root). Direction 1: any other PR found only there (an issue/package PR) is refused naming `--repo`, before anything runs; with `--repo` it merges as a package PR as before (both tested). Behaviour change to note: a PR number open in the workspace and in the home repository now asks for `--type`, as the workspace/project collision always did.
- `worktree_remove.sh --path`: accepts a worktree of the home repository for `--type project`; a project root counts only when it is the top of its own repository (a plain folder inside the workspace tree no longer matches the workspace's worktrees).
- `check_private_sources.sh` header; research and inspiration-tracker run it on the staged files and `--text` on the commit message before committing (direction 5).
- research SKILL.md: project digest in the home repository through `--skill research --type project`; Project scope worktree text rewritten (direction 2); inbox only when the lookup refuses; end-of-run summary. inspiration-tracker SKILL.md: `session_scope: both`, `$WS_ROOT`, `session_root.sh`, records in `.agent/knowledge/` or the home repository's `.agents/workspace-context/`, Committing block, `gh_create_pr.sh`, step 12 summary. plugin.json regenerated; start-task, WORKTREE_GUIDE.md, AGENTS.md (one line, 200 lines kept, owner approval quoted in the commit) and design.md (Now/Target, Worktrees, Merge gate, change-log row).
- New tests in test_worktree_create.sh (not test_project_registry.sh; the latter only drops its research refusal), test_merge_pr_skill.sh, test_check_private_sources.sh, test_skill_paths.sh; test_worktree_remove.sh reads worktree_remove.sh through a copy (test_records_sandbox guard).
- Suites run, each with bash: test_worktree_create 134 passed 0 failed; test_merge_pr_skill 184/0; test_check_private_sources 45/0; test_project_registry 429/0; test_skill_paths 311/0; test_plugin_manifest 12/0; test_records_sandbox 143/0 (142/1 before the copy fix); test_worktree_remove 151/0; test_checkpoint_269 43/0; test_dispatch_phase 244/0; test_gh_create_issue FAIL: 0; test_gh_create_pr FAIL: 0; test_merge_pr_gate 259/0; test_merge_pr_root_resolution 6/0; test_merge_pr 187/0; test_package_issue_loop 238/0; test_precommit_hook_path 30/0; test_project_documents 204/0; test_records_write_gate 68/0; test_ros2_colcon 1924/0; test_script_tests_hook_scope 524/0; test_sitrep_checks 312/0; test_user_tier_guard 72/0; test_user_tier_install 358/0; test_validate_workspace_stale 126/0; test_worktree_enter_stderr 35/0; test_worktree_main_root 250/0.
- Left open: `sitrep_root.sh` reads only `.agent/knowledge/research_digest.md` under the session root, so a project session's research due-check does not see a project digest in its home repository (design.md says so); a follow-up issue is the host's call. CLAUDE.md's `--skill <name> --type workspace` example is unchanged (instruction file, not in the owner's approval). A git root whose `home_repo` names another repository also sends these skills' worktrees there (records_home_root's rule); merge_pr asks that repository too.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 13:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-728 at `5bb90a81`
**Base**: main
**Depth**: Deep (reason: 20 files, +1223 -210; governance files AGENTS.md and design.md, enforcement scripts merge_pr.sh and worktree_create.sh)
**Must-fix**: 5 | **Suggestions**: 10
**Round**: 1 | **Ship**: continue — round 1: 5 must-fix; first round always re-reviews after fixes

### Findings
- [x] (must-fix) `worktree_remove.sh --path` asks records_home_root from the registered root, which refuses for a root of several distros; merge_pr.sh's Step 4 cleanup of a project skill PR then fails after the merge, leaving worktree and branch (pass the home checkout merge_pr already resolved, or ask from the distro); add a two-distro test (Claude adversarial, Gemini, Codex) — `.agent/scripts/worktree_remove.sh:348`
- [x] (must-fix) The PR-in-root-and-home collision message says pass --repo, but --repo skips the home lookup, classifies the home (or root) slug as package and the skill-branch guard refuses it: a home skill PR cannot be merged that way (also after a refused lookup); recognise the home remote under --repo or change the advice, with a test (Claude adversarial, Gemini, Codex) — `.agent/scripts/merge_pr.sh:566-585,637-644,870`
- [x] (must-fix) gh_create_pr.sh's repo-safety check accepts only the workspace and registry_repo_slugs (origins of registered roots that are git tops); a home repository that is not itself a registered root (the non-git-root case this issue is for) is refused, so the skills' documented PR step fails after the push; the draft-PR test goes through -R and misses it (Codex, verified) — `.agent/scripts/gh_create_pr.sh:154` / `.agent/scripts/_project_registry.sh:920`
- [x] (must-fix) Public tracker clones now shared by every root at `$WS_ROOT/.agent/scratchpad/inspiration/<name>/`, keyed only by a per-root registry name; two roots using one name for different repositories silently fetch and survey the wrong clone and record its SHA; key by root or check origin against the entry's repo (Claude adversarial, Gemini, Codex) — `.claude/skills/inspiration-tracker/SKILL.md:203`
- [x] (must-fix) The private-source check in both skills' commit chains scans only the named files while `git commit -F` commits the whole index, so a staged leftover in a resumed worktree is committed unchecked in a project repo (no hook there); run check_private_sources.sh with no file arguments (every staged file) or commit only the checked paths (Codex) — `.claude/skills/inspiration-tracker/SKILL.md:431`, `.claude/skills/research/SKILL.md:362`
- [x] (suggestion) A caller directory under the root overrides an explicit `--project <outer>` when a separately registered child project contains the caller (worktree_create.sh and merge_pr.sh containment-only choice) (Codex) — `.agent/scripts/worktree_create.sh:751`, `.agent/scripts/merge_pr.sh:472`
- [x] (suggestion) A git root with no origin exits before the home repository is resolved, so a home skill PR there cannot be merged; defer that check (Codex) — `.agent/scripts/merge_pr.sh:443`
- [x] (suggestion) The home origin is now queried on every auto-detected merge, workspace PRs included; a home origin gh cannot query stops them with "Pass --type" (Claude adversarial) — `.agent/scripts/merge_pr.sh:625-634`
- [x] (suggestion) The skills' merge step says merge_pr.sh finds the PR in the home repository; for a root of several distros only when run from inside the distro folder; say so as for create/enter (Claude adversarial) — `.claude/skills/research/SKILL.md` step 8, `.claude/skills/inspiration-tracker/SKILL.md` step 10
- [x] (suggestion) Steps 1 and 4 read `<records>/...` before a worktree exists but give no command for finding the home checkout of a non-git root; step 4 also lacks the `<worktree path>/` prefix (Gemini) — `.claude/skills/inspiration-tracker/SKILL.md:90,239`
- [x] (suggestion) Step 8's "The commit hook refuses a line that names a listed source" is untrue in a project repo; point at the Committing check (Gemini) — `.claude/skills/inspiration-tracker/SKILL.md:407`
- [x] (suggestion) The research commit chain passes an absolute, unquoted `<digest path>` after the cd; use the quoted repo-relative path as the tracker does (Gemini) — `.claude/skills/research/SKILL.md:361-368`
- [x] (suggestion) The skill-block error still names $PROJECT_DIR and "its root's own repository" when the check ran on the home repository (Gemini) — `.agent/scripts/worktree_create.sh:963`
- [x] (suggestion) Home dedup compares checkout paths only; a separate home clone with the root's own origin makes every project PR collide; compare slugs too (Gemini) — `.agent/scripts/merge_pr.sh:477`
- [x] (suggestion) sitrep_root.sh does not read a project digest in its home repository (stated in design.md); open the follow-up issue so it is tracked (lead) — `.agent/scripts/sitrep_root.sh` (deferred: the host parked the sit-rep project-digest follow-up for the owner; no issue opened, noted in the Implementation entry)

## Implementation
**Status**: complete
**When**: 2026-12-09 13:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-728 at `44ec64cd`
**Addressed**: Local Review (Pre-Push) at `5bb90a81` (2026-12-09 13:01 -05:00)
**Commits**: bc91c0d1, d2d6ff5f, 63f2c463, 071fcc0e, 4b9dfc6f, b005b4f5, 6ef0a39a, 44ec64cd

### Actions
- [x] (must-fix) worktree_remove.sh --path on a root of several distros: the home lookup is asked from the root, then from the worktree's own main checkout when it is under the root and of its project (wt_home_lookup_dir); two-distro tests for --path and for a merge from inside the distro (failed 4 checks before the fix) — `.agent/scripts/worktree_remove.sh`
- [x] (must-fix) --repo for a home skill PR: under --repo a research or inspiration-tracker branch resolves the project and its home, and --repo naming the home's origin merges it as the project's skill PR, cleaned up in the home checkout; collision test then --repo <home> merge test; --repo <root's own> for such a branch while the home is another stays refused — `.agent/scripts/merge_pr.sh`
- [x] (must-fix) gh_create_pr.sh accepts a repository whose main checkout is the home records_home_root names from it; a scratch clone under the root is still refused; tests from a worktree of a non-git root's home and the home checkout (failed before). The suite now runs the wrapper from an rs_make sandbox (it is a records script now; test_records_sandbox 143/0) — `.agent/scripts/gh_create_pr.sh`
- [x] (must-fix) inspiration-tracker's shared clones keyed by the entry's owner/repo, and an existing clone whose origin is another repository stops the run; test_skill_paths asserts both and that no clone is keyed by <name> — `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (must-fix) both skills run check_private_sources.sh with no file names (every staged file); test_check_private_sources adds a staged leftover caught that way; test_skill_paths asserts no named-files check remains — `.claude/skills/research/SKILL.md`, `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (suggestion) caller directory vs an explicit --project <outer>: wt_home_lookup_dir uses the caller's directory only when records_owner names the root's own project (worktree_create, merge_pr, worktree_remove); unit test of the three cases — `.agent/scripts/_worktree_helpers.sh`
- [x] (suggestion) a git root with no origin: the refusal waits until the home is known; a home PR there is merged (test), a root with no origin and no other home is still refused (test) — `.agent/scripts/merge_pr.sh`
- [x] (suggestion) a home origin gh cannot ask no longer stops other merges: a warning when a PR is found elsewhere, gh's error in the not-found message (tests) — `.agent/scripts/merge_pr.sh`
- [x] (suggestion) the merge steps say merge_pr.sh finds a distro's PR only from inside the distro's folder — research step 8, inspiration-tracker step 10
- [x] (suggestion) inspiration-tracker gives the command that prints a project's home checkout for reading records before step 3; step 4 names the checkout it reads — `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (suggestion) step 8 points at the Committing check, the hook only in the workspace — `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (suggestion) the research chain adds the quoted worktree-relative digest path — `.claude/skills/research/SKILL.md`
- [x] (suggestion) the skill-block error names the home repository when it was checked; no test (the lookup already checks the home is a repository's top, so the branch is not reachable from a test without a stub) — `.agent/scripts/worktree_create.sh`
- [x] (suggestion) a home clone sharing the root's origin is asked once; such a skill's PR then runs on the home checkout (test) — `.agent/scripts/merge_pr.sh`
- [x] (suggestion) sitrep_root.sh project digest — `.agent/scripts/sitrep_root.sh` (deferred: the host parked the follow-up for the owner; no issue opened)

docs/design.md Merge gate updated for --repo and an unreachable home.

Suites run, each with bash from the worktree: test_checkpoint_269 43 passed, 0 failed; test_check_private_sources 46/0; test_dispatch_phase 244/0; test_fresh_clone_no_project 26/0; test_gh_create_issue PASS: 98 FAIL: 0; test_gh_create_pr PASS: 131 FAIL: 0; test_merge_pr_gate 259/0; test_merge_pr_root_resolution 6/0; test_merge_pr 187/0; test_merge_pr_skill 221/0; test_package_issue_loop 238/0; test_precommit_hook_path 30/0; test_project_documents 204/0; test_project_registry 429/0; test_records_sandbox 143/0; test_records_write_gate 68/0; test_ros2_colcon 1924/0; test_script_tests_hook_scope 524/0; test_sitrep_checks 312/0; test_skill_paths 314/0; test_user_tier_guard 72/0; test_user_tier_install 358/0; test_validate_workspace_stale 126/0; test_worktree_create PASS: 134 FAIL: 0; test_worktree_enter_stderr 35/0; test_worktree_main_root 250/0; test_worktree_remove 151/0.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 13:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-728 at `2eaf44be`
**Base**: main
**Depth**: Deep (reason: round 2, whole-diff classification: 22 files, +1729 -231; governance files AGENTS.md and design.md, enforcement scripts merge_pr.sh, worktree_create.sh, gh_create_pr.sh)
**Must-fix**: 2 | **Suggestions**: 10
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 5), not rising; fix and ship rather than another full round

Round-1 fixes checked: all five must-fix findings are fixed as described, with tests (test_merge_pr_skill 221/0, test_gh_create_pr 131/0, test_worktree_remove 151/0, test_check_private_sources 46/0, test_skill_paths 314/0, test_worktree_create 134/0, rerun by the lead). Both must-fix findings below are in merge_pr.sh's auto-detection, one introduced by the fix round's answer to a round-1 suggestion.

### Findings
- [x] (must-fix) A gh failure on the home repository is now only a warning when the PR number is found in the workspace or the root's repository, so the other same-numbered PR is merged when the home's research PR was meant (401/SSO/non-GitHub host); the workspace and root queries exit on the same failure (#173). Refuse when another repository has a hit, naming --repo (and --type workspace for a workspace PR), keep the not-found message as is; test (Claude adversarial, Codex) — `.agent/scripts/merge_pr.sh:684-704`
- [x] (must-fix) Without --repo, a skill/research-* or skill/inspiration-tracker-* PR found in the project root's own repository is merged as a report-only skill PR even when the home is another repository (PJ_HOME_ROOT set, PJ_HOME_SAME false) or the home lookup refused (PJ_HOME_ERR); such worktrees are only made in the home, and the --repo path refuses this case (tested there). Refuse it the same way in auto-detection; test (Gemini, Codex) — `.agent/scripts/merge_pr.sh:822-836`
- [x] (suggestion) Slug comparisons are case-sensitive (same_remote, the --repo home/root matches): Org/Repo vs org/repo gives a false collision or a package-PR refusal; compare lowercased slugs (Claude adversarial, Gemini) — `.agent/scripts/merge_pr.sh:474-482,621,629`
- [x] (suggestion) A git root with no origin whose home lookup refused exits with "no 'origin' remote" and never prints PJ_HOME_ERR; print it when set (Claude adversarial, Gemini) — `.agent/scripts/merge_pr.sh:513-518`
- [x] (suggestion) The home is accepted only when basename(git-common-dir) is .git, so a --separate-git-dir or submodule home is refused although records_home_root takes it as a main checkout; use git worktree list's first entry (Claude adversarial, Gemini) — `.agent/scripts/gh_create_pr.sh:178`, `.agent/scripts/worktree_remove.sh:354` (deferred: larger: changes the home check in two scripts for a layout (separate git dir, submodule home) no current project uses; left for a follow-up)
- [x] (suggestion) Clone re-key has no note to remove old inspiration/<name>/ clones (a name equal to an owner nests the new clone inside the old one); HAVE keeps a trailing slash and case; MAIN_ROOT is not checked non-empty (Claude adversarial, Gemini) — `.claude/skills/inspiration-tracker/SKILL.md:203-233` (deferred: several doc items, partly speculative (a name equal to an owner); left for a follow-up)
- [x] (suggestion) After git fetch the block reads the clone's HEAD, which fetch does not move, so a reused clone surveys and records a stale SHA; reset to or read origin's fetched head (Codex) — `.claude/skills/inspiration-tracker/SKILL.md:228-232`
- [x] (suggestion) worktree_enter.sh/worktree_remove.sh --skill pick the newest skill-<project>-<skill>-* worktree, so with research worktrees open for two distros of one project, a resumed run's enter prints the other distro's worktree; filter by the home's git common dir (Codex) — `.agent/scripts/_worktree_helpers.sh:1107` (find_worktree_by_skill), `.agent/scripts/worktree_enter.sh:268` (deferred: larger: needs a home-aware filter in find_worktree_by_skill and both callers; two distros' research worktrees open at once is rare; left for a follow-up)
- [x] (suggestion) The skills' WS_ROOT fallback is the relative "." and the commit/push chains cd into the worktree before using it; make it absolute before the cd (fails closed today) (Codex, Gemini) — `.claude/skills/research/SKILL.md:359`, `.claude/skills/inspiration-tracker/SKILL.md:454` (deferred: fails closed today; changing the WS_ROOT idiom in both skills is wider than this last pass)
- [x] (suggestion) --repo <home> for a skill PR when the project cannot be resolved (several registered, no --project) or its home lookup refuses ends in the generic package-repository refusal; say why the home was not recognised (Gemini) — `.agent/scripts/merge_pr.sh:618` (deferred: message-only improvement across several resolution paths; the refusal is safe as is; left for a follow-up)
- [x] (suggestion) The root-and-home collision tells the user to pass --repo, but --repo <root's own> merges the root's PR as a package PR (no project lookup under --repo) and refuses an onboard-project PR; say so or resolve the project there too (Gemini) — `.agent/scripts/merge_pr.sh:708-716`
- [x] (suggestion) No worktree_create test for a git root whose home_repo names a different repository (merge_pr's suite has one) (Gemini) — `.agent/scripts/tests/test_worktree_create.sh`

## Implementation
**Status**: complete
**When**: 2026-12-09 13:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-728 at `433cc086`
**Addressed**: Local Review (Pre-Push) at `2eaf44be` (2026-12-09 13:33 -05:00)
**Commits**: 59f927be, 465eca46, b9b058b7, 433cc086

### Actions
- [x] (must-fix) A gh failure on the home repository with the PR number open in the workspace or the root's repository now refuses (exit 1, nothing merged), showing gh's error and naming --type workspace (a workspace PR) or --repo (the root's own, merged then as a package PR); tests: a workspace PR refused then merged with --type workspace, a root PR refused naming --repo — `.agent/scripts/merge_pr.sh` (home query in auto-detection)
- [x] (must-fix) Without --repo, a research or inspiration-tracker PR in the root's own repository is refused when the home is another repository (names it) or the home lookup refused (shows its error), as the --repo path does; tests for both — `.agent/scripts/merge_pr.sh` (after the branch classifier)
- [x] (suggestion) Slugs compared without case: same_remote and the --repo matches against the workspace, root and home remotes (new remote_is_repo); test: --repo org/famhome for an Org/FamHome home merges the research PR as the project's — `.agent/scripts/merge_pr.sh`
- [x] (suggestion) A git root with no origin whose home lookup refused now shows the lookup's error in the refusal; test — `.agent/scripts/merge_pr.sh`
- [x] (suggestion) The root-and-home collision message says --repo <root's own> merges a package pull request (cleanup only through a .worktree-repos manifest; an onboard-project PR refused there) — `.agent/scripts/merge_pr.sh`
- [x] (suggestion) A reused inspiration-tracker clone is reset to the fetched upstream tip (fetch --depth=1 origin HEAD, reset --hard FETCH_HEAD), so UPSTREAM_SHA is current — `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (suggestion) worktree_create test for a git root whose home_repo names another repository: the research worktree is of the home, draft PR slug the home's, no skill branch in the root — `.agent/scripts/tests/test_worktree_create.sh`
- [x] (suggestion) home accepted only when basename(git-common-dir) is .git — `.agent/scripts/gh_create_pr.sh:178`, `.agent/scripts/worktree_remove.sh:354` (deferred: larger, two scripts, for a layout no current project uses; follow-up)
- [x] (suggestion) clone re-key notes (old inspiration/<name>/ clones, HAVE trailing slash/case, MAIN_ROOT empty) — `.claude/skills/inspiration-tracker/SKILL.md` (deferred: several doc items, partly speculative; follow-up)
- [x] (suggestion) find_worktree_by_skill picks another distro's worktree — `.agent/scripts/_worktree_helpers.sh` (deferred: larger, needs a home-aware filter in the helper and both callers; rare case; follow-up)
- [x] (suggestion) skills' relative WS_ROOT fallback before cd — research and inspiration-tracker SKILL.md (deferred: fails closed today; wider idiom change than this last pass)
- [x] (suggestion) --repo <home> refusal does not say why the home was not recognised — `.agent/scripts/merge_pr.sh:618` (deferred: message-only, several paths, refusal already safe; follow-up)

### Suites run
- test_merge_pr_skill.sh: test_merge_pr_skill: 244 passed, 0 failed
- test_worktree_create.sh: PASS: 135, FAIL: 0
- test_merge_pr.sh: === Results: 187 passed, 0 failed ===
- test_merge_pr_gate.sh: test_merge_pr_gate: 259 passed, 0 failed
- test_merge_pr_root_resolution.sh: === Results: 6 passed, 0 failed ===
- test_checkpoint_269.sh: test_checkpoint_269: 43 passed, 0 failed
- test_dispatch_phase.sh: test_dispatch_phase: 244 passed, 0 failed
- test_package_issue_loop.sh: test_package_issue_loop: 238 passed, 0 failed
- test_project_documents.sh: test_project_documents: 204 passed, 0 failed
- test_records_write_gate.sh: test_records_write_gate: 68 passed, 0 failed
- test_user_tier_guard.sh: test_user_tier_guard: 72 passed, 0 failed
- test_project_registry.sh: === Results: 429 passed, 0 failed ===
- test_worktree_main_root.sh: test_worktree_main_root: 250 passed, 0 failed
- test_records_sandbox.sh: test_records_sandbox: 143 passed, 0 failed
- test_skill_paths.sh: test_skill_paths: 314 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 13:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-728 at `1650f905`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Cross-model: skipped (round-3 convergence check, per handoff). Scope: the round-2 entry's two must-fix findings and the fix diff 1963fd9c..1650f905 (merge_pr.sh, inspiration-tracker SKILL.md, two test files). Both must-fix findings are fixed: a gh failure on the home with the number open in the workspace or the root now exits 1 naming --type workspace or --repo (tested both ways); a research/inspiration-tracker PR in the root's own repository is refused when PJ_HOME_ROOT or PJ_HOME_ERR is set, after the PJ_HOME_SAME branch so the same-origin home case still merges (tested for both). The case-insensitive slug match, the no-origin refusal's home error, the fetch-and-reset of a reused clone ((fetch && reset) || exit 1) and the new worktree_create test introduce no defect found. Rerun by the reviewer: test_merge_pr_skill 244/0, test_worktree_create 135/0, test_merge_pr 187/0; shellcheck --severity=warning merge_pr.sh clean.

### Findings
- [ ] (suggestion) When the number is open in both the workspace and the root and the home query fails, the refusal names only the workspace and suggests --type workspace; the PR is still refused, nothing merged, so message-only — `.agent/scripts/merge_pr.sh:718-723`

## Checkpoint
**Status**: complete
**When**: 2026-12-09 13:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 convergence check approved with no must-fix; ship recommended; branch not behind main)
**After**: publish
**Decision**: publish

Publish: push feature/issue-728 and open the pull request with the decision summary.

## Integrated Review
**Status**: complete
**When**: 2026-12-09 13:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #741 at `e31f58e`
**Sources**: 2 (Local Review (Pre-Push) @ `1650f90` (covers e31f58e via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No GitHub reviews or conversation comments on the PR. No check ran on the head: `validate.yml` triggers only on push to main, schedule and workflow_dispatch, so a pull request gets no check-runs; the merge has no CI result to rest on and the suites listed in the Implementation entries are the evidence.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ 1650f90) When the PR number is open in both the workspace and the root and the home query fails, the refusal names only the workspace and suggests --type workspace — `.agent/scripts/merge_pr.sh:718-723` (valid, verified at head: the WS_HIT branch prints "workspace" even when PJ_HIT is also true; deferred as the PR body states: message-only, the merge is still refused and nothing is merged)

Earlier deferred suggestions listed in the PR body (home accepted only with a `.git` directory; clone re-key notes; `find_worktree_by_skill` across distros; relative `WS_ROOT` fallback; `--repo <home>` refusal wording) were ruled on in the round-2 fix entry and are closed on the timeline; classified here as valid, deferred, none must-fix. None has a follow-up issue yet.

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-09 13:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #741 at `7377e01`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 3 | **Suggestions**: 3

### Findings
- [x] (must-fix) A refused home lookup (e.g. merge run from a multi-distro root) leaves PJ_HOME_REMOTE empty, so a workspace or root PR of the same number is merged without the home being ruled out; treat it like the gh-failure case and require --repo/--type — `.agent/scripts/merge_pr.sh:706`
- [x] (must-fix) Skill worktree lookup (find_worktree_by_skill, used by worktree_enter.sh and worktree_remove.sh --skill) picks the newest skill-<project>-<skill>-* under the root regardless of home repository, so with a multi-distro root a run can enter or remove another distro's worktree; filter by the resolved home repository — `.agent/scripts/worktree_enter.sh:268`
- [x] (must-fix) Clone origin check strips through 'github.com[:/]' unanchored, so an origin like notgithub.com/org/repo passes as org/repo before fetch+reset; anchor the host (or use extract_gh_slug) — `.claude/skills/inspiration-tracker/SKILL.md:223`
- [x] (suggestion) Home-repo acceptance assumes the common git dir is <main>/.git; a --separate-git-dir home passes records_home_root but is refused here (same assumption in worktree_remove.sh) — `.agent/scripts/gh_create_pr.sh:179` (deferred: a --separate-git-dir home is not a layout records_home_root's callers or worktree_create.sh make; out of this issue's scope)
- [x] (suggestion) Two runs tracking the same repo share one scratchpad clone and can fetch/reset it under each other, so UPSTREAM_SHA may not match the surveyed tree — `.claude/skills/inspiration-tracker/SKILL.md:230` (deferred: two concurrent tracker runs on one repo is a rare race; serializing the shared clone needs a lock design of its own)
- [x] (suggestion) Project digest name is inspiration_<name>_digest.md, the plan says inspiration_<name>.md; align the plan or the skill — `.claude/skills/inspiration-tracker/SKILL.md:83`

## Implementation
**Status**: complete
**When**: 2026-12-09 14:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #741 at `d6380e40`
**Addressed**: Local Review at `7377e01` (2026-12-09 13:48 -05:00)
**Commits**: 59cca07a, 73f8d3e2, 07a56c93, d6380e40

### Actions
- [x] (must-fix) A refused home lookup no longer lets a workspace or root PR of the same number merge: it stops as a gh failure on the home does, naming --type workspace or --repo; a project with no home at all (records_home_root's "sets no home_repo" refusal) is exempt, and a malformed settings file stops the merge with exit 2 before any repository is asked. Tests: test_merge_pr_skill.sh (refused lookup on a distro root vs a workspace PR, adapter failure vs a root PR, home with no origin, no-home project still merges); test_merge_pr_gate.sh cw-project-bad now expects the settings refusal — `.agent/scripts/merge_pr.sh:706`
- [x] (must-fix) worktree_enter.sh and worktree_remove.sh --skill take a research or inspiration-tracker project worktree only of the home repository the caller's directory resolves to (new wt_find_skill_worktree in _worktree_helpers.sh); when that lookup refuses and the worktrees are of several repositories, they refuse (exit 1, naming each). design.md's worktree section says so. Test: test_merge_pr_skill.sh, a two-distro root with distro B's worktree newer: enter/remove from distro A take A's, from the root they refuse, and with one repository's left they take it — `.agent/scripts/worktree_enter.sh:268`
- [x] (must-fix) The clone origin check reads the origin with extract_gh_slug (host anchored) instead of the unanchored sed. Test: test_skill_paths.sh checks the block's text, that no unanchored `github\.com[:/]` strip is left, and that extract_gh_slug gives no slug for notgithub.com and github.com.evil.example URLs — `.claude/skills/inspiration-tracker/SKILL.md:223`
- [x] (suggestion) --separate-git-dir home — `.agent/scripts/gh_create_pr.sh:179` (deferred: a --separate-git-dir home is not a layout records_home_root's callers or worktree_create.sh make; out of this issue's scope)
- [x] (suggestion) Shared scratchpad clone race — `.claude/skills/inspiration-tracker/SKILL.md:230` (deferred: two concurrent tracker runs on one repo is a rare race; serializing the shared clone needs a lock design of its own)
- [x] (suggestion) The plan now names the project digest inspiration_<name>_digest.md, as the skill does — `.agent/work-plans/issue-728/plan.md:23`

### Suites run (each on its own, final state)
- test_merge_pr_skill.sh: 276 passed, 0 failed
- test_merge_pr_gate.sh: 259 passed, 0 failed
- test_merge_pr.sh: 187 passed, 0 failed
- test_merge_pr_root_resolution.sh: 6 passed, 0 failed
- test_worktree_remove.sh: 151 passed, 0 failed
- test_worktree_enter_stderr.sh: 35 passed, 0 failed
- test_worktree_create.sh: PASS 135, FAIL 0
- test_worktree_main_root.sh: 250 passed, 0 failed
- test_skill_paths.sh: 321 passed, 0 failed
- test_project_registry.sh 429/0, test_dispatch_phase.sh 244/0, test_plan_correlation.sh 18/0, test_precommit_hook_path.sh 30/0, test_review_code_convergence.sh 54/0, test_ros2_colcon.sh 1924/0, test_script_tests_hook_scope.sh 524/0, test_sitrep_checks.sh 312/0, test_triage_reviews_integration.sh 70/0, test_user_tier_guard.sh 72/0, test_validate_workspace_stale.sh 126/0, test_project_documents.sh 204/0, test_records_sandbox.sh 143/0, test_package_issue_loop.sh 238/0, test_checkpoint_269.sh 43/0, test_records_write_gate.sh 68/0 (passed/failed)
- The new tests were checked to fail against the pre-fix scripts (merge_pr.sh: 10 failures; worktree_enter.sh/worktree_remove.sh: 9 failures).

## Local Review
**Status**: complete
**When**: 2026-12-09 14:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #741 at `5b28b83`
**Depth**: Deep (reason: fix-round re-review of the cold read's must-fix findings; whole diff +2324/-242 across merge_pr.sh, worktree scripts, skills and docs)
**Must-fix**: 2 | **Suggestions**: 9

Re-review of the fix pass 69baad6d..5b28b83b. The three cold-read must-fix findings are fixed: merge_pr.sh stops when the home lookup refuses or the home has no origin and the number is open in the workspace or root (exceptions: "sets no home_repo", where worktree_create.sh makes no skill worktree, and exit 2 on malformed settings/registry before any query; both verified against records_home_root's return codes); wt_find_skill_worktree filters by the caller's home common dir (physical paths both sides; PROJECT_REPO is derived from the cwd when --project is omitted, so the skills' calls are filtered); the clone check uses the host-anchored extract_gh_slug. cw-project-bad's new expectation is sound: the settings parser's specific reason ("ci_wait must be 'wait' or 'never'") is still printed through resolve_project_home's stderr. Specialists: static (shellcheck --severity=warning on the 7 changed .sh files: clean), governance, plan drift (plan.md digest name aligned; no drift), Claude adversarial (ran: no must-fix; test_merge_pr_skill 276/0, test_skill_paths 321/0, test_merge_pr_gate 259/0), cross-model gemini (ran, substantive) and codex (ran, substantive).

### Findings
- [x] (must-fix) design.md's merge gate still says a refused home lookup or a home gh cannot ask is shown only when no repository has the PR open (a warning when one does); merge_pr.sh now stops the merge in both cases unless the project has no home. State the stop and the --type workspace / --repo escapes (ADR-0017) (lead, Gemini, Codex) — `docs/design.md:1129-1131`
- [x] (must-fix) wt_find_skill_worktree's fallback counts an empty common dir (a candidate git cannot read) as no repository: `case` matches the empty entry against the empty `commons`, so n stays 0, a later readable candidate makes n=1, the refusal is skipped and the unfiltered find_worktree_by_skill can pick either; use a non-empty sentinel or refuse on an unreadable candidate, and test it (Gemini, Codex) — `.agent/scripts/_worktree_helpers.sh:1214-1222`
- [x] (suggestion) The new exit 2 on a malformed project settings file also stops a workspace PR (or a --repo skill branch that ends a package PR) whenever PJ_REPO_ROOT resolves, though that merge never reads the file; the comment's "the merge would read the same file" is wrong and the message names no --type workspace escape: narrow it or fix comment and message (Claude adversarial) — `.agent/scripts/merge_pr.sh:509-517`
- [x] (suggestion) wt_find_skill_worktree treats records_home_root exit 2 (malformed settings/registry) as a refused lookup and may still take a worktree, while merge_pr.sh stops on it; fail closed on 2 (Claude adversarial, Gemini) — `.agent/scripts/_worktree_helpers.sh:1194-1206` (deferred: left by the host for this last pass: a worktree pick with a malformed settings file still refuses when worktrees of several repositories exist; fail-closed on 2 is a follow-up)
- [x] (suggestion) worktree_enter.sh/worktree_remove.sh send wt_resolve_project_repo_root's failure to /dev/null and pass an empty root, so wt_find_skill_worktree silently falls back to the unfiltered newest worktree (the old bug); refuse instead for a project-type home-repo skill (Claude adversarial) — `.agent/scripts/worktree_enter.sh:272-274`, `.agent/scripts/worktree_remove.sh:389-391` (deferred: left by the host for this last pass: an unresolved project root is a rarer path than the multi-distro case fixed here; follow-up)
- [x] (suggestion) From inside distro A only A's home is asked, so a same-numbered research PR in distro B's home is not ruled out when the root's PR merges (from the root the merge stops); say so in the header or ask every distro's home (Claude adversarial) — `.agent/scripts/merge_pr.sh:745-772` (deferred: left by the host for this last pass: from inside a distro the caller's home is the one meant; asking every distro's home is a design change for a follow-up)
- [x] (suggestion) HM_HIT is set for any open home PR, so a home PR that could never be merged from the home (not a research/inspiration-tracker branch) still blocks a root PR of the same number, and the --repo escape merges the root's PR as a package PR (manifest-only cleanup); classify the home hit by branch before the collision check (Codex) — `.agent/scripts/merge_pr.sh:754-786` (deferred: left by the host for this last pass: the collision stop fails closed (nothing merged) and --repo names the one meant; classifying the home hit is a refinement)
- [x] (suggestion) Messages: stop_home_not_asked prints "(not resolved)" when the home resolved but has no origin; with both WS_HIT and PJ_HIT it names only the workspace (earlier deferred) (Gemini) — `.agent/scripts/merge_pr.sh:697,771` (deferred: left by the host for this last pass: message wording only, the stop itself is right)
- [x] (suggestion) Clone check: the STOP line says "no origin" for a non-GitHub origin (print the raw URL); the slug compare is case-sensitive (fails closed); the fresh `git clone` has no `|| exit 1`, so a failed clone runs on with an empty UPSTREAM_SHA (lead, Gemini, Claude adversarial) — `.claude/skills/inspiration-tracker/SKILL.md:223-238` (deferred: left by the host for this last pass: skill text polish of the clone check; the case-sensitive compare fails closed)
- [x] (suggestion) gh_create_pr.sh accepts a home repository by REPO_ROOT alone, without checking that _CURRENT_SLUG (what gh targets, e.g. a gh-resolved upstream) is the home's origin (Gemini) — `.agent/scripts/gh_create_pr.sh:176-191` (deferred: left by the host for this last pass: the PR target check predates this change's risk; follow-up)
- [x] (suggestion) Re-raised deferrals: relative WS_ROOT fallback after cd in the skills' commit/PR chains (Codex, Gemini); the `.git`-basename home check, whose deferral reason is weakened because records_home_root explicitly accepts a --separate-git-dir main checkout (Codex, Gemini); the shared-clone fetch/reset race (Codex). Revisit or open follow-up issues — `.claude/skills/research/SKILL.md:359`, `.agent/scripts/gh_create_pr.sh:179`, `.claude/skills/inspiration-tracker/SKILL.md:233` (deferred: left by the host for this last pass: re-raised deferrals stay deferred; revisit in follow-up issues)

## Implementation
**Status**: complete
**When**: 2026-12-09 14:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #741 at `3f661bf7`
**Addressed**: Local Review at `5b28b83` (2026-12-09 14:31 -05:00)
**Commits**: 6cf83819, 9e9d14e8, 3f661bf7

### Actions
- [x] (must-fix) design.md's merge gate now says a refused home lookup (a malformed settings file included), a home with no origin, or a home gh cannot ask stops the merge when the workspace or the root's repository has the PR number open, naming --type workspace and --repo; no home at all is not stopped; the root's own PR with a malformed settings file stops with exit 2 — `docs/design.md:1129-1137`
- [x] (must-fix) wt_find_skill_worktree counts a worktree git cannot read as a repository of its own (a sentinel per path), so the refusal is not skipped and the unfiltered pick cannot choose; tested in test_merge_pr_skill.sh (a newer candidate whose admin folder is gone beside one repository's: enter and remove refuse, both kept) — `.agent/scripts/_worktree_helpers.sh:1218-1226`
- [x] (suggestion) a malformed project settings file no longer exits 2 before any lookup: it is kept as a refused home lookup (PJ_HOME_MALFORMED), so a workspace PR is stopped only as any refused lookup is, with a message naming --type workspace, which merges it; a PR of the root's own repository still stops with exit 2 (its merge reads the file); a --repo skill branch that stays a package PR warns instead of stopping; comment fixed; tested in test_merge_pr_skill.sh (two new tests) and the cw-project-bad comment in test_merge_pr_gate.sh — `.agent/scripts/merge_pr.sh:509-517`
- [x] (suggestion) records_home_root exit 2 in wt_find_skill_worktree — `.agent/scripts/_worktree_helpers.sh:1194-1206` (deferred: left by the host for this last pass; with worktrees of several repositories it still refuses; fail-closed on 2 is a follow-up)
- [x] (suggestion) worktree_enter/remove pass an empty root on a failed root resolution — `.agent/scripts/worktree_enter.sh:272-274` (deferred: left by the host for this last pass; a rarer path than the multi-distro case fixed here)
- [x] (suggestion) from inside distro A only A's home is asked — `.agent/scripts/merge_pr.sh:745-772` (deferred: left by the host; asking every distro's home is a design change)
- [x] (suggestion) HM_HIT set for any open home PR — `.agent/scripts/merge_pr.sh:754-786` (deferred: left by the host; the collision stop fails closed and --repo names the one meant)
- [x] (suggestion) stop_home_not_asked wording — `.agent/scripts/merge_pr.sh:697,771` (deferred: left by the host; wording only, the stop is right)
- [x] (suggestion) clone check messages, case-sensitive compare, `git clone` without `|| exit 1` — `.claude/skills/inspiration-tracker/SKILL.md:223-238` (deferred: left by the host; skill text polish, the compare fails closed)
- [x] (suggestion) gh_create_pr.sh accepts a home by REPO_ROOT alone — `.agent/scripts/gh_create_pr.sh:176-191` (deferred: left by the host; follow-up)
- [x] (suggestion) re-raised deferrals (relative WS_ROOT fallback, `.git`-basename home check, shared-clone race) — `.claude/skills/research/SKILL.md:359` (deferred: left by the host; they stay deferred for follow-up issues)

### Suites (each run on its own)
- test_merge_pr_gate.sh: test_merge_pr_gate: 259 passed, 0 failed
- test_merge_pr_skill.sh: test_merge_pr_skill: 294 passed, 0 failed
- test_merge_pr.sh: === Results: 187 passed, 0 failed ===
- test_merge_pr_root_resolution.sh: === Results: 6 passed, 0 failed ===
- test_worktree_enter_stderr.sh: === Results: 35 passed, 0 failed ===
- test_worktree_remove.sh: test_worktree_remove: 151 passed, 0 failed
- test_worktree_create.sh: PASS: 135 / FAIL: 0
- test_worktree_main_root.sh: test_worktree_main_root: 250 passed, 0 failed
- test_precommit_hook_path.sh: test_precommit_hook_path: 30 passed, 0 failed
- test_sitrep_checks.sh: test_sitrep_checks: 312 passed, 0 failed
- test_dispatch_phase.sh: test_dispatch_phase: 244 passed, 0 failed
- test_project_registry.sh: === Results: 429 passed, 0 failed ===
- test_ros2_colcon.sh: === Results: 1924 passed, 0 failed, 0 skipped ===
- test_checkpoint_269.sh: test_checkpoint_269: 43 passed, 0 failed
- test_user_tier_guard.sh: test_user_tier_guard: 72 passed, 0 failed
- test_records_sandbox.sh: test_records_sandbox: 143 passed, 0 failed
- test_records_write_gate.sh: test_records_write_gate: 68 passed, 0 failed
- test_project_documents.sh: test_project_documents: 204 passed, 0 failed
- test_package_issue_loop.sh: test_package_issue_loop: 238 passed, 0 failed
- test_skill_paths.sh: test_skill_paths: 321 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-09 14:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #741 at `5f8c10d8`
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Narrow convergence check on the previous Local Review's two must-fix findings and the fix diff 1e09a667..5f8c10d8. Both fixed: docs/design.md:1129-1137 now states that a refused home lookup (malformed settings included), a home with no origin, or a home gh cannot ask stops the merge when the workspace or root has the number open, naming --type workspace and --repo, with no-home and the root-PR exit 2 cases (matches merge_pr.sh:774-790); wt_find_skill_worktree gives an unreadable candidate a per-path sentinel (_worktree_helpers.sh:1221-1224), so it counts as its own repository, tested (enter and remove refuse, both kept). Malformed-settings change (merge_pr.sh:509-518, 671-676, 776-784) checked for new defects: a workspace PR stops exit 1 via stop_home_not_asked and --type workspace skips resolve_project_home and merges (ci_wait read as workspace); the root's own PR stops exit 2; a --repo package PR warns and reads no project ci_wait; no hits falls to the not-found message showing the error. No new defect. Host decision (owner may veto): a workspace PR without --type still stops on a malformed settings file, failing closed. Cross-model skipped (round-3 convergence check, per handoff); no cold read. Verified: shellcheck --severity=warning on the 4 changed .sh files clean; test_merge_pr_skill 294/0, test_merge_pr_gate 259/0.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-09 14:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #741 at `29dac56`
**Sources**: 4 (Local Review @ `7377e01` (Codex cold read, 3 must-fix, fixed in 59cca07a..d6380e40), Local Review @ `5b28b83` (PR-mode re-review, 2 must-fix, fixed in 6cf83819..3f661bf7), Local Review @ `5f8c10d8` (convergence check, approved, 0 findings; covers 29dac56 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0

**CI**: none

No GitHub reviews, inline comments or conversation comments on the PR; no check-runs on the head (`validate.yml` does not run on pull requests), so the suites listed in the two Implementation entries are the evidence. `review_progress.sh sources` returns no open local findings at the head; the one dropped entry (Local Review (Pre-Push) @ `1650f90`, stale) holds the WS_HIT/PJ_HIT message suggestion already ruled on (deferred) in the previous Integrated Review.

All five must-fix findings since the previous Integrated Review were verified fixed by the convergence check at `5f8c10d8`; the head adds only a progress.md commit.

Deferred suggestions (classified valid, none must-fix, closed on the timeline in the fix entries; not reopened, no follow-up issue yet):
- wt_find_skill_worktree treats records_home_root exit 2 (malformed settings) as a refused lookup rather than failing closed — `.agent/scripts/_worktree_helpers.sh`
- worktree_enter/remove pass an empty root when root resolution fails, falling back to the unfiltered pick — `.agent/scripts/worktree_enter.sh`, `.agent/scripts/worktree_remove.sh`
- from inside distro A only A's home is asked for a same-numbered PR — `.agent/scripts/merge_pr.sh`
- HM_HIT counts any open home PR, not only research/inspiration-tracker branches — `.agent/scripts/merge_pr.sh`
- message wording: stop_home_not_asked prints "(not resolved)" for a home with no origin; with WS_HIT and PJ_HIT the refusal names only the workspace — `.agent/scripts/merge_pr.sh`
- clone check polish: STOP line says "no origin" for a non-GitHub origin, case-sensitive slug compare (fails closed), `git clone` without `|| exit 1` — `.claude/skills/inspiration-tracker/SKILL.md`
- gh_create_pr.sh accepts a home by REPO_ROOT alone without matching the gh target slug — `.agent/scripts/gh_create_pr.sh`
- `.git`-basename home check refuses a --separate-git-dir home — `.agent/scripts/gh_create_pr.sh`, `.agent/scripts/worktree_remove.sh`
- shared scratchpad clone fetch/reset race between concurrent tracker runs — `.claude/skills/inspiration-tracker/SKILL.md`
- relative WS_ROOT fallback after cd in the skills' commit/PR chains — `.claude/skills/research/SKILL.md`

Host decision open to the owner's veto (listed, not decided here): a workspace PR merged without --type still stops (exit 1, naming --type workspace) when the project's settings file is malformed, failing closed; the root's own PR stops with exit 2 — `.agent/scripts/merge_pr.sh:505-518,772-790`.

### Findings

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-09 14:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"yes, merge 741" (owner, 2026-12-09). D13 (a workspace PR without --type stops on a malformed project settings file) stands, not vetoed.

## Local Review
**Status**: complete
**When**: 2026-12-09 14:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #741 at `29aaefef`
**Depth**: Standard (reason: narrow convergence check per handoff: the merge of origin/main since the review at 29dac56; no cross-model, no cold read)
**Must-fix**: 0 | **Suggestions**: 0

Merge 9f678c0c checked both ways against merge base f9422c0b: `git diff 717ddb48 9f678c0c` equals `git diff f9422c0b ca9d66ab` (main's changes) and `git diff ca9d66ab 9f678c0c` equals `git diff f9422c0b 717ddb48` (this branch's changes), except blob hashes, hunk offsets and the one dropped docs/design.md Change log row (the conflict, resolved to main's side, as #734 intends). Nothing of the branch lost; 29aaefef adds only progress.md. Suites at head: test_skill_paths 321 passed, 0 failed; test_merge_pr_skill 294 passed, 0 failed; test_worktree_create 135 passed, 0 failed.

### Findings
- [ ] No issues found. LGTM.
