# Plan: Roadmap: scheduled checks on the owner's machines in Path 3, and a sixth path for the manifest tool

## Issue

https://github.com/rolker/agent_workspace/issues/657

## Context

The Direction section of `docs/roadmap.md` has five paths. The owner agreed on 2026-12-02 to two changes (issue #657): Path 3 says where checking goes once GitHub's CI is a nice-to-have, and the manifest tool becomes Path 6. Documentation plus one test case; no script change (`sitrep_checks.sh` has no path count, checked in the issue review). The checkpoint after the issue review fixed four host decisions this plan follows: Path 6's two lines get no check for now (so "Done when" is read as: Path 6 appears as a path row and the tool's next step still comes from the sub-roadmap pointer table); the two new Path 3 lines promise only a scheduled run and a failed run showing in the sit-rep; the issue's "Open points" are not touched; one pull request updates every place that says five.

## Approach

### 1. Roadmap text (`docs/roadmap.md`), for the owner to veto before it is written

Rule: his words are in double quotes and copied exactly from the issue's quotes (as relayed there, not re-verified against the discussion; his own spelling "it's" is kept). Everything outside quotes is the issue's or mine, and is marked.

**1a. Opening (line 11)**: "five paths" becomes "six paths". Mine; follows his decision to add a path.

**1b. Paths paragraph (line 19)**: "Five paths run in parallel." becomes "Six paths run in parallel." Mine. His existing quotes there stay.

**1c. Path 1 (lines 31-33)**: the sentence "The manifest tool and the workspace's manifest support have roadmaps of their own, in the pointer table at the end of this section." becomes "The workspace's manifest support has a roadmap of its own, in the pointer table at the end of this section." Mine: a deletion of the tool, nothing added. Behind it, his words of 2026-12-02: "from the workspace point of view, it's ready to support project11 as agents are now working together in multiple distros." Not inserted (the issue says Path 1 "loses the sentence", it does not ask for the quote); veto point: add it to Path 1's paragraph as `In the owner's words (2026-12-02): "..."` if he wants it there.

**1d. Path 3 paragraph (after "...while agents are working\".")**: append, in this order:

> In the owner's words (2026-12-02): "my goal is to make github ci a nice-to-have, but not a critical part of our pipeline", and "We could run our own CI there on a schedule and use that as a guard for some of the problems that slip by." Issue #550 was, in his words, "the quick fix to speed up the dev cycle without putting in place the replacement". The replacement is scheduled runs on a machine of his, through the background-check runner (#644), "starting with daily". On projects, in his words: "Project11 is a good example of a complex system to test using tests and CI."

His words: the four quoted spans. Mine or the issue's: "In the owner's words (2026-12-02):", "Issue #550 was, in his words,", "The replacement is scheduled runs on a machine of his, through the background-check runner (#644),", "On projects, in his words:". The issue wrote "a machine of his own"; "of his" is the shorter form of the same words. Two things to confirm with him: "there" in his second quote has no antecedent once cut from its sentence (kept because the issue quotes it so), and "starting with daily" is relayed by the issue as his phrase, not a full sentence of his. The Project11 quote sits in the paragraph and not in the table line (existing table cells carry no quotes; paragraphs carry them with dates).

**1e. Path 3 table**: after "Defects found after a merge are counted...", add two rows, check cell empty, the same form as the existing no-check rows (`| text | |`):

```
| The workspace's own test suite runs on a schedule on a machine of the owner's, as a background check, and a failed run shows in the sit-rep | |
| A project's tests run the same way; project11 is the first | |
```

Both lines are the issue's wording, not his. Nothing about opening an issue or holding merges (open point 3). No check: no check kind says "a scheduled run exists", and #644 is the runner that would give one; add a check to either when one exists.

**1f. Path 6 paragraph and table**: insert after Path 5's paragraph and before `**Across the paths.**`, so Path 6 sits in number order and the Across table stays last:

```
**Path 6, the manifest tool.** In the owner's words (2026-12-02): "The one
thing I do want to track as a path is the repos-manifest completion and
finally spinning it out in it's own repo." Its detail is in the tool's own
roadmap, in the pointer table at the end of this section.

| Line | Check |
|------|-------|
| The manifest tool's own roadmap lines are true | |
| The manifest tool lives in its own repository and installs as a package | |
```

His words: the one quoted sentence. Mine or the issue's: the heading `Path 6, the manifest tool` (the issue's name), the dating clause, the "Its detail..." sentence (the issue: "The detail stays in the tool's own roadmap, which the pointer table already names"), and both lines (the issue's wording; the second is also a line of `tools/repos-manifest/docs/roadmap.md`, last subline). No checks, per the host decision; the sit-rep shows both as `unchecked`.

**1g. Pointer-table sentence (lines 177-179)**: "Both belong to Path 1." becomes "The manifest tool belongs to Path 6 and the workspace's manifest support to Path 1." Mine; found beyond the issue's list, it would be false after 1c.

### 2. Other edits

- `docs/design.md` line 105 (Direction row): "holds five paths" to "holds six paths"; "Paths 1 to 4 each have a table" to "Paths 1 to 4 and 6 each have a table"; "Path 5 has none yet" stays; "five since #560" to "six since #657 (five from #560)".
- `docs/design.md` line 110: "each of five paths (#560)" to "each of six paths (#560, #657)".
- `docs/design.md` Change log (ADR-0017, "one row per change", appended at the end of the table, line 1368 region): `| 2026-12-02 | Documentation layers | The Direction row follows the roadmap: six paths, the manifest tool as Path 6 with a line table of its own and no checks yet, Paths 1 to 4 and 6 with a table | #657 | 1467 |` (line count is the file after the change: 1466 now plus the one row; recount with `wc -l` before writing, since the row itself is the only added line).
- `.claude/skills/sitrep/SKILL.md` line 709: "so five paths cost" to "so six paths cost" (an example count; no step reads a path count).
- `.agent/scripts/tests/test_sitrep_checks.sh`: add one case after the frozen five-path case (before `TEST: usage`, about line 2402), named "a sixth path with no checks": a small synthetic roadmap built with `printf` as in the "two paths" case (line ~2043), six path paragraphs plus an Across table, Path 3 with five lines (two with empty checks), Path 5 with no table, Path 6 with two empty-check lines. Asserts: six `path` rows plus Across in order; Path 6 row `true lines`; its two line rows `unchecked`/`none`; `--summary-from` shows `P6 0/2`; `--next-steps-from` gives Path 6 `its first line, unchecked`. Do not edit the frozen five-path fixture. No new file, so no exec-bit step.
- Checked and needing no edit: `.agent/scripts/sitrep_checks.sh` (no count; its "five" is five TAB fields), `.agent/scripts/sitrep_root.sh`, `.claude/skills/orchestrator/SKILL.md`, `.agent/knowledge/host_standing_rules.md` (no hits for five paths, Path 5, or a path count), the sit-rep skill's other "five" hits (bins, items shown; unrelated), the roadmap's status table row 4 (names #267, not a path).

## Verification (the implementer runs these)

Before the edit, `.agent/scripts/sitrep_checks.sh --no-follow` prints 6 `path` rows (Paths 1 to 5 and Across), 15 `line` rows, 11 `deferral` rows and 0 `format` rows. Path rows read `path<TAB>Path 2, modular workflows<TAB>true<TAB>lines<TAB>date`; Path 5 reads `unchecked<TAB>no lines (no design yet)`; a line with an empty check reads `unchecked<TAB>none`.

After the edit, `.agent/scripts/sitrep_checks.sh --no-follow | cut -f1 | sort | uniq -c` must give: `path` 7 (Paths 1 to 6 and Across), `line` 19 (15 + 2 in Path 3 + 2 in Path 6), `deferral` 11, no `format` row (`grep -c '^format'` is 0); the Path 6 row reads `Path 6, the manifest tool<TAB>true<TAB>lines`, its two line rows `unchecked<TAB>none`; the two new Path 3 rows are listed, `unchecked`; Path 5 still `no lines (no design yet)`. Then `bash .agent/scripts/tests/test_sitrep_checks.sh`, `.agent/scripts/check_design_anchors.sh`, and `pre-commit run --files` on the changed files (the full suite pass is left to CI).

## Files to Change

| File | Change |
|------|--------|
| `docs/roadmap.md` | 1a to 1g above |
| `docs/design.md` | Direction row, line 110, one Change log row |
| `.claude/skills/sitrep/SKILL.md` | line 709, "five" to "six" |
| `.agent/scripts/tests/test_sitrep_checks.sh` | one six-path case beside the frozen fixture |

## Prior Art

Nothing new is built. The edits copy the form already in the Direction section: a path's paragraph quotes him with a date (`In the owner's words (2026-11-23): "..."`), a path's lines sit in a `| Line | Check |` table, a line with no check has an empty second cell, and the Path 5 and Path 4 paragraphs show goal text kept to his quotes plus short connecting sentences. The test case follows the "two paths" case in section 16 of the same test file.

## Serves

Goals "Trust, control and information" and "Easy to use" (`README.md`, `## Workspace goals`); design section `docs/design.md#documentation-layers` (the Direction row).

## Design Picture

Changes the picture lightly: the Direction row of `docs/design.md#documentation-layers` states the path count and which paths have tables, so it and the "five paths (#560)" sentence change in this PR (ADR-0017). The manifest part's own design (`tools/repos-manifest/docs/design.md`) is untouched (ADR-0022: the tool owns its inside; the root changes only where the path structure crosses it).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | design.md row, sentence and Change log row in the same PR |
| A change includes its consequences | every "five" located by grep and listed; the pointer-table "Path 1" sentence found beyond the issue's list |
| Verify before claiming | verification compares `sitrep_checks.sh` output before and after, with expected counts |
| Ask about what matters | exact wording and its source are shown above for his veto; open points stay out |
| Test what breaks | a six-path test case; the five-path fixture stays frozen |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 design document is the current picture | Yes | Direction row, line 110 and a Change log row |
| ADR-0022 a part owns its inside | Lightly | Path 6 points at the tool's roadmap and holds no detail |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Path count in the roadmap | design.md lines 105, 110; sit-rep skill line 709; roadmap line 177-179 | Yes |
| Path structure | a six-path test case | Yes |
| design.md | Change log row | Yes |

## Open Questions

- Wording veto points in 1c (add his project11 quote to Path 1 or not), 1d (the dangling "there", where the Project11 quote sits) and 1f (the heading name).
- Path 6 lines carry no check, so "Done when"'s second bullet is met by the part row (the tool's next step comes from the pointer table), not by Path 6's own next-step line.

## Estimated Scope

Single PR, documentation plus one test case.
