---
issue: 596
---

# Issue #596 — design-discussion stops for a multi-repository project: the root has no repository, its package repositories do

## Issue Review
**Status**: complete
**When**: 2026-12-16 12:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #596

### Scope Assessment

**Well-scoped?** Not as one pull request. The title and body are design-discussion only; the 2026-12-03 comment widened it to sit-rep and audit-project (D1 to D3). Recommend three parts, design-discussion first: (A) design-discussion accepts an anchor in a package repository and drops the root-level `github`/`issues` stop for a root with no repository; (B) the document lookup (goals, design, roadmap) for a root with no repository; (C) sit-rep and audit-project for such a root (pull requests and CI read across package repositories, D3). Each part is independently useful and independently testable.
**Right repo?** Yes, workspace (skills and scripts). The re-run of project11's onboarding is project-side and tracked with #439.
**Serves**: Works from the owner's direction (2026-12-16) to bring the project11 design-session experience into design-discussion; the goal and design section are for the owner to confirm. Candidate: README `#workspace-goals` "Projects stay in their own repositories" (or the closest section there) and `docs/design.md#<project-and-repository-section>`; not verified here.
**Design picture?** Changes the project-root and home-repository section: ADR-0022 (parts with their own design) meets issue 726's home repository. Already decided by 726, so Part A only applies it. D2 and D3 are new mechanism; the owner need not decide them (mechanism questions).
**Dependencies**: #726 (home repository, merged), #551 (document settings, closed), #441 (cross-repository tools through the adapter), #544/#393 (records not tied to GitHub issues), #370 (trial notes) and the design-discussion skill rewrite from the project11 experience are separate work and out of scope here.

Checked against today's code:

- **Issue 726 answers the home-repository half of D1.** `records_home_root` (`.agent/scripts/_resolve_work_plans_dir.sh`) returns the checkout that holds project-wide records: the `home_repo` setting resolved through `adapter repos`, or the root itself when it is a git repository. `project_setting.sh list project11` now shows `home_repo=unh_marine_autonomy`, resolving to `/home/roland/project11/rolling/core/src/unh_marine_autonomy`. `worktree_create.sh --skill research --type project` already uses it. What is left: nothing outside the research skill reads it. `design-discussion` Step 0 still runs `project_integration_audit.sh --facts` at the root; run today at `~/project11/rolling` it still says `github: no`, `issues: no`, `prs: no`, `multi_component: yes (175 directories)`, so the skill's stop-before-any-tracked-write rule still fires. `sitrep_root.sh` and `audit-project` do not call `records_home_root` at all (grep: only `worktree_create.sh`, `worktree_remove.sh`, `project_setting.sh` and the helpers do).
- **Issue 551 settings can point into a package repository, but only half the way.** `project_document_path` (`.agent/scripts/_project_registry.sh`) takes a path relative to the root and requires the file to resolve inside it, so `goals=core/src/unh_marine_autonomy/VISION.md` is accepted for a root that is not a git repository (the rule is "inside the project", not "inside the root's repository"). So D2 is mostly present as a setting. But `project_setting.sh list project11` shows no `goals`, `design` or `roadmap` set today (the goals setting the 2026-12-03 comment saw is gone or never saved), and onboarding has not been re-run. Even when set, `sitrep_root.sh` does not follow: its design checks (`check_decision_register`, `check_design_anchors`, `check_documentation`, `check_roadmap_rows`) read the file as committed on the root's own default branch and need `own_repo=yes`; run at `~/project11` today it prints `own_repo=no`, `pr_source=none` and skips every check. A set path would make `design=` and `roadmap=` non-empty but the checks would still be skipped, and `pr_source` and the work-in-flight list stay empty. Part C must therefore resolve the repository that owns the document (home repository for the root's documents, the package repository the setting's path falls in) and run the git-reading checks there.
- **Audit-project** has nothing in its text that reads the home repository either; its `github=no` skip table (SKILL.md line 310) is the root-level answer it gives for project11. That is a wrong answer for a root with `home_repo`, not a sound one.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | Action needed | Decide per skill which level a fact belongs to: the root's facts (`github`, `issues`) stay root-level and honest ("no repository of its own"); the level being discussed or checked is resolved through `home_repo` or the package repository that owns the document. Do not make the audit lie that the root has a remote. |
| Keep one current design | Action needed | Part A applies the 726 decision; D1/D3 for sit-rep and audit-project change how a root without a repository is read. Name the design section and update it in the same change (ADR-0017); show the owner the picture before Part C. |
| Only what's needed | Watch | Part A should reuse `records_home_root` and the `run-issue` package-repository route (#429) and add no new lookup. Do not add per-package-repository `github`/`issues` facts to the audit unless Part C needs them (#441 asks for the adapter route). |
| Enforcement over documentation | Watch | The Step 0 stop is prose in the skill; the fix is prose plus a lookup. Add a test around whatever script gains the lookup (a `sitrep_root.sh` fixture with a root that is not a repository and `home_repo` set). |
| Ask about what matters, and show how much | Watch | Only one goal question for the owner: when the anchor for a part in a package repository is the home repository's issue or the package repository's own (see Recommendations). The rest are mechanism choices. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0022 (parts with their own design) | Yes | A part inside a package repository is the case; the root's design changes only where what crosses the boundary changes. |
| ADR-0017 (design document kept current) | Yes | See the Keep one current design row. |
| ADR-0013 (progress timeline) | Yes | Records for a part in a package repository must land in that repository's work-plans through the records gate (`records_path`), not the root. |
| ADR-0011 (adapter contract) | Yes | `adapter repos` is how `home_repo` and package repositories are named; do not shell out to find them. |
| ADR-0010 (git-bug first) | Watch | A package-repository issue read goes through the same `issue_repo.sh` rule. |

### Consequences

- design-discussion SKILL.md (Step 0, "Discuss a level in a session started at its root", Documents) and its tests/trial notes.
- If Part C lands: `sitrep_root.sh` header comment, `sitrep` and `audit-project` SKILL.md, `docs/design.md` project-root section, `.agent/knowledge/script_reference.md` if a script changes.
- Re-run project11 onboarding to set `goals`, `design`, `roadmap` and check `home_repo` (tracked with #439), after Part B or C.

### Recommendations

- Split into three pull requests under this issue, design-discussion first: Part A (design-discussion accepts a qualified anchor `owner/repo#N` with layer and package repository, as `worktree_create.sh --issue ... --type project --layer ... --package-repos ...` does, and Step 0 uses the home repository for the "uses issues" test instead of the root's `github`/`issues` facts when the root has no repository of its own); Part B (document lookup for a root with no repository: settings pointing into package repositories, with the owning repository found from the path); Part C (sit-rep and audit-project follow Part B and read pull requests and CI across the package repositories, D3). Open sub-issues for B and C.
- Pin down Part A's anchor rule: for a part inside a package repository, the anchor issue is in that package repository (as the world store's #391 was) and drafts go to its branch in a package worktree; the home repository's issue is the anchor only for project-wide levels. Test with the project11 case (`unh_marine_autonomy#391`) and a root that has no `home_repo` (the skill asks which repository owns the level, rather than stopping).
- For Part A, when `home_repo` is unset on a root with no repository, report that plainly, naming `project_setting.sh set <instance> home_repo=<repo>`, as `records_home_root` already refuses; do not fall back to the root.
- Leave the 2026-12-16 design-discussion rewrite from the project11 session (stores, trial notes on #370) out of this issue's pull requests; it is separate work.
- Goal question for the owner: for a part that lives in one package repository, should its discussion records (state comment, drafts) belong to that package repository's issue (reviewable next to the code, but the project-wide view must read across repositories) or to the project's home repository (one place per project, but a package team sees nothing)? This decides what Part B and C read.

### Actions
- [ ] Decide per skill which level a fact belongs to: the root's facts (`github`, `issues`) stay root-level and honest ("no repository of its own"); the level being discussed or checked is resolved through `home_repo` or the package repository that owns the document. Do not make the audit lie that the root has a remote.
- [ ] Part A applies the 726 decision; D1/D3 for sit-rep and audit-project change how a root without a repository is read. Name the design section and update it in the same change (ADR-0017); show the owner the picture before Part C.
- [ ] Split into three pull requests under this issue, design-discussion first (Parts A, B, C as described above); open sub-issues for B and C.
- [ ] Pin down Part A's anchor rule: package-repository issue for a part inside a package repository; home repository's issue only for project-wide levels. Test with unh_marine_autonomy#391 and a root with no home_repo.
- [ ] For Part A, when home_repo is unset on a root with no repository, report plainly, naming the `project_setting.sh set` command; do not fall back to the root.
- [ ] Leave the design-discussion rewrite from the project11 session (stores, trial notes on #370) out of this issue's pull requests.
- [ ] Goal question for the owner: records of a part in one package repository belong to that package repository's issue or to the project's home repository?

## Checkpoint
**Status**: complete
**When**: 2026-12-16 13:38 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions keep the issue's scope and order its delivery; the one goal question it raises is already answered in the record)
**After**: issue-actions
**Decision**: proceed

Proceed, delivered in parts under this issue, design-discussion first (Part A of the review: a qualified anchor in a package repository, and Step 0 no longer stopping on the root's `github` and `issues` facts for a root with no repository of its own). Parts B and C (the document lookup, then the sit-rep and audit-project) stay later parts of this issue; no sub-issue is opened by the host.

The review's goal question (do a part's discussion records belong to its package repository's issue or to the home repository) is not asked again: the owner decided it on 2026-12-09, recorded on issue 727 under "Decided" and kept when that discussion was shelved: "Issues live with the repository", and "Each repository keeps its own records branch, close to its code; the home repository keeps project-wide records only, so it is not overwhelmed." His words on issue 393 (2026-12-08): "a default repo should be used, such as unh_marine_autonomy for project11, but more targeted research could land in other repos when that makes sense. It's a bit like how issues are opened on the appropriate repo." So a part inside a package repository anchors on that repository's issue; the home repository's issue is for project-wide levels.

Owner's direction for this drive (2026-12-16): "What I really want is to update the design discussion skill with expreince from the project11 design session about the stores and other similar feedback". The trial-note lessons on issue 370 are separate work, out of this issue's scope.

## Plan Authored
**Status**: complete
**When**: 2026-12-16 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-596/plan.md` at `c3487b302`

Part A only (pull request says Part of #596): design-discussion Step 0 takes a qualified anchor `owner/repo#N` with layer and package repository (home repository for project-wide levels, found through `project_setting.sh list`'s home_repo line, plain refusal naming `home_repo=<repo>` when unset), and stops on the root's github and issues facts only when the root has a repository of its own. Skill text plus test_skill_paths.sh; no script change unless the home repository fails the package route. Parts B and C are named, not planned. No design change.

## Plan Review
**Status**: complete
**When**: 2026-12-16 13:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #596 — design-discussion stops for a multi-repository project: the root has no repository, its package repositories do
**Plan**: `.agent/work-plans/issue-596/plan.md` at `c3487b302`
**Branch**: `feature/issue-596`
**Repository**: rolker/agent_workspace

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Part A only, one skill file and one test file; Parts B and C named, not planned; records placement taken from the owner's 2026-12-09 decision as the checkpoint says. |
| Issue alignment | Needs work | Covers the issue's first two bullets. The route it gives for the anchor's worktree and draft PR is incomplete (no layer source for the home repository, no `--base`, wrong reading of `gh_create_pr.sh`), and two other places in the skill that assume the root's own repository are left as they are (findings 4 to 6). |
| File targeting | Needs work | `SKILL.md` Step 7 (comment and draft PR lines), the "level's own session" bullet and Carve also need edits; Approach 6 names a fixture that cannot exercise the route. |
| Consequences | Good | Consequences table fits Part A; #370 trial notes correctly out of scope. |
| Principle alignment | Needs work | "Only what's needed": Approach 3 adds a second check where the audit's evidence already answers the question. "Verify before claiming": the `gh_create_pr.sh` claim in Approach 1 does not match the code. Serves: README "Light touch on projects" and "Modular" (both under `## Workspace goals`), `docs/design.md#worktrees` and `docs/design.md#sessions-and-roots` — checked, present. |
| ADR compliance | Good | ADR-0012, 0011, 0013, 0022, 0017 named and addressed; nothing writes `progress.md` from the skill. |
| ROS conventions | N/A | Workspace plan (the ros2_colcon adapter's layer layout matters only for finding 2). |

### Findings

1. **[Principle alignment — Only what's needed] Approach 3: the audit's evidence already separates the two cases; drop the `git -C <root> rev-parse --show-toplevel` check.** `project_integration_audit.sh` prints the fixed evidence `the root is not the top of a git repository, so it has no remote of its own` (line 435) only when `IS_GIT=0` (lines 319-323: not inside a work tree, or inside one whose top, physically resolved, is not the root, so a root nested in another repository also lands here). "gh could not read it" is `github: unknown` with a different evidence (`REPO_WHY`, gh missing, not logged in, other exit: lines 431-432, 451-453, 466-474); the other two `no` cases have their own phrases ("the repository has no remote", line 441; "gh repo view finds no remote on github.com", line 465). Key the two-case rule on that phrase. A bare `git -C <root> rev-parse --show-toplevel` would be wrong for a root nested in another repository (it prints the enclosing top) unless it repeats the audit's `pwd -P` comparison, which is the duplicate lookup the review warned against.
2. **[Issue alignment] Approaches 1 and 2: the plan does not say how the session learns the home repository's layer, and the route command lacks `--base` and `--project`.** The package route needs `--layer` (ros2_colcon `adapter_worktree_repos`, adapter.sh 2820-2858, refuses without it). Approach 2 gives the name and `owner/repo` from `project_setting.sh list`'s `# home_repo:` path but no layer, and no verb prints a repository's layer. The path's layout differs by route (`_rc_layer_dir`, adapter.sh 408-421: `<root>/<layer>/src/<repo>` on a flat tool root, `<root>/<distro>/<layer>/src/<repo>` on a dirs root, `<root>/layers/main/<layer>_ws/src/<repo>` on the bootstrap route, and `_unnamed` for the unnamed layer). Pick one stated rule (ask the user, with the path's layer folder offered as a suggestion; or the adapter's own "package repo 'X' is in layer 'Y'" refusal, adapter.sh 2869-2876) and write it in Step 0. Also: an owning branch that already exists (a resumed discussion, the issue's `feature/issue-391` case) needs `--base <branch>`, and a new one takes the project's pin and is refused when the pin is no branch (`start-task` SKILL.md line 212); the issue's own working command used `--project project11 --base jazzy`. The route text must carry `--base` and say when it is needed.
3. **[File targeting] Approach 6 checks the wrong thing with the wrong fixture.** The fixture at `test_worktree_create.sh` lines 1691-1709 is a stub type that answers only `repos`; it has no layers and no `worktree_repos`, so `--layer`/`--package-repos` cannot run there. The question is answered by the code: the package route never calls `records_home_root`; `worktree_repos` accepts any repository at `<layer_dir>/src/<name>` that is the top of its own repository (adapter.sh 2862-2894), and on ros2_colcon `adapter repos` lists only such repositories (adapter.sh 2800-2818), so `home_repo`, which must be one of those names, always passes once its layer is known. Replace Approach 6 with that conclusion (and finding 2's layer rule); say the route exists only for ros2_colcon (single_project refuses `--layer`, its adapter.sh 175-178, and needs a git root anyway).
4. **[Issue alignment] Step 7's draft PR and comments (SKILL.md lines 331-334, 357-359) need `-R` and `--base` written into them; the plan's reading of `gh_create_pr.sh` is wrong.** Without `-R`, `gh_create_pr.sh` accepts only the workspace's repository, a registered root's (`registry_repo_slugs`), or the project's home repository (lines 158-191); a package repository that is not the home repository is refused. With `-R` that check is skipped entirely (line 140). And without `--base` the PR targets the repository's default branch, not the pinned branch the drafts started from (`run-issue` SKILL.md lines 885-891). Approach 1's "gh_create_pr.sh already refuses a repository that is not the workspace's or a registered project's" is neither the protection nor the limit. The plan must edit Step 7: `gh issue comment <N> -R github.com/<owner/repo>` and `gh_create_pr.sh --draft -R <owner/repo> --base <base>` for an anchor in a package repository, as `run-issue` does. List Step 7 in Files to Change.
5. **[Issue alignment] "The level's own session" bullet (SKILL.md lines 67-71) stays false.** It says `gh`, `sitrep_root.sh` and the worktree route all act on the session's root; the issue quotes exactly this as "not so for this project type". After Part A the anchor's `gh` calls and worktree are the package repository's. Amend the bullet (the level is still discussed from the project's root session; its anchor repository may be a package repository under it), or the skill contradicts its new Step 0.
6. **[Issue alignment] Carve assumes one repository (SKILL.md lines 414-415, 426-440).** "The part's directory must be in the parent's git repository" and a landing check run against one `$WT`. Carving a part inside a package repository from the project-wide level puts the part's files in the package repository and the parent's edits (design pointer, `| Sub-roadmap | Root |` row) in the home repository: two repositories, two worktrees, and a pointer the checkers cannot follow across repositories. Part A must say this plainly in Carve as a limit (Part B, the document lookup, is where it can be solved), not leave it to be discovered.

### Suggestions

- Step 7 "Identity first" (SKILL.md 326-328): a write before any worktree sources identity "in the root's own checkout". At a root that is not a repository, `set_git_identity_env.sh` reads `git config user.email` in the current directory (its lines 17, 31), so only the global setting answers there. Say to source it in the anchor repository's checkout (the home path, or the package repository's) instead.
- Test: pin the audit's evidence phrase both in the skill and in `project_integration_audit.sh` (one `has` check on each), so a rewording of the audit breaks the test, not the skill silently.
- Resume (Approach 4): name re-entry too; an existing package worktree is re-entered with the qualified `--issue owner/repo#N --type project --project <name>` and never `--layer`/`--package-repos` again (`start-task` SKILL.md 212), which `/start-task` already handles.

### Summary

The plan is scoped right and reuses the right mechanisms, and the first deferred check resolves cleanly in its favour (the audit's evidence separates the cases). But the route it gives for the home repository's worktree has no source for the layer and no `--base`, Approach 6's verification cannot run where it says, and Step 7's draft PR, the "level's own session" bullet and Carve still assume the root's own repository. Revise before implementation.

### Recommended Actions

- [ ] Approach 3: key the two-case rule on the audit's fixed evidence phrase (audit line 435); drop the `git -C rev-parse` check.
- [ ] Approaches 1-2: state how the anchor repository's layer is learned (one rule), and include `--project` and `--base` (when needed) in the route.
- [ ] Replace Approach 6 with the code-read conclusion (package route works for any listed repository once its layer is known; ros2_colcon only).
- [ ] Add Step 7 to Files to Change: `-R github.com/<owner/repo>` on comments, `gh_create_pr.sh --draft -R <owner/repo> --base <base>` for a package anchor; correct Approach 1's claim about the wrapper.
- [ ] Amend the "level's own session" bullet (SKILL.md 67-71).
- [ ] State in Carve that carving across repositories is not supported in Part A.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 13:52 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's six must-change findings each name the file, the lines and the fix, and none changes the scope; they go to the implement pass as binding corrections instead of a second plan round)
**After**: plan
**Decision**: proceed

Proceed with corrections. The plan at `c3487b302` is implemented with the `## Plan Review` entry's must-change findings 1 to 6 as binding corrections; where the plan and a finding differ, the finding holds, and the implement entry names each deviation from the plan.

Host decision on finding 2 (how the session learns the anchor repository's layer), which the review left as a choice: the skill asks the user for the layer, offering the layer folder of the repository's path as the suggestion; it does not parse an adapter refusal message. The route also takes `--project` and, where the branch exists or the pin is not a branch, `--base`, as the review says.

Finding 6 (Carve across two repositories) is answered as the review proposes: Part A says it is not supported yet. The review's three suggestions are taken too, as they are small and in the same text.

## Implementation
**Status**: complete
**When**: 2026-12-16 13:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-596 at `6e40c17ff`

Part A (design-discussion), commit `6e40c17ff`. Files: `.claude/skills/design-discussion/SKILL.md`, `.agent/scripts/tests/test_skill_paths.sh`.

- Step 0 "The level's own session": the sentence that `gh` and the worktree route act on the session's root now holds for a root that is a repository of its own; a root that is not one is still discussed from its own session, with `gh` and the worktree acting on the anchor repository (finding 5).
- Step 0 stop rule, two cases keyed on the audit's fixed evidence `the root is not the top of a git repository, so it has no remote of its own` (`project_integration_audit.sh`): that case runs the `hasIssuesEnabled` test on the anchor repository; any other `github` no, or unknown, still stops. The audit is unchanged (finding 1).
- Step 0 new bullet, the anchor repository: a part inside one package repository anchors there (checkout from `adapter --project <project> repos`); a project-wide level anchors on the home repository (`# home_repo:` line of `project_setting.sh list`), with a plain stop naming `project_setting.sh set <project> home_repo=<repo>` when unset, and the several-distros line followed; `<owner/repo>` from the checkout's origin; the layer is asked, with the layer folder of the path as the suggestion (finding 2, host's choice); route `/start-task --issue <owner/repo#N> --type project --project <project> --layer <layer> --package-repos <repo>` with `--base` when the branch exists or the pin is no branch; only a project type with layers has the route.
- Step 1 resume: a package anchor is read with `-R`, and its worktree re-entered with the qualified `--issue`, never `--layer`/`--package-repos` again (suggestion).
- Step 7: identity sourced in the anchor repository's checkout at a root that is not a repository (suggestion); comments add `-R github.com/<owner/repo>`; the draft PR is `gh_create_pr.sh --draft -R <owner/repo> --base <base>`, with the wrapper's behaviour stated as the code has it (finding 4).
- Carve: carving across two repositories is stated as not supported yet (finding 6).
- Test: `has` checks for each of the above, the audit's phrase checked in both the skill and `project_integration_audit.sh` (suggestion), and a check that the old unconditional "`github` is `no` or `unknown`" stop is gone.

Deviations from the plan: Approach 3's `git -C rev-parse` check dropped for the audit's phrase (finding 1); layer asked of the user, and `--project`/`--base` added (finding 2); Approach 6's fixture run replaced by the review's code-read conclusion (the package route accepts any repository at `<layer>/src/<name>` that is the top of its own repository and never calls `records_home_root`; single_project refuses `--layer`), written into the skill as "only a project type with layers has this route" (finding 3); Step 7 edited, and the plan's `gh_create_pr.sh` claim not used (finding 4); "level's own session" bullet amended (finding 5); Carve limit added (finding 6). The new anchor-repository bullet has no bold lead-in (writing guide), unlike its bold siblings.

Design picture: unchanged, confirmed: `docs/design.md` already says project-wide records go to the home repository and a record about one repository may go to that one (the home repository paragraph under Worktrees' Target); the skill is named only in the Decisions row, still true.

Suites run: `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 333 passed, 0 failed`. No script under `.agent/scripts/` changed, so no other suite applies.

Not verified by running: the package route and the draft pull request against a real multi-repository root (no gh writes were made, and no workspace fixture exercises the route end to end from the skill); the several-distros `home_repo` line from a session at such a root.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 13:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-596 at `e56e21106`
**Base**: origin/main
**Depth**: Standard (reason: `.claude/skills/*/SKILL.md` is a governance override trigger; 2 code files, about 160 lines)
**Must-fix**: 4 | **Suggestions**: 4
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

Plan Review findings 1 to 6 are all done as the plan checkpoint required (evidence phrase, layer asked with --project/--base, ros2_colcon-only route, Step 7 -R/--base, level's-own-session bullet, Carve limit), and the three plan-review suggestions too. Verified against the scripts: the audit phrase and its IS_GIT gate (project_integration_audit.sh 319-323, 435), `# home_repo:` lines (project_setting.sh 324-341), `adapter repos` `<name>:<path>` (ros2_colcon adapter.sh 2800-2818), worktree_repos and the single_project --layer refusal, --base/pin/base= (worktree_create.sh 1371-1410, start-task SKILL.md 212), gh_create_pr.sh with and without -R (137-206). `test_skill_paths.sh`: 333 passed, 0 failed; shellcheck clean. Not verified by running: the package route, issue creation and the draft PR against a real multi-repository root (no fixture or gh writes). No real project is named in the mechanism text.

Cross-model: gemini ran (8 findings; the worktree-cwd, origin-URL, nested-root and unresolved-home_repo ones are of substance, the -R "contradiction" and Step 0/Step 1 resume ones are not); codex ran (4 findings; the worktree-cwd, origin-URL and unresolved-home_repo ones are of substance). Claude adversarial subagent ran (worktree cwd, `_unnamed` layer, several distros, ordering).

### Findings
- [x] (must-fix) Step 7 writes run at the package worktree's top folder, which is not a git repository: identity (`cd <worktree> && source ...`), commits, and `gh_create_pr.sh`, which exits 3 at its line 79 before reading `-R`; and the Documents lookup's root-relative paths do not exist inside the worktree. Name the owning checkout `<worktree>/<layer>_ws/src/<repo>` (the `.worktree-repos` path) as the cwd for every write and map the document paths onto it — `.claude/skills/design-discussion/SKILL.md:172,380,420`
- [x] (must-fix) The audit's phrase also fires for a root nested inside another repository (audit 319-323), which now takes the proceed case. For a nested single_project root, `adapter repos` prints the root itself, whose origin is the enclosing repository's, so the issues test and the offer to open an issue land on that enclosing repository before `--layer` is refused. Require a project type with layers (or an anchor checkout that is the top of its own repository under the root) before the issues test, and move the "gh walks up" reason to the case it now guards — `.claude/skills/design-discussion/SKILL.md:100-113,141-148`
- [x] (must-fix) `git -C <checkout> remote get-url origin` prints a URL, not `<owner/repo>`, and a non-github.com origin is not stopped. Use the adapter's contract verb `"$WS_ROOT/.agent/scripts/adapter" --project <project> scope_for_pr <checkout>` (ADR-0011) and stop when the origin is not on github.com — `.claude/skills/design-discussion/SKILL.md:156-157`
- [x] (must-fix) A `# home_repo: not resolved` line stops only when the reason is an unset `home_repo`; every other reason (stale name, path not the top of a repository, adapter failure) must stop before any tracked write too — `.claude/skills/design-discussion/SKILL.md:149-157`
- [x] (suggestion) Refusals found only after the anchor issue is opened: the layer suggestion is wrong for the unnamed layer (it is `_unnamed`, ros2_colcon adapter.sh 403-418), and a pin that is no branch is refused only at `/start-task`; say `_unnamed`, and check the layer and pin (`adapter repo_pin`) before offering to open the issue — `.claude/skills/design-discussion/SKILL.md:158-174`
- [x] (suggestion) Several distros: the package-part bullet's `adapter --project <project> repos` refuses from such a root as the home bullet's lookup does; say so there too, and say the printed several-distros check is run from the workspace checkout (it uses a relative `.agent/scripts/` path and does its own `cd`) — `.claude/skills/design-discussion/SKILL.md:144-155`
- [x] (suggestion) Test: the negative check is a single-line `grep -qF`, so a re-wrapped old stop passes; and nothing pins the owning-checkout cwd once must-fix 1 is done — `.agent/scripts/tests/test_skill_paths.sh:812`
- [x] (suggestion) Wording (writing_guide.md): `-R github.com/<owner/repo>` and `-R <owner/repo>` both used; the "level's own session" bullet has one unwrapped long line; the Carve limit and the `--base` sentence are each one long sentence better as two; "a folder outside every repository has only the global setting" is false for a nested root — `.claude/skills/design-discussion/SKILL.md:70,165-172,383-385,420,483-489`

## Implementation
**Status**: complete
**When**: 2026-12-16 14:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-596 at `3bf81e992`
**Addressed**: Local Review (Pre-Push) at `e56e21106` (2026-12-16 13:52 -05:00)
**Commits**: 7152a40e6, ee41e5eca, cb32bc1d4, 7bdd9f6bc, 3950935bf, 013ebc3a4, a2a1fa956, c40df9ace, 3bf81e992 (box ticks: eb49e86c1)

### Actions
- [x] (must-fix 1) Package anchor writes now run in `<drafts>`, the owning checkout `dispatch_phase.sh where --issue <owner/repo#N> --type project --project <project>` prints (checked in the script: resolve_issue_dir returns issue_checkout_of's directory, the owning manifest entry, not the worktree top). The review's proposed `<worktree>/<layer>_ws/src/<repo>` path was not written: `where` is the one lookup, as run-issue step 1 uses. Step 7's identity names `<drafts>`; the draft PR is pushed and opened from it, its `--base` from `dispatch_phase.sh base` (prints `base=<branch>` from the manifest header); document paths are mapped from `<checkout>` onto `<drafts>`, and a document outside the anchor repository goes on the anchor issue; the Carve landing check reads `<drafts>` — `.claude/skills/design-discussion/SKILL.md:222-236,443-445,486-497,575-577` (commit 013ebc3a4)
- [x] (must-fix 2) The anchor checkout must be the top of its own repository under the root and not the root itself (`git -C <checkout> rev-parse --show-toplevel`, physical paths) before gh or git is asked about it; the "gh walks up" reason moved to the not-a-repository case, which says the audit prints the same evidence for a nested root (audit IS_GIT, project_integration_audit.sh 319-323). Took the review's second option: the skill has no script that prints the project type, and the checkout test is what excludes single_project's `adapter repos` answer (the root itself) — `.claude/skills/design-discussion/SKILL.md:103-108,177-184` (commit ee41e5eca)
- [x] (must-fix 3) `<owner/repo>` comes from `adapter --project <project> scope_for_pr <checkout>` (both adapters parse the origin URL on any host; checked). Since it does not check the host, `(cd <checkout> && gh repo view --json nameWithOwner,url ...)` must print `<owner/repo> https://github.com/<owner/repo>`; gh failing, another host or another repository (an upstream remote; `gh repo set-default`) stops — `.claude/skills/design-discussion/SKILL.md:185-200` (commit cb32bc1d4)
- [x] (must-fix 4) A `# home_repo: not resolved` line stops before any tracked write whatever its reason; the `project_setting.sh set` hint stays for the unset case only — `.claude/skills/design-discussion/SKILL.md:165-172` (commit 7152a40e6)
- [x] (suggestion 5) The layer suggestion names `_unnamed` when the folder holding `src/` is the root or a distro's folder (ros2_colcon _rc_layer_dir); `adapter repo_pin <repo> --layer <layer>` checks the layer and the pin before the anchor issue is offered, and a pin that is no branch asks for the base branch; the anchor-repository bullet now says every check there comes before the issue is offered — `.claude/skills/design-discussion/SKILL.md:146-147,201-221` (commit 3950935bf)
- [x] (suggestion 6) A distro check (`adapter --from "$PWD" --project <project> session_distro`, as start-task does) comes first and stops at a root of several distros with a session in none (worktree_create.sh resolve_session_distro refuses the same way); the package-part lookup stops on a refusal; the several-distros home check runs from the workspace checkout — `.claude/skills/design-discussion/SKILL.md:148-161,172-176` (commit 7bdd9f6bc)
- [x] (suggestion 7) The negative check reads the skill flattened like has(); a wrapped old stop injected by hand made it fail, then the file was restored. New pins cover the owning-checkout cwd, the nested-root check, scope_for_pr and the host check, the distro check, `_unnamed` and repo_pin, and every-reason home stop; a second negative check fails on the old `remote get-url origin` text — `.agent/scripts/tests/test_skill_paths.sh:812-867` (commits a2a1fa956 and each fix's own)
- [x] (suggestion 8) `-R github.com/<owner/repo>` everywhere (the draft PR line changed in 013ebc3a4); the level's-own-session bullet rewrapped; the Carve limit and the `--base` sentence split; the identity note now says a nested root reads the enclosing repository's setting — `.claude/skills/design-discussion/SKILL.md:70-75,214-221,449-452,552-557` (commits c40df9ace, 3bf81e992)

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 340 passed, 0 failed`
- Every other hook ran on each commit (shellcheck passed); `validate-script-tests` skipped per the hook rule. No script under `.agent/scripts/` was changed, so no other suite applies.
- Not verified by running: the package route, `where`/`base` on a real package worktree, `scope_for_pr` and `repo_pin` against a real multi-repository root, and gh writes. `gh repo view --json nameWithOwner,url` was run on the workspace checkout and prints `rolker/agent_workspace https://github.com/rolker/agent_workspace`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 14:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested
**Dispatch**: resumed (agent a07d781f85acecf53, resume 1 of 3)

**Branch**: feature/issue-596 at `500e09f3e`
**Base**: origin/main
**Depth**: Standard (reason: `.claude/skills/*/SKILL.md` is a governance override trigger; whole-diff classification, round 2)
**Must-fix**: 3 | **Suggestions**: 4
**Round**: 2 | **Ship**: continue — round 2: 3 must-fix is high; another independent read warranted

Round 1's eight findings were each addressed. The three places where the fix pass did not take my proposed fix as written all hold up against the scripts. `dispatch_phase.sh where` prints the owning checkout (cmd_where 838-862, issue_checkout_of) and `base` prints `base=` from the header. The top-of-own-repository check excludes single_project's `repos` answer, which is the root itself. `scope_for_pr` parses any host (ros2_colcon adapter.sh scope_for_pr), so a host check is needed, but the one written has a gap (must-fix 1). The other new claims also check out: `session_distro` (adapter.sh adapter_session_distro, refuses from a root of several distros), `repo_pin <repo> --layer <l>` (prints `<ref>\t<kind>`, refuses an undefined layer or an unpinned repository), `_unnamed` (_rc_layer_dir 403-418) and the `--base`/pin rule (worktree_create.sh 1105-1135, _pr_base.sh pr_base_for). `test_skill_paths.sh`: 340 passed, 0 failed; shellcheck clean. Not verified by running: the package route, `where`/`base`/`repo_pin`/`scope_for_pr` on a real multi-repository root, gh writes.

Cross-model: gemini ran (10 findings; the origin-host, several-distros contradiction, Carve path and check-order ones are of substance; the `--base` antecedent and Step 0/Step 1 resume ones are not, as in round 1). Codex ran (3 findings; the origin-host and Carve path ones are of substance). Claude adversarial subagent (fresh) ran: no must-fix; it raised the owner/repo spelling, recording the base for a resume, and test labels that claim an order.

### Findings
- [x] (must-fix) The host check does not check origin's host. `scope_for_pr` drops the host, and `gh repo view` resolves the remote gh prefers. So an origin on another forge plus a GitHub `upstream` (or a `gh` default) with the same owner/repo passes both checks: the issue and the pull request go to github.com while pushes go to origin. Check origin's host itself (its URL names github.com) and keep `scope_for_pr` for `<owner/repo>`, and stop when `scope_for_pr` fails. Narrow the test's negative check on `remote get-url origin` to match — `.claude/skills/design-discussion/SKILL.md:185-199`, `.agent/scripts/tests/test_skill_paths.sh:863-867`
- [x] (must-fix) At a root of several distros, `project_setting.sh list` prints `# home_repo: not resolved: ...` and then the distros line (project_setting.sh 328-342). The text says to stop on `not resolved` whatever the reason, and then says to run the printed check, which contradicts that. Make the several-distros line the one exception, and take `<distro>` from the `session_distro` answer. Run the printed check in a subshell, `(cd "$WS_ROOT" && ...)`, so that later adapter calls still run from the session's directory — `.claude/skills/design-discussion/SKILL.md:164-176`
- [x] (must-fix) The Carve landing check for a package anchor says paths are taken under `<drafts>` "as Step 0 says", and then that paths in `<…>` are relative to the root. More than that: the parent roadmap's `| Sub-roadmap | Root |` cells are relative to the project root, so `sitrep_checks.sh --root "$WT"` cannot follow them inside `<drafts>`, even for a part carved within the anchor repository. Either state that a carve at a root that is not a git repository is not supported yet (extend the existing limit), or give the path mapping for every command and the pointer cells — `.claude/skills/design-discussion/SKILL.md:549-557,573-577`
- [x] (suggestion) Check order. The issues test's `true` says to proceed to the anchor issue, and the owner/repo bullet sends the reader back to it, but the layer and pin checks are listed after it. Say in the not-a-repository case that the offer waits for the layer and pin checks. The test labels "checked before the anchor issue" only check that phrases are present; reword them or check the order — `.claude/skills/design-discussion/SKILL.md:109-113,200`, `.agent/scripts/tests/test_skill_paths.sh:848,852`
- [x] (suggestion) The spelling of the qualified ref. `adapter_worktree_repos` names the owning branch `feature/issue-<N>` only when `scope_for_pr` matches the ref's owner/repo exactly, case included (ros2_colcon adapter.sh 2891-2895). Say that `--issue <owner/repo#N>` uses the spelling `scope_for_pr` printed — `.claude/skills/design-discussion/SKILL.md:214`
- [x] (suggestion) The base on resume and its failure. For a package anchor, the state comment should record `base=`, since a resume after the worktree was removed needs `--base`. Say what to do when `dispatch_phase.sh base` refuses or prints no `base=` line (stop, as for `where`) — `.claude/skills/design-discussion/SKILL.md:214-220,488-497`
- [x] (suggestion) A small wording point: `dispatch_phase.sh where` never exits 0 having printed nothing (cmd_where 855-861), so drop "or prints nothing" — `.claude/skills/design-discussion/SKILL.md:229`

## Implementation
**Status**: complete
**When**: 2026-12-16 14:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent af536a69e9f6be99e, resume 1 of 3)

**Branch**: feature/issue-596 at `e963fa95a`
**Addressed**: Local Review (Pre-Push) at `500e09f3e` (2026-12-16 14:05 -05:00)
**Commits**: a5acd8c75, 4cd28ea91, 0aa45755a, 2ed83a690 (box ticks: e963fa95a)

### Actions
- [x] (must-fix 1) Origin's host. `scope_for_pr` stays the source of `<owner/repo>` (spelled as it prints), and its failure stops. One check reads origin's own URL and stops unless it names github.com (https with or without user info, ssh:// with or without a port, scp form). The URL is never printed, because it can hold a credential. I tried the pattern on 8 URL forms: the 5 github.com forms pass, and gitlab and `github.com.evil.com` do not. I kept the `gh repo view` check, narrowed to `nameWithOwner`, because it still guards something: `dispatch_phase.sh where` (resolve_issue_dir, check_gh=1) refuses the same mismatch, but only after the issue and the worktree exist. The test's negative check now matches only the round 1 wording — `.claude/skills/design-discussion/SKILL.md:190-206`, `.agent/scripts/tests/test_skill_paths.sh:844-855` (commit 4cd28ea91)
- [x] (must-fix 2) Several distros, now one rule. A discussion at such a root is held in a session started in the distro's folder; at the root itself `session_distro` refuses and the skill stops. I did not add the exception the review proposed. The home checkout now comes from `records_home_root "$PWD"`, sourced from `$WS_ROOT`, as inspiration-tracker step 1 does. It resolves from a distro's folder (_wpd_records_home_root: --from is the calling directory), and every refusal stops. `project_setting.sh list` is dropped here: its home line resolves from the registered root (`_PDIR`), so it never resolves at a root of several distros. A negative test fails on the old "run the check that line prints" text — `.claude/skills/design-discussion/SKILL.md:149-178`, `.agent/scripts/tests/test_skill_paths.sh:838-840,856-865` (commit 0aa45755a)
- [x] (must-fix 3) Carve, the review's first option. The Carve use in Step 0 now says, once and with the reason, that a carve at a root that is not a git repository is not supported yet: the pointer cells are relative to the project root, and the landing check reads one repository's worktree. The round 1 two-repository limit in Carve step 1 and the `<drafts>` path mapping in the landing check are removed — `.claude/skills/design-discussion/SKILL.md:79-83,557,585-586` (commit a5acd8c75)
- [x] (suggestion 4) Check order. The issues test moves into the anchor repository's list, after the origin and gh checks. The anchor issue is offered in one bullet ("Only now offer the anchor issue"), after the layer and pin checks, and the Anchor issue bullet says the offer waits for those checks. A new test checks the order of eight markers. Moving the offer before the distro check by hand made it fail; the file was then restored. The two labels that claimed an order now name only what they check — `.claude/skills/design-discussion/SKILL.md:91-93,111-113,207-225`, `.agent/scripts/tests/test_skill_paths.sh:866-890` (commit 2ed83a690)
- [x] (suggestion 5) The `--issue <owner/repo#N>` ref is spelled as `scope_for_pr` printed it, case included, because adapter_worktree_repos compares the two exactly (ros2_colcon adapter.sh 2893-2895) — `.claude/skills/design-discussion/SKILL.md:228-230` (commit 2ed83a690)
- [x] (suggestion 6) When `dispatch_phase.sh base` refuses or prints no `base=` line, the skill opens no pull request. The state comment of a package anchor names its base branch for a resume that needs `--base` — `.claude/skills/design-discussion/SKILL.md:505-506,513-514` (commit 2ed83a690)
- [x] (suggestion 7) I dropped "or prints nothing" for `where` (cmd_where exits 2 on an empty or missing directory) — `.claude/skills/design-discussion/SKILL.md:243` (commit 2ed83a690)

### Order read
I read Step 0 and Step 7 from top to bottom as a session follows them. Every check that can refuse now runs before any tracked write: the audit facts, the distro, the repository's checkout, the top-of-own-repository check, `scope_for_pr`, the origin host, gh's resolution, the issues test, the layer and the pin. Only then is the anchor issue offered or opened. The worktree, `where`, the commits and the PR come after it.
- Moved: the issues test (from the not-a-repository case into the list, after the host checks) and the offer of the anchor issue (from the issues test's `true` to its own bullet after the pin check).
- Still possible after the issue exists: a refusal from `/start-task` (stated in the text) or from `where`'s records gate. The gh-mismatch refusal of `where` is now checked before the issue is offered.

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 344 passed, 0 failed`
- Every other hook ran on each commit; `validate-script-tests` was skipped per the hook rule. No script under `.agent/scripts/` changed.
- Not verified by running: `records_home_root`, `session_distro`, `scope_for_pr`, `repo_pin`, `where` and `base` against a real multi-repository root, and gh writes. Each claim was checked against the scripts instead.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 14:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a07d781f85acecf53, resume 2 of 3)

**Branch**: feature/issue-596 at `10025ed75`
**Base**: origin/main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Cross-model: skipped (round-3 convergence check, per handoff). Scope: the round 2 findings and the fix diff `dce5b3a49..10025ed75`.

Round 2's findings are all closed, checked against the scripts:
- Must-fix 1 (origin host): origin's own URL must name github.com. I ran the regex on seven URLs: the https, scp and ssh-with-port forms on github.com match; gitlab, a github.com path on another host, and `github.com.evil.com` do not. `scope_for_pr` still gives `<owner/repo>`, a `scope_for_pr` failure stops, and the `gh` check compares `nameWithOwner`.
- Must-fix 2 (several distros): the home checkout is now `records_home_root "$PWD"`, which takes the calling directory's distro (its header, `_resolve_work_plans_dir.sh` 203-215). At the root of several distros, `session_distro` refuses and the skill stops, so the contradiction is gone. Every home refusal goes through `_wpd_home_refuse`, which prints the `project_setting.sh set` hint (1587-1594); the single_project registration refusals cannot occur at a root that is not a repository.
- Must-fix 3 (Carve): a carve at a root that is not a git repository is stated as not supported, once, in Step 0's Use. The `<drafts>` mapping is removed from the landing check.
- The suggestions are closed too:
  - The issues test and the anchor-issue offer now come after every check, and the test checks the order of eight markers.
  - The `--issue` ref is spelled as `scope_for_pr` printed it.
  - The state comment records the base, and a `dispatch_phase.sh base` refusal opens no pull request.
  - "or prints nothing" is dropped.

`test_skill_paths.sh`: 344 passed, 0 failed. Not verified by running: the package route against a real multi-repository root, and gh writes.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 14:12 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 3 approved with no findings; rounds 1 and 2's must-fix and suggestions are all fixed and ticked)
**After**: publish
**Decision**: publish

Publish. Three pre-push rounds: round 1 found 4 must-fix and 4 suggestions, round 2 found 3 must-fix and 4 suggestions, round 3 (the narrow convergence check, no cross-model reviewers) approved with none. Gemini, Codex and a fresh Claude adversarial reviewer ran in rounds 1 and 2 and each found things of substance. Not verified by running, in any round: the package route against a real multi-repository root, and any gh write the skill describes.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 14:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #768 at `a32aa7dde`
**Sources**: 1 (Local Review (Pre-Push) @ `10025ed75` (covers a32aa7dde via bookkeeping), round 3, approved)
**Cross-source confirmations**: 0
**CI**: none

fetch_pr_reviews.sh --pr 768 returned no reviews, no inline or conversation comments and no check-runs (no fetch warning). review_progress.sh sources at the head: no open local findings, no dropped entries, no candidates. Rounds 1 and 2's findings are all ticked and were closed by round 3; the diff 10025ed75..a32aa7dde touches only this issue's progress.md. Re-run at the head: `bash .agent/scripts/tests/test_skill_paths.sh`: 344 passed, 0 failed.

### Findings
None open.

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-16 14:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #768 at `a32aa7dde`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 2

### Findings
- [x] (must-fix) The package anchor's checkout is taken from `adapter repos` before the layer is asked, and that verb lists every layer, so one name can print two lines; the text covers no line but not two, and nothing ties the layer answered (checked by `repo_pin` by name only) back to the chosen checkout, while `worktree_repos` builds from `<layer>_ws/src/<repo>`: the issue can be opened against one checkout's repository and the worktree made from another. Ask which line when the name repeats, and check the layer's `src/<repo>` is the chosen checkout before the issue is offered — `.claude/skills/design-discussion/SKILL.md:160`
- [x] (suggestion) `session_distro` also refuses when nothing is resolved, the chosen distro is not resolved, or the root is unusable; the text reads every refusal as "start in the distro's folder". Give that advice only for the several-distros refusal — `.claude/skills/design-discussion/SKILL.md:155`
- [x] (suggestion) The origin check reads the fetch URL only; a `remote.origin.pushurl` elsewhere would send the drafts' push to another repository. Check `git remote get-url --push origin` the same way, or say why not — `.claude/skills/design-discussion/SKILL.md:500` (deferred: no workspace route sets a pushurl on a project checkout (only background_checks/test_suite, on its own scratch copy, to disable pushes); rated rare by the reviewer; for the owner with the merge question)

## Implementation
**Status**: complete
**When**: 2026-12-16 14:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent af536a69e9f6be99e, resume 2 of 3)

**PR**: #768 at `c0ee1f5a4`
**Addressed**: Local Review at `a32aa7dde` (2026-12-16 14:15 -05:00)
**Commits**: b45d70de9 (box ticks: c0ee1f5a4)

### Actions
- [x] (must-fix) A repository name on several lines of `adapter repos`. Each line is `<name>:<path>`, one for every layer that holds the repository (ros2_colcon adapter_repos loops over the layers). When the name repeats, the skill now shows those lines and asks which one. The layer is no longer asked: it is read from that line's path (`<layer folder>/src/<repo>`: the folder name without `_ws`, or `_unnamed` for the root or a distro's folder, per _rc_layer_dir). adapter_worktree_repos builds the worktree from `_rc_layer_dir(<layer>)/src/<repo>`, the same path, so the issue's checkout and the worktree's checkout cannot differ, and no second lookup was added. `repo_pin`'s "ask again" became a stop. The home checkout (records_home_root) refuses a name on several repositories, so it gives one path — `.claude/skills/design-discussion/SKILL.md:160-165,213-216,220` (commit b45d70de9)
- [x] (suggestion) `session_distro` refusals. Every refusal is shown as it is and stops. Starting the session in the distro's folder is named only for the several-distros refusal. The function's comment lists four refusals: several distros, nothing resolved, the chosen distro not resolved, and an unusable root — `.claude/skills/design-discussion/SKILL.md:155-157` (commit b45d70de9)
- [x] (suggestion) The pushurl check — `.claude/skills/design-discussion/SKILL.md:500` (deferred: no workspace route sets a pushurl on a project checkout; only background_checks/test_suite sets one, on its own scratch copy, to disable pushes. The reviewer rated it rare. It goes to the owner with the merge question. audit-project already notes a push URL that differs from the fetch URL, for the root's own repository.)

### Order read
I read Step 0 top to bottom again. The order is: distro; the repository and its line, asked when the name repeats; the top-of-own-repository check; `scope_for_pr`; origin's host; gh's resolution; the issues test; the layer from the path; `repo_pin`. Only then is the anchor issue offered, and the worktree and `where` come after it. Nothing tracked comes before a check that can refuse. Nothing moved this pass.

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 346 passed, 0 failed`
- Every other hook ran on each commit; `validate-script-tests` was skipped per the hook rule. No script changed.
- Not verified by running: `adapter repos` with one name in two layers on a real root, and the derivation of the layer from a path on each layout. Both were checked against adapter_repos, _rc_layer_dir and adapter_worktree_repos.

## Local Review
**Status**: complete
**When**: 2026-12-16 14:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a07d781f85acecf53, resume 3 of 3)

**PR**: #768 at `0775801ee`
**Depth**: Standard (reason: narrow convergence check on the cold read's findings and the fix diff `a32aa7dde..0775801ee`, per handoff; three pre-push rounds and the Codex cold read each read the whole diff)
**Must-fix**: 0 | **Suggestions**: 1

Cross-model: skipped (convergence check on the fix only, per handoff).

The cold read's must-fix is closed, checked against ros2_colcon `adapter.sh`:
- `adapter_repos` prints one `<name>:<path>` line for every layer that holds the repository (2800-2818), so a name can repeat. The skill now asks which line when it does.
- The layer is now read from the chosen line's path, and the rule matches `_rc_layer_dir` (403-420) for every layout:
  - `layers/main/<layer>_ws` on the bootstrap route: without `_ws`, the layer.
  - `<root>/<distro>/<layer>` on the tool route with distro folders, and `<root>/<layer>` on a flat tool root: the layer.
  - `<root>/<distro>`, or `<root>` itself, for the unnamed layer: `_unnamed`.
- `adapter_worktree_repos` builds from `_rc_layer_dir(<layer>)/src/<repo>`, the same path, so the issue's checkout and the worktree's cannot differ.
- `repo_pin`'s refusal now stops, where it used to ask again.

The `session_distro` suggestion is closed: every refusal is shown as it is and stops, and the distro-folder advice is tied to the "holds several distros" refusal text (adapter.sh 1145). The pushurl suggestion is deferred by the host and not raised again.

`test_skill_paths.sh`: 346 passed, 0 failed.

### Findings
- [ ] (suggestion) The `_ws` strip applies only on the bootstrap layout (`layers/main/<layer>_ws`). On a tool-route root, a layer whose own name ends in `_ws` would be stripped wrongly. `repo_pin` then refuses and the skill stops, so no wrong write follows. Say "without the trailing `_ws` on the `layers/main/` layout" — `.claude/skills/design-discussion/SKILL.md:213-216`

## Integrated Review
**Status**: complete
**When**: 2026-12-16 14:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a32705086b2c19a2e, resume 1 of 3)
**Reviews-read**: none

**PR**: #768 at `8b1b0e166`
**Sources**: 1 (Local Review @ `0775801ee` (covers 8b1b0e166 via bookkeeping), the narrow re-review after the Codex cold read, approved)
**Cross-source confirmations**: 0
**CI**: none

fetch_pr_reviews.sh --pr 768: no reviews, no comments, no check-runs, no fetch warning. review_progress.sh sources at the head: one open local finding, no dropped entries, no candidates. The diff 0775801ee..8b1b0e166 touches only this issue's progress.md. The cold read's must-fix and session_distro suggestion are closed (re-review at 0775801ee); its pushurl suggestion was deferred in the fix pass by the host's direction, for the owner with the merge question, and is not re-listed. Re-run at the head: `bash .agent/scripts/tests/test_skill_paths.sh`: 346 passed, 0 failed.

The open suggestion is valid. `_rc_layer_dir` (ros2_colcon adapter.sh 408-421) appends `_ws` only on the bootstrap route (`layers/main/<layer>_ws`). On the tool route the folder is the layer's own name, so the skill's "without a trailing `_ws`" misreads a tool-route layer named `<x>_ws`. Usually `repo_pin` then refuses and the skill stops. But if the project also defines a layer `<x>` that pins the same repository, the check passes, and the worktree is built from `<x>`'s checkout, not the chosen one. The fix is a one-clause wording change.

### Findings
- [x] (suggestion, Local Review @ `0775801ee`) Strip the trailing `_ws` only on the `layers/main/` layout. On the tool route the layer folder's name is the layer — `.claude/skills/design-discussion/SKILL.md:213-216`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-16 14:21 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (one valid suggestion is open, small and in the text this pull request adds; fixing it is cheaper than carrying it to the merge question)
**After**: findings
**Decision**: address

Address the one open finding of the second Integrated Review: the layer read from a checkout's path drops a trailing `_ws` on every layout, and only the `layers/main/<layer>_ws` layout adds one. The triage showed a case where the pin check does not catch the misreading (a project with both a layer `<x>_ws` and a layer `<x>` pinning the same repository), so it is fixed, not deferred.

## Implementation
**Status**: complete
**When**: 2026-12-16 14:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent af536a69e9f6be99e, resume 3 of 3)

**PR**: #768 at `0cba7d731`
**Addressed**: Integrated Review at `8b1b0e166` (2026-12-16 14:20 -05:00)
**Commits**: a0845d96f (box tick: 0cba7d731)

### Actions
- [x] (suggestion) The layer read from a checkout's path now drops `_ws` only for a layer folder under `layers/main/`. On every other layout the folder's name is the layer, or `_unnamed` for the root or a distro's folder. This matches `_rc_layer_dir` (ros2_colcon adapter.sh 403-421), which adds `_ws` only on the `layers/main/<layer>_ws` layout. No pin held the old wording; the existing layer pin now also pins the new sentence — `.claude/skills/design-discussion/SKILL.md:213-217`, `.agent/scripts/tests/test_skill_paths.sh` (commit a0845d96f)

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 346 passed, 0 failed`
- Every other hook ran on each commit; `validate-script-tests` was skipped per the hook rule. No script changed.

## Local Review
**Status**: complete
**When**: 2026-12-16 14:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #768 at `7c546b0ff`
**Depth**: Standard (reason: round 3 convergence check per handoff; the one finding of the Integrated Review at `8b1b0e166` and its fix diff `8b1b0e166..7c546b0ff`, code commit `a0845d96f`; the whole diff was read by three pre-push rounds, the Codex read after publishing and the re-review at `0775801ee`)
**Must-fix**: 0 | **Suggestions**: 0

Cross-model: skipped (round-3 convergence check, per handoff). Specialist sub-reviews: skipped, per handoff.

The finding is closed. The new sentence (`.claude/skills/design-discussion/SKILL.md:213-217`) checked against `_rc_layer_dir` (ros2_colcon `adapter.sh` 403-421), layout by layout:
- Bootstrap route, `<root>/layers/main/<layer>_ws`: the sentence drops `_ws`, giving the layer. Matches line 420.
- Tool route with distro folders, `<root>/<distro>/<layer>`: the folder's name is the layer, no strip. Matches 410-416.
- Flat tool root, `<root>/<layer>`: the folder's name is the layer. Matches 412, 416.
- Unnamed layer, `<root>/<distro>` or `<root>` itself: `_unnamed`. Matches 413-414.

A tool-route layer named `<x>_ws` is now read as `<x>_ws`, so the case the triage found (a project with layers `<x>_ws` and `<x>` pinning the same repository) no longer resolves to the wrong checkout. The test pin added in `test_skill_paths.sh:871` holds the new sentence's exact text. The pushurl suggestion stays deferred to the owner and is not raised again.

`bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 346 passed, 0 failed`.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 14:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a32705086b2c19a2e, resume 2 of 3)
**Reviews-read**: none

**PR**: #768 at `02d90ffd4`
**Sources**: 1 (Local Review @ `7c546b0ff` (covers 02d90ffd4 via bookkeeping), the convergence check on the fix, approved)
**Cross-source confirmations**: 0
**CI**: none

fetch_pr_reviews.sh --pr 768 found no reviews, no comments and no check-runs, and printed no fetch warning. At the head, review_progress.sh sources found no open local findings and no candidates. It dropped the Local Review at `0775801ee` as stale, because the fix commit changed test_skill_paths.sh. That review's one open suggestion (the `_ws` strip) is closed: SKILL.md 213-217 now drops `_ws` only for a layer folder under `layers/main/`, which matches `_rc_layer_dir` (ros2_colcon adapter.sh 408-421). I read both. The diff 7c546b0ff..02d90ffd4 touches only this issue's progress.md. The pushurl suggestion stays deferred to the owner with the merge question. Re-run at the head: `bash .agent/scripts/tests/test_skill_paths.sh`: 346 passed, 0 failed.

### Findings
None open.

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-16 16:20 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The host asked, after the decision summary for pull request 768: "Should I merge pull request 768 into main, and should I post that comment on issue 370?" The owner answered: "Yes".

Reviews re-fetched before the merge: 0 reviews, 0 comments, 0 check-runs on the pull request.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 22:48 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the reviewed plan names no part for this fix, so `proceed` is not open; `revise` is the token the table allows)
**After**: plan
**Decision**: revise

Pull request 768 (part 1) merged on 2026-12-16; the issue is open for its later parts. Since that merge the Workspace Validation run on main fails (run 50148051476 on commit 0d4d059, and every run since the merge of 768): `test_records_sandbox.sh` fails with "test_skill_paths.sh names a records script through the real scripts folder", at `test_skill_paths.sh:950`, a line commit 6e40c17ff (part of pull request 768) added. The nightly test run on this machine fails the same way.

The host asked the owner, in the sit-rep of 2026-12-17: "Want me to fix the failing test on main under issue 596?" The owner answered: "Yes, and fix the ci".

The next part of this issue is therefore that fix alone, as its own small pull request (`Part of #596`), ahead of the later parts the plan already names. The plan is revised to say so.

## Plan Authored
**Status**: complete
**When**: 2026-12-17 23:05 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-596/plan.md` at `e2d108992`

Revision: part 1 is marked delivered (pull request 768) and the next part is the fix for the failing records-sandbox guard on main: one more `TEXT_READS` entry (`test_skill_paths.sh:project_integration_audit.sh`) in `test_records_sandbox.sh`, because line 950 of `test_skill_paths.sh` pins the audit's wording through the real file and never runs it. A trial of the entry gave 151 passed, 0 failed in that suite (reverted). Checks, the whole-suite run before the merge question, and the no-closing-keyword rule are in the plan; the later parts stay as they were.

## Plan Authored
**Status**: complete
**When**: 2026-12-17 23:20 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-596/plan.md` at `0db3ab3f7`

Changed from the entry before it: the whole-suite run on the branch is gone and the nightly result (1 of 83 suites failed) is the evidence instead, because the host's instruction contradicted the owner's rule of 2026-12-04 (issue 696); the optional CI-on-pull-requests question is also removed (decided in issue 550).

## Plan Review
**Status**: complete
**When**: 2026-12-17 22:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #596 — design-discussion stops for a multi-repository project: the root has no repository, its package repositories do
**Plan**: `.agent/work-plans/issue-596/plan.md` at `0db3ab3f7`
**Branch**: `feature/issue-596`

Repository: rolker/agent_workspace. Scope of this review: part 2 in full; parts 3 and 4 only for drift from the plan reviewed before.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One array entry and its comment in one test file. |
| Issue alignment | Good | Serves: README goal "Light touch on projects" and "Modular" (both under `## Workspace goals` in `README.md`); design `docs/design.md#worktrees` and `docs/design.md#sessions-and-roots`. Checked: both goal headings (README 71, 80) and both anchors (design.md 221, 723) exist. Part 2 repairs a guard that part 1 broke, which the owner asked for ("Yes, and fix the ci"). Parts 3 and 4 deliver what the earlier plan's Parts B and C did (compared with the plan at c097e19a0, line 31); only their labels changed. |
| File targeting | Good | `test_records_sandbox.sh` only; `test_skill_paths.sh:950` stays a read of the real file, which is its purpose. |
| Consequences | Good | Nothing else reads `TEXT_READS`. The plan notes the guard trips again for any later pin through the real folder. |
| Principle alignment | Good | The fix keeps the guard intact, and the stale-entry check fails if line 950 ever becomes a run. One stale principle name (finding 2). |
| ADR compliance | Good | None triggered beyond ADR-0013 for the entries. |
| ROS conventions | N/A | Workspace plan. |

Verified independently:
- `bash .agent/scripts/tests/test_records_sandbox.sh` at the branch head: `149 passed, 1 failed`. The one failure is "test_skill_paths.sh names a records script through the real scripts folder". With the entry, that becomes a pass and the stale-entry check adds one, which matches the plan's 151/0.
- `test_skill_paths.sh:950` is a `has` call. `has` (line 406) flattens the file with `tr` and greps it, so it never runs the script. The line names only `project_integration_audit.sh` and has no `bash`, `sh`, `source`, `exec` or `.` word, so it matches `RUN_RE` and the one-name rule of the entry. Lines 688, 745, 805 and 858 name the same script in single-quoted words, which the scan drops.
- CI: Workspace Validation on main fails only in `validate-script-tests`, with `1 of 83 suites failed: test_records_sandbox.sh`, in run 50148051476 at 0d4d059e1. The runs at b6e88fc, 60c4798 and 0a3a186 give the same single failure. Adapter Contract and Documentation pass. The branch is 0d4d059e1 plus plan and progress commits only.

### Findings

1. **[Consequences / checks]** (suggestion) Part 1 reached main because the suites run by hand were picked by hand (`test_skill_paths.sh` only). `test_records_sandbox.sh` declares `scans: .agent/scripts/`, so the hook's own `--files` selection would have chosen it. For this part and for parts 3 and 4, also run the selection for the changed files: `bash .agent/scripts/tests/run_script_tests.sh -j 4 --files <changed files>`. For this part that includes `test_script_tests_hook_scope.sh` and `test_records_write_gate.sh`, which also scan this folder. This is no whole-suite pass, so it stays within the owner's rule of 2026-12-04.
2. **[Principle alignment]** (suggestion) The Principles Self-Check names "Enforcement over documentation", which is no longer a heading in `docs/principles.md`. The current name is "Enforce what matters, as simply as possible". "Test what breaks" could also be named: the entry's own test is the stale-entry check.
3. **[Checks]** (suggestion) Check 3 could cite CI run 50148051476 (same 1 of 83 result at 0d4d059e1) next to the nightly, so the evidence can be read on GitHub.

### Summary

The fix is right. Line 950 is a text pin that has to read the real file, and `TEXT_READS` exists for that case (the `dispatch_phase.sh` entry is the same kind of pin). The guard keeps checking that the line stays a read. Checks 1 and 4 prove the fix and its effect on CI. Parts 3 and 4 are unchanged. Ready to implement.

### Recommended Actions

- [ ] (suggestion) Run the `--files` selection for the changed file, with `-j 4`, alongside checks 1 and 2.
- [ ] (suggestion) Rename the self-check principle to its current heading.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 22:54 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review at 0ea0a93f6 is "ready" with no must-fix finding, and the plan is unchanged since it: 0db3ab3f7)
**After**: plan
**Decision**: proceed

The review's three suggestions are handled without another plan round: suggestion 1 (also run the hook's own selection for the changed file, `run_script_tests.sh -j 4 --files .agent/scripts/tests/test_records_sandbox.sh`, which is not a whole-suite pass) goes into the implement handoff as a required check; suggestions 2 (an old principle name in the self-check) and 3 (cite CI run 50148051476 beside the nightly run) are wording in the plan and change nothing that is built, so they are left as they are.

## Implementation
**Status**: complete
**When**: 2026-12-17 22:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-596 at `363b1dd3a`

Part 2 of the plan only (parts 3 and 4 not touched).

- `.agent/scripts/tests/test_records_sandbox.sh`: added `"test_skill_paths.sh:project_integration_audit.sh"` to `TEXT_READS`, with a comment that issue 596 part 1 pins the audit's evidence phrase through the real file. Nothing else changed.
- Suites run, each on its own:
  - `bash .agent/scripts/tests/run_script_tests.sh -j 4 --files .agent/scripts/tests/test_records_sandbox.sh`: `run_script_tests: all 5 suites passed in 27s (scoped run, 5 of 83)` (test_records_sandbox, test_records_write_gate, test_script_tests_hook_scope, test_skill_paths, test_checkpoint_269)
  - `bash .agent/scripts/tests/test_records_sandbox.sh`: `test_records_sandbox: 151 passed, 0 failed`
  - `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 419 passed, 0 failed` (the plan expected 346; main has moved since that count)
- No script changed, so no script without a suite to name.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-17 23:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-596 at `5b5d96f74`
**Base**: origin/main
**Depth**: Standard (reason: 199 changed lines over 3 files, work-plan files included; the code change itself is 3 lines in one test file)
**Must-fix**: 1 | **Suggestions**: 2
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

Scope: part 2 only (the `TEXT_READS` entry for `test_skill_paths.sh:project_integration_audit.sh`).

Verified by trial edits, each reverted (tree clean after): without the entry the suite fails on `test_skill_paths.sh` (main's failure reproduced, 149/1); with line 950 removed the stale-entry check fails (150/1); an added `bash "$WS_ROOT/.agent/scripts/project_integration_audit.sh" ...` line fails (150/1); an added direct run, `"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --format text` or `out="$("$WS_ROOT/.../project_integration_audit.sh" ...)"`, PASSES (151/0). Without the entry a direct run is caught. Unchanged branch: `bash .agent/scripts/tests/test_records_sandbox.sh` 151 passed, 0 failed; shellcheck clean.

Outside reviewers: Claude adversarial (fresh subagent) ran, found the direct-run hole (must-fix) and the unbounded entry (suggestion). Gemini ran and completed, raised the direct-run hole (suggestion) and asked whether line 950 exists on main (it does; refuted by the trial above). Codex ran, found the direct-run hole (must-fix). No Copilot request.

### Findings
- [x] (must-fix) The entry lets a direct run of the executable `project_integration_audit.sh` through the real folder pass: `RUN_RE` only knows `bash`/`sh`/`source`/`exec`/`.`, so a later `"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --format text` line in `test_skill_paths.sh` passes and keeps the entry "used". The `dispatch_phase.sh` entry has the same hole; this change extends it to a script the suite quotes in command form. Tie each entry to the form of its read (for example `has "` for this one, `for f in` for `dispatch_phase.sh`) or treat a path in command position (line start, after `$(`, `;`, `&&`, `|`, `timeout`, `env`) as a run, and add a direct-run line to the synthetic scan set. Plan part 2's claim that the entry fails "if line 950 ever stops being a read" is only true after this fix — `.agent/scripts/tests/test_records_sandbox.sh:487`
- [x] (suggestion) An entry covers any number of hits in its suite, so a second line naming the script is absorbed silently; bound it (a count, or the expected read text) — `.agent/scripts/tests/test_records_sandbox.sh:497`
- [x] (suggestion) Plan part 2 line 35 says the guard checks line 950 "has no run command"; restate it to match what the guard checks once the must-fix lands — `.agent/work-plans/issue-596/plan.md:35`

## Implementation
**Status**: complete
**When**: 2026-12-17 23:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-596 at `c57868763`
**Addressed**: Local Review (Pre-Push) at `5b5d96f74` (2026-12-17 23:14 -05:00)
**Commits**: ebaae4cf4, c57868763

### Actions
- [x] (must-fix) Direct run passed the text-read exemption: each `TEXT_READS` entry is now `<suite>:<script>:<read>`, where `<read>` is the start of the one line that reads the script, its path included (`has "$WS_ROOT/.agent/scripts/project_integration_audit.sh" "project_integration_audit.sh: the github fact` for line 950; `for f in "$RI" "$AF" ... "$WS_ROOT/.agent/scripts/dispatch_phase.sh" ` for line 1571). A hit is exempt only when the line, leading blanks aside, starts with `<read>`, names the script's path exactly once, names no other records script and has no run word. Logic moved to `text_read_of`; 12 synthetic cases added (2 genuine reads pass; direct run, `$(...)` run, a `has` with another phrase, a run appended with `&&`, a read after `;`, a second records script, a short `for f in` list, a `for` line that runs the file in its body (`bash` and direct), and another suite's line all fail). `test_skill_paths.sh` unchanged — `.agent/scripts/tests/test_records_sandbox.sh:476` (ebaae4cf4)
- [x] (suggestion) One entry absorbing any number of lines: answered by the same change. The required text includes the start of the pin's message, so a second, different line naming the script is not exempt (synthetic case `has ... "other phrase"` fails). Only a byte-identical copy of the read's start would also pass — `.agent/scripts/tests/test_records_sandbox.sh:476` (ebaae4cf4)
- [x] (suggestion) Plan claim reworded to say what the guard checks after the change — `.agent/work-plans/issue-596/plan.md:35` (c57868763)

### Trials (each restored by copying the saved file back; tree clean after)
- (a) direct run and `out="$(...)"` run of the audit appended to `test_skill_paths.sh`: `test_records_sandbox: 162 passed, 1 failed`, the failure listing both added lines (2145, 2146)
- (b) line 950 replaced: `test_records_sandbox: 162 passed, 1 failed`, "text read test_skill_paths.sh:project_integration_audit.sh:... matches no line any more: stale entry in TEXT_READS"
- (c) unchanged tree: `test_records_sandbox: 163 passed, 0 failed`

### Suites
- `bash .agent/scripts/tests/test_records_sandbox.sh`: `test_records_sandbox: 163 passed, 0 failed`
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 419 passed, 0 failed`
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --files .agent/scripts/tests/test_records_sandbox.sh`: `run_script_tests: all 5 suites passed in 27s (scoped run, 5 of 83)`
- shellcheck: clean at `-S warning`; only info-level notes (SC2015, SC2016, SC1003, SC1091) of the kinds the file already had. No script under `.agent/scripts/` changed, so there is no changed script without a suite to name.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-17 23:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-596 at `a030605fa`
**Base**: origin/main
**Depth**: Standard (reason: whole-diff fix-round classification, 3 files and about 260 changed lines with the work-plan files; the code is 82 lines in one test file)
**Must-fix**: 2 | **Suggestions**: 2
**Round**: 2 | **Ship**: continue — round 2: must-fix rising (1 -> 2)

Scope: part 2 only. Round 1's must-fix is not closed. Trials on `test_skill_paths.sh`, each restored by copying the saved file back (tree clean after): (A) `for f in <genuine for prefix> "x"; do "$f" --help; done` PASSES, 163/0; (B) `p=".../project_integration_audit.sh"; "$p"` fails, 162/1; (C) `timeout 30 ".../project_integration_audit.sh"` fails, 162/1; (D) a second `has` line with the genuine audit prefix and another message PASSES, 163/0; (G) `<genuine has prefix>" && "$WS_ROOT/.agent/scripts/"project_integration_audit.sh --format text` PASSES, 163/0; line 950 reworded fails as stale and flags the line, 161/2; unchanged tree 163/0. shellcheck -S warning clean.

Outside reviewers: Claude adversarial (fresh subagent) ran, found the quote-split path, the loop-tail run and the unenforced "one line", and recommended exact whole-line entries. Gemini ran, found the loop-tail run and duplicate reads (both must-fix) plus entry-format, key-safety and pipefail suggestions (key safety checked: the lookups work, dropped). Codex ran, found the loop-tail run (verified by its own trial) and duplicate reads. No Copilot request.

### Findings
- [x] (must-fix) The audit entry this branch adds still lets a direct run pass: the path count and the other-names check read the raw line, while `scan_text` strips quotes, so `<genuine has prefix>" && "$WS_ROOT/.agent/scripts/"project_integration_audit.sh` is exempt (trial G); the same split hides another records script on the line. Make each entry `<suite>:<exact line>` and exempt only a line equal to it (leading blanks aside); that drops the script field, the count, the names loop and `RUN_RE` from `text_read_of` — `.agent/scripts/tests/test_records_sandbox.sh:494-510`
- [x] (must-fix) The `dispatch_phase.sh` entry accepts anything after its prefix: `...; do "$f" --help; done` passes (trial A; reviewers add `eval "$f"`, `[[ ... ]] && "$f"`), so the Implementation entry's "a `for` line that runs the file in its body (direct) fails" is not true. The exact-line form closes it; say in the comment that a loop body on later lines is outside what a line scan can see — `.agent/scripts/tests/test_records_sandbox.sh:487,524-533`
- [x] (suggestion) The comment says a second read is flagged, but one entry exempts any number of lines (trial D); fail an entry that matches more than one line and add that synthetic case — `.agent/scripts/tests/test_records_sandbox.sh:480-486,552`
- [x] (suggestion) The plan still says the file gets "one entry and its comment; nothing else" and that a direct run of the audit fails; restate both after the fix — `.agent/work-plans/issue-596/plan.md:54,63`

## Implementation
**Status**: complete
**When**: 2026-12-17 23:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-596 at `cbdcf7208`
**Addressed**: Local Review (Pre-Push) at `a030605fa` (2026-12-17 23:20 -05:00)
**Commits**: 61c6f9caa, cbdcf7208

### Actions
- [x] (must-fix) Split-quote run passed the prefix form: each `TEXT_READS` entry is now `<suite>:<line>`, the whole line as the file holds it, and a hit is exempt only when its line, leading and trailing blanks aside, is equal to an entry of its own suite. The comparison is on the raw line: `scan_text` prints `$0`, not its quote-stripped copy, so the text compared is the file's own text and equality leaves nothing on the line unchecked. The script field, the path count, the other-names loop and `RUN_RE` are gone from the check (`text_read_of`, `match_text_reads`, `text_read_problem`) — `.agent/scripts/tests/test_records_sandbox.sh:476` (61c6f9caa)
- [x] (must-fix) `dispatch_phase.sh` entry accepted anything after its prefix: closed by the same exact-line form (trial a2). The comment now says a `for` line's loop body on later lines is outside what a line scan sees, so that entry exempts the list line only. Correction to the previous Implementation entry: its claim that a `for` line running the file directly in its body failed was not shown by any trial for the `"$f"` form; the synthetic case it named repeated the script's path, which is a different line — `.agent/scripts/tests/test_records_sandbox.sh:476` (61c6f9caa)
- [x] (suggestion) One entry exempting any number of lines: an entry that matches more than one line now fails as doubled (synthetic case, and trial d) — `.agent/scripts/tests/test_records_sandbox.sh` (61c6f9caa)
- [x] (suggestion) Plan restated: lines 35, 41, 58 and 61 now say what was built (the exact-line form, the functions, stale and doubled failures, the comment on loop bodies) and claim a failing direct run only as the trials show it — `.agent/work-plans/issue-596/plan.md` (cbdcf7208)

Synthetic cases (replacing the prefix-form ones): the two genuine lines pass (with indentation, and with trailing blanks); the audit read followed by `&& "$WS_ROOT/.agent/scripts/"project_integration_audit.sh --format text`, the list line followed by ` "$f" --help; done`, a `has` line starting like the read with another message, a direct run, and an `out="$(...)"` run all fail; the read under another suite's name fails; an entry counted twice is reported doubled, one counted once is not, one counted zero times is reported stale.

### Trials on the real `test_skill_paths.sh` (file copied back after each; tree clean after)
- (a1) audit read + split-quote `&&` run appended: `test_records_sandbox: 162 passed, 1 failed`, naming line 2145
- (a2) list line + ` "$f" --help; done` appended: `test_records_sandbox: 162 passed, 1 failed`, naming line 2145
- (a3) second `has` line, same start, another message: `test_records_sandbox: 162 passed, 1 failed`, naming line 2145
- (b) line 950 reworded (`github` to `GitHub`): `test_records_sandbox: 161 passed, 2 failed` (line 950 flagged, and the entry stale)
- (c) unchanged tree: `test_records_sandbox: 163 passed, 0 failed`, with `PASS: test_records_sandbox.sh` (the suite's own lines are not a hit of its scan)
- (d) line 950 doubled: `test_records_sandbox: 162 passed, 1 failed`, "matches 2 lines: a doubled read, or another line equal to it"

### Suites
- `bash .agent/scripts/tests/test_records_sandbox.sh`: `test_records_sandbox: 163 passed, 0 failed`
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 419 passed, 0 failed`
- `bash .agent/scripts/tests/run_script_tests.sh -j 4 --files .agent/scripts/tests/test_records_sandbox.sh`: `run_script_tests: all 5 suites passed in 27s (scoped run, 5 of 83)`
- shellcheck: clean at `-S warning`; info-level only (SC2015, SC2016, SC1003, SC1091), kinds the file already had.
- No script under `.agent/scripts/` changed. Size against main: `88 insertions(+), 29 deletions(-)` in `test_records_sandbox.sh`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-17 23:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-596 at `ee4b808e5`
**Base**: origin/main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Scope: round 2's four findings and the fix diff since it (61c6f9caa, cbdcf7208). Cross-model: skipped (round-3 convergence check, per handoff). No Copilot request.

Trials on `test_skill_paths.sh`, each restored by copying the saved file back (cmp clean, tree clean after): (A) line 1571 followed by ` "$f" --help; done` fails, 162/1; (G) line 950 followed by `&& "$WS_ROOT/.agent/scripts/"project_integration_audit.sh --format text` fails, 162/1; (D) a second `has` line with the same start and another message fails, 162/1; (R) a single-quoted word `'x'` inserted in line 950, which `strip_sq` would drop, fails and the entry is reported stale, 161/2, so the comparison is on the raw line (`scan_text` prints `$0`); (C) the continuation line after 950 replaced by a direct path to the audit fails, 162/1; unchanged tree 163/0, so lines 950 and 1571 pass. shellcheck -S warning clean on `test_records_sandbox.sh`.

The fix diff adds nothing new: `text_read_of` is one string equality after trimming, `match_text_reads` keeps counts in globals (the comment says why), and the doubled and stale cases have synthetic tests. The Implementation entry's claims match what I saw, including its correction of the earlier `for`-line claim and the plan lines it names.

### Findings
- [x] Round 2 must-fix 1 (split-quote run passed the audit entry): closed, trial G and R.
- [x] Round 2 must-fix 2 (`dispatch_phase.sh` entry accepted anything after its prefix): closed, trial A; the comment now says a loop body on later lines is outside a line scan.
- [x] Round 2 suggestion 1 (one entry exempting many lines): closed, trial D and the doubled synthetic case.
- [x] Round 2 suggestion 2 (plan wording): closed in cbdcf7208, plan lines 35, 41, 58 and 61.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 23:34 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 3 of the pre-push review, 4aef3254a, is approved with no must-fix and no suggestion, and the round 2 findings are closed)
**After**: publish
**Decision**: publish

The branch is not behind main. The host ran `bash .agent/scripts/tests/test_records_sandbox.sh` at ee4b808e5: 163 passed, 0 failed. No full pass is run before the push (owner, 2026-12-04, issue 696).

## Integrated Review
**Status**: complete
**When**: 2026-12-17 23:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #774 at `5059b843c`
**Sources**: 2 (Local Review (Pre-Push) @ `ee4b808e5` (covers 5059b843c via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Part 2's three pre-push rounds (5b5d96f74, a030605fa, ee4b808e5): every must-fix and suggestion of rounds 1 and 2 is ticked in its Implementation entry, and round 3 (4aef3254a) approved with no finding. `review_progress.sh sources` at the head returns no open local finding and no dropped entry. The pull request has no review, no conversation comment and no check-run; this repository's pull requests start no CI run.

### Findings
None open.

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-17 23:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #774 at `e6d9a1b`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Codex ran (EXIT=0) on the title, URL and diff only. It raised one suggestion, dropped by the lead: trimming trailing blanks in `text_read_of` would exempt a line ending in a backslash plus a space, which no longer continues the command. Dropped because the pre-commit `trailing-whitespace` hook strips trailing blanks from the suite, so such a line cannot land, and the exempt line names the audit script only as an argument to `has`; the line after it is scanned on its own.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-17 23:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #774 at `8c868a940`
**Sources**: 3 (Local Review (Pre-Push) @ `ee4b808e5` (covers 8c868a940 via bookkeeping), Local Review @ `e6d9a1b32` (cold read, Codex; covers 8c868a940 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The cold read (8c868a940) approved with no must-fix; its one Codex suggestion, dropped by its lead, is judged again below and stays dismissed. `review_progress.sh sources` at 8c868a940 returns no open local finding and no dropped entry. The pull request still has no review, no conversation comment and no check-run.

### Findings
None open.

### False positives
- (Codex, cold read @ `e6d9a1b32`) `text_read_of` trims trailing blanks, so line 950 of `test_skill_paths.sh` ending in a backslash and a space would still be exempt — the extra character gets no run past the guard. Line 950 stays a `has` call with the audit's path as an argument (it gains a one-space argument); the only change is that the line after it no longer continues and runs as its own command, and that line is scanned on its own: a line naming the audit there is a hit that no entry exempts (trial C of round 3 shows it fails). A run that names no records script is outside a line scan for every line of the suite, not a hole this exemption opens. Separately, the pre-commit `trailing-whitespace` hook (excluded only for `.md`) strips the trailing space from `.sh` files, so the line cannot be committed in that form without `--no-verify`, which is forbidden. Line 1571 ends in `; do` and gains nothing from the same edit.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 23:51 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The host asked, in a dialog giving what pull request 774 changes, what was checked, the reviews and what is not verified (the whole suite was not run on the branch): "Merge pull request 774 into main?" The owner answered: "Merge (Recommended)".

Reviews re-fetched before the merge: 0 reviews, 0 comments, 0 check-runs on the pull request. The cold read ran once (8c868a940, Codex, approved).
