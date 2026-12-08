---
issue: 723
---

# Issue #723 — Design discussion: research and inspiration tracking for the workspace and projects, with a private option

## Issue Review
**Status**: complete
**When**: 2026-12-08 14:38 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #723

### Scope Assessment

**Well-scoped?** Yes. This anchor issue is a design discussion; the change under review is docs only (the `docs/design.md` section "Research and inspiration" with its change-log row, and three Path 4 roadmap lines). The implementation is split into #726 (private-path wording), #728, #729 and #730, each a single-PR size.
**Right repo?** Yes. The workspace repository owns the skills, `docs/design.md` and `docs/roadmap.md`. The project home repository question is in #393, not here.
**Serves**: Light touch on projects and Easy to use (one set of skills for every root) and Trust, control and information (private by the owner's choice) — `docs/design.md#research-and-inspiration`
**Design picture?** Changes `docs/design.md#research-and-inspiration` (new section, Now and Target blocks) — the owner's decisions D1 to D13 are on the issue and the owner approved the text item by item, so recorded as OK; no re-ask.
**Dependencies**: #393 (home repository, D4) for public project records; until it lands a project whose root is not a git repository keeps no public digest, which the Target block says. #728, #729, #730 and #726 implement; #726 and #728 touch `AGENTS.md`, which needs the owner's approval first.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | OK | Section and change-log row are in the same change; the row's line count (1683) matches `wc -l docs/design.md`. |
| Only what's needed | OK | Each Target bullet traces to a decision D1 to D13; new sources are suggested and never added unasked, summaries only on request and at the end of a run. |
| Verify before claiming | Watch | Now-block claims were spot-checked against `.claude/skills/research/SKILL.md` (Scope, Project digest sections exist), `.agent/scripts/sitrep_root.sh` (research digest read), `project_setting.sh` and `.agent/projects.d`. The new section is 67 lines, past the 60-line prompt other long sections note in their change-log rows; this row does not say so. |
| Ask about what matters, and show how much | OK | Two choices (default folder path, private list kept in the private folder) stay marked "Proposed:" in the Target block, so they are not read as owner decisions beyond his approval of the text. |
| Put each thing at the level it applies to | OK | The home repository is left to #393; a root's private folder is named in that root's own setting file. |
| Name the rule before bending it | Watch | The Target changes `AGENTS.md`'s line that the two skills make workspace worktrees only. That is an instruction file (Ask First) and sits in the implementation issues, not in this docs change; keep it out of #725. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0017 (design is the current picture) | Yes | Met: section and change-log row together. |
| 0022 (a part owns its inside) | No | Not a part's design. |
| 0013 (progress timeline) | Yes | This review is persisted as an Issue Review entry. |
| 0011 (project registry) | Touched | Per-project private-folder setting lives in `.agent/projects.d/<name>`; the implementation, #729, should use `project_setting.sh`. |

### Consequences

- The Direction section of `docs/design.md` (row at line 105) describes the roadmap paths; the three new Path 4 lines add checks, but that row's wording on "Paths 1 to 4" tables stays true, so no change is needed.
- When #728 to #730 land, the Now block moves from the Target text in the same change as each, and the "workspace worktrees only" sentences in `AGENTS.md` and the skills change with it, after the owner's approval.
- A public text that draws on a private item (D3) needs the owner's yes; this review names no private source.

### Recommendations

- Add a clause to the change-log row noting the new section is 67 lines, past the 60-line prompt, with the detail in the issues, as earlier rows do; or trim the section.
- Keep the `AGENTS.md` line change out of draft PR #725 and ask the owner in #728 before editing it.
- When #393 lands, revisit the line "until that lands, a project whose root is not a git repository keeps no public digest" and move it to Now or delete it.

### Actions
- [ ] The Target changes `AGENTS.md`'s line that the two skills make workspace worktrees only. That is an instruction file (Ask First) and sits in the implementation issues, not in this docs change; keep it out of #725.
- [ ] Add a clause to the change-log row noting the new section is 67 lines, past the 60-line prompt, with the detail in the issues, as earlier rows do; or trim the section.
- [ ] Keep the `AGENTS.md` line change out of draft PR #725 and ask the owner in #728 before editing it.
- [ ] When #393 lands, revisit the line "until that lands, a project whose root is not a git repository keeps no public digest" and move it to Now or delete it.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the actions keep the scope of the docs change)
**After**: issue-actions
**Decision**: proceed

The plan describes the docs change already on this branch (PR #725), plus: the change-log row says the section is past the 60-line prompt with the detail in the implementation issues; the design's citation of the home repository points at #726, where that decision now lives, not #393; the AGENTS.md line stays out of this pull request (it is #728's, on the owner's approval). Revisiting the "until that lands" line belongs to #726 and #728.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 15:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-723/plan.md` at `02a45ece`

The plan describes the drafted docs change (design section, change-log row, three Path 4 roadmap lines) plus three follow-ups, applied in the same commit: the row notes the section is 67 lines, past the 60-line prompt, with the detail in the implementation issues; the home repository is cited as #726, not #393; the AGENTS.md line stays out of this pull request (#728, on the owner's approval).
