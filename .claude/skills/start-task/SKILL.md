---
name: start-task
description: "Claude Code only — create or enter the worktree for an issue/skill and cd the session into it. Wraps worktree_create.sh / worktree_enter.sh so all project policy (issue checks, branch naming, skill allowlist, --plan-file draft PR, --workflow scaffolding) still applies."
argument-hint: "--issue <N> --type <workspace|project> | --skill <name> --type workspace [--branch <name>] [--parent-issue <N>] [--plan-file <path>] [--workflow <name>]"
session_scope: both
---

# /start-task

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

**The `|| echo .` fallback is required, not decoration.** The user tier is
optional — `--check` and ADR-0016 both say so — and on a machine without it
the file does not exist. A bare `cat` would leave `$WS_ROOT` empty and turn
every command below into `/.agent/scripts/...`, which is worse than the
relative path it replaced. With the fallback, `$WS_ROOT` is `.` and a
workspace session behaves exactly as it did before this idiom existed.

Replace the two-step `worktree_create.sh && source worktree_enter.sh` ceremony with a single command that ends with the session inside the new worktree.

## When to use

- Starting work on a GitHub issue (`/start-task --issue 180 --type workspace`)
- Starting a skill worktree (`/start-task --skill research --type workspace`)
- Re-entering a worktree that already exists (auto-detected; no extra flag needed)

## When not to use

- The session is **already inside a worktree.** /start-task refuses in that case to avoid nested worktrees. Step 1 below detects this and stops; tell the user to exit the current worktree first.
- You want a worktree without entering it (e.g., creating one for another agent). Call `worktree_create.sh` directly.
- The framework is **not Claude Code.** This command depends on the Claude Code slash-command mechanism (a persistent shell where `cd` carries forward across tool calls). Codex / Gemini agents use per-command shells and stay on the existing `worktree_create.sh` + `worktree_enter.sh --print-path` / `--shell-snippet` flow.
- **Values containing embedded whitespace** (e.g. `--branch "feature/foo bar"`). Slash-command argument forwarding flattens user-supplied quotes; the inner whitespace will not be preserved across the boundary. Call `worktree_create.sh` directly for those cases.

## Argument handling

`$ARGUMENTS` contains the user's flags exactly as typed, as a flat string. The bash idioms below pass it **unquoted** so the shell word-splits it into separate flag tokens — this is what makes the typical multi-flag case (`--issue 188 --type workspace`) work. The invocation block is bracketed with `set -f` / `set +f` to suppress glob expansion: without the bracket, values containing `*`, `?`, or `[` (e.g. `--branch main*`, `--plan-file /tmp/*.md`) would expand against the cwd before reaching the script.

Two limitations of slash-command argument forwarding worth knowing:

- **Embedded whitespace in a value is not preserved.** `/start-task --branch "feature/foo bar"` flattens to `--branch feature/foo bar` at the slash-command boundary, then word-splits into three tokens. There is no recovery mechanism at this layer. For values with embedded whitespace, call `worktree_create.sh` directly. (Listed in "When not to use" above.)
- **Shell metacharacters in values** (`;`, `$`, backticks) reach the underlying scripts as literal characters. With `set -f` disabling glob expansion and bash not re-expanding variable contents, direct injection at the slash-command boundary isn't the concern; the actual risk is downstream — these characters can have unexpected meanings to the scripts that consume the values (as branch names, file paths, or in error messages). For values that need metacharacters, call `worktree_create.sh` directly with proper shell quoting.

## Steps

### 1. Refuse if already in a worktree

The check below uses `git rev-parse --git-dir` vs `--git-common-dir`: in the main tree they're equal; in a linked worktree they differ. This is the most reliable git-native test for "am I in a linked worktree", regardless of where the worktrees live on disk.

```bash
if ! GITDIR=$(git rev-parse --git-dir 2>/dev/null); then
    echo "Not in a git repository: no linked worktree to refuse; step 2a decides whether this directory is a session's root."
else
    COMMON=$(git rev-parse --git-common-dir 2>/dev/null)

    # Resolve to absolute paths so the comparison is robust.
    GITDIR_ABS=$(cd "$GITDIR" && pwd -P)
    COMMON_ABS=$(cd "$COMMON" && pwd -P)

    if [ "$GITDIR_ABS" != "$COMMON_ABS" ]; then
        echo "Already inside a linked worktree:" >&2
        echo "  $(git rev-parse --show-toplevel)" >&2
        echo "Exit it first (cd back to the main workspace), then re-run /start-task." >&2
        exit 1
    fi
fi
```

If the test passes, the session is in the main tree — proceed. Outside a git repository the step does not stop: go on to step 2a, where `session_root.sh` refuses any directory that is not a session's root (a project root need not be a git repository).

### 2. Resolve the workspace root — do NOT `cd`

Locate the scripts through `$WS_ROOT` (see **Workspace root** above). Do **not**
`cd` to the workspace first: `worktree_create.sh` / `worktree_enter.sh` derive
`--type` and `--project` from the *current* directory when you omit them, so
moving out of the project checkout would throw away the one signal that says
which project this is.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
```

An explicit `--type` / `--project` in `$ARGUMENTS` always wins over the
derivation, so passing them is still correct and unambiguous — omit them only
when the session is already inside the checkout you mean.

### 2a. Refuse an issue of another root

A session works only under the root it was launched in: the workspace
checkout, or a registered project root (ADR-0018 decision 6;
`docs/design.md`, "Sessions and roots"). A worktree of another root is
created by a session started there, never from here. Check before anything
is created:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
set -f; set -- $ARGUMENTS; set +f
T=""; P=""
while [ $# -gt 0 ]; do
    case "$1" in
        --type) T="${2:-}" ;;
        --project|--repo) P="${2:-}" ;;
    esac
    shift
done
[ -n "$P" ] && [ -z "$T" ] && T=project
"$WS_ROOT/.agent/scripts/session_root.sh" ${T:+--type "$T"} ${P:+--project "$P"}
```

If it exits non-zero, surface its message verbatim and **STOP**: it names
the directory to start a session in for this issue (or says why this
directory is no session's root). Do not `cd` elsewhere to get round it.

If it passes with `--type project` and no `--project`, and it printed a
non-empty `project=<name>`, append `--project <name>` to `$ARGUMENTS` in
step 3, so `worktree_create.sh` resolves this session's project rather than
its single-registered fallback.

If it printed a `subdir=<x>` line (a session started in `<root>/<x>/` of a
root in no git repository, ADR-0023), say the session runs from
`<root>/<x>/` in the report. `subdir=` names a directory, not a distro;
nothing else reads it.

Then, when it printed a non-empty `project=<name>`, ask the project's
adapter which distro this session works on, from this session's directory
(before step 4's `cd`; ADR-0024):

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/adapter" --from "$PWD" --project <name> session_distro
```

Remember the answer for step 5, and say it there once:

- It prints a name `<d>`: report
  "distro `<d>`: the distro this session is working on". At the top of a
  root with one distro, this names that one.
- It prints nothing (a project type or route without a distro): say
  nothing about a distro.
- It exits non-zero (for example, a root with several distros and this
  directory in none of them): show its message as it is. This does not
  stop the task; a step that needs a distro refuses on its own.

### 3. Resolve the worktree path (existing → create-new fallback)

Exit-code-checked idiom — error text from `worktree_enter.sh`'s failure paths goes to stderr, so `2>/dev/null` suppresses it and `$WT` never captures error or usage text (enforced by `$WS_ROOT/.agent/scripts/tests/test_worktree_enter_stderr.sh`).

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
# Disable glob expansion for the unquoted $ARGUMENTS expansion below.
# Word-splitting still happens (so `--issue 188 --type workspace` becomes
# 4 args), but glob characters in values (e.g. `--branch main*`,
# `--plan-file *.md`) won't expand against the cwd. Restored in every
# branch exit.
set -f
ENTER_RC=0
WT=$($WS_ROOT/.agent/scripts/worktree_enter.sh $ARGUMENTS --print-path 2>/dev/null) || ENTER_RC=$?
if [ "$ENTER_RC" -eq 0 ]; then
    set +f
    # Worktree already exists for this issue/skill.
    :
elif [ "$ENTER_RC" -eq 3 ]; then
    # The worktree exists but was made for another distro than the one this
    # session's directory chooses (ADR-0024). Run it again to show its
    # message, surface that verbatim and STOP: never create over it.
    $WS_ROOT/.agent/scripts/worktree_enter.sh $ARGUMENTS --print-path >/dev/null
    set +f
    exit 1
elif WT=$($WS_ROOT/.agent/scripts/worktree_create.sh $ARGUMENTS --print-path-only); then
    set +f
    # New worktree created; $WT is the path.
    :
else
    set +f
    # Creation failed. The script already wrote its error to stderr.
    # Surface the error to the user verbatim and STOP. Do not proceed to step 4.
    #
    # Recovery: a partial creation may have left a worktree on disk even on
    # non-zero exit (e.g., set -e fires after `git worktree add` succeeds but
    # before bookkeeping finishes). Run `$WS_ROOT/.agent/scripts/worktree_list.sh`
    # (it works from a project root outside git) and, if anything under
    # worktrees/<type>/ (a project's: its root's worktrees/, or its
    # override) matches, offer the user
    # `$WS_ROOT/.agent/scripts/worktree_remove.sh --issue <N> --type <type>` (or
    # `--skill <name>`) to clean up before retrying.
    exit 1
fi
```

- The `2>/dev/null` on the enter step suppresses the "No worktree found" message — that's the expected non-error case for our flow.
- Exit 3 from `worktree_enter.sh` means the worktree was found but not entered: its `.worktree-repos` records `distro=<d>`, and the adapter's `session_distro` from this session's directory names another distro. The message names both; report it and stop.
- Both scripts exit non-zero on real failures; the `elif`/`else` chain handles each.
- If `worktree_create.sh` accepts an unknown flag (e.g., a typo), it errors with `Unknown option <flag>` on stderr (in `--print-path-only` mode, set up by an early pre-scan in the script) and exits non-zero.

> Argument compatibility: `worktree_enter.sh` accepts `--issue`/`--skill`/`--type`/`--project`/`--repo-slug`. `worktree_create.sh` accepts those plus `--branch`/`--parent-issue`/`--plan-file`/`--workflow`/`--layer`/`--package-repos`/`--base`. For multi-project disambiguation, use `--project <name>` (a registered project name; `--repo` is a deprecated alias) — both scripts accept it. `--repo-slug` only overrides the repository slug used for naming. Creation-only flags (`--branch`, `--parent-issue`, `--plan-file`, `--workflow`, `--layer`, `--package-repos`, `--base`) cause `worktree_enter.sh` to reject the call as "Unknown option", which makes the `if` branch fail and the `elif` (creation) branch run. That's the correct behavior: those flags only make sense at creation time. `--layer`/`--package-repos` (ADR-0012, `ros2_colcon` package worktrees) additionally require a qualified `--issue owner/repo#N` — re-entry after creation uses that same qualified `--issue owner/repo#N --type project --project <name>` form on `worktree_enter.sh`/`worktree_remove.sh`, never `--layer`/`--package-repos` again. `--base <branch>` (issue 429) goes with `--layer`/`--package-repos` only: the owning repository's new branch starts from origin's `<branch>` and the manifest records it as `base=`. Without `--base`, creation takes the project's pin of the owning repository as the base of a new owning branch and refuses when the pin is no branch: a package worktree's owning branch is never started from origin's default branch by omission (`--branch` is refused with `--layer`). With `--parent-issue` the pin is not read and the branch starts from the parent's branch. An owning branch that already exists needs `--base` naming the branch it started from (checked: origin has it, and the branch shares history with it); otherwise creation refuses and rolls back. The exception is `--parent-issue`, where `--base` is refused: an owning branch that already exists is accepted, no `base=` is recorded (a note says so), and `dispatch_phase.sh base --base <branch>` records one later.

### 4. Enter the worktree

`cd` into the worktree path captured in step 3:

```
cd "$WT"
```

`cd` is used uniformly across `--type workspace`, `--type project`, and `--skill` modes. Project worktrees live in a separate git repo from the workspace; the native `EnterWorktree` tool would reject them because `git worktree list` from the workspace tree doesn't include them. `cd` doesn't care which repo owns the directory, so one mechanism covers every mode.

**If `cd` fails:** the worktree path was just printed by a successful `worktree_create.sh` (or returned by `worktree_enter.sh` for an existing one), so failure here is anomalous — a filesystem race, a permissions problem, or the directory was removed externally between steps 3 and 4. Report the error and run `$WS_ROOT/.agent/scripts/worktree_remove.sh --issue <N> --type <type>` (or `--skill <name>`) to clean up before retrying.

### 5. Confirm to the user

After `cd` returns successfully, briefly tell the user:

- Which worktree they're now in (issue/skill, branch)
- Whether it was newly created or pre-existing (you know from step 3 — the `if` branch hit means existing, `elif` means new)
- Any setup messages the underlying scripts printed (e.g., "Branch is up to date with origin")
- The distro this session is working on, as step 2a's `adapter session_distro` answered (a name, or its refusal message as it is; nothing when it printed nothing)
- When step 2a showed a `session_distro` refusal and step 3 entered an existing package worktree, that the worktree's recorded distro (`distro=` in its `.worktree-repos`) was not compared with this session's: step 3 discards `worktree_enter.sh`'s stderr, where that note goes

## Manual verification

After changes to this skill, run these checks from a fresh main-tree session to confirm behaviour. End-to-end automation would require a Claude Code SDK test harness; declined as out-of-scope (issue #188).

1. **Typical case** — `/start-task --issue <test-N> --type workspace`. Expected: step 3's `elif` fires; new worktree created at `worktrees/workspace/issue-workspace-<test-N>/`; `cd` succeeds; session lands in the new worktree.

2. **Skill case** — `/start-task --skill research --type workspace`. Same flow with a skill-worktree path (`worktrees/workspace/skill-research-<TS>/`).

3. **Project case** — `/start-task --issue <test-N> --type project` against a configured project repo. Expected: step 3's `elif` fires; new worktree created under the project's own root (`registry_worktree_dir`; only a project registered in `.agent/projects.local` has worktrees, issue #265); `cd` succeeds. This is the case the previous `EnterWorktree`-based flow failed (the project worktree belongs to a separate git repo from the workspace, which `git worktree list` doesn't see); confirms uniform `cd` covers it.

4. **Re-entry case** — exit the worktree from check 1 (`cd -` back to the workspace root), then re-run the same `/start-task --issue <test-N> --type workspace`. Expected: step 3's `if` branch fires (existing worktree found); no new creation; `cd` puts the session back in the existing worktree.

5. **Glob safety (structural check)** — inspect step 3 of this skill body and confirm `set -f` precedes the `if` block and `set +f` is restored in each of the four branches. Without these, an invocation containing values like `--branch main*` or `--plan-file *.md` would glob-expand against the cwd before reaching the script. The bracket makes the failure mode structurally impossible.

6. **Root outside git** — from a registered project root that is not a git repository (a plain directory holding clones), `/start-task --issue <owner/repo#N> --type project --layer <l> --package-repos <r>`. Expected: step 1 prints that it is not in a git repository and does not stop; step 2a passes; the package worktree is created under the root's `worktrees/`. From a plain subdirectory of that root, step 2a passes and prints `subdir=` when neither the root nor a directory between holds a `.claude` or a `.mcp.json`, and refuses, naming what it found, when one does (ADR-0023); from a dot-directory of the root, or the root's worktrees directory, it refuses.

## Exit semantics

- To return the session to the previous directory: `cd -` (Bash returns to whatever directory `cd` was invoked from). Any other `cd` works too. The worktree stays on disk.
- To delete the worktree: `$WS_ROOT/.agent/scripts/worktree_remove.sh --issue <N> --type <type>` (or `--skill <name>`). `make merge-pr PR=<N>` also removes the worktree as part of the merge flow.

## Why a wrapper around `cd <path>`?

Plain `cd <some-path>` would work — but only after `worktree_create.sh` has run, since the path is what the script computes (issue → branch name → worktree directory). And `worktree_create.sh` is where all the policy lives:

- Issue-first policy (lookup, closed-issue warning, PR-vs-issue check)
- The workspace/project repo distinction (two repos managed in one tree)
- Branch naming conventions (`feature/issue-N`, `skill/<name>-<ts>`) that pre-commit hooks and `merge_pr.sh` depend on
- Parent-issue branching for sub-issues
- Skill worktree allowlist (`research` and `inspiration-tracker`, `--type workspace` for the workspace and `--type project` for a project, whose worktree is of the project's home repository; and `onboard-project`, which `/onboard-project` uses with `--type project` for a project that uses no issues)
- `--workflow` progress.md scaffolding in the issue's own checkout (its `work-plans/issue-N/` records folder; for a package worktree, the owning repository's checkout inside it), where the records lookup reads it; an existing progress.md is kept
- `--plan-file` draft-PR creation with AI signature (a relative plan path is relative to the directory the script runs from, the session's directory in step 3)
- Cross-repo PR targeting for project-type worktrees

This skill keeps `worktree_create.sh` as the source of truth for that policy, resolves the worktree path (existing → create-new fallback) consistently across workspace/project/skill modes, and `cd`s into the result — all in one slash-command invocation.

## Implementation note

Slash commands in Claude Code are markdown instructions — there is no executable file behind `/start-task`. The agent reads this body and runs the Bash calls in sections 1–4 (path resolution in 3, `cd` in 4). The flow is intentionally short and prescriptive so it's reliable across model versions.
