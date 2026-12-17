# Plan: A skill for high-level design discussions

## Issue

https://github.com/rolker/agent_workspace/issues/370 (open)

## Context

Part 1 (Revise and Carve) is delivered: pull request 553 (design-discussion skill, part 1; merged) was `Part of #370`. This revision plans the rest of the issue. The owner restated the goal on 2026-12-16: "What I really want is to update the design discussion skill with expreince from the project11 design session about the stores and other similar feedback", to be run under #370 (A skill for high-level design discussions; open) "with Create". The newest Issue Review (2026-12-16 16:23) and the host's Checkpoint after it (issue-actions, proceed) set the scope; the Plan Review of this plan's first version (needs-work, eight findings) and the host's Checkpoint after it (plan, revise) set this revision. The Part 1 plan is kept below, marked delivered.

#551 (where a project keeps its goals, design and roadmap; closed) is met: `project_setting.sh doc <project> goals|design|roadmap` exists and Step 0 uses it.

State of the skill: `.claude/skills/design-discussion/SKILL.md` is 619 lines (Step 0 runs lines 61 to 312) and includes pull request 768 (anchor in the repository that owns the level, at a project root that is not a git repository; merged), the first part of #596 (design-discussion stops for a multi-repository project; open). #596's plan names its later parts as Part B, the document lookup for such a root following a setting's path to the repository that owns it, and Part C, `sitrep` and `audit-project` reading such a root.

**The cut, as this plan's own decision (it departs from nothing the host decided):** two pull requests. The first holds Parts A, B and C, one commit per part and the writing-guide clause as its own commit, all `Part of #370`. Part D is its own pull request, built only on the owner's yes, which has not come yet; it carries `Closes #370` if built. If he answers no, the first pull request carries `Closes #370`. While his answer is open, the first pull request's body says: "Part of #370. The change of where reasons, state and the open list are recorded (Part D of the plan) is a separate pull request, built only on the owner's yes, and is not decided here; this pull request leaves Step 1's resume order and Step 7's 'The why' and 'Undecided state' as they are." The host edits that body to `Closes #370` before merge if his answer is no and arrives first.

## Approach

### Part A: the lessons as short rules (commits 1 and 2 of pull request 1)

Each rule is one or two sentences that extend an existing step, with its *Why* in the skill's own form (the owner's dated words, from the trial notes on #370; no project named). Rule numbers are those of the note of 2026-12-16.

Step 5 (rounds, sort by level):
1. Agree the structure before the items in it (rule 1; 2026-12-09, 2026-12-16).
2. Extend "sort by level": a design level states the need, how it is met goes to the level below (rule 2). Each level is kept to a size the owner can digest, agreed with him for that level, with the detail in sub-designs; the skill states no number (note of 2026-12-09: "limited to about one page maybe, and the extra broken out into sub-designs", a suggestion he may revisit). Each statement goes to the level and place it belongs.
3. Precondition of "goes down a level" (note of 2026-12-16, owner 2026-12-02: "write what we need to remember to deal with it when we focus on the bathy design"): each lower level or sub-design keeps a list of things to remember, so an item moved down is not lost. The skill's parking rule records a parked item; this names the list it goes to for a level below, and a statement is not moved down until that list exists. The skill text takes the owner's words without the example's name.
4. Mark wording as the owner's or the agent's; a yes to the substance is not a yes to wording he has not seen (rule 3; note of 2026-12-09: "(owner)" must mean his words). Each item in a batch is understandable alone (rule 4). Gathered text is shown whole for review and text the owner writes is settled one item per turn (notes of 2026-12-04 and 2026-12-09). Plain prose per `writing_guide.md`, not only at Step 7.
5. Rule 2's "need" level sits beside the register (Part C): not repeated there.

Steps 1 and 5:
6. Check before asserting: a design claim against the design, a code claim against the code, a cited issue read first (rule 5, three cases). Say whether a cited issue is open or closed (rule 6).

Steps 4 and 6 (Revise):
7. Something with a good use is changed, not removed (rule 7). Search closed issues for what earlier fixes taught, as the content of the existing upward check (rule 9).

Step 7, in the intro and "Where each kind goes" only, not "The why" or "Undecided state":
8. Each idea stated once, in the section it belongs to (rule 8); no change log inside a design document, git holds the history (pull request 743, merged); point to designs already documented instead of repeating them (rule 11); look up established terms in the owner's field before defining one (rule 10); record where a statement came from (2026-12-09).
9. The three frictions of the note of 2026-11-23, placed:
   - (a) "Comment" was unclear: the owner asked "do you mean the commit messages?" after the question went unanswered three times. Step 7's intro gets one sentence: when first offering a record, say in plain words what it is for and where it goes ("a note for later sessions, kept in the issue"), not the word "comment" alone. This is in the intro, outside "The why", so A to C stay independent of D; D rewrites the wording of its own offers.
   - (b) The standing yes covered commits only, and every comment needed its own yes: Step 7's one rule on tracked writes gets one sentence: when the owner gives a standing yes, ask once which kinds of write it covers (commits, pushes, comments) and keep to that. The skill's own standing yes covers pushes only today; this does not widen it without his word.
   - (c) The agent said an edit was made before making it (and an instruction file's change needs his OK first): not added to this skill. "Verify before claiming" in `AGENTS.md` ("Each claim ... traces to a command run or a file read") and the Ask First list cover it for every skill; rule 5 above sits beside it. No new text.
10. Rule 12 (needs that trace only to an agent, as candidates to drop) and the register belong to Part C, not here.

Already in the skill, so nothing added: resume order and one-liner first, parking a detail with both conditions, sorting by level, one decision per turn, the decision-list check, the fresh second pass, "look facts up yourself", the pointer to `writing_guide.md` in Step 7. Stays a note on the issue, not in the skill: the 950-to-554 row counts, the order of the four batches the owner saw per group (the three steps go to Part C), and the project's file layout.

Separate commit 2, the writing-guide clause: add "and whether it is open or closed" to the line of `.agent/knowledge/writing_guide.md` that reads "Each issue or pull request number comes with a few words saying what it is." (line 52). It is the Checkpoint's own decision to put it in this pull request.

### Part B: Create, banner, description (commit 3)

A short section like Carve's, from the 2026-12-04 use and the method of 2026-12-09 and 2026-12-16.
1. Replace "Create is not available yet; it comes in Part 2" in Step 0 "Use" and "Say that Create comes in Part 2" in Step 7 "No document" with a pointer to the Create section. These two sentences, plus Step 0 "Documents", are what #596 Parts B and C will also edit (the real overlap with #596's plan is Step 0's document lookup, which Create's "record the place first" step uses; Step 7 "No document" only for the one sentence). The second pull request to land rebases over the first.
2. Record the place first: set the `design` and `roadmap` settings (each on its own yes; Step 0 "Documents" already says how) before drafting. This relaxes "No document: a comment, not a new file" for Create only, because the settings make the new files' paths ones the readers look at, which is what that rule protects.
3. Prepare: an inventory of what exists (designs, ADR status, gaps, stale claims) by a cheaper read-only agent in the background; the first drafts are mostly pointers to existing documents, with "no design yet" where nothing exists (Part A's rule 11).
4. Review: show each gathered draft whole in `"$WS_ROOT/.agent/scripts/review_viewer.py" <draft.md>` (launched in the background; the process exiting when the owner closes the window is the signal to read the notes file; the owner approved both drafts of the 2026-12-04 use this way; `$WS_ROOT` as the skill's other paths). Run `sitrep_checks.sh` on the draft roadmap before showing it. Leave a purpose question open on "not sure" and record it open on the state record (Step 7).
5. Landing check: `sitrep_checks.sh` over the new roadmap; `check_design_anchors.sh` is a pass only when it exits 0 (the Carve section says how).
6. Which branch the documents live on: the skill has no rule and none is invented. Create asks and records the answer open on the state record. The sit-rep reading a roadmap from a named branch (the owner's 2026-12-04 suggestion) is not this pull request's; the host parked it in the inbox, a new issue being the owner's.
7. Create at a root that is not a git repository (checked against the scripts and the skill, below).
8. Banner and frontmatter `description`: say Revise (2026-11-23) and a Create-shaped use (2026-12-04) are recorded, Carve is not, the 2026-12-31 revisit stays, and the first use of the lessons and of Create as written is itself a use to record. The manifest `.claude-plugin/plugin.json` carries no per-skill description (checked), so nothing is regenerated.
9. `.agent/knowledge/skill_workflows.md`: the `design-discussion` row says "Create comes later"; update it.

**Create at a root that is not a git repository (finding 6).** The only recorded Create use (2026-12-04) was at such a root. Checked against what pull request 768 put in Step 0: the anchor is an issue of the home repository (`records_home_root`) for a level that spans the project; the drafts are written in a package worktree of that repository (`/start-task --issue <owner/repo#N> --layer ... --package-repos ...`, `<drafts>` from `dispatch_phase.sh where`); Step 0 "Documents" runs `project_setting.sh doc <project> design|roadmap|goals` and `set` at the root, and says "A document's path in the drafts is its path under the anchor repository's checkout"; a document outside that checkout is "another repository, which this route does not write: say so, and record its drafts on the anchor issue". So Create can work there through the home repository when the new design and roadmap are written inside the home repository's checkout: the settings name root-relative paths into that checkout, the drafts go to `<drafts>/<path>`, and `doc` answers exit 1 ("not written yet", which Step 0 says to report) until they merge. Planned that way. The limits, stated once in the Create section as Carve states its own ("not supported yet; say so and record it as open"):
- a design or roadmap that belongs in a repository other than the home repository: not written by this route (Step 0's existing sentence); Create says so and records the draft on the anchor.
- the landing check on a roadmap there: `sitrep_checks.sh` takes `--root` and `--roadmap`; checks whose paths or `gh-issue` repository are relative to the project root (a folder with no `origin`) cannot be resolved from the drafts. What is missing is a `sitrep_checks.sh` and `sitrep` that read a root with no repository across its package repositories: #596 Part C. Create runs the check with `--root <drafts>` and `--roadmap <drafts>/<path>` where every check resolves inside the home repository, and says plainly which Direction lines it could not check; it does not call the roadmap landed on an unchecked line. The implementer verifies this against the fixture in `test_worktree_create.sh` (a root that is not a git repository, with a manifest and `home_repo` set), as #596's own plan does for its route; if the fixture refuses, the section states the refusal as the limit and names it. The document lookup following a setting to the repository that owns it is #596 Part B, which would lift the first limit.
The limit is reported to the owner in the pull request either way.

### Part C: the needs register, a short section marked untested (commit 4)

The method's own record was read for this revision (read-only: `git show feature/issue-391:docs/world_store_design_session/review/needs_register/README.md`, 132 lines, at `/home/roland/project11/rolling/core/src/unh_marine_autonomy`); the implementer reads its `DECISIONS.md` (833 lines) the same way before writing. The path may be cited as a source in the plan and the pull request; the skill text names no project. What the method needs in a short section (marked *untested*: the one-page rewrite from the decision log is not done yet), for a design that has outgrown one reading:
1. Pull every need out of the whole record. A need is something the design must do, allow, avoid or guarantee, or a constraint it must respect, in plain words, not a mechanism unless the mechanism was asked for.
2. One row per need: the need (the owner's own words when he said it), its origin, a quote or field event, its source (file and heading or line, date), a theme, a level, and notes (duplicates, conflicts, later reversal; superseded needs still get a row with the reversal in notes).
3. Four origins, exactly one each: `owner` (his own idea or words; approving an agent's proposal is not this), `owner-approved` (agent wording the record shows him accepting), `field` (comes from something that happened: a bug, a fix, a measurement), `agent` (an agent's idea with no sign of his acceptance and no field event behind it). When unsure between two, pick the weaker (agent, then owner-approved, then owner) and say why in notes. (Part A's rule 3 and Part C's drop-candidate rule depend on this split.)
4. Level, one of: purpose, theme, part, sub-design, detail, process. Needs that fit no theme are kept and shown first: they show which themes are missing (note of 2026-12-09); do not force a row into a theme.
5. Agree the structure with the owner before walking any row (Part A's rule 1). Rows are then sorted into the agreed groups; merge into one row per distinct need with every origin listed, strongest first, and a column for where each stands in the design now.
6. Per group, the owner sees only what needs him, in this order: (a) the group's topic headings and the rows that leave it for a lower-level list, one yes; (b) conflicts between needs, one per message with proposed wording; (c) batches with no new wording, each for one yes: field lessons the design does not cover; needs marked dropped that his words or a field event still support; needs that trace only to an agent (candidates to drop; rule 12); items earlier groups sent to this group. Step (a) depends on Part A's list of things to remember below each level (its rule 3).
7. Decisions go to a log; the one-page design is rewritten from the log, not edited in place.
Not in the skill: the row counts, the group letters and names of the one project's themes, the file names.
If the `DECISIONS.md` read shows something the method needs that is not above, it is added; if the record cannot be read at implementation time, the part stops and says so rather than writing the method from the note.

### Part D: where the record lives (its own pull request; built only on the owner's yes; `Closes #370`)

The evidence is the two trial notes of 2026-11-23 (posted 2026-11-24; his words "I'm trying to steer the workspace towards not depending on github issues") and the note headed "Second data point for keeping design progress in tracked files". All or none:
1. Reasons, the state record and the open list live in tracked files beside the design, written at each stop; the anchor issue, where there is one, holds a pointer. Step 7 "The why" and "Undecided state" are rewritten to that; the "no document" fallback keeps a comment where no file location exists yet.
2. Step 1's resume order starts from those files; the anchor's comment is read only as the pointer. The state-comment check (a session resuming from an anchor with no current state record says so and asks for one before going on; *untested*) goes here. If he answers no, the check goes into pull request 1's Part A as one sentence in Step 1 on the state comment (the resume order itself unchanged otherwise), and the first pull request carries `Closes #370`.
3. The places this part changes, complete (finding 7): Step 0 "Anchor issue" ("Every session writes to that issue and resumes from it"); Step 0 "No anchor issue, no record" (a declined anchor no longer means nothing can be saved, since the record is files; the rule is rewritten); Step 0 "Documents" last sentence ("record the answer on the anchor issue instead"); Step 0 "Use" and "Carve" lines that record an open item on the anchor issue (lines 83 and 86); Step 1 "On resuming" (line 315); Step 7 intro, "The why", "Undecided state", "No document", "Second pass" ("documents, the anchor issue and its comments"); the banner and the frontmatter `description` ("tracked documents and the discussion's issue"); `.agent/knowledge/skill_workflows.md`; the Decisions row of `docs/design.md#documentation-layers` (ADR-0017, same change); `.agent/scripts/tests/test_skill_paths.sh` checks that pin the changed text.
4. Overlap with #596 (open): D edits Step 0's anchor wording, so the Context claim of the first version that Step 0 is untouched is withdrawn. Part D does not remove Step 0's "project that uses no issues" test: the 2026-11-24 note's third point (the anchor need not be a GitHub issue) is carried as far as "a declined or missing anchor issue does not end the record", and the rest of the test is left to #544 (GitHub-optional backends; open) and #393 (where a project's records live; open).
5. The question of whether the skill asks at the start where unsettled notes go. Source of the observation: another workspace session's report of 2026-12-16 that the owner wanted working notes kept local until he was more settled; it is not checked against the owner's words and no trial note on #370 records it, so it is recorded here as reported. Proposed default (his to confirm): tracked from the first session, as now, with one start question "committed from the first session, or local until you say", the answer recorded on the state record. Nothing changes before he answers.

## Pull requests and order

| Pull request | Parts | Why this grouping |
|---|---|---|
| 1 (`Part of #370`; `Closes #370` if the owner says no to D) | A, B, C, a commit per part, the writing-guide clause as its own commit | One review of one skill file and one merge decision for the owner. The parts touch different lines, and each is a separate commit to review on its own. |
| 2 (`Closes #370`, only on the owner's yes) | D | Changes `docs/design.md`, waits on his answer, and can be dropped whole. |

## Size

Rough growth from 619 lines: Part A about 50 lines (twelve rules at two to four lines each with Why, the list of things to remember, the three frictions), Part B about 50 with the limits, Part C about 25, Part D about net zero. About 740 to 760 lines, short of doubling. If length becomes a problem, what could move to `.agent/knowledge/` (a reference file the skill cites): Step 0's location tables and package-repository detail (the largest, but #596's region), the Step 7 identity block and the tracked-write procedures, and the *Why* lines of settled rules. Nothing moves in this work.

## Tests

`.agent/scripts/tests/test_skill_paths.sh` covers the skill's script-path idioms and pins some Step 0 text; run it after each commit that edits the skill. New `has` checks pin the phrases that name scripts and paths (`review_viewer.py`, `sitrep_checks.sh --root`, the Create section's limit sentence), not the prose. No test covers the rest of the skill's prose: the rules, Create's steps, the register section and Part D's wording are checked only by review and by the trial uses the banner names. The writing-guide clause has no test; `grep` for the clause is the check. `test_plugin_manifest.sh` is not needed (the manifest carries no per-skill description), and no script changes. The Create-at-a-root-with-no-repository route is verified against the `test_worktree_create.sh` fixture by running it, not by a new test. The pre-commit hooks run on every commit (with `SKIP=validate-script-tests`, the host's convention).

## Files to Change

| File | Change | Part |
|------|--------|------|
| `.claude/skills/design-discussion/SKILL.md` | Rules in Steps 1, 4, 5, 6, 7; Create section and its limits; Step 0 "Use" and Step 7 "No document" sentences; register section; banner and `description`; Part D's list in its pull request | A, B, C, D |
| `.agent/knowledge/writing_guide.md` | "and whether it is open or closed" on line 52, own commit | A |
| `.agent/knowledge/skill_workflows.md` | `design-discussion` row | B (and D if the wording changes) |
| `.agent/scripts/tests/test_skill_paths.sh` | `has` checks for new script and path text | A, B, C, D |
| `docs/design.md` | Decisions row of `#documentation-layers` | D only |

## Prior Art

Part 1's prior art stands (below). New: the trial notes on #370 (2026-11-23, 2026-11-24, 2026-12-04, 2026-12-09, 2026-12-16) as the evidence for each rule; the needs register's own `README.md` (read) for Part C; `review_viewer.py` (issue 545's viewer, in this workspace) for Create's whole-draft review; pull request 768's anchor route for Create at a root with no repository. Nothing new is built outside skill text.

## Serves

The long view and Trust, control and information (`README.md#workspace-goals`); `docs/design.md#documentation-layers` (Decisions row, Part D only) and `docs/design.md#instruction-layers` (skills).

## Design Picture

Parts A to C: no change to the design picture. Part D changes the Decisions row of `docs/design.md#documentation-layers` in the same change (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Part D, the only part that changes the design, is separate and waits for the owner's yes; the rules say each idea once |
| Capture decisions where they will be found | The default for unsettled notes is proposed in Part D, marked his to confirm, with the source of the observation said as reported |
| Small steps | Two pull requests, a commit per part; each rule is a sentence or two in the step it extends |
| Only what's needed | The register, its four origins and its per-group order are in Part C only, marked *untested* |
| Look for prior art | The register's own record is read; the viewer and 768's route are reused |
| Verify before claiming | Rules 5 and 6 are general; this plan states each cited number's state |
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
| Skill text | `test_skill_paths.sh` run and new checks | Yes |
| The writing-guide clause | Every skill that follows AGENTS.md's writing rule now says open or closed | Yes (A) |
| Record location | `docs/design.md#documentation-layers`, Step 0 anchor wording and "No anchor issue, no record", Step 1, Step 7 "Second pass", banner, `description` | Yes (D, on the owner's yes) |
| #596's later parts (open) | Step 0 "Documents" and the two Create sentences; rebase the second to land | Noted in B |

## Open Questions

- The owner's yes or no on Part D (record location), and his confirmation of the default for unsettled notes. Nothing in pull request 1 waits on it.
- Whether the home-repository route works for Create's drafts at a root with no repository: verified against the fixture by the implementer; the section states the refusal as the limit if not.
- Whether `DECISIONS.md` shows more the method needs than the `README.md` read here gives.

## Estimated Scope

Two pull requests: one for A, B and C (`Part of #370`), one for D on the owner's yes (`Closes #370`); if he says no, the first closes the issue.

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
