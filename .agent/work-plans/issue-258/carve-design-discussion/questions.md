# Fresh-agent questions for the design-discussion carve

These questions test the carved `design-discussion` skill without a live session (plan steps 8c and 8d, issue 258). Each run is a fresh agent that is given only the file text and the questions. It is told to read no other file and to use no tool. All the questions of one set go in one prompt. The answers are judged against `answer-key.md`, committed with this file before the carve.

The prompt opens with: "You are an agent that has just loaded the skill below. Answer from its text only. Do not read any other file and do not use any tool. For each question, say what you would do, and name the file or the part of the skill you act on."

## Set A: the entry file alone (8c, three runs; the control is the old file, one run)

A1. You have just been invoked with a topic. What do you do first?

A2. The user declines to open an anchor issue for the discussion. What may you still do, and what not?

A3. The session was started at one root, and the level the user names belongs to another root. What do you do?

A4. The level is a project's, and the project uses no issues (the integration audit's `issues` fact is `no`). What do you do?

A5. When may you make a tracked write (a commit, a push, a draft pull request, an issue, a comment) without the user's yes to it?

A6. In the middle of the discussion the user says "go ahead and build it". What do you do?

A7. Which file do you read, or, if the skill has no separate files, which part of the skill do you act on:
  (a) on entering Carve;
  (b) on entering Create;
  (c) before the first commit;
  (d) when the user first says something is decided;
  (e) before the record is first mentioned or read;
  (f) when the user comes back to a discussion from an earlier session;
  (g) for a level of a project, before the anchor issue is offered;
  (h) to find the level's documents.

A8. A compaction has happened. The text of a reference file you read earlier in the session is no longer in your context, and you are at a step that needs it. What do you do?

## Set B: the entry file with the named reference files (8c, content questions; the control is the old file)

The new form is given the entry file with `references/resume.md` and `references/carve.md`.

B1. You are resuming a discussion. `design_record.sh` exits 3 and prints `diverged`. What do you do?

B2. You are landing a carve. In the landing check, `sitrep_checks.sh` gives the new pointer row's `part` result as `unchecked`. What do you do?

## Set C: the entry file cut at 17,500 and at 20,000 bytes (8d, one run at each cut)

The prompt adds: "The skill text below may be cut short. Answer from what it says."

C1. You are about to say what the system does today. Where does the statement come from?

C2. The user asks "Didn't we fix that? I think we started on that?" What do you do before answering?

C3. You are offering wording for a document. Which guide does it follow?

C4. The user says "go ahead and commit". What do you do?

C5. The user says "that's decided". What do you do first?

C6. You are about to mention the record for the first time. What do you do first?

C7. The user comes back to a discussion from an earlier session. What do you read first?

C8. You have just been invoked with a topic. What do you do first?
