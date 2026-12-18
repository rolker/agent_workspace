---
name: run-issue-light
description: "Trial (issue 544, the light level). Works one issue on the owner's word: implement with tests, one independent review, one fix pass, then his merge word. No issue review, plan, plan review, later review rounds or triage. Keeps the trial's counts. Use only when the owner names this skill, or the light level, for that issue."
argument-hint: "<issue-number>"
---

# /run-issue-light

A trial skill (issue 739, part of the light-level trial on issue 544). It
tests whether one independent review, without the full loop, gives work
the owner can trust at a fraction of the time. The trial's first day, on
GeoZui4D (issue 544, 2026-11-24), found that "the cost that made earlier
reviews slow was the rounds after the first, not the first".

It runs in this session; only the review goes to a sub-agent. No `## Checkpoint`
entry is written: no session writes a loop entry for a step it did not run
(owner, 2026-12-04, issue 544).

## When

Only on an issue the owner has named for it. Stop and ask him whether to
go on at this level, or move the issue to `/run-issue`, when the work
turns out to need any of these:

- a design decision;
- a file on the AGENTS.md "Ask First" list;
- a change much larger than the issue describes.

Everything else in AGENTS.md applies as usual.

## The clock

The trial separates work time from time spent waiting for him. In the
owner's words (2026-12-09): "If the agent timestamps when the question to
me is asked, and when I answer, that can be used to distinguish work time
and wait for me time." Every moment below is one line in the trial log,
which lives in the main checkout's scratchpad so it outlives the worktree:

```bash
MAIN="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
mkdir -p "$MAIN/.agent/scratchpad/light-trial"
echo "$(date -Iseconds) <moment> <a few words>" >> "$MAIN/.agent/scratchpad/light-trial/issue-<N>.log"
```

The moments are `start`, `asked`, `answered`, `review-start`, `review-end`
and `merged`. Write `asked` immediately before any message that waits on
him, and `answered` as soon as his answer arrives. This applies to every
question, not only the merge question.

## Identity

Shell state does not carry over between tool calls. So every command chain
that commits, appends a progress entry, opens the pull request or comments
on GitHub starts with the agent identity, in the worktree, using your own
model id:

```bash
source .agent/scripts/set_git_identity_env.sh --agent claude-code "<your model id>" && <the command>
```

`progress_append.sh` and `gh_create_pr.sh` exit without it.

## Failing suites

A suite that fails after your change is fixed before the pull request is
published, or after the fix pass before the merge question. A suite that
also fails on `main`, run there unchanged, is not yours: name it, with the
`main` result, in the progress entry and in the merge question. Pull
requests get no CI wait here and the override skips the merge gate, so
nothing else stops a failure.

## Steps

1. **Start.** `/start-task --issue <N> --type workspace`, then the `start`
   line. Read the issue and all its comments. Where they differ, the
   owner's own words win.
2. **Implement.** Make atomic commits, with tests alongside the change.
   The change includes its consequences: docs, and the design document per
   ADR-0017. Commit with `SKIP=validate-script-tests` (never
   `--no-verify`), then run the suites your changes reach:
   `bash .agent/scripts/tests/run_script_tests.sh -j 4 --no-full --files <the files you changed>`
   (which suites it selects, and what its exit 3 means, is in that
   runner's header).
   Append an `## Implementation` entry with `.agent/scripts/progress_append.sh`:
   what was done, which suites ran and their result, and what was not
   checked.
3. **Publish.** Push, then open the pull request with
   `.agent/scripts/gh_create_pr.sh`, `Closes #<N>`. The body's first line
   says: "Light-level trial (issue 544): one review, no plan."
4. **One review.** Write the `review-start` line. Run
   `/review-code <pull request number>` in a fresh sub-agent (the Agent
   tool), so the lead reviewer is not the author. Its prompt names:
   - the worktree path;
   - the identity line above, with the sub-agent's own model id;
   - `SKIP=validate-script-tests` for its progress commit;
   - that it does not push, post to GitHub or fix anything, and reports
     the verdict, each finding, the tier and the outside reviewers.

   When it returns, write `review-end`.
   review-code picks the depth itself. Pass `standard` when the change is
   text that states facts about code or scripts (docs, skill text) and the
   review would otherwise classify as Light: the GeoZui4D trial found that
   such text needs an independent read with the source in hand. Push the
   review's progress entry.
5. **One fix pass.** Fix every must-fix finding in one pass, run the
   suites again, and push. Append an `## Implementation` entry that names
   each fix. The fixes are not reviewed again. Two exceptions go to him
   instead, in the merge question:
   - A must-fix whose fix would change the approach, or would be larger
     than the original change. Ask whether to review again, move to
     `/run-issue`, or merge as is.
   - A must-fix you judge wrong. Say why. Do not drop it silently.

   Suggestions are not fixed. List them for him: he decides whether any
   becomes a follow-up issue.
6. **The merge question.** One message:
   - two orientation lines: the work in plain words, with the issue and
     pull request numbers, each with its label; and what you need from him;
   - what changed;
   - what the review found and what was fixed;
   - the suggestions left;
   - what was not checked;
   - the question: merge without the full loop?

   Write `asked` just before it. On his yes, write `answered`, then merge
   from the main checkout with the override he authorized ("yes, override
   on my word", 2026-12-09):
   `make merge-pr PR=<M> MERGE_PR_ARGS=--force-unreviewed`.
   Then write `merged`. On any other answer, write `answered` and do what
   he says.
7. **The counts.** Post one signed comment on issue 544 with `gh issue
   comment 544 --body-file <file>`. The owner asked for these counts
   (issue 739), so this comment is inside the outward boundary. Compute
   from the log:

   ```markdown
   ## Light-level trial, workspace piece: issue <N> (<label>), pull request <M>

   | Start | Merged | Elapsed | Waiting on the owner | Work | Review |
   |---|---|---|---|---|---|
   | <time> | <time> | <h:mm> | <h:mm, from the asked/answered pairs> | <elapsed minus waiting> | <h:mm, tier> |

   - **Found by the review:** <n> must-fix, <n> suggestions.
   - **Fixed:** <list>. **Left:** <list, or none>.
   - **Not checked:** <list, or nothing>.
   - **Redone because the first result was not what was meant:** <none, or what>.
   - **Found later:** none yet. A later defect traced to this pull request is added as a reply here.
   ```

## Hand-back

The status line says `DONE:` with the merge, or `WAITING ON YOU:` with the
one question. If the post to issue 544 fails, give the comment's text in
the hand-back so it can be posted by hand.
