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

## Plan Review
**Status**: complete
**When**: 2026-12-02 15:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #657 — Roadmap: scheduled checks on the owner's machines in Path 3, and a sixth path for the manifest tool
**Plan**: `.agent/work-plans/issue-657/plan.md` at `e2b0b4e4`
**Branch**: `feature/issue-657`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: roadmap Direction text, three consequence edits, one test case. |
| Issue alignment | Good | Every quoted span in 1c, 1d and 1f matches the issue's text character for character (including "it's own repo"). The two Path 3 lines promise only a scheduled run and a failed run in the sit-rep; none of the four Open points is pulled in. Path 6's unchecked lines follow the Checkpoint's host decision. Serves: Goals "Trust, control and information" and "Easy to use" (`README.md`, `## Workspace goals`); design section `docs/design.md#documentation-layers` (the Direction row). Both goal headings and the anchor exist. |
| File targeting | Needs work | Misses `.agent/scripts/tests/test_skill_paths.sh`, which reads the live roadmap and requires Path paragraphs to be exactly [1..5] (finding 1). |
| Consequences | Needs work | Same miss. The pointer-table sentence (1g) is a real find beyond the issue's list. A repo-wide search for path counts and the manifest tool's place under Path 1 found nothing else: `docs/design.md` 105 and 110, the sit-rep skill line 709, `test_skill_paths.sh` (lines 7, 1215-1272), roadmap lines 11, 19, 31-34, 177-180; `docs/design.md:1367` is a dated Change log row (history, stays). |
| Principle alignment | Good | Test what breaks, Keep one current design and Verify before claiming are each addressed; the verification counts are right (checked, below). |
| ADR compliance | Good | ADR-0017 (Direction row, line 110, Change log row); ADR-0022 (Path 6 points at the part's roadmap and holds no detail). |
| ROS conventions | N/A | Workspace plan. |

Checked by applying 1d-1f to a scratch copy and running `sitrep_checks.sh --roadmap <copy> --no-follow`: 7 path, 19 line, 11 deferral rows, no format row; `Path 6, the manifest tool  true  lines`, both its lines `unchecked  none`; `--summary-from` gives `... P5 none P6 0/2 across 1/1`; `--next-steps-from` gives `Path 6, the manifest tool  The manifest tool's own roadmap lines are true  unchecked`. A path whose every line is unchecked reads sensibly (its first line as the next step, as Path 3's and Path 4's unchecked lines already do), and the part row still reports the tool's next step separately.

### Findings

1. **[Consequences] must-fix** — `.agent/scripts/tests/test_skill_paths.sh` lines 1215-1272 read `$WS_ROOT/docs/roadmap.md` and fail unless the Path paragraphs are exactly `[1, 2, 3, 4, 5]`. Run against the edited copy it prints "Path paragraphs in ## Direction are [1, 2, 3, 4, 5, 6], not Path 1 to Path 5 in order". Add it to Files to Change: the expected list becomes `[1, 2, 3, 4, 5, 6]`, the comment (lines 1215-1216), the fail and pass messages ("Path 1 to Path 6"), and the header comment line 7 ("five Paths"), citing #657 beside #560. Add the test to the plan's Verification commands, since the full suite is otherwise left to CI and this would first fail there.
2. **[File targeting] suggestion** — The Change log table ends at line 1412 (last row #652, 2026-12-02), not the "line 1368 region"; the plan's "appended at the end of the table" is right, only the line hint is stale. `wc -l` is 1466 now; the row makes 1467 only if line 110 is not rewrapped, so the recount the plan already asks for stands. `origin/main` had nothing past this branch's base at review time.
3. **[Issue alignment] suggestion** — 1d writes "a machine of his" where the issue says "a machine of his own". This is connecting text, not his quote, but the smallest edit keeps the issue's words; there is no reason to drop "own".
4. **[File targeting] suggestion** — 1g's line range is 177-180, not 177-179 ("Path 1." is on line 180).

### Wording points that are the owner's (not findings)

- 1c: whether his "from the workspace point of view, it's ready to support project11..." goes into Path 1's paragraph.
- 1d: the bare "there" in "We could run our own CI there"; "starting with daily" relayed as a fragment; the Project11 quote moved from the table line (where the issue put it) into the paragraph.
- 1f: the heading "Path 6, the manifest tool" and the "Its detail is in the tool's own roadmap..." sentence.
- Path 1 keeps "and it drives the manifest format" after the manifest tool leaves it; whether that clause stays under Path 1.

### Summary

The roadmap text is faithful to the issue's quotes, adds nothing beyond them, stays out of the Open points, and the edited Direction section reads correctly through `sitrep_checks.sh`. One consequence is missing: `test_skill_paths.sh` pins the live roadmap to five Path paragraphs and fails as soon as Path 6 is added. With that file added, the plan is ready.

### Recommended Actions

- [ ] Add `.agent/scripts/tests/test_skill_paths.sh` to Files to Change: expected Paths `[1..6]`, its comment, header line 7 and pass/fail messages; run it in Verification.
- [ ] Keep "a machine of his own" in 1d as the issue wrote it.
- [ ] Correct the Change log line hint (end of table, about line 1412) and the 1g range (177-180).

## Checkpoint
**Status**: complete
**When**: 2026-12-02 15:13 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's one must-fix is a file missing from the plan's list, with the exact edit given; it goes to the implementer as a requirement)
**After**: plan
**Decision**: proceed

The Plan Review at e2b0b4e4 is needs-work with one must-fix and three suggestions, all mechanical, and it confirmed the plan's quotes match the issue exactly, that no open point is pulled in, and that the edited roadmap reads as expected (7 path rows, 19 lines, no format row). They are requirements of the implement pass, not a reason for a second plan round on a documentation change:

- must-fix: `.agent/scripts/tests/test_skill_paths.sh` (about lines 1215-1272, and the header comment near line 7) expects the Path paragraphs to be exactly 1 to 5; it becomes 1 to 6, with its comment and messages, and the suite is run.
- the Change log row goes at the end of the table, with the file's line count recounted when it is written.
- step 1d's connecting text says "a machine of his own", as the issue does.
- step 1g's range is roadmap lines 177-180.

### Decisions made (owner may veto)
Wording choices in the owner's goal text, each kept as the plan has it and shown to him with the quote: Path 1 only loses the sentence that places the manifest tool under it, and his "from the workspace point of view, it's ready to support project11..." is not added there; the Path 3 paragraph carries his four quoted spans as the issue relays them, with "Project11 is a good example of a complex system to test using tests and CI." in the paragraph and not in the table line; the new heading is "Path 6, the manifest tool". Undoing any of them is an edit of one sentence.

## Implementation
**Status**: complete
**When**: 2026-12-02 15:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-657 at `7a5db0cb`

- `docs/roadmap.md`: "six paths" in the opening and the Paths paragraph; Path 1 loses the sentence placing the manifest tool under it; Path 3's paragraph gains the owner's four quoted spans (2026-12-02) with the plan's connecting text ("a machine of his own"), and its table two unchecked lines; a Path 6 paragraph ("Path 6, the manifest tool") with two unchecked lines, after Path 5 and before Across; the pointer-table sentence (lines 177-180) says the manifest tool belongs to Path 6 and the manifest support to Path 1.
- `docs/design.md`: Direction row (six paths, Paths 1 to 4 and 6 with a table, "six since #657 (five from #560)"), line 110 ("six paths (#560, #657)"), and a Change log row at the end of the table (line count 1467, recounted with `wc -l`).
- `.claude/skills/sitrep/SKILL.md`: the example count "six paths".
- `.agent/scripts/tests/test_skill_paths.sh`: expected Paths 1 to 6, header comment, section comment and pass/fail messages, citing #657.
- `.agent/scripts/tests/test_sitrep_checks.sh`: a new case "a sixth path with no checks (#657)" after the frozen five-path fixture, which is unchanged.

Verification: `sitrep_checks.sh --no-follow` before the edit gave 6 path, 15 line, 11 deferral rows; after it, 7 path, 19 line, 11 deferral rows and 0 format rows; `Path 6, the manifest tool  true  lines`, both its lines `unchecked  none`, both new Path 3 lines `unchecked  none`, Path 5 `no lines (no design yet)`. `--summary-from`: `lines 5/19 deferrals 3/11 paths P1 2/4 P2 0/4 P3 1/5 P4 1/3 P5 none P6 0/2 across 1/1`. `--next-steps-from`: `Path 6, the manifest tool  The manifest tool's own roadmap lines are true  unchecked`.

Suites: `test_sitrep_checks.sh`: 309 passed, 0 failed. `test_skill_paths.sh`: 292 passed, 0 failed. `check_design_anchors.sh`: exit 0, no output. Commit hooks ran with `SKIP=validate-script-tests`; the full pre-commit pass was not run (left to the host).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-03 08:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-657 at `a0a292c5`
**Base**: main
**Depth**: Deep (reason: 380 changed lines with the work-plan files; 62 lines in 5 files without them, Standard; same specialists either way)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Checked: every quoted span in Path 3 and Path 6 matches issue 657 word for word ("it's own repo" kept); no Open point pulled in; `sitrep_checks.sh --no-follow` gives 7 path, 19 line, 11 deferral rows and no format row; summary `... P5 none P6 0/2 across 1/1`; `test_sitrep_checks.sh` 309 passed 0 failed, `test_skill_paths.sh` 292 passed 0 failed, `check_design_anchors.sh` exit 0; no remaining "five paths" or manifest-tool-under-Path-1 statement outside historical Change log rows and the frozen #560 fixture; Change log row matches the convention and `wc -l` (1467). The new test case relies on the parser's `^Path [0-9]+` paragraph grammar (`sitrep_checks.sh:1087`) and fails if Path 6 is not read as a path; the parser has no path count, so it passes on main's script too (a regression guard). Reviewers: Claude adversarial, gemini and codex all completed. Checkpoint host decisions (Path 1 loses only a sentence, the Path 6 heading, the Project11 quote in the paragraph, no checks on Path 6) were not counted as findings.

### Findings
- [ ] (suggestion) The Direction row says each table has "a check per line"; Path 6's (and two of Path 3's) check cells are empty, read as `unchecked` (codex, gemini, Claude) — `docs/design.md:105`
- [ ] (suggestion) With no `(#N)` or check on Path 6's lines, manifest-tool work is marked by the tool's sub-roadmap, not Path 6, and the sit-rep's next step for Path 6 is the placeholder line; say in the PR description that the "Done when" item about Path 6's next step is met through the part row (gemini, Claude) — `docs/roadmap.md:121`

## Checkpoint
**Status**: complete
**When**: 2026-12-03 08:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 1 approved with no must-fix and the full pass passed; publish is in the host's table)
**After**: publish
**Decision**: publish

Full pass: passed on 5c2dde5683af5a80ec67513879bab410faa8c21e, main 66735fa4fe2c4b277d432079e4d13c731545175e not merged in

Round 1 of the pre-push review approved with two suggestions, which stay open for triage: the Direction row of docs/design.md says each table has "a check per line", untrue for lines with an empty check cell (all three readers raised it); and the pull request says plainly that Path 6's next step still comes from the manifest tool's own roadmap row. The owner was shown the Direction text before it was written (2026-12-02) and has the wording points to veto in the pull request.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 08:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #660 at `d3b49f9`
**Sources**: 2 (Local Review (Pre-Push) @ `a0a292c` (covers `d3b49f9` via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `a0a292c`, covers head via bookkeeping) The Direction row says Paths 1 to 4 and 6 have a table "with a check per line"; that is untrue for every empty Check cell (Path 2: two, Path 3: three, Path 6: both lines), which `sitrep_checks.sh` reads as unchecked. The phrase predates this PR (main already had empty cells) but this PR rewrites the sentence and widens it to Path 6, so fix it here. Mechanical; accurate wording: "Paths 1 to 4 and 6 each have a table of the lines that must be true on that path, each line with a check, or an empty Check cell, read as unchecked, where no check exists yet (the acceptance case is the test of Path 1)" — `docs/design.md`
- [x] (suggestion, Local Review (Pre-Push) @ `a0a292c`, covers head via bookkeeping) The PR should say Path 6's next step comes from the tool's sub-roadmap row. Addressed: the PR body's "Done when, as read" bullet says Path 6's two lines show as unchecked, its own next step is its first line, and "The manifest tool's real next step keeps coming from its sub-roadmap row in the pointer table, as today." No change needed — `docs/roadmap.md`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 08:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one open finding, a mechanical correction to a design-document sentence; the host may send findings back for fixes)
**After**: findings
**Decision**: address

The Integrated Review for pull request 660 left one open finding: docs/design.md's Direction row says each path table has "a check per line", untrue for empty Check cells, which the sit-rep reads as unchecked. This pull request rewrites that sentence, so it is corrected here, with the wording the triage gives.

## Implementation
**Status**: complete
**When**: 2026-12-03 08:33 -05:00
**By**: claude-code (claude-sonnet-5-5)

**PR**: #660 at `a330d5c8`
**Addressed**: Integrated Review at `d3b49f9` (2026-12-03 08:28 -05:00)
**Commits**: a330d5c8

### Actions
- [x] Direction row said Paths 1 to 4 and 6 have a table "with a check per line"; now "each line with a check, or an empty Check cell, read as unchecked, where no check exists yet" — `docs/design.md:105`

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 292 passed, 0 failed`
- `.agent/scripts/check_design_anchors.sh`: no output, exit 0
- `docs/design.md` stays 1467 lines, so the #657 Change log row's count is unchanged. Full pre-commit pass left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 08:30 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #660 at `6a34ef4f`
**Depth**: Light (reason: fix-round re-review of one sentence in docs/design.md; scoped to the fix diff per handoff, no cross-model dispatch)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM. The new Direction-row wording ("each line with a check, or an empty Check cell, read as unchecked, where no check exists yet") matches docs/roadmap.md (Path tables with empty Check cells) and sitrep_checks.sh (empty cell prints check `none`, result unchecked); it reads correctly in its row; docs/design.md is 1467 lines, matching the #657 Change log row.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 08:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a2a5f960c80f1f229, resume 1 of 3)
**Reviews-read**: none

**PR**: #660 at `ff16ab3`
**Sources**: 2 (Local Review @ `6a34ef4` (covers `ff16ab3` via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, carried from Integrated Review @ `d3b49f9`) The Direction row's "with a check per line" was untrue for empty Check cells. Fixed in a330d5c8: the row now reads "each line with a check, or an empty Check cell, read as unchecked, where no check exists yet", verified in `docs/design.md` and confirmed by the PR-mode Local Review @ `6a34ef4` (approved, no findings, Light tier) — `docs/design.md`

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-03 08:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #660 at `ee528a21`
**Depth**: Standard (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 1

### Findings
- [ ] (suggestion) Path 3 fixture has three empty Check cells (C2, C4, C5); the `P3 1/5` summary and first-next-step assertions would still pass if C4 or C5 turned false. Assert each empty cell's `unchecked`/`none` row, or use fewer empty cells (Codex) — `.agent/scripts/tests/test_sitrep_checks.sh:2406`

## Integrated Review
**Status**: complete
**When**: 2026-12-03 08:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a2a5f960c80f1f229, resume 2 of 3)
**Reviews-read**: none

**PR**: #660 at `31dfe86`
**Sources**: 2 (Local Review (Codex cold read) @ `ee528a2` (covers `31dfe86` via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, fix before merge, Local Review @ `ee528a2`, covers head via bookkeeping) The new six-path test asserts only F1/F2's rows; Path 3's empty cells C4 and C5 are unasserted, and the `P3 1/5` summary counts only true lines, so C4 or C5 reading `false` would pass. F1/F2 catch a blanket empty-cell regression, but not one that depends on the row before: C4 is the only empty cell right after a `false` row (C3), so a reader that carried the previous row's result into an empty cell would turn C4 false undetected. The test is new in this PR and the fix is one assertion beside the F1/F2 one: `awk -F'\t' '$1 == "line" && ($2 == "C2" || $2 == "C4" || $2 == "C5") { print $2 "\t" $3 "\t" $4 }'` equal to `C2\tunchecked\tnone\nC4\tunchecked\tnone\nC5\tunchecked\tnone` — `.agent/scripts/tests/test_sitrep_checks.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 08:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one open finding, a missing assertion in a test this pull request adds; the host may send findings back for fixes)
**After**: findings
**Decision**: address

The Integrated Review after the cold read left one open finding: the new six-path case in `test_sitrep_checks.sh` (about line 2406) does not assert Path 3's empty-cell rows C2, C4 and C5, so a bug turning one of them false would pass. The fix pass adds that assertion.

Before it, main (66735fa4, after #652 part 2, pull request 658) was merged into the branch by the host as 75220de9, on the owner's leave of 2026-12-02 for merges of main the permission system blocks for agents. The only conflict was docs/design.md's Change log: main's two rows kept first, this branch's row after them, and one merge row carrying the merged file's count (1470). On the merged tree: `test_skill_paths.sh` 293 passed, `test_sitrep_checks.sh` 309 passed, `check_design_anchors.sh` exit 0, and `sitrep_checks.sh --no-follow` gives 7 path, 19 line and 11 deferral rows.

## Implementation
**Status**: complete
**When**: 2026-12-03 08:37 -05:00
**By**: claude-code (claude-sonnet-5-5)

**PR**: #660 at `ee2bbfe9`
**Addressed**: Integrated Review at `31dfe86` (2026-12-03 08:32 -05:00)
**Commits**: ee2bbfe9

### Actions
- [x] Six-path case asserts Path 3's empty-cell lines C2, C4, C5 read `unchecked` with check `none` — `.agent/scripts/tests/test_sitrep_checks.sh:2417`. Shown to bite: in a scratch copy with the expectation changed so C4 reads `false`, the new assertion failed (`(paths) Path 3 empty cells got 'C2 unchecked none ...'`). Suite on the real file: `test_sitrep_checks: 310 passed, 0 failed`. Full pre-commit pass left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 08:37 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #660 at `af88cb10`
**Depth**: Standard (reason: whole-diff classification unchanged; this fix round is a narrow re-check of the main merge and one test assertion, no cross-model dispatch)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM. Merge 75220de9: design.md Change log keeps both sides' rows (main's two 652 rows, then the #657 rows, then one merge row whose count 1470 equals wc -l); main's adapter/registration/manifest-design changes touch no sentence this branch changed. sitrep_checks.sh --no-follow gives 7 path, 19 line, 11 deferral rows. ee2bbfe9 asserts C2, C4, C5 read unchecked/none exactly as the finding asked; test_sitrep_checks.sh: 310 passed, 0 failed.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 08:38 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #660 at `9475558`
**Sources**: 1 (Local Review @ `9475558` approved, no findings; no Copilot review requested; cold read ran earlier and its findings were settled in earlier entries)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings. Two earlier entries (Local Review (Pre-Push) @ `a0a292c`, Local Review @ `ee528a2`) are stale for this head and were settled in earlier rounds (assertion added in ee2bbfe9).

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-03 09:04 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner's answer: "Merge (Recommended)", to "Merge the roadmap update?" The dialog showed what merges, the four wording points that are his to veto (kept as written), the reviews, and the full pass.

Full pass: passed on 94755581b5d88b716991b1dcb28e08ba88ba728c, contains main 66735fa4fe2c4b277d432079e4d13c731545175e

CI: none ran on the head (the workspace's CI does not run on pull requests; `ci_wait` is `never`). The cold read ran for this pull request (Codex).
