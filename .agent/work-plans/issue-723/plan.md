# Plan: Research and inspiration for every root (design discussion)

## Issue

https://github.com/ (workspace repository) issue 723; draft PR #725 exists.

## Context

Anchor issue for a design discussion. The change is docs only and is drafted on this branch: the "Research and inspiration" section of `docs/design.md` (Now and Target blocks, 67 lines) with its change-log row, and three Path 4 lines in `docs/roadmap.md` citing #728, #729 and #730. The owner approved the text item by item. Implementation is split into #726 (home repository, private-path wording), #728, #729, #730.

## Approach

1. **Keep the approved text** — section and roadmap lines stay as committed; wording changes only where steps 2 and 3 require.
2. **Change-log row** — add the clause that the section is 67 lines, past the 60-line prompt, with the detail in the implementation issues (#726, #728, #729, #730), as earlier rows do. Done in this change.
3. **Home repository citation** — the Now/Target text and the row cite #726, where the decision lives, not #393. Done in this change.
4. **AGENTS.md** — its "workspace worktrees only" line is not touched here (instruction file, Ask First); it belongs to #728 on the owner's approval.
5. **Verify** — row line count (1683) still equals `wc -l docs/design.md`; run pre-commit on the two docs.

## Files to Change

| File | Change |
|------|--------|
| `docs/design.md` | New section, change-log row (with the 60-line clause), #726 citations |
| `docs/roadmap.md` | Three Path 4 lines citing #728, #729, #730 |

## Prior Art

Earlier change-log rows (2026-10-09, 2026-10-21) note long sections past the 60-line prompt and why they stay; this row follows them. Nothing new is built.

## Serves

Light touch on projects, Easy to use, and Trust, control and information: `docs/design.md#research-and-inspiration`.

## Design Picture

This change is the design update: `docs/design.md#research-and-inspiration` (new section) in the same change as the roadmap lines (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Section and row land together; line count matches |
| Verify before claiming | Now-block claims spot-checked against the research skill, `sitrep_root.sh`, `project_setting.sh` |
| Name the rule before bending it | The AGENTS.md change is left to #728 with the owner's approval |
| Ask about what matters | Two choices stay marked "Proposed:" |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0017 | Yes | Design section in the same change |
| 0013 | Yes | Progress entries persisted |
| 0022 | No | Not a part's design |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Section length | Change-log row clause | Yes |
| "Workspace worktrees only" in AGENTS.md and skills | Those files | No, #728 to #730 on approval |
| "Until that lands" line | Move to Now or delete | No, with #726 and #728 |

## Open Questions

- None for this change; the owner's approval of AGENTS.md wording is asked in #728.

## Estimated Scope

Single PR (#725), docs only.
