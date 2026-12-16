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
