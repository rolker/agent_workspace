---
issue: 657
---

# Issue #657 — Roadmap: scheduled checks on the owner's machines in Path 3, and a sixth path for the manifest tool

## Issue Review
**Status**: complete
**When**: 2026-12-02 15:09 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #657

### Scope Assessment

**Well-scoped?** Yes. One pull request to the Direction section of `docs/roadmap.md`, plus the consequence edits below; no code. Size of the "five paths" assumption, checked in the tree:
- `.agent/scripts/sitrep_checks.sh` has no path count. It reads `**Path <n>` bold spans and groups rows by them; its only "five" is "five TAB-separated fields" of a row. No script change is needed.
- `.agent/scripts/tests/test_sitrep_checks.sh` (line ~2202 on) holds a frozen copy of the five-path Direction text (f3fe8604) and asserts five paths, "4, 4, 3 and 3 lines", and Path 5 "no lines". It is a fixture, not the live roadmap, so it stays green. If "reads it: six path rows" in Done when is to be a test, it needs a new six-path case or fixture; the issue does not say which.
- `docs/roadmap.md`: "five paths" (line 11), "Five paths run in parallel" (line 19), and the sentence in Path 1 that puts the manifest tool under it (lines 31-33).
- `docs/design.md`: the Direction row (line 105: "holds five paths", "Paths 1 to 4 each have a table", "Path 5 has none yet", "five since #560") and line 110 ("each of five paths (#560)").
- `.claude/skills/sitrep/SKILL.md` line 709 ("so five paths cost one title lookup per issue") is an example count; the other "five" hits are unrelated (five bins, five shown). Worth a one-word fix, not required.

**Right repo?** Yes. Workspace roadmap and design.
**Serves**: Trust, control and information, and Easy to use — `docs/design.md#the-design` (Direction row). Matches the issue's own Serves line.
**Design picture?** Changes the Direction row of `docs/design.md#the-design` (path count, which paths have tables). The owner's decisions are recorded in the issue, so this is a consequence edit and not a new question.
**Dependencies**: #644 (background-check runner) is open. The two new Path 3 lines describe work it enables, so they will be unchecked until something checks them. #550 is closed. The manifest part is tracked under #267.

**Quotes against the issue's asks.** R1: both quotes, the #550 quote and "starting with daily" are given in the issue, so Path 3's paragraph can be built from them. R7: the Path 6 paragraph is the one quote, and the Path 1 sentence is covered by "from the workspace point of view, it's ready to support project11...". Gaps that would need his words or his yes:
- The two Path 3 table lines and the two Path 6 lines are the issue's wording, not his. That is normal for table lines (Direction table lines are not goal text) but the PR should say so.
- "Goal text with the smallest edit": the issue paraphrases the #550 quote ("Issue #550 was, in his words, ..."). The implementer must quote it exactly, and the quotes are as relayed here, not re-verified against the discussion.
- The Open points are not pulled in by Done when: Path 5 orchestration words, the "known failing check" line, what a failed run does beyond the sit-rep, and the Change log table are all absent from it. One edge: the Path 3 line "a failed run shows in the sit-rep" must not grow into "opens an issue" or "holds merges" (open point 3).

**A real gap in "Done when".** The Path 6 line "the tool's own roadmap lines are true" has no check kind in the grammar (`file-exists`, `file-contains`, `adr-status`, `gh-issue`, four fixed scripts). The sit-rep's next step per path is the first line whose result is not true, so a Path 6 with empty checks reports its first line as `unchecked` and not "the manifest tool's next step". The part's own next step is already reported separately through the `Sub-roadmap` pointer table. Either give the line a check (for example `gh-issue 267 closed`, if that matches the intent) or reword "Done when" to say Path 6 shows its lines as unchecked while the part row carries the tool's next step. Same for the second line ("lives in its own repository"), which has no issue.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Watch | `docs/design.md` lines 105 and 110 state the path count and which paths have tables; update them in the same PR (ADR-0017). |
| A change includes its consequences | Action needed | Name the consequence edits in the PR scope: `docs/design.md` Direction row and line 110, the roadmap's "five" in two places, the sit-rep skill's line 709 example, and a test case for six paths (the existing five-path fixture stays frozen). |
| Verify before claiming | Action needed | Give Path 6's first line a check the grammar supports, or change Done when, so "the sit-rep shows Path 6 with the manifest tool's next step" can be true and is verified by running `sitrep_checks.sh` on the edited roadmap. |
| Ask about what matters, and show how much | OK | The open points are kept out and marked as needing his yes. |
| Test what breaks | Watch | Run `test_sitrep_checks.sh` and `check_design_anchors.sh` after the edit. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0017 design document is the current picture | Yes | Direction row update, see above. |
| ADR-0022 a part owns its inside | Yes, lightly | Path 6 points at the manifest part's roadmap; its detail stays there. |
| ADR-0013 progress.md vocabulary | No | |

### Consequences

- `docs/design.md` Direction row (line 105) and line 110.
- `docs/roadmap.md` lines 11, 19 and the Path 1 manifest sentence.
- `.claude/skills/sitrep/SKILL.md` line 709 (example count).
- A new six-path test case in `.agent/scripts/tests/test_sitrep_checks.sh`.

### Recommendations

- Decide Path 6's checks before planning: use `gh-issue 267 closed` or another supported check, or reword Done when to accept unchecked lines with the part row carrying the next step.
- Quote the #550 and "starting with daily" words exactly in Path 3's paragraph; word the two new Path 3 lines so they promise no more than "runs on a schedule and a failed run shows in the sit-rep".
- Update `docs/design.md` lines 105 and 110 and the sit-rep skill's line 709 example in the same PR, and add a six-path test case beside the frozen five-path fixture.

### Actions
- [ ] Name the consequence edits in the PR scope: `docs/design.md` Direction row and line 110, the roadmap's "five" in two places, the sit-rep skill's line 709 example, and a test case for six paths (the existing five-path fixture stays frozen).
- [ ] Give Path 6's first line a check the grammar supports, or change Done when, so "the sit-rep shows Path 6 with the manifest tool's next step" can be true and is verified by running `sitrep_checks.sh` on the edited roadmap.
- [ ] Decide Path 6's checks before planning: use `gh-issue 267 closed` or another supported check, or reword Done when to accept unchecked lines with the part row carrying the next step.
- [ ] Quote the #550 and "starting with daily" words exactly in Path 3's paragraph; word the two new Path 3 lines so they promise no more than "runs on a schedule and a failed run shows in the sit-rep".
- [ ] Update `docs/design.md` lines 105 and 110 and the sit-rep skill's line 709 example in the same PR, and add a six-path test case beside the frozen five-path fixture.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 15:08 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions are directions for the plan; none changes what the issue asks for)
**After**: issue-actions
**Decision**: proceed

The Issue Review left five open actions, all about how the roadmap edit is carried out. They go to the plan as directions. The owner asked this session to drive the issue on 2026-12-02 ("can you also orchestrate 657").

### Decisions made (owner may veto)
- Path 6's two lines get no check for now, because the Direction grammar has no check kind for "the tool's own roadmap lines are true" or "lives in its own repository", and no issue stands behind either. The sit-rep then shows them as unchecked, and the manifest tool's next step keeps coming from the sub-roadmap pointer table, as today. "Done when" is read accordingly: Path 6 appears as a path row, and the tool's next step is the one the part row already reports — undoing it: add a check to either line when one exists.
- The two new Path 3 lines promise no more than the issue says: the suite runs on a schedule on a machine of the owner's as a background check, and a failed run shows in the sit-rep. Nothing about opening an issue or holding merges — undoing it: none needed.
- The issue's "Open points" are not touched: no Path 5 text, no Path 3 line about known failing checks, nothing on the Change log table.
- The same pull request updates the places that say five: the roadmap's two sentences, the Direction row and the #560 sentence of docs/design.md, the example in the sit-rep skill, and a six-path test case beside the frozen five-path fixture.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 15:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-657/plan.md` at `e2b0b4e4`

Documentation change in one PR: the roadmap's Path 3 paragraph and two new Path 3 lines, a Path 6 paragraph with two unchecked lines, and the "five" sentences (roadmap, design.md with a Change log row, sit-rep skill example), plus a six-path test case beside the frozen fixture. The plan gives each sentence's exact text beside his quote for him to veto.
