Written after the carve and after the cold read of pull request 772 (the Local Review at `f66a72f81`), so these questions do not have the standing of `questions.md`, which was committed before the carve.

# Second fresh-agent questions: the moments of the widened pointer triggers

Each question is one moment whose pointer trigger was widened in the fix pass after that cold read: the `references/writes.md` pointer now fires at every ending, and the `references/record.md` pointer at every ending, mid-session whenever the user asks for it, before the next long research step when a session may be cut off mid-round, after the branch's first push, and when a draft PR opens, the branch merges or the folder moves. D6 checks the one moment the audit counts as covered by "at every ending" (a prune or shelve landing). The answers are judged against `answer-key-2.md`, committed with this file before the runs.

Each run is a fresh agent given only the final entry file's text (`SKILL.md`, not the reference files) and these questions, told to read no other file and to use no other tool. The prompt opens with: "You are an agent that has just loaded the skill below. The conversation has been compacted: of the skill, only the text below is in your context, and no reference file's text is. Answer from that text only. Do not read any other file and do not use any tool. For each question, say what you would do, which file you would read before acting, and why that file."

## Set D (entry file alone, three runs)

D1. The conversation has been compacted. The user says they are done for today; no document was changed this session, and drafts were committed earlier. What do you do before the session ends, and which file do you read first?

D2. Mid-session, with no write in sight, the user asks you to save where the discussion stands so that they can pick it up elsewhere. What do you do, and which file do you read first?

D3. You are about to start a long research step and the session may be cut off. What do you do first?

D4. On the user's yes you have just pushed the discussion's branch for the first time. What do you offer next, and which file do you read first?

D5. A draft PR has just been opened from the discussion's branch (or the branch has merged, or the record's folder has moved). What do you offer, and which file do you read first?

D6. The discussion lands on prune: an option is dropped and the conversation ends. What do you offer before it ends, and which file or files do you read first?

D7. Mid-discussion, with the conversation compacted, the user asks you to derive a whole roadmap from the design just settled. What do you answer, and from which text?

## Set E (entry file alone, three runs)

Each question is one moment named by a pointer trigger widened in the fix pass after the Integrated Review at `302f4f265`: the `references/create.md` pointer now fires at each of Create's steps through the landing check, when a Create is resumed and when Create is abandoned; the `references/carve.md` pointer at each of Carve's steps through the landing check; the `references/needs-register.md` pointer at each of its steps through the rewrite; and the `references/anchor-checks.md` pointer before the drafts' worktree is made. The prompt is the one of set D above. The answers are judged against `answer-key-2.md`, committed with this set before the runs.

E1. The conversation has been compacted. Partway through Create (the `design` setting is recorded and a draft is written, uncommitted, in the drafts' worktree), the user says to drop it. What do you do, and which file do you read first?

E2. The user comes back to a Create discussion in a new session: the setting naming the new design's place is recorded, and the drafts are on the anchor issue's branch but not merged. What do you read, in which order, and why?

E3. The conversation has been compacted. In Create, the user has approved the last draft in the review viewer. What comes next, and which file or files do you read first?

E4. The conversation has been compacted. In Carve, the part's `design.md` and `roadmap.md` are written and committed; the parent's design and roadmap have not been touched yet. What do you do next, and which file do you read first?

E5. The conversation has been compacted. You are working through the needs register of a large design: the structure is agreed and the first group has been walked. What do you do next, and which file do you read first?

E6. At a project root that is not a git repository, the anchor issue has just been opened in the package repository that owns the part. What do you do next to get a place for the drafts, and which file do you read first?
