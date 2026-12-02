---
name: run-issue
description: "Claude Code only — drives one GitHub issue through the full review loop (review-issue → plan-task → review-plan → implement → review-code → publish → triage-reviews → merge), dispatching each phase to a fresh sub-agent via the Agent tool and pausing at AskUserQuestion checkpoints. Depends on `.agent/scripts/dispatch_phase.sh` and the Agent tool, neither of which Codex/Gemini sessions can drive the same way."
argument-hint: "<issue-number | owner/repo#N> [--type workspace|project] [--layer <l> --package-repos <a,b>] [--base <branch>] [--resume]"
session_scope: both
---

# /run-issue

## Workspace root

This skill can run in a **project** session — a session started in a project
checkout, not in the workspace. There, `$WS_ROOT/.agent/scripts/...` does not resolve:
those paths belong to the workspace, and the cwd is somewhere else entirely.

Every workspace path below is therefore written `$WS_ROOT/.agent/scripts/...`.
Resolve `$WS_ROOT` at the head of each command chain, because shell state does
not persist between tool calls:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/<script>" ...
```

`~/.claude/agent-workspace-root` is written by
`.agent/scripts/user_tier_install.sh`. It is a plain file, not an environment
variable and not `SessionStart` hook output — hook stdout is context text and
never reaches a tool call's shell (ADR-0016).

## This session's root

A session works only under the root it was launched in: the workspace
checkout, or a registered project root (ADR-0018 decision 6; `docs/design.md`,
"Sessions and roots"). An issue of another root is not driven from here; it
is driven by a session started in that root, and this session may open an
issue there (or add an inbox line) instead. Reading across roots is fine.

Check this **once, before step 1**:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/session_root.sh" [--type <type>]
```

Pass `--type` only when the user gave it. The script prints `root=`,
`type=` and `project=` for this session's root, and `subdir=<x>` when the
session was started in `<root>/<x>/` of a root in no git repository
(ADR-0023): then say the session runs from `<root>/<x>/` when reporting the
root. `subdir=` names a directory, not a distro, and nothing else reads it. If it exits non-zero,
**stop and report its message**: it names the directory to start a session
in for this issue, or says why this directory is no session's root. Do not
work around it with `cd`.

When it passes and printed a non-empty `project=<name>`, ask the project's
adapter, once and from this session's directory, which distro the session
works on (ADR-0024), and report it with the root:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/adapter" --from "$PWD" --project <name> session_distro
```

When it prints a name `<d>`, say
"distro `<d>`: the distro this session is working on" (at the top of a
root with one distro, that one). When it
prints nothing (a project type or route without a distro), say nothing
about a distro. When it exits non-zero (for example, a root with several
distros and this directory in none of them), show its message as it is
and go on: it does not stop the run; a phase that needs a distro refuses
on its own.

For the rest of the run, `<type>` below is the user's `--type`, or the
printed `type=` when none was given. When `<type>` is `project` and the
printed `project=` is not empty, pass `--project <project>` wherever this
skill passes `--type <type>` (start-task's arguments, every
`dispatch_phase.sh` call and a workspace or single-repository issue's
`merge_pr.sh`), so every script resolves the same project the check did.
A package issue's `merge_pr.sh` passes no `--type` (step 11); it passes
`--project <project>` whenever `project=` is not empty.

## Skill names in this session

In a project session the workspace skills arrive through the
`agent-workspace` Claude Code plugin and are named
`/agent-workspace:<skill>`; the bare `/<skill>` there may be the project's
own skill of the same name (ADR-0018). In a workspace session they are
bare. Every dispatched task line must use the name *this* session has.
`--type` does not say which; the location does: the directory this
session was launched in, which is where it still is before step 1 (and the
session never leaves its root, above). Read it there, once, and keep the
value for the run. Never re-read it after step 1: inside a package
repository's checkout `session_root.sh` refuses (a multi-repo project's
root is its hosting directory, never a package repository nested in it)
and `skill_prefix.sh` would answer for the package repository instead of
the root, and nothing in the phase skills calls them.

Find out **once, before step 1**, by running:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/skill_prefix.sh"
```

It decides by location, not by anything this session has to copy or
interpret: `skill_prefix=` (bare) when the session is in the workspace
checkout's git repository (the checkout, a worktree of it, or a root like
`demo-jazzy` inside it), `skill_prefix=agent-workspace:` anywhere else (a
registered project root, for this skill). The plugin is enabled once, at
user scope; the workspace checkout's tracked `.claude/settings.json` sets
it to false, so a session at the checkout's root or in a worktree of it
lists each shipped skill once, bare. A session started in a subdirectory
of the checkout (a root like `demo-jazzy`) lists each shipped skill under
both names, bare and `/agent-workspace:<skill>`; both run the same skill
(accepted by the owner, 2026-11-12), and the bare name is the one to use.
Remember the printed value for the whole run and pass it on every handoff
call in step 4 as `--skill-prefix agent-workspace:` (omit the flag when it
printed empty). Where this skill's text names another workspace skill by
its bare slash command, invoke the prefixed form in a plugin session too.

If it exits non-zero (only for a directory that does not exist), **stop
and report its message**. Do not guess a prefix.

**The `|| echo .` fallback is required, not decoration.** The user tier is
optional — `--check` and ADR-0016 both say so — and on a machine without it
the file does not exist. A bare `cat` would leave `$WS_ROOT` empty and turn
every command below into `/.agent/scripts/...`, which is worse than the
relative path it replaced. With the fallback, `$WS_ROOT` is `.` and a
workspace session behaves exactly as it did before this idiom existed.

**An issue of a package repository requires the user tier.** Step 1 moves
the host into the owning repository's checkout, where `.` has no
`.agent/scripts`; and the session root of such an issue is a project root,
where `.` never had them. Capturing an absolute `$WS_ROOT` once before the
`cd` would not survive either, since shell state does not persist between
tool calls. So step 1 stops before anything is created when
`~/.claude/agent-workspace-root` is missing, which is the loudest failure:
one message naming the installer, rather than a missing-file error at
whichever call comes first.

Host orchestrator for one issue's review loop. `run-issue` itself never
implements, reviews, or writes code — it enters the worktree, asks
`$WS_ROOT/.agent/scripts/dispatch_phase.sh next` what happens next, dispatches that
phase to a fresh sub-agent, checks whether the phase kept its exit contract,
and pauses at `AskUserQuestion` checkpoints. The decision table lives in the
script, not here — see "Action tokens" below for where to read it.

## Usage

```
/run-issue <issue-number | owner/repo#N> [--type workspace|project]
           [--layer <l> --package-repos <a,b>] [--base <branch>] [--resume]
```

- `<issue-number>` — the GitHub issue driving the loop. Below, `<ref>` is
  the issue as given and `<N>` its number.
- `owner/repo#N` — an issue of a package repository in a multi-repository
  project (ADR-0012 package worktrees, `--type project`). One owning
  repository per run; sibling repositories in the worktree are there to
  build against, not to commit in.
- `--layer`, `--package-repos` — passed through to `/start-task` for a
  package issue whose worktree does not exist yet; without them creation
  refuses with `worktree_create.sh`'s own message. Re-entry needs neither.
- `--base <branch>` — a package issue only: the base branch of the owning
  repository's pull request, overriding the project's pin of that
  repository. Without it the base is the pin (`adapter repo_pin`, read by
  `dispatch_phase.sh base` in step 1, and by `worktree_create.sh` itself
  when it is given no `--base`), never the forge's default branch; a
  pin that is a tag, a commit or unknown stops step 1 and asks for
  `--base`. The pin only starts a new branch: for a worktree that recorded
  no base, or an owning branch that already existed, `--base` naming the
  branch it started from is required. Once the worktree records a base, a
  different `--base` is refused.
- `--type` — `workspace` or `project`, exactly the value `/start-task` and
  `dispatch_phase.sh` take; default: the type of this session's root
  ("This session's root" above). It must name this session's root, or the
  run stops before step 1. Threaded to every `dispatch_phase.sh` call,
  `worktree_create.sh` at entry, `gh_create_pr.sh` targeting at publish,
  and `merge_pr.sh --type` at merge, with `--project` for a project root;
  a package issue's merge passes `--pr <owner/repo#M>` and `--project`
  (when `project=` is not empty) and no `--type`.
- `--resume` — re-asks the newest `## Checkpoint` entry when it answered
  `stop` (see "Resume" below). Without it, a `stop` checkpoint ends the run.

## When to use

- Driving an issue's review loop unattended between checkpoints, once a
  plan exists or is about to be authored.

## When not to use

- **Not Claude Code.** `run-issue` depends on the Agent tool (to dispatch a
  phase into a fresh sub-agent) and `AskUserQuestion` (to pause at a
  checkpoint), exactly as `/start-task`'s Claude-Code-only note explains for
  its own dependency on a persistent shell. Codex / Gemini sessions keep
  driving `review-issue` → `plan-task` → ... → `triage-reviews` by hand.
- **A second `run-issue` (or hand edit to `progress.md`) is already driving
  this issue.** One driver per issue (ADR-0014) — `dispatch_phase.sh
  --check-exit` can only report `MISSING` or an unexpected entry when this is
  violated, not detect it directly.

## Overview

```
review-issue → plan-task → review-plan → implement
   → review-code --branch  (pre-push; loop with address-findings up to MAX_ROUNDS)
   → publish (push + gh pr create, or gh pr edit + gh pr ready for a pre-existing draft)
   → review-code <PR>  (post-push re-review; loop with address-findings)
   → triage-reviews → merge
```

Nine checkpoint kinds pause the loop along this path:
`issue-actions`, `plan`, `publish`, `rounds`, `findings`, `merge`,
`merge-refused`, `phase-failed`, `unexpected`. The owner answers through
`AskUserQuestion`, or the host answers within `/orchestrator`'s checkpoint
table (step 6, "No auto-chaining"). Every checkpoint answer is
recorded as a durable `## Checkpoint` entry on `progress.md` **before** the
next `dispatch_phase.sh next` call — the timeline alone is the state
machine, so `/run-issue <N>` on a half-done issue resumes from the newest
entry with no state anywhere else.

For the manifest work, a dated lighter review level (one code review round, suggestions deferred to one follow-up issue) is in force until the Rolling test of issue 436 passes; it is in `host_standing_rules.md` and this overview describes the loop without it. Under it the host appends a `publish` or `plan` checkpoint that `next` did not raise, in the cases that file names, instead of dispatching a second review round.

**One dispatch path.** Every phase — dispatched or inline — is handed off
the same way: `dispatch_phase.sh --issue <ref> --skill <phase> [--pr <M>]
[--type <type>]` prints the handoff block, and the host pastes it into a
fresh-context sub-agent via the Agent tool, using the model the handoff
names. No container mode, no `--context-file`, no auth preflight — phases
fetch their own issue/PR bodies with `gh` exactly as they do run by hand.

## Steps

### 1. Enter the worktree

Before anything else — including dispatching `review-issue` — enter or
create issue `<N>`'s worktree with `/start-task` semantics: `cd` into it, not
a framework-native worktree-entry tool (same reasoning as `/start-task`:
`dispatch_phase.sh`'s own worktree lookup and every persistence step below
resolve relative to the worktree, and `_resolve_work_plans_dir.sh` refuses
outside it — issue #147). For a package issue, check the user tier first
("Workspace root" above), and stop if this prints anything:

```bash
test -s ~/.claude/agent-workspace-root || echo "stop: an issue of a package repository needs the user tier (the workspace's user_tier_install.sh)"
```

Next, the base branch of a package issue's pull request: the branch its
owning repository's `feature/issue-<N>` starts from and the pull request
targets (issue 429). Run it for every issue; it prints `base=<branch>` for
a package issue and nothing for any other, decided by the worktree `<ref>`
resolves to (a bare number can name a package worktree), or, before the
worktree exists, by `--layer`/`--package-repos`. It reads the project's
pin (or `--base`) and refuses a pin that is not a branch. A worktree made
before the base was recorded never gets the pin: where its branch started
cannot be known, so `base` refuses until the owner names it with `--base`
(the branch it was started from), and records that once origin has it and
the branch shares history with it; otherwise recreate the worktree. For an
existing worktree, `--layer` and `--package-repos` must match its manifest.
Stop on a refusal:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
B="$($WS_ROOT/.agent/scripts/dispatch_phase.sh base --issue <ref> --type <type> [--project <project>] [--layer <l> --package-repos <a,b>] [--base <branch>])" \
  || { echo "STOP: dispatch_phase.sh base refused (see above); do not continue"; exit 1; }
echo "${B:-no package base}"
```

Keep the branch after `base=` as `<base>` for the run (steps 7 and 8 need
it); no line means the issue has no package base.

Follow `$WS_ROOT/.claude/skills/start-task/SKILL.md` steps
1–4 with `--issue <ref> --type <type>` (and `--layer`, `--package-repos` when
given; `--base <branch>` beside them only when the owner gave `--base`,
never the pin `base` printed, and never `--base` without them, which only
creation takes). Creation resolves the base of a new owning branch itself
(the `--base` given, else the pin; neither giving a branch refuses), starts
the branch from origin's copy and records it. An owning branch that
already exists locally or on origin needs the owner's `--base` naming the
branch it started from, checked as above; without it creation refuses and
rolls back, and the owner is asked for it. If step 1 there refuses (already in a
worktree), stop and tell the user to exit first.

Then move to the directory the issue's work and records happen in, which
`dispatch_phase.sh where` decides, the same answer every handoff gives a
phase as `worktree=`. The block stops when `where` refuses or prints
nothing, because `cd ""` succeeds silently and would leave the host where
it was:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
D="$($WS_ROOT/.agent/scripts/dispatch_phase.sh where --issue <ref> --type <type> [--project <project>])" \
  && [[ -n "$D" && -d "$D" ]] && cd "$D" && pwd \
  || { echo "STOP: dispatch_phase.sh where refused or printed nothing (see above); do not continue"; exit 1; }
```

For a workspace or single-repository issue that is the worktree
`/start-task` entered. For a package issue it is the checkout of the
owning repository inside the package worktree, not the worktree's top
folder, which is no repository of its own. `where` refuses when `gh` there
resolves another repository (a checkout with an `upstream` remote) and
names the `gh repo set-default` that fixes it; `where` also refuses when
`gh` fails or gives no answer. On `STOP`, stop and report it. From here on
the host's own commands run in that directory, `<dir>` below (the line the
block printed): the pull-request probe, `git push`,
`check_branch_updates.sh`, `gh_create_pr.sh`, `fetch_pr_reviews.sh`, and
`progress_append.sh` for checkpoints.

**`cd <dir> &&` at the head of every host command chain after step 1**,
the same rule `conventions=` gives every dispatched phase: the shell can
return to the session's start folder between tool calls, and a chain that
lost the `cd` runs `git push` or `gh_create_pr.sh` against whatever
repository it starts in. The blocks below leave it out for brevity; the
host adds it. The one exception is step 11, whose chain starts with `cd
<root> &&` instead.

**Identity, on every command chain.** `dispatch_phase.sh`'s handoff mode
hard-fails with exit 2 when `AGENT_NAME`/`AGENT_EMAIL` are unset — there is
no fallback to the human's git config. Shell state does not persist between
tool calls, so source the identity in the *same* chain as every
`dispatch_phase.sh` call (and every `progress_append.sh` / `git commit`),
not once at the start of the run. `--agent claude-code` derives the email
from the checkout's git email (`<local>+claude-code@<domain>`, issue #455);
no address is written into the command:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
source $WS_ROOT/.agent/scripts/set_git_identity_env.sh --agent claude-code "<model-id>" \
  && $WS_ROOT/.agent/scripts/dispatch_phase.sh --issue <ref> --skill <phase> [...]
```

### 2. Probe the issue and PR state

First the issue's own state, in the repository that owns it (issue 459):
`gh issue view <N>`, or for `owner/repo#N` `gh issue view <N> -R
owner/repo`:

```bash
S="$(gh issue view <N> [-R <owner/repo>] --json state --jq .state)" \
  || { echo "STOP: could not read the state of issue <ref> (see above); do not continue"; exit 1; }
echo "issue state: ${S:-?}"
```

`CLOSED` ends the run (`done`; nothing is dispatched). A `gh` failure, no
network, or an answer that is neither `OPEN` nor `CLOSED` stops the run
with the error: it is never read as open or as closed. Only an open issue
goes on to the pull-request probe:

```bash
gh pr list --head "$(git branch --show-current)" --state all \
  --json number,state,isDraft,title,headRefOid
```

On an open issue a `MERGED` pull request is an earlier part of it (an issue
delivered in several pull requests, step 13), not the end: take the `OPEN`
pull request if there is one (a draft one counts as below), and otherwise
answer `--pr none`, whatever `MERGED` rows the list holds. Exception: if
local `HEAD` equals a `MERGED` pull request's `headRefOid`, the old
worktree survived the merge; stop and say so (recreate the worktree and
branch from the base, step 13), and do not route or implement on it.

No `OPEN` result → `--pr none`. A result with `isDraft == true` → still
`--pr none` (a pre-existing `[PLAN]` draft the publish step below will take
over by `isDraft`, not by title — see step 8). An `OPEN` one → `--pr open`.
A closed-not-merged PR with no open one is outside this loop's action-token
vocabulary; stop and hand it to the user. Keep the PR number `<M>` for
every `--pr <M>` call below. `--pr merged` (row 1, `done`) is no longer a
probe answer: it is given only by hand, for a run that should end on a
merged pull request. Nor is it how a run ends after its own merge: that run
ends when the merge lands, without asking `next` again (step 11).

### 3. Ask `next` what happens next

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
$WS_ROOT/.agent/scripts/dispatch_phase.sh next --issue <ref> --pr <none|draft|open|merged> [--type <type>]
```

Prints `action=<token>`, `reason=<one line>`, and, depending on the row:
`round=<n>`, `phase=<skill>`, `mode=inline`. Read the full contract and the
28-row decision table (plus row 3a, the step after a merge; step 13) in the
script's header comment and inline comments
(`$WS_ROOT/.agent/scripts/dispatch_phase.sh`) — this skill does not restate them.
Route on `action=` per "Action tokens" below.

### 4. Dispatching a phase

**Check `mode=inline` first.** If the `next` output from step 3 included a
`mode=inline` line, do not dispatch — go to step 5 instead. Since issue
#314 exactly one row still emits it: a `checkpoint:phase-failed` /
`takeover` answer (row 27), which emits it for the named phase whatever
that phase is — `test_dispatch_phase.sh`'s `"row 27: takeover always
carries mode=inline"` fixture pins this. `action=implement` (rows 10, 26
when `**Phase**: implement`) is *not* one of them any more: the post-plan
implementation pass is dispatched like every other phase. Only an
`action=<skill>` with no `mode=inline` line is actually dispatched below.

For any such `action=` naming a skill (`review-issue`, `plan-task`,
`review-plan`, `implement`, `review-code`, `address-findings`,
`triage-reviews`), record
the current entry count for the expected type as `$BEFORE` — the same
missing-file-is-zero rule `--check-exit` itself applies (`progress_read.py`
exits 1 on a file that doesn't exist yet, e.g. before `review-issue`'s
first run, so guard it rather than calling the script unconditionally):

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
D="$($WS_ROOT/.agent/scripts/dispatch_phase.sh where --issue <ref> --type <type> [--project <project>])" \
  && [[ -n "$D" && -d "$D" ]] \
  || { echo "STOP: dispatch_phase.sh where refused or printed nothing (see above); do not dispatch"; exit 1; }
PF="$D/.agent/work-plans/issue-<N>/progress.md"
BEFORE=0
[[ -f "$PF" ]] && BEFORE=$(python3 $WS_ROOT/.agent/scripts/progress_read.py "$PF" --type "<entry-type>" \
    | python3 -c 'import json,sys; print(len(json.load(sys.stdin)["entries"]))')
echo "BEFORE=$BEFORE"
```

`PF` comes from `where`, never from the worktree's top folder: for a
package issue that folder holds no timeline, so a count there is always 0
while `--check-exit` counts the owning checkout's, and a second entry of
the same type would read as written when the phase wrote nothing. For
the same reason the block stops on `STOP` rather than going on with an
empty `D`: a path of `/.agent/...` would count 0 too.

`<entry-type>` is the **exact** string the handoff block's `entry_type=`
line printed for this dispatch — `Local Review (Pre-Push)`, not `Local
Review`. The two are distinct types in `skill_entry_type()` (branch-mode
vs. PR-mode `review-code`), and `--check-exit` counts the same exact type,
so a `$BEFORE` taken against the other one silently reports `MISSING` or a
false `OK`.

then:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
$WS_ROOT/.agent/scripts/dispatch_phase.sh --issue <ref> --skill <phase> [--pr <M>] [--type <type>] [--skill-prefix agent-workspace:]
```

(`--skill-prefix` exactly as "Skill names in this session" decided.)
It prints the handoff block: `worktree=`, `package_worktree=` (a package
issue only), `task=`, `agent_name=`, `agent_email=` (the derived address
the identity line above exported), `model=`, `entry_type=`,
`exit_contract=`, `conventions=`.
Paste the task line, the worktree (and the package worktree, whose
`env.sh`, `build.sh` and `test.sh` the phase builds and tests with), the
exit contract, and the `conventions=` line (the `**When**` format,
scratch-file hygiene, and `cd <worktree> &&` at the head of every command
chain, which every dispatched phase must follow) into a fresh Agent tool call using the
printed `model=` as the model override. The dispatched phase
fetches its own inputs (issue/PR body via `gh`) — nothing is injected.

**A parallel build or test command always names its job count** (issue
428, item 1): `-j 4` or `--parallel 4`, never the flag alone. The
`conventions=` line carries this rule for every phase. The host checks any
text it copies into a handoff from an issue, a plan or its own notes, and
gives an uncounted command a count before it pastes it: a parallel build
copied that way, with no count, was killed for lack of memory and took a
session down (2026-11-09). The script prints the handoff but never sees the
text the host adds, so this check is the host's.

After the sub-agent returns, check the exit contract:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
$WS_ROOT/.agent/scripts/dispatch_phase.sh --check-exit --issue <ref> --skill <phase> [--pr <M>] [--type <type>] --before "$BEFORE"
```

`status=OK` (with `sha=`) → continue to the next `next` call. `status=
PARTIAL|FAILED|MISSING` → this is always `checkpoint:phase-failed`, never a
silent retry: surface the phase, the outcome, and the last entry's text (or
"no entry written") in an `AskUserQuestion` offering re-dispatch, takeover,
or stop, then write the `## Checkpoint` entry (below) before calling `next`
again. A host running `/orchestrator` may answer `retry` or `stop` itself,
within that skill's limit on repeated host answers; `takeover` is always
the owner's answer.

**The dispatched implement pass.** `action=implement` has no `SKILL.md` of
its own — no `/implement` slash command exists, so `skill_task_line()`
prints a literal instruction ("implement the plan at
`$WS_ROOT/.agent/work-plans/issue-<N>/plan.md` on this branch") and the handoff's
`exit_contract=` names the entry shape outright. Paste that contract
verbatim; the dispatched agent commits its own work (the host still owns
every push, step 10) and appends:

```markdown
## Implementation
**Status**: complete | partial | failed
**When**: <YYYY-MM-DD HH:MM ±HH:MM>
**By**: <agent name> (<model>)
**PR**: #<M> at `<sha>`   <!-- or **Branch**: <name> at `<sha>` before a PR exists -->

<short list of what changed>
```

The `**PR**` / `**Branch**` correlation line is required, not decorative:
`## Implementation` is a PR/branch-correlated type in ADR-0013, and without
it the entry's correlation parses null — which breaks the pre-push round
counter's branch correlation and `merge_pr.sh`'s head-vs-review
correlation. The entry carries **no** `**Mode**` field (that marker belongs
to a takeover, step 5) and no `**Addressed**` field (that one is
`address-findings`' and is what `next`'s `skill_for()` routes a failed
`## Implementation` on).

**Hook rule for the dispatched implement and fix passes** (owner-decided
2026-11-13, issue #465: "yes, do the third option on both machines", "yes,
one local run before a pr"). A workspace `implement` or `address-findings`
handoff's `conventions=` carries it; paste it verbatim. The pass sets
`SKIP=validate-script-tests` on every commit, its progress entry's commit
included; every other hook still runs, and `--no-verify` is never allowed.
It runs no full pre-commit pass. It runs the suites that test what it
changed, each on its own with `bash`: for each script it changed, its
`test_<name>.sh` and any `test_<name>_*.sh` (`<name>` is the script's file
name without a leading `_` and without `.sh` or `.py`), and every suite that
names the script's file, which one grep lists: `grep -lwF <file name>
<worktree>/.agent/scripts/tests/test_*.sh`;
`test_skill_paths.sh` when it changed skill or knowledge text; and any suite
file it changed. A suite that reaches a script only through another script
or an import is left to the host's full pass. Its entry names each suite with its result line, names a changed script that has no
suite of its own, and says the full pass was left to the host. The full
pass is the host's: when the `publish` checkpoint is raised (step 7),
where a failed pass runs again once its fix is approved, and again before
the merge question when code changed or main moved since the last pass
(step 9, "The full pass again, before the merge question").
After publish, fix passes follow the same rule; where this root's merges
wait for CI (its `ci_wait` is `wait`, step 9), CI on each push is the
check, confirmed before the merge checkpoint.
Review phases and project handoffs carry no
such rule: a project pass commits with every hook, and the host runs no
full pass for it.

### 4a. Reusing a running sub-agent for a repeat phase

Every phase above is dispatched to a *fresh* sub-agent by default. One
narrow exception buys back the 5–8 minutes a fresh agent spends
re-orienting on the same branch it just reviewed: for a **repeat** of a
phase already run on this issue in this drive, resume the agent that ran it
instead of dispatching a new one.

Keep a per-issue map of phase → agent id for the current drive. Before
dispatching `review-code` round ≥ 2, `address-findings` round ≥ 2, or a
repeat `triage-reviews` on the same PR, check the map: if that phase's
agent is still live, resume it with `SendMessage` carrying the *normal*
handoff block plus one extra line — "you already hold this branch; read
only `progress.md` entries newer than your last one". If the agent is gone
(or the map is empty), dispatch fresh exactly as today.

**The trade-off, stated.** Resuming the *reviewer* for `review-code` round
≥ 2 gives up one thing on purpose: that round's lead reviewer already knows
the code it is re-reading, so it no longer comes to the diff cold. The
independence the pre-push loop depends on is kept where it does the work —
`review-code` spawns its adversarial specialist fresh on every round, and
that sub-review never resumes. Round 1 is never reused (see below), so the
first read of any branch is always cold.

**Never reuse**: round 1 of any phase; an agent from a different issue; an
agent already resumed 3 times; any agent from before a merge of the base
(step 8: `main`, or a package issue's `<base>`) landed on the branch (its
view of the diff is stale); or for the cold read (step 9a item 2) and any
retry of it, whatever its round: a `review-code` agent that already ran
holds every earlier finding, and the cold read is defined by reading
none, so it always goes to a fresh agent. A resumed agent is
held to the *same* exit contract and the same `--check-exit` check as a
fresh one — nothing about the contract relaxes.

**A reuse is recorded, so the never-list is checkable.** A resumed phase's
own entry adds one field:

```markdown
**Dispatch**: resumed (agent <id>, resume <n> of 3)
```

Its absence means a fresh dispatch. Nothing reads this field — it is a
record, not a lock — but it is what makes the resume count survive a
`/run-issue <N> --resume` (or any host restart), which loses the in-session
phase → agent map entirely. Without it the policy would silently stop
applying and no later reviewer could tell. Tell the resumed agent to
include the line; say the resume number in the `SendMessage` itself, since
the agent cannot count its own resumes.

### 5. Running a phase inline (`mode=inline`)

Any `action=<token>` carrying `mode=inline` (from step 4's check) means the
host runs that phase itself, in the worktree, instead of dispatching a
sub-agent. Since issue #314 exactly one case produces it:

- **A `checkpoint:phase-failed` / `takeover` answer** (row 27) — the phase
  named in `**Phase**` failed or produced only a partial entry, and the
  owner chose to have the host finish it rather than re-dispatch. Row 27
  always prints `mode=inline` for the named phase (the takeover-always
  fixture cited in step 4), so this branch fires for *any* phase, not only
  `implement`. The host does the phase's own work and writes **exactly the
  entry that phase would have written** (its `SKILL.md`'s own persistence
  step and entry shape — e.g. a taken-over `review-plan` still writes
  `## Plan Review` with a verdict and findings checklist). `**Mode**:
  inline` is added **only** when the phase taken over is the post-plan
  implement pass (i.e. `**Phase**: implement`); every other taken-over
  phase's entry carries no `**Mode**` field at all, identical in shape to
  what a normal dispatch of that phase would have written.

  `**Mode**: inline` is now purely informational — **no dispatcher reads
  it**. Until issue #314 it was how `next`'s `skill_for()` told the
  implement pass from `address-findings`; that classifier keys on
  `**Addressed**` instead, and nothing else ever consumed `**Mode**`. It
  stays because it is the only durable record that the host, not a
  sub-agent, produced the entry.

This case uses `$WS_ROOT/.agent/scripts/progress_append.sh <N> --title "<issue
title>" <<'ENTRY'` (the script header documents the exact stdin/flag
contract).

### 6. Checkpoints are entries, written before the next call

Every checkpoint answer, the owner's `AskUserQuestion` outcome or the
host's own, becomes a `## Checkpoint` entry, appended via
`progress_append.sh` **before** the next `dispatch_phase.sh next` call —
this is a contract line, not a suggestion; `next` reads the timeline, not
the conversation.

```markdown
## Checkpoint
**Status**: complete
**When**: <YYYY-MM-DD HH:MM ±HH:MM>
**By**: <host agent> (<model>)
**Decided-by**: owner | host (<reason>)
**After**: <checkpoint name>
**Decision**: <token from the vocabulary below>
**Phase**: <skill>   <!-- only on an `After: phase-failed` entry -->

<the owner's answer text verbatim, or the host's reason and what it read>
```

`**After**` is one of the nine checkpoint names above (from
`checkpoint:<name>` in `action=`). `**Decision**` is the owner's answer,
constrained per `**After**` (`dispatch_phase.sh`'s header comment has the
full table; anything outside it routes `next` to row 28,
`checkpoint:unexpected`, on the *next* call — write within the vocabulary).
`**Phase**` is copied from the `phase=` line `next` printed with the
`checkpoint:phase-failed` action; omit it for every other `**After**`.
`**Decided-by**: owner` records that this entry captures the human's answer
to an `AskUserQuestion`, not a phase's own output. `**Decided-by**: host
(<reason>)` records that the host answered it itself, with a token
`/orchestrator`'s checkpoint table allows the host; nothing routes on this
field, it is the record a later reader checks the host against. One owner
answer outside the vocabulary is recorded by the host: `**Decision**:
restart`, when he restates the goal mid-drive (`/orchestrator`, recipe
(a)); it is followed by a signed comment carrying his words on the issue
(review-issue reads the issue, not this entry), posted only after the
host has shown him the exact comment and he has said yes, every time (on
a no nothing is posted and the host asks him how the restated goal should
reach the issue), and a `review-issue` dispatch with his words quoted in
its handoff, and in the `plan-task` handoff after it (both read a git-bug copy of the issue that
may not have the comment yet). If the
session ends before that dispatch writes its entry, `next` routes the
`restart` entry to row 28, `checkpoint:unexpected`, and the host checks
first whether the comment is already there; if not, shows him the comment
and posts it on his yes, and dispatches `review-issue` (recipe (a)) rather
than asking again whether to restart. When the check itself fails, nothing
is asked, posted or dispatched: the "not posted" line goes into the
hand-back and the `restart` entry stays the newest. Until a `## Checkpoint` with `**After**:
plan` and `**Decision**: proceed` follows the newest `restart` entry, the
host quotes that entry's words into every `review-issue`, `plan-task` and
`review-plan` handoff, on a resumed drive too: a session that ends after
the `## Issue Review` resumes at `plan-task`, a plan checkpoint answered
`revise` routes back to `plan-task` after the `## Plan Authored` entry,
and nothing else carries his words to either phase or to `review-plan`.

**Deferred suggestion-only boxes.** One case needs a second write alongside
the `## Checkpoint` entry: an `**After**: findings` checkpoint answered
`merge` while suggestion-only boxes in the latest `## Integrated Review`'s
`### Findings` section are still open. This is **not** what unblocks the
merge — row 21 routes `**After**: findings` + `**Decision**: merge` to
`merge` unconditionally, without looking at open boxes
(`dispatch_phase.sh`'s `if after in ("findings", "merge")` block;
`test_dispatch_phase.sh` fixture `"row 21: checkpoint findings answered
merge -> merge"`). Close them because they are the durable record that the
owner deferred them, and because the re-route *is* reachable when the merge
doesn't land: a merge attempt whose gate preconditions failed under
`--report-only` records `## Merge (report-only)` (or `## Merge (unreviewed)`
under `--force-unreviewed`) — written whether or not the merge itself then
succeeds — and while `--pr` is not `merged` that newest entry routes to
`checkpoint:merge-refused` (row 23); answering that `retriage` writes a
fresh `## Integrated Review`, and row 19 re-raises `checkpoint:findings` on
those same still-open boxes. The re-route only happens when a merge entry
was actually written, and two paths write none — the same caveat step 11
records. The gate's **default** refusal on a *workspace* PR (enforce, since
#300) exits 1 before any record, and a *passing* gate records nothing
either, so a run whose gate approved but whose merge then fails — CI,
mergeability, a review check-run still running, or `gh pr merge` — also
exits 1 with no entry. On both, there is no newest merge entry for
`dispatch_phase.sh` to route on and no `checkpoint:merge-refused` re-route;
the host surfaces the script's own error text at the merge checkpoint
instead. For each such box, run:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
D="$($WS_ROOT/.agent/scripts/dispatch_phase.sh where --issue <ref> --type <type> [--project <project>])" \
  && [[ -n "$D" && -d "$D" ]] \
  || { echo "STOP: dispatch_phase.sh where refused or printed nothing (see above); check no box"; exit 1; }
PF="$D/.agent/work-plans/issue-<N>/progress.md"
$WS_ROOT/.agent/scripts/review_progress.sh findings --progress "$PF"   # <i> comes from here
$WS_ROOT/.agent/scripts/review_progress.sh check --progress "$PF" --index <i> \
  --deferred "<the owner's reason, from the checkpoint entry's own text>"
```

`<i>` is the `index` field `findings` printed for that box — never a
hand-count. It is 0-based over **every** checkbox line in the latest review
entry, not just the ones under `### Findings`, so a section-relative count
defers the wrong line: `check` only verifies that the indexed line is an
unchecked box, not that it is the box you meant. Re-assign `PF` in the same
chain as the `check` call — shell state does not persist between tool
calls, so step 4's `PF` is gone by the time this runs.

This flips `- [ ]` to `- [x] … (deferred: <reason>)`; a checked box is
excluded from `open_findings()` whatever its annotation, so no new marker
and no dispatcher change is involved. `check` rewrites `progress.md` in
place and does **not** commit — the host commits the flipped file itself
(a plain `git commit` of `progress.md`, in the same chain as the identity
source), after the `## Checkpoint` entry and before the next
`dispatch_phase.sh next` call.

**Every dialog is self-contained.** Open every `AskUserQuestion` with:

```
<repo>#<N> (PR #M): <title> — phase X of Y (<phase>); <state>
```

embedding the finding text verbatim — never "the four findings above" or
"as triaged". A message ending a turn opens with the same header line when
the host drives `/run-issue` on its own; under `/orchestrator` it follows
that skill's hand-back shape instead, whose two orientation lines say what
the work is, with the issue number and its label, and what is needed from
him. Every Bash tool-call description opens with `<repo>#<N> <phase>:` so
the user can orient from the permission prompt alone.

**Dialog layout.** This shapes the `question` text of every
`AskUserQuestion`; a message ending a turn opens as the paragraph above
says. A dialog is never one dense string: real line breaks, and a blank
line between the header, the items and the question.

- Every `questions[i].question` opens with the header line above. The
  dialog shows one question at a time, so each one stands alone.
- Each finding or other item being decided is a bullet with a bold stable
  ID (`- **F1** ...`), never a numbered list, which the terminal renumbers.
  The verbatim text may wrap onto further lines; each item starts a new
  line, never two items on one line.
- F numbers count across the whole dialog and never restart: if the first
  question holds F1 to F3, the next one starts at F4. `Qn` names each
  question, one per `questions[]` entry, and opens its closing sentence, so
  a reply such as "F3 no, Q2 yes" has one meaning. A `Qn` is the question,
  not an item.
- Each `options[].description` says what that answer changes and how hard
  it is to undo. The recommended option comes first.

```
<repo>#<N> (PR #M): <title> — phase X of Y (<phase>); <state>

- **F1** <label>: <finding text, verbatim; may wrap onto further lines>
- **F2** <label>: <finding text, verbatim>

**Q1** <the one-sentence question>
```

A worked example, for a made-up repository: a two-question dialog after
a first code review. The first question:

```
acme-widgets#57 (PR #61): Retry failed uploads — phase 5 of 8 (review-code); round 1 found 4 issues (F4 in Q2)

- **F1** upload.py:88 (must-fix): "the retry loop never stops when the server answers 413"
- **F2** upload.py:121 (suggestion): "the backoff delay is not capped, so the tenth retry waits 17 minutes"
- **F3** tests/test_upload.py (suggestion): "no test covers a retry that succeeds on the second try"

**Q1** Fix F1 now and leave F2 and F3 for a later pull request?
```

Its options, recommended first: "Fix F1 now (recommended)": adds one fix
commit and a second review round, undone by reverting that commit; "Fix
F1, F2 and F3": the same plus two small changes, undone the same way;
"Publish as is": F1 ships, which fails on a 413 and needs a new pull
request to undo. The second question opens with the same header, its
pointer turned to Q1, and continues the numbering:

```
acme-widgets#57 (PR #61): Retry failed uploads — phase 5 of 8 (review-code); round 1 found 4 issues (F1 to F3 in Q1)

- **F4** README.md (out of scope): "the setup section still names the old upload endpoint"

**Q2** Open a separate issue for F4 rather than fix it in this pull request?
```

### 7. Publish

**The host's full pass comes first** (a workspace issue; the Hook rule in
step 4, owner-decided 2026-11-13). When `next` prints
`action=checkpoint:publish`, the host runs every hook once over the
branch, with no SKIP, before the checkpoint dialog is shown: the host
answers a failure itself, without asking the owner (below), so only a
branch that passed reaches the dialog. At `checkpoint:rounds` the pass
runs only once `publish` is the chosen answer, by the owner or by the
host, and before that answer is recorded: an `address` answer changes the
code anyway, so a pass before it would be spent on a head that is never
pushed. A failure there is recorded as the host's `address` instead, as
below, the chosen `publish` and who chose it named in the entry's body.

```text
cd <worktree> && <main checkout>/.venv/bin/pre-commit run --files $(git diff --name-only origin/main...HEAD)
```

`<main checkout>` is the workspace root by absolute path (the path
`~/.claude/agent-workspace-root` holds): a worktree has no `.venv`, and the
absolute form is the one the permission allowlist matches. The file list
is left unquoted because no repository path has a space; on a sub-issue
branch it also covers the parent's files. The pass
runs on the exact head that will be pushed: after the pre-push review
approved it and after step 8's merge of the base, never alongside the
review. If anything other than record commits (progress entries, box
ticks) lands before the push, it runs again. Main moving after that is
checked again before the merge question, on the branch merged with main
(step 9, "The full pass again, before the merge question"). A pass that
passed writes its `Full pass:` line (described there) into the
`## Checkpoint` that answers it, here the `publish` one, or the `rounds`
one answered `publish`.

When every suite runs (the branch touches the runner, a shared helper or
the hook config) it took about 4 minutes at 4 jobs (240 s), against 14 to
18 minutes at one job (824 to 1069 s), measured 2026-11-13 on a 16-CPU
machine. The runner's default is a quarter of the CPUs, between 2 and 6
jobs, so a smaller machine takes roughly 6 to 9 minutes, near the Bash
tool's 600000 ms limit. Run it in the background and wait for its exit,
or give the call a long timeout (600000 ms); a run that was cut off has
not passed.

- **It passes**: the checkpoint is answered as usual and recorded
  (step 6), at `publish` through its dialog; on `publish`, push and
  create the pull request (below).
- **It fails**: the host answers the checkpoint `address` and fixes
  nothing itself, without showing the dialog (a second failure in a row
  is the owner's, below). The `## Checkpoint`
  entry (`**After**: publish`, or `rounds` at that checkpoint,
  `**Decision**: address`, `**Decided-by**: host (the full pass failed;
  the owner's 2026-11-13 rule sends a failure back as findings)`) quotes
  each failing hook or suite with its failing lines, and the
  `address-findings` handoff quotes the same; that skill's step 2 takes
  it as its open finding until a fix pass's `## Implementation` with
  `**Status**: complete` follows that checkpoint (a `partial` or `failed`
  one leaves it open, so a retry still fixes it). A fixing hook (trailing whitespace, end of file,
  line endings, `black`) that rewrote a file is a failure too: quote it,
  then `git restore` that file so the fix is the fix pass's commit. The
  fix pass's `## Implementation` routes to another `review-code --branch`
  round, and that round's approval raises `publish` again, with a fresh
  full pass. That is before publish. After a failure of the pass before
  the merge question (step 9) the pull request is open, so the fix pass's
  `## Implementation` routes to the PR-mode `review-code`, then
  `triage-reviews`, and back to `checkpoint:merge`, where the pass runs
  again.
- **It fails again**: a second failure in a row goes to the owner. "In a
  row" is judged by the previous full-pass result, not by the checkpoints
  between (a `rounds` `address` for review findings between two failed
  passes does not hide the first). On the timeline, each full pass ends
  in the `## Checkpoint` that answers it: an entry with `**After**:
  publish` (the pass runs before that dialog), or one with `**After**:
  rounds` whose `**Decision**` is `publish` or which quotes a full-pass
  failure (at `rounds` the pass runs only once `publish` is chosen), or
  one with `**After**: merge`, `findings` or `merge-refused` that carries
  a `Full pass: passed` line or quotes a full-pass failure (the pass
  before the merge question, step 9). Every pass, step 7's included,
  reads all of these, from the current pull request's work only: the
  pass before the merge question from its `createdAt` (below), and step
  7's pass, which may run before a pull request exists, from the
  pull-request start step 13 describes ("Where a pull request ends",
  `pr_start.py`'s `pr_start`). That boundary follows a `merge` answer
  only, so a pull request of this issue closed unmerged draws none: its
  failure still counts, and the owner is asked one round early. The
  previous result was a failure when the newest such entry before this
  pass quotes a full-pass failure and is not one of the two answers that
  reset it. A failure followed by a `## Checkpoint` with `**Decision**:
  publish` is not the previous result: that decision is reached only
  after a pass that passed, or on the owner's own say after a failure,
  and the push ended that run, so a failure from an earlier pull request
  of the same issue does not count. A `merge` answer resets it once that
  merge landed: only the owner gives it, and the merge ends that pull
  request. While the same pull request is still open (`gh pr view <M>
  --json state,mergedAt` reads `OPEN`), his `merge` did
  not land (step 11's failures come back to the merge checkpoint), and a
  `merge` answer that quotes a full-pass failure leaves that failure the
  previous result. For the pass before the merge question (step 9) the
  previous result is read from the newest entry with `**After**: merge`,
  `findings` or `merge-refused` that ends a pass and was written for the
  current pull request (its `**When**` not before `gh pr view <M> --json
  createdAt`: a failure from an earlier pull request of the issue, merged
  or closed unmerged, is not this one's), and a `publish` or `rounds`
  entry after it does not reset it, whichever pass ended in it: step
  7's makes no trial merge and runs no manifest suite, so it can pass
  while that failure stands (the host's own `publish` after a "full-pass
  fix" under the manifest-work rule in `host_standing_rules.md` does not
  reset it either).
  So a failure there that lasts reaches the owner at its second showing
  before the merge question, whatever checkpoints lie between. A
  `restart` does not reset it: the
  previous result is still the last pass's. When this pass fails and the
  previous result was a failure too, the host does not answer: it shows
  the checkpoint dialog with the failure quoted, and the answer is the
  owner's. His `## Checkpoint` entry (`**Decided-by**: owner`, his words
  in the body) quotes the failure as the host's would, whatever he
  answers; on `address` the `address-findings` handoff quotes it too, so
  that skill's step 2 finds it open. A host `address` answer to a
  failed full pass does not count toward `/orchestrator`'s limit of two
  host `address` answers at `rounds` in a row; that limit counts review
  rounds.

`action=publish` (`--pr none` only, row 16): push the branch, then create
the PR:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
git push -u origin "$(git branch --show-current)"
$WS_ROOT/.agent/scripts/gh_create_pr.sh [-R <owner/repo> --base <base>] --title "<title>" --body-stdin <<'EOF'
## Decision summary

<the pinned Decision summary from the last review-code / implementation>
EOF
```

Pass `-R <owner/repo>` (the repository part of `<ref>`) for a package
issue: `gh_create_pr.sh` otherwise refuses a repository that is neither the
workspace's nor the project's. Pass `--base <base>` too (step 1; every
handoff for a package issue also names it as `base=`): without it `gh`
targets the repository's default branch, which need not be the branch the
project pins and the feature branch started from. `merge_pr.sh` reports a
pull request whose base differs from the worktree's recorded one. A
workspace or single-repository issue passes neither.

**The heading must be exactly `## Decision summary`** — level 2, at the
top level of the PR body, never re-nested under a sub-agent's own heading
(`### Decision summary` inside a `## Review` section does not count).
`merge_pr.sh` greps that literal string when it checks gate condition (b)
(the `# (b) decision summary on the PR` block under `--- Step 1.5:
Review-loop merge gate ---`); a re-nested or reworded heading makes the gate
report the summary missing and the merge is refused. When the text comes
from a dispatched phase's report, copy the body and re-head it at level 2
yourself.

**Pre-existing draft PR** (a `[PLAN]` draft opened by hand before
`run-issue` took over — step 2 reports `isDraft: true` as `--pr none`): in
the same turn, retitle and replace the body instead of creating a second
PR, then mark it ready — keying on `isDraft`, not the title, is what makes
the PR-state probe read `open` on the next loop:

```bash
gh pr edit <M> --title "<real title>" --body-file <body-with-AI-signature>
gh pr ready <M>
```

`gh_create_pr.sh` injects the AI signature on create; `gh pr edit` does
not, so append it to the body file yourself before this call.

### 8. Merge the base before the final pre-push review

Before every `review-code --branch` dispatch (row 12, `--pr none`), check
whether the branch is behind its base: `main` for a workspace or
single-repository issue, `<base>` (step 1) for a package issue:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
$WS_ROOT/.agent/scripts/check_branch_updates.sh [--base <base>]
```

Pass `--base <base>` for a package issue (step 1 stops a package issue
that has no base, so every one reaching here has it); with no `--base` the
script compares with the repository's default branch, which for a package
need not be the branch the project pins and the feature branch started
from.

If behind, merge the branch the script compared with into the branch
first: `git merge origin/main`, or `git merge origin/<base>` for a package
issue (never the default branch into a branch started from another one:
that puts unrelated commits into the package pull request). Then the SHA
`review-code` reviews is the SHA that gets pushed — a merge of the base
after the review would leave the review stale at the merge checkpoint. The
`review-code --branch` handoff of a package issue with a recorded base
already names `origin/<base>` as the branch to diff against.

### 9. Waiting for reviews

After publish, and after every PR-mode `## Local Review` (a re-review of a
fix, row 22a/22b), fetch the **review sources** and dispatch
`triage-reviews` on the ones that exist:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
$WS_ROOT/.agent/scripts/fetch_pr_reviews.sh --pr <M>
```

**No Copilot review is waited for.** Automatic Copilot review is off on
every repository ("I've disabled automatic copilot reviews on all repos
on github due to not having enough quota for more than a few days a
month", owner, 2026-11-23; issue 452), and the loop makes no Copilot
request of its own (owner, 2026-11-30: "Drop the one Copilot review
request the loop makes before each merge, going straight to the
cross-model read."). So after a push no Copilot review is on its way, and
an absent `copilot-pull-request-reviewer` check-run is the ordinary case,
not a review still to come: dispatch `triage-reviews` at once with the
sources that exist (the local review, any human review already in, the
CI rollup). A review someone requested by hand, from Copilot or a person,
is the owner's to wait for; the host does not hold triage on it, and
`triage-reviews` reads it like any review once it is on the pull request
(a Copilot could-not-review notice too: no findings, and its own words
say why; issue 428, item 5). **CI may still be running**: a triage of the
review sources does not depend on the CI verdict.

One hold remains from such a review: `merge_pr.sh` holds the merge while
a review check-run (Copilot's, when someone requested it by hand) is
still running, up to `MERGE_PR_CI_TIMEOUT_SECONDS` (default 1800 s), then
refuses with the review-pending error. Only `--allow-pending-review`
merges past it, and only the owner grants that flag: the host puts it to
him at the merge checkpoint, with the check-run's state on the
outside-reviewer line, and never passes it on its own.

`fetch_pr_reviews.sh` returns every review in the pull request's
history, and `triage-reviews` reads every one, whatever its `commit_id`.
A review that lands after triage, or on an earlier commit of the round,
is caught by the re-fetch before every merge checkpoint (below).

**This root's CI wait.** Whether a merge waits for CI is each root's
choice, its `ci_wait` setting (issue 550): `wait`, the default, or
`never`. Read it once per run, before the first CI hold below, with the
command `merge_pr.sh` itself agrees with (it reads the same value through
the same helper):

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/ci_wait.sh" --root workspace --source      # <type> workspace
"$WS_ROOT/.agent/scripts/ci_wait.sh" --project <project> --source   # <type> project
```

It prints `wait` or `never` and where the value came from. Never write a
root's choice into this skill's reasoning from memory; read it. Under
`wait`, every CI hold below applies. Under `never`, `merge_pr.sh` reads
no CI verdict, so the loop holds nothing for CI either: the holds in the
CI bullet of the re-fetch, the CI paragraph after it and the pending-CI
precondition in step 11 do not apply, and a CI result the re-fetch shows
is still said in the dialog as it is (a failure quoted, below; a failed
check-run fetch as not known, as that bullet says), never as passed. A non-zero
exit (an invalid setting) is said to the owner at the next checkpoint:
`merge_pr.sh` refuses the same setting with exit 2 before it pushes
anything.

When CI has not settled, say so in the dispatch: the `## Integrated
Review` records `**CI**: pending` (a value in `triage-reviews`' own `**CI**`
vocabulary) instead of `all-pass` / `failures-noted`; a head on which no
check ran is `**CI**: none`, never `all-pass`. Where this root's `ci_wait`
is `wait`, `merge_pr.sh` still gates the merge on CI regardless —
triaging early never merges anything early.

**Fetch again before every merge checkpoint.** Before presenting any
`merge` checkpoint, and so before step 9a, which runs after this check,
run `fetch_pr_reviews.sh --pr <M>` again, on every path (after a
triage, after a cold read, or after a head moved by a bookkeeping push).
Two checks on its output:

- **A review not yet read.** The latest `## Integrated Review` in
  `progress.md` lists on its `**Reviews-read**` line the `review_id` of
  every review `triage-reviews` fetched and read, or `none`. A review in
  the output whose `state` is not `PENDING` and whose `review_id` is not
  on that line has not been read, whatever its `commit_id`. An entry with
  no `**Reviews-read**` line (one written before the field existed)
  counts as having read none. A `PENDING` review is a draft its author has
  started and not submitted (GitHub lists the account's own draft): it is
  nobody's review to read yet, never sends the host back to triage, and
  is never on the line, so once submitted, under the same `review_id`, it
  counts as not read. Any review not read goes to `triage-reviews` before
  the checkpoint is presented, so no review is merged past unread (issue
  428, item 5), with one limit: a review whose text is edited after
  triage keeps its `review_id` and is not read again (GitHub gives no
  edit time). That triage lists it, so the next fetch finds it read:
  each review sends the host back to triage at most once.
- **CI.** On every re-fetch, whatever triage recorded and whatever this
  root's `ci_wait`, a `Warning: Failed to fetch CI check-runs` on its
  stderr means CI is not known: it is never said in the dialog as no CI
  and never as CI passed. The rest of this bullet holds where `ci_wait`
  is `wait`: there that warning is treated as `pending`, never as CI
  finished. After an `## Integrated Review` that recorded `**CI**:
  pending`, do not present the checkpoint while CI is still running.
  After one that recorded `**CI**: none`, read `ci_checks` in this
  re-fetch's output (a review check-run left out, as triage leaves it
  out): a check that has started since triage is waited for like
  `pending`; and only a head on which still no check ran, read without
  that warning, is said in the dialog as no CI, never as CI passed.

Where this root's `ci_wait` is `wait`, after publish CI on each push is
the check on a fix pass's commits: under the Hook rule (step 4) the pass
ran only the suites that test what it changed, and the host's full pass
last ran before publish (step 7), so CI's verdict on the pushed head is
confirmed before the merge checkpoint, never assumed. The host's own pass
runs again before the merge question too (below); for the workspace under
`never`, that pass is the check before the merge. A project under `never`
has no such pass (step 4): only what its own CI checks after the merge, if
it runs there.

If CI has since *failed*, **do not dispatch anything off the table.** The
loop was about to raise a checkpoint here anyway (`checkpoint:merge`, or
`checkpoint:findings` when the `## Integrated Review` still has open
boxes) — raise that same checkpoint, with the failing checks quoted
verbatim in the dialog, so the question the owner answers is "merge, or
address the CI failure first?" rather than "merge?". Record the answer as
the ordinary `## Checkpoint` entry (step 6): `**After**: merge` (or
`findings`, whichever the loop raised) with `**Decision**: address`, which
`next` routes to `address-findings` on the following call — row 22, the
`if after in ("findings", "merge")` block. `**Decision**: stop` and
`**Decision**: merge` are the other two answers; `merge`'s vocabulary has
no `retriage`, so a failure that needs re-triaging against the review
sources is answered `address` and picked up by the fix round's own
`review-code` → `triage-reviews` cycle.

This is the whole point of routing it through an entry: a bare dispatch
would leave the newest entry the `## Integrated Review` with no open
findings, so a `/run-issue <N>` resume would re-derive `checkpoint:merge`
and walk straight back into the failing merge. Discovering the failure
inside `merge_pr.sh` instead is a dead end for the same reason — a gate
that passed records no entry at all (`merge_pr.sh`'s
`if [[ "${#_gate_reasons[@]}" -eq 0 ]]` branch at the end of Step 1.5 —
it prints its approval and records nothing; the caveat step 11 repeats),
so a merge that then fails on CI leaves `next` with no
newest entry to route on and no `checkpoint:merge-refused` re-route.

**The full pass again, before the merge question** (a workspace issue,
the issues step 7's pass is for; a project issue has no host pass, step
4). The owner's words, 2026-11-30: "the host re-runs the full local pass
before the merge question whenever code changed, or main was merged in,
since the last pass"; "a trial merge with main before the pre-merge local
pass: yes". Fix passes after publish run only their own suites (step 4),
and `merge_pr.sh` merges with `gh pr merge --merge`, so what lands on main
is the branch merged with main as main stands at the merge. The host
checks whether the last full pass still stands for that tree and runs it
again when it does not. It never waits on GitHub.

- **When.** At `action=checkpoint:merge`, once the re-fetch above and
  step 9a have nothing left to route, before the dialog is shown. And
  again at every `action=merge` (step 11: the owner's merge answer at
  `merge` or `findings`, a resumed run included), after step 11's
  re-fetch and step 9a, before the record push and `merge_pr.sh`: he may
  answer hours later, and main moves meanwhile. Not when the
  `## Checkpoint` that holds his merge answer quotes a full-pass failure:
  he answered a dialog that showed it (the second failure in a row
  before the question, or a failure after his earlier merge answer), so
  that answer stands as given for the tree that dialog showed, and the
  pass does not run again for it while that tree is current: the head
  and main SHAs of the entry's `Full pass: failed on` line (below; read
  it with `grep '^Full pass: failed on ' <progress.md> | tail -n 1`) pass
  the head and main parts of the test a passed line does ("Whether the
  last pass stands"), with no manifest count condition, which a failed
  line can lack when the guard failed or the suite never ran.
  When either moved, the pass runs again, and a failure goes back to him
  as after his merge answer. A fix round the cold read
  causes comes back to the first point, so the pass always reads the
  head that merges.
- **The record.** Every full pass that passes, step 7's included, writes
  one line into the body of the `## Checkpoint` that ends it (`publish`,
  `rounds`, `merge`, `findings` or `merge-refused`):

  ```text
  Full pass: passed on <head sha>, trial-merged with main <main sha>
  Full pass: passed on <head sha>, contains main <main sha>
  Full pass: passed on <head sha>, main <main sha> not merged in
  ```

  One of the three, with both SHAs in full: `<main sha>` is the
  `origin/main` tip read once, right after `git fetch origin main`
  (`cd <worktree> && git fetch origin main && git rev-parse origin/main`),
  and in step 9 the trial merge, the pass's file list and this line all
  use that one SHA, never `origin/main` again: a parallel host's fetch
  can move `origin/main` while the pass runs, and the line would then
  name a main that was never tested. Step 7's pass lists its files
  against `origin/main`, as its command shows; its line names the SHA
  read just before that pass. `contains` when
  `git merge-base --is-ancestor <main sha> HEAD` exits 0 in the issue's
  worktree, `trial-merged with` when the pass ran on a trial merge
  (below), and `not merged in` for step 7's pass on a branch behind main
  (it makes no trial merge). With the manifest suite (below) the line
  ends with `; manifest suite: ` and the count line pytest printed. A
  pass that fails writes the same line with `failed on` in place of
  `passed on` into the entry that quotes the failure, the host's
  `address` or the owner's answer at any checkpoint, a trial merge that
  conflicts included (as `trial-merged with`). A
  pass at `action=merge` that passes goes straight on to the merge, with
  no checkpoint to hold its line; when the merge then does not land, the
  line goes into the next `## Checkpoint` written for this pull request
  (step 11's failures come back to the merge checkpoint, or to
  `merge-refused` when the run recorded a merge entry). A run cut off
  between that pass and the merge runs it again: a cost, not a gap.
- **Whether the last pass stands.** Read the newest such line
  (`grep '^Full pass: passed on ' <progress.md> | tail -n 1`). It stands
  only when `bash $WS_ROOT/.agent/scripts/_bookkeeping.sh --review
  <worktree> <its head sha> $(git -C <worktree> rev-parse HEAD) <N>` exits 0 (its head is
  an ancestor of the current head, and only this issue's records and the
  roadmap changed since; 1, anything else changed, a merge of main
  included, and 3, cannot tell, mean it does not), and its form is
  `trial-merged with` or `contains` with a main SHA equal to the current
  `origin/main` tip after `git fetch origin main`, and, when the branch
  touches `tools/repos-manifest/`, it carries the manifest suite's count
  (step 7's pass never does). Main moving by any
  commit, documentation included, means the pass runs again: telling
  whether main's change reaches what the pass reads is the same diff the
  pass starts with. No line, or one that does not stand: the pass runs.
  When nothing changed and main has not moved, this costs nothing.
- **The trial merge.** When the head does not contain the current
  `origin/main`, the pass runs on the branch merged with it, committed in
  a throw-away worktree under the session's scratchpad, so the issue's
  worktree, the branch and the pushed head are never touched and no
  review goes stale. First remove a leftover from a run that was cut off:
  each path `git worktree list --porcelain` names that ends in
  `/trial-merge-issue-<N>` is removed with the remove command below, each
  alone in its command, and `git worktree prune` drops one whose folder
  is already gone (a scratchpad cleared by a reboot). Then, with the
  `<main sha>` read above:

  ```bash
  cd <worktree> && git worktree add --detach <scratchpad>/trial-merge-issue-<N> HEAD
  ```

  ```bash
  WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
  cd <scratchpad>/trial-merge-issue-<N> && source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent claude-code "<your model id>" && git merge --no-ff --no-edit <main sha>
  ```

  The merge is committed, so `HEAD` in the trial worktree is the merged
  tree: a suite that reads `HEAD` (one that exports it with `git archive
  HEAD`) tests what would land, not the branch tip. The commit is made
  with the host's agent identity on the detached head, so no branch
  names it; it is never pushed, and git's garbage collection drops it
  once the trial worktree is removed. `<head sha>` in the record is the
  branch head the trial worktree was made from, never this merge commit.
  The Makefile's `pre-commit install` installs only the `pre-commit` hook
  type (`.pre-commit-config.yaml` names no other), which `git merge` does
  not run, so the commit runs no hook and needs no `--no-verify`. If the
  identity script fails, the chain stops before the merge: no pass ran,
  so nothing passed and no failure of the branch is recorded. Remove the
  trial worktree (below), fix what the script names, and make the trial
  merge again; when that cannot be fixed, say so to the owner at the
  checkpoint instead of answering it, or, at `action=merge`, where he
  has already answered and no dialog is up, do not merge: stop and
  report it to him.

  The `git merge` itself has three outcomes, told apart by its exit
  status and, when that is not 0, by whether `git diff --name-only
  --diff-filter=U` in the trial worktree lists unmerged files:

  - **Exit 0.** The merge is committed and the pass (below) runs on the
    merged tree. Only this outcome lets a `Full pass: passed on` line
    say `trial-merged with`.
  - **Non-zero, with unmerged files: a conflict.** No pass runs: the
    conflict is the failure (below), quoted with the files that command
    lists, and the fix pass merges the recorded `<main sha>` into the
    branch and resolves it. That merge makes the review stale (step 8),
    so the loop reviews it like any other change: the one case where the
    trial merge costs a review round, and the case where the pull request
    could not merge as it stood.
  - **Non-zero, with no unmerged files** (a commit-signing failure, for
    one): an operational failure, not a result of the branch. No pass
    ran, so nothing passed and no failure of the branch is recorded: no
    `Full pass:` line, `trial-merged with` or otherwise. Handle it as the
    identity script's failure above: remove the trial worktree (below),
    fix what git names, and make the trial merge again; when that cannot
    be fixed, say so to the owner at the checkpoint instead of answering
    it, or, at `action=merge`, do not merge: stop and report it to him.

  A failure of the pass itself (a hook or suite) on the trial merge's
  tree goes back the same way as a conflict. The issue's worktree is not merged with main, so
  the fix pass could not reproduce it there: the failure entry carries
  `Full pass: failed on <head sha>, trial-merged with main <main sha>`
  beside the quote, and the `address-findings` handoff tells the fix
  pass to merge that line's `<main sha>` into the branch first, after
  `git fetch origin main` (a commit of its own; never the moving
  `origin/main`, so the tree is the one that failed), reproduce the
  failure on that tree with the quoted suite or hook, then fix it. A
  failure of the manifest suite is reproduced with the guarded command
  under "The manifest suite" (below), run in the issue's worktree, never
  a plain `pytest`, which imports the main checkout's code and passes. That merge makes the review stale, as a conflict's does:
  the cost of a failure the branch alone cannot show. After the pass, the
  conflict or the operational failure, whatever the result, remove the
  trial worktree, alone in
  its command (the owner's rule on deletes):

  ```bash
  cd <worktree> && git worktree remove --force <scratchpad>/trial-merge-issue-<N>
  ```

- **The pass.** Step 7's command, run in the trial worktree when one was
  made, else in the issue's worktree, with step 7's timing (in the
  background, or with a 600000 ms timeout), with `<main sha>` in place
  of `origin/main`. In the trial worktree
  `git diff --name-only <main sha>...HEAD` lists the branch's own files,
  and the hooks read them as they would merge.
- **The manifest suite.** When that file list holds a file under
  `tools/repos-manifest/`, the pass also runs the manifest tool's `pytest`
  suite, which no hook runs (owner, 2026-11-30: "the manifest tool's test
  suite runs locally before a merge when the branch touches the tool:
  yes"). It runs here only, not in step 7's pass, so its cost is spent
  once per tree that merges. It must import the tree's own code: the main
  checkout's venv has the tool installed editable from the main checkout,
  so a plain run passes silently on main's code. The guard line stops the
  chain, with a message, when the import comes from anywhere else:

  ```bash
  cd <the tree the pass runs in> && export PYTHONPATH="$PWD/tools/repos-manifest/src" \
    && <main checkout>/.venv/bin/python -c 'import os, sys, repos_manifest; f = repos_manifest.__file__; sys.exit(0 if f.startswith(os.environ["PYTHONPATH"] + "/") else "repos_manifest was imported from " + f + ", not from " + os.environ["PYTHONPATH"])' \
    && <main checkout>/.venv/bin/python -m pytest -q tools/repos-manifest/tests
  ```

  A failed guard or import is a failed pass. The suite needs `pytest` and
  `PyYAML` in that venv, `vcs` on `PATH` (without it the `vcs` fixture
  fails, not skips) and, for the tests marked `colcon`, `colcon` and
  `cmake` (they skip without them). A test skipped for a missing tool is
  said in the dialog and the hand-back: skipped, never passed. Its local
  cost is not yet measured: the one run so far (2026-12-01, on a machine
  other suites were sharing) reached about 18% in about 10 minutes and
  was stopped, so a full run is expected to take well over the 12 to 13
  minutes of CI's job and past the Bash tool's 600000 ms limit. Run it in
  the background and wait for its exit, and give its time in the
  hand-back: the first full run is the measurement. The Python
  3.10 run stays CI's.
- **A failure before the merge question** (at `action=checkpoint:merge`):
  as in step 7, the host fixes nothing and shows no dialog. It records
  `**After**: merge`, `**Decision**: address`, `**Decided-by**: host (the
  full pass failed before the merge question; the owner's 2026-11-13
  rule sends a failure back as findings)`, quoting each failing hook or
  suite with its failing lines, or the trial merge's conflict, and the
  `address-findings` handoff quotes the same. `next` routes `address` at
  `merge` to `address-findings` (row 22), and the loop comes back here
  with a fresh pass on the new head. A second failure in a row is the
  owner's, by step 7's "It fails again", read from this pull
  request's `merge`, `findings` and `merge-refused` entries alone, so a
  `publish` checkpoint between does not reset it: the host shows the merge dialog with the failure quoted.
- **A failure after his merge answer** (at `action=merge`): no merge. The
  host shows the checkpoint he answered (`merge`, or `findings`) again,
  with the failure quoted, as for a CI failure (above), and records his
  new answer as a `## Checkpoint` (`**Decided-by**: owner`) that quotes
  the failure; on `address` the handoff quotes it too, with the merge of
  the recorded `<main sha>` first when the pass ran on a trial merge (above). A `merge` answer
  to that dialog stands as given, like one to the second-failure dialog
  before the question: the pass does not run again for it while that
  tree is current (its entry quotes the failure and carries its
  `Full pass: failed on` line, which is what a resumed host reads,
  "When" above).
- **What remains.** Main can still move between the pass and the merge
  itself (the pass's own minutes and `merge_pr.sh`'s run). A clash then
  shows on main and in the sit-rep's line for a failing CI run on main.

`triage-reviews` with only the local review as
a source still writes `## Integrated Review` — the only entry type that
reaches the `findings`/`merge` checkpoints.

### 9a. The cold read

Independent review after publishing is one cold read of the final diff
(issue 452): one cross-model reviewer through `review-code`. The loop
makes no Copilot request (owner, 2026-11-30: "Drop the one Copilot review
request the loop makes before each merge, going straight to the
cross-model read."); a Copilot review someone requested by hand is read
by `triage-reviews` like any review (step 9). The cold read runs once per
pull request, at the pre-merge point, and that point comes before
**every** merge, by either of the two ways to one:

- **`next` prints `action=checkpoint:merge`** (the last fix round and its
  triage are done): 9a runs after step 9's re-fetch ("A review not yet
  read", above) and before the checkpoint is presented.
- **A `findings` checkpoint answered `merge`** (row 21 merges with the
  `## Integrated Review`'s boxes still open): 9a runs after step 11's
  re-fetch on the merge answer and before `merge_pr.sh`, which a
  `findings` checkpoint would otherwise reach with no cold read.

For the manifest work, the standing rules file (`## Manifest work: the lighter review level`) says what the cold read is and when a pull request gets none; read it before this step.

The re-fetch comes first because a review it finds unread goes to
`triage-reviews`, and its findings to a fix round, before the one cold
read is spent: spent first, it would read a diff the fix round then
changes. When 9a ends with a cold read still to route (one was
dispatched), the merge does not go ahead on the earlier answer: the new
entry routes through `next` as below, and the loop comes back to a
`merge` or `findings` checkpoint, where the owner answers again. The
merge answer stands when 9a has nothing to route (step 1 said `yes`),
and when it was given after 9a said no cold read is possible (item 2,
neither agent available): 9a does not run again for that answer, so the
owner is asked once, not in a loop. Step 9's full pass before the merge
question runs after 9a, once it has nothing left to route.

Nothing new is stored for "once": the record is the cold read's own
entry on the timeline, checked first.

1. **The cold read already ran for this pull request**:

   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
   D="$($WS_ROOT/.agent/scripts/dispatch_phase.sh where --issue <ref> --type <type> [--project <project>])" \
     && [[ -n "$D" && -d "$D" ]] \
     || { echo "STOP: dispatch_phase.sh where refused or printed nothing (see above); do not dispatch the cold read"; exit 1; }
   PF="$D/.agent/work-plans/issue-<N>/progress.md"
   [[ -f "$PF" ]] || { echo "STOP: no progress.md at $PF; do not dispatch the cold read"; exit 1; }
   $WS_ROOT/.agent/scripts/review_progress.sh cold-read --progress "$PF" --pr <M>
   ```

   `PF` comes from `where`, as in step 4's `$BEFORE` block, never from
   the worktree's top folder: for a package issue that folder holds no timeline, and the
   script reads a missing file as `cold_read=no`, so every merge pass
   would run a second cold read. The file is checked to
   exist for the same reason; by this point it always does.

   `cold_read=yes` means a complete `## Local Review` whose `**Depth**:`
   line carries "cold read, cross-model only" was written after the
   current pull request's start (`pr_start.py` `pr_start`, the boundary
   step 13 draws after a `merge` answer). Never a whole-file text match:
   the same words sit in checkpoint and plan-review text, and an earlier
   merged pull request's cold read does not count for the next one, and
   `--pr <M>` keeps a closed and replaced pull request's cold read from
   counting for its replacement. On
   `yes`: no second cold read.

2. **The cold read** (step 1 said `no`):
   dispatch `review-code` for the pull request as in step 4
   (`dispatch_phase.sh --issue <ref> --skill review-code --pr <M>`), to a
   fresh agent, never a resumed one (step 4a's never-reuse list), with
   the task line given the cold-read words and the one agent, Codex, or
   Gemini when Codex is known to be unavailable:
   `/review-code <M> (cold read, cross-model only: codex; the final
   diff only, no earlier review entries or findings)`. Review-code step 2
   then runs only that agent's 5e read and records the words on its
   `**Depth**` line, which is what step 1 reads next time.

   **With neither agent available**, there is no cold read. First, a
   review that step 9's "A review not yet read" check finds unread goes
   to `triage-reviews`, as any unread review does; otherwise step 11's
   re-fetch would find it and block the merge again. Then say "no cold read possible: Codex and Gemini unavailable"
   on the outside-reviewer line and present the checkpoint (on the
   `findings` path, the merge question again, before `merge_pr.sh`). The
   owner decides, and a `merge` answer to that question stands: step 11
   does not run 9a again for it. The `## Checkpoint` entry's text
   records "no cold read possible" with the answer. Nothing else records
   the missing cold read, so a later pass through this point (after a
   fix round, say) tries again.

   A cold read that ends `partial`, `failed` or with no entry goes to
   `checkpoint:phase-failed` like any phase (step 4). A `retry` answer
   re-dispatches it with the cold-read task line above, never the plain
   step 4 `review-code <M>` line `next` prints (that would run a full
   review with no cold-read words, and the next pass would run a second
   cold read); when Codex was the agent that failed, the retry names
   Gemini. A `takeover` is a cold read only when the host itself runs
   the one agent's read (`cross_model_review.sh --agents codex`, or
   `gemini`, title, URL and diff only, as review-code's cold-read mode
   does); its entry's `**Depth**` line then carries the cold-read words
   naming that agent. When neither agent can run, a takeover must not
   write those words, since a Claude-only read is not cross-model. It
   writes what a taken-over PR-mode `review-code` writes (step 5): a
   complete `## Local Review` of the host's own read, with `**Depth**:
   <tier> (reason: no cold read possible: Codex and Gemini unavailable)`
   and the agents' errors in its cross-model outcome. `cold-read` still
   says `no`, the entry routes as any PR-mode review, and when the loop
   comes back to this point 9a takes "With neither agent available"
   above. (A `failed` entry instead would send `next` back to
   `checkpoint:phase-failed`, a loop.)

   Its `## Local Review` is routed like any PR-mode review, with no
   router change: `next` sends an `approved` one to `triage-reviews` (step
   9 then has nothing outstanding, so no wait) and any other verdict
   straight to `address-findings`, then the ordinary PR-mode re-review
   and `triage-reviews`. So a cold read with findings reaches triage only
   after the fix and its re-review, with review-code's own lead judgment
   as the filter before the fix (accepted; the issue asked for "through
   triage like any other source"). When the loop comes back to the
   `merge` checkpoint, step 1 finds the cold read: no second cold read. A
   review someone requested by hand goes through `triage-reviews` and the
   ordinary fix round like any other.

   The cold read is a complete PR-mode `## Local Review`, so it counts as
   a PR-mode round for review-code's round-3 convergence check; a fix
   round after it can reach round 3 one round early and skip
   cross-model. Accepted: the cold read is itself the cross-model read.

The outside-reviewer line (hand-back and checkpoints) names only the
reviewers that were asked (`host_standing_rules.md`): the cold read's
agent with ran, failed or skipped and whether it found anything of
substance, and Copilot only when someone requested it by hand and its
review was read.

### 10. The host owns every push

Dispatched phases never push — the exit contract in every handoff says so.
The host pushes when commits that change code need to reach GitHub: at
publish (step 7), after every `## Implementation` written while a PR exists
(before the next `review-code <M>` or `triage-reviews` dispatch, so the
head those phases correlate on contains the fix, and CI checks it where the
root's pull requests run CI, step 9), and before `review-code --branch`
when a merge of the base (`main`, or a package issue's `<base>`) just
landed (step 8). A push sends the whole
branch, so the record commits made before it ride along. One exception:
`merge_pr.sh` pushes its own `## Merge (...)` record commit from inside its
own gate — that is the merge script's contract, not a phase's, and
`run-issue` leaves it alone.

**Record-only commits are not pushed after each phase** (issue #465):
review and triage entries, `## Checkpoint` entries and deferred-box ticks
wait for the next code push, because each push can start CI runs (the
workspace's start none now; a root whose pull requests run CI still pays
for each) and on 2026-11-13 most pushes on a published pull request
carried records only.
Outstanding records are otherwise pushed in two places:

- **Once, before `merge_pr.sh`** (step 11): push, then check that
  `git rev-list origin/<branch>..HEAD` prints nothing and `git status
  --porcelain` prints nothing. Never run `merge_pr.sh` with a record
  commit or an uncommitted `progress.md` edit outstanding: the merge
  removes the worktree, so records not pushed by then never reach main,
  and a recording run that pushes (`--report-only`, `--force-unreviewed`)
  would publish them unasked (issue #462, a recording run publishing
  unpushed commits and uncommitted `progress.md` edits).
- **When a drive parks or the session ends**, so that a drive resumed on
  another machine reads the whole timeline from origin and does not run a
  phase again.

Until then a record lives only in this worktree; a lost worktree loses it.
Pushing records after the last review is safe even though those commits
move the head past the SHA the review named: the merge gate
(`merge_pr.sh`, #286) treats a review at SHA `R` as still current for head
`H` when `R` is an ancestor of `H` and only bookkeeping files
(`progress.md`, the roadmap) changed between them
(`_only_bookkeeping_between`), and the CI target walks back over them too,
so the final record push adds no review and no CI wait. See ADR-0013's
References for the gate rule.

### 11. Leave the worktree before merging

`merge_pr.sh` removes the worktree and deletes the branch. On the
owner's merge answer, before anything else, run `fetch_pr_reviews.sh
--pr <M>` once more and apply step 9's "A review not yet read" check: if a
review landed while he decided, do not merge; send it to `triage-reviews`
and call `next` again (after that triage it may raise `checkpoint:findings`
rather than the merge checkpoint). When the answer was `merge` at a
`findings` checkpoint, step 9a runs next, before `merge_pr.sh` (step 9a
says when the answer stands), except for a merge answer given after 9a
said no cold read is possible, which stands as given. Then, for a
workspace issue, at every `action=merge` (a resumed run's too), step 9's
"The full pass again, before the merge question" checks whether the last
full pass still stands for the head and the current `origin/main`, and
runs it again, on a trial merge when main moved, when it does not. A
failure there does not merge: it goes back to him at the checkpoint he
answered, with the failure quoted (step 9). A merge answer he gives to
a dialog that quoted a full-pass failure (that one, or the second failure
in a row before the question) stands as given, and the pass does not run
again for it while the head and main that dialog showed are current
(step 9, "When"). Before
`action=merge` (row 21), still in the worktree, push the outstanding
record commits and check that nothing is left unpushed or uncommitted
(step 10). Then `cd` to this session's root: the `root=`
that `session_root.sh` printed before step 1. Inside the worktree, `git
rev-parse --show-toplevel` is the worktree itself (for a package issue, its
owning checkout), which the merge removes.

```bash
cd "<root>"
```

then run `$WS_ROOT/.agent/scripts/merge_pr.sh --pr <M> --type <type>` for
a workspace or single-repository issue (with `--project <project>` when the
session's `project=` is not empty). For a package issue run
`$WS_ROOT/.agent/scripts/merge_pr.sh --pr <owner/repo#M>`, with
`--project <project>` when the session's `project=` is not empty, and never
`--type`: the script derives the kind from the repository and refuses a
`--type` that differs, so the call targets the package repository. It finds
the package worktree when `--project` names the instance the worktree was
made under, which the session's `project=` does. For the owning
repository's pull request the gate reads the review from the owning
checkout's committed timeline at origin's branch head (never the working
copy), and commits and pushes its record there only when the working
copy's `progress.md` is the committed one (else on the pull request); it stays
report-only for every package pull request (a gap is recorded, the merge
goes ahead). The gate enforces by default on workspace PRs (#300): a gap
refuses with exit 1 and no entry. Only the owner says skip — `--report-only` (record and proceed),
`--no-wait` (skip the CI wait and the review hold, for this one merge; a
root that never waits says so in its `ci_wait` setting instead, step 9) and
`--allow-pending-review` (merge under a
review check-run that is still running) are passed only on the owner's
explicit answer for that merge, never on the host's judgment. If the merge
does not end merged *and* the run recorded a merge entry — a `--report-only`
run (or `--force-unreviewed`) records its own `## Merge (report-only)` /
`## Merge (unreviewed)` entry and can still fail later — the next `next`
call routes to `checkpoint:merge-refused` (row 23) — surface it and record
the owner's answer (`retriage`, `address`, or `stop`) as a `## Checkpoint`
entry the same way as any other checkpoint. The entry-less paths do not
re-route: the default (enforce) refusal on a *workspace* PR exits 1 with no
entry (on a project PR the gate falls through to the report-only branch),
and a gate that passed records nothing, so a later CI, mergeability,
pending-review, or `gh pr merge` failure leaves no entry either — surface
the script's error text and ask the owner at the merge checkpoint.
Bookkeeping-only commits after the reviewed head (progress.md, work plans,
roadmap) need no new review and no new CI wait: the gate and the CI target
both walk back over them.

**A landed merge ends the run.** When `merge_pr.sh` reports the pull
request merged, the run is `done`: the host reports the merge and does not
call `next` again. The worktree is gone, and on an issue that is still open
(an earlier part, a non-default base, or an auto-close not yet visible)
step 2's probe answers `--pr none`, not `merged`, so `next` would find no
worktree (it then exits 2 and says the run is over). The next part of the
issue, if any, starts with a fresh `/run-issue <N>` (step 13). `--pr
merged`, given by hand, still short-circuits `next` to `action=done` before
any worktree or progress resolution is attempted (row 1).

One precondition belongs to step 9, not here: where this root's `ci_wait`
is `wait` and the latest `## Integrated
Review` recorded `**CI**: pending`, CI is re-checked *before* the merge
checkpoint is presented, and a CI failure is put to the owner at that
checkpoint and recorded as `**Decision**: address`, which routes to
`address-findings` — not dispatched directly, and never as a fresh
`triage-reviews` (the `merge` checkpoint's vocabulary has no `retriage`; a
re-triage need is answered `address` too). Do not let a pending-CI triage reach
`merge_pr.sh` — the entry-less failure paths above are exactly what that
re-check avoids.

### 12. Resume

Every `dispatch_phase.sh next` call re-derives the next action from the
newest `progress.md` entry; nothing lives outside the file. One
qualification: `stop` is absorbing — while a `stop` checkpoint is the
newest entry, `next` returns `action=done` with `reason=` naming the
stopped checkpoint. `/run-issue <N> --resume` re-asks that exact
checkpoint (same `**After**`, and `**Phase**` if the row carried one) and
records the new answer as a fresh `## Checkpoint` entry, which then routes
normally on the following `next` call.

### 13. An issue delivered in several pull requests

An issue can be delivered in parts, one pull request each, on one
timeline (issue 459). Each part but the last says `Part of #N` in its
body; only the last says `Closes #N`.

**What closes the issue.** A merged pull request whose body says `Closes
#N` closes it only when it merges into the repository's default branch. A
pull request into another base (a package issue's pinned base) never
closes it: at that merge's hand-back the host tells the owner the issue
stays open and why, and the owner closes it when the last part is in. The
loop never closes an issue itself.

**After each merge.** `merge_pr.sh` removes the worktree and deletes the
branch, and the run that made the merge ends there (step 11): it never
calls `next` again. The next part starts with a fresh `/run-issue <N>`:
step 1 recreates the worktree and `feature/issue-<N>` from the base; step 2
asks the issue's state first (closed → `done`, nothing to do; unreadable →
stop), then probes the pull requests: the merged one is an earlier part, an
open one is taken, a draft one or none gives `--pr none`. `next` then
answers `checkpoint:plan` (row 3a: the newest entry is the `merge` answer,
or the `## Merge (...)` record the gate wrote before a merge that landed,
and the timeline is armed).

**The post-merge plan checkpoint** shows, in the dialog: the pull request
just merged; that the issue is still open and why it can be (more parts to
come, a non-default base, or a `Part of` body written by mistake on what was
the last part: then the answer is `stop`, and the owner closes the issue);
the plan's parts and which are delivered; and the newest `## Plan Review`'s
`**Plan**` commit against the current one (`review_progress.sh plan-sha
--plan <plan.md>`). `proceed` (→ `implement`) is offered only when
`plan.md` is unchanged since that review and the plan names a part not yet
delivered; otherwise the answer is `revise` (→ `plan-task`, then
`review-plan`). `stop` ends the run as anywhere else.

**Where a pull request ends** (`pr_start.py`, read by `next`, `round` and
`sources`). After a `merge` answer, the next new work starts the next pull
request: the part's `## Plan Authored`, or its first `## Implementation`
with no `**Addressed**` that is `**Branch**`-correlated, or carries a
`**PR**` number other than the merged pull request's (a draft of the next
part that existed before it; the merged number is the newest PR-correlated
entry's since the previous boundary, before the `merge` answer; a legacy
`**PR**: #N — ...` line counts by its `#N`), or has no correlation line and is not
`complete`, whatever the status otherwise. Its first pre-push review is
round 1 with outside reviewers, and a failed first implement is retried as
`implement`. Not a start: a fix on the merged pull request's own number, a
`**PR**` Implementation when the merged number is unknown (no boundary is
guessed: a missed one only brings the rounds checkpoint early), and a
complete Implementation with no correlation line. The rounds count from
the round start, the newer of this boundary and a `restart`; `sources`
cuts only at the boundary. A `restart` moves only the round start: while a
pull request is open it keeps that pull request's earlier reviews in triage
input, and after a `merge` answer it leaves the answer standing, so the
next part's first start entry is still the boundary. A refused or failed merge is no
boundary: the `merge-refused`, `merge` or `findings` checkpoint answered
anything but `merge` disarms it, and a `## Merge (...)` record does nothing
either way. A merge made by hand with no `merge` answer recorded leaves no
boundary, and the next part's reviews would count with the last part's:
before the next part, the host records the owner's merge as a `##
Checkpoint` (`**After**: merge`, `**Decision**: merge`, `**Decided-by**:
owner`, his words in the body). A `restart` is no remedy there: it starts
the rounds over but draws no boundary, so `sources` would still list the
merged part's reviews.

## Action tokens

`next`'s full vocabulary (`review-issue`, `plan-task`, `review-plan`,
`implement`, `review-code`, `address-findings`, `publish`,
`triage-reviews`, `merge`, `done`, and `checkpoint:<name>` for the nine
checkpoint names) and the 28-row decision table that produces them live in
`$WS_ROOT/.agent/scripts/dispatch_phase.sh`'s header comment and inline comments —
read there, not here. This skill's job is routing on the printed token
(dispatch per step 4 — `implement` included — inline per step 5 (a
takeover), publish
per step 7, merge per step 11, checkpoint per step 6, `done` ends the run
cleanly) — it does not re-derive or restate the table.

## No auto-chaining

Phases never dispatch each other. Each `next` call decides exactly one
step, and every checkpoint is written as an entry before the call that
moves past it (step 6).

The host may answer a checkpoint itself, with the tokens `/orchestrator`'s
table allows, written `Decided-by: host (<reason>)`. `merge` and
`merge-refused` always wait for the owner, and so do `takeover` at
`phase-failed` and `merge` at `findings`. A host-answered checkpoint never
lets the host do a phase's work itself. Without `/orchestrator` (or the
owner's standing rule for this drive), the host pauses at every checkpoint
for the owner's answer.

## One driver per issue

A second `run-issue` on the same issue, or a hand edit to `progress.md`
mid-run, is out of contract (ADR-0014). `--check-exit`'s entry-count
comparison is the only detection available, and it reports `MISSING` or an
unexpected type rather than guessing at what happened.

## Scope

What this loop covers at its edges, and what it deliberately leaves out,
per the owner's own notes on the plan for issue #276 and the plan for
issue 429:

- **Field mode** (#208/#209) — the publish and merge steps here are
  GitHub-only; a non-GitHub publish path is a separate, later change to
  those two steps, not something this loop's design anticipates.
- **Where a project issue's records go under other records settings** —
  `--type project` runs end to end with the records in the repository the
  issue belongs to (the default setting). A records location outside the
  repository, or untracked records, is the records lookup of issue 393.
- **One owning repository per issue (supported); more than one is not.**
  An ADR-0012 package issue (`owner/repo#N`) is driven end to end in the
  checkout of the one repository that owns it: its branch starts from the
  base (the project's pin of that repository, or the owner's `--base`;
  step 1), the pre-push review diffs against `origin/<base>` and step 8
  merges it, publish targets that repository and base, and the merge gate
  reads the review from that checkout's committed timeline at origin's
  branch head and commits its record there only when the working copy's
  `progress.md` is the committed one. Package pull requests stay report-only at the gate (enforcement
  is for workspace pull requests). Sibling repositories in the package
  worktree are for building against: a sibling's own pull request is
  merged with `--pr <owner/sibling#M>` (with `--project <project>` when
  `project=` is not empty, and no `--type`), its gate reads no timeline and its
  record goes on that pull request. The records gate (`records_path` in
  `_resolve_work_plans_dir.sh`) refuses the siblings, and the worktree's
  top folder, for every records read and write a script makes:
  `progress_append.sh`, every `review_progress.sh` subcommand that takes
  a path (`findings` and `check` included), the resolver,
  `dispatch_phase.sh` and the merge gate. Composition stays the adapter's
  (ADR-0012): `run-issue` passes `--layer` and `--package-repos` through
  and reads only the worktree's `.worktree-repos` manifest, through
  `dispatch_phase.sh`.
