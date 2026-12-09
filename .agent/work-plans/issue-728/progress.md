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
