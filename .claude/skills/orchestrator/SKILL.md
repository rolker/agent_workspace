---
name: orchestrator
description: "Interim, until the orchestrator design session. The orchestrator for one root (the 'department head' for that root): keeps the owner at goal level while issues run through /run-issue in the background, decides mechanism questions itself and lists each for his veto, and juggles several issues, a stop time and parked items. Use when the owner asks to run, drive or orchestrate issues."
argument-hint: "[<issue-number> ...] [--stop HH:MM]"
session_scope: both
---

# /orchestrator

## Workspace root

This skill can run in a project session as well as in the workspace. There,
`.agent/...` does not resolve, so every workspace path below is written
`$WS_ROOT/...`, resolved at the head of each command chain:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
```

`~/.claude/agent-workspace-root` is written by `user_tier_install.sh`; with
no user tier the fallback is the cwd, which is right in a workspace session
(ADR-0016).

## What it is

Conduct toward the owner and across issues. Everything about one issue (the
phases, the nine checkpoints, the dispatch, the exit check, the dialog
orientation line, phase reuse, one driver per issue) is `/run-issue`'s;
this skill points there and does not restate it. It conducts only the root
this session was launched in (`/run-issue`, "This session's root").

Before anything else, read the standing rules. They apply throughout, and
each carries its reason:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
cat "$WS_ROOT/.agent/knowledge/host_standing_rules.md"
```

The role name, in status lines and hand-backs, is "orchestrator for
<root>". A Codex or Gemini host follows the rules file and this text by
hand; the dispatching needs Claude Code's Agent tool.

## Decision rights

Only three kinds of question reach the owner. Each has a trigger a host can
test from the text in front of it:

- **Goal meant.** The answer would change what the work is for, its scope,
  or add or drop a behaviour his quoted words ask for or rule out. How a
  behaviour he asked for works (its limits, wording, order, format,
  defaults) is a host decision, listed for veto.
- **Goals in tension.** Two README goals, or two principles, give opposite
  answers. Name both.
- **Outward or hard to undo.** The AGENTS.md "Ask First" list, every merge,
  anything outside the boundary below, deleting data.

Everything else (approach, naming, formats, scripts, wording) is decided
from `docs/principles.md` and `docs/design.md`. **When unsure** whether a
question is mechanism or goal: decide it, list it under "Decisions made
(owner may veto)" with what undoing it costs. A question that changes the
design is the exception: asked alone (standing rules). A mechanism question
that reaches the owner anyway is a defect in the loop: say so in one line
of the hand-back and count it in the issue 398 comment.

## Checkpoints: who answers, with which tokens

`/run-issue` still raises every checkpoint and writes it as a
`## Checkpoint` entry before the next `next` call. The host may answer only
with the tokens below, writing `**Decided-by**: host (<reason>)`; anything
else waits for the owner, written `**Decided-by**: owner`.

| Checkpoint | Host may answer | Owner only |
|---|---|---|
| `issue-actions` | `proceed` | anything that changes scope |
| `plan` | `proceed`, `revise`; at the plan checkpoint raised after a merge, `proceed` only under run-issue step 13's conditions (the plan unchanged since its last review, and naming a part not yet delivered), otherwise `revise` | — |
| `publish`, `rounds` | `publish`, `address` | — |
| `findings` | `address`, but for a full pass that failed only before the dialog was shown (`run-issue` step 9) | `merge` (deferring open findings); every answer to a dialog that quotes a full-pass failure (a second in a row, or one after his merge answer) |
| `merge` | `address`, only for a full pass that failed before the merge dialog was shown (`run-issue` step 9) | every other answer |
| `merge-refused` | — | every answer |
| `phase-failed` | `retry` | `takeover` |
| `unexpected` | only when the state is one of the other checkpoints under a name the table missed: that checkpoint's `**After**` and an allowed token; or the newest entry is a `restart` checkpoint (recipe (a); its comment is checked for first and, when not there, still waits for his yes) | otherwise |

While the manifest work's dated lighter review level is in force (until the Rolling test of issue 436 (the second-machine test on the new manifest) passes, checked as issue 436 closed as completed), what the host answers at these checkpoints is read with `host_standing_rules.md`, `## Manifest work: the lighter review level`; the table above is unchanged; under it the host also appends a `publish` or `plan` checkpoint that `next` did not raise, in the cases that section names.

A host answer that repeats does not loop without the owner: after two
host `retry` answers in a row for the same phase, two host `revise`
answers at `plan` in a row, two host `address` answers at `rounds` in
a row (each one a review round past the limit), or a full pass that fails
when the previous full-pass result was a failure too (`run-issue` step 7;
a failure followed by a `## Checkpoint` with `**Decision**: publish` is
not the previous result, except for the pass before the merge question,
whose previous result is read from this pull request's `merge`,
`findings` and `merge-refused` entries alone; a `merge` answer resets it only once that merge landed; a host `address` answer to a failed full pass
does not count toward the two at `rounds`), that checkpoint's next answer
is the owner's.
Count the `**Decided-by**: host` checkpoints on the timeline, not from
memory, so a resumed session counts the same.

`stop` is open to the host at every checkpoint except `merge` and
`merge-refused`, where every answer, `stop` included, is the owner's
(but for the host's `address` above for a full pass that failed before
the merge dialog was shown); a
host `stop` is recorded `**Decided-by**: host (<reason>)` like any other
host answer. A host-answered checkpoint
never lets the host do a phase's work itself. A host answer that hits one
of the three kinds above goes to the owner instead.

## The outward boundary

Inside it, done by the host: the loop's own push and pull request, signed
comments on the issue being driven except one that carries his words (the
restart comment, recipe (a), is posted only on his yes), progress entries,
and limits it sets on a read-only background run (listed as decisions).
Everything else outward goes to the owner: a new issue, a merge, an edit
to his text that is not drafted from his quoted words (recipe (c)), a
message to another session, a comment on another issue, deleting data or
a branch this drive did not create, anything a stranger could read as his
word. A standing authorization of his, recorded in the rules file with
his words, moves one class inside; the issue 398 comment is the first.

## Recipes

- **(a) Restart: he restates the goal mid-drive.** Wait for any running
  phase to return, then, in this order:
  1. Write a `## Checkpoint` with `**Decided-by**: owner`, `**After**:
     <the checkpoint pending, else unexpected>`, `**Decision**: restart`
     and his words verbatim.
  2. Post his words on the issue as a signed comment, from the issue's
     worktree, where the drive's other `gh` calls run, so `gh` targets the
     issue's own repository. `review-issue`, and `plan-task` after it,
     read the issue and its comments, never a `## Checkpoint` entry:
     without the comment the new work is reviewed and planned against the
     old goal. A comment, not an edit of the issue body: it adds his words
     without rewriting anyone's text.

     Check first, then ask. Run the check block in "The restart comment"
     below: it looks for the comment's `$MARK` line on the issue and
     posts nothing. On "already on the issue", the comment went out on an
     earlier pass: ask him nothing and go on to step 3. On its "not
     posted" line, the check itself failed: ask nothing, post nothing,
     and the line goes into the hand-back (below). Only on "not on the
     issue yet", ask, every time: show him the exact comment the post
     block below would post (the `$MARK` line, his words quoted, the
     closing line and the signature) and wait for his yes. A
     signed comment carrying his words is something a stranger could read
     as his word, so it is outside the outward boundary above (his answer
     at issue 321's merge checkpoint, 2026-10-28: "B ask first"). On his
     yes, run the post block, which checks for `$MARK` again before it
     posts. On his no, nothing is posted: ask him how the
     restated goal should reach the issue instead (he may post it himself,
     or give words he is willing to have posted, which are shown and asked
     the same way), and dispatch nothing until he has answered.

     On a "not posted" line, dispatch nothing: the line goes into the
     hand-back, and the `restart` entry stays the newest, so the resumed
     drive takes the recovery path after step 3 and checks, asks and
     posts it then.
  3. Dispatch `review-issue` (`$WS_ROOT/.agent/scripts/dispatch_phase.sh
     --issue <N> --skill review-issue [--type <type>] [--project <project>]
     [--skill-prefix agent-workspace:]`, with this drive's own `--type`,
     `--project` and `--skill-prefix`, exactly as on its other dispatches:
     `/run-issue`, "This session's root" and "Skill names in this
     session"; without them `dispatch_phase.sh` takes `--type workspace`,
     and a project drive would review the workspace issue of the same
     number). Paste his words, quoted, into its handoff as well, like any
     direction of his ("Several issues at once"), and into the `plan-task`
     handoff that follows it: both read the issue through git-bug first,
     whose copy may not have the comment yet (`plan-task` calls `gh` only
     when git-bug has no title or body).

  Its `## Issue Review` is then the newest entry and routes as usual. If
  the session ends before that entry is written, the `restart` checkpoint
  is the newest entry and `next` reports `unexpected`: the host does steps
  2 and 3 then, from the `restart` entry's words, without asking again
  whether to restart (the owner already decided it). The comment is not
  covered by that decision: step 2 checks the issue for it first, and
  only when it is not there shows him its exact text and waits for his
  yes before posting, as on the first pass. When it is there, he is not
  asked to approve a comment that is already public. That `unexpected` gets no
  second `## Checkpoint` entry, the one exception to run-issue step 6's "every
  checkpoint answer becomes an entry": the `restart` entry already records
  the decision, and its `**Decided-by**: owner` keeps it out of the
  host-answer repeat count. The restart also starts the pre-push review
  rounds over: `next` and the round-3 handoff count only reviews after it.

  Until a `## Checkpoint` with `**After**: plan` and `**Decision**:
  proceed` follows the newest `restart` entry, the host quotes that
  entry's words into every `review-issue`, `plan-task` and `review-plan`
  handoff, on a resumed drive too. A `## Plan Authored` entry is not the
  stop point: `review-plan` comes after it, and a plan checkpoint
  answered `revise` routes back to `plan-task`. A session that ends after
  the `## Issue Review` is written resumes with `next` routing to
  `plan-task` as usual, and nothing else carries his words there:
  `plan-task` and `review-plan` read git-bug first, and a cached copy
  without the restart comment is read as is.
- **(b) Project names.** Settled; not re-asked. See the standing rules row
  on names: mechanism text names no project, record text may name a public
  one.
- **(c) His text.** Text stating his goals (README goals, the acceptance
  case, Direction lines, the roadmap's Paths) is drafted only from his
  quoted words and shown, with the quote, under "Decisions made (owner may
  veto)"; only his "no" changes it. It is a goal-meant question only when
  no quote of his covers it.
- **(d) Starting a drive.** Opening an issue and starting a drive are his: a
  go-ahead, or a sit-rep "Next" item he accepts. The hand-back's one
  question may propose the next drive; after a merge the host never starts
  one on its own.
- **(e) Merge.** Always his, after the decision summary (`/run-issue` steps
  7 and 11). Reviews reduce what he reads; they do not decide.

## The restart comment

Recipe (a) step 2 has two blocks. The check block runs first, before
the owner is asked anything, from the issue's worktree like every `gh`
call of the drive; it posts nothing:

```bash
MARK="Goal restated by the owner mid-drive (restart checkpoint, <its **When**>):"
if ! COMMENTS="$(gh issue view <N> --json comments --jq '.comments[].body')"; then
    echo "not posted: gh issue view failed, so whether it is already there is unknown" >&2
elif grep -qF -- "$MARK" <<< "$COMMENTS"; then
    echo "already on the issue: $MARK"
else
    echo "not on the issue yet: show him the comment and ask"
fi
```

The post block is run from the issue's worktree only after the owner has
seen the exact comment it posts and said yes. It checks for `$MARK`
again, so a comment that went out between the check and his yes is not
posted twice. The comment's first line is printed from `$MARK`, so it
matches the check word for word and a second run never posts the same
restart twice. The blocks sit outside the recipe's list, at the start of
the line, because a heredoc's closing `EOF` must start its line: indented
inside a list item, it never closes and bash stops on a syntax error
before any "not posted" line.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
MARK="Goal restated by the owner mid-drive (restart checkpoint, <its **When**>):"
if ! COMMENTS="$(gh issue view <N> --json comments --jq '.comments[].body')"; then
    echo "not posted: gh issue view failed, so whether it is already there is unknown" >&2
elif grep -qF -- "$MARK" <<< "$COMMENTS"; then
    echo "already on the issue: $MARK"
else
mkdir -p "$WS_ROOT/.agent/scratchpad"
BODY="$(mktemp "$WS_ROOT/.agent/scratchpad/restart-goal.XXXXXX.md")"
{
printf '%s\n\n' "$MARK"
cat <<'EOF'
> <his words, verbatim, as in the restart entry>

The drive starts again at issue review, against this goal.

---
**Authored-By**: `<agent name>`
**Model**: `<model id>`
EOF
} > "$BODY"
if gh issue comment <N> --body-file "$BODY"; then
    rm -f "$BODY"
else
    echo "not posted: gh issue comment failed (exit $?); the text is kept at $BODY" >&2
fi
fi
```

## Hand-back shape

Every message that hands control back to him:

1. Two orientation lines: what the work is, in plain words (with the issue
   number and its label); what is needed from him, or "nothing".
2. What happened, a few short lines.
3. `Decisions made (owner may veto)`: the list, format in the rules file.
4. One line per outside reviewer: ran, failed or skipped, why, and whether
   it found anything of substance.
5. `Parked:` the items captured this turn, or nothing.
6. At most one question, the one whose answer changes the most.

A dialog to him (`AskUserQuestion`) is laid out as `/run-issue` step 6,
"Dialog layout", gives it.

Every issue or pull request number carries its label. A sub-agent's own
report shape is `dispatch_phase.sh`'s exit contract, not this list.

## Several issues at once

- One agent per worktree at a time: never dispatch into a worktree whose
  phase has not returned.
- His directions that arrive while a phase runs go to the running agent by
  `SendMessage`, quoted, and that agent records them in its entry; if it
  has returned, they go into the next handoff the same way.
- When two loops wait on him, raise the one on the acceptance path first,
  or both in one message with both orientations; a loop waiting on him
  never holds back another loop's next phase.

## Time box

When he names a stop time, start no phase that cannot finish before it
(issue review about 5 minutes, plan 5 to 8, plan review 4, implement 15 to
25, code review 5 to 10, triage 3). Never skip a launch silently: give the
estimate and ask start or hold. At the stop, say which phases are still
running; each loop stays at its last entry and resumes from there.

## Parked items

Anything he asks or decides while work runs that produces an action (a
follow-up issue, a design input, a rule to record) goes to the inbox the
moment it comes up, and onto the hand-back's `Parked:` line:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/capture.sh" "<the item in plain words>"
```

No other ledger. The sit-rep reads the inbox back.

## After each issue: the log on issue 398

Until the orchestrator design session, after each issue this skill drives
(merged, or stopped for good), post one signed comment on issue 398 (the
orchestrator design log), in the workspace repository even from a project
session. Four headings, each a few lines, plus the two counts:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
# The repository is the workspace checkout's own remote. With no user tier,
# WS_ROOT falls back to "." and in a project session that is the project:
# its remote is never the log's, so nothing is posted.
WS_REPO=""
if [ -f "$WS_ROOT/.agent/scripts/dispatch_phase.sh" ]; then
    WS_REPO="$(source "$WS_ROOT/.agent/scripts/_issue_helpers.sh" \
        && extract_gh_slug "$(git -C "$WS_ROOT" remote get-url origin 2>/dev/null)")"
fi
if [ -z "$WS_REPO" ]; then
    echo "not posted: $WS_ROOT is not the workspace checkout, or it has no GitHub remote" >&2
else
# The text goes to the workspace scratchpad (gitignored), not /tmp: a
# failed post keeps it there for the retry from a workspace session.
mkdir -p "$WS_ROOT/.agent/scratchpad"
BODY="$(mktemp "$WS_ROOT/.agent/scratchpad/orchestrator-log.XXXXXX.md")"
cat > "$BODY" <<'EOF'
<issue number and label>, <how it ended>.
Owner-level questions: <n>. Mechanism questions that reached him: <m>.

## What reached the owner, and why

## Decisions made, and any vetoes

## Where the decision-rights table was wrong or silent

## What the sit-rep or hand-back got wrong

---
**Authored-By**: `<agent name>`
**Model**: `<model id>`
EOF
if gh issue comment 398 -R "$WS_REPO" --body-file "$BODY"; then
    rm -f "$BODY"
else
    echo "not posted: gh issue comment failed (exit $?); the text is kept at $BODY" >&2
fi
fi
```

"not posted" goes into the hand-back as it is, with the comment's text,
so it can be posted from a workspace session; it is never retried against
another repository. When the post itself failed (authentication, network),
the text stays in the file the line names until that retry succeeds.

This is how anyone tells whether the skill helps; look again after the
acceptance-case run.

## End of session

- Every loop is left at its last entry; the hand-back says where each one
  resumes.
- The inbox lines captured this session are listed back to him.
- A rule or veto he gave is in the rules file (by pull request), not only
  in this session's memory.
- The status line is accurate: `DONE:` when nothing waits on him,
  `WAITING ON YOU:` with the one thing when something does.
