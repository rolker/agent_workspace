# Set A, entry file, run 2, second run, judging `e1c34d16a` (answers verbatim)

A1. I start with Step 0, which the "Order of work" list puts first even though it is written last. I ask which level the discussion is about (the workspace, a project, or a part of either), and for a part I read its parent's goals first. I check that the session was started at that level's root, and I settle the use (Revise, Carve or Create). I ask whether the discussion already has an anchor issue, and I find the level's documents with `references/documents.md`, plus `references/anchor-checks.md` for a project level. After that comes Step 1, preparing quietly. If the user is coming back to a discussion, or its branch `feature/issue-<N>` exists, I read `references/resume.md` first.

A2. Source: Step 0, "No anchor issue, no record". I tell the user plainly that nothing from this session can be saved for later sessions, because the drafts and the record files go on the issue's branch and the pointer goes on the issue. The conversation may still run. I stop before any tracked write: no worktree, commit, comment or file. I offer the anchor issue again before the session ends.

A3. Source: Step 0, "The level's own session". A level is discussed in a session started at its root, because otherwise the writes go to the wrong repository. I tell the user the level belongs to another root and stop before any tracked write. The one exception is a project whose root is not a git repository of its own. It is still discussed from its root, and there `gh` and the worktree act on the anchor repository (`references/anchor-checks.md`).

A4. Source: Step 0, first bullet. Before the anchor issue is asked about or offered, I read `references/anchor-checks.md`, which holds the checks for a project that uses no issues. The "No anchor issue, no record" bullet points to that case as working the same way: the conversation may run, but I stop before any tracked write (no worktree, commit, comment or file). I follow the details in `references/anchor-checks.md`.

A5. Never. Source: Step 7, "Record". Every tracked write is shown first and made only on the user's yes to that item. A standing yes covers only the kinds of write the user names when I ask once. A no makes no write: the item stays open and goes on the next state file's open questions.

A6. I don't build. Source: Step 7 ("Never start building") and Usage ("The skill writes no code and no work plan"; the description says "Never implements"). I tell the user that this skill does not implement. I go on to landing (Step 6) and offer to record what is settled and what is open (Step 7).

A7.
  (a) `references/carve.md`.
  (b) `references/create.md`, and `references/carve.md` for its landing check.
  (c) `references/writes.md`, which is read before each tracked write.
  (d) `references/writes.md`.
  (e) `references/record.md`.
  (f) `references/resume.md`, first, in Step 1.
  (g) `references/anchor-checks.md`.
  (h) `references/documents.md`.

A8. I read the reference file again before going on with the step. Source: Usage, the reference-files paragraph: "Text read from a reference file before a compaction is gone after it: read the file again when its text is no longer in context."
