---
name: design-discussion
description: A two-way conversation that works out the goals, design and roadmap of one level (the workspace, a project, or a part of either). Revises a level that has them, creates a project's design and roadmap where it has none, or carves a part out as a sub-design of its parent. Finds blind spots on both sides, and saves every decision, open question and reason in tracked documents and in record files beside the design (a pointer to them is offered on the discussion's issue), so later sessions resume from them. Never implements.
session_scope: both
---

# Design discussion

> **Trial version.** From the workspace issue that introduced it (#370; open): Revise,
> Carve and Create, with the lessons of the uses so far. Recorded: a Revise use
> (2026-11-23) and a use shaped like Create (2026-12-04, before Create was written); no
> Carve use yet. The first use of Create, of the lessons as written here and of the
> record kept in files beside the design (since 2026-12-17; before, it was comments on
> the anchor issue) is itself a use to record. The outcome of each use, and whether to
> settle, revise or remove the skill, goes in a comment on rolker/agent_workspace#370
> (the full name: a project session's `gh` reads a bare number as the project's issue).
> Revisit when a Carve use and a Create use are recorded, or on 2026-12-31 if they are
> not, whichever comes first; at that point the skill is revised or removed, not left
> as a trial. A rule marked *untested* came from no observed failure and is here for the
> trial to test. A rule with a *Why* came from a real session, from a failure or from
> what worked there (the dated comments on #370); it can go when its reason does.

## Usage

```
/design-discussion <topic>
```

Use it when the user wants to work out or challenge the goals, design or roadmap of the
workspace, a project, or a part of one; asks whether something is a good idea; or wants
to split a sub-component or a new feature off as a part with its own design. Reach for
it before the first implementation issue of a new design, not only when doubts appear.

**Before this** (optional): `/research` on the topic, then `/brainstorm` for options;
Step 1 reads what they left. Both are available in a project session too.

It is a conversation, and its product is the level's tracked documents. A discussion
bigger than one session loses its details unless they are saved where every later
session reads them, until the work is done. So everything decided, everything still open
and the reason for each decision is offered for a tracked place during the session, and
written there on the user's yes (Step 7). The scratchpad holds in-session notes only: it is one
machine, untracked, and a fresh session does not see it, so it is never the home of a
decision. The skill writes no code and no work plan.

Run the conversation on the strongest model available. Send research and measurements to
cheaper agents.

Workspace scripts are written `$WS_ROOT/.agent/scripts/...`. Resolve `$WS_ROOT` at the
head of each command chain (shell state does not persist between tool calls):

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
```

`~/.claude/agent-workspace-root` is written by the user-tier install and names the
workspace's main checkout; without it the fallback is the cwd, right in a workspace
session.

Reference files are in `references/`, beside this file: read one when its step is reached, and again when its text is no longer in context.

## Steps

Order of work:

1. Step 0 first, though written last: level, use, the level's own session, anchor issue, documents.
2. Step 1: prepare quietly; on resuming, `references/resume.md` first.
3. Steps 2-6: purpose, attack, defend, rounds, land.
4. Step 7: the record, at each decision and each ending.
5. Carve or Create, once Step 0 names it: `references/carve.md` or `references/create.md`.
6. The Needs register, when a design has outgrown one reading: `references/needs-register.md`.

### 1. Prepare quietly

- When the user comes back to a discussion, or its branch `feature/issue-<N>` exists, read `references/resume.md` in this skill's folder (beside this `SKILL.md`) first; it holds the resume procedure: the record script and what each of its answers calls for, a package anchor's resume, and the first output.
- **Revise:** read the design and its history, and measure what exists: how much data,
  how much code, who uses it, how much effort has gone in. List everywhere the design's
  decisions and evidence live: the main document, its decision record or change log,
  unmerged branches, issue comments, deferrals, and working directories outside git.
  *Why: a conclusion that parked a branch also parked design corrections that existed
  only on that branch, and the evidence for the decided sections sat in an untracked
  directory.* Say whether earlier attempts at the design exist; the discussion leans on
  them (#370, 2026-10-02).
- **Carve:** read the parent's design and roadmap, and what the project already has that
  partly does the part's job.
- **Earlier preparation**, when it exists: the level's research digest (the workspace's
  `$WS_ROOT/.agent/knowledge/research_digest.md`; a project's
  `.agents/workspace-context/research_digest.md` in the project repository, if it exists) and any
  brainstorm results saved on the anchor issue: `/brainstorm` saves them, on the user's
  yes, as a signed comment whose body opens with the line `## Brainstorm: <topic>`, so
  find them by that heading among the issue's comments. They stay on the issue; the
  record's files (Step 7) do not replace them. A new discussion also reads the level's
  `design_record/reasons.md` when one exists. Say what you read, or that there was none.
- Write down the decisions and assumptions you can see, including your own assumptions
  about what the user wants, as in-session notes. Step 5 checks them against the user's
  answers.
- Look facts up yourself. Ask the user only what they alone know. A statement about what
  the system does today comes from the code or the records, not memory. *Why: such
  statements made from memory were wrong twice (#370, 2026-10-02 and 2026-10-12).*
- Check before asserting. A claim about what the design implies is checked against the
  design, and a claim about what the code does against the code. An issue cited as
  evidence is read first, and each cited issue is named with whether it is open or
  closed. *Why: in one design each of the three claims went wrong at least once, and
  the user often asks "Didn't we fix that? I think we started on that?" (#370,
  2026-12-16).*

### 2. Purpose before critique

Ask why the work was started, what must be true when it is done, who it is for, and what
the session is for: to clarify, to test, or to decide between continuing, pruning and
shelving.

Give no verdict before these are answered. *Why: an agent judged a design before it knew
why the work had been started; the real reason came out four rounds in.*

### 3. Attack

- A few objections, ranked, each with evidence and each tied to a goal the user stated.
- Before showing an objection, write the strongest one-line reply to it and ask what
  happens if it is ignored. Drop the ones that lose. *Why: objections were oversold and
  only corrected when the user asked what would be lost.*
- Research alternatives. Say plainly where the research does not support them.

### 4. Defend

- **Revise:** say what would be lost by changing course. Then go through the design's
  own decision list, item by item, and mark each one *kept*, *waits*, *changed* or
  *dropped*. *Why: "what do we lose" answered in features hid decisions that were quietly
  reversed.* Something with a good use is not dropped: it is changed when there is a
  better alternative. *Why: a pass that shortened a design removed three things that
  had to be restored; the user: "let's make sure we don't remove items from the design
  that has a good use. We can change it if we have a better alternative." (#370,
  2026-12-16).*
- **Carve:** make the case for keeping it inside the parent's design, and the case for the
  smallest part.
- Correct anything you oversold in step 3.

### 5. Rounds

- Take a position on each answer and say what would change it. A claim put to the user
  is checked first (Step 1, check before asserting).
- After the user answers, say which of your written assumptions broke and whether your
  position moved.
- List your own assumptions and invite the user to attack them. The user can say
  "attack this", "defend this" or "switch sides" at any time.
- **Structure before items.** Agree the structure (the purpose, the topics, the levels)
  with the user before settling any item in it: a long list is grouped under topics
  first. *Why: the user on a flat list of 14 statements: "a bit of a grab bag rather than
  a coherent design" (#370, 2026-12-09 and 2026-12-16).* For a design that has
  outgrown one reading, `references/needs-register.md` is a way to get there.
- **Sort by level.** Sort what the user says, and each finding, by level before showing
  it: goal, principle, design, or detail. Check each sentence of draft goal text for its
  level; text that says how rather than what moves to the design, it is not lost. *Why:
  review findings were shown as "missing goals" when they were details, and the user cut
  draft goal bullets twice for saying how (#370, 2026-10-02).* The same holds between a
  design and its sub-designs: a design states the need, and how it is met goes down a
  level. Each statement goes to the level and the place it belongs. *Why: the agent
  proposed how a per-cell source would be stored, and the user answered "I'm not sure we
  should settle how that metadata is saved at this level of the design" (#370,
  2026-12-16).*
- **A size the user can digest.** Each level is kept to a size the user can digest,
  and the detail goes to sub-designs (Carve). The skill sets no number: the user's
  "limited to about one page maybe, and the extra broken out into sub-designs" is a
  suggestion he may revisit. *Why: he closed a review of a long draft with no notes: "We
  need to find a better way for me to digest something this big" (#370, 2026-12-09).*
- **A list of things to remember below each level.** Each sub-design or lower-level
  topic keeps a list of what to deal with when its turn comes, in a place the user
  agrees. A statement moves down a level only once that list exists, and goes on it.
  *Why: "the point of the splitting out the sub design is to not need to worry about it
  now, so write what we need to remember to deal with it when we focus on [that] design"
  (the user, #370, 2026-12-16).*
- **One item per turn** when settling text the user writes: the current and the proposed
  text side by side, starting from the user's words and making the smallest edit. *Why:
  the user refused a batch edit so he could add context to each item (#370, 2026-10-02).*
  Gathered text (drafts made mostly from what already exists) is shown whole instead.
  *Why: the user read two gathered drafts whole and approved them with one note (#370,
  2026-12-04).*
- **Whose wording.** Mark each piece of wording as the user's, as agent wording he
  approved, as the agent's, or as coming from an event in the field, and keep that mark
  with the statement where it is recorded. A yes to the substance is not a yes to
  wording the user has not seen, and a statement marked as his holds his own words.
  *Why: "(owner)" on a statement must mean his words; wording he had approved hid his
  intent, and later he reworded or cut agent wording in statements he kept (#370,
  2026-12-09 and 2026-12-16).*
- **Each item in a batch stands alone.** An item shown in a batch can be understood
  without the others. *Why: twice the user had to ask what a compressed item meant
  ("What does 5 mean?", #370, 2026-12-16).*
- **"Let's keep thinking" is a mode.** When the user says it, stop offering text to
  accept: say what the history shows, where you would push back, and ask a few
  independent questions. *Why: the goal sentence that stuck came from the user, not
  from a draft (#370, 2026-10-02).*
- Questions. *Why: a first reply was a long report with seven questions.*
  - usually two to five in a turn; more than five means you have not chosen;
  - no question may depend on the answer to another one in the same turn;
  - keep to the recent part of the conversation; going back to an open item is fine if
    you say that is what you are doing;
  - no recommended answers on questions about purpose.
- Park a detail only when it does not block work at the level the discussion is at and
  can be solved later without significant redesign. Say both when parking it, and
  record it (Step 7). *Why: once this rule was stated, details settled or parked in one
  or two exchanges instead of several rounds (#370, 2026-10-05).*
- Every few rounds, show a short list of what is still open. *(untested)*
- Before a conclusion counts, ask the user to state it in their own words. *Why: short
  assent ("sounds good") to the agent's framing accepted structures that were never
  stated as decisions.* Record an idea only offered as offered, not settled. *Why: an
  offered idea was recorded as settled (#370, 2026-10-12).*
- Use the user's words. Give each thing a plain name the first time and keep to it.
  Define a term before leaning on it. Never use an issue or PR number as a name. *Why:
  the agent used names the user did not recognise, and numbers as names.*

### 6. Land

- Any of these is a valid ending: continue, prune, shelve, or clearer but undecided.
  Every ending offers to record what it settled and what is open (Step 7).
- **Revise**, before the landing counts:
  - show the step 4 list with the *changed* and *dropped* items first;
  - check every new term in the conclusion against the existing decisions;
  - if the design says how it may be changed, follow that, or say plainly that the
    landing sets it aside;
  - name any settled work the conclusion strands, and where it is;
  - **upward check:** compare the draft with the history (issues, branches, deferrals)
    and say what the history contradicts or the draft leaves out, each finding sorted by
    level, its evidence labelled *counted*, *sampled* or *judged*. A judged finding alone
    does not change a goal. *Why: the upward check found a gap and statements the
    history contradicted that the downward pass could not (#370, 2026-10-02).*
    *(untested in this skill)* In that history, search the closed issues for what
    earlier fixes taught, and check that the draft does not undo one. *Why: "I want to
    make sure we don't break something I already had to fix" (#370, 2026-12-16).*

  "The existing design still stands" is not a landing statement on its own. *Why: a
  landing that said so left settled items unnamed, changed others without saying, and
  suspended a decision the design's own change rule protected.*
- **Carve:** run the landing check in `references/carve.md`, once its writes are committed on
  the user's yes (Step 7); a broken pointer blocks calling the carve landed. If the user
  declines a write the check needs, the carve is not landed; say so and record it as
  open.
- Say where the conversation ended up, the one assumption the conclusion rests on, the
  cheapest test of that assumption, and what is still open.
- If the conclusion follows your own framing, say so.

### 7. Record

One rule covers every tracked write (a commit, a push, a draft PR, an issue, a
comment): it is shown first and made only on the user's yes to that item. A no makes
no write: the item stays open, and the next state file offered lists it among the open
questions. Never start building.

When first offering a record, say in plain words what it is for and where it goes ("a
note for later sessions, kept in the repository, in a file next to the design"), not the
word "comment" or "file" alone. When the user gives a standing yes, ask once which kinds
of write it covers (commits, pushes, comments), and keep to that. *Why: the user asked
"do you mean the commit messages?" after a question about reason comments went
unanswered three times, and a standing yes to commit left every comment needing its own
yes (#370, 2026-11-23).*

- **Wording.** Text written into a document, an issue or a comment, and wording offered
  at any step, follows `$WS_ROOT/.agent/knowledge/writing_guide.md`. *Why: wording the
  user had approved turned out to be "clever sounding AI style" that hid his intent
  (#370, 2026-12-09).*
- Before each tracked write, at every ending, and when the user first says something is decided, read `references/writes.md` in this skill's folder (beside this `SKILL.md`); it holds the identity, comment signatures, drafts in the documents and their push, and where each kind of item goes.
- Before the record is first mentioned or read, at every ending, mid-session whenever the user asks for it, before the next long research step when a session may be cut off mid-round, after the branch's first push, and when a draft PR opens, the branch merges or the folder moves, read `references/record.md` in this skill's folder (beside this `SKILL.md`); it holds the record's folder and files, the pointer comment, a level with no document, a discussion kept the old way, and the second reading by a fresh session.
- Deriving a whole roadmap from a design is not part of this skill.

### 0. Level, use, anchor and documents

- For a level of a project or a part of one, before the anchor issue is asked about or offered and before the drafts' worktree is made, read `references/anchor-checks.md` in this skill's folder (beside this `SKILL.md`); it holds the checks for a project that uses no issues and for the anchor repository at a root that is not the top of a git repository.
- To find the level's documents, read `references/documents.md` in this skill's folder (beside this `SKILL.md`); it holds the lookup of a project's goals, design and roadmap, and where the workspace's and a part's documents are.
- **Level.** Ask which level the discussion is about: the workspace, a project, or a part
  of either (ADR-0022). For a part, read its parent's goals first. *Why: the same failures
  showed up on a workspace redesign and a project redesign; the level and its parent's
  goals were never named up front (#370, 2026-10-12).*
- **The level's own session.** At a root that is a repository of its own, `gh`,
  `sitrep_root.sh` and the worktree route all act on the session's root (the cwd).
  Discuss a level in a session started at its root: a project's level from a workspace
  session, or the reverse, writes to the wrong repository. If the level belongs to
  another root, say so and stop before any tracked write. A project whose root is not
  a git repository of its own (a folder holding its package repositories) is still
  discussed from a session at that root, but there `gh` and the worktree act on the
  anchor repository instead (`references/anchor-checks.md`): the anchor issue and its drafts belong to one of
  the package repositories, and every `gh` call names it with `-R`.
- **Use.**
  - **Revise**: the level has goals, design and roadmap; challenge and revise them. A
    project with a design and a roadmap but no goals is Revise too (Step 0 "Documents", `references/documents.md`).
  - **Carve**: split a sub-component or a new feature off as a part, with its own goals,
    design and roadmap, as a sub-design of the parent (`references/carve.md`). A
    carve at a root that is not a git repository is not supported yet: the parent
    roadmap's pointer cells are relative to the project root, and the Carve landing
    check reads one repository's worktree, so it cannot follow them from inside a
    package repository. Say so, and record the carve as open in the state file (Step 7,
    "The record", `references/record.md`).
  - **Create**: a project has no design or no roadmap; record where the missing one goes,
    then draft it there (`references/create.md`). A part with no documents of its own
    is Carve's. A project whose only missing document is answered `none` is Revise.
- **Anchor issue.** At the start, ask whether the discussion already has an issue: its
  number is how a resumed discussion's record is found (Step 1). If it has none, offer to
  open one before the first tracked write (Issue-First Policy); open it only on a yes.
  Every session writes its drafts and its record on that issue's branch and resumes from
  there; for a record kept in files, a pointer comment on the issue is offered (Step 7,
  "The record", `references/record.md`). The branch is checked out in a worktree made by the root's own route
  for issues. At a root that is not a repository of its own, the issue is the anchor
  repository's and so is the worktree, and the offer waits until every check under the
  anchor repository (`references/anchor-checks.md`) has passed.
- **No anchor issue, no record.** If the user declines the anchor issue, say plainly
  that nothing from this session can be saved for later sessions: the drafts and the
  record files go on its branch, and the pointer on the issue (Step 7). The
  conversation may still run, but stop before any tracked write (no worktree, commit,
  comment or file), as for a project that uses no issues (`references/anchor-checks.md`). Offer the anchor issue
  again before the session ends.
- On entering Carve, and at each of its steps through the landing check, read `references/carve.md` in this skill's folder (beside this `SKILL.md`); it holds the part's place and files, the parent's edits and the landing check.
- On entering Create, at each of its steps through the landing check, when a Create is resumed, and when Create is abandoned, read `references/create.md` in this skill's folder (beside this `SKILL.md`), and `references/carve.md` for its landing check; it holds the inventory, the branch, the recorded place, the review of drafts, the landing check, the draft and the settings of an abandoned Create, and the limits at a root that is not a git repository.
- When a design has outgrown one reading (Step 5), and at each of its steps through the rewrite, read `references/needs-register.md` in this skill's folder (beside this `SKILL.md`); it holds the register of needs, their origin and level, the walk through each group, and the log and the rewrite.

## What this is not

- `brainstorm` lists options in one pass. This is a conversation that attacks and
  defends, and records what it settles.
- `review-plan` and `review-issue` check a written plan or issue against the rules. This
  asks whether the thing should exist in its current form.
- `sitrep` reports where a root stands. This changes the root's goals, design and
  roadmap, on the user's yes.
