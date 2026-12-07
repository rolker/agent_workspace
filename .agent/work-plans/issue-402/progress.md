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
