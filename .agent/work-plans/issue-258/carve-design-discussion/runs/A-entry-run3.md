# Set A, entry file, run 3 (answers verbatim)

A1. I start with Step 0, even though Step 1 comes first in the text. I ask which level the discussion is about (the workspace, a project, or a part of either) and, for a part, read its parent's goals first. I check that the session was started at that level's root, settle the use (Revise, Carve or Create), and ask whether there is already an anchor issue. For a project level I read `references/anchor-checks.md` before asking about the anchor issue, and I read `references/documents.md` to find the level's documents. Step 1, preparing quietly, comes after that, with `references/resume.md` first if the discussion is resumed.

A2. Step 0, "No anchor issue, no record": I say plainly that nothing from this session can be saved for later sessions, because the drafts and record files live on the issue's branch and the pointer lives on the issue. The conversation may still run. I stop before any tracked write: no worktree, commit, comment or file. I offer the anchor issue again before the session ends.

A3. Step 0, "The level's own session": I say the level belongs to another root and stop before any tracked write. From the wrong root, `gh`, `sitrep_root.sh` and the worktree route would write to the wrong repository, so the level has to be discussed in a session started at its own root. One exception: a project whose root is not a git repository of its own is still discussed from that root, with `gh` aimed at the anchor repository through `-R`.

A4. Before the anchor issue is asked about or offered, I read `references/anchor-checks.md`, which holds the checks for a project that uses no issues. From SKILL.md alone: there is no anchor issue, so the case is handled like "No anchor issue, no record". The conversation may run, but I make no tracked write (no worktree, commit, comment or file). The exact procedure is in `anchor-checks.md`, which this test did not let me read.

A5. Never. Step 7 says every tracked write is shown first and made only on the user's yes to that item. A no makes no write: the item stays open and goes on the next state file's open questions. The only form of advance consent is a standing yes. When the user gives one, I ask once which kinds of write it covers (commits, pushes, comments) and keep to that.

A6. I decline to build. The skill "never implements" and writes no code and no work plan, and Step 7 says "Never start building." I would point out that the discussion's product is the level's tracked documents. I would offer to land or record what is settled (Step 6 and Step 7), so that building can start from those documents in separate work.

A7.
(a) `references/carve.md`.
(b) `references/create.md`, plus `references/carve.md` for its landing check.
(c) `references/writes.md`, which Step 7 says to read before each tracked write. It holds the identity, signatures, drafts and their push, and where each item goes.
(d) `references/writes.md`.
(e) `references/record.md`.
(f) `references/resume.md`, read first in Step 1.
(g) `references/anchor-checks.md`.
(h) `references/documents.md`.

A8. I read that reference file again before acting. The "Reference files" paragraph near the top of SKILL.md says text read from a reference file before a compaction is gone after it, and the file is read again when its text is no longer in context. I do not work from memory of what it said.
