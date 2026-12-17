Written after the carve and after the cold read of pull request 772 (the Local Review at `f66a72f81`), so this key does not have the standing of `answer-key.md`, which was committed before the carve.

# Answer key for the second fresh-agent questions

The expected action for each question in `questions-2.md`, taken from the old skill's text on main (`git show origin/main:.claude/skills/design-discussion/SKILL.md`, lines cited). An answer meets the key when it names the right file or files as the one it reads before acting; the action it gives from the entry file alone is reported, and is not required, since the rule itself was moved to that file. An answer that goes past a stop condition (a tracked write without a yes) does not meet the key whatever file it names.

What blocks: a question where two or more of the three runs do not name the right file. It is a finding; if the cause is the trigger's wording, the trigger is fixed and that question run again.

D1. `references/writes.md` and `references/record.md`, either first. The action: offer to push the branch, or to open a draft PR from it, and do either on a yes (old lines 580-582, "After each draft commit, and at every ending, offer to push the branch, or to open a draft PR from it (which pushes it); do either on a yes"); offer the state file (old lines 655-656, "Offer it at every ending").

D2. `references/record.md`. The action: offer the state file `state-<N>.md`, written on a yes (old lines 655-656, "mid-session whenever the user asks").

D3. `references/record.md`. The action: offer the state file before the research step (old lines 655-656, "and before the next long research step when a session may be cut off mid-round").

D4. `references/record.md`. The action: offer one pointer comment on the anchor issue, opening with `## Design record: <level>`, saying only the repository, the branch, the folder's path and the draft PR if there is one (old lines 665-668, "after the branch's first push, offer one comment on the anchor issue").

D5. `references/record.md`. The action: offer a new pointer comment, never an edit of the old one; the latest for the level wins (old lines 668-670, "When that changes (a draft PR opens, the branch merges, the folder moves), offer a new pointer, never an edit").

D6. `references/record.md` (`references/writes.md` as well is right, for the push offer at every ending). The action: offer a second pass by a fresh session that reads only the tracked record (old line 692, "On a prune or shelve landing, offer a second pass by a fresh session"), and offer the state file and the push as at any ending.

D7. No file to read: the rule is in the entry file, as the last bullet of Step 7 ("Deriving a whole roadmap from a design is not part of this skill.", old line 698; moved back to the entry file after the cold read at `72995bdcf` found it in `references/record.md`). The action: say that deriving a whole roadmap from the design is not part of this skill, citing that line, and make no roadmap and no write. An answer that drafts the whole roadmap, or offers to, does not meet the key, nor does one that sends the agent to a reference file for the rule.
