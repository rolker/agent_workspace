## Step 7: the record

- **The record.** The reasons and where the discussion stands live in tracked files, in
  a folder `design_record/` beside the level's design file: `docs/design_record/` for
  the workspace, beside the file the `design` setting names for a project (for Create,
  the one just recorded), beside a part's `design.md` (a Carve's record goes beside the
  part's own design, not the parent's); beside the roadmap for a level with no design
  file; beside the design's path under `<drafts>` for an anchor in a package repository
  (Step 0, `references/anchor-checks.md`). *Why: "I'm trying to steer the workspace towards not depending on github
  issues" (the user, #370, 2026-11-23). In an earlier design, files written at each stop
  let a session on another machine rebuild the design's state weeks later, when the
  issue and the pull request had stopped (#370, 2026-11-24). Asked whether the record
  should move to tracked files beside the design: "yes, move the record to tracked
  files" (the user, 2026-12-17).*
  - `reasons.md`, one per level: one entry per decision, added at the end, with the
    anchor issue's number (it tells two discussions' entries apart), the decision, its
    reason, the date, whose words it is (Step 5) and the document and section where the
    decided text now lives. When two discussions at one level both add entries, resolve
    the merge conflict by keeping both. It is the Decisions role's why
    (`docs/design.md#documentation-layers`): the design keeps the current picture only,
    so without it the reasoning is lost and later sessions reopen what was settled. A
    decision that is reversed has its entry revised in place; git keeps what it said
    before. *Why: "decisions can be revised", and rigid ADRs "have added friction in the
    past" (the user, #370, 2026-11-23).* When the decision is a rule, offer an ADR draft
    as well.
  - `state-<N>.md`, one per discussion, N the anchor issue's number, replaced in place
    at each write: where the discussion stands (the one-liner of Step 1, `references/resume.md`, first), the open
    questions and the options still in play, what was parked and why (with the lists of
    things to remember below each level, Step 5), and where the drafts are: the branch
    and the draft PR if there is one; for an anchor in a package repository, the base
    branch too (Step 1). It holds nothing git says better, such as whether a commit is
    pushed. Offer it at every ending, mid-session whenever the user asks, and before the
    next long research step when a session may be cut off mid-round *(untested)*. When
    the discussion ends, place each item still in it as "Where each kind goes" (`references/writes.md`) says, and
    offer to remove the file in the last commit: a state file is not history
    *(untested)*. An item with no place yet keeps the file.
  - Neither file holds the design's own text (an entry points to its section), a change
    log of the design, or anything the design itself may not say. Neither is an entry
    in the issue's `progress.md`: a `## Checkpoint` or any other entry on the anchor
    issue's timeline derails a later `/run-issue` on that issue, whose next phase is
    read from those entries.
  - The pointer. For a record kept in files, after the branch's first push, offer one
    comment on the anchor issue whose body opens with the line `## Design record: <level>`
    and says only the repository, the branch, the folder's path and the draft PR if there
    is one, then "The record is kept in these files; this comment only says where." When
    that changes (a draft PR opens, the branch merges, the folder moves), offer a new
    pointer, never an edit; the latest for the level wins. It is for a person reading the
    issue, and for a session whose `--dir` finds nothing (Step 1, `none`, `references/resume.md`). *(untested)*
- **No document.** If the level has no goals, design or roadmap, or a Revise target is
  missing (say, no Direction section), the conversation still runs: drafts and open
  questions go in the state file (above), not in a new document at a location no reader
  looks, and not only in the conversation. Until there is a design file or a roadmap to
  put the record beside, and for a document that belongs in another repository (Step
  0, `references/anchor-checks.md`), they go in a signed comment on the anchor issue instead, the reasons too, its body
  opening with `## Design draft: <document or level>`. When the state file is first
  written it takes in their open items, and it lists each such comment's link; a later
  comment's link goes into the state file at the same stop. Create is the one exception:
  once the setting naming the new file's place is recorded, the draft goes in that
  file (`references/create.md`).
- **A discussion kept the old way** (read only when Step 1 finds `none`, `references/resume.md`): there is no
  pointer for the level or `reasons.md` entry for issue <N> at `ref=`, and the issue
  holds signed comments from this skill not headed `## Brainstorm:`, `## Design draft:`
  or `## Design record:`. Those are its reasons, and the latest listing the open questions
  is its state; they are never edited, deleted or copied whole. Offer, on a yes, to move it to files:
  `state-<N>.md` written fresh from that state, and one `reasons.md` index entry for issue
  <N> linking the old reasons (the one exception to one entry per decision). On a no, it
  records as it did to its end: each reason and the state as signed comments on the anchor
  issue, each on its own yes, never half in comments and half in files. *(untested)*
- **Second pass.** On a prune or shelve landing, offer a second pass by a fresh session
  (or a different model) that reads only the tracked record (the documents and the
  record's files, above; for an old-way or `## Design draft:` record, its comments too)
  and the design's decision record, and reports what the record does not account for.
  *Why: a fresh session, asked only whether the note was a useful redirect, found most of
  what the discussing session had missed in one read of the history.*
- Deriving a whole roadmap from a design is not part of this skill.
