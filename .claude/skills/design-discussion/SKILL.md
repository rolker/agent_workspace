---
name: design-discussion
description: A two-way conversation that works out the goals, design and roadmap of one level (the workspace, a project, or a part of either). Revises a level that has them, creates a project's design and roadmap where it has none, or carves a part out as a sub-design of its parent. Finds blind spots on both sides, and saves every decision, open question and reason in tracked documents and in record files beside the design (the discussion's issue holds only a pointer), so later sessions resume from them. Never implements.
session_scope: both
---

# Design discussion

> **Trial version.** From the workspace issue that introduced it (#370; open): Revise,
> Carve and Create, with the lessons of the uses so far. Recorded: a Revise use
> (2026-11-23) and a use shaped like Create (2026-12-04, before Create was written); no
> Carve use yet. The first use of Create, of the lessons as written here and of the
> record kept in files beside the design (since 2026-12-17; before, it was comments on
> the anchor issue) is itself a use to record. The outcome of each use, and whether to
> settle, revise or remove the skill, goes in a comment on rolker/agent_workspace#370
> (the full name: a project session's `gh` reads a bare number as the project's issue).
> Revisit when a Carve use and a Create use are recorded, or on 2026-12-31 if they are
> not, whichever comes first; at that point the skill is revised or removed, not left
> as a trial. A rule marked *untested* came from no observed failure and is here for the
> trial to test. A rule with a *Why* came from a real session, from a failure or from
> what worked there (the dated comments on #370); it can go when its reason does.

## Usage

```
/design-discussion <topic>
```

Use it when the user wants to work out or challenge the goals, design or roadmap of the
workspace, a project, or a part of one; asks whether something is a good idea; or wants
to split a sub-component or a new feature off as a part with its own design. Reach for
it before the first implementation issue of a new design, not only when doubts appear.

**Before this** (optional): `/research` on the topic, then `/brainstorm` for options;
Step 1 reads what they left. Both are available in a project session too.

It is a conversation, and its product is the level's tracked documents. A discussion
bigger than one session loses its details unless they are saved where every later
session reads them, until the work is done. So everything decided, everything still open
and the reason for each decision is offered for a tracked place during the session, and
written there on the user's yes (Step 7). The scratchpad holds in-session notes only: it is one
machine, untracked, and a fresh session does not see it, so it is never the home of a
decision. The skill writes no code and no work plan.

Run the conversation on the strongest model available. Send research and measurements to
cheaper agents.

Workspace scripts are written `$WS_ROOT/.agent/scripts/...`. Resolve `$WS_ROOT` at the
head of each command chain (shell state does not persist between tool calls):

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
```

`~/.claude/agent-workspace-root` is written by the user-tier install and names the
workspace's main checkout; without it the fallback is the cwd, right in a workspace
session.

## Steps

### 0. Level, use, anchor and documents

- **Level.** Ask which level the discussion is about: the workspace, a project, or a part
  of either (ADR-0022). For a part, read its parent's goals first. *Why: the same failures
  showed up on a workspace redesign and a project redesign; the level and its parent's
  goals were never named up front (#370, 2026-10-12).*
- **The level's own session.** At a root that is a repository of its own, `gh`,
  `sitrep_root.sh` and the worktree route all act on the session's root (the cwd).
  Discuss a level in a session started at its root: a project's level from a workspace
  session, or the reverse, writes to the wrong repository. If the level belongs to
  another root, say so and stop before any tracked write. A project whose root is not
  a git repository of its own (a folder holding its package repositories) is still
  discussed from a session at that root, but there `gh` and the worktree act on the
  anchor repository instead (below): the anchor issue and its drafts belong to one of
  the package repositories, and every `gh` call names it with `-R`.
- **Use.**
  - **Revise**: the level has goals, design and roadmap; challenge and revise them. A
    project with a design and a roadmap but no goals is Revise too (Step 0 "Documents").
  - **Carve**: split a sub-component or a new feature off as a part, with its own goals,
    design and roadmap, as a sub-design of the parent (the Carve section below). A
    carve at a root that is not a git repository is not supported yet: the parent
    roadmap's pointer cells are relative to the project root, and the Carve landing
    check reads one repository's worktree, so it cannot follow them from inside a
    package repository. Say so, and record the carve as open in the state file (Step 7,
    "The record").
  - **Create**: a project has no design or no roadmap; record where the missing one goes,
    then draft it there (the Create section below). A part with no documents of its own
    is Carve's. A project whose only missing document is answered `none` is Revise.
- **Anchor issue.** At the start, ask whether the discussion already has an issue: its
  number is how a resumed discussion's record is found (Step 1). If it has none, offer to
  open one before the first tracked write (Issue-First Policy); open it only on a yes.
  Every session writes its drafts and its record on that issue's branch and resumes from
  there; the issue holds a pointer to the record (Step 7, "The record"). The branch is
  checked out in a worktree made by the root's own route for issues. At a root that is
  not a repository of its own, the issue is the anchor repository's and so is the
  worktree, and the offer waits until every check under the anchor repository (below)
  has passed.
- **No anchor issue, no record.** If the user declines the anchor issue, say plainly
  that nothing from this session can be saved for later sessions: the drafts and the
  record files go on its branch, and the pointer on the issue (Step 7). The
  conversation may still run, but stop before any tracked write (no worktree, commit,
  comment or file), as for a project that uses no issues (below). Offer the anchor issue
  again before the session ends.
- **A project that uses no issues is not supported yet.** Whether it uses them is the
  `issues` fact of `"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --facts
  --format text`, run in the project's root; ask the user when it is `unknown`. The
  audit's `no` covers more than one case. Read its `github` fact from the same output
  first:
  - `github` is `no` with the evidence `the root is not the top of a git repository, so
    it has no remote of its own`: the root's `github` and `issues` facts are about a
    folder with no repository, not about the project's repositories, so they do not
    stop the discussion. They stay as the audit prints them. The same evidence is
    printed for a root nested inside another git repository, so the anchor repository
    (below) must be a checkout under the root that is the top of its own repository
    before anything asks `gh` or git about it. Never ask `gh` from the root here: `gh`
    walks up from a folder, so at a nested root it would resolve the enclosing
    repository. Go through the anchor repository's checks (below), the issues test
    among them, in their order.
  - `github` is `no` with any other evidence, or `unknown` (no GitHub repository of the
    root's own, or one gh could not read): say so plainly and stop before any tracked
    write: no worktree, commit, comment or file.
  - `github` is `yes`: its evidence names the repository (`gh repo view resolves the
    repository to github.com/<owner/repo>`). Show that `<owner/repo>` to the user and
    query it explicitly, `gh repo view github.com/<owner/repo> --json hasIssuesEnabled --jq
    .hasIssuesEnabled` (the field the audit itself reads), passing `-R github.com/<owner/repo>`
    on every later `gh` call for this project too:
    - `false`, or the call fails (issues disabled, or cannot be read): say so
      plainly and stop before any tracked write: no worktree, commit, comment or file.
    - `true` (issues enabled, but none was ever opened, which the audit counts as not
      using them): explain that to the user, since the discussion is saved on an anchor
      issue's branch and the project has no issue yet, and ask whether to open the
      project's first issue as the anchor. On a yes, open it as the anchor issue
      (above), with its title and body shown in full and checked against the project's
      `.agents/README.md` rules first, and the body written and signed as Step 7 says
      (identity in the same chain, `--body-file`). Write the body with a quoted heredoc
      and pass the title without shell expansion, never typed inside double quotes, so
      no backtick span, `$` or `$(...)` in either is run or expanded: the chain in `brainstorm` Step 4 item 2,
      with `-R github.com/<owner/repo>`. Report the issue's URL only when that chain exits 0. The
      session then proceeds as for any anchored discussion. On a no, say
      plainly that nothing can be saved and stop before any tracked write, as above.

  Where no anchor can be had, the skill has nothing to
  write to or resume from, and no worktree route that needs no issue. The
  modular-workflow issue (#544: GitHub-optional backends, files as work items, work keyed
  by branch) and the records-lookup issue (#393: where a project's records live) are
  where that support comes from.
- The anchor repository, at a root that is not the top of a git repository: the
  anchor issue belongs to the repository that owns the level, because each repository
  keeps its own records branch, close to its code, and the home repository keeps
  project-wide records only (decided on rolker/agent_workspace#727). Never fall back to
  the root and never guess a repository. Each check below only reads, and all of them
  come before the anchor issue is offered, so a refusal stops before any tracked write.
  - The distro. At a root that holds several distros, the directory a call comes from
    chooses the distro, and the adapter, the home lookup and the worktree route refuse
    a call from the root itself. So a discussion there is held in a session started
    inside the distro's folder (`<root>/<distro>/`). Ask the adapter from the session's
    directory, `"$WS_ROOT/.agent/scripts/adapter" --from "$PWD" --project <project>
    session_distro` (as `start-task` does). A distro name, or nothing (a type or route
    with no distro), goes on. A refusal: show its message as it is and stop before any
    tracked write; when it says the root holds several distros, the fix is a session
    started in the distro's folder. Every call below runs from the session's directory.
  - A part that lives inside one package repository anchors on an issue of that
    repository. Ask the user which repository it is. Its checkout is the path
    `"$WS_ROOT/.agent/scripts/adapter" --project <project> repos` prints for that name
    (each line is `<name>:<path>`, one per layer that holds it). When it refuses, or
    prints no line of that name, show what it printed and stop before any tracked
    write. When the name is on more than one line, show those lines and ask which
    one; the checkout and the layer (below) both come from that one line.
  - A level that spans the project (the project's own goals, design or roadmap)
    anchors on an issue of the project's home repository. Its checkout is what the
    workspace's home lookup prints, run from the session's directory:

    ```bash
    (source "$WS_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" && records_home_root "$PWD")
    ```

    When it refuses, show its message as printed and stop before any tracked write,
    whatever the reason (an unset `home_repo`, a name the project's repositories do
    not have, a path that is not the top of its own repository, an adapter that
    failed): none leaves a repository to anchor on, and none is guessed. Its message
    names `project_setting.sh set <project> home_repo=<repo>`; setting it is a write on
    its own yes, in the workspace checkout's settings file. `project_setting.sh list`
    is not used here: it resolves from the root, so at a root of several distros its
    `# home_repo:` line is never resolved.
  - The checkout must be a repository of its own under the root:
    `git -C <checkout> rev-parse --show-toplevel` prints the checkout itself (compare
    the two as physical paths, `pwd -P`), and the checkout is not the root. Otherwise
    say so and stop before any tracked write. At a single-repository project's root
    nested in another repository, `adapter repos` prints the root itself, and its
    origin is the enclosing repository's; this check is what keeps the anchor off that
    repository. Only a project type with layers has package repositories under its
    root.
  - The repository's `<owner/repo>` is what the adapter's contract verb prints for the
    checkout, `"$WS_ROOT/.agent/scripts/adapter" --project <project> scope_for_pr
    <checkout>` (ADR-0011), and every later `<owner/repo>` is spelled exactly as it
    printed. When it fails, show its message and stop before any tracked write. It
    drops the host, so check that origin's own URL names github.com, without printing
    the URL (it can hold a credential):

    ```bash
    git -C <checkout> remote get-url origin | grep -Eiq '^(https://([^/@]+@)?github\.com/|ssh://([^/@]+@)?github\.com(:[0-9]+)?/|[^/@:]+@github\.com:)' && echo "origin is on github.com" || echo "origin is not on github.com"
    ```

    Not on github.com: say so and stop before any tracked write. Then check that `gh`
    in the checkout resolves that same repository, `(cd <checkout> && gh repo view
    --json nameWithOwner --jq .nameWithOwner)`, the names compared ignoring case. Every
    `gh` call here names `-R`, but `dispatch_phase.sh where` (below) makes this check
    and refuses on a mismatch, after the anchor issue and the worktree exist; a
    checkout with an `upstream` remote is the usual cause, since `gh` prefers it when
    no default is set. On a mismatch or a failure, say so and stop before any tracked
    write (`gh repo set-default <owner/repo>` in the checkout fixes the mismatch, a
    change on its own yes). Show `<owner/repo>` to the user.
  - The issues test of the `yes` case, on that repository: `gh repo view
    github.com/<owner/repo> --json hasIssuesEnabled --jq .hasIssuesEnabled`, with
    `-R github.com/<owner/repo>` on every later `gh` call. `false`, or the call fails:
    say so plainly and stop before any tracked write. `true`: go on.
  - The layer is read from the checkout's own path, so the two cannot disagree: the
    path is `<layer folder>/src/<repo>`. A layer folder under `layers/main/` is named
    `<layer>_ws`, so the layer is its name without the `_ws`; anywhere else the folder's
    name is the layer, or `_unnamed` when the layer folder is the root itself or a
    distro's folder. The worktree route builds from that same path.
  - Check the layer and the pin, `"$WS_ROOT/.agent/scripts/adapter" --project <project>
    repo_pin <repo> --layer <layer>`, `<repo>` being the checkout's last folder. It
    refuses a layer the project does not define and a repository that layer does not
    pin: show the refusal and stop before any tracked write. It prints
    `<ref>` and its kind, separated by a tab. A `branch` is where the drafts' branch
    starts. A `tag`, `commit` or `unknown` is no branch, and the worktree route refuses
    it unless `--base` names a branch: ask the user which branch the drafts start from,
    and stop before any tracked write when none is named.
  - Only now offer the anchor issue, if the discussion has none, in that repository,
    `-R github.com/<owner/repo>`, its body written and signed as Step 7 says.
  - The drafts' worktree is a package worktree of that one repository:
    `/start-task --issue <owner/repo#N> --type project --project <project> --layer
    <layer> --package-repos <repo>`, `<owner/repo>` spelled exactly as `scope_for_pr`
    printed it, case included: the adapter puts the drafts on `feature/issue-<N>` only
    when the two match exactly. Add `--base <branch>` naming the branch the
    drafts' branch starts from in two cases: that branch already exists (a discussion
    resumed after its worktree was removed), or the pin is no branch (above). Only a
    project type with layers has this route; another type refuses `--layer`. A refusal
    here comes after the anchor issue was opened: show it, and stop before any other
    tracked write.
  - Where the drafts are written. The package worktree's top folder is no git
    repository: the owning repository's checkout inside it is. Every write for this
    anchor runs there (Step 7's identity, each commit, the push and `gh_create_pr.sh`,
    which refuses a folder outside every repository). That directory is the one line
    `"$WS_ROOT/.agent/scripts/dispatch_phase.sh" where --issue <owner/repo#N> --type
    project --project <project>` prints, the lookup `run-issue` uses for a package
    issue; it refuses when `gh` there resolves another repository. Call it `<drafts>`.
    When it refuses, show that and stop before any write.
  - The Documents lookup below reads the project's settings, whose paths are relative
    to the root. A document's path in the drafts is its path under the anchor
    repository's checkout (`<checkout>` above), taken from under `<drafts>` instead: a
    document at `<root>/<x>/docs/design.md` with `<checkout>` at `<root>/<x>` is
    drafted at `<drafts>/docs/design.md`. A document outside the anchor repository's
    checkout is in another repository, which this route does not write: say so, and
    record its drafts on the anchor issue (Step 7, "No document").
- **Documents.** Find the level's documents where every reader finds them. Where one is
  missing, say so and ask; never guess a location.
  - **A project's root:** its goals, design and roadmap are where the project's settings
    say. `"$WS_ROOT/.agent/scripts/session_root.sh"` prints the project's name as
    `project=`; ask the one lookup every reader uses, once per document:

    ```bash
    WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
    "$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> goals
    "$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> design
    "$WS_ROOT/.agent/scripts/project_setting.sh" doc <project> roadmap
    ```

    - `set <path>[#<heading>]`: the project's recorded answer. Use it without asking.
    - `none`: the project keeps no such document, by its own answer. Look nowhere else;
      Step 7's "No document" applies to it.
    - `fallback <path>`: not recorded; a fixed list of names (roadmap: `docs/roadmap.md`,
      `docs/ROADMAP.md`, `ROADMAP.md`; design: `docs/design.md`) found `<path>`. It is a
      suggestion: ask whether it is the project's roadmap (or design) before relying on
      it.
    - nothing, with the reason on stderr: not recorded and nothing found (exit 1; goals
      has no fixed list, so unrecorded goals always land here), a recorded file that is
      missing (exit 1), or a recorded value the lookup refuses (exit 2). Say so, with the
      reason. For goals, offer the goals the project's own design or README names; else
      ask where they are.
    - nothing, exit 2 with the reason `the registry <file> has errors`: the registry
      itself is broken, not this setting. Nothing, exit 3: no project is registered under
      that name. Neither is about the document: show the message, offer to record
      nothing, and have the registry (from a workspace session) or the name fixed first.

    When the user names or confirms a place that is not recorded, offer to record it,
    `"$WS_ROOT/.agent/scripts/project_setting.sh" set <project> '<key>=<value>'` (the
    value `<path>`, `<path>#<heading>` or `none` when the project keeps no such document,
    quoted as one argument in single quotes, since a `` ` `` or `$` in a heading would
    run in double quotes; a `'` in it is written `'\''`), as a write on its own yes. Then run `doc` for that key
    again: exit 0 is recorded; exit 1 means the file it names is not written yet (say
    so); exit 2 means the lookup refuses what `set` took (a roadmap that is a symbolic
    link or reached through one): show the reason, and offer to remove the key
    (`project_setting.sh unset <project> <key>`) or name another file, each its own yes.
    That settings file lives in the workspace checkout, per machine and untracked;
    it is the one thing a project session writes outside its root. `set` refuses a value
    a reader cannot follow and says why (the limits are listed in `onboard-project`
    step 3c: inside the project, only ASCII letters, digits, `.`, `_`, `-` and `/` in
    the path, and a roadmap that is a whole Markdown file, not the README, an agent
    instruction file or the design): show the refusal as printed, as a limit of the
    workspace's readers, never as a fault of the project, and never suggest moving the
    project's files to fit. When it cannot be recorded, or the user declines, keep the
    answer as an open item as Step 7 "No document" says, so later sessions find it.
  - **The workspace:** it is not a registered project and has no settings.
    `"$WS_ROOT/.agent/scripts/sitrep_root.sh"` reports its roadmap as `roadmap=` and its
    design as `design=` (the fixed lists above); its goals are
    `README.md#workspace-goals`.
  - **A part:** its roadmap is the sub-roadmap file its parent's `| Sub-roadmap | Root |`
    row names (a part has no settings of its own; ADR-0022). Its design is the
    `design.md` in the same directory as its sub-roadmap file (`check_design_anchors.sh`
    reads "the design.md beside it"); the row's `Root` cell is only the directory the
    sub-roadmap's check paths resolve against, not where the design is. Cite a part's
    design section as `<path>/design.md#<section>`, `<path>` being the design file's
    directory. Its goals are the goals section of its `design.md`.

### 1. Prepare quietly

- **On resuming** (the user comes back to a discussion, or its anchor issue's branch
  `feature/issue-<N>` already exists), read the record from the files, with no `gh` call
  while they are found. Fetch first, `git fetch origin`; with no network, read the local
  copies and say origin could not be checked. Read the branch from whichever of the
  local branch and `origin/feature/issue-<N>` is ahead (`git rev-list --left-right
  --count <local>...<origin's>`); when they have diverged, say so and ask which to read.
  The issue's number alone finds the state file at any level, `git ls-tree -r
  --name-only <ref> | grep -E '(^|/)design_record/state-<N>\.md$'`; read it and the
  `reasons.md` beside it (Step 7, "The record") with `git show <ref>:<path>`, and say
  any uncommitted change to them (`git status`). With none on the branch, or no branch,
  look the same way in origin's copy of the branch the drafts merge into (the merge
  target). Then the level's design; the roadmap's Direction lines; the draft PR; open
  issues that cite them. When the state file came from the branch, the state is behind
  if commits on the branch after the state file's last one change the level's documents
  or its record: `s="$(git -C <top> log -1 --format=%H <ref> -- <state file>)"`, then
  `git -C <top> log --oneline --no-merges "${s:?the state file is not committed}..<ref>"
  "^<merge target>" -- <documents> <record folder> ':!<state file>'` lists them, every
  path from the repository's top `<top>`. Say so, offer to write a current one from the
  branch and the draft PR, and ask before going on *(untested)*.
  With no state file on either, read the anchor issue's latest comment that opens with
  `## Design record:` (the pointer). A pointer, or an entry carrying issue N in the merge
  target's `reasons.md`, means the discussion ended: read `reasons.md` and the design
  from the merge target (from the pointer's branch while it exists), tell the user the
  discussion on that issue ended, and start a new state file only on a yes. A pointer to
  a branch that no longer exists is no error. With neither, the discussion is new, held
  so far in comments that open with `## Design draft:` (Step 7, "No document"; read
  them), or kept the old way, in comments on the anchor issue: its state is the latest
  signed comment that lists the open questions and where the drafts are, and the other
  signed comments not headed `## Brainstorm:` or `## Design draft:` are its reasons. Old
  comments are never edited, deleted or copied whole. Offer, on a yes, to move such a
  discussion to the files: `state-<N>.md` written fresh from that state comment, and one
  `reasons.md` entry listing the old reason comments by link (an index entry, the one
  exception to one entry per decision), with the pointer offered at the move when the
  branch is already pushed. On a no, keep it the old way to its end and say so in the
  hand-back: a session does not mix the two, half in comments and half in files.
  *(untested)*
  An anchor in a package repository (Step 0, the anchor repository) has its files read
  from that repository, `<top>` being its checkout: `<drafts>`, or `git -C <checkout>`
  on a new machine before its worktree is re-created. Its merge target is origin's copy
  of the base the state file names, else of the pin's branch (`repo_pin`, Step 0), and
  its comments are read with `-R github.com/<owner/repo>`. Re-enter its existing package
  worktree with `/start-task --issue <owner/repo#N> --type project --project <project>`,
  never with `--layer` or `--package-repos` again: those flags are for creating the
  worktree only, and `worktree_enter.sh` does not take them.
  The first output is the one-liner of the overall task, then progress against the
  roadmap's lines (which are true, which is next), then only the context needed for the
  detail being resumed. *Why: a resumed session went straight into the detail, and the
  user had to ask for the context; another resumed without the status and produced it
  only when asked (#370, 2026-10-05).*
- **Revise:** read the design and its history, and measure what exists: how much data,
  how much code, who uses it, how much effort has gone in. List everywhere the design's
  decisions and evidence live: the main document, its decision record or change log,
  unmerged branches, issue comments, deferrals, and working directories outside git.
  *Why: a conclusion that parked a branch also parked design corrections that existed
  only on that branch, and the evidence for the decided sections sat in an untracked
  directory.* Say whether earlier attempts at the design exist; the discussion leans on
  them (#370, 2026-10-02).
- **Carve:** read the parent's design and roadmap, and what the project already has that
  partly does the part's job.
- **Earlier preparation**, when it exists: the level's research digest (the workspace's
  `$WS_ROOT/.agent/knowledge/research_digest.md`; a project's
  `.agents/workspace-context/research_digest.md` in the project repository, if it exists) and any
  brainstorm results saved on the anchor issue: `/brainstorm` saves them, on the user's
  yes, as a signed comment whose body opens with the line `## Brainstorm: <topic>`, so
  find them by that heading among the issue's comments. They stay on the issue; the
  record's files (Step 7) do not replace them. A new discussion also reads the level's
  `design_record/reasons.md` when one exists. Say what you read, or that there was none.
- Write down the decisions and assumptions you can see, including your own assumptions
  about what the user wants, as in-session notes. Step 5 checks them against the user's
  answers.
- Look facts up yourself. Ask the user only what they alone know. A statement about what
  the system does today comes from the code or the records, not memory. *Why: such
  statements made from memory were wrong twice (#370, 2026-10-02 and 2026-10-12).*
- Check before asserting. A claim about what the design implies is checked against the
  design, and a claim about what the code does against the code. An issue cited as
  evidence is read first, and each cited issue is named with whether it is open or
  closed. *Why: in one design each of the three claims went wrong at least once, and
  the user often asks "Didn't we fix that? I think we started on that?" (#370,
  2026-12-16).*

### 2. Purpose before critique

Ask why the work was started, what must be true when it is done, who it is for, and what
the session is for: to clarify, to test, or to decide between continuing, pruning and
shelving.

Give no verdict before these are answered. *Why: an agent judged a design before it knew
why the work had been started; the real reason came out four rounds in.*

### 3. Attack

- A few objections, ranked, each with evidence and each tied to a goal the user stated.
- Before showing an objection, write the strongest one-line reply to it and ask what
  happens if it is ignored. Drop the ones that lose. *Why: objections were oversold and
  only corrected when the user asked what would be lost.*
- Research alternatives. Say plainly where the research does not support them.

### 4. Defend

- **Revise:** say what would be lost by changing course. Then go through the design's
  own decision list, item by item, and mark each one *kept*, *waits*, *changed* or
  *dropped*. *Why: "what do we lose" answered in features hid decisions that were quietly
  reversed.* Something with a good use is not dropped: it is changed when there is a
  better alternative. *Why: a pass that shortened a design removed three things that
  had to be restored; the user: "let's make sure we don't remove items from the design
  that has a good use. We can change it if we have a better alternative." (#370,
  2026-12-16).*
- **Carve:** make the case for keeping it inside the parent's design, and the case for the
  smallest part.
- Correct anything you oversold in step 3.

### 5. Rounds

- Take a position on each answer and say what would change it. A claim put to the user
  is checked first (Step 1, check before asserting).
- After the user answers, say which of your written assumptions broke and whether your
  position moved.
- List your own assumptions and invite the user to attack them. The user can say
  "attack this", "defend this" or "switch sides" at any time.
- **Structure before items.** Agree the structure (the purpose, the topics, the levels)
  with the user before settling any item in it: a long list is grouped under topics
  first. *Why: the user on a flat list of 14 statements: "a bit of a grab bag rather than
  a coherent design" (#370, 2026-12-09 and 2026-12-16).* For a design that has
  outgrown one reading, the Needs register section below is a way to get there.
- **Sort by level.** Sort what the user says, and each finding, by level before showing
  it: goal, principle, design, or detail. Check each sentence of draft goal text for its
  level; text that says how rather than what moves to the design, it is not lost. *Why:
  review findings were shown as "missing goals" when they were details, and the user cut
  draft goal bullets twice for saying how (#370, 2026-10-02).* The same holds between a
  design and its sub-designs: a design states the need, and how it is met goes down a
  level. Each statement goes to the level and the place it belongs. *Why: the agent
  proposed how a per-cell source would be stored, and the user answered "I'm not sure we
  should settle how that metadata is saved at this level of the design" (#370,
  2026-12-16).*
- **A size the user can digest.** Each level is kept to a size the user can digest,
  and the detail goes to sub-designs (Carve). The skill sets no number: the user's
  "limited to about one page maybe, and the extra broken out into sub-designs" is a
  suggestion he may revisit. *Why: he closed a review of a long draft with no notes: "We
  need to find a better way for me to digest something this big" (#370, 2026-12-09).*
- **A list of things to remember below each level.** Each sub-design or lower-level
  topic keeps a list of what to deal with when its turn comes, in a place the user
  agrees. A statement moves down a level only once that list exists, and goes on it.
  *Why: "the point of the splitting out the sub design is to not need to worry about it
  now, so write what we need to remember to deal with it when we focus on [that] design"
  (the user, #370, 2026-12-16).*
- **One item per turn** when settling text the user writes: the current and the proposed
  text side by side, starting from the user's words and making the smallest edit. *Why:
  the user refused a batch edit so he could add context to each item (#370, 2026-10-02).*
  Gathered text (drafts made mostly from what already exists) is shown whole instead.
  *Why: the user read two gathered drafts whole and approved them with one note (#370,
  2026-12-04).*
- **Whose wording.** Mark each piece of wording as the user's, as agent wording he
  approved, as the agent's, or as coming from an event in the field, and keep that mark
  with the statement where it is recorded. A yes to the substance is not a yes to
  wording the user has not seen, and a statement marked as his holds his own words.
  *Why: "(owner)" on a statement must mean his words; wording he had approved hid his
  intent, and later he reworded or cut agent wording in statements he kept (#370,
  2026-12-09 and 2026-12-16).*
- **Each item in a batch stands alone.** An item shown in a batch can be understood
  without the others. *Why: twice the user had to ask what a compressed item meant
  ("What does 5 mean?", #370, 2026-12-16).*
- **"Let's keep thinking" is a mode.** When the user says it, stop offering text to
  accept: say what the history shows, where you would push back, and ask a few
  independent questions. *Why: the goal sentence that stuck came from the user, not
  from a draft (#370, 2026-10-02).*
- Questions. *Why: a first reply was a long report with seven questions.*
  - usually two to five in a turn; more than five means you have not chosen;
  - no question may depend on the answer to another one in the same turn;
  - keep to the recent part of the conversation; going back to an open item is fine if
    you say that is what you are doing;
  - no recommended answers on questions about purpose.
- Park a detail only when it does not block work at the level the discussion is at and
  can be solved later without significant redesign. Say both when parking it, and
  record it (Step 7). *Why: once this rule was stated, details settled or parked in one
  or two exchanges instead of several rounds (#370, 2026-10-05).*
- Every few rounds, show a short list of what is still open. *(untested)*
- Before a conclusion counts, ask the user to state it in their own words. *Why: short
  assent ("sounds good") to the agent's framing accepted structures that were never
  stated as decisions.* Record an idea only offered as offered, not settled. *Why: an
  offered idea was recorded as settled (#370, 2026-10-12).*
- Use the user's words. Give each thing a plain name the first time and keep to it.
  Define a term before leaning on it. Never use an issue or PR number as a name. *Why:
  the agent used names the user did not recognise, and numbers as names.*

### 6. Land

- Any of these is a valid ending: continue, prune, shelve, or clearer but undecided.
  Every ending offers to record what it settled and what is open (Step 7).
- **Revise**, before the landing counts:
  - show the step 4 list with the *changed* and *dropped* items first;
  - check every new term in the conclusion against the existing decisions;
  - if the design says how it may be changed, follow that, or say plainly that the
    landing sets it aside;
  - name any settled work the conclusion strands, and where it is;
  - **upward check:** compare the draft with the history (issues, branches, deferrals)
    and say what the history contradicts or the draft leaves out, each finding sorted by
    level, its evidence labelled *counted*, *sampled* or *judged*. A judged finding alone
    does not change a goal. *Why: the upward check found a gap and statements the
    history contradicted that the downward pass could not (#370, 2026-10-02).*
    *(untested in this skill)* In that history, search the closed issues for what
    earlier fixes taught, and check that the draft does not undo one. *Why: "I want to
    make sure we don't break something I already had to fix" (#370, 2026-12-16).*

  "The existing design still stands" is not a landing statement on its own. *Why: a
  landing that said so left settled items unnamed, changed others without saying, and
  suspended a decision the design's own change rule protected.*
- **Carve:** run the landing check in the Carve section, once its writes are committed on
  the user's yes (Step 7); a broken pointer blocks calling the carve landed. If the user
  declines a write the check needs, the carve is not landed; say so and record it as
  open.
- Say where the conversation ended up, the one assumption the conclusion rests on, the
  cheapest test of that assumption, and what is still open.
- If the conclusion follows your own framing, say so.

### 7. Record

Everything decided, everything open and every reason is offered for a tracked place
before the session ends. One rule covers every tracked write (a commit, a push, a draft
PR, an issue, a comment): it is shown first and made only on the user's yes to that
item. A no makes no write: the item stays open, and the next state file offered lists
it among the open questions. Never start building.

When first offering a record, say in plain words what it is for and where it goes ("a
note for later sessions, kept in the repository, in a file next to the design"), not the
word "comment" or "file" alone. When the user gives a standing yes, ask once which kinds
of write it covers (commits, pushes, comments), and keep to that. *Why: the user asked
"do you mean the commit messages?" after a question about reason comments went
unanswered three times, and a standing yes to commit left every comment needing its own
yes (#370, 2026-11-23).*

- **Identity first.** Before the first commit or comment, set the agent identity in the
  same command chain as the write (shell state does not persist between tool calls), in
  the worktree the drafts go in:
  `cd <worktree> && source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model id>" && …`.
  For an anchor in a package repository (Step 0), `<worktree>` is `<drafts>`, the
  owning repository's checkout inside the package worktree, never the worktree's top
  folder.
  A write made before any worktree exists (opening the anchor issue, a comment on a
  path with no drafts yet) sources it in the root's own checkout instead, the session's
  starting directory: `cd <root> && source … && …`. At a root that is not a git
  repository, source it in the anchor repository's checkout (Step 0) instead. The
  script reads `git config user.email` in the directory it runs in: a root outside
  every repository has only the global setting, and a root nested in another
  repository has that repository's.
  It sets the commit identity and `AGENT_NAME` and `AGENT_MODEL`, which the signature
  below needs.
- **Every comment is signed.** Each comment the skill posts (the pointer, and a record
  with no file location, "No document" below), and each issue body it opens, is written
  to a file in the session's scratchpad and posted with `gh issue comment <N>
  --body-file <file>` (or `gh issue create --body-file <file>`), never `--body`; the
  file is removed afterwards. For an anchor in a package repository (Step 0), each of these
  calls adds `-R github.com/<owner/repo>`, since the cwd's repository is not the
  anchor's. The body ends with the AI signature, the variables expanded to
  their values:

  ```markdown
  ---
  **Authored-By**: `$AGENT_NAME`
  **Model**: `$AGENT_MODEL`
  ```
- **Wording.** Text written into a document, an issue or a comment, and wording offered
  at any step, follows `$WS_ROOT/.agent/knowledge/writing_guide.md`. *Why: wording the
  user had approved turned out to be "clever sounding AI style" that hid his intent
  (#370, 2026-12-09).*
- **Drafts live in the documents from the first session.** The first time the user says
  something is decided, propose the target document and section. On the user's yes, put
  the draft into that document on the anchor issue's branch and commit it. Each later
  decision is a tracked edit on a yes of its own, one at a time. A decision's draft text
  and its `reasons.md` entry (below) are shown together and committed together, on one
  yes *(untested)*. No decision waits in scratch. *Why: settled text lived only in
  scratch notes for days, and a deferral said in conversation and kept in a scratch file
  was later read as a gap (#370, 2026-10-02 and 2026-10-12).*
- **Drafts leave the machine.** A commit alone is on this machine only, and a session
  elsewhere cannot resume from it. After each draft commit, and at every ending, offer to
  push the branch, or to open a draft PR from it (which pushes it); do either on a yes.
  The user may instead give one standing yes to push after every draft commit for the
  rest of the session; then push each one and say so. Open a draft PR with
  `"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --draft --title <title> --body-file <file>`,
  never raw `gh pr create`: the wrapper adds the signature and refuses a repository
  that is not the workspace's or a registered project's. For an anchor in a package
  repository, push and run it from `<drafts>` (Step 0), as
  `"$WS_ROOT/.agent/scripts/gh_create_pr.sh" --draft -R github.com/<owner/repo> --base
  <base> --title <title> --body-file <file>`. `<base>` is the branch the drafts'
  branch started from, which the line `base=<base>` of
  `"$WS_ROOT/.agent/scripts/dispatch_phase.sh" base --issue <owner/repo#N> --type
  project --project <project>` prints (from the worktree's `.worktree-repos`). When it
  refuses or prints no `base=` line, show that and open no pull request. Without
  `-R` the wrapper refuses a package repository that is neither a registered root's
  nor the project's home repository. With `-R` it skips that check, so pass the
  `<owner/repo>` shown to the user in Step 0. Without `--base` the pull request
  targets the repository's default branch, not the branch the drafts started from.
  After the branch's first push, offer the pointer (below).
- **Where each kind goes:**
  - a design decision into the level's design: one current picture, edited in place, no
    revision layers (ADR-0017); follow the design's own change rule, or say it is set
    aside;
  - work into the roadmap's `## Direction` section as a `| Line | Check |` row, each line
    with a check (grammar in the header of `sitrep_checks.sh` and, in the workspace's
    `docs/roadmap.md`, the `**Format.**` paragraph of its Direction section), and into the issues the lines cite, each issue body carrying the detail an
    implementer needs;
  - a parked or shelved item into the `| Deferral | Revisit check |` table, with its
    reason and what brings it back;
  - a pruned or rejected option under Decided Against, with its reason;
  - an offered but unsettled idea under To Consider, marked offered.

  In the design itself:
  - Each idea is stated once, in the section it belongs to. *Why: the same act was
    worded two ways in two sections (#370, 2026-12-16).*
  - A design already documented or built elsewhere is pointed to, not repeated. *Why:
    "we already have some of the ideas documented and implemented in various places"
    (#370, 2026-12-16).*
  - The design keeps no change log; git keeps its history (pull request 743, merged).
    *Why: a design grew an 850-line change log (#370, 2026-12-09).*
  - A term is looked up in the user's field before it is defined or reused. *Why: a
    design used a term that means something else in his field (#370, 2026-12-16).*
  - Where each statement came from is recorded with it (Step 5, whose wording).

  If the roadmap lacks the section or table for an item's kind, say so and record that
  item in the state file (below) rather than adding a section the readers do not know.
- **The record.** The reasons and where the discussion stands live in tracked files, in
  a folder `design_record/` beside the level's design file: `docs/design_record/` for
  the workspace, beside the file the `design` setting names for a project (for Create,
  the one just recorded), beside a part's `design.md`; beside the roadmap for a level
  with no design file; beside the design's path under `<drafts>` for an anchor in a
  package repository (Step 0). They are written on the anchor issue's branch, with the
  drafts, each on a yes. *Why: "I'm trying to steer the workspace towards not depending
  on github issues" (the user, #370, 2026-11-23). In an earlier design, files written at
  each stop let a session on another machine rebuild the design's state weeks later,
  when the issue and the pull request had stopped (#370, 2026-11-24). Asked whether the
  record should move to tracked files beside the design: "yes, move the record to
  tracked files" (the user, 2026-12-17).*
  - `reasons.md`, one per level: one entry per decision, added at the end, with the
    anchor issue's number, the decision, its reason, the date, whose words it is (Step
    5) and the document and section where the decided text now lives. When two
    discussions at one level both add entries, a merge conflict keeps both. It is the Decisions role's why (`docs/design.md#documentation-layers`):
    the design keeps the current picture only, so without it the reasoning is lost and
    later sessions reopen what was settled. A decision that is reversed has its entry
    revised in place; git keeps what it said before. *Why: "decisions can be revised",
    and rigid ADRs "have added friction in the past" (the user, #370, 2026-11-23).*
    When the decision is a rule, offer an ADR draft as well. `check_design_anchors.sh`
    does not read the record, so a section an entry cites that is renamed later breaks
    no check.
  - `state-<N>.md`, one per discussion, N the anchor issue's number, replaced in place
    at each write: where the discussion stands (the one-liner of Step 1 first), the open
    questions and the options still in play, what was parked and why (with the lists of
    things to remember below each level, Step 5), and where the drafts are: the branch and the draft PR if there is one. For an anchor in a
    package repository it also names the base branch: a resume after the worktree was
    removed passes it as `--base` (Step 0). It holds nothing git says better, such as
    whether a commit is pushed. Offer it at every ending, mid-session whenever the user
    asks, and before the next long research step when a session may be cut off
    mid-round *(untested)*. When the discussion ends, place each item still in it as
    "Where each kind goes" says, and offer to remove the file in the last commit: a
    state file is not history *(untested)*. An item with no place yet keeps the file.
  - Neither file holds the design's own text (an entry points to its section), a change
    log of the design, or anything the design itself may not say. Neither is an entry
    in the issue's `progress.md`: a `## Checkpoint` or any other entry on the anchor
    issue's timeline derails a later `/run-issue` on that issue, whose next phase is
    read from those entries.
  - The pointer. After the branch's first push, offer one comment on the anchor issue
    whose body opens with the line `## Design record: <level>` and says only the
    repository, the branch, the folder's path and the draft PR if there is one, then
    "The record is kept in these files; this comment only says where." When that changes
    (a draft PR opens, the branch merges, the folder moves), offer a new pointer, never
    an edit; the latest wins. It is for a reader without the repository, and with no
    state file it marks an ended discussion; Step 1 resumes from the files and needs
    none. *(untested)*
- **No document.** If the level has no goals, design or roadmap, or a Revise target is
  missing (say, no Direction section), the conversation still runs: drafts and open
  questions go in the state file (above), not in a new document at a location no reader
  looks, and not only in the conversation. Until there is a design file or a roadmap to
  put the record beside, and for a document that belongs in another repository (Step
  0), they go in a signed comment on the anchor issue instead, the reasons too, its body
  opening with `## Design draft: <document or level>`. When the state file is first
  written it takes in their open items, and it lists each such comment's link. Create
  is the one exception: once the setting naming the new file's place is recorded, the
  draft goes in that file (the Create section).
- **Second pass.** On a prune or shelve landing, offer a second pass by a fresh session
  (or a different model) that reads only the tracked record (the documents and the
  record's files, above) and the design's decision record, and reports what the record
  does not account for. *Why: a fresh session, asked only whether the note was a useful
  redirect, found most of what the discussing session had missed in one read of the
  history.*
- Deriving a whole roadmap from a design is not part of this skill.

## Carve

A part has its own goals, design and roadmap (ADR-0022); the parent keeps only what
crosses the boundary. Each file written and each commit below is a tracked write: shown
first and made on the user's yes to it (Step 7's rule), the identity set first (Step 7).

1. **Place.** Propose the part's directory and confirm it with the user. Its `design.md`
   and `roadmap.md` go side by side in that one directory: the checkers read the design
   beside the sub-roadmap file. Propose the pointer row's `Root` cell too (the part's
   directory, or `.`): every check path in the sub-roadmap resolves against it, and the
   sub-roadmap file must sit inside it. Confirm both. Both cells are relative to the
   parent roadmap's root (for a parent that is itself a part, the parent's own `Root`).
   The part's directory must be in the parent's git repository, not a nested repository
   or submodule.
2. **The part's files.**
   - `design.md`: a goals section (no reader looks for a part's goals anywhere else),
     each goal naming the root goal it serves (ADR-0022 decision 7); then the part's
     design.
   - `roadmap.md`: a `## Direction` section with at least one `| Line | Check |` or
     `| Deferral | Revisit check |` row; a sub-roadmap with nothing to check is
     reported broken.
3. **The parent.** The parent's design keeps only what crosses the boundary, plus a
   pointer to the part cited `<path>/design.md#<section>` (ADR-0022 decision 6). The
   parent's roadmap gets one `| Sub-roadmap | Root |` row in its Direction section.
4. **Landing check.** Commit the part's files and the parent's edits first, so what is
   checked is what is landed: `check_design_anchors.sh` finds most citing files through
   `git ls-files` (tracked and staged files), but reads a sub-roadmap the pointer table
   names, and the `design.md` beside it, whether git tracks them or not. Then run the checks against
   the worktree the drafts were committed in (`$WT`), never against the root
   `sitrep_root.sh` reports: that is the main checkout, which does not hold the drafts,
   so the checks there pass without having read them. Paths in `<…>` are relative to
   the root, as the parent roadmap's pointer row writes them:

   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"; WS_ROOT="${WS_ROOT:-.}"
   WT="$(git -C <the drafts' worktree> rev-parse --show-toplevel)"
   "$WS_ROOT/.agent/scripts/check_design_anchors.sh" "$WT"; echo "check_design_anchors exit $?"
   "$WS_ROOT/.agent/scripts/sitrep_checks.sh" --root "$WT" --roadmap "$WT/<root roadmap>"; echo "sitrep_checks exit $?"
   ```

   and, when the parent is itself a part, also
   `"$WS_ROOT/.agent/scripts/sitrep_checks.sh" --root "$WT/<parent's Root>" --roadmap "$WT/<parent's roadmap>"`,
   which follows the new row. Report the results:
   - `check_design_anchors.sh` exit 0 is clean; exit 1 lists the broken citations; exit
     2 when the root has no `docs/design.md` means there was nothing to check against:
     say so, never count it as a pass.
   - It reads a part's design and roadmap as citers only when they sit under a `docs/`
     directory or the root roadmap's pointer table names the roadmap. A nested part
     outside `docs/` is checked only where another checked file cites it; say so when
     the placement keeps the part's files out of its reach.
   - In `sitrep_checks.sh`, the new row's `part` result must be `true`; `unchecked` is a
     broken pointer, which blocks calling the carve landed. Run on the root's roadmap
     with a nested part, the row shows `not-followed` (the checker follows one level):
     expected, not a failure.

## Create

Create records and drafts only the design or roadmap the project lacks: a document that
exists, or one answered `none`, is kept as it is, and no setting is recorded for a
document this run does not draft. Each setting and commit is made on the user's yes to
it (Step 7), the identity set first; an uncommitted review draft (step 4) that is
rejected or abandoned is removed. *Untested as written; one use of this shape came
before it (#370, 2026-12-04).*

1. **Inventory.** While the anchor question is asked, a cheaper read-only agent lists in
   the background the designs, decision records and their status, gaps and stale
   claims. The first drafts mostly point to those documents (Step 7, in the design
   itself), with "no design yet" where it found nothing.
2. **The branch.** Once the anchor issue exists and every Step 0 check that can refuse
   has passed, tell the user the branch the documents land on, the one the drafts' pull
   request targets, and ask whether it is the one: at a single-repository root, the
   default branch the worktree starts from; in a package worktree, the base Step 7
   passes as `--base` (the pin's branch or the worktree's `--base`). The branch the user
   confirms, or on a no the fact that the skill has no route for another branch yet
   (say so, and ask whether to go on or stop), is kept as Step 7 "No document" says:
   the record's folder waits for step 3.
3. **Record the place.** Then record the `design` or `roadmap` setting for each missing
   document that has none, as Step 0 "Documents" says, before drafting it. A setting
   already recorded is kept, never replaced: its missing file is drafted at the path it
   names. The record's folder goes beside the design (Step 7, "The record"), so its
   first write waits for this step too. Until the drafts are merged and
   pulled, readers of the setting find no file:
   `doc` answers exit 1 ("not written yet"), and at a single-repository root
   `check_design_anchors.sh` exits 2 on a recorded `design`. A resumed Create that finds
   this goes on from the drafts on the anchor issue's branch and does not write them
   again; a draft not on the branch is taken from the worktree if it is there, else
   drafted as step 4 says, and is reviewed before it is committed. If Create is
   abandoned before its drafts merge, offer to unset each setting it recorded
   (`project_setting.sh unset <project> <key>`, its own yes). *Why: it put the new files
   where the readers look (#370, 2026-12-04).*
4. **Review.** Write each draft, uncommitted, into its file in the drafts' worktree
   (`<drafts>` at a root that is not a git repository), and check a draft roadmap as
   step 5 says (step 6's form at such a root) before showing it. Show each draft whole
   in the review viewer, as a background command, with a notes file new this round (an
   old one is moved aside only at the viewer's first write) outside the drafts'
   repository; from round 2, add `--previous <session scratchpad>/<name>-<last
   round>.reviewed` when that file exists, to see what changed:

   ```bash
   "$WS_ROOT/.agent/scripts/review_viewer.py" <draft.md> --notes <session scratchpad>/<name>-<round>.notes.md
   ```

   Read the notes when it exits, before the session ends (the scratchpad may be
   cleared). Only exit 0 with `**Decision**: approve` is the yes to commit the draft;
   any other decision approves nothing. On exit 1 (a usage error or a failed window) or
   exit 2 (no display or no tkinter), show the draft whole in the conversation, where
   the user's yes is the yes to commit. A purpose question answered "not sure" stays
   open in the state file and does not block the drafts. *Why: both worked in the one
   use (#370, 2026-12-04).*
5. **Landing check.** Commit the drafts, then run the Carve section's commands against
   the drafts' worktree: `check_design_anchors.sh` always, passing only on exit 0, and
   `sitrep_checks.sh` only when Create drafted the roadmap, with it as `--roadmap`. Give
   each row one check. It passes on exit 0 with every row `true`, except, as expected on
   a new roadmap, a `line`, `deferral`, `subline` or `subdeferral` row that is `false`
   (not yet true, or not yet due), a `path` row with no lines yet, and a `not-followed`
   part row. Name any other row (a `part` row not `true` included), and do not call the
   roadmap landed on it.
6. **At a root that is not a git repository.** Each file is drafted under `<drafts>`
   (Step 0). Three limits; say each and record it as open in the state file:
   - A document that belongs in another of the project's repositories is not written by
     this route (Step 0): record its draft on the anchor issue (Step 7, "No document").
   - `sitrep_checks.sh --root <drafts> --roadmap <drafts>/<roadmap>` (`<roadmap>` the
     path under the checkout, not the setting's) resolves check paths against the
     checkout and takes a bare `gh-issue <N>`'s repository from its `origin` (write an
     issue of another repository as `gh-issue <owner/repo>#<N>`). A check path relative
     to the project root, or into another of its repositories, is read under the
     checkout too, where it gives `false` or a wrong `true`. Read each line's check
     yourself, whatever the script printed: for a check naming such a path, say which
     lines were not checked, and do not call the roadmap landed on them. Reading such a
     roadmap across the root's repositories is later work of rolker/agent_workspace#596
     (design-discussion at a root with no repository; open).
   - `check_design_anchors.sh <drafts>` reads `<drafts>/docs/design.md` and the fixed
     roadmap names there, not the settings, so a design drafted at `docs/design.md` is
     checked. A design elsewhere, or a roadmap's pointer table under another name, is
     not read: say those were not checked, never that the check passed.

## Needs register

For a design the user can no longer review as one document. *(Untested in this skill:
it let him decide every group of one large design, which is not yet rewritten from its
log; #370, 2026-12-09 and 2026-12-16.)* Its files are working drafts on the anchor
issue's branch; each decision's reason is still recorded as Step 7 says.

1. **Pull out every need.** Agents read the whole record and write one row per need: a
   thing the design must do, allow, avoid or guarantee, or a constraint it must respect,
   in plain words, not a mechanism unless the mechanism was asked for. A row holds the
   need (the user's own words when he said it), its origin, a quote or the field event,
   its source (file and heading or line, and the date), a theme, a level and notes
   (duplicates, conflicts, a later reversal). A need that was dropped later still gets a
   row, with the reversal in its notes.
2. **Origin, exactly one:** `owner` (the user's own idea or words; approving an agent's
   proposal is not this), `owner-approved` (agent wording the record shows him
   accepting), `field` (a bug, a fix, a measurement or another event), or `agent` (no
   sign of his acceptance and no field event). Unsure between `agent`, `owner-approved`
   and `owner`: pick the weaker, in that order, and say why in the notes.
3. **Level, exactly one:** purpose, theme, part, sub-design, detail or process. A need
   that fits no theme is kept and shown first, never forced into one: those rows show
   which themes are missing.
4. **Agree the structure** (Step 5, structure before items). The test for where a row
   goes is which group a reader would look in to find it. Rows are then merged into one
   row per distinct need, every origin listed strongest first (`owner`, `field`,
   `owner-approved`, `agent`), with where each stands in the design now.
5. **Walk each group.** The user sees only what needs him, in this order: (a) the
   group's topic headings and the rows that leave it for a lower-level list (Step 5),
   for one yes; (b) each conflict between needs, one per message, with proposed
   wording; (c) batches with no new wording: field lessons the design does not cover,
   needs marked dropped that his words or a field event still support, needs that trace
   only to an agent (candidates to drop), and items earlier groups sent to this one.
   Each item names where the agent places it (covered by a passage, a lower-level list,
   dropped); one that needs new wording at this level leaves the batch and is settled
   like a conflict. One yes accepts every placement in the batch. *Why, for the
   agent-only batch: of 28 such needs in three groups, none led to new top-level wording
   (#370, 2026-12-16).*
6. **Log, then rewrite.** Each decision is one entry in `reasons.md` (Step 7, "The
   record"), in the order made, the section where its text lives left empty until the
   design is rewritten: the one case where an entry is committed before its draft text
   (Step 7, "Drafts live in the documents from the first session"). The design is
   rewritten from that log, not edited in place: drafted beside it one heading per
   message, and put in its place only on the user's yes.

## What this is not

- `brainstorm` lists options in one pass. This is a conversation that attacks and
  defends, and records what it settles.
- `review-plan` and `review-issue` check a written plan or issue against the rules. This
  asks whether the thing should exist in its current form.
- `sitrep` reports where a root stands. This changes the root's goals, design and
  roadmap, on the user's yes.
