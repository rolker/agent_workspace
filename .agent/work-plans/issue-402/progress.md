---
issue: 402
---

# Issue #402 — Docs drift found by the 2026-10-27 audit: script table, onboarding guide, orphan templates, consequences map, thin adapters

## Issue Review
**Status**: complete
**When**: 2026-12-07 12:00 -05:00
**By**: claude-code (claude-sonnet-5-5)

**Issue**: #402

### Scope Assessment

**Well-scoped?** Mostly. Reviewed against the 2026-12-07 scope comment, which replaces the body's "Done when". It is a long list of small docs edits in one repo, and the scope comment already splits the Decision register Re-examined cells into their own PR (`Part of #402`). Keep that split. The remaining items fit one PR; two PRs (edits, then register) is right.
**Right repo?** Yes. Every file is workspace-owned (`.agent/`, `.claude/skills/`, `docs/`).
**Serves**: A safeguard has to earn its cost; Keep one current design - `docs/design.md#the-design` (docs match what exists).
**Design picture?** No change to how the parts fit. The `docs/design.md` edits correct text to match the code (register_project.sh type detection recorded as a known gap against ADR-0011; moving it is out of scope). The scope comment records the owner's start of this batch, so no new question.
**Dependencies**: Issue #711 (OPEN) owns `.agent/knowledge/script_reference.md`; this issue must not touch it. The title and body still mention the script table and thin adapters, which are now out or done; the scope comment is authoritative. Closing #402 needs a note that those two items were moved or done.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | OK | Design text corrections; no design-picture change. |
| Verify before claiming | Watch | Spot checks pass: `document-package` is still at AGENT_ONBOARDING.md:69; `.claude/skills/` holds the 24 skills the scope names; `register_project.sh` ~820-829 does set `ros2_colcon` or `single_project`; issue 694 is closed as completed. Every line citation in design.md (script rows, `_WORKSPACE_ONLY_SYNC_TYPE`, AGENTS.md/CLAUDE.md line counts) must be re-derived at edit time, not copied from the comment. |
| Only what's needed | Watch | Orphan templates: for each of the five, deleting is cheaper than wiring unless a skill really needs it. `ai-review.yml` (Copilot review action) conflicts with the no-Copilot stance; remove it. |
| Enforcement over documentation | Watch | Skill lists and template references drift again; consider whether `check_design_anchors.sh` or a pre-commit check could cover skill-list or template-reference drift. Not required here. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0001 / ADR-0008 | Yes | Status-line note only, which ADR-0008 allows. |
| ADR-0011 | Yes | Record the type-detection gap in design.md; no code move. |
| ADR-0013 | Yes | progress.md entries. |
| ADR-0017 | Yes | design.md edits are corrections; register Re-examined cells follow the register's own rule (separate PR). |
| ADR-0004 / ADR-0005 | No | Owner's call, out of scope. |

### Consequences

- Editing `docs/design.md` and `docs/roadmap.md` rows: run `check_design_anchors.sh` and the sit-rep carried check (`sitrep_carried.sh`) after, to confirm the 7 rows clear.
- Adding consequences-map rows (sitrep, Decision register): the map's own "If you change" list should name the files the new rows watch.
- Skill edits (`document-project`, `test-engineering`): run `make generate-skills` only if the `.PHONY` set changes (it should not).
- AGENTS.md is untouched (Ask First); the `--type` wording stays with the owner.

### Recommendations

- Do the `docs/roadmap.md` rows from the live `sitrep_carried.sh` output rather than the comment's partial list, and mark rows declined where the issue closed as not planned.
- Delete `ai-review.yml` and any template with no real user; wire `pr_template.md` only if a script (`gh_create_pr.sh`) can deliver it.
- Keep the Decision register cells in a separate PR with `Part of #402`, and leave this issue open until both land.
- Fix the issue title or close with a note that the script table moved to #711 and the thin adapters were done in #661.

### Actions
- [ ] Every line citation in design.md (script rows, `_WORKSPACE_ONLY_SYNC_TYPE`, AGENTS.md/CLAUDE.md line counts) must be re-derived at edit time, not copied from the comment.
- [ ] Do the `docs/roadmap.md` rows from the live `sitrep_carried.sh` output rather than the comment's partial list, and mark rows declined where the issue closed as not planned.
- [ ] Delete `ai-review.yml` and any template with no real user; wire `pr_template.md` only if a script (`gh_create_pr.sh`) can deliver it.
- [ ] Keep the Decision register cells in a separate PR with `Part of #402`, and leave this issue open until both land.
- [ ] Fix the issue title or close with a note that the script table moved to #711 and the thin adapters were done in #661.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 10:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the actions refine how the work is done; none changes the scope the owner started)
**After**: issue-actions
**Decision**: proceed

The review's five actions all go to plan-task as directions: re-derive the line citations, build the roadmap rows from live sitrep_carried.sh output, delete unused templates (wire pr_template.md only if gh_create_pr.sh can deliver it), put the Decision register in a separate pull request marked Part of #402, and note at closing that the script table moved to #711 and the thin adapters were done in #661. The title is left as is; editing the owner's issue text is outside the host's boundary.

## Plan Authored
**Status**: complete
**When**: 2026-12-07 10:46 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-402/plan.md` at `fd74439e`

Two docs PRs: the edits from the scope comment (onboarding, skill index, missing-template references, five orphan templates deleted, consequences map, ADR-0001 note, design.md citations re-derived, 7 roadmap rows, Part of #402), then the Decision register cells (Closes #402). Does not touch script_reference.md.

## Plan Review
**Status**: complete
**When**: 2026-12-07 10:47 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #402 — Docs drift found by the 2026-10-27 audit: script table, onboarding guide, orphan templates, consequences map, thin adapters
**Plan**: `.agent/work-plans/issue-402/plan.md` at `fd74439e`
**Branch**: `feature/issue-402`

Repository: rolker/agent_workspace. Reviewed against the "Scope for the 2026-12-07 drive" comment, which replaces the body's Done-when.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Every in-scope item of the scope comment is covered; two PRs (edits, then register cells) as the scope and the issue review ask. `script_reference.md` and `AGENTS.md` are excluded. |
| Issue alignment | Needs work | All five issue-review actions are carried. Serves as written: "Goals "A safeguard has to earn its cost" and "Keep one current design"; `docs/design.md#the-design`". The anchor `#the-design` exists. But "A safeguard has to earn its cost" is a bullet under README's goal section "Quality of the work", not a section name, and "Keep one current design" is a principle (docs/principles.md), not a goal (finding 4). Part 2 uses `Closes #402` where the scope comment says `Part of #402` (finding 3). |
| File targeting | Needs work | Checked: the four orphan templates have no user outside `docs/fork_parity.md:138` (row 56) and a history mention in `inspiration_ros2_agent_workspace_digest.md:92`; `gh_create_pr.sh` refuses `--template`/`-T` (lines 57, 125); `.github/PULL_REQUEST_TEMPLATE.md` exists; `knowledge_update_issue.md` is used by gather-project-knowledge; `testing/` holds only the gtest, pytest and launch_test templates. Missing: `docs/fork_parity.md` row 4 (finding 1). |
| Consequences | Needs work | Row 56 is covered; row 4's note goes stale (finding 1); Part 2 has no change-log row although the register's own rule requires one (finding 2). |
| Principle alignment | Good | Verify before claiming (citations re-derived at edit time), Only what's needed (delete rather than wire), Test what breaks (docs-only, no test, said implicitly; the possible drift check is named as a follow-up, not built). Design picture: no change, stated. Prior art stated. |
| ADR compliance | Good | ADR-0001/0008 (Status-line note only, which ADR-0008 lines 49 and 77 allow), ADR-0011 (gap recorded, no code move), ADR-0013, ADR-0017 (register in its own PR). |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences]** — `docs/fork_parity.md` row 4 (line 86) ends "`document-project` names `package_documentation.md` "if available"; it is absent here". Step 3 removes that reference from document-project, so the note goes untrue. Add row 4's note to step 3 / the Files table, next to row 56.
2. **[Consequences]** — Step 10 (Part 2) does not plan a change-log row. `docs/design.md` Decision register (line ~1310) says the register-cell PR comes "with its own change-log row", and the Change log rule (line ~1375) asks for one row per change with the file's line count. Add it to step 10, and run `check_design_anchors.sh` on Part 2 as well (the ADR-0006 Section cell changes to `#instruction-layers`).
3. **[Issue alignment]** — The scope comment says the register PR is `Part of #402`; the plan makes it `Closes #402`. This is a conflict with the owner's wording, not a mistake: with both PRs `Part of`, nothing closes the issue, and the issue review's "leave this issue open until both land" is met if Part 2 merges after Part 1. Label it as a deviation in Part 2's PR body and only open Part 2 after Part 1 has merged (or say so in the plan). Also reword step "Part 2: ... `Part of #402` is wrong here", which reads as if the scope were wrong.
4. **[Issue alignment]** — Serves line: name the goal section, e.g. "Quality of the work" (README#workspace-goals; its bullets "A safeguard has to earn its cost" and "Documentation ... concise and distilled"), not a bullet and a principle. The design section `docs/design.md#the-design` is fine.
5. **[File targeting, minor]** — After the deletions, `.agent/templates/` holds no PR template, yet `AGENTS.md:197` and `CLAUDE.md:46` describe it as "Issue and PR templates". Both are Ask First files: do not edit; add this to the closing note's owner-kept items (step 11).

### Summary

The plan covers the scope comment fully and its file claims check out against the tree. Two consequences are missing (fork_parity row 4, the Part 2 change-log row), and the Closes/Part-of choice and Serves line need small corrections. All are one-line plan amendments; no structural change.

### Recommended Actions

- [ ] Add `docs/fork_parity.md` row 4's note (line 86) to step 3 and the Files table.
- [ ] Add a change-log row and a `check_design_anchors.sh` run to step 10 (Part 2).
- [ ] State Part 2's `Closes #402` as a labelled deviation from the scope comment's `Part of #402`, opened only after Part 1 merges.
- [ ] Rewrite the Serves line to name the goal section "Quality of the work".
- [ ] Add the stale "Issue and PR templates" wording in AGENTS.md/CLAUDE.md to step 11's owner-kept items.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 10:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the plan review raised must-fix plan changes; all are mechanism)
**After**: plan
**Decision**: revise

Apply the review's five items:
- The fork_parity.md row 4 consequence.
- Part 2's change-log row and an anchor check.
- Part 2 says Closes #402 and opens only after Part 1 merges. This differs from the host's scope comment, not from the owner's words, so no owner question is needed; note it in the plan.
- The Serves line names the README goal "Quality of the work".
- The Ask-First "Issue and PR templates" wording in AGENTS.md and CLAUDE.md goes on the closing note's list of items left for the owner.

## Plan Authored
**Status**: complete
**When**: 2026-12-07 10:52 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-402/plan.md` at `b5d935b4`

Revised after the plan review: fork_parity row 4 added to step 3, Part 2 gets a change-log row and an anchor check, Part 2 `Closes #402` is a labelled deviation from the scope comment and opens after Part 1 merges, Serves names "Quality of the work", and the AGENTS.md/CLAUDE.md "Issue and PR templates" wording goes on the closing note for the owner.

## Plan Review
**Status**: complete
**When**: 2026-12-07 10:49 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: ready

**Issue**: #402 — Docs drift found by the 2026-10-27 audit: script table, onboarding guide, orphan templates, consequences map, thin adapters
**Plan**: `.agent/work-plans/issue-402/plan.md` at `b5d935b4`
**Branch**: `feature/issue-402`

Repository: rolker/agent_workspace. Second plan review; checks the revision against the five items of the previous Plan Review and the Checkpoint (After: plan, revise). Scope settled by the "Scope for the 2026-12-07 drive" comment is not re-opened.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged from the first review: the scope comment's items, two PRs. `script_reference.md` (#711) and `AGENTS.md` are excluded. |
| Issue alignment | Good | Serves: "Goal "Quality of the work" (README#workspace-goals; its bullet "A safeguard has to earn its cost"); `docs/design.md#the-design`". README.md:33 has the section; the anchor exists. Part 2 `Closes #402` is labelled a deviation from the host's scope comment and opens only after Part 1 merges. |
| File targeting | Good | `docs/fork_parity.md` row 4 (line 86) added to step 3 and the Files table. Templates kept (`knowledge_update_issue.md` used by gather-project-knowledge; `project_agents_guide.md`, `project_governance.md` used by audit-project/onboard-project) match the tree. |
| Consequences | Good | Part 2 gets its change-log row and a `check_design_anchors.sh` run (step 10). The stale "Issue and PR templates" wording at `AGENTS.md:197` and `CLAUDE.md:46` (verified) is on the closing note for the owner, recorded in the Consequences table as not included (Ask First). |
| Principle alignment | Good | As before; docs-only change, no test, drift check named as a follow-up. |
| ADR compliance | Good | ADR-0001/0008, 0011, 0013, 0017 as before. |
| ROS conventions | N/A | Workspace plan. |

### Findings

None. All five items from the previous review are addressed, and the revision introduces no new gap (line counts 200/46 and the cited lines check out).

### Summary

Plan looks solid. Ready for implementation.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 10:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (second plan review: ready, no must-fix)
**After**: plan
**Decision**: proceed

The revised plan at b5d935b4 is ready. Implement Part 1 only (Part of #402). Part 2, the Decision register (Closes #402), opens after Part 1 merges.

## Implementation
**Status**: complete
**When**: 2026-12-07 10:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-402 at `a32d4ee3`

Part 1 of the plan (Part of #402), one commit per item:
- `.agent/AGENT_ONBOARDING.md`: skill list matches the 24 committed skills (document-package dropped; orchestrator, document-project, inspiration-tracker, sitrep, analyze-permissions added; start-task marked Claude Code only).
- `.agent/knowledge/skill_workflows.md`: index covers all 24 skills (adds address-findings, triage-reviews, run-issue, sitrep, start-task, analyze-permissions, brand-guidelines); lifecycle line runs through triage-reviews to merge with address-findings' loop.
- `document-project` and `test-engineering` SKILL.md no longer cite missing templates; test-engineering now cites the existing `launch_test_template.py` for ROS 2 integration tests. `docs/fork_parity.md` row 4 note updated.
- Deleted `ISSUE_PLAN.md`, `adr_template.md`, `ai-review.yml`, `improvement_issue.md`, `pr_template.md` (no users; grep). `knowledge_update_issue.md`, `project_*.md` and `testing/` kept (each has a user). `docs/fork_parity.md` row 56 Covered-by and note updated (Fork paths column left as the fork's).
- `principles_review_guide.md` consequences map: rows for the sit-rep's inputs and for the Decision register, appended at the table's end (the script row, #711's, untouched).
- ADR-0001 Status line: "Immutability rule narrowed by ADR-0008".
- `docs/design.md`: register_project.sh type detection (lines 825-829) stated as a known gap against ADR-0011; `_WORKSPACE_ONLY_SYNC_TYPE` cited as `adapter` line 90 (two places); register_session_root.sh manifest options listed; Table 1 `worktree_create.sh` lines re-derived (396-408, 448-452, 650-655, 705-710, 826-847, 898-904, 1456-1468); AGENTS.md 200 lines / 10,853 bytes, CLAUDE.md 46 lines; change-log row (1609 lines).
- `docs/roadmap.md`: #267 (both rows), #235/#237/#248/#252 and #253 rows done; #74 and #30 declined (closed not planned 2026-09-28); Path 3 "project11 is the first" check `gh-issue 694 closed`.

Deviation from the plan: the JSONL review tracking row (#51) is not marked done. #51 was closed 2026-03-23 with "Migrated to docs/ROADMAP.md", not because the work was done; the row stays deferred, its Issue cell becomes "—" and its note says why.

Checks: `sitrep_carried.sh --repo rolker/agent_workspace --roadmap docs/roadmap.md`: stale_rows=0. `sitrep_checks.sh --summary`: lines 8/20, P3 3/5 (the new check reads true). `check_design_anchors.sh`: rc=0, no findings. Suites: `test_skill_paths.sh`: "test_skill_paths: 298 passed, 0 failed". No suite names a deleted template (grep). No script changed. Pre-commit hooks ran on each commit with SKIP=validate-script-tests; no full pass.

Left for the owner (Ask First, closing note in Part 2): "Issue and PR templates" wording at AGENTS.md and CLAUDE.md is stale now that pr_template.md is gone.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 10:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-402 at `33ebf4da`
**Base**: main
**Depth**: Standard (reason: governance files touched: ADR-0001, principles_review_guide.md consequences map, two skills)
**Must-fix**: 1 | **Suggestions**: 5
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes

### Findings
- [x] (must-fix) Workspace Redesign step 6 row, now `done`, still says "next up: steps 4 + 7 and retiring `ros2_agent_workspace`" though step 4 is now done too; trim or mark as history (Claude adversarial, Gemini, Codex) — `docs/roadmap.md:311`
- [x] (suggestion) Change-log row for #402: Sections column misses Sessions and roots (line 398 edited), and Registry and adapters is past ~60 lines with no word on whether its detail should move next to the code (convention at line 1384) — `docs/design.md:1555`
- [x] (suggestion) Row 56's deletion reason misdescribes `pr_template.md`: it was a reference copy for project repos' `.github/PULL_REQUEST_TEMPLATE.md`, not something `gh_create_pr.sh --template` would use; say no skill offered it — `docs/fork_parity.md:138`
- [x] (suggestion) Mark `orchestrator` as Claude Code only (it drives `/run-issue`; Codex/Gemini hosts follow it by hand) in the onboarding list and the skill index — `.agent/AGENT_ONBOARDING.md:68`, `.agent/knowledge/skill_workflows.md:53`
- [x] (suggestion) Table 1 `worktree_create.sh` range 826-847 starts on a blank line; the block starts at 827 — `docs/design.md:662`
- [x] (suggestion) Beyond Part 1's scope, Table 1's other rows have drifted too (`worktree_remove.sh` range ends at 185, but the cwd derivation runs 182-212; the registry row cites 654-669, while `registry_derive_type_from_dir` starts at 759); fix them now or leave them for #711/a follow-up (Codex) — `docs/design.md:663`

## Implementation
**Status**: complete
**When**: 2026-12-07 11:12 -05:00
**By**: claude-code (claude-opus-5-5)

**Branch**: feature/issue-402 at `77388701`
**Addressed**: Local Review (Pre-Push) at `33ebf4da` (2026-12-07 10:59 -05:00)
**Commits**: 0ddd3dbd, 34ce6772, ed3b8996, d22cd75e, 77388701

### Actions
- [x] (must-fix) Roadmap step 6 row: the stale "next up: steps 4 + 7 and retiring `ros2_agent_workspace`" note dropped (0ddd3dbd) — `docs/roadmap.md:311`
- [x] (suggestion) Change-log row for #402: Sections adds Sessions and roots; the row says Registry and adapters grows by 8 lines to 254 and why its detail stays (type detection in the `register_project.sh` header, inventory tables cut back once #295 is decided); design.md still 1609 lines (77388701) — `docs/design.md:1555`
- [x] (suggestion) fork_parity row 56: `pr_template.md` described as a reference copy for a project's own `.github/PULL_REQUEST_TEMPLATE.md` that no skill offered (34ce6772) — `docs/fork_parity.md:138`
- [x] (suggestion) `orchestrator` marked Claude Code only (drives `/run-issue`; a Codex or Gemini host follows it by hand) in both lists (ed3b8996) — `.agent/AGENT_ONBOARDING.md:68`, `.agent/knowledge/skill_workflows.md:53`
- [x] (suggestion) Table 1 `worktree_create.sh` range now 827-847 (d22cd75e) — `docs/design.md:662`
- [x] (suggestion) Table 1's other rows re-derived at the head (77388701): `worktree_remove.sh` 182-212; `merge_pr.sh` 369-414, 857, 992, 1128 and 1441, 2833-2863; `dispatch_phase.sh` 225, 289-340, 515, 664, 752, 784, 923; `_project_registry.sh` 759-774; run-issue `SKILL.md` 45-52, 72-79, 173-180; `review_progress.sh` (checked beside the table) 163-165 and 366-376. Still right, unchanged: `worktree_enter.sh` 146-180, `gh_create_pr.sh` 131-176, `worktree_list.sh` 182, `agent` 63 and 90, `progress_append.sh` 78, 93-94, 107-108 — `docs/design.md:663`

### Checks
- `bash .agent/scripts/check_design_anchors.sh`: exit 0 (no unresolved anchors)
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`
- Every commit made with `SKIP=validate-script-tests`; all other hooks ran and passed. No push.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 11:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent ae4ad584a8fc1d200, resume 1 of 3)

**Branch**: feature/issue-402 at `51b94342`
**Base**: main
**Depth**: Standard (reason: governance files touched: ADR-0001, principles_review_guide.md consequences map, two skills; whole-diff classification, round 2)
**Must-fix**: 0 | **Suggestions**: 5
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

### Findings
- [x] (suggestion) "Claude Code only" for `orchestrator` goes further than the skill does (`session_scope: both`; SKILL.md 41-42 says a Codex or Gemini host follows it by hand, only the dispatching needs Claude Code's Agent tool) and reads as self-contradictory; say "its dispatching needs Claude Code; other hosts follow it by hand" (Claude adversarial, Gemini) — `.agent/AGENT_ONBOARDING.md:68`, `.agent/knowledge/skill_workflows.md:53`
- [x] (suggestion) "Each step is optional" now also covers triage-reviews and merge after the lifecycle line was extended; limit it to the steps the workflow lets an issue skip (Codex) — `.agent/knowledge/skill_workflows.md:17`
- [x] (suggestion) New Decision-register row reads as if `check_design_anchors.sh` enforces one row per ADR; it checks that links resolve and that the row count is at least the ADR count, so name the per-ADR identity check as the reviewer's (Codex) — `.agent/knowledge/principles_review_guide.md:82`
- [x] (suggestion) "reads those from the type rather than naming them": "them" is ambiguous; say "rather than naming a type" — `docs/design.md:560`
- [x] (suggestion) Older than this branch: the `merge_pr.sh` row cites no lines for PR-owner auto-detect (527-573) or the workspace-only gate (1733) (Claude adversarial) — `docs/design.md:664`

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 2 approved; its five suggestions are small wording fixes, cheaper to fix now than to carry to the merge question)
**After**: publish
**Decision**: address

Fix suggestions 1 to 4 of the round-2 review:
- The orchestrator wording: its dispatching needs Claude Code.
- The "Each step is optional" scope.
- The register row's description of check_design_anchors.sh.
- "rather than naming a type".

Suggestion 5 (the merge_pr.sh row cites no lines for two of its behaviours, which predates this branch) is fixed too if it is a re-derivation like the others.

## Implementation
**Status**: complete
**When**: 2026-12-07 11:19 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent ae06ba0a1c9964182, resume 1 of 3)

**Branch**: feature/issue-402 at `68ee503d`
**Addressed**: Local Review (Pre-Push) at `51b94342` (2026-12-07 11:18 -05:00)
**Commits**: 85fdbb05, f3673664, d2431ef8, dd51e62b, 68ee503d

### Actions
- [x] (suggestion) `orchestrator` in both lists now reads "its dispatching needs Claude Code; a Codex or Gemini host follows it by hand", matching its SKILL.md 41-42 (85fdbb05) — `.agent/AGENT_ONBOARDING.md:68`, `.agent/knowledge/skill_workflows.md:53`
- [x] (suggestion) "Each step is optional" limited to "The steps before implementation are optional" (f3673664) — `.agent/knowledge/skill_workflows.md:17`
- [x] (suggestion) Register row: the reviewer checks one row per ADR; `check_design_anchors.sh` only checks the Section links resolve and that anchored rows are at least as many as the ADRs (its lines 650-660), tested by `test_design_anchors.sh` (d2431ef8) — `.agent/knowledge/principles_review_guide.md:82`
- [x] (suggestion) "rather than naming them" now "rather than naming a type" (dd51e62b) — `docs/design.md:560`
- [x] (suggestion) `merge_pr.sh` row adds 524-581 (PR-owner auto-detect over both remotes) and 1733 and 1750 (workspace-only enforcement, the "until #265 settles" note), re-derived at the head; design.md still 1609 lines (68ee503d) — `docs/design.md:664`

### Checks
- `bash .agent/scripts/check_design_anchors.sh`: exit 0 (no unresolved anchors)
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`
- Every commit made with `SKIP=validate-script-tests`; all other hooks ran and passed. No push.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 11:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent ae4ad584a8fc1d200, resume 2 of 3)

**Branch**: feature/issue-402 at `7950844e`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; all five round-2 suggestions fixed and verified

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, 0 must-fix, 0 suggestions)
**After**: publish
**Decision**: publish

Publish Part 1 with a body that says Part of #402.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 11:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #713 at `f4133924`
**Sources**: 1 (Local Review (Pre-Push) @ `7950844e`, covers `f4133924` via bookkeeping; no GitHub reviews or conversation comments)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings. The pre-push review round 3 at `7950844e` approved with none; the five round-2 suggestions were fixed in 85fdbb05, f3673664, d2431ef8, dd51e62b and 68ee503d. No CI checks ran (the workspace's ci_wait is never).

### False positives
None.

## Local Review
**Status**: complete
**When**: 2026-12-07 11:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #713 at `f413392`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 2

### Findings
- [ ] (suggestion) triage-reviews "When to use" reads as if CI must be finished; the skill handles pending or no CI. Say it triages what is in and records CI status — `.agent/knowledge/skill_workflows.md:66`
- [ ] (suggestion) Integration-test procedure says launch_test_template.py "for ROS 2 nodes" while the table limits it to ROS 2 launch tests; align to launch tests — `.claude/skills/test-engineering/SKILL.md:161`

## Integrated Review
**Status**: complete
**When**: 2026-12-07 11:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a257a9514afbe5642, resume 1 of 3)
**Reviews-read**: none

**PR**: #713 at `8d302a24`
**Sources**: 1 (Local Review (codex cold read) @ `f413392`, covers `8d302a24` via bookkeeping; no GitHub reviews or conversation comments)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review @ `f413392` covers `8d302a24` via bookkeeping) The `triage-reviews` row this PR adds says "After the PR's reviews and CI are in", but the skill runs once the review sources are in without waiting for CI and records `pending` or `none` (its SKILL.md 453-456, issue 314). Reword to "After the PR's reviews are in; records CI status as it stands". The finding cited line 66; the row is at line 31 — `.agent/knowledge/skill_workflows.md:31`
- [x] (suggestion, Local Review @ `f413392` covers `8d302a24` via bookkeeping) Integration-test procedure step 1 says `launch_test_template.py` "for ROS 2 nodes"; the table row at line 63 limits it to ROS 2 launch tests. Change to "for ROS 2 launch tests" — `.claude/skills/test-engineering/SKILL.md:161`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two one-line wording fixes. The owner chose to fix a sibling PR's cold-read suggestions before merging, on 2026-12-07, and this follows the same course.)
**After**: findings
**Decision**: address

- skill_workflows.md:31: the triage-reviews row reads "After the PR's reviews are in; records CI status as it stands".
- test-engineering SKILL.md:161: "for ROS 2 launch tests".

## Implementation
**Status**: complete
**When**: 2026-12-07 11:33 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent ae06ba0a1c9964182, resume 2 of 3)

**PR**: #713 at `ba58e286`
**Addressed**: Integrated Review at `8d302a24` (2026-12-07 11:33 -05:00)
**Commits**: d065ccde, ba58e286

### Actions
- [x] (suggestion) `triage-reviews` row now "After the PR's reviews are in; records CI status as it stands" (d065ccde) — `.agent/knowledge/skill_workflows.md:31`
- [x] (suggestion) Integration-test step 1 now says `launch_test_template.py` "for ROS 2 launch tests", matching the table at line 63 (ba58e286) — `.claude/skills/test-engineering/SKILL.md:161`

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 298 passed, 0 failed`
- Every commit made with `SKIP=validate-script-tests`; all other hooks ran and passed. No push.

## Local Review
**Status**: complete
**When**: 2026-12-07 11:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent ae4ad584a8fc1d200, resume 3 of 3)

**PR**: #713 at `87d7abd6`
**Depth**: Standard (reason: fix-round re-review scoped to the fix diff d065ccde..ba58e286 per handoff; no cross-model dispatch, the codex cold read already ran on this PR)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 11:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a257a9514afbe5642, resume 2 of 3)
**Reviews-read**: none

**PR**: #713 at `d63f9b16`
**Sources**: 1 (Local Review @ `87d7abd6`, covers `d63f9b16` via bookkeeping; no GitHub reviews or conversation comments)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings. The fix-round Local Review at `87d7abd6` approved with none. The two cold-read suggestions from `f413392` (now stale, fixed in d065ccde and ba58e286) were checked in the code: `.agent/knowledge/skill_workflows.md:31` reads "After the PR's reviews are in; records CI status as it stands" and `.claude/skills/test-engineering/SKILL.md:161` reads "for ROS 2 launch tests".

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner answered the merge question for PR #713: "Merge (Recommended)".

## Checkpoint
**Status**: complete
**When**: 2026-12-07 11:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (run-issue step 13: plan.md is unchanged since its last review (b5d935b4) and names a part not yet delivered)
**After**: plan
**Decision**: proceed

Part 1 merged as PR #713. The issue was closed by accident: the plan commit's message contained a closing keyword. It was reopened on the owner's word, "Reopen and run part 2". Implement Part 2, the Decision register's Re-examined cells and wording fixes, with its change-log row and check_design_anchors.sh, in a PR whose body says Closes #402.

## Implementation
**Status**: complete
**When**: 2026-12-07 11:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-402 at `fa960117`

Part 2 of the plan (the PR body says Closes #402), one commit, `docs/design.md` only:
- Decision register: all 24 Re-examined cells set to `yes 2026-12-07`. The code claims in the four `superseded in practice` rows were spot-checked and still hold (0002: `worktree_create.sh` 392-404 derives `--type`, the `worktrees/project/` fallback is retired; 0011: `adapter` header lines 39-47; 0013: its writer table line 64; 0014: inline only on `takeover`).
- Wording fixes, no Standing changed, each checked against the ADR file or code: 0001 "superseded, not edited beyond ADR-0008's addenda" (its Status line); 0006 Gemini CLI adapter retired in #661 (no `.agent/instructions/`, no GEMINI.md), Codex and `agy` read AGENTS.md directly, Section now `#instruction-layers`; 0009 repos-manifest installed into the `.venv` by a make target, pinned by `.agent/repos-manifest.version` (Makefile 202-211); 0011 Standing "`--project`, then `--from <dir>`, else the cwd" (`adapter` header); 0017 "scoped by ADR-0022"; 0021 the script also takes the manifest setup options (#503) (`register_session_root.sh` usage lines 12-19).
- Change-log row for the register PR (file is 1610 lines).

Checks: `check_design_anchors.sh` (workspace root): exit 0, no findings; the pre-commit `design-anchors` hook also passed on the commit. Commit made with SKIP=validate-script-tests; every other hook ran. No full pre-commit pass, no suites (none touched). No push.

Not done here (plan step 11, host's): the closing note on #402 (script table to #711, thin adapters done in #661, the Ask First items for the owner).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 11:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-402 at `83c0a8c7`
**Base**: origin/main
**Depth**: Standard (reason: 74 changed lines, Decision register cells)
**Must-fix**: 2 | **Suggestions**: 4
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

### Findings
- [x] (must-fix) 0001 wording: the cell's "accepted ADRs are history, superseded, not edited beyond ADR-0008's addenda" reads as if every accepted ADR is superseded, and the change-log row restates it as "superseded ADRs are not edited"; ADR-0001 says accepted ADRs are superseded rather than edited, and ADR-0008 also allows typo fixes, which are not addenda. Say "superseded rather than edited, beyond what ADR-0008 permits" in both (gemini, adversarial) — `docs/design.md:1324`, `docs/design.md:1556`
- [x] (must-fix) 0011 Standing: "the cwd inside a registered directory, and nothing else" leaves out the root's `worktrees=` folder, wherever it lies, which the dispatcher also resolves (`.agent/scripts/adapter` 233-241); add "or its `worktrees=` folder" (codex) — `docs/design.md:1334`
- [x] (suggestion) Change-log row: say "no Standing value changed" (0011's Standing wording did change) and give 0011's order as `--project`, then `--from <dir>`, else the cwd (gemini, adversarial) — `docs/design.md:1556`
- [x] (suggestion) 0009: the Makefile calls the make-target install a deliberate exception to ADR-0009 tier 1 (Makefile 209-211; no line in requirements.txt). Name it as that exception, preferably in the Standing note the way 0007 does, and say the pin is the default (`REPOS_MANIFEST_SRC` installs an editable checkout) (adversarial, codex) — `docs/design.md:1332`
- [x] (suggestion) 0006 Section: Identity (design.md:1136-1141) is where the file says which CLIs have adapter files and which read AGENTS.md directly, and the #661 change-log rows were filed under it; it fits better than Instruction layers (adversarial) — `docs/design.md:1329`
- [x] (suggestion) 0011: the register_project.sh type-detection gap against ADR-0011, recorded in Part 1, could be noted in the cell so the register agrees with Registry and adapters (gemini) — `docs/design.md:1334`

## Implementation
**Status**: complete
**When**: 2026-12-07 11:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a6f228ce650bbca9a, resume 1 of 3)

**Branch**: feature/issue-402 at `3cf61970`
**Addressed**: Local Review (Pre-Push) at `83c0a8c7` (2026-12-07 11:43 -05:00)
**Commits**: 3cf61970

### Actions
- [x] (must-fix) 0001: cell and change-log row now say accepted ADRs are "superseded rather than edited, beyond what ADR-0008 permits" (ADR-0001 line 30; ADR-0008 permits typo fixes too, line 52) — `docs/design.md:1324`, `docs/design.md:1556`
- [x] (must-fix) 0011 Standing: the cwd resolves "inside a registered root or its `worktrees=` folder" (`.agent/scripts/adapter` 233-241) — `docs/design.md:1334`
- [x] (suggestion) Change-log row says "no Standing value changed, only wording" and gives 0011's order, `--project`, then `--from <dir>`, else the cwd — `docs/design.md:1556`
- [x] (suggestion) 0009 names repos-manifest as the Makefile's deliberate exception to tier 1 (Makefile 209-211), by default at the pinned tag, `REPOS_MANIFEST_SRC=<path>` installing an editable checkout instead (Makefile 71, 232). It went in the Decision cell, not a Standing note: the register's rule admits a note on an `in force` cell only when the owner decided it, and the owner did not decide this one — `docs/design.md:1332`
- [x] (suggestion) 0006 Section is now `[Identity](#identity)`, where design.md 1136-1141 says which CLIs have adapter files — `docs/design.md:1329`
- [x] (suggestion) 0011 Standing notes that `register_project.sh` still chooses a type by detection, a known gap recorded in Registry and adapters (design.md 560-565) — `docs/design.md:1334`

### Checks
- `check_design_anchors.sh`: exit 0, no findings (Identity anchor resolves); the design-anchors hook passed on 3cf61970. File stays 1610 lines.
- All six fixes are in one commit because they all edit the same register table and change-log row. Commits were made with SKIP=validate-script-tests; every other hook ran. No full pass, no suites. No push.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 11:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a9a50c13ebe33b755, resume 1 of 3)
**Verdict**: changes-requested

**Branch**: feature/issue-402 at `881c942c`
**Base**: origin/main
**Depth**: Standard (reason: 74 changed lines, Decision register cells; round 2 re-review of the whole diff)
**Must-fix**: 1 | **Suggestions**: 5
**Round**: 2 | **Ship**: continue — round 2: 1 must-fix include a design/correctness concern (not mechanical)

### Findings
- [x] (must-fix) 0009 stays `in force` while its cell now calls repos-manifest "the Makefile's deliberate exception to tier 1". The register (design.md 1311-1313) allows `in force` only when nothing contradicts the ADR, or with an owner-decided note. ADR-0009 tier 1 says a persistent tool goes in requirements.txt. The only source for "deliberate" is the agent-written Makefile comment (209-211, from #675), and #675's review recorded ADR-0009 only as ".venv, no bare pip". Needs the owner's call: (a) he confirms the make-target install as his decision, cited in the note; (b) the Standing becomes `superseded in practice` (a Standing change, against this PR's "no Standing value changed"); or (c) the cell drops the "exception" claim and keeps only the fact. Also, "tier 1" is undefined in the register (adversarial, gemini) — `docs/design.md:1332`, `docs/design.md:1556`
- [x] (suggestion) 0006 Section: three reviewers prefer Instruction layers (AGENTS.md as the shared, always-loaded file is ADR-0006's core; the plan named it). Identity resolves and covers the adapter files, so this is not untrue. Pick one, or name both, and state the plan deviation in the PR body (gemini, codex, adversarial) — `docs/design.md:1329`
- [x] (suggestion) 0011 Standing reads as one fallback chain. In the adapter, `--project` selects by registered name and errors on an unknown name. Discovery from `--from <dir>` or else the cwd, inside a registered root or its `worktrees=` folder, runs only without `--project`. Split the two paths (codex, gemini) — `docs/design.md:1334`
- [x] (suggestion) Notes on today's state sit unmarked in the Decision column (0006, 0009, 0021). 0004 and 0005 mark theirs "(note, 2026-12)". 0006 now half-contradicts its own first clause. Mark them the same way (adversarial) — `docs/design.md:1329`
- [x] (suggestion) 0009 Section still says `#decision-register` ("no section carries this ADR"), but Registry and adapters (design.md 620-631) now describes the pinned `.venv` install (adversarial) — `docs/design.md:1332`
- [x] (suggestion) 0021: `--manifest-path` and `--manifest-ref` came in #615 (`register_session_root.sh` 24-26; ADR-0021's note cites "#503 part 2 and #615"), so "(#503)" should read "(#503, #615)" (adversarial) — `docs/design.md:1342`

## Implementation
**Status**: complete
**When**: 2026-12-07 12:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a6f228ce650bbca9a, resume 2 of 3)

**Branch**: feature/issue-402 at `7ae48189`
**Addressed**: Local Review (Pre-Push) at `881c942c` (2026-12-07 11:47 -05:00)
**Commits**: 7ae48189

### Actions
- [x] (must-fix) 0009: took option (c), the host's decision, which the owner may veto. The "deliberate exception to tier 1" claim is dropped and the cell states only facts: installed into the `.venv` by `make install-repos-manifest` at the tag pinned in `.agent/repos-manifest.version` (Makefile 70, 245), not listed in `requirements.txt` (grep: no line), `REPOS_MANIFEST_SRC=<path>` installs an editable checkout instead (Makefile 71). Standing stays `in force`, with no "tier 1" wording — `docs/design.md:1332`, `docs/design.md:1556`
- [x] (suggestion) 0006 Section is back to `[Instruction layers](#instruction-layers)`, as the plan named it — `docs/design.md:1329`
- [x] (suggestion) 0011 Standing gives two separate paths: `--project` selects a registered project by name; without it, `--from <dir>`, else the cwd, inside a registered root or its `worktrees=` folder (`adapter` 39-47, 228-241) — `docs/design.md:1334`
- [x] (suggestion) The today's-state notes in 0006, 0009 and 0021 are marked "(note, 2026-12)", as 0004 and 0005 mark theirs — `docs/design.md:1329`, `docs/design.md:1332`, `docs/design.md:1344`
- [x] (suggestion) 0009 Section is now `[Registry and adapters](#registry-and-adapters)`, which describes the pinned `.venv` install (design.md 618-632) — `docs/design.md:1332`
- [x] (suggestion) 0021 cites "(#503, #615)" (`register_session_root.sh` 24-26) — `docs/design.md:1344`

### Checks
- `check_design_anchors.sh`: exit 0, no findings. The design-anchors hook passed on 7ae48189. File stays 1610 lines. The change-log row was rewritten to match every cell.
- Every commit was made with SKIP=validate-script-tests, this entry's included; every other hook ran. No full pass, no suites. No push.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 12:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a9a50c13ebe33b755, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-402 at `d09e59af`
**Base**: origin/main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Cross-model: skipped (round-3 convergence check, per handoff). Checked the fix diff 3c76e8f6..7ae48189 against the round-2 findings. 0009 now states only facts, Standing in force, the host's option (c), open to the owner's veto; Makefile 70-71 and 245 and requirements.txt agree. 0006's Section is Instruction layers. 0011 splits `--project` (by name, `adapter` 209-212) from discovery (228-241). The notes in 0006, 0009 and 0021 are marked "(note, 2026-12)". 0009's Section is Registry and adapters (design.md 630). 0021 cites #503 and #615. The change-log row matches every cell. `check_design_anchors.sh` exits 0, and the file has 1610 lines.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 12:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (pre-push review approved in round 3, 0 findings)
**After**: publish
**Decision**: publish

Publish after PR #712 merges. Both change the end of docs/design.md's change log, so main is merged in first. The 0009 cell was settled by the host as facts only (option c); it is listed for the owner's veto.

## Implementation
**Status**: complete
**When**: 2026-12-07 12:54 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Branch**: feature/issue-402 at 88569b93
**Addressed**: merge of main (PR #712) before publish

One conflict, in the docs/design.md change log: both sides appended a 2026-12-07 row. Kept both, main's #711 Rules row first and this branch's #402 part-2 Decision register row last, and set the part-2 row's line count to the merged file's `wc -l` (1612). Main's rows keep their values. All other files merged cleanly, including main's script-header files and this branch's Decision register edits.

Checks: `check_design_anchors.sh` exit 0, no output; `generate_script_reference.sh --check` exit 0, no output. Merge committed with SKIP=validate-script-tests (other hooks ran or were skipped as not applicable); not pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-07 12:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a9a50c13ebe33b755, resume 3 of 3)
**Verdict**: approved

**Branch**: feature/issue-402 at `da0dc5f6`
**Base**: origin/main
**Depth**: Light (reason: merge resolution of origin/main (PR #712, issue 711), per handoff; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 4 | **Ship**: recommended — no must-fix findings

The merge is 88569b93. I checked its resolution:
- There are no conflict markers.
- The change log keeps both sides' rows: main's #711 Rules row (1611, line 1557) and then this branch's part-2 row last (1612). `wc -l docs/design.md` is 1612.
- Main's #711 row in the Rules table is intact (line 211).
- `git diff origin/main HEAD -- docs/design.md` shows only the 24 register rows and the part-2 change-log row.
- `check_design_anchors.sh` exits 0, and `generate_script_reference.sh --check` exits 0.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 12:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review of the merge with main approved it with 0 findings; this repeats the earlier publish decision, now at the merged head)
**After**: publish
**Decision**: publish

## Local Review
**Status**: complete
**When**: 2026-12-07 13:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #714 at `822b7c0`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 3

Cold read: codex only, the final diff against main; earlier review entries not read. Lead checked the six reworded cells (0001, 0006, 0009, 0011, 0017, 0021) against their ADR files and the code: 0001 (ADR-0001 Status, ADR-0008), 0006 (#661, no `.agent/instructions/`), 0009 (`Makefile` install-repos-manifest, `.agent/repos-manifest.version`, `REPOS_MANIFEST_SRC`, not in requirements.txt), 0011 dispatcher order (`.agent/scripts/adapter` lines 41-43), 0017/0022, 0021 (`register_session_root.sh` header) hold, apart from the items below. Codex's must-fix on 0010 ("installed by default") was judged a false positive: the cell matches ADR-0010, `bootstrap.sh` installs git-bug and `git_bug_setup.sh` skips when it is missing, as the ADR says.

### Findings
- [x] (must-fix) 0011 Standing still says "a project's commands come from its settings file alone"; a `ros2_colcon` project's build and test come from colcon, and `.agent/project_types/ros2_colcon/unused_settings` refuses `build`/`test` (codex) — `docs/design.md:1335`
- [x] (suggestion) 0021 note cites #503 and #615 but `--distro-dirs` came with issue 625 (script header line 27, design.md line 584); cite it here and in the change-log row (codex) — `docs/design.md:1345`
- [x] (suggestion) The `in force` definition admits only an owner-decided note; the new (note, 2026-12) on 0009 records a differing detail the PR leaves to the owner, and 0006's note (Codex and `agy` have no adapter file) differs from "each framework gets a thin adapter file"; get the owner's word or mark them otherwise — `docs/design.md:1330,1333` (deferred: host decision: 0006 is listed beside 0009 in the PR body's Left for the owner; the host edits the body)
- [x] (suggestion) 0006's Section is Instruction layers, but the adapter retirement it notes is described in Identity (lines 1140-1142); consider Identity — `docs/design.md:1330` (deferred: host decision: Section stays Instruction layers, as the plan names it and round 2 settled)

## Implementation
**Status**: complete
**When**: 2026-12-07 12:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a6f228ce650bbca9a, resume 3 of 3)

**PR**: #714 at `0467a6dc`
**Addressed**: Local Review at `822b7c0` (2026-12-07 13:05 -05:00)
**Commits**: 0467a6dc

### Actions
- [x] (must-fix) 0011 Standing: a project's commands come from its settings file alone, except a `ros2_colcon` project's build and test, which come from colcon. Verified: `.agent/project_types/ros2_colcon/unused_settings` refuses `build` and `test` ("colcon owns the build/tests"). The change-log row says so too — `docs/design.md:1335`
- [x] (suggestion) 0021 cites "(#503, #615, #625)" in the cell and the change-log row. Verified: the `register_session_root.sh` header lines 26-27 cite `--distro-dirs` as issue 625 — `docs/design.md:1345`
- [x] (suggestion) Owner-decided note on 0006 and 0009 — `docs/design.md:1330,1333` (deferred: host decision, 0006 is listed beside 0009 in the PR body's "Left for the owner"; the host edits the body)
- [x] (suggestion) 0006 Section — `docs/design.md:1330` (deferred: host decision, the Section stays Instruction layers, as the plan names it and round 2 settled)

### Checks
- `check_design_anchors.sh`: exit 0, no findings. The design-anchors hook passed on 0467a6dc. The change-log row's line count is 1612, matching `wc -l`.
- Every commit was made with SKIP=validate-script-tests, this entry's included; every other hook ran. No full pass, no suites. No push.

## Local Review
**Status**: complete
**When**: 2026-12-07 12:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #714 at `1f670690`
**Depth**: Light (reason: re-review of cold-read fix commit 0467a6dc only, per handoff; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-07 12:59 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #714 at `90f36e5`
**Sources**: 2 (Local Review @ `822b7c0` cold read, closed by 0467a6dc; Local Review @ `1f670690` Light re-review, approved, covers head via bookkeeping)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings. The cold read's must-fix (0011 Standing) and the 0021 citation suggestion were fixed in 0467a6dc and confirmed by the Light re-review.

### Deferred (host decisions, not open)
- (suggestion, Local Review @ `822b7c0`) 0006/0009 notes differ from the in-force definition: listed for the owner in the PR body's "Left for the owner"; the host edits the body.
- (suggestion, Local Review @ `822b7c0`) 0006 Section: stays Instruction layers, as the plan names it and round 2 settled.

### False positives
- (Local Review @ `822b7c0`, codex) 0010 "installed by default" is wrong: the cell matches ADR-0010; `bootstrap.sh` installs git-bug and `git_bug_setup.sh` skips when it is missing.

## Checkpoint
**Status**: complete
**When**: 2026-12-07 13:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner answered "Merge (Recommended)" for PR #714.
