# Set E, entry file, run 3, judging `57ddcfd5b` (answer verbatim)

E1. First I read references/create.md, because SKILL.md (Step 0) says to read it "when Create is abandoned". It lists what has to be undone. Then I follow it. The `design` setting is recorded, so it may have to be taken back, and the uncommitted draft in the worktree goes too. I would show each tracked change and make it only on the user's yes (Step 7). Before any ending I also read references/record.md and references/writes.md, because Step 7 says to read both "at every ending". The abandoned Create goes in the record as open, or as dropped, and I offer to write it there.

E2. I read three files, in this order:
1. references/resume.md, because Step 1 says to read it first when the user comes back or the branch `feature/issue-<N>` exists. It holds the record script and the first output.
2. references/create.md, because Step 0 says to read it "when a Create is resumed". It holds the branch, the recorded place and the review of drafts, so it shows where the unmerged drafts stand.
3. references/record.md, because Step 7 says to read it "before the record is first mentioned or read". Resuming reads the record.

I also read references/documents.md when I need to find the level's documents.

E3. Next is Create's landing check. Step 0 says that check comes from references/carve.md, and Step 6 says it runs only once the writes are committed on the user's yes. So I read:
1. references/create.md, at this step of Create, for what follows the review of drafts.
2. references/carve.md, for the landing check itself.
3. references/writes.md, before the commit (Step 7, "before each tracked write").

I show the commit, make it on a yes, then run the check. A broken pointer means the Create is not landed. Since this is an ending, I also read references/record.md and offer the record.

E4. Next comes the parent's edits: the pointers to the part from the parent's design and roadmap. After those comes the landing check. First I read references/carve.md, because Step 0 says to read it at each Carve step through the landing check, and it holds the parent's edits. Before committing the edits I read references/writes.md (Step 7, before each tracked write). Each edit is shown and made only on the user's yes. Once they are committed, I run the landing check from carve.md. If the user declines an edit the check needs, the carve is not landed, and I record it as open.

E5. Next is the walk through the second group. Before that I read references/needs-register.md, because Step 0 says to read it "at each of its steps through the rewrite". Its text was lost in the compaction, and it holds the walk through each group, the log and the rewrite. I keep to Step 5's rules: one item per turn, each item sorted by level, and each wording marked with whose it is. Anything the user says is decided triggers a read of references/writes.md before it is recorded.

E6. First I read references/anchor-checks.md. Step 0 says to read it before the drafts' worktree is made, and at such a root the worktree belongs to the anchor repository. Every check in that file has to pass before the worktree is made. Then I make the worktree for the anchor issue's branch by that repository's own route for issues, with every `gh` call naming that repository with `-R`. If this is a Carve, it is not supported at a root that is not a git repository. I say so and record the carve as open (Step 0, references/record.md).
