# Plan: A skill for high-level design discussions

## Issue

https://github.com/rolker/agent_workspace/issues/370 (open)

## Context

Issue 370 is delivered in several pull requests. Delivered:
- Part 1 (Revise and Carve): pull request 553 (design-discussion skill, part 1; merged).
- Parts A, B and C: pull request 769 (design-discussion lessons, Create and the needs register; merged 2026-12-17 as `0a3a1865a`). A is the lessons as short rules and the writing-guide clause on open, closed and merged. B is Create, the banner and the description. C is the needs register, marked untested. Their plan text is dropped from this file; git holds it (`c182ebdda` and earlier). Nothing in them is re-planned here.

Left: Part D, where the record lives. This revision plans it as one pull request that carries `Closes #370`. The skill is now 809 lines. Every line number in the earlier Part D is stale, so each place below is named by its text.

**What the owner decided.** Asked "should the skill's record move to tracked files beside the design?" (the design-discussion skill's reasons for each decision, its "where we stand" state and its open questions, which today are comments on the discussion's GitHub issue), the owner answered on 2026-12-17: "yes, move the record to tracked files". His earlier words, from the trial note of 2026-11-23: "I'm trying to steer the workspace towards not depending on github issues." The note of 2026-11-24 adds the evidence: in a design session whose record was files (a resume file written at each stop, a log of findings, a queue of side thoughts), a different session on a different machine rebuilt the design's state from those files alone, while the issue and the pull request description had stopped weeks earlier.

**Host decisions for this revision (the host's directions, listed for the owner's veto; not his words):**
1. Step 0's "No anchor issue, no record" rule stays. Part D carries only the pointer change. The second Plan Review's finding 3 (a declined anchor needs a write route: tracked files need a branch, the skill has no worktree route without an issue, and `design-discussion` is not in the Skill Worktree Exception allowlist of `worktree_create.sh`) is answered by keeping the rule, not by a new route. A route for a discussion with no anchor issue belongs to #544 (modular workflow: GitHub-optional backends; open, checked 2026-12-17) and #393 (records lookup: where a project's records live; open, checked 2026-12-17).
2. The old item 5 (a start question, "committed from the first session, or local until you say") is not built. Its only source is another session's unchecked report of 2026-12-16; none of the owner's recorded words asks for it, and his answer of 2026-12-17 says tracked files. The record is tracked from the first session.
3. The state-comment check the earlier plan parked in Part D belongs here, restated for a file (Resume, below).

**Mechanism choices of this plan** (the planner's; the owner may change them): the file names and the folder name, the two-file split, the pointer comment's heading, and one yes covering a decision's text and its reason (D3).

## Approach: Part D, where the record lives (one pull request, `Closes #370`)

### D1. Which files, and where

A folder named `design_record`, in the same directory as the level's design file, holding two files:
- `reasons.md`: the reasons.
- `state.md`: where the discussion stands and what is open.

The names avoid `docs/decisions/` (the workspace's ADRs), which a hook and several readers treat specially.

| Level | Design file | Record folder |
|---|---|---|
| The workspace | `docs/design.md` | `docs/design_record/` |
| A project | the path `project_setting.sh doc <project> design` prints (its `set` path; for Create, the path just recorded) | `design_record/` in that file's directory |
| A part | the `design.md` beside its sub-roadmap file (ADR-0022) | `design_record/` beside that `design.md` |

A level with no design file and no place recorded for one (Step 7 "No document" today): the record folder goes beside the roadmap; where not even that location exists, the comment on the anchor issue stays the fallback, as today, and the pointer step below still applies. At a root that is not a git repository, the record's paths follow the same rule as the documents: the path under the anchor repository's checkout, written under `<drafts>`; a record that belongs in another repository is not written by this route, and Step 0's existing sentence ("say so, and record its drafts on the anchor issue") covers it, unchanged.

### D2. What each file holds, and what never goes in

`reasons.md`: one entry per decision, newest last: the decision, its reason, the date, who said it (the owner's words marked as his, Step 5's rule) and where the decided text now lives (document and section). A decision that is later reversed gets a new entry that says which it replaces; the old entry stays (the Decisions role, `docs/design.md#documentation-layers`, is history that is never rewritten). When the decision is a rule, an ADR draft is offered as well, as the skill says today. The needs register's log (Needs register, step 6) is these same entries, not a second log.

`state.md`: replaced in place at each stop, never appended to; git holds the earlier states. Four short sections: where the discussion stands (the one-liner first, as Step 1 asks for it); the open questions and the options still in play; what was parked and why, with the Step 5 list of things to remember below each level where one exists; where the drafts are (branch, draft pull request, pushed or not, and for an anchor in a package repository the base branch). The open list also takes what the old text sent to the anchor issue: a carve not supported yet, a Create limit, a purpose question answered "not sure", a setting that could not be recorded.

Never in either file: a change log of the design (pull request 743, merged, and Step 7's rule since pull request 769: the design keeps no change log; `reasons.md` is not inside the design and records why, dated, not how the text changed); the design's own text (stated once, in the design; the record points to the section); an entry meant for the issue's `progress.md` (ADR-0013; a `## Checkpoint` there derails a later `/run-issue`); anything private beyond what the design may say.

### D3. When written, and on which branch

On the anchor issue's branch, in the drafts' worktree, as the drafts are now (Step 7 "Drafts live in the documents from the first session", with `<drafts>` for a package anchor). Every write follows Step 7's one rule: shown first, made on the owner's yes to that item.
- A decision: when the owner says it is decided, the draft text and its `reasons.md` entry are shown together, one yes, one commit. (Today the reason is a second item and a second yes; the 2026-11-23 note records the owner's friction with extra yeses.)
- The state: offered at every ending, mid-session whenever he asks, and before a long research step when a session may be cut off (*untested*, as today). One yes commits `state.md`.
- Push: the existing rule ("Drafts leave the machine") is unchanged. `state.md` says whether the latest commit is pushed.

### D4. The pointer on the anchor issue

One signed comment, written on his yes, whose body opens with the line `## Design record: <level>` (found by that heading, as the brainstorm comments are) and says only: the repository, the branch (or, after merge, the default branch), the record folder's path, the draft pull request when there is one, and the sentence "The record is kept in these files; this comment only says where." No state, no reasons, nothing that can go stale.

Posted: once, after the first push of the branch (before that, a session elsewhere cannot read the files, so a pointer would point at nothing; `state.md` says "this machine only"). Updated: a new pointer comment, never an edit, when the location changes (a draft pull request opens, the branch merges and the path is now on the default branch, the folder moves). The latest pointer wins. For an anchor in a package repository the post names the repository with `-R github.com/<owner/repo>`, as Step 7 says for every comment. Step 7's "Every comment is signed" paragraph keeps its sentences (a test pins them) and its list of comments becomes the pointer and drafts with no document.

### D5. What a resuming session reads, in order

Step 1 "On resuming":
1. The anchor issue's latest `## Design record` comment: the one `gh` read of the record, and only to learn where the files are.
2. `state.md`, then `reasons.md`, on the branch the pointer names, read from the repository (the files are the truth; the pointer only locates them). If the branch is gone, the same paths on the default branch.
3. The level's design, the roadmap's Direction lines, the branch or draft pull request holding the drafts, open issues that cite them: unchanged.
4. Earlier preparation (the brainstorm comments, found by their `## Brainstorm: <topic>` heading) stays on the issue: that is the brainstorm skill's contract, which this change does not touch.
The first output stays the one-liner, progress against the roadmap's lines, then the context for the detail being resumed.

State check (host decision 3, *untested*): if step 2 finds no `state.md`, or a `state.md` that does not mention the branch's latest commit's work (the drafts have moved since it was written), the session says so and offers to write a current one from the branch, the draft pull request and the issue, and asks before going on. It does not resume from a stale state silently.

### D6. A discussion already in flight (its record is still comments)

A resume that finds no `## Design record` comment, and no record folder on the branch or the default branch, is an in-flight discussion of the old kind. Rules:
- Old comments are never edited, deleted or copied wholesale. They stay where they are.
- Step 1 then reads in the old order: the anchor issue's latest state comment and its other comments (the reasons). The skill says in one sentence how to tell them apart: the state comment is the latest signed comment that lists open questions and where the drafts are; the rest of the signed comments that are not brainstorm comments are reasons. (This is the old behaviour; it stays only for a discussion with no record folder.)
- The session offers, on a yes, to move to the record: write `state.md` fresh from the latest state comment, write `reasons.md` with one first entry saying "Reasons given before this file are in the comments of issue <ref>, listed by link" with the links of the old reason comments, post the pointer. New reasons then go to the file. The old comments are linked, not rewritten.
- On a no, the session keeps working the old way for this discussion and says so in its hand-back; nothing is written to files. It does not mix the two (half in comments, half in files).

### D7. How Create, Carve and the needs register agree

- Create: "record it as open in the state comment" (the branch answer, a purpose question left open, the three limits at a root that is not a git repository) becomes "in `state.md`'s open list". Create's `design_record` folder lands beside the design the setting just recorded (D1), so Create's step 3 ("Record the place") comes before the first record write, as it already comes before drafting. "A resumed Create ... goes on from the drafts on the anchor issue's branch" stays. The document for another repository ("record its draft on the anchor issue (Step 7, 'No document')") stays as it is: it has no file location in this checkout, which is the fallback's own condition.
- Carve: Step 0 "Use" (the Carve line), "record the carve as open on the anchor issue" becomes "in `state.md`'s open list". The Carve section's own text has no record write. A carved part's record folder is the part's own, beside its `design.md` (D1), so the parent's record holds only what crosses the boundary (ADR-0022).
- Needs register: its sentence "each decision's reason is still recorded as Step 7 says" stays true as it is; the "log" of its step 6 is `reasons.md` (D2). Add nothing.

### D8. Every place this touches

In `.claude/skills/design-discussion/SKILL.md`, found by text:
1. Frontmatter `description`: "saves every decision, open question and reason in tracked documents and the discussion's issue" becomes tracked files beside the design, the issue holding a pointer.
2. Banner (the "Trial version" block): one sentence that the record moved to files on 2026-12-17 and the first use is itself a use to record. The banner's own sentence about outcomes going in a comment on the workspace's issue 370 stays (it is the trial's record, not a design discussion's).
3. Step 0 "Use" Carve line: "record the carve as open on the anchor issue".
4. Step 0 "Anchor issue": "Every session writes to that issue and resumes from it" becomes: every session writes its record on that issue's branch and resumes from the pointer on the issue.
5. Step 0 "No anchor issue, no record": rule kept; only its list "every record path in Step 7 (drafts, reasons, the state comment) needs it" is reworded to the new files and the pointer (the files need the anchor's branch, the pointer needs the issue).
6. Step 0 "Documents", last sentence: "record the answer on the anchor issue instead" becomes the open list of `state.md`.
7. Step 1 "On resuming" (D5, D6) and one clause under "Earlier preparation" saying brainstorm comments stay on the issue.
8. Step 7: the intro's sentence "the next state comment offered lists it among the open questions" (the next `state.md`); the plain-words sentence's example ("a note for later sessions, kept in the issue") becomes "kept in the repository, in a file next to the design"; "Every comment is signed" (D4); "Drafts leave the machine" (its last sentences name "The state comment (below)"); "Where each kind goes" (its last paragraph, "record that item on the anchor issue (below)"); "The why", "Undecided state" and "No document" merge into one "The record" bullet group (D1 to D6); "Second pass" ("documents, the anchor issue and its comments" becomes the record files and the design).
9. The Create section's three "state comment" sentences (steps 2, 4 and 6, and the Why of 4) and its Carve-side mention (D7). The Carve section: none beyond Step 0. The needs register: none.

Outside the skill:
10. `.agent/knowledge/skill_workflows.md`, the `design-discussion` row: "goes to the level's tracked documents or the discussion's issue" becomes the files beside the design, the issue holding a pointer.
11. `docs/design.md`, the Decisions row of `#documentation-layers` (ADR-0017, same change): "or the anchor issue's comments for a design discussion's reasons" becomes the `design_record/reasons.md` beside the level's design, the anchor issue holding a pointer. Check the section's other sentences for a claim about where reasons live.
12. `.agent/scripts/tests/test_skill_paths.sh`, design-discussion block (D10).

Checked for other readers of the record in issue comments (grep of `.claude/skills/`, `.agent/scripts/`, `.agent/knowledge/`, `docs/`, `.claude-plugin/` for "state comment", "undecided state", "anchor issue", "design-discussion"): none read the state or reason comments. The only reader of anchor-issue comments is `brainstorm`, for its own `## Brainstorm: <topic>` comments, which stay. `sitrep`, `audit-workspace`, `audit-project`, `onboard-project` and `AGENT_ONBOARDING.md` mention the skill only by name or for the `design` and `roadmap` settings. The implementer repeats the grep before the first commit.

### D9. Size

The skill must not grow. Expected: Step 7 loses "The why" (9 lines), "Undecided state" (7) and "No document" (6), about 22 lines, and gains "The record" (about 24: D1 to D4 in short sentences, with the table of D1 as three lines). Step 1 gains about 6 (D5, D6). The banner, description and the reworded sentences are line-neutral. Expected change: +4 to +10 lines, 809 to about 813 to 819; the limit is 820. If it runs past, the Step 1 in-flight rule is the first thing to cut to a sentence that points to Step 7. The test file grows by about 30 lines; `docs/design.md` and `skill_workflows.md` change in place.

### D10. Tests

In `.agent/scripts/tests/test_skill_paths.sh`'s design-discussion block (a new group, in the same style as the Create pins):
- Existing pins that must still pass: the package-anchor sentences of Step 7 (`each of these calls adds -R github.com/<owner/repo>`, `gh_create_pr.sh --draft -R ...`, `source it in the anchor repository's checkout`), the "anchor issue's offer waits" pin, the Create pins. None of them quotes the changed text (read).
- New `has` pins: the folder and file names (`design_record`, `reasons.md`, `state.md`); the pointer heading `## Design record:`; the resume order's first step; the in-flight sentence (old comments are never edited and a session does not mix the two); "No anchor issue, no record" still present.
- New negative pins, in the style of the existing ones (a flattened `grep -qF` that fails if the old text returns): the phrase "as a signed comment on the anchor issue" for reasons, and "offer a state comment on the anchor issue", must be gone.
- `bash_blocks_parse` already runs over the skill and stays.
The wording of the skill's prose beyond these pins is checked by review, as in pull request 769. `make lint` and the skill-text test run on the branch. The Create and Carve limit text is not exercised by a script.

## Pull requests and order

One pull request, `Closes #370`, with a commit per concern: (1) the skill; (2) `skill_workflows.md` and the `docs/design.md` row; (3) the tests. It builds on `0a3a1865a`, so it needs no rebase over 769.

## Files to Change

| File | Change |
|------|--------|
| `.claude/skills/design-discussion/SKILL.md` | D8 items 1 to 9 |
| `.agent/knowledge/skill_workflows.md` | the `design-discussion` row |
| `docs/design.md` | Decisions row of `#documentation-layers` |
| `.agent/scripts/tests/test_skill_paths.sh` | pins and negative pins (D10) |

## Prior Art

The two trial notes of 2026-11-23 and 2026-11-24 on issue 370 (the evidence, quoted above); the project that used a decisions file and an open section as its state record, by the owner's request (note of 2026-11-23); the brainstorm skill's heading-found comment as the model for the pointer; Step 7's own wording of drafts, push and signature, reused. No new mechanism is built outside skill text.

## Serves

The long view and Trust, control and information (`README.md#workspace-goals`); `docs/design.md#documentation-layers` (the Decisions row) and `docs/design.md#instruction-layers` (skills).

## Design Picture

Yes: the Decisions row of `docs/design.md#documentation-layers` names the anchor issue's comments as where a design discussion's reasons live. It changes in the same pull request (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Reasons and state are outside the design, in a record beside it; the design stays one current picture with no change log |
| Capture decisions where they will be found | The files sit beside the design and are read from the branch; the pointer says where and holds nothing that can go stale |
| Small steps | One pull request, three commits; the skill does not grow |
| Only what's needed | The start question (old item 5) is not built; no write route for a discussion with no anchor issue |
| Verify before claiming | Each place was found by reading the current file; issue states checked with `gh` on 2026-12-17 |
| A safeguard has to earn its cost | The state check on resume is marked untested |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0017 Design is the current picture | Yes | The Decisions row changes with the skill; the design keeps no change log |
| 0013 Progress timeline | Yes | The record is never an entry in `progress.md`; the rule stays in the skill |
| 0022 A part owns its inside | Yes | A part's record sits beside its own `design.md` |
| 0018 Plugin delivery | No | No new skill |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Where reasons and state live | Step 0, Step 1, Step 7, Create, banner, description (D8) | Yes |
| The skill's text | `skill_workflows.md` row, `docs/design.md` row, the skill-text test | Yes |
| Discussions in flight | The in-flight rule (D6); no old comment is edited | Yes |
| #544 and #393 (both open) | A route with no anchor issue | No: theirs; the rule stays |
| #596 (design-discussion stops for a multi-repository project; open) | Step 0's anchor wording is also its region | Noted: the record's path rule reuses its `<drafts>` rule; rebase over any #596 change that lands first |

## Open Questions

- Not built, for the owner: the start question "committed from the first session, or local until you say". Reason: its only source is another session's unchecked report; none of his recorded words asks for it, and his answer of 2026-12-17 says tracked files. Say so if he wants it.
- Where a discussion with no anchor issue keeps its record: #544 and #393 (both open). Until they answer, such a discussion has no saved record, as now.
- The planner's mechanism choices (D1 to D4): the folder name `design_record`, two files not three, the pointer heading, one yes for a decision and its reason. Marked for his veto; none is in his words.
- Whether `reasons.md` entries for a reversed decision are new entries (as planned, to match the Decisions row's "never rewritten") or edited in place (the 2026-11-23 note: "decisions can be revised"; the project there revised its decisions file in place). Planned as new entries; his call.
- The first use of the record as files is itself a use to record (banner).

## Estimated Scope

One pull request, `Closes #370`; about +4 to +10 lines in the skill, +30 in the test, two rows reworded.

---


---

# Part 1 (delivered: pull request 553, merged, Part of #370)

Kept as it was planned and landed. Nothing below is still to do, except the follow-up issue drafts at the end. Headings are one level down.

Numbers in the text below, as they stand now: #393 (records lookup: where a project's work plans and timelines live; open), #398 (orchestrator design session; open), #459 (an issue delivered in several pull requests is routed wrongly after the first merge; closed), #488 (sub-roadmaps: a part carries its own goals, design and roadmap; closed), #551 (where a project keeps its goals, design and roadmap; closed).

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
