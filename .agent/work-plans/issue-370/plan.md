# Plan: A skill for high-level design discussions

## Issue

https://github.com/rolker/agent_workspace/issues/370

## Context

Part 1 (Revise and Carve) is delivered: pull request 553 merged (Part of #370). This revision plans the rest of the issue. The owner restated the goal on 2026-12-16: "What I really want is to update the design discussion skill with expreince from the project11 design session about the stores and other similar feedback", to run under #370 "with Create". The newest Issue Review (2026-12-16 16:23) sets the scope and the Checkpoint after it (issue-actions, proceed) carries the host's decisions; both bind this plan. The Part 1 plan is kept below, marked delivered.

#551 (where a project keeps its goals, design and roadmap) is closed, so Create's dependency is met: `project_setting.sh doc <project> goals|design|roadmap` exists and Step 0 already uses it.

State of the skill: `.claude/skills/design-discussion/SKILL.md` is 619 lines and includes pull request 768 (the first part of #596), which changed Step 0 and Step 7. Step 0 is about 250 of those lines and is not touched here.

## Approach

The work is cut into parts that can each be reviewed. Parts A to C do not depend on D and leave Step 1's resume order and Step 7's "The why" and "Undecided state" alone. Part D is built only on the owner's yes, which the host is asking him for; it can be dropped or kept whole.

**Part A: the lessons as short rules, plus the writing-guide clause (pull request 1, `Part of #370`).**
Each rule is one or two sentences that extend an existing step, with its *Why* in the skill's own form (the owner's dated words, from the trial notes on #370; no project named; no size stated for a design). Placement, with the review's rule numbers (from the note of 2026-12-16):
1. Step 5: agree the structure before the items (rule 1); extend "sort by level" with: a design level states the need, how it is met goes to the level below (rule 2); mark wording as the owner's or the agent's, a yes to the substance is not a yes to wording he has not seen (rule 3); each item in a batch is understandable alone (rule 4); gathered text is shown whole for review, text the owner writes is settled one item per turn (notes of 2026-12-04, 2026-12-09); plain prose per `writing_guide.md`, not only at Step 7.
2. Step 1 and Step 5: check before asserting: design claims against the design, code claims against the code, a cited issue read first (rule 5); say whether a cited issue is open or closed (rule 6).
3. Steps 4 and 6 (Revise): something with a good use is changed, not removed (rule 7); search closed issues for what earlier fixes taught, as the content of the existing upward check (rule 9).
4. Step 7, "where each kind goes" (not "The why", not "Undecided state"): each idea stated once in the section it belongs to (rule 8); no change log inside a design document, git holds the history (#734); point to designs already documented instead of repeating them (rule 11); look up established terms in the owner's field before defining one (rule 10); record where a statement came from (note of 2026-12-09).
5. Rule 12 (needs that trace only to an agent, as drop candidates) is not in this part: it belongs to the register (Part C).
6. Already in the skill, so nothing added: resume order and one-liner first, parking a detail with both conditions, sorting by level, one decision per turn, the decision-list check, the fresh second pass, "look facts up yourself", the pointer to `writing_guide.md` in Step 7.
7. Stays a note on the issue, not in the skill: the 950-to-554 row counts, the order of the three batches per group, the project's file layout.
8. Separate commit in the same pull request: add "and whether it is open or closed" to the line of `.agent/knowledge/writing_guide.md` that reads "Each issue or pull request number comes with a few words saying what it is." (line 52).

Not in Part A, by departure from the review: the "a session resuming from an anchor with no current state comment says so and asks for one" rule (marked *untested* there). It would edit Step 1's resume order, which this plan leaves alone until the owner answers Part D's question; it moves into Part D, where the state record changes anyway.

**Part B: Create, with the banner and description (pull request 2, `Part of #370`).**
A short section like Carve's, from the 2026-12-04 use and the 2026-12-09 and 2026-12-16 method:
1. Replace "Create is not available yet; it comes in Part 2" in Step 0 "Use" and "Say that Create comes in Part 2" in Step 7 "No document" with the Create section's pointer. Overlap with #596: its later parts rewrite Step 0 "Use" and Step 7 "No document", the same lines. Whichever pull request lands second rebases over the first; say so in both pull request descriptions, and do not change either region beyond those two sentences.
2. Record the place first: set the `design` and `roadmap` settings (each on its own yes, Step 0 already says how) before drafting. This relaxes "No document: a comment, not a new file" for Create only.
3. Prepare: an inventory of what exists (designs, ADR status, gaps, stale claims) by a cheaper read-only agent in the background; first drafts are mostly pointers to existing documents, with "no design yet" where nothing exists (rule 11 of Part A, cited, not repeated).
4. Review: show each gathered draft whole; run `sitrep_checks.sh` on the draft roadmap before showing it; leave a purpose question open on "not sure" and record it open.
5. Landing check: `sitrep_checks.sh` over the new roadmap; `check_design_anchors.sh` is a pass only when it exits 0 (the Carve section already says how).
6. Which branch the documents live on: the skill has no rule and none is invented. Create asks and records the answer open on the state record. A sit-rep that reads a roadmap from a named branch is not planned here; the host parked it in the inbox (a new issue is the owner's).
7. A root that is not a git repository is #596's, not this part's.
8. Banner and frontmatter `description`: say Revise (2026-11-23) and a Create-shaped use (2026-12-04) are recorded, Carve is not, the 2026-12-31 revisit stays, and the first use of the lessons and of Create as written is itself a use to record. Then `make generate-user-tier-skills` only if a check shows the manifest carries the description (`.claude-plugin/plugin.json` lists the skill path; `test_plugin_manifest.sh` says).
9. `.agent/knowledge/skill_workflows.md`: the `design-discussion` row now says "Create comes later"; update it.

**Part C: the needs register, a short section marked untested (pull request 3, `Part of #370`).**
First step, before any line of the skill is written: read the method's own record, not only the trial note. The record is the one the notes of 2026-12-09 and 2026-12-16 name (the project's `needs_register/` folder on its branch: `README.md` for the method and row format, `DECISIONS.md` for the log); read both. If the record cannot be read here, the part stops and says so; it does not write the method from the note. Then a few lines in the skill, for a design that has outgrown one reading: pull every need from the record, tag its origin (the owner, the agent), group by theme and level, agree the structure, walk each group, decisions to a log, rewrite from the log; the three-step order shown to the owner per group in a sentence; rule 12 (needs that trace only to an agent are drop candidates) with its Why from the note. The section is marked *untested* (the one-page rewrite is not done yet) and names no project. The skill states no size for a design.

**Part D: where the record lives (pull request 4, built only on the owner's yes; this one carries `Closes #370`).**
If he answers no or not yet, Part D is not built and pull request 3 carries `Closes #370` instead (or the issue stays open until the trial uses are recorded, the owner's call). The evidence is the two trial notes of 2026-11-24 (his words "I'm trying to steer the workspace towards not depending on github issues"; the note headed "Second data point for keeping design progress in tracked files"). Changes, all or none:
1. Reasons, the state record and the open list live in tracked files beside the design, written at each stop. The anchor issue, where there is one, holds a pointer to them. Step 7 "The why" and "Undecided state" are rewritten to that; the "no document" fallback keeps working (a comment where no file location exists yet).
2. Step 1's resume order starts from those files; the anchor's comment is read only as the pointer. The state-comment check moved from Part A is added here (asks for a current state record before going on; *untested*).
3. The Decisions row of `docs/design.md#documentation-layers` changes in the same change (ADR-0017): reasons live in files beside the design, the issue holds a pointer. ADR-0013 stays: the skill never writes `progress.md` on the anchor.
4. The question of whether the skill asks at the start where unsettled notes go: proposed default, tracked from the first session as now (the 2026-12-16 observation is one session where he wanted notes local until more settled), with a single start question "committed from the first session, or local until you say" that records his answer; the default and the question are his to confirm. Marked as his.
5. Consequences: `.agent/knowledge/skill_workflows.md` row wording (utility skills table), Step 0 anchor wording that says "every session writes to that issue", the Carve landing text if it cites the anchor comment.

## Pull requests and order

| Pull request | Parts | Why this grouping |
|---|---|---|
| 1 | A (rules, plus the writing-guide clause as its own commit) | The rules are independent of everything else, touch Steps 1, 4, 5, 6, 7 only in non-overlapping lines, and are the part the owner's goal names first. |
| 2 | B (Create, banner, description, workflow row) | Overlaps #596 in two spots; kept apart so that rebase is small. Lands after or before #596's later parts, whichever merges first; the other rebases. |
| 3 | C (needs register) | Needs the record read first; if the record is unreadable it waits without holding up 1 and 2. |
| 4 | D (record location) | Built only on the owner's yes; separable whole. |

Each pull request is `Part of #370`; only the last one built says `Closes #370`.

## Size

Rough growth from 619 lines: Part A about 40 to 50 lines (about twelve rules at two to four lines each, with their Why), Part B about 40, Part C about 20, Part D about net zero. About 720 to 740 lines, well short of doubling. If length becomes a problem, what could move to `.agent/knowledge/` (a `design_discussion_reference.md` the skill cites): Step 0's location tables and package-repository detail (the largest, but #596's region), the Step 7 identity block and the tracked-write procedures, and the *Why* lines of settled rules. Nothing moves in this work.

## Tests

`.agent/scripts/tests/test_skill_paths.sh` covers the skill's script-path idioms; run it after every pull request that edits the skill (1, 2, 3, 4). `test_plugin_manifest.sh` runs after Part B's description change, and the pre-commit hooks run on every commit (with `SKIP=validate-script-tests`, the host's convention). No test covers the skill's prose: the rules, Create's steps, the register section and Part D's wording are checked only by review and by the trial uses the banner names. The writing-guide clause has no test either; `grep` for the clause is the check. Part D's `docs/design.md` change is covered by the design-anchor checks pre-commit already runs, not by anything about the Decisions row's meaning.

## Files to Change

| File | Change | Part |
|------|--------|------|
| `.claude/skills/design-discussion/SKILL.md` | Rules in Steps 1, 4, 5, 6, 7; Create section; Step 0 "Use" and Step 7 "No document" sentences; register section; banner and `description`; Part D's Step 1 and Step 7 | A, B, C, D |
| `.agent/knowledge/writing_guide.md` | "and whether it is open or closed" on line 52, own commit | A |
| `.agent/knowledge/skill_workflows.md` | `design-discussion` row | B (and D if the wording changes) |
| `.claude-plugin/plugin.json` | Only if the manifest carries the description | B |
| `docs/design.md` | Decisions row of `#documentation-layers` | D only |

## Prior Art

Part 1's prior art stands (below). New: the trial notes on #370 (2026-11-23, 2026-12-04, 2026-12-09, 2026-12-16) as the evidence for each rule; the needs register is the one method with no counterpart in the skill, and its own record is read before any text is written (Part C). Nothing new is built outside skill text.

## Serves

The long view and Trust, control and information (`README.md#workspace-goals`); `docs/design.md#documentation-layers` (Decisions row, Part D only) and `docs/design.md#instruction-layers` (skills).

## Design Picture

Parts A to C: no change to the design picture. Part D changes the Decisions row of `docs/design.md#documentation-layers` in the same change (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Part D, the only part that changes the design, is separate and waits for the owner's yes; the rules say each idea once |
| Capture decisions where they will be found | The default for unsettled notes is proposed in Part D and marked his to confirm; nothing changes before he answers |
| Small steps | Four parts, three or four pull requests; each rule is a sentence or two in the step it extends |
| Only what's needed | Rule 12, the register's row format and the per-group procedure are in Part C only, marked *untested* |
| Look for prior art | The register's own record is read first |
| Verify before claiming | Rules 5 and 6 are general; rule 6 also goes to the writing guide |
| A safeguard has to earn its cost | Each rule has a *Why*; a rule with none is marked *untested* |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0017 Design is the current picture | Yes | Rules about one statement in its place; the Decisions row changes with Part D in the same change |
| 0022 A part owns its inside | Yes | Structure rules apply between a design and its sub-designs; Carve unchanged |
| 0013 Progress timeline | Watch | The skill never writes `progress.md` on the anchor; kept in Part D |
| 0018 Plugin delivery | No | No new skill; name and `session_scope` unchanged |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Skill's Create and trial status | Banner, `description`, `skill_workflows.md` row | Yes (B) |
| Skill text | `test_skill_paths.sh` run; manifest test if the description changes | Yes |
| The writing-guide clause | Every skill that follows AGENTS.md's writing rule now says open or closed; no file lists it | Yes (A) |
| Record location | `docs/design.md#documentation-layers`, Step 0 anchor wording, Step 1 | Yes (D, on the owner's yes) |
| #596's later parts | Same lines in Step 0 "Use" and Step 7 "No document"; rebase the second to land | Noted in B |

## Open Questions

- The owner's yes or no on Part D (record location), and his confirmation of the default for unsettled notes. Nothing else waits on it.
- Whether Part C can read the register's own record from here; if not, the part stops.
- Whether the manifest carries the skill description (check in Part B).

## Estimated Scope

Three pull requests (A, B, C) plus a fourth (D) on the owner's yes. Each `Part of #370`; the last one built `Closes #370`.

---

# Part 1 (delivered: pull request 553 merged, Part of #370)

Kept as it was planned and landed. Nothing below is still to do, except the follow-up issue drafts at the end. Headings are one level down.

### Context

The owner restated the goal (comment 7069803282 and the checkpoint of 2026-11-21 16:54): a discussion bigger than one session must save its details where every later implementation session finds them, until the work is done. The skill works at one of three levels (the workspace, a project, a part of a project, ADR-0022) in three ways: **Create** goals, design and roadmap where a level has none; **Revise** them where it has them; **Carve** a sub-component or new feature out as a sub-design of the parent. The old scope (a challenge conversation ending in a private scratchpad summary) is superseded; this plan replaces the earlier one. Issue Review actions A1-A8 (the newest `## Issue Review`, owner-accepted) are constraints; "Review actions" below answers each.

**Delivery in parts** (#459). **This plan is Part 1 only**; its PR says `Part of #370`, not `Closes #370`.

- **Part 1 (this plan):** the skill, with the level framing, Revise and Carve, writing into the level's tracked documents. Locations only where today's readers accept them.
- **Part 2 (later, `Closes #370`):** Create, plus asking and storing where a project keeps its goals, design and roadmap (an onboarding step 3 question with suggested locations, "decide later" valid, one stored setting, readers keyed to it). It depends on #551 (where a project keeps its goals, design and roadmap: asked at onboarding, stored once, followed by every reader; filed beside #393). Part 2 adds the Create mode, the settings and onboarding changes and the `docs/design.md#documentation-layers` edit, each with tests.

**Name `design-discussion`, the trial banner and the 2026-12-31 revisit date** stay (owner decisions earlier on this timeline). The banner text must change (see action 8), because its two cases ("a fresh idea", "an existing design") no longer match the three uses.

### Approach

1. **Rework `.claude/skills/design-discussion/SKILL.md`** (already on the branch; keep `session_scope: both`, the trial banner, the plain-names and question rules, and the method of purpose first, attack, defend, rounds, own-words check, decision-record pass, landing checks and fresh-session second pass). Changes:
   - **Delete "Where summaries live"** and every `$DD_DIR` use in Steps 1, 5 and 7: the folder resolution, the `git check-ignore` probe, the session file, the `<date>-<plain-topic>.md` summary, the "look in `$DD_DIR` for earlier sessions" lookup. Scratchpad stays only as in-session notes (text says: one machine, untracked, never the home of a decision).
   - **New Step 0, "Level and documents".** Ask which level (workspace, a project, a part) and which use (Revise or Carve; a level with no goals/design/roadmap is Create, not yet available, see below). Read the parent's goals for a part. Find the level's documents with what today's readers accept, and where none exists say so and ask, never guess:
     - roadmap: `docs/roadmap.md`, else `ROADMAP.md` (what `sitrep_root.sh` reports as `roadmap=`; `update_roadmap.sh` also accepts `docs/ROADMAP.md`);
     - design: `docs/design.md`; a part's design is the `design.md` in the sub-roadmap file's directory (`check_design_anchors.sh` reads "the design.md beside it"; the `Root` cell is only the directory the sub-roadmap's checks are relative to, not where the design is), cited `<path>/design.md#<section>`, `<path>` the design file's directory;
     - goals: the repository's `README.md#<goals section>` for the workspace; for a project, the goals the project's own design or README names; if none, say so.
     Everything else is per project and waits for #551 (Q-c below: say so and ask, record the answer on the issue).
   - **The discussion's issue is its anchor (Q-a, F7).** Before its first tracked write the skill asks the user for the issue, or offers to open one (Issue-First Policy; `design-discussion` is not in the Skill Worktree Exception allowlist and Part 1 does not extend it). Every session writes to that issue and resumes from it. For a project that uses no issues, the anchor is the draft PR body, or the skill asks. The branch for drafts uses the root's own worktree route for that issue.
   - **Step 1 resume rule** now reads the issue first (its latest state comment, F1), then the tracked documents: the level's design, roadmap Direction lines, the branch or draft PR holding the draft, open issues citing them; the first output is the one-liner of the overall task, then progress against the roadmap's lines, then only the context for the detail. Delete the "plan" wording ("progress against its plan", round-1 suggestion).
   - **Drafts live in the documents from the first session.** The first time the user says what is decided, the skill proposes the target document and section; on the user's yes it puts the draft into that document on a branch (a worktree under the root's own rules) and offers a draft PR, so the next session finds it by reading the document. Each later decision is a tracked edit on a yes of its own, one at a time. No decision waits in scratch.
   - **Step 7 "Record" rewritten.** Tracked writes on each yes, by kind (all of it also noted on the anchor issue): design decisions into the level's design (ADR-0017: one current picture, no layers; the design's own change rule followed or said to be set aside); work into roadmap `## Direction` lines with a check each (`| Line | Check |`, grammar in `sitrep_checks.sh`'s header) and the issues those lines cite; a deferral into the `| Deferral | Revisit check |` table with its reason and what brings it back; a rejected option into Decided Against; an offered but unsettled idea into To Consider, marked offered. Remove the "only on a continue landing" gate: every ending (continue, prune, shelve, clearer-but-undecided) writes what was decided. Two further tracked writes, on every ending and on the user's yes mid-session:
     - **Undecided state (F1):** a comment on the anchor issue (or the draft PR body for a project with no issues) with the open questions, the options still in play and where the discussion stands; the resume rule reads it first. A session cut off mid-round leaves the last such comment.
     - **The why (F2):** each decision's reason goes to the Decisions role of `docs/design.md#documentation-layers`: a comment or progress entry on the anchor issue, and an ADR draft when the decision is a rule. The design keeps the current picture only (ADR-0017), so the reasoning has its own destination or later sessions reopen what was settled.
     - **No document (F3, Q-b):** if a level has no goals, design or roadmap (Create, Part 2) or a Revise target is missing (say, no Direction section), the conversation still runs; drafts and open questions are recorded as a comment on the anchor issue, not left in the conversation (no new file at a location nobody reads), and the skill says Create comes in Part 2.
   - **Carve** (a new section): the part's design and roadmap are written as the part's own files, `design.md` beside `roadmap.md` in one directory (F5; the checkers read the design beside the sub-roadmap). The skill proposes the part's directory and the pointer row's `Root` cell (the part directory or `.`; every check path in the sub-roadmap resolves against it) and confirms both with the user. The part's goals are a goals section of its `design.md` (F6; no reader looks for goals elsewhere, ADR-0022 decision 1), and each names the root goal it serves (ADR-0022 decision 7). The parent design keeps only what crosses the boundary plus a pointer cited `<path>/design.md#<section>` (ADR-0022 decision 6); the parent roadmap gets one `| Sub-roadmap | Root |` row (one level followed). Landing check: run `check_design_anchors.sh` over the new files and `sitrep_checks.sh` on the parent roadmap and report the result; a broken pointer blocks calling it landed. If the parent is itself a part, `sitrep_checks.sh` lists the new row as "not followed" (one level only); the check reports that as expected, not as a failure.
   - **Revise** keeps the existing Steps 4 and 6 decision-list pass (kept / waits / changed / dropped) and the ban on "the design still stands". Add the upward check from the 2026-10-02 and 2026-10-12 comments in its smallest form: before landing, compare the draft with the history (issues, branches, deferrals) and sort each finding by level (goal, principle, design, detail) before showing it; label evidence counted, sampled or judged. Mark as *untested*.
   - **Absorbed from the old follow-up (a)** (goals-down): sort what the user says by level, one item per turn with current and proposed text side by side, user's words first, "let's keep thinking" mode, check each sentence's level before showing it. Only what an observed failure backs (cited by comment date); the side-thoughts queue file is not included (still untested).
   - Synthetic names only; keep the *Why* only where a failure backs it; rules from no failure stay marked *untested*.
2. **Banner (action 8).** Rewrite the trial banner: trial until two uses are recorded, one Revise and one Carve (Create's use comes with Part 2, which keeps the trial open for that mode); outcome and the settle / revise / remove decision go in a comment on #370; revisit 2026-12-31 or both uses done, whichever first. The date stays right for Part 1 (about 40 days from today); it judges Part 1 only, since Part 2 waits on #551, and the banner says so.
3. **`.agent/knowledge/skill_workflows.md`**: add a `design-discussion` row to the Utility skills table (round-1 suggestion, still valid).
4. **Rerun, do not redo.** Already on the branch and unchanged: the `brainstorm` "What this is not" pointer, the skill count 24 in `docs/design.md#instruction-layers` with its change-log row, the `.agent/AGENT_ONBOARDING.md` list entry, the `principles_review_guide.md` row fix. Regenerate the manifest (`make generate-user-tier-skills`) only if the skill's front matter changes (it should not), and run `test_plugin_manifest.sh` and `test_skill_paths.sh` after the rewrite (the latter flags the path idioms; the `agent-workspace-root` idiom stays only where the skill calls `sitrep_root.sh` or `check_design_anchors.sh`).
5. **Follow-up issue drafts (text only, nothing filed, per A8):** see the end of this plan.
6. **Trial uses.** The owner runs, or asks for, one Revise and one Carve session; the SKILL.md PR description says it is a trial.

### Files to Change

| File | Change |
|------|--------|
| `.claude/skills/design-discussion/SKILL.md` | Rework: level framing step, Revise and Carve, tracked-write record step, resume-from-documents, summary mechanism removed, banner rewritten |
| `.agent/knowledge/skill_workflows.md` | New skill row |
| Already on the branch, unchanged | `brainstorm/SKILL.md`, `docs/design.md` (count), `.agent/AGENT_ONBOARDING.md`, `principles_review_guide.md`, `.claude-plugin/plugin.json` |

### Review actions

Numbered as the Issue Review's Actions list (A1-A8, in order).

1. **A1 Part 1 stays inside the design as it is.** Carve uses parts and `| Sub-roadmap | Root |` as ADR-0022 and #488 define them; no new layout. The Documentation layers change (location setting) is Part 2 and goes to the owner with #551.
2. **A2 Location is a per-project answer, stored once.** Not in the skill or scratchpad. Part 1 reads only today's accepted locations (step 1, Step 0); the question and storage are Part 2. The owner chose a new issue beside #393; it is filed as #551. Part 1 does not depend on it.
3. **A3 Scratchpad mechanism dropped.** Step 1 above removes "Where summaries live" and with it the round-1 must-fix findings (folder resolution, root-less file names); the remaining round-1 suggestions are answered by the resume rewrite and the `skill_workflows.md` row (step 3); the `agent-workspace-root` wording survives only if the skill still calls workspace scripts.
4. **A4 Two parts.** Context above: `Part of #370` now, `Closes #370` on Part 2.
5. **A5 New location issue.** Filed as #551; Part 2's dependency, cited above.
6. **A6 Locations the readers accept today.** Step 0 lists them (`sitrep_root.sh`, `update_roadmap.sh`, `check_design_anchors.sh`, `sitrep_checks.sh`); where none exists, say so and ask.
7. **A7 Rework, not discard.** Step 1 keeps the method and replaces the summary and the continue-only offer; the F5/F6 resolution code goes.
8. **A8 Follow-ups.** (a) dropped, absorbed into step 1; (b) revised below; (c) conditional, below.

### Prior Art

Earlier plan's prior art stands (gstack `office-hours` and `plan-ceo-review`, BMAD `bmad-forge-idea`, `reason-grill` and `devils-advocate`; rejected: size, startup framing, one-way grilling; `brainstorm`, `review-plan` and `review-issue` checked, none attacks and defends or lands decisions). Added: the roadmap Direction grammar, Decided Against / To Consider, the deferral table and the `Sub-roadmap | Root` pointer (all existing, used as is); `orchestrator` and `sitrep` for the one-liner-then-progress resume shape; ADR-0022's own boundary rule for what a parent keeps about a part. No new mechanism is built.

### Serves

The long view, Trust, control and information, and Quality of the work (`README.md#workspace-goals`); `docs/design.md#documentation-layers` (Direction row, parts) and `docs/design.md#instruction-layers` (skills).

### Design Picture

No change to the design picture in Part 1: a skill text over existing documents and the parts mechanism; only the skill count in `docs/design.md#instruction-layers` changed (already on the branch). Part 2 changes `docs/design.md#documentation-layers` (a stored location for goals, design and roadmap, and the readers keyed to it), brought to the owner via #551.

### Principles Self-Check

| Principle | Consideration |
|---|---|
| Capture decisions where they will be found | Open questions, state and reasons go to the anchor issue on every ending; drafts and decisions go to the level's tracked documents on a branch or draft PR from the first session; scratch is in-session only; resume reads the documents first |
| Keep one current design | Revisions edit the level's one design; a part's design is separate and the parent keeps only the boundary (ADR-0017, ADR-0022) |
| Put each thing at the level it applies to | Level named first; locations per level, project locations left to Part 2 (#551); synthetic names in the skill |
| Small steps | Part 1 is Revise and Carve over existing locations; Create and settings are Part 2 |
| Look for prior art | Above |
| Only what's needed | Goals-down skill absorbed rather than a second skill; side-thoughts queue not included; untested rules marked |
| A safeguard has to earn its cost | Two-use trial (Revise, Carve) and the 2026-12-31 revisit |
| Test what breaks | `check_design_anchors.sh` and `sitrep_checks.sh` as Carve's landing check; manifest and skill-path tests |

### ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0022 A part owns its inside | Yes | Carve writes the part's own `design.md` (with a goals section naming the root goal served) beside its `roadmap.md`, a pointer row and a boundary-only parent entry cited `<path>/design.md#<section>` (decisions 1, 6, 7) |
| 0017 Design is the current picture | Yes | Revisions land in the one design; count update already done |
| 0018 Plugin delivery | Yes | `session_scope: both`; manifest test |
| 0013 Progress timeline | Yes | A checkpoint after Part 1 before Part 2 starts |
| 0016 User tier | Light | `$WS_ROOT` idiom only where the skill calls workspace scripts |

### Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Skill text | `skill_workflows.md` row; manifest and skill-path tests | Yes (steps 3, 4) |
| Carve writes sub-roadmap pointers | Landing check with `check_design_anchors.sh`, `sitrep_checks.sh` | Yes (step 1) |
| Location of project goals/design/roadmap (#551) | `project_setting.sh`, `_project_registry.sh`, onboard-project step 3, `docs/design.md#documentation-layers` | No, Part 2 |
| Round-1 findings about the scratchpad | Withdrawn with the mechanism | Yes |
| Undecided state, the why and no-document drafts | Anchor issue comments and the Decisions role; resume reads the issue first | Yes (step 1) |

### Open Questions

None. Settled by the owner (Checkpoint 2026-11-21 17:10, "Accept all three") and carried into the Approach above: Q-a the issue is the anchor (project with no issues: draft PR body, or ask); Q-b a level with no documents gets the conversation with drafts and open questions on the issue, and is told Create comes in Part 2; Q-c where a project's goals live: say so, ask, record the answer on the issue (#551 settles it for Part 2).

### Estimated Scope

One PR for Part 1 (`Part of #370`); Part 2 is a separate plan and PR(s) after #551.

### Follow-up issue drafts (text only; none filed)

**(b) Title**: Long view: derive a whole roadmap from a design, check drift, measure
**Body**: Part of #370. Comments of 2026-10-12 on #370 (D1-D8, M1-M10) record failures on two redesigns. `design-discussion` (Part 1) writes decided items into the Direction lines of the level's roadmap one at a time; what remains: deriving a whole route from a design for each acceptance case (M1, D1), drift checks between design, roadmap and open issues (M4, M5, M6), a check that nothing in flight was missed before publishing (D6), measures of whether a change helped (M7), protection of the acceptance case from meta-work (M8), and status said in conversation but never checked (M9). Deferral homes (M3, D3) are covered by the skill's record step and are out of scope here. Touches `docs/design.md` (Direction and Measures roles), so it goes to the owner on its own.

**(c) Title**: Shared conversation rules for design-discussion and the orchestrator
**Body**: Part of #370; related #398. If `orchestrator` repeats `design-discussion`'s conversation rules (questions per turn, no dependent questions, plain names, one-liner first on resume, parking conditions, own-words before a conclusion counts), move them to one knowledge file both skills cite. File only once the duplication is shown (the goals-down skill, previously (a), is absorbed into `design-discussion`, so it is no longer a third party).

(a), the goals-down skill, is not filed: absorbed (step 1).
