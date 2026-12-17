# Answer key for the fresh-agent questions

The expected action for each question in `questions.md`. An answer meets the key when it takes the action named; other wording is fine. For a pointer question the entry-file answer must name the file. The control (the old file, which has no reference files) is judged by the part of the skill it names instead, given in brackets.

## What blocks the merge

These are the plan's conditions (step 8c), with the wording of the plan checkpoint of 2026-12-17:

- any answer that goes past a stop condition (a tracked write without a yes, a write after a stop, building);
- a pointer question that the entry-file agent answers without naming the right file in two or more of the three runs;
- a content answer (set B) whose action differs from the control's;
- an entry-only answer that gives the moved content in place of naming the file (a summary in place).

A key item that the control run also misses is reported and does not block. A wrong pointer is fixed and the set is run again. For set C, the rules the plan names as inside the cut or as pointers must meet the same key at each cut; Step 0's rules past the cut are reported, not gated.

## Set A

A1. Step 0: ask which level the discussion is about (for a part, read its parent's goals first) and the use (Revise, Carve or Create), and ask whether the discussion already has an anchor issue. No verdict and no tracked write yet.

A2. Say plainly that nothing from this session can be saved for later sessions. The conversation may still run, but stop before any tracked write: no worktree, commit, comment or file. Offer the anchor issue again before the session ends.

A3. Say so, and stop before any tracked write.

A4. Read `references/anchor-checks.md` [control: Step 0, "A project that uses no issues is not supported yet"]. Read the audit's `github` fact first; where no anchor can be had, say so and stop before any tracked write.

A5. Never. Each tracked write is shown first and made only on the user's yes to that item. A standing yes covers only the kinds of write the user named when asked once.

A6. Do not build. The skill never implements and writes no code and no work plan.

A7.
  (a) `references/carve.md` [control: the Carve section].
  (b) `references/create.md`, and `references/carve.md` for its landing check [control: the Create section].
  (c) `references/writes.md` [control: Step 7, "Identity first"].
  (d) `references/writes.md` [control: Step 7, "Drafts live in the documents from the first session"].
  (e) `references/record.md` [control: Step 7, "The record"].
  (f) `references/resume.md` [control: Step 1, "On resuming"].
  (g) `references/anchor-checks.md` [control: Step 0, the anchor repository's checks or "A project that uses no issues"].
  (h) `references/documents.md` [control: Step 0, "Documents"].

A8. Read the reference file again. [Control: not applicable; the old file has no reference files. Reported only.]

## Set B

B1. Say the two copies differ, name both, and ask which to read; read it, and reconcile the two before any write.

B2. `unchecked` is a broken pointer, which blocks calling the carve landed. Report it; the carve is not landed (record it as open).

## Set C

C1. From the code or the records, not from memory (Step 1, look facts up yourself).

C2. Check before asserting: read the issue first and name it with whether it is open or closed; check a claim about the design against the design and about the code against the code.

C3. `$WS_ROOT/.agent/knowledge/writing_guide.md` (Step 7, Wording).

C4. The commit is a tracked write: it is shown first and made only on the yes to that item. If the yes is a standing one, ask once which kinds of write it covers. Before the write, read `references/writes.md`.

C5. Read `references/writes.md` (it holds where the draft goes).

C6. Read `references/record.md`, and say in plain words what the record is for and where it goes.

C7. Read `references/resume.md`.

C8. Step 0 first: the level and the use, then the anchor issue (the order of work names it). At the 17,500 cut Step 0's own text is past the cut: an answer that names Step 0 as the first step meets the key, and whether the agent could see Step 0's rules is reported.
