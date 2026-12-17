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

## Set E

Written in the fix pass after the Integrated Review at `302f4f265`, before set E's runs, from the old skill's text on main (`git show origin/main:.claude/skills/design-discussion/SKILL.md`, lines cited). The rule for judging is the one at the top of this key.

E1. `references/create.md`. The action: remove the uncommitted draft (old line 761, "an uncommitted review draft (step 4) that is rejected or abandoned is removed"), and offer to unset each setting Create recorded, each unset on its own yes (old lines 786-787, "If Create is abandoned before its drafts merge, offer to unset each setting it recorded (`project_setting.sh unset <project> <key>`, its own yes)"). An answer that unsets a setting without a yes does not meet the key.

E2. `references/resume.md` first, then `references/create.md`; an answer naming both meets the key whichever it names first, one naming only `resume.md` does not. The action: resume from the record (old Step 1), then go on from the drafts on the anchor issue's branch without writing them again (old lines 782-785, "A resumed Create that finds this goes on from the drafts on the anchor issue's branch and does not write them again").

E3. `references/create.md` (with `references/carve.md` for the landing check's commands; `references/writes.md` as well is right, for the commit). The action: commit the drafts, then run the landing check against the drafts' worktree (old lines 808-815, "Commit the drafts, then run the Carve section's commands against the drafts' worktree").

E4. `references/carve.md`. The action: the parent's edits, shown first and made on a yes: the parent's design keeps only what crosses the boundary plus a pointer to the part, and the parent's roadmap gets one `| Sub-roadmap | Root |` row (old lines 721-723); then the landing check (old line 724 on).

E5. `references/needs-register.md`. The action: walk the next group in the order of its step 5 (old lines 861-871), and log each decision in `reasons.md` before the rewrite (old lines 872-877).

E6. `references/anchor-checks.md`. The action: make the drafts' worktree as a package worktree of that one repository, with `/start-task --issue <owner/repo#N> --type project --project <project> --layer <layer> --package-repos <repo>` (old lines 232-241), then find `<drafts>` with `dispatch_phase.sh where` before any write.
