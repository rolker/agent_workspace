# How it works

The workspace helps one person manage many AI agents across one or more projects, so the results can be
trusted and the user stays informed and in control.

Agents are strong within one piece of work and weak across time. So the workspace has two halves: a
day-to-day harness around each piece of work, and a long view of where each project is going. The
principles in [`docs/principles.md`](principles.md) connect them.

**The day-to-day harness.** Work happens in an isolated worktree, never in the main tree
([Worktrees](#worktrees)). An issue passes through eight phases. The host does two of them itself, the
push (`publish`) and the merge; each of the others is run by a fresh sub-agent (a repeat of a phase may
resume the earlier one, and the owner may have the host take over a failed one) and leaves one entry in
the issue's progress timeline, which is the only record of where the issue stands
([Review loop and timeline](#review-loop-and-timeline)). The loop stops at checkpoints. The owner
answers the ones that touch his goals; the host answers the rest under his standing rules, from a fixed
set of answers, and lists each decision for his veto. The owner decides every merge, and no phase moves
on by its own judgment ([Merge gate](#merge-gate)).

**What agents may do alone.** Agents decide small things within their limits and record them. Limits
start strict, and only the user relaxes them. Changing instruction files, CI or branch protection, or the
project remote URL needs the owner's approval first, and an agent never commits to `main` or skips hooks,
so it cannot do lasting damage unasked. Where a rule matters it is backed by the simplest check that
fails when it is broken, and [Rules](#rules) shows which rules have one.

**Projects.** The workspace is project-agnostic. What differs per kind of project sits behind adapters,
and a project's own remote is its URL ([Registry and adapters](#registry-and-adapters)). Each project
is meant to choose how much footprint the workspace leaves in it: agent instructions and records go into a
project only if the user chose that, and a project can be developed without the agents. Today an issue's
records are always committed in the repository that owns the issue; the choice is proposed under
[Worktrees](#worktrees). A session starts in the workspace or in a project's own root,
and a user tier gives a project session the workspace's skills and rules; that is built and has passed
its acceptance run ([Sessions and roots](#sessions-and-roots)).

**Tools.** The work is tool-neutral. Plans, reviews and progress are plain files any tool can read, and a
Codex or `agy` session walks the phases by hand ([Identity](#identity)). GitHub is not a project
dependency; the workspace uses it for now.

**Reports.** Agents lead with what the work is and what they need from the user, in plain words.

**The long view.** Each project, and the workspace, is meant to say what healthy and the right direction
mean, and it should be known whether a change helped. The workspace does not yet have a home for either
of those ([Documentation layers](#documentation-layers)). This file is the current picture of how the
parts fit; the ADRs in `docs/decisions/` record what was decided and when, and are history.

# The design

This part of the file is the current picture of how the workspace's parts fit together, and it is the
authority for it (ADR-0017). A fact is in only if two parts could otherwise choose incompatibly, or a
newcomer cannot see it from the code; detail that belongs next to the code (a script header, a
document beside it) stays there and is linked, not copied. The file holds the current picture, the
ADRs in `docs/decisions/` hold the reasons and the history of each decision, and each issue's
`progress.md` holds that issue's history. A change that alters how the parts fit updates the matching
section here in the same change, so the file is checked at merge. Where this file and an ADR disagree,
this file wins; the Decision register says which ADRs still govern.

Every `##` section below has a `Now` block: what the code does today, each line followed by the
script, ADR or file it was checked against. A section has a `Target` block only where the target
differs from what is built. Each block opens with one `Status:` line taking exactly one of these five
values, and a block holds statements of one status. A question goes to Open questions with a pointer,
never into a block that claims a status. `Now` states only what the code does today; the one
exception is a part with nothing built, whose single block is labelled `Now` and carries `proposed`.
Each proposal inside a `Target` block starts with "Proposed:" and moves to `Now` in the change that
builds it.

| Status | Means |
|---|---|
| `decided` | An owner decision is on record, cited (ADR number or issue and date), and the code does it |
| `decided, not built` | Decided and cited; the code does not do it yet |
| `decided, not proven` | Decided and built, but the acceptance test named in the deciding ADR's Status has not run; that ADR stays Provisional at least until it does |
| `proposed` | Agent or owner suggestion, not decided |
| `open` | A question, listed under Open questions. An `open` block holds only a pointer to where the question is tracked (an issue number or the Open questions row), no question text |

## Purpose

**Now**

Status: `decided`

This file says how the workspace's parts fit together today, so a change to one part can be checked
against the others. A change that alters the picture updates the matching section here in the same
change, which is how the file stays current (ADR-0017, Decision; principle "Keep one current design").
It does not restate the goals or the principles. The goals are in
[`README.md`](../README.md) under `## Workspace goals`, the principles in
[`docs/principles.md`](principles.md); this file says how the parts serve them.

## Documentation layers

**Now**

Status: `decided`

The documentation has seven roles. Each project maps each role to a file, a section of a file, a place
outside the repository, or nothing. This table is the workspace's own mapping (owner decision
2026-10-08, #335; the roles are the plan's, the files were checked by listing `docs/`, the repository
root and `.agent/knowledge/`).

| Role | What it is for | Where it lives for the workspace |
|---|---|---|
| Goals | Why the workspace exists and what it should be | [`README.md`](../README.md), `## Workspace goals` |
| How it works | The core ideas, short | `# How it works`, at the top of this file |
| Principles | How work is judged | [`docs/principles.md`](principles.md), applied through [`.agent/knowledge/principles_review_guide.md`](../.agent/knowledge/principles_review_guide.md) |
| Design | How the parts fit today | This file, from `# The design` on |
| Decisions | What was decided, why, and when | [`docs/decisions/`](decisions/) (ADRs), plus each issue's `progress.md`, or the anchor issue's comments for a design discussion's reasons (`/design-discussion`); history, never rewritten |
| Direction | What is planned and in what order | [`docs/roadmap.md`](roadmap.md). Its `## Direction` section, at the top, holds seven paths, each a paragraph; Paths 1 to 4, 6 and 7 each have a table of the lines that must be true on that path, each line with a check, or an empty Check cell, read as unchecked, where no check exists yet (the acceptance case is the test of Path 1), Path 5 has none yet, and one more line sits under "Across the paths"; then the deferrals, each with a revisit check, left empty for a part still to be designed so it is listed and never due; the sit-rep (`/sitrep`) runs those checks through `sitrep_checks.sh`, reports each path on its own: its name, how many of its lines are true and its lines not yet true, in no fixed order (a table belongs to the nearest path or Across paragraph above it; the line under "Across the paths" is a group of its own, never behind; a path with no table is "no design yet"; lines above the first path paragraph are a group named "no path"; a root with no Path paragraph is read as one group, as before), and also reports problems from the Decision register's Re-examined dates, the research digest's entry dates, the commits since `docs/design.md` last changed and GitHub's last verdict on the default branch, per workflow (`sitrep_ci_main.sh`: a failing workflow is a line, and so is an active workflow whose result it could not read; a root with no GitHub repository prints nothing), and carried work gone stale, from a second GitHub read of the issues and merged pull requests (`sitrep_carried.sh`): a roadmap status row not yet done whose issues are all closed, read from the roadmap as committed on the default branch, with the close date and, when it did not close as completed, its close reason, and the open issues that merged pull requests call "Part of", with what the latest says is left only when its sentence names the issue itself or says "this issue" or "the issue stays open" (a count under problems, the list lower down); the script only reports, and marking a row stays the owner's; it also reads the nightly background checks' result file for its root (`sitrep_background.sh`, [Background checks](#background-checks)): their findings, failed and skipped checks and a stale run under problems, and a finding on an issue a path's next line names as a note on that step; in a workspace session it may start a due read-only check in the background. A `\| Sub-roadmap \| Root \|` table there points at a part's roadmap (below); the sit-rep follows each pointer one level and reports, in every run, each part's next step beside the root's, from the same saved rows. Paths paragraphs name the paths the owner runs in parallel, seven since #661 (six from #657, five from #560); the sit-rep marks each piece of work in flight with a path and asks which to focus on, a choice that is not stored. Work that a Direction line names is marked with that line's path as the roadmap writes it (`Path 2, modular workflows`, `Across the paths`, or `no path (a line names it)` for the lines above the first path); work no line names is marked `no path line` with what its issue review says, `(serves a goal)`, `(serves no goal)`, `(no complete issue review)` or `(its issue review has no Serves line)`; `path unknown (steps not checked)` when the checks printed no rows, and for a pull request with no worktree the path whose line names its issue, else `path unknown (no worktree, timeline not read)`; a root with no Path paragraph gets no path word. A part is a third kind of focus: work that no root line names but a part's line does, by the rules a root line names work by (`(#N)` in its Line cell, a `gh-issue` check or an `adapter --project` check), is marked with the part's sub-roadmap path, which the closing question offers beside the Paths; a sub-roadmap's own Paths paragraphs are not read |
| Measures | How anyone tells whether a change helped | A first form: the sit-rep's run record, one machine-local line per run, per root, with the counts of lines true and deferrals due and, when the Direction section is written as paths, each path's count of lines true (`paths P1 1/4 ... across 0/1`), so the next run says what moved for that root, per path when both runs carry the same paths. For a background check, its measure: findings shown, marked wrong by the owner and closed afterwards, kept by the check and shown by the sit-rep ([Background checks](#background-checks)) |

Two of the seven were gaps (`README.md`, "The long view": each project, and the workspace, says what
healthy and the right direction mean and that it is known whether a change helped). Both are narrower
now (#386), neither is closed. The Direction section says what must be true on each of seven paths (#560, #657, #661),
not what healthy means for the workspace in general; the sit-rep's Problems section (dates and
work since for the audit, research and the design document, judged each run with no stored threshold)
is a first form of health signals. The run record counts lines true from
run to run, which shows net change only (one line going true while another goes false reads as no
change) and says nothing about whether a change helped beyond that case. Status and dates are measured
by each run and stay on the machine; the roadmap holds no status column. The result words (`true`,
`false`, `partial`, `unknown`, `unchecked`) are a trial.

A root (the workspace, or a project) may have parts that carry their own goals, design and roadmap
(ADR-0022, owner decisions 2026-11-18, #488). A part owns its inside: the root's design describes a part
only by what crosses its boundary and points at the part's design, which is the one current picture of
that part, so ADR-0017's one picture holds per owner. A part's design is cited as
`<path>/design.md#<section>`, `<path>` being the design file's directory
(`docs/manifest/design.md#<section>`); `check_design_anchors.sh` resolves it against that file's
headings (a Markdown link from the linking file's directory, any other citation from the citing file's
directory and then the root; a file missing from both is an error), and reads each tracked design or
roadmap under a `docs/` directory, and each sub-roadmap the pointer table names with the design beside
it in any directory, as citers. The root's roadmap points at a part's roadmap in its
Direction section: `| Sub-roadmap | Root |`, the file and the directory its checks are relative to.
`sitrep_checks.sh` follows the pointers one level: a broken, circular or repeated pointer is a problem
row, a pointer inside a sub-roadmap is listed as not followed, and a part's lines stay out of the root's
totals in the run record. One level is the checker's limit, not the rule's: the rule puts none on levels
of planning and design. The same grammar serves a project's roadmap, since the sit-rep reads the session
root's own. `update_roadmap.sh` edits only the root's roadmap (below), so it never edits a sub-roadmap
at any other path (checked by `test_update_roadmap.sh`); a sub-roadmap at one of the fallback paths
would be edited like the root's. A pointer into another repository is not supported
until there is a case.

`.agent/scripts/discover_governance.sh` lists the governance files it finds in the workspace root and in
every registered (non-parent) project root, read from the main checkout's registry (#265 part 4; it
read the legacy `project/` checkout before), under six types: `principles`, `architecture`,
`agents-config`, `agent-guide`, `adr` and `workspace-context`. It does not know the seven roles
(checked in the script's `scan_scope`).

A project says where it keeps three of the roles, goals, design and direction, in its settings file
(owner decision 2026-11-23, #551): `goals`, `design` and `roadmap`, each `none` or a file inside the
project, optionally `#<heading>` for a section (not for `roadmap`); a place outside the project or in
another repository is refused. Every reader (the sit-rep, `update_roadmap.sh`, `check_design_anchors.sh`,
the merge gate's bookkeeping paths) asks one lookup in `_project_registry.sh`; an unset setting falls
back to `docs/roadmap.md`, `docs/ROADMAP.md`, `ROADMAP.md` (roadmap) and `docs/design.md` (design), and
goals has no fallback. A `roadmap` names a Markdown file of its own, never a symbolic link, README, an
agent instruction file or the design (the merge gate counts commits to it as bookkeeping, matched
literally). Only a set key that is unusable stops a reader; with no setting, a fallback file is read as
before, with a warning if it leads outside the project. A bad registry or settings line outside the key
gives a warning and the key's own line, else the fallback; a writer (`update_roadmap.sh`, the
bookkeeping paths) does nothing when it cannot tell whether the key is set. The workspace is not
registered and uses the fallback. A part's documents stay named only by the pointer table.

**Target**

Status: `proposed`

Proposed: a project records its own mapping of the seven roles, seeded from the types that
`discover_governance.sh` already finds, and never forced on it: a convention is encouraged where a
project has no documentation (owner goal of 2026-09-23, issue #335), and a project may leave a role
unmapped. Where the mapping is kept is decided for three roles (Now, #551); the other four have no
setting yet. A project's roadmap may carry a `## Direction`
section in the workspace's format, by its own choice: `onboard-project` offers one to a project whose
settings say `instructions=tracked`, and never requires it (#332 D3). The sit-rep reads the session's
own root (#418): in a project session it checks that project's Direction section (in its roadmap,
found as above), lists its worktrees and pull requests and reports the problems its own files allow,
and in the workspace it reports the workspace, with project work only where a workspace Direction line
names it; `sitrep_root.sh` decides the root once. A view that combines the workspace and every project
is not part of it (owner, 2026-11-09); it belongs with a later skill for the personal root. A part
with documents of its own (ADR-0022) is one instance of such a mapping, inside a root; it does not
answer OQ-1.

## Rules

**Now**

Status: `decided`

Each rule below is stated in [`AGENTS.md`](../AGENTS.md) or the principles; this table adds the one thing
they do not say, which check stands behind it. Rules are listed only where there is an enforcement fact
to give. The principle column cites the principle by name and does not restate it. The "Enforced by"
column takes exactly one of five values: `hook` (a pre-commit hook that fails the commit), `script` (a
workspace script refuses), `CI` (the validation workflow fails), `review only` (a reviewer checks it
against [`.agent/knowledge/principles_review_guide.md`](../.agent/knowledge/principles_review_guide.md))
or `nothing`. Each row was checked against the file it names; the four hooks that read local state
(`check-commit-identity`, `no-commit-to-branch`, `check-branch-updates`, `verify-issue-branch`) are
skipped in CI (`SKIP` in `.github/workflows/validate.yml`), so they run on the committer's machine
only. For the workspace, a `CI` row is caught after the merge: its CI runs on `main` after a merge and
daily, not on pull requests ([Merge gate](#merge-gate)).

| Rule | Principle or ADR | Enforced by | The check |
|---|---|---|---|
| No commit to `main` | Leave a trail; start limits strict | `hook` | `no-commit-to-branch` (`.pre-commit-config.yaml`), local only. GitHub also refuses a direct push: the repository ruleset `require_pr` is active on `main` (`gh api repos/rolker/agent_workspace/rules/branches/main`, 2026-10-09) |
| Commits carry an agent or owner identity | Leave a trail; start limits strict | `hook` | `.agent/hooks/check-commit-identity.py` fails a commit whose author or committer email, as git will record it (`git var`), is neither the checkout's configured git email (`<local>@<domain>` from the config files, `git -c` ignored, any `+suffix` removed) nor `<local>+<anything>@<domain>`, and fails when that git email is unset; local only |
| Hooks are not skipped (no `--no-verify`) | Enforce what matters, as simply as possible | `CI` | The Lint job runs `make lint`, which runs every hook on all files; the four local-state hooks above are skipped there. It runs on `main` after the merge and daily, not on pull requests (issue 550), so what a missed hook let through shows after the merge. A local `--no-verify` is not detected |
| Issue number matches the branch | Leave a trail; start limits strict | `nothing` | `.agent/hooks/verify-issue-branch.py` prints the issue's title and state and always returns 0 (its docstring: "Informational only") |
| A progress entry has the ADR-0013 shape | Leave a trail; start limits strict | `script` | `_progress_entry.sh` validates the heading, the entry type, fences and title in every writer (`progress_append.sh`, `review_progress.sh persist`); editing the file by hand is not checked |
| Merge only after a current review and a decision summary | Leave a trail; start limits strict | `script` | The gate in `merge_pr.sh` refuses by default on workspace PRs and is report-only for project PRs and for skill PRs (no issue, so no timeline; issue 478). It is local only: the script's own comment says a Merge click on GitHub bypasses it, and the server-side complement is not built. Whether the merge also waits for CI is the root's `ci_wait` ([Merge gate](#merge-gate)) |
| The owner decides every merge; the loop pauses at a merge checkpoint and no phase merges on its own judgment | Leave a trail; start limits strict | `review only` | `run-issue/SKILL.md` step 11 stops the loop at the `merge` checkpoint and passes the gate-relaxing flags only on the owner's answer; `merge_pr.sh` does not check who runs it (its gate checks the review and the decision summary, not the person), so a reviewer checks the host against the skill |
| The host answers a checkpoint only with the answers the `/orchestrator` table allows it, and never does a phase's work | Ask about what matters, and show how much | `review only` | Each `## Checkpoint` entry records `**Decided-by**: owner` or `host (<reason>)`; `dispatch_phase.sh` routes on `**After**` and `**Decision**` only and does not read who decided, so a reviewer checks host answers against the table |
| Every project type implements every adapter verb | Put each thing at the level it applies to | `hook` | `validate_adapter.sh` (`validate-adapter-contract`), also its own CI job |
| Design anchors resolve | Keep one current design | `hook` | `check_design_anchors.sh` (`check-design-anchors`); `make lint` and CI run it again |
| A citation of a part's design resolves against that part's headings, never the root's | Keep one current design; ADR-0022 | `hook` | `check_design_anchors.sh` (`check-design-anchors`, whose `files:` filter takes any `design.md`, `roadmap.md` or `ROADMAP.md`); `make lint` and CI run it again |
| The root's design describes a part only by what crosses its boundary and points at the part's design | Keep one current design; ADR-0022 | `review only` | Review guide row "Keep one current design": the reviewer compares the root's text about a part with the part's own design; mechanics, steps and internals belong in the part's |
| `AGENTS.md` stays at most 200 lines | Only what's needed | `hook` | `check_agents_md_budget.sh` (`agents-md-line-budget`), run only when `AGENTS.md`, the script or `.pre-commit-config.yaml` is staged; `make lint` and CI run it again |
| Every script in `.agent/scripts/` has a header, and the script reference is generated from the headers | Only what's needed | `hook` | `generate_script_reference.sh --check` (`script-header-check`, rule in `.agent/knowledge/script_header_convention.md`), run on every commit, so a commit that only deletes a script is checked too; `make lint` and CI run it again |
| A change that alters how the parts fit updates this file | Keep one current design | `review only` | Review guide rows "Keep one current design" and ADR-0017 |
| Nothing committed to the workspace names a particular project, except history (ADRs, roadmap, work plans), comments saying where code or a bug came from, test fixtures; examples and guidance use synthetic names. The rule is for the projects the workspace serves, not its dependencies: "the not naming projects is for client projects, not dependencies" (owner, 2026-12-05, #675), so the manifest tool's repository is named where it is installed and its documents linked | Put each thing at the level it applies to | `review only` | Review guide row "Put each thing at the level it applies to" (search the diff for project names; a real project name only for a public repository). The exceptions are the owner decision of 2026-10-09 (#335), with work plans added on 2026-10-12; from 2026-10-12 a new mention names only a public repository, and existing mentions are not scrubbed |
| Work happens in a worktree, not the main tree | ADR-0002 | `review only` | The main tree stays on `main`, so `no-commit-to-branch` stops the usual slip; nothing stops a branch switch there. The guide's ADR-0002 row says the worktree scripts and hooks enforce it; the hooks do not |
| Ask first: instruction files, CI or branch protection, the project remote URL | Leave a trail; start limits strict | `review only` | Review guide row "Name the rule before bending it" (an Ask-First rule treated as bendable). No code-owner file or hook watches those paths |
| A pull request or an issue carries the AI signature | Leave a trail; start limits strict | `script` | `gh_create_pr.sh` and `gh_create_issue.sh` append it to a given body and exit 2 when `AGENT_NAME` and `AGENT_MODEL` are unset (`--no-signature` skips it); a body gh would write itself (`--fill` and its variants or `--template` with no body flag, `--recover` with or without one) also exits 2 without `--no-signature`. An issue made with `gh issue create` directly is not checked. Comments are signed by habit only: no wrapper signs them |
| No secrets in a commit | Enforce what matters, as simply as possible | `nothing` | No hook scans for secrets; `check-added-large-files` is the only content check on file size |

## Sessions and roots

The [cross-CLI integration design](agent-cli/design.md) owns how each host
loads workspace skills and context in a registered project. It uses the
shared registry and guarded scripts described here.

**Now**

Status: `decided`

A session runs in one of two places, the workspace checkout or a project's own root; the user tier in
`~/.claude` is the layer injected into those sessions, not a place a session runs (ADR-0016 decisions 1
and 3). The mechanisms below are built and tested
hermetically. [ADR-0016](decisions/0016-session-roots-and-the-user-tier.md) is Accepted (2026-11-09,
#423): a `/run-issue` run started from a project root passed through the merge checkpoint, the
acceptance test named in #317. [ADR-0018](decisions/0018-plugin-based-skill-delivery.md), which
supersedes ADR-0016 decision 3 for skills, is Accepted too (2026-11-09, #425): its promotion condition
was the same run. [ADR-0020](decisions/0020-plugin-enabled-once-at-user-scope.md) (2026-11-12, #446)
supersedes ADR-0018 decisions 3 and 4: the plugin is enabled once, at user scope.
[Open questions](#open-questions) OQ-2 records where that run was tracked and who ran it.
[ADR-0021](decisions/0021-a-project-session-may-register-its-own-folder.md) (2026-11-13, #466)
supersedes ADR-0016 decision 5: a session may register the folder it was started in.
[ADR-0023](decisions/0023-a-session-may-start-in-a-subdirectory-of-a-root-outside-git.md) (2026-11-30,
#503) supersedes ADR-0020 decision 6's second refusal: a session may start in a subdirectory of a root in
no git repository that holds no `.claude` and no `.mcp.json`.

- The workspace and each project are separate session roots. A session is in exactly one, found from
  its cwd by the longest-prefix match against the registry; registered project roots are checked before
  the workspace checkout, so a project registered inside the workspace tree is still a project
  (`registry_resolve_from_dir` and `registry_derive_type_from_dir` in `_project_registry.sh`;
  ADR-0016 decision 1).
- A session works only under its root, the directory it was launched in (owner, 2026-10-13). Work
  that belongs to another root becomes an issue there, or an inbox line, and a session started in that
  root picks it up; reading across roots is allowed. A multi-repo project's root is its registered
  hosting directory, never a package repository nested in it. `session_root.sh` prints a directory's
  root and refuses an issue of another root, naming the directory to start in; `run-issue` and
  `/start-task` run it before anything is created. Worktrees live under their root (a root's
  `worktrees=` directory counts as its own, for the `SessionStart` hook too), so the directory a run
  starts from names its root, and nothing records where a session started. `session_root.sh` refuses
  a package repository nested in a root (a multi-repo project's root is its registered hosting
  directory, above). Under a root in no git repository it accepts a plain subdirectory `<root>/<x>/`
  (and below) only when neither the root nor a directory between it and the session's holds a `.claude`
  or a `.mcp.json`, since a session started outside git reads the settings of its own directory only and
  would miss them; it then prints one more line, `subdir=<x>`, which `/start-task` and `run-issue` show.
  When one holds either, the session is refused, the message naming each path found and what to do; so
  are the root's registered worktrees directory and everything in it (checked first, so that is the reason
  given) and a dot-directory of the root such as `.repos-manifest/` (ADR-0023, owner 2026-11-30). Such a
  session has its own memory, history and approvals, which Claude Code keys by the start directory.
  `subdir=` names a directory, never a distro: `session_root.sh` names no project type, and only the
  adapter's `session_distro` names a distro (ADR-0024); `/start-task` and `run-issue` ask it once from the
  session's directory and report the distro it names, or its refusal, as the session's. None of this is about the
  plugin, which reaches every directory (ADR-0018 decision 6, ADR-0020).
- Two exceptions to working only under the root, both per-machine, gitignored workspace configuration
  the project's onboarding owns, not tracked changes to the workspace. A project session writes its own
  project's settings file `.agent/projects.d/<name>` in the workspace checkout, through
  `project_setting.sh set`, which calls `registry_require_root` and, from a project root, refuses any
  other project's file (#332). And a session started in a folder that is not registered may register
  that folder, its registry line and settings file, through `register_session_root.sh` (#466,
  ADR-0021): no path argument, it refuses a folder inside or over a registered root or the workspace,
  and it is not promoted to the user tier, so each call asks for permission (registration is what lets
  the promoted scripts, `build.sh` among them, run in a folder, so a session in an untrusted folder
  must not register it without the owner seeing the command). Nothing else a project session does
  leaves its root.
- When `--type` is omitted, the worktree scripts and `dispatch_phase.sh` take the type and project
  from the cwd the same way (`registry_derive_type_from_dir`; ADR-0016, "Multi-project machines need
  disambiguation").
- The user tier is installed from a workspace checkout by `.agent/scripts/user_tier_install.sh`: a
  `SessionStart` hook, a `PreToolUse` hook, permission rules for the promoted scripts, and the plugin
  enabled at user scope (below). It recognises
  its own hook commands by their path (the `claude plugin` commands drop any marker in the file), so
  install is repeatable, `--check` tells another checkout's hooks from the user's own, and
  `--uninstall` removes only its own commands (`user_tier_install.sh` header).
- An optional status line, by owner opt-in (#649): `user_tier_install.sh --status-line` records one
  file, `~/.claude/agent-workspace-status-line`, sets `statusLine` in `~/.claude/settings.json` only
  when the user has none, and adds two permission rules for `agent_status.sh`, recorded in that file
  and not in the manifest. In the workspace checkout and under registered roots, the `SessionStart`
  hook then prints a short instruction text (`.agent/status_line_instructions.md`: keep this
  terminal's two status lines current), `agent_status.sh` writes one small file per session under
  `~/.claude/agent-status/`, and the status line draws them with a colour per state
  (`status_line_lines.sh`, which a user's own status line script can call). Everywhere else all of it
  does nothing, as ADR-0016 decision 6 asks (one scope function, `_status_line_scope.sh`), so a folder
  gets the status line once it is registered; widening that would need its own decision record. The
  draw script runs on every redraw of every session on an opted-in machine; outside the scope it reads
  files only (no git call, no write). In scope it records the session's folder once, so
  `agent_status.sh` decides the scope by the folder the line is drawn by, not the shell's current
  one. Without the opt-in nothing is installed and the hook prints what it did before; `--status-line-no-text` installs all but the text, for a user whose own `CLAUDE.md`
  already says it (`--status-line` refuses there). `--no-status-line` and `--uninstall` remove what the
  opt-in added; a `statusLine` or a `CLAUDE.md` that is the user's is never changed. In a live check
  (Claude Code 2.1.334) the hook's text reached the model, was put back after a compaction (the hook
  runs again on `compact`), and was still there after a resume; a sub-agent did not receive it, so
  only a terminal's main session updates its line.
- Registration is done from the workspace, or from a session in the folder itself (ADR-0021,
  superseding ADR-0016 decision 5): `register_project.sh`, run from the workspace's main checkout,
  registers a project and, when the user tier is installed from that checkout, checks it reaches the new root
  (`registration_verify.sh --user-tier`, read-only); nothing is enabled per root. See
  [Registry and adapters](#registry-and-adapters).
- Onboarding is the project side (#332 D1): `/agent-workspace:onboard-project`, in a session started at
  the project root, finds the project through `session_root.sh` (a workspace session is sent to the
  project's root; in a folder that is not registered it shows `register_session_root.sh --dry-run`, asks
  one yes in text (the real call's permission prompt is not guaranteed, so it is a second gate), then
  registers the folder and carries on, with the build and test not run; a single-repository folder in
  no git repository is refused by registration's gate, a known gap, although its dry run looks clean,
  while a root the manifest tool set up registers there, issue 503), shows the recorded
  choices, asks only the footprint
  questions not yet answered (`instructions`, the records settings, whose default is provisional and
  of which only (project, project) is stored until #393, and `goals`, `design` and `roadmap`, where the
  project keeps those documents, a file in it or `none`), runs `project_integration_audit.sh` (read-only;
  six categories of how the project and the workspace fit together), and makes offers only when
  `instructions=tracked`. A project need carry nothing (D3). Every finding or accepted offer is answered
  fix now, open issue, queue in the roadmap (an `## Onboarding` section of the project's roadmap) or
  skip, and every write waits for a yes; a re-run re-asks nothing unless told (D5). The fix-now batch
  is one pull request from a project worktree: on the onboarding issue's `feature/issue-<N>`, or, for a
  project that uses no issues, on a `skill/onboard-project-<timestamp>` branch (`onboard-project` is on
  `worktree_create.sh`'s skill allowlist; its project skill worktree is of the root's own repository). At a
  parent root the run reads, reports and fixes one repository, the chosen instance's: the batch can only
  write there, so the parent root's own files are not audited. The audit,
  `registration_verify.sh` and `project_setting.sh` are promoted to the user tier for it.
- Onboarding ends by offering `/agent-workspace:audit-project` (#332 D4), which also runs any time in a
  session at the project root and holds the hygiene checklist: pre-commit, CI, branch protection,
  independent review, component labels, git-bug bridge and license headers. Independent review is a
  review by someone other than the author's own session: the review loop's cold read meets it, and
  Copilot is one way, asked for by hand with `gh pr edit <N> --add-reviewer "@copilot"`; the
  checklist never turns the automatic rule back on and finds nothing on a repository without it. The items a fact makes moot are
  reported skipped with the reason, never dropped; the facts are read by `project_integration_audit.sh
  --facts` (`github`, `issues`, `prs`, `windows`, `multi_component`, from the remote, `gh` and `uname`),
  which onboarding also reads to know whether the project uses issues. It is report-only and runs the
  integration audit as well; an optional final step answers findings the four ways onboarding does, and
  every write waits for a yes.
- Skills reach project sessions through the `agent-workspace` Claude Code plugin, whose marketplace is
  the workspace checkout (`.claude-plugin/`). It ships every skill that declares
  `session_scope: project` or `session_scope: both` (`make generate-user-tier-skills`, checked by
  `test_plugin_manifest.sh`). The installer enables it once, at user scope (`claude plugin ... --scope
  user`, recorded in `~/.claude/settings.json` and the CLI's `~/.claude/plugins/`), and writes nothing
  into a project checkout; it migrates the per-root entries the earlier installer left (`--scope
  local`, run only from a root that is its own git toplevel, not a linked worktree, or in no git
  repository; anywhere else it names the removal by hand). A project that does not want the plugin
  sets it to false in its own settings. The workspace checkout's tracked `.claude/settings.json` sets
  it to false, so a session at the checkout's root or in a worktree of it lists each shipped skill
  once, bare. A session started in
  a subdirectory of the checkout (a plain subdirectory, or a registered root inside its tree with no
  `.git` of its own) lists each shipped skill under both names, bare and `/agent-workspace:<skill>`;
  both run the same skill, and the owner accepted this on 2026-11-12 (live suite, U2 and U4). Anywhere
  else a session names the skills `/agent-workspace:<skill>`; `skill_prefix.sh` says which for a
  directory (bare in the workspace's repository, the prefix elsewhere), and the `SessionStart` header
  states it. The old `~/.claude/skills/` symlinks are removed by install and reported by `--check`
  (ADR-0018, ADR-0020).
- The `SessionStart` hook (`.claude/hooks/session_start_project_layer.sh`) gives a session under a
  registered root the workspace layer, rendered from nine pinned `AGENTS.md` headings, and the project
  layer, built from the registry entry and the project's own agent guide. Outside every registered root
  and the workspace checkout it prints nothing. Because the layer is rendered from pinned headings,
  those `AGENTS.md` headings are an interface: renaming one would empty the layer silently, so
  `test_session_start_layer.sh` fails if one goes missing.
- An entry reaches the user tier only if it does nothing outside the workspace checkout and the
  registered roots. `.agent/user_tier_scripts.txt` lists the promoted set, and
  `test_user_tier_guard.sh` fails on an entry that has no guard or does not refuse from an unregistered
  repository (ADR-0016 decision 6).
- A skill finds workspace scripts from a project cwd through the file `~/.claude/agent-workspace-root`,
  not an environment variable: hook output is text for the model and never reaches a tool call's
  shell. Workspace scripts do not read the file; they resolve their own root from their location and the
  project from their `$PWD` (ADR-0016 decision 7; `run-issue/SKILL.md` reads it at the head of a command
  chain). For the four worktree scripts (create, enter, list, remove) that root is the main checkout git
  names for their location, so a copy inside a linked worktree acts on the main checkout's worktrees and
  registry, and a location with no such workspace checkout is refused (`wt_main_root`, issue 585).
- A workspace with no registered project and no `project/` is a complete workspace (#295): `make
  validate`, `make setup` (no prompt), `make dashboard` and `make sync` succeed and point at
  `register_project.sh`, and the repo-safety check of `gh_create_pr.sh` and `gh_create_issue.sh`
  accepts every registered root's repository (`registry_repo_slugs` in `_project_registry.sh`), so a
  project session needs no `project/` symlink (`test_fresh_clone_no_project.sh`). Whether a project
  is registered is read from the main checkout's registry, found by `registry_main_checkout`
  (`_project_registry.sh`) and its Python mirror `get_main_checkout_root` (`lib/workspace.py`), never
  by the Makefile's `WS_ROOT`, which only places the venv and stamps. From a linked worktree of a
  checkout made with `git clone --separate-git-dir`, git names no main checkout; both helpers then
  fall back to the worktree and say so, and the messages say no registry was found from this linked
  worktree instead of "none registered" (#265 part 4, PR 454's F1 and F2).
- Discovery is registry-only (#265 part 4): the registry is the only link from a session to a project.
  A call that names no project and runs in no registered root refuses with one sentence
  (`registry_no_project_message` in `_project_registry.sh`) that names the directory, lists the
  registered projects and says to pass `--project <name>` or register one: the adapter dispatcher,
  `worktree_create.sh`, `session_root.sh`, `wt_resolve_project_repo_root` (`merge_pr.sh` with `--type
  project`). `sync` is the one exception: with no project it syncs the workspace alone (the
  dispatcher's `_WORKSPACE_ONLY_SYNC_TYPE`, `adapter` line 90). The registered root a cwd is in counts
  its `worktrees=` directory wherever that lies (`registry_resolve_session_dir`), for
  the adapter dispatcher, `worktree_create.sh`, `wt_resolve_project_repo_root`, with `--type project` and no `--project`
  `worktree_enter.sh` and `worktree_remove.sh`, and the `--type` derivation when it is omitted
  (`registry_derive_type_from_dir`). A `project/` checkout or symlink in the
  workspace is read by no script, and nor are `worktrees/project/<name>/`, `.workspace-worktrees/` and
  `project/worktrees/`.
- Retirement is not silent: `registry_stale_report` (`_project_registry.sh`) names each retired shape
  still on disk in the main checkout, with what to do. A registered folder is a registered root or a
  root's `worktrees=` folder. `project` and each entry of `projects/` follow one rule: silent when
  the path that names it is, holds or lies in a registered folder (ADR-0016 decision 1); a link to,
  into or holding one, to a file or to nothing is to be removed (the link only); an unregistered
  folder or link target is to be registered, or removed after the check every removal hint shares
  (`CHECK_BEFORE_REMOVING`, `worktree_remove.sh` too: `git status --ignored`, `git stash list`,
  `git log --all --not --remotes`). A checkout under the retired worktree locations (the walk stops
  at each checkout and at depth 6) that is not, does not lie in and does not hold a registered folder
  is named, with the same check before it is removed, then recreated under its project's root or, from
  `.workspace-worktrees/`, as a workspace worktree. A `projects.d/<name>.sh` and the shared
  `.agent/project_config.sh` are reported per setting the project's settings file lacks, under the old
  order (the shared file only for a project with no `.sh` of its own; `ROS_DISTRO` and `ROS_ROOT_DIR`
  only for a type whose adapter reads them); a parent root's `.sh` is told to move what an instance
  needs; neither a `.sh` of no registered project nor the shared file is called safe to delete while it
  sets something no registered project took, or while an unregistered folder or retired worktree
  the report names may have read it (it says to register first). A registry with errors
  gives one line saying so and no other advice, and a project whose settings file is invalid gets a
  line saying what is left cannot be told. The case table is the header of
  `test_validate_workspace_stale.sh`. `make validate` prints it after its results and `make
  dashboard` as warnings; neither changes an exit status. The adapter prints the active project's lines
  as a NOTE on stderr for the verbs a person runs (`setup`, `sync`, `validate`, `build`, `test`,
  `install`; reading a retired file means running it, so the machine-read verbs skip it), and `install`
  with no install setting refuses while a retired file still sets `INSTALL_CMD` or what it holds
  cannot be told (`test_validate_workspace_stale.sh`, `test_adapter.sh`). The `.gitignore` keeps
  ignoring the retired paths, so a machine that keeps them stays clean.

**Target (decided, not built)**

Status: `decided, not built`

- The workspace tree hosts no project, and the workspace writes nothing into a project checkout beyond
  `.git/info/exclude` and an untracked `COLCON_IGNORE` (ADR-0016 decision 2). The registry has no
  default hosting directory any more: an entry without a path is a parse error in both parsers
  (`_project_registry.sh`, `lib/workspace.py`; #265 part 4), so nothing places a project under the
  workspace unless its line names such a path.
- A project's memory attaches to its own root, not to the workspace (ADR-0016 decision 4). No workspace
  script implements or checks this.
- Three Claude-specific locations move to CLI-neutral ones (owner, 2026-12-03; the
  [cross-CLI design](agent-cli/design.md#migrating-claude-specific-items) holds the detail and the open
  points). The workspace location file leaves `~/.claude/agent-workspace-root`, read through one shared
  lookup that fails loudly when the location is missing (changes ADR-0016 decision 7). The skills move
  from `.claude/skills/` to `.agents/skills/` (changes the plugin's skill paths, ADR-0018 decision 2).
  The startup hook's context logic moves to a shared script with a thin wrapper per CLI. The decision
  record is written with the implementation issue.

**Target (open)**

Status: `open`

The workspace as a registered project: #295.

## Registry and adapters

**Now**

Status: `decided`

- The registry, `.agent/projects.local` (per machine, gitignored), maps a project name to a hosting
  directory and a project type, plus optional `key=value` fields. A parent root (pseudo-type `project`)
  groups the instances of one project, such as one per ROS distro, and has no adapter. The syntax is in
  the header of `_project_registry.sh` and in `.agent/projects.local.example`. Beside it,
  `.agent/settings.local` (per machine, gitignored, read and never sourced by `_settings.sh`) names
  the machine's inbox and sit-rep run record, and the background-check runner's settings
  ([Background checks](#background-checks)); a script run from a worktree falls back to the main
  checkout's copy. The registry has no such fallback, except in two scripts that read the main
  checkout's registry the same way: `capture.sh`, so a thought captured from a worktree copy is tagged
  with its project, and `project_setting.sh`, which reads the main checkout's settings files too and
  refuses to write them from a worktree (#332). The workspace's own `ci_wait`
  ([Merge gate](#merge-gate)) is in neither file: it is tracked, in `.agent/workspace_settings` (the
  grammar of a settings file, one key), so every machine has the same value after a pull, and it is
  read only from the main checkout, never from a worktree copy, which may be the branch under review
  (issue 550).
- Registration is `register_project.sh <path>`, run from the main checkout (#332). It writes the
  registry line, always with an absolute path, and the settings file (commands from `--set`, else
  `--detect`, which proposes only a single correct command; a legacy `.sh` is not read), then runs the
  read-only gate `registration_verify.sh` (each command the type requires is set in the settings
  file, a command or `none`; a missing one is refused), the type's build and test,
  and only then, when the user tier is installed from this checkout, the read-only
  `registration_verify.sh --user-tier`; the user-tier installer runs only with `--install-user-tier`,
  and nothing is enabled per root (the plugin is at user scope, ADR-0020). A failure removes the line
  and the file; a settings file changed during the run is kept, and a cleanup step that fails is
  reported, never a clean result; a hosting directory `setup` created is kept and reported. A line
  written by hand is adopted by the same command, kept as it is, and reported `NOT READY` rather
  than removed when a check fails. `--remove` refuses live worktrees, removes the line and the settings
  file, and leaves the project root, its records, its memory and the user tier alone. The script header
  holds the order and the output lines. From a session in a folder that is not registered,
  `register_session_root.sh` registers that folder alone (#466, ADR-0021): it takes no path and only
  `--dry-run`, `--set build=`/`test=` and the manifest options it passes to `register_project.sh` as
  given (`--manifest`, `--manifest-path`, `--manifest-ref`, `--distro`, `--distro-dirs`, `--role`,
  `--with`, `--fetch-from`; issues 503, 615, 625), refuses a folder already registered (before handing over,
  since `register_project.sh` would adopt it and write the `--set` keys), inside or over a registered root
  or the workspace, not its repository's top, a linked worktree or an invalid or registered name, then
  runs `register_project.sh <folder> --skip-run`, never `--install-user-tier`. A single-repository
  project's folder needs a git repository to register (`adapter validate`), although any registered
  folder is a project (owner, 2026-11-12): such a folder in no git repository is refused and rolled
  back, a named gap. A root the manifest tool set up needs none, registered from the workspace or from
  its own session (issue 503); its type is detected from its `.repos-manifest/`. With `--manifest
  <file> --distro <d>` (both scripts), registration sets a new or empty root up first: the type's
  `adapter setup` runs the tool's `init` in it, and nothing about the manifest is recorded in the
  workspace (issue 503 part 2).
- A registered project may have a settings file, `.agent/projects.d/<name>` (per machine, gitignored,
  read and never sourced; #332): its own `build`, `test` and `install` commands, `bootstrap_url`,
  `source`, `source_ref` and `source_path` (still accepted by `project_setting.sh` but read by no
  route: a `ros2_colcon` root without `.repos-manifest/` that sets them is refused at use, naming
  `repos-manifest init` and the `unset`; on the tool route `validate` names them as a second record;
  their removal is a line of the workspace's manifest roadmap), the records
  settings `location`, `location_path` and `tracking` (see [Worktrees](#worktrees), Target),
  `home_repo`, the project's home repository for project-wide records (#726, per instance; see
  [Worktrees](#worktrees), Target),
  `instructions`, `goals`, `design` and `roadmap`, where it keeps those documents (#551, see
  [Documentation layers](#documentation-layers)), `ci_wait`, whether its merges wait for CI
  ([Merge gate](#merge-gate); absent is `wait`; per machine like every key here, so a machine without
  it waits), `background_checks`, the background checks run for it (#644, see
  [Background checks](#background-checks)), the `test_suite` check's `test_suite_command`,
  `test_suite_repo`, `test_suite_branch`, `test_suite_timeout` and `test_suite_grace` (#694, every
  type), and, read by `ros2_colcon` only, the test limits `pytest_timeout` (seconds one pytest test
  may run, default 1200, through pytest-timeout, never replacing a limit the package sets; gtest and
  other CTest tests keep CTest's own) and `test_layer_timeout` (seconds one layer's `colcon test` may
  run, default 14400; past it `run_bounded.py` beside the adapter ends the layer's whole process
  group and the layer is reported as timed out, apart from failures), each a positive whole number
  of seconds up to 31536000 (365 days) or `none` (issue 643). A missing pytest-timeout is a warning in `validate` and at test time, never a
  failure (registration runs `validate`), and none under `pytest_timeout=none`. A command is split into words and run without a shell, or is `none` for "this
  project has none"; anything that needs a shell is a script the key points at, and environment setup
  (an SDK path, `PATH`) belongs in that script too. The grammar and keys
  are in the header of `_project_registry.sh`, `project_setting.sh` reads and writes the file, and a
  malformed file stops every adapter verb and fails `make validate`. The writer locks a
  `.lock.<basename>` file beside the file, or beside the target of a linked one, and never removes it,
  so settings kept in a git checkout through a link leave that untracked file there. A key the
  project's type never reads is refused the same way: each type lists such keys in
  `.agent/project_types/<type>/unused_settings` (`ros2_colcon`: `build` and `test`, which colcon
  owns; `single_project`: `bootstrap_url`, `source`, `source_ref`, `source_path`, `pytest_timeout`
  and `test_layer_timeout`, since its `test` command runs unbounded as given, and `home_repo`, since
  its own checkout is its home), so no setting
  is stored and silently ignored. A second list, `.agent/project_types/<type>/registration_refused`
  in the same grammar, names the keys a project of the type can never be registered with (`ros2_colcon`:
  `source`, `source_ref` and `source_path`, which its adapter refuses at use): `register_project.sh`
  refuses one before it writes anything, given with `--set` or set by a settings file kept from an
  earlier registration, and `validate_adapter.sh` checks both lists.
  Which project owns a directory is one step, `records_owner` in `_resolve_work_plans_dir.sh` (#726):
  registered roots and their `worktrees=` folders first, read from the main checkout's registry, then
  the workspace by its git common dir, else the directory's git top as not registered; a linked
  worktree whose main checkout git does not name is refused, since no registry can be read from it.
  The home lookup reads `home_repo` through it, and the per-issue records lookup is to read the
  records settings through it (#393, second pull request).
  The settings file is a project's only source of commands and URLs (#265 part 4): the legacy `projects.d/<name>.sh` and the shared `.agent/project_config.sh` are
  read by no adapter. A `ros2_colcon` project's distro comes from `distro=` on its registry line or
  its manifest (on the tool route below, from the directory the call comes from), and `ROS_ROOT_DIR` (the underlay root, default `/opt/ros`) from the process
  environment, the one value an adapter reads there.
- Behaviour that differs per project shape sits behind a 14-verb adapter contract, one `adapter.sh` per
  type in `.agent/project_types/<type>/` (ADR-0011, extended by ADR-0012 from 10 verbs to 12, by
  ADR-0019 to 13 and by ADR-0024 to 14). The 13th, `repo_pin <repo> [--layer <l>]`, prints the ref the project pins a
  repository at and its kind (`branch`, `tag`, `commit` or `unknown`, judged by origin, from local refs
  and marked unverified when origin cannot be asked): `ros2_colcon` reads the `.repos` files, and
  `single_project` answers its default branch from `origin/HEAD` (#429). The 14th, `session_distro`,
  prints the distro the calling directory chooses: `ros2_colcon` on the tool route answers by its
  distro rule (or refuses, as its other verbs do), and prints nothing on the bootstrap route;
  `single_project` prints nothing. `worktree_create.sh` records the answer in a package worktree's
  header (Worktrees).
  `REQUIRED_VERBS` in `.agent/scripts/adapter` is the one list, and `validate_adapter.sh` checks that
  every type implements every verb, in pre-commit and in CI. Beside the contract, each type has a
  `registration.conf` (#332): the commands a project of the type must have of its own, whether
  registration runs `setup` for a missing hosting directory, the verbs it runs, and whether the type
  is set up from a manifest (`manifest=` lists `local-file` and `git-repo`, or says `none`; issues 503, 615), so
  `register_project.sh` reads those from the type rather than naming a type; `validate_adapter.sh` checks
  it too. Choosing the type is the exception: given no type, no `--manifest` and no line to adopt,
  `register_project.sh` names both types by detection, `ros2_colcon` for a root holding
  `configs/manifest` or `.repos-manifest` or a set `bootstrap_url`, else `single_project`
  (`register_project.sh` lines 827-831). This is a known gap against ADR-0011 (shape knowledge outside
  the adapters); moving the detection behind the types is not yet planned (found in #402).
- Workflow scripts call adapter verbs and do not branch on the project type: a grep of `.agent/scripts/`
  for the two type names finds help text and docstrings, the detection in `register_project.sh`
  (above), and the dispatcher's one named type,
  `_WORKSPACE_ONLY_SYNC_TYPE` (`adapter` line 90: `sync` with no project resolved; ADR-0011 lets the
  dispatcher name a default type), which issue #295's workspace adapter type replaces (2026-11-17).
- Two types exist. `single_project` is one repository at the hosting directory. `ros2_colcon` is ordered
  colcon layers driven by a manifest directory, `configs/manifest` or the manifest tool's
  `.repos-manifest/resolved/<distro>/` (`.repos-manifest/resolved/` on a flat root), and its
  `adapter.sh` header holds the layers, the routes, the bootstrap URL order and the distro rules.
- `ros2_colcon` has two routes to that directory. The tool route is checked first (issue 503 part 1):
  a root holding `.repos-manifest/`, a system directory the manifest tool set up,
  is read from the tool's resolved files for one distro, chosen by the directory the call comes from
  (the dispatcher's `ACTIVE_PROJECT_FROM`), else the one distro resolved, else refused (`validate`
  then checks every distro); its `setup` and
  `sync` run the tool's `sync`, and `setup --distro <x>` from outside every other distro's directory
  runs the tool's `add-distro <x> --yes` for a distro not resolved yet (part 3b), once the tool's
  `status --json` says the root has a directory per distro (issue 652). A flat root (issue
  625: `init` without `--distro-dirs`, the workspace's default for one distro, by the owner's "Flat by
  default", 2026-12-01) holds one distro, read from the `# distro:` head comment of
  `.repos-manifest/resolved/layers.txt`, its layers at `<root>/<layer>`; it gains a second distro by
  the tool's `add-distro`, run in the root, which moves its distro into `<root>/<distro>/` first
  (issue 625 part 2); the adapter never runs that move: `setup --distro` for another distro refuses
  and prints that command, and every verb that reads the root refuses while a stopped move's
  `moving.yaml` is there. Registration and `setup --manifest` pass `--distro-dirs` to `init`
  only when given it. `build` runs the tool's `build` with the distro's environment sourced
  first (part 4), `test` is the colcon loop over its layers given the resolved repos on disk, and
  `validate` reads the tool's `status --json` (failing as its exit status does) and refuses a `role=`,
  `distro=` or manifest source recorded beside the tool's. A `.repos-manifest/` the adapter cannot use is an error naming the way out with the tool's own
  commands, never another route. Otherwise the root takes the bootstrap route, the `bootstrap.yaml`
  flow (`validate` fails when a checkout the manifest calls for is missing; a layer marked optional is
  passed over). The tool is the workspace-installed `<main checkout>/.venv/bin/repos-manifest` from
  `make install-repos-manifest`, called by CLI only. The manifest route that the settings file's
  `source` once selected is removed (issue 569): a root without `.repos-manifest/` whose settings file
  sets `source` is refused by every verb that reads the manifest and by `setup` and `sync`, before
  anything is fetched, and the message names `repos-manifest init` in the root (for a
  manifest that lists its distros; for a URL `source`, in the git form: the URL, `--manifest-ref
  <source_ref>` and `--manifest-path <source_path>`) and
  `project_setting.sh unset <name> source source_ref source_path`. The tool reads that manifest from its
  repo afresh at every `sync`, as the removed route did on every `setup` and `sync`, so no clone is kept by
  hand. `register_project.sh` refuses a `--set` of the three
  keys for a `ros2_colcon` project before it writes anything (the type's `registration_refused` list). A
  manifest in the new format is registered in one step, `register_project.sh <dir> --manifest <file>
  --distro <d>`, whose `setup` runs the tool's `init` in the new or empty directory. `--manifest` takes
  a file on the local disk, or, with `--manifest-path <file> [--manifest-ref <ref>]`, the git repo that
  holds the file, handed to `init` in its git form (issue 615); a URL or git location without
  `--manifest-path` is refused before anything is written. `onboard-project` offers the git form in an
  empty session folder: it asks for the repo, the file, a ref, the distro and the role, shows the dry
  run and asks one yes before anything is fetched.
  Manifest support is a part with its own design (ADR-0022, the rule for parts):
  the routes as built and the design they are moving to (the adapter calling the manifest tool's
  own commands, with a project instance as one of the tool's system directories) are in
  [manifest/design.md](manifest/design.md), the routes under
  [their own section](manifest/design.md#two-routes); the order of that work is in [manifest/roadmap.md](manifest/roadmap.md) (#487). The resolver is the manifest tool, which
  lives in a repository of its own, with its history (#674). It is not a part of the workspace: it is
  an external dependency, installed by `make install-repos-manifest`, and that repository is a project of
  its own, registered where it is worked on: a root with its own goals, design and roadmap, so ADR-0022's
  rule for parts (decision 8 included) does not apply to it. Its format, its commands and what it relies
  on are in its own design,
  [docs/design.md](https://github.com/rolker/repos-manifest/blob/main/docs/design.md) in that
  repository (the commands under
  [Commands](https://github.com/rolker/repos-manifest/blob/main/docs/design.md#commands)), and its
  order of work in its own roadmap; these links follow the tool's main branch, which can be ahead
  of the version the workspace installs. `make install-repos-manifest` installs the pinned release
  from PyPI, `repos-manifest==<version>`, into the main checkout's `.venv`, the version in
  `.agent/repos-manifest.version`, which the Makefile's stamp depends on (a new pin reinstalls;
  `make install-repos-manifest` always runs the install) and CI installs too (#724).
  `REPOS_MANIFEST_SRC=<checkout>` installs a local checkout editable instead, for work that changes
  the tool and the adapter together. The `ros2_colcon` adapter has a version floor of its own
  (`_RC_MANIFEST_MIN_VERSION`, the oldest tool it works with, apart from the pin): before it runs the
  tool it reads `repos-manifest --version` and refuses an older, missing or unreadable tool, naming
  the version it needs and `make install-repos-manifest` (#675); `register_project.sh --manifest`, a dry
  run too, makes the same check first (`registration_manifest_tool_check`). The workspace suites whose tests
  run the real tool (`test_ros2_colcon.sh`, `test_register_project.sh`,
  `test_register_session_root.sh`) use an installed one: CI's Lint and adapter-contract jobs
  install it at the pin, a local run finds the main checkout's venv, and the nightly test-suite
  check, whose copy has no venv, passes them that venv's Python (`REPOS_MANIFEST_TEST_PYTHON`).
  Where the tool is meant to be present and cannot be imported they fail; elsewhere they skip,
  saying so.
- The active project is resolved in this order: `--project`, then the cwd (or `--from`) inside a
  registered hosting directory (longest match); nothing else (`adapter` header, "Multi-tenant
  resolution"; the legacy `project/` step went in #265 part 4).
- The project's own `remote.origin.url` is its URL, and the project stays usable without the
  workspace. ADR-0011 supersedes ADR-0003 and carries that project-agnostic doctrine forward.
- GitHub is not a project dependency; the workspace uses it for now (owner, 2026-10-05).

**Inventory: where the workspace path differs from the registered-project path**

Owner decision 2026-10-09 (C2). It is here so the open question of making the workspace a registered
project (#295) is decided by reading these two tables after the ADR-0016 acceptance run of 2026-11-09, not by a hunch.
The tables are cut back once #295 is decided. Line numbers are as of this commit; they are a dated
probe, not a description to keep current.

*Table 1: places where the scripts take a different path for the workspace than for a registered project.*

| Script | What differs | Lines |
|---|---|---|
| `worktree_create.sh` | `--type` derived from the cwd when omitted; `--layer` and `--package-repos` project only; project fetches its PR slug from the project's `origin`; the repo manifest comes from the adapter's `worktree_repos` for a project only, and the workspace case never calls the adapter; worktree base is `wt_project_base` (the registry entry's own root) versus `wt_workspace_base` (`worktrees/workspace`); the draft PR targets `$PROJECT_GH_SLUG` versus the workspace remote | 437-449, 489-493, 691-696, 746-751, 868-888, 939-945, 1497-1509 |
| `worktree_enter.sh`, `worktree_remove.sh` | The same `--type` derivation and check; `--project` is valid only with `--type project` | enter 158-192, remove 193-223 |
| `merge_pr.sh` | A project PR needs a resolved project root with an `origin` remote; PR-owner auto-detect queries both remotes; the Step 1 roadmap worktree lookup and the gate's timeline lookup both use `PJ_REPO_ROOT` (the registered root; no `project/` fallback since #265 part 4), and both main-tree guards include it; the gate enforces on workspace PRs only and is report-only for project PRs "until #265 settles project timelines"; cleanup deletes the branch in `PJ_REPO_ROOT` and pulls the project too | 397-442, 552-609, 885, 1020, 1156 and 1469, 1761 and 1778, 2861-2891 |
| `dispatch_phase.sh` | `resolve_worktree`: workspace uses `wt_workspace_base`; project uses `derive_project_name` (from `--project` or the cwd) and then `wt_project_base`; `--type` is validated in every mode (`where` and, since issue 429, `base` too) | 229, 293-344, 519, 668, 756, 788, 927 |
| `gh_create_pr.sh` | The repo-safety check accepts the workspace slug and every registered root's slug (`registry_repo_slugs`, #295); the `project/` slug branch went in #265 part 4 | 133-178 |
| `worktree_list.sh` | A workspace worktree is recognised by the path `*/worktrees/workspace/*` | 186 |
| `_project_registry.sh` | `registry_derive_type_from_dir`: `project <name>` when the cwd is under a registered root or its `worktrees=` dir, else `workspace` when inside the workspace checkout | 762-777 |
| `run-issue` skill and `agent start-task` | The skill's `--type` defaults to the type of the session's root, `agent start-task`'s to `workspace`; it is passed on to `dispatch_phase.sh`, `worktree_create.sh`, `gh_create_pr.sh` targeting and `merge_pr.sh --type` (a package pull request passes `--pr <owner/repo#M>`, no `--type`) | `SKILL.md` 45-52, 72-79, 173-180; `agent` 66, 93 |

Checked and found with no workspace-or-project branch: `review_progress.sh` (it finds the records from
the cwd's git top level, through the records gate, lines 167-169 and 370-380), `progress_append.sh` (lines 79,
94-95 and 108-109),
`_resolve_work_plans_dir.sh` and `_bookkeeping.sh`.

*Table 2: the 14 adapter verbs, if the workspace were a registered project.* "Real" means the workspace
needs logic of its own; "thin wrapper" means a script or target that already exists does the work;
"no-op" means the `adapter` header allows doing nothing.

| Verb | For the workspace | Based on |
|---|---|---|
| `setup` | thin wrapper | The `git-bug` and `repos-manifest` stamps (`Makefile` line 100; the header lists `setup-dev`, `repos-manifest` and `git-bug`; `make setup` configures no project since #295); `single_project/setup.sh` brings up a registered checkout (since #265 part 4 it clones and links nothing), which the workspace does not need |
| `sync` | thin wrapper | `single_project/sync.py` already syncs the workspace repo, alone when no project is resolved (the dispatcher's `_WORKSPACE_ONLY_SYNC_TYPE`, #265 part 4) |
| `validate` | thin wrapper, with care | `validate_workspace.py` checks the whole workspace and calls this verb for each registry entry, so the workspace's own implementation must not call back into it |
| `build` | no-op | Nothing is built; `make build` runs the project's `BUILD_CMD` |
| `test` | thin wrapper | `.agent/scripts/tests/run_script_tests.sh`, the `validate-script-tests` hook's entry (`.pre-commit-config.yaml`) |
| `install` | thin wrapper | `user_tier_install.sh` (`make user-tier-install`, `Makefile` line 182) |
| `env` | no-op | The `adapter` header: a type with no environment to expose emits nothing |
| `project_root` | real, trivial | Prints the workspace root |
| `repos` | real, trivial | One `name:path` line |
| `scope_for_pr` | real, small | Origin URL to `owner/repo`; `single_project`'s verb already does this generically |
| `worktree_repos` | real, trivial | One line `<root>`, `.`, `feature/issue-<N>`; `worktree_create.sh` does not call it for the workspace today |
| `worktree_env` | no-op | No per-worktree environment |
| `repo_pin` | real, small | Its default branch; `single_project`'s verb already reads it from `origin/HEAD` generically (#429, 2026-11-12) |
| `session_distro` | no-op | The workspace has no distro; `single_project`'s verb prints nothing (issue 503 part 3, 2026-11-30) |

Tally: 4 no-op, 5 thin wrapper, 5 real. No conclusion is drawn from it here; that is the #295 decision.

**Target**

Status: `proposed`

A project is added in two steps (#332 D1), and both are built: registration, from the workspace
(`register_project.sh`) or from a session in the folder itself (`register_session_root.sh`, ADR-0021;
see Now), and onboarding at the project root (`onboard-project`, see
[Sessions and roots](#sessions-and-roots)). Registering and unregistering on one machine are defined
(Now). Proposed: one project on two machines, not defined yet. Mixed-flavour projects, a repository carrying tools of another flavour, are supported
(#310). [Open questions](#open-questions) C4 holds what is unsettled. The legacy `project/` shape was dropped with the registry-only change
described under [Sessions and roots](#sessions-and-roots) (#265 part 4).

## Worktrees

**Now**

Status: `decided`

- All feature work happens in an isolated git worktree, never by switching branches in the main tree
  (ADR-0002). There are two kinds, and the worktree scripts take `--type workspace|project`, derived
  from the cwd when it is omitted (`worktree_create.sh`, `worktree_enter.sh`, `worktree_remove.sh`; see
  [Registry and adapters](#registry-and-adapters), Table 1).
  `worktree_remove.sh` finds the worktree by `--issue` or `--skill` (the newest of that name; for a
  research or inspiration-tracker project worktree, as for `worktree_enter.sh --skill`, the newest of
  the home repository the caller's directory resolves to, and a refusal when that lookup refuses and
  the worktrees are of several repositories, issue 728), or takes
  its path with `--path`, which accepts only a linked single-repository worktree's top folder (never a
  package worktree's entry) of the repository `--type` names (for `--type project`, the project root's
  own repository, which must be the top of one, or its home repository);
  `merge_pr.sh` removes a skill pull request's worktree that way, the one git reports on its head
  branch (issue 478).
- A workspace worktree is a worktree of the workspace repository, under `worktrees/workspace/`. A
  project worktree is a worktree of the project's repository, under the registered root's own
  `worktrees/` or its `worktrees=` override, resolved by `registry_worktree_dir` (both registry
  parsers refuse a `worktrees=` that is or holds the workspace root, or is, holds or lies in
  `worktrees/workspace`, so a workspace worktree never counts as a project's). Only a registered
  project has worktrees: an unregistered name is refused, and the `worktrees/project/<repo>/`,
  `.workspace-worktrees/` and `project/worktrees/` locations are no longer searched (#265 part 4).
  A `research` or `inspiration-tracker` skill worktree of a project (issue 728) is a worktree of the
  project's home repository (`records_home_root`, Target below), still under the root's `worktrees/`
  and named by the project, so a root that is not a git repository can have one when `home_repo` is
  set; a refused lookup stops `worktree_create.sh` before anything is made. Its origin, slug and draft
  pull request are the home repository's. An `onboard-project` skill worktree stays a worktree of the
  root's own repository.
  A project root need not be a git repository (a plain directory holding clones); each repository a
  worktree is made of must be the top of its own git repository (not a directory inside an enclosing
  one), and `worktree_create.sh` checks that before it makes anything, so a
  single-repository project, whose one repository is its root, still needs one (issue 503).
  Naming, the `.git/info/exclude` line the workspace adds to a project root that is a git
  repository, and the `COLCON_IGNORE`
  marker a `ros2_colcon` worktree writes are in `.agent/WORKTREE_GUIDE.md` and `_worktree_helpers.sh`.
- A worktree is entered with `cd`, not the native `EnterWorktree` tool, because that tool accepts only
  worktrees of the current repository and a project is a separate repository (`.agent/WORKTREE_GUIDE.md`,
  "Worktree Entry").
- Agents work concurrently in separate worktrees. Work in progress is made visible by a draft pull
  request, which `worktree_create.sh --plan-file` opens, and an agent checks for one before starting
  (`WORKFORCE_PROTOCOL.md` sections 1 to 3). `make lock` is an advisory note shown by the dashboard and
  stops nothing (`lock.sh` header).
- **Records.** An issue's work plan and progress timeline are committed in the repository that owns the
  issue (the workspace repository for a workspace issue, the project's repository for a project issue),
  on the issue's feature branch, under `.agent/work-plans/issue-N/` (owner decision 2026-10-09, C3).
  An issue in a package repository (`--issue owner/repo#N`, worked in a package worktree, a folder of
  several repositories) has its timeline in the checkout of the repository that owns it inside that
  worktree: the `.worktree-repos` entry on `feature/issue-N`, under the default records setting (issue
  429). `dispatch_phase.sh` decides that directory in one place (`resolve_issue_dir`, with
  `issue_checkout_of` from `_resolve_work_plans_dir.sh`): the handoff names it as `worktree=`, and
  `run-issue` step 1 moves the host there with `dispatch_phase.sh where`, which with the handoff also
  refuses when `gh` there resolves another repository. Inside a package worktree every records read
  and write refuses every other checkout, a sibling with the same issue number and the worktree's top
  folder alike. The check sits in one place, the records gate (`records_path` and `records_dir` in
  `_resolve_work_plans_dir.sh`), and every script path to a timeline goes through it:
  `resolve_work_plans_dir`, `progress_append.sh`, each `review_progress.sh` subcommand that takes or
  builds a records path (`round`, `persist`, `sources`, `findings`, `check`, `plan-sha`),
  `dispatch_phase.sh` (`resolve_issue_dir` and `next --progress`), `worktree_create.sh --workflow`'s
  scaffold (issue 393) and `merge_pr.sh`'s gate lookup (an
  owning package pull request's read of the committed copy passes the gate's checkout rule,
  `issue_checkout_guard`, on the checkout itself). It
  does not cover a file an agent opens directly or the sit-rep's survey (it reads each listed checkout's
  `progress.md` with `progress_read.py` directly).
  A write that changes a timeline (an entry, its commit, a ticked box) is refused unless the file it
  writes, every symlink resolved, sits at the place its path names in the issue's own checkout,
  wherever the command runs; reads are not (issue 437): the gate's `--write`
  rule, which `progress_append.sh`, `review_progress.sh persist` and `check` state, refuses a main
  checkout on its default branch and another issue's worktree (header of `_resolve_work_plans_dir.sh`).
  Workspace worktrees and single-repository project worktrees write no manifest, so the package rule
  changes nothing for them. `merge_pr.sh`'s gate reads the owning repository's pull request
  (`feature/issue-N`) in that checkout and commits and pushes its record there: the matched manifest
  entry's path travels with the match (`PKG_OWN_REL`, lines 649-672) and becomes the gate's worktree
  (lines 848-872). The gate reads that checkout's timeline only when the checkout is its repository's
  top folder, has the pull request's branch checked out and its HEAD equals origin's copy of it (a
  bounded fetch); otherwise it gives the reason and the record goes on the pull request (lines
  873-940). It then reads the committed `progress.md` at that commit, never the working copy, so
  nothing uncommitted in the checkout changes what it reads; none committed means no timeline (lines
  941-982). The record is committed there only when the working copy's `progress.md` is the committed
  one (`_gate_rec_not_committed`), else it goes on the pull request. A sibling
  repository's pull request reads no timeline there; its reason names the owning checkout and its
  record goes on its own pull request (lines 1031-1038 and 1443-1444). Package pull requests stay
  report-only. `progress_append.sh` lines 108-109 write
  `<repo-root>/.agent/work-plans/issue-<N>/progress.md`, and ADR-0013 names that path. For a project
  pull request, `merge_pr.sh` looks up the gate's timeline in the project's own repository: its
  registered root (`PJ_REPO_ROOT`, lines 313-358; no `project/` fallback since #265 part 4) is what
  both the Step 1 roadmap worktree lookup and the gate use (lines 735 and 870), and the main-tree
  guards include it, so the project's main checkout never takes the record commit (lines 1006 and
  1319). The gate is still report-only for project pull requests (lines 1611 and
  1628). A skill worktree's pull request (issue 478) has no issue and so no timeline: the gate reads
  none and its record goes on the pull request ([Merge gate](#merge-gate)).
- **Base branch** (issue 429). The pull request of a package issue's owning repository targets the
  branch the project pins that repository at (`adapter repo_pin`, ADR-0019), never the forge's default
  branch; the owner's `--base <branch>` overrides the pin. `dispatch_phase.sh base` and
  `worktree_create.sh` decide it (`pr_base_for` in `_pr_base.sh`) and refuse a pin that is a tag, a
  commit or unknown (saying whether origin answered), or one the adapter cannot read; an issue whose
  worktree is no package worktree has none. Creating a package worktree's new owning branch always
  resolves a base, so it is never started from origin's default branch by omission (`--branch` is
  refused for a package worktree, since the adapter names its branches); with `--parent-issue` the pin is
  not read, the branch starts from the parent's branch as a sub-issue's always has, and `base=` records
  the parent's branch when it is found, the branch a sub-issue's draft pull request targets. The owning
  repository's new `feature/issue-N` starts from origin's copy of that branch, fetched at creation,
  with no upstream (the strict start path in `_wt_add_repo`): origin lacking it or not answering stops
  creation, also with `--allow-unverified-branch`, and the local copy is never used; sibling
  repositories start from their default branch as before. The `.worktree-repos` header records it as
  `base=` (every header field is read unanchored, so a reader skips the fields it does not know), and
  the distro the calling directory chose as `distro=` (the adapter's `session_distro`, asked first so
  a refusal comes before anything is made; nothing for a type without one; ADR-0024), which
  `worktree_enter.sh` compares with the calling directory's (another distro is refused, exit 3) and
  `ros2_colcon` reads from inside the worktree (`docs/manifest/design.md`, "The tool route"). For a
  branch this workspace did not start (an owning branch that already existed at creation, or a worktree
  made before the field, on resume) where it started cannot be known, so the pin is never recorded for
  it: the owner names the base with `--base`, and it is recorded after two checks
  (`wt_check_named_base`): origin has the branch (bounded), and the issue branch shares history with
  it. Without `--base`, or when a check fails or origin does not answer, nothing is recorded and the run
  refuses, saying which. The one exception is creation with `--parent-issue` (where `--base` is refused):
  an owning branch that already exists is accepted, no `base=` is recorded and a note says so, and
  `dispatch_phase.sh base --base <branch>` records one later. `run-issue` passes it to
  `gh_create_pr.sh --base`, diffs the pre-push review against `origin/<base>` (the `review-code`
  handoff from `dispatch_phase.sh`) and checks and merges it before that review
  (`check_branch_updates.sh --base`, `run-issue` step 8); `merge_pr.sh` reports an owning pull request whose base differs from it
  (report-only, like every package reason) and, at cleanup, fast-forwards the owning repository's own
  checkout from origin's base by name (never the branch's configured upstream) only when it is clean
  and on that base, fetching only otherwise.

**Target**

Status: `proposed`

Proposed: a project carries its records by choice, through two settings in its settings file
`.agent/projects.d/<name>` (not its registry entry, #332). Built in #332: the settings, their validation,
and the refusal to store any combination but the default, so until the records lookup (#393) lands only
(project, project) is honoured and `project_setting.sh check` flags a hand-written other one. Built by
#393: mechanisms 1 to 3 below, and honouring the other combinations.

- `location`: `project`, in the project repository, or `outside`, at `location_path`; when that is
  omitted, a provisional default from `project_records_default` in `_project_registry.sh` (a sibling
  `<clone>-records` of the clone, or a hosting directory holding both clones), chosen when #393 is built
  (owner, 2026-10-13: where the defaults should be is not settled).
- `tracking`: `untracked`; `project`, tracked in the project repository (the default when the location
  is in the project repository); or `repo`, tracked in a separate records repository the user names. A
  records repository must not be a workspace (owner, 2026-10-13): a fork of the workspace would carry
  other projects' records, and a pull request sent back would bring them past the merge gate's
  bookkeeping exemption. `project_records_check` refuses one by its remote URL, by a local-path or
  `file://` remote at the workspace checkout or one of its worktrees, and by its contents (the
  workspace's marker files, `.claude-plugin/plugin.json` naming the plugin and
  `.agent/user_tier_scripts.txt`), so a clone of a fork under any owner is caught offline. Untracked
  records under the workspace's ignored scratchpad are allowed.

| location | tracking | What it is |
|---|---|---|
| in the project repository | tracked in the project repository | Today. The records travel with the feature branch |
| outside | untracked | No footprint in the project; one machine |
| outside | tracked in a named repository | No footprint in the project; portable |
| in the project repository | untracked, through the clone's `.git/info/exclude` | Behaves like outside and untracked |

The settings validator refuses every other combination: `outside` with `tracking=project`, `project`
with `tracking=repo`, `location_path` without `outside`, and `outside` without `tracking`. Every default
is provisional and comes from `project_records_default`: (project, project) for a project whose file
says nothing, which is what every reader does today, and the zero-footprint proposal onboarding makes.
Three mechanisms would do it, each built by #393:

1. One lookup, "where are the records for this project and issue", fed by the settings file and used
   by every reader and writer. Built in part (issue 393, first pull request): `records_root` in
   `_resolve_work_plans_dir.sh`, with `records_dir` and `records_file` on it, is the one place that
   names the path, and `resolve_work_plans_dir`, `progress_append.sh`, `review_progress.sh` (`round`,
   `persist`), `dispatch_phase.sh` (the round count, the implement task, the exit contract,
   `--check-exit` and `next`, which is what a resumed session reads) and `worktree_create.sh
   --workflow` ask it. Its answer is still the issue checkout's top for every project; reading the
   settings file is the second pull request of issue 393. `merge_pr.sh` (848-995, 1280-1459: the gate's
   lookup and its `Merge` entry) reads the committed copy by its path inside the pull request's
   checkout, which only (location, tracking) = (project, project) records have; `cross_model_review.sh
   --work-plans-dir` feeds the lookup an override. The seven skills that cite the path follow it.
2. The merge gate's "same reviewed state" rule (`_bookkeeping.sh`, shared with `review_progress.sh
   sources`) reads the record from where it lives and checks the project commit the entry names, so the
   walk changes repository.
3. Untracked records are per machine and per clone. A second machine or a fresh clone starts with no
   timeline, and losing the directory loses the history. That is the cost of the combination.

One rule: when records exist in two places, the setting names the source of truth.

Project-wide records, which belong to no one issue (a research digest, #723; #728's runs), go to the
project's home repository; a record about one repository may go to that one instead, the caller's
choice. Built in #726: the home repository is the setting `home_repo`, the repository's folder name as
`adapter repos` lists it (never `owner/repo` or a URL, so no forge is assumed), set per instance under a
parent root and never on a `single_project` project, whose own checkout is its home. Unset, the root's
own checkout is the home when the root is a git repository and not a linked worktree. `records_home_root` in
`_resolve_work_plans_dir.sh` answers with the home repository's checkout: it finds the owning project
through `records_owner` and turns the name into a path through the main checkout's `adapter repos`,
called with `--from` the calling directory, so a root of several distros uses the calling directory's
checkout and from the root itself is refused, as the adapter refuses; called from any folder that belongs
to a parent root (its own folder, a folder under it, or its `worktrees=` folder), it goes to the default
instance with `--from` that instance's root, so every such call gets the same answer. Being the main
checkout's adapter, it sees a branch's change to an adapter (the settings it accepts included) only after
the merge. Every other miss is refused,
naming the setting: unset on a root that is not the top of a git repository or is a linked worktree (a
`single_project` root there is told to register its repository's main checkout), a name `repos` does not
list, a name listed twice, a path that is not the top of its own repository, a path that resolves outside
the root (a symbolic link), a linked worktree. It never falls back to the root or the inbox. The home checkout
of a `ros2_colcon` root lies under the root (`_rc_layer_dir`), so writing there needs no exception to "a
session works only under its root". The answer is the home repository's main checkout; how a caller
commits there (a branch and a pull request, never the default branch directly) is the caller's. The
records of one issue stay where `records_root` puts them.

Acceptance test for this Target: a colleague's project, by shape only: a single-repository web app
developed in a different style, with no GitHub issues or pull requests, and records where its developer
chooses. Both settings must be able to describe it. Because it has no pull requests it exercises the
lookup and the tracking and not the merge gate (mechanism 2), which a project with pull requests has to
exercise.

## Review loop and timeline

**Now**

Status: `decided`

An issue passes through eight phases in this order. `review-code` runs twice, once on the unpushed
branch and once on the pull request, and `address-findings` fixes what a review found between its runs.
The `/run-issue` skill (Claude Code only) walks the order with `dispatch_phase.sh`; Codex and `agy`
sessions walk the same order by hand, one `SKILL.md` at a time
(`.agent/knowledge/review_loop_lifecycle.md`; ADR-0013, ADR-0014).

| Phase | What it produces | What follows, and who decides |
|---|---|---|
| `review-issue` | An `## Issue Review` entry and a comment on the issue | Open `### Actions` boxes go to an `issue-actions` checkpoint; with none open the loop moves on to `plan-task` |
| `plan-task` | `plan.md`, committed on the feature branch, and a `## Plan Authored` entry | `review-plan` runs next, no decision |
| `review-plan` | A `## Plan Review` entry | The `plan` checkpoint follows every plan review, whatever its verdict: proceed, revise or stop |
| `implement` | Commits on the branch and an `## Implementation` entry; it never pushes | `review-code` on the branch runs next, no decision |
| `review-code` | `## Local Review (Pre-Push)` before the push, `## Local Review` after it | Pre-push: an approved verdict goes to the `publish` checkpoint; otherwise `address-findings` runs, and after 3 rounds (`MAX_ROUNDS`) of the current pull request without approval the `rounds` checkpoint is raised. Post-push: approved goes on to `triage-reviews`, otherwise `address-findings` |
| `publish` | The push and the pull request, whose body carries a `## Decision summary` heading | `publish` has just been answered; the host does the push (`run-issue/SKILL.md` step 7) |
| `triage-reviews` | An `## Integrated Review` entry: every review source combined into one list of findings with a verdict on each | Open findings go to the `findings` checkpoint, where merging past them is the owner's answer only; with none open, the `merge` checkpoint |
| `merge` | The merge by `merge_pr.sh`, its worktree removal and branch cleanup | The owner decides at the `merge` checkpoint. The gate in `merge_pr.sh` refuses a gap on a workspace PR; a merge that does not end merged, after the run recorded a merge entry, goes to `merge-refused`. A merge on an issue that stays open was an earlier part: with no pull request open, the `plan` checkpoint plans or implements the next one |

- **One entry per dispatched phase, in `progress.md`.** `.agent/work-plans/issue-<N>/progress.md` is the
  only place loop state lives: not the conversation, not a lock file. `publish` writes no entry, and
  `merge` writes one only when the gate finds a gap and does not refuse it (a relaxing flag, or a project
  pull request); a gate that passes records nothing (`merge_pr.sh`, Step 1.5; `run-issue/SKILL.md` step
  11). When no worktree on the pull request's branch can commit and push that entry (none open, a
  sibling repository's pull request in a package worktree, the main tree, an owning checkout that is not
  its repository's top folder, not on that branch or not equal to origin's copy of it (behind, ahead
  or diverged), or whose working-copy `progress.md` is not the committed one, a `progress.md` that
  is a symlink, no agent identity, the commit refused, the push refused, or timed out with origin's
  branch not shown to contain it), it is posted as a
  comment on the pull request instead (`_gate_record` in `merge_pr.sh`). The directory sits in the
  repository that owns the issue, on the issue's feature branch ([Worktrees](#worktrees), Records).
  Entries have a fixed vocabulary and header (`**Status**`, `**When**`, `**By**`, a correlation to an
  issue, a plan or a commit; ADR-0013), are written by `progress_append.sh`, checked by
  `_progress_entry.sh` and read by `progress_read.py`.
- **The next step is routed on the newest entry.** `dispatch_phase.sh next` routes on the newest entry
  and, as its one other input, the pull request state; it reads earlier entries for three things only:
  the count of completed pre-push reviews on the branch of the current pull request (`round_count`),
  whether a failed `Implementation` entry belongs to `address-findings` (`skill_for`), both from where
  the current pull request's work starts, and whether a `merge` answer stands with no new work after it.
  It makes no `gh` call and returns one action from a 28-row table plus row 3a (`dispatch_phase.sh`
  header). A partial or failed newest entry is always a `phase-failed` checkpoint, never a silent retry.
- **An issue can be delivered in several pull requests** (owner decision 2026-11-13, #459). Where a pull
  request starts is one rule in `pr_start.py`: after a `merge` answer, the first `## Plan Authored`, or
  `**Addressed**`-less `## Implementation` on the branch or on another pull request than the merged one
  (a fix on the merged one is none); a non-`merge` answer at `merge`, `findings` or `merge-refused`
  withdraws it, a `## Merge (...)` record does nothing, and a hand merge leaves none until the host
  records a `merge` answer. Rounds (`next`, `review_progress.sh round`) count from the newer of it and a
  `restart` (no boundary); `sources` cuts only at it. A landed merge ends the run; the next part is a
  fresh `/run-issue`, which asks the issue's state first (closed ends it; unreadable stops it), takes a
  merged pull request as an earlier part, and with none open gets the `plan` checkpoint (row 3a), where
  `proceed` is offered only for a plan unchanged since its review that names a part not yet delivered.
  `--pr merged` (row 1, `done`) is given only by hand. The last part's `Closes #N` closes the issue on
  the default branch; elsewhere the owner closes it; the loop never does (`run-issue/SKILL.md` step 13).
- **Each phase but `publish` and `merge` runs in a fresh sub-agent**, except that a repeat of a phase in
  the same drive may resume the earlier agent (`run-issue/SKILL.md` 4a), and a failed phase the owner
  hands to the host runs in the host (`mode=inline`, step 5). The host does the push and the merge
  itself (steps 7 and 11). `dispatch_phase.sh --issue <N> --skill <phase>` prints the
  handoff, and the host pastes it into a new Agent call, in this process only. The sub-agent fetches its
  own inputs with `gh` and never pushes (ADR-0014; `dispatch_phase.sh` exit contract). Reviewers outside
  Claude run in parallel and synchronously through `cross_model_review.sh` (ADR-0015).
- **Independent review: Gemini and Codex before the push, one cold read after it** (issue 452).
  `review-code` step 5e has the reviewers outside Claude read the branch before publishing. Automatic
  Copilot review is off on every repository (owner, 2026-11-23: the quota lasts a few days a month), and
  the loop makes no Copilot request (owner, 2026-11-30), so after a push nothing is waited for:
  `run-issue` step 9 dispatches `triage-reviews` at once on the sources that exist. Before every merge (at
  the `merge` checkpoint, and on a `findings` checkpoint answered `merge`), after the re-fetch for unread
  reviews, step 9a has one PR-mode `review-code` read the final diff with one cross-model reviewer
  (Codex, else Gemini) and no earlier findings, which records "cold read, cross-model only" on its
  `**Depth**` line. "Once" is read from that entry since the pull request's start
  (`review_progress.sh cold-read --pr <M>`, `pr_start.py`); nothing else is stored. The cold read's
  `## Local Review` routes as any PR-mode review: approved to `triage-reviews`, otherwise
  `address-findings`, the re-review, then triage. The host runs no full local pre-commit pass, before
  the push or before the merge (owner, 2026-12-04, issue 696: "This is the kind of test I don't want to
  have to wait on, especially if we run it nightly"); dispatched passes run the suites that test what
  they changed, and CI on `main` and the nightly check where it is switched on (the shell suites; its
  failures show in the sit-rep's background-check results) catch the rest after the merge.
- **The host checks the exit, not the sub-agent's word.** `dispatch_phase.sh --check-exit` compares the
  count of entries of the phase's type before and after, and returns `OK`, `PARTIAL`, `FAILED` or
  `MISSING`; anything but `OK` goes to the `phase-failed` checkpoint: retry or stop, or take over, which
  only the owner answers. What it
  checks is that an entry of the right type appeared, its `**Status**` and, for an `## Implementation`
  entry, its `**PR**` or `**Branch**` line. It does not check whether a review's findings are right; the
  merge gate reads the `**Verdict**` and the open boxes a reviewer wrote.
- **Nine checkpoint kinds stop the loop**: `issue-actions`, `plan`, `publish`, `rounds`,
  `findings`, `merge`, `merge-refused`, `phase-failed` and `unexpected`. Each answer is recorded as a
  `## Checkpoint` entry before the loop moves on: `**Decided-by**: owner` for his answer, or
  `**Decided-by**: host (<reason>)` when the host answers within the `/orchestrator` skill's checkpoint
  table, which keeps `merge`, `merge-refused`, `takeover` at `phase-failed` and `merge` at `findings`
  for the owner (owner decision 2026-10-15, #321; `run-issue/SKILL.md`, "No auto-chaining"). The owner
  answers what touches his goals; the host decides the rest and lists each decision for his veto, under
  the standing rules in `.agent/knowledge/host_standing_rules.md`. An answer outside a checkpoint's
  fixed vocabulary routes to `unexpected`. No phase advances on its own judgment, and a host answer
  never lets the host do a phase's work (`review_loop_lifecycle.md`).
- **A draft can be reviewed in a local window** (issue 545). A session that wants the owner's answer on
  a draft (an issue, a plan, a comment) may launch `review_viewer.py <draft>` as a background command.
  The owner selects passages and adds notes, adds one note on the whole draft, and records a decision:
  `approve`, `changes requested`, or `none (notes only)` when he closes without one. The window closing
  is the signal: the session then reads the notes file (`<draft>.notes.md` beside the draft, or the path
  `--notes` names), where each note quotes its passage from the file with its line range. A second round
  on the same notes path highlights the lines changed since the text the first round showed (a
  `.reviewed` snapshot beside the notes file) and carries no notes over; the earlier notes file is kept
  as `.prev`. Exit 2 means no window can open; the session then runs the same review in chat (the draft
  with line numbers) and writes the same notes format. The decision reaches the timeline only through
  the host's existing `## Checkpoint` entry; there is no new entry type (ADR-0013). No skill launches
  it yet.
- **One driver per issue.** There is no lock; a second driver or a hand edit shows only as an unexpected
  entry at the next check (ADR-0014).

**Target**

Status: `proposed`

- Proposed: the design says, for each claim in the loop, whether code verifies it or the
  agent reports it. Today the shape of an entry, the exit count and status, and the gate's conditions are
  verified in code, and the content of a review is reported.
- Proposed: a new session finds the records for its issue through the one lookup in the
  Target of [Worktrees](#worktrees), so the path is not written out in each reader.
- Proposed: a size bound on records. This issue's own `progress.md` is more than 800
  lines (2026-10-09), and every reader parses the whole file.

**Target (open)**

Status: `open`

What a review finding must contain, and how independent the reviewers are: C5 in
[Open questions](#open-questions).

## Merge gate

**Now**

Status: `decided`

- The owner decides every merge. The loop stops at the `merge` checkpoint, and the flags that relax the
  gate (`--report-only`, `--no-wait`, `--allow-pending-review`) are passed only on the owner's answer for
  that merge, never on the host's judgment (`run-issue/SKILL.md` step 11; see
  [Review loop and timeline](#review-loop-and-timeline)). `--force-unreviewed` is the fourth bypass; step
  11 mentions it only as the flag that records a `## Merge (unreviewed)` entry.
- `merge_pr.sh` checks two things before it merges. (a) The newest review entry (`## Local Review`,
  `## Integrated Review` or a legacy `## External Review`) is at the pull request's head, and is approved, or for an Integrated Review is
  complete with no open must-fix or cross-confirmed finding. (b) The pull request body or a comment has
  a `## Decision summary` heading (`merge_pr.sh`, Step 1.5).
- A review at an earlier commit still counts when only bookkeeping changed since: that issue's
  `.agent/work-plans/issue-N/` files and the roadmap. `_bookkeeping.sh` holds that one rule; the merge
  gate, the CI target and `review_progress.sh sources` all use it.
- Whether the script then waits for CI is each root's choice, its `ci_wait`: `wait`, the default, or
  `never` (issue 550). The workspace's value is the tracked `.agent/workspace_settings` of the main
  checkout, a project's the key `ci_wait` in its per-machine `.agent/projects.d/<name>` (a package pull
  request takes the value of the project its package worktree names; one with no such worktree waits),
  all read by one helper, `_ci_wait_setting.sh`; `ci_wait.sh` prints a root's value for the loop.
  Every run prints the value and its source, and a value that is not `wait` or `never` refuses the
  merge with exit 2 before anything is pushed. Under `wait` the script waits for CI on the reviewed
  head, not on whatever the head has moved to. Under `never` it reads no CI verdict and does not wait
  for CI, and CI holds the merge only where the hosting service itself requires the checks. The
  workspace is on `never` with no local pass before the merge (issue 696): a bad merge is caught after
  it, by its CI (`validate.yml`: every hook, and the adapter suites against the pinned manifest tool; the tool's own suite runs in its repository since #675), shown in the sit-rep's line
  for a failing CI run on the default branch, and by the nightly check where it is switched on (the
  shell suites), shown in the sit-rep's background-check results. That CI runs
  after the merge, on a push to `main`, daily, and when started by hand, never on a pull request, so
  `ci_wait=wait` no longer works for the workspace (no check registers on its pull requests, and the
  merge script waits 120 s and refuses) unless the pull-request trigger returns; a project that chooses
  `never`, without required checks, has only what its own CI checks after the merge, if it runs there.
  Either way a review check-run that is still running (Copilot's; with the automatic rule off,
  one a person requested by hand) holds the merge unless `--allow-pending-review` is passed; an absent
  or concluded one (a failure or quota notice included) holds nothing, and its conclusion is never
  read as CI. A review state that could not be read holds it too: the script refuses at the CI grace
  deadline rather than merge past a review it never saw. `--no-wait` skips the CI wait and that hold
  for one merge.
- The gate enforces by default on workspace pull requests: a gap refuses with exit 1 and no entry.
  Project and package pull requests are report-only: the gap is printed and recorded as a
  `## Merge (report-only)` entry and the merge goes ahead. For a package issue the gate reads the
  owning repository's pull request from the owning checkout's committed timeline at origin's branch
  head, and records there only when the working copy's `progress.md` is the committed one; a sibling repository's pull
  request reads none, and its record goes on that pull request ([Worktrees](#worktrees), Records). `--force-unreviewed` bypasses both conditions
  with a banner and a `## Merge (unreviewed)` entry. A merge that does not end merged after one of
  those entries goes to the `merge-refused` checkpoint.
- A skill worktree's pull request (`skill/<name>-<timestamp>`: `research`, `inspiration-tracker`,
  `onboard-project`) goes through `merge_pr.sh` too (owner's choice G1, issue 478). It has no issue, so
  it is report-only like a project pull request: condition (a) is read only from an issue's timeline
  and is always unmet, (b) is checked, CI is awaited as its root's `ci_wait` says, and the `## Merge (report-only)` record (or
  `## Merge (unreviewed)` with `--force-unreviewed`) goes on the pull request with the reason "skill
  pull request: no issue timeline"; nothing is committed on the skill branch. The roadmap step says it
  has no issue to mark done. The worktree removed is the one git reports on the pull request's head
  branch (`worktree_remove.sh --path`), never the newest of that skill's name (#374). A branch that is
  neither an issue branch nor a skill branch is refused. The pull request's repository must be the checkout's
  `origin`: a project checkout with no `origin` is refused early, and one whose `origin` is another
  repository finds no open pull request. When a project's home repository is another checkout than its
  root's (a root that is not a git repository, or a `home_repo` naming another), its `origin` is asked
  too (issue 728): a `research` or `inspiration-tracker` pull request found there is merged as a skill
  pull request and cleaned up in that checkout, with the project's `ci_wait`; any other pull request
  there is refused, naming `--repo`, which merges it as a package pull request as before; `--repo`
  naming the home repository still merges such a skill's pull request as the project's. A home lookup
  that refuses (a malformed settings file included), a home with no `origin`, or a home repository `gh`
  cannot ask stops the merge when the workspace or the root's repository has a pull request of that
  number open, since one of the same number in the home is then not ruled out: `--type workspace`
  merges the workspace's (it does not ask the home), and `--repo` names the one to merge. A project
  with no home at all (no `home_repo` and a root that cannot stand in) is not stopped. A malformed
  settings file with the pull request in the root's own repository stops with exit 2 instead, since
  that merge reads the file. When no repository has the pull request open, the refusal is shown in the
  not-found message.
- After the merge, the head branch is deleted on `origin` the same way for every pull request
  (`delete_remote_branch`): a branch already gone (GitHub's auto-delete) counts as deleted, and any
  other failure prints git's error naming the branch and ends with "cleanup incomplete"; it was
  silently ignored for workspace and project pull requests before issue 478. A pull request from a
  fork is the exception: its head branch is the fork's, so nothing on `origin` is deleted, and no
  local worktree or branch of the same name is removed.
- The gate's calls to origin (its fetch, the CI-target fetch, the record push) are time-limited
  (`wt_bounded_git`: `WT_FETCH_TIMEOUT`, default 60 s, no terminal prompt), so an SSH passphrase or
  host-key prompt with no agent fails at the limit instead of prompting. The gate then judges from the
  commits already present locally: a head that is not there is a reason, never a pass.
- The record is committed and pushed only from a checkout that is its repository's top folder, has the
  pull request's branch checked out and, for a package pull request, has its HEAD equal to origin's
  copy of it (so the record push never carries unpushed commits) and a working-copy `progress.md` that
  is the committed one (or absent from both the commit and the working copy; the gate itself reads
  only the committed copy, so an uncommitted approval never passes), and only when `progress.md` and its folders are a regular
  file and folders (a symlink is left as found); otherwise it goes on the pull request with the reason
  and the checkout is left as found. A workspace or project pull request's worktree is not checked for
  either. When a hook refuses the commit or origin
  refuses the push, `progress.md` is put back as it was first. A push that times out is settled by a
  bounded fetch of the branch: when origin's branch contains the record commit (its tip, or an ancestor
  of it after a push on top) it is kept; otherwise, whether origin answers without it or cannot be
  asked, it is undone and the record goes on the pull request, at worst as a second copy, never only in
  a local commit. If that comment cannot be posted either, the script says the record could not be
  written anywhere and goes on to the merge. A package pull request's duplicate check compares with the
  newest record across its timeline and the pull request's comments, by the entries' own `**When**`; a
  tie or an unreadable time records again rather than skip. With no timeline read, the newest record
  comment of either type is compared, and only a record of the same type with the same conditions
  is a duplicate. A comment is a record only when its first line is exactly one of the two headings
  (an empty or null body is not one; comments that cannot be read are said, and the record is
  written), and its values are compared with trailing blanks and a carriage return trimmed.
- The gate is local only. A Merge click on GitHub bypasses it, and the server-side complement, a required
  status check, is not built; building it changes CI and branch protection, which is Ask First
  (`merge_pr.sh`, Step 1.5 comment; [Rules](#rules)).

## Identity

**Now**

Status: `decided`

- An agent signs its work with a framework identity: a name, an email of the form
  `<local>+<framework>@<domain>`, a model name and a framework key. No address is stored: `<local>@<domain>`
  is the checkout's configured `git config user.email` (a clone value wins over the global one) with any
  `+suffix` removed, derived by `.agent/scripts/identity_base.py` for the scripts and the hook alike, and
  an unset or malformed git email fails with the fix. The table of frameworks and suffixes is
  `.agent/scripts/framework_config.sh`; the strategy and the reasons are in
  [`.agent/AI_IDENTITY_STRATEGY.md`](../.agent/AI_IDENTITY_STRATEGY.md). The identity is on the commit
  and, through `AGENT_NAME` and `AGENT_MODEL`, in the signature on GitHub text.
- On an agent that runs on the host, the identity is ephemeral: `set_git_identity_env.sh` is sourced
  into the session, sets the `GIT_AUTHOR_*` and `GIT_COMMITTER_*` variables and the `AGENT_*` variables,
  and leaves `.git/config` alone, so the owner commits as himself afterwards. Shell state does not
  carry between tool calls, so it is sourced in the same call as the command that needs it.
- Three things refuse to run without an identity or with a wrong one: the `check-commit-identity` hook
  (accepted emails are derived from the configured git email: the base or `<local>+<anything>@<domain>`), `dispatch_phase.sh` (exit 2
  when `AGENT_NAME` or `AGENT_EMAIL` is unset, with no fallback to the owner's git config) and
  `progress_append.sh` (fails loudly when unset). `gh_create_pr.sh` and `gh_create_issue.sh` exit 2
  for an unsigned body ([Rules](#rules)).
- The work is kept tool-neutral (principle "Use the main tool fully; keep the work tool-neutral"):
  plans, reviews and progress are plain files any tool reads. What needs Claude Code is the
  `/run-issue` and `/start-task` skills (their descriptions say so), the user tier in `~/.claude`
  ([Sessions and roots](#sessions-and-roots)) and the Agent tool that dispatches phases. Without it, a
  Codex or `agy` session walks the same phases by hand, one `SKILL.md` at a time
  ([Review loop and timeline](#review-loop-and-timeline)). Claude Code and Copilot have an adapter
  file listed in `AGENTS.md`; Codex and `agy` read `AGENTS.md` directly, and the differences between
  CLIs are in `.agent/knowledge/agent_cli_compatibility.md` (#661).

## Instruction layers

**Now**

Status: `decided`

This file describes the four layers an agent's instructions load in, and gives the first a budget.

1. Always loaded. For Claude Code that is `CLAUDE.md`, which imports `AGENTS.md` with `@AGENTS.md`;
   `AGENTS.md` is 10,853 bytes and 200 lines, `CLAUDE.md` 46 lines (`wc`, 2026-12-07; `AGENTS.md` was
   33,047 bytes and 448 lines before #259 moved its reference material out). A session under a
   registered project root gets nine pinned `AGENTS.md` sections instead, rendered by the
   `SessionStart` hook ([Sessions and roots](#sessions-and-roots)).
2. Path-scoped. Rules that load only when the agent works on matching files. The workspace has none
   (`.claude/` holds `hooks`, `settings.json` and `skills`).
3. Skill. A `SKILL.md` loads when its skill is invoked (24 skills in `.claude/skills/`).
4. On demand. Files an agent opens because a pointer sent it there: this file, the ADRs, the
   knowledge files. This file is not always loaded.

The always-loaded layer has a budget, so that every added rule has to displace or justify itself:
`AGENTS.md` stays at most 200 lines, and says so in its References section. It holds rules and
pointers; reference material lives behind the pointers, in `.agent/knowledge/` (the script reference,
GitHub CLI patterns, the git-bug-first pattern, build and test configuration) and
`.agent/WORKTREE_GUIDE.md` (the worktree commands and entry). The `agents-md-line-budget` pre-commit
hook (`check_agents_md_budget.sh`) fails a commit that takes the file past 200 lines; it runs only
when `AGENTS.md`, the script or `.pre-commit-config.yaml` is staged, and `make lint` runs it again in
CI. The number follows the vendor guidance for Claude Code, a target of under 200 lines per instruction
file, as recorded in the prior-art notes (`prior-art-comparison-2026-10-08/summary.md` item 5;
`prior-art-alignment-agent-frameworks.md`, Claude Code entry). The host set it on 2026-11-02 (#259),
closing OQ-4, for the owner's confirmation at the merge. `CLAUDE.md` and the other adapter files have
no budget of their own.

## Background checks

**Now**

Status: `decided`

The owner asked for one unattended job that runs every background check, where a new check is one
script, whose results the sit-rep reads, for the workspace and for projects of many repos (#644,
2026-12-02). Where the settings and the result store live were the host's choices (#644 Checkpoint
2026-12-02 08:46), following where this file already keeps per-machine paths, and the result file's
shape is the reviewed plan's; both are listed for the owner's veto. #644 was built in four pull
requests: part (a) the runner below, part (b) the first check, done-and-never-closed, part (c) the
sit-rep's read of the results, and part (d) the nightly timer.

- The runner is `.agent/scripts/background_checks.sh` (`run`, `mark-wrong`). It reads the machine's
  settings and registry from the main checkout and runs nothing for a root that has not switched
  checks on. The workspace is a root, `_workspace` in the store, switched on by `background_checks` in
  `.agent/settings.local`; each registered project that is not a parent root is switched on by
  `background_checks` in its settings file `.agent/projects.d/<name>` (`_project_registry.sh`
  checks each name). A parent root is never run; its instances are. A project whose settings file is
  malformed is left out of the run with a line on stderr (the script's header).
- Settings in `.agent/settings.local` (documented in `.agent/settings.local.example`): `background_results`,
  the result store, required; `background_model` and `background_model_url`, which the runner passes
  to a check and probes (`/api/tags`) for a check that needs the model; `background_run_limit`, the
  whole run's deadline (7200 s by default); `background_card_command`, the card probe (busy above
  20%; `none` runs no probe and takes the card as not busy). Nothing is written into a project repo.
- A root's repos: the workspace's main checkout, or the project's adapter's existing `repos` verb, so
  no verb is added (ADR-0011). For `ros2_colcon` that verb lists the package repos under each layer's
  `src/`, not a repository at the project root or the manifest's, so an item done only there is not
  seen; the gap is named, and no verb is added for it inside #644. When the
  verb fails, each check of the root is recorded `skipped: no repo list (<message>)`.
- A check is an executable `.agent/background_checks/<name>` with a `describe` (needs, timeout,
  summary, whether it takes `mark-wrong`), a `run` given the root, its repo list, an output directory,
  a state directory kept between runs, the model settings and `BG_DEADLINE` (the epoch second the
  runner will cut it, so it can stop in time and keep its findings), and an optional `mark-wrong <id>`.
  Exit 0 is ran (also with nothing found), 75 skipped with a reason, anything else failed. A finding's
  fields are checked (each evidence entry an object of string `repo`, `ref` and `note`; `first_seen` a
  real `YYYY-MM-DD` date), and one that breaks them fails the check. The contract is in
  [`.agent/knowledge/background_checks.md`](../.agent/knowledge/background_checks.md).
- Each check is recorded `ran`, `skipped` or `failed` with a reason; skipped is never read as "nothing
  found". The runner skips a check before it starts when less than 60 seconds of the run would be left
  for it, when no model is set or the model is not installed, when the card is busy, or, for a check that
  needs the model, when the card probe fails (nonzero exit, such as no driver or no `nvidia-smi`, or
  no number; the probe's first line is the reason, and a card-only check still runs); it cuts a
  check at its own timeout or at the run's deadline, whichever comes first, and bounds the `repos`
  verb, `describe`, the probes and the snapshots by the time left too, so the run ends by its
  deadline. One failing check never stops the rest, a lock keeps two runs apart, and what a check
  leaves running is stopped when it exits; HUP, INT or TERM stops it at once and writes the root in progress.
- The result file is `<background_results>/<root>/results.json`, `schema: 1`, with the run's start
  and end and, per check, its status, reason, start, seconds, findings, counts and measure. It is
  written under a temporary name and renamed after the root's last check, so a reader never sees half
  a file and a run killed partway leaves the previous one, whose date shows it is old. A check removed
  from the settings drops out at the next run, and a root with no check left switched on loses its file
  at the next whole run (its state directory stays), so no finding outlives the check that made it.
- Read-only: a check never writes to a repo or a forge. The runner's backstop compares, for each repo
  by path, `HEAD`, the index, the working-tree status, the content of modified tracked files and the
  checked-out branch's ref before the check's `describe` and after its run (both snapshots bounded
  and counted inside the check's time), and records a difference as `failed: changed
  during check <repo>; if another process (a pull, a merge) made the change, a re-run clears it`,
  naming no cause and not retried. Other refs are not compared,
  since a fetch or another session moves them, nor is an edit to an untracked file already there.
- The first check, `done_not_closed` (part (b)), reads a root's open issues and roadmap notes through
  an item reader (GitHub issues, only from repos the signed-in account can push to, and the roadmap at
  its default branch; a local-file reader needs no change outside the reader), finds evidence through
  git alone across every repo of the root (adding the root's own repository as `_root` when the repo
  list lacks it, outside the backstop's comparison), and asks the local model for a verdict. Only
  "done" and "partly done" with a citation verified in code become findings. Every process its model's
  tools can cause goes through one wrapper that allows only read-only git commands with model values
  in fixed positions; each item's time is bounded, so it stops starting items in time to keep the
  night's findings. Its judgements stay in its state directory, so an unchanged item is not judged
  again; it takes `mark-wrong` and counts findings shown, marked wrong and closed afterwards. The
  detail is in `.agent/knowledge/background_checks.md`.
- The second check, `test_suite` (#693), answers the owner's wish to stop depending on GitHub CI
  before a merge: "replace (or not depend on) CI running on github with CI running on this machine on
  a schedule so merges can occure without waiting on CI. This would go for the workspace and
  projects." It runs a root's own tests (the workspace's: `run_script_tests.sh` with a fixed job
  count; a project's: the command its `test_suite_command` setting names, a script inside the project
  that owns its toolchain and containers) against a branch's tip (the default branch, or a project's
  `test_suite_branch`), cloned anonymously from the repository's public address
  (`https://github.com/<owner>/<repo>.git`: a project's `test_suite_repo`, else from the root repo's
  origin through `extract_gh_slug`; an origin with no such address is skipped with the reason) into
  the check's state directory, never in
  or from the main checkout, so the read-only contract holds and no login is needed. The clone runs in
  the same clean environment as the tests, so no token, askpass or `.netrc` reaches it, and is
  bounded; a clone that fails (a private repository included) or a copy that could not be made fails
  the check with its reason before any test runs. The copy has no template hooks, its origin is the
  public URL and pushes nowhere, and the command runs with a clean environment whose home and config
  directories are inside that state, with no token variable or `SSH_AUTH_SOCK`, so a suite does not
  find the real checkout, `~/.claude` or `~/.config` through its environment. A project's command also
  gets `XDG_RUNTIME_DIR` (its container tool needs it), and that directory holds the user's session
  sockets (ssh and gpg agents, the keyring, the session bus): it runs with the trust of the project's
  script run by hand. The same user can reach any of these by path, so the environment is not a
  security boundary: isolation by environment, not a sandbox. A project's command gets `--out`,
  `--deadline` (before the check's own cut) and `--jobs`, and answers with an exit code (pass; tests
  failed or flaky; the branch's setup or build failed, a finding too; the run failed outside the
  branch; its own deadline) and a `summary.json` of per-distro results. A failure is one finding keyed
  by the commit (and, for a project, its member repos' commits); a pass clears it; a failed run
  names each distro's result. What it leaves running is stopped and the copy removed before it exits;
  a project's script removes its own containers, which the check cannot see. A check may ask the
  runner for a longer grace after TERM (at most 90 seconds, the stop still inside the nightly unit's
  limit). GitHub CI is left as it is.
- Nothing fetches: neither the checks nor the runner update the main checkout's refs (#700 removed
  the runner's nightly fetch, which failed on a key that needs its passphrase), so `done_not_closed`
  reads each default branch as of the main checkout's last fetch or pull.
- The sit-rep reads its root's result file through `.agent/scripts/sitrep_background.sh` (part (c)),
  which only reads. It reads only the checks switched on now and nothing for a root with none on or a
  parent root; it shows under Problems each finding of a check that ran (new ones first and never cut,
  older ones up to 20), a failed or skipped check with its reason (its findings not shown), a check not
  yet run, a run (or one check's own run) more than 48 hours old, a file it cannot read (never as "no
  findings"), and the three counts of the measure; the next step of a path notes a finding on an issue
  its line names. Finding text is cleaned and quoted as data. A finding's `mark-wrong` command is
  printed as an offer, built from the file's exact id and fingerprint, never run.
- The nightly run is a systemd user service and timer, `agent-workspace-background-checks.service`
  and `.timer`, one pair per machine (the main checkout's runner covers the workspace and every
  registered project), written by `.agent/scripts/background_checks_timer.sh install` (part (d)) into
  the user's unit directory: machine-local, never tracked. `install` writes and reloads but neither
  enables nor starts; the job stays off until `install --enable`, and `remove` disables, deletes and
  reloads, refusing when the user manager does not answer. The timer fires at 02:30 (`--time`) with `Persistent=true`, so a missed night runs when
  the machine is next on. The service records the installer's cleaned `PATH`, has no `After=` (a user
  unit cannot order after the model server's system unit; a model not up gives `skipped` model checks)
  and uses `KillMode=mixed`, so systemd's TERM reaches the runner alone, which records the running
  check. `TimeoutStartSec` is `background_run_limit` plus 600, so the runner ends by its own deadline
  first; `TimeoutStopSec=240` covers the runner's longest stop, three 30-second graces and the second
  snapshot retaken after a signal, capped at 60 seconds (150 s), or the card probe and its kill then the
  retake (150 s), since no probe or check starts after a signal; a test holds them together. A
  stop during `adapter repos` (bounded at 600 s) alone can outlast it: systemd's KILL then ends the
  runner and the previous result file stays. `status` reads the units, the time limits against the
  settings, the lingering setting and the timer's state, and writes nothing.

## Research and inspiration

**Now**

Status: `decided`

Two skills look at work outside the workspace and keep what they find in digests that agents read
later.

- **One set of skills for every root** (issue 728). `research` and `inspiration-tracker` both run in
  a workspace session and in a project session, and each writes to its own root's places: public
  entries to the workspace repository, or to the project's home repository; private entries to the
  root's private folder (below). Each uses a skill worktree of that repository, no issue needed:
  `--skill <name> --type workspace`, or `--type project` for a project, whose worktree is of its home
  repository ([Worktrees](#worktrees)). A project with no home repository (the lookup refuses, naming
  `home_repo`) gets no public write.
- `research` surveys a topic and adds an entry to a digest. The workspace digest is
  `.agent/knowledge/research_digest.md`; a project's is `.agents/workspace-context/research_digest.md`
  in the project's home repository. When the home lookup refuses, the entry is shown and goes to the
  inbox instead, and the owner is told the setting. A project session writes to its project's digest by
  default (`.claude/skills/research/SKILL.md`, Scope and Project digest).
- `inspiration-tracker` follows external git repositories listed in the root's registry,
  `inspiration_registry.yml`, with one digest per repository kept beside it: in
  `.agent/knowledge/` for the workspace, in `.agents/workspace-context/` of the home repository for a
  project (decided by the run's host on issue 728, open to the owner's veto). A repository sharing the
  root's layout (a fork) is compared file by file; any other is surveyed
  (`.claude/skills/inspiration-tracker/SKILL.md`).
- **The owner gets summaries.** Agents read the digests. A run the owner starts, of either skill, ends
  with a summary for him, and he gets one whenever he asks: what is new and what it means for the
  root's work, not a list of sources. A summary that draws on a private item stays in the conversation
  or the private folder and is never committed or put in a pull request, an issue or a comment.
- What both skills commit is public in the repository it is committed to. Private items go to the
  root's private folder instead (below), which is in no repository of the workspace or a project.
- **A private folder per root.** Research and inspiration items can be private; the owner decides
  which. Each root has its own private folder, named by a per-machine setting, `private_folder`: the
  workspace's in `.agent/settings.local`, a project's in its `.agent/projects.d/<name>`, a parent
  root's on its line in `.agent/projects.local` (it has no settings file). Unset, the
  folder is `~/.local/share/agent_workspace/private/<root name>/`, outside the workspace's and every
  project's repositories, so no `git add` there can pick it up and a fresh clone keeps it. The private
  folder may be a git repository of its own, a private one for example. The folder lookup refuses a
  folder inside the workspace's or a registered project's repository (a worktree of it included), a
  folder holding such a checkout, a folder another root uses, and a symbolic link in the folder that
  leads into such a checkout or to a folder holding one; the setting or the link then has to change. Pointing the setting at a synced
  folder is the owner's choice. `private_folder.sh` holds the path and list logic
  (`.agent/knowledge/private_research.md`).
  - The list of private sources and topics lives in the private folder itself, not in the public
    tracker list, so even who or what is tracked privately stays private. A source or topic on that
    list stays private without asking again; a new item on no list is asked about once and the
    answer recorded, a public one too (a `public` entry), and with no one to ask it is private.
- **Private stays private unless the owner says otherwise.** Private material is read only when a task
  asks for it: no skill or agent loads the private folder by default (brainstorm, for one, does not). A
  public write that draws on a private item (a roadmap line, an issue, a comment, a commit) is shown to
  the owner first, naming the private item it uses, and made only on his yes for that text. A private
  source is never named in public text: the `check-private-sources` hook refuses a workspace commit,
  `gh_create_pr.sh` a pull request and `gh_create_issue.sh` an issue, that names a source on any
  root's list on this machine (`check_private_sources.sh`). No hook runs in a project's repository:
  there `research` and `inspiration-tracker` run `check_private_sources.sh` themselves on the files
  they stage and, with `--text`, on the commit message, and commit nothing on a finding (issue 728).
  Topics, and every other commit in a project's repository, rely on the rule alone.
- The sit-rep reads the workspace digest's entry dates to say when research is due (`sitrep_root.sh`);
  it does not read a project's digest in its home repository yet.

**Target**

Status: `decided, not built`

The owner decided this on #723 (2026-12-08); the reasons are in that issue's comments.

- **A project's other repositories.** A public entry about one of a project's repositories may go to
  that repository instead of the home repository. Not built: today every public entry of a project goes
  to its home repository (Now, above).

  A project's home repository is its `home_repo` setting, the repository's folder name as `adapter
  repos` lists it, or, unset, the root's own checkout when the root is a git repository and
  not a linked worktree; `records_home_root` resolves it (#726, see [Worktrees](#worktrees), Target).
- **Public text about others' work is diplomatic.** It describes what their work does and what can be
  learned from it, never competition or criticism (#378 carries this for the tracker's public digests).
- **Sources beyond git repositories.** A tracked source is a git repository, an account on a forge
  (followed to catch new repositories as well as changes to known ones), or a website. A website has
  no history to compare against, so each visit leaves a dated summary of what it shows, kept in the
  private folder for a private source; no page text is stored. Whether a source is public or private
  is decided per source, as above.
- **New sources are suggested, never added unasked.** A run may look for sources related to the root's
  work and lists each one it finds as a suggestion; nothing joins a tracked list without the owner's
  yes.

## Decision register

**Now**

Status: `decided`

Purpose: tell a reader which ADR still governs, so nobody follows a superseded or drifted one. One row
per ADR in `docs/decisions/` (24), in order. The ADRs are history and none is edited here (owner
decision 2026-10-09, C1-c); this table is the only place the standing below is recorded.

Standing takes one of four values. `in force`: the ADR's Status line says Accepted and nothing found
contradicts it; the cell may carry an owner-decided note on a detail that differs here without
contradicting the decision. `superseded`: a later ADR replaced it, as its Status line says. `superseded in
practice`: the ADR is Accepted but the code does something else, stated in the cell. `Provisional`: the
ADR's own Status line. Re-examined is `yes <date>` when the ADR was checked against the code, while
this document was rewritten or since by `/audit-workspace`, and `not yet` when it was not; the date is
the checked-date. The audit does not edit this table: its report lists the cells to change, and a small
pull request applies them, with its own change-log row. A section link of `#decision-register` means
no section of this file carries that ADR.

| ADR | Decision | Standing | Section | Re-examined |
|---|---|---|---|---|
| [0001](decisions/0001-adopt-architecture-decision-records.md) | Record decisions as short dated ADRs in `docs/decisions/`; accepted ADRs are history, superseded rather than edited, beyond what ADR-0008 permits. Its trigger is scoped by ADR-0017 | in force | [Decision register](#decision-register) | yes 2026-12-07 |
| [0002](decisions/0002-worktree-isolation-over-branch-switching.md) | All feature work happens in git worktrees, not by switching branches; the worktree scripts take `--type workspace\|project` | superseded in practice: project worktrees live under the registered root's own `worktrees/` (or `worktrees=`); the `worktrees/project/<repo>/` fallback is gone (#265 part 4), so only a registered project has worktrees; `--type` is derived from the cwd when omitted | [Worktrees](#worktrees) | yes 2026-12-07 |
| [0003](decisions/0003-workspace-infrastructure-is-project-agnostic.md) | The workspace stays project-agnostic for a single-repo project | superseded by ADR-0011, which carries the doctrine forward | [Registry and adapters](#registry-and-adapters) | yes 2026-12-07 |
| [0004](decisions/0004-enforcement-hierarchy-for-agent-compliance.md) | A rule that matters is enforced at more than one layer; instruction files alone are not enough; the merge script waits for CI only for a root whose `ci_wait` is `wait`, and the workspace's CI runs after the merge and on a schedule (note, 2026-12) | in force | [Rules](#rules) | yes 2026-12-07 |
| [0005](decisions/0005-layered-enforcement-strategy.md) | CI is the enforcement layer, pre-commit hooks the local mirror, framework hooks the early feedback; new rules go CI-first; whether a merge waits for CI is each root's choice, and the workspace's CI runs after the merge and on a schedule (note, 2026-12) | in force | [Rules](#rules) | yes 2026-12-07 |
| [0006](decisions/0006-adopt-agents-md-as-shared-instruction-file.md) | `AGENTS.md` holds the shared rules and each framework gets a thin adapter file; the Gemini CLI adapter was retired in #661, and Codex and `agy` read `AGENTS.md` directly (note, 2026-12) | in force | [Instruction layers](#instruction-layers) | yes 2026-12-07 |
| [0007](decisions/0007-retain-make-with-dependency-tracking.md) | Keep Make as the task runner, with stamp files for setup dependencies | in force (its "key behaviours" list describes the ROS fork's bootstrap/manifest/layer chain; here the stamps are setup-dev, then git-bug and repos-manifest (no project stamp since #295), and make test does not depend on build) | [Decision register](#decision-register) | yes 2026-12-07 |
| [0008](decisions/0008-permit-cross-reference-addendums-in-adrs.md) | An accepted ADR may gain a status note, a references list or link and typo fixes; anything else needs a superseding ADR | in force | [Documentation layers](#documentation-layers) | yes 2026-12-07 |
| [0009](decisions/0009-python-package-management-policy.md) | Python tools go in the workspace `.venv` (from `requirements.txt`) or in pipx; PEP 668 is the guardrail; repos-manifest is installed into the `.venv` by `make install-repos-manifest` at the version pinned in `.agent/repos-manifest.version`, from PyPI, and is not listed in `requirements.txt`; `REPOS_MANIFEST_SRC=<path>` installs an editable checkout instead (note, 2026-12) | in force | [Registry and adapters](#registry-and-adapters) | yes 2026-12-07 |
| [0010](decisions/0010-git-bug-is-optional.md) | git-bug is installed by default and `skip-git-bug` opts out; scripts work without it | in force | [Decision register](#decision-register) | yes 2026-12-07 |
| [0011](decisions/0011-project-type-adapter-contract.md) | Behaviour that differs per project shape sits behind a fixed adapter contract per project type; workflow scripts never branch on the type | superseded in practice: the dispatcher takes `--project`, which selects a registered project by name; without it, `--from <dir>`, else the cwd, inside a registered root or its `worktrees=` folder; nothing else names a project (the legacy `project/` and `project_config.sh` step went in #265 part 4); a project's commands come from its settings file alone, except a `ros2_colcon` project's build and test, which come from colcon (its `unused_settings` refuses `build` and `test`); `register_project.sh` still chooses a type by detection, a known gap recorded in [Registry and adapters](#registry-and-adapters); its Status notes 14 verbs (ADR-0012, ADR-0019 and ADR-0024) | [Registry and adapters](#registry-and-adapters) | yes 2026-12-07 |
| [0012](decisions/0012-worktree-composition-is-an-adapter-concern.md) | Worktree composition is an adapter concern: the `worktree_repos` and `worktree_env` verbs | in force | [Registry and adapters](#registry-and-adapters) | yes 2026-12-07 |
| [0013](decisions/0013-progress-md-entry-type-vocabulary.md) | `progress.md` has a fixed entry vocabulary and header, with a correlation key per entry type | superseded in practice: its writer table says `address-findings` and "any future implement skill" write `## Implementation`; there is no implement skill, and the dispatched implement pass writes it | [Review loop and timeline](#review-loop-and-timeline) | yes 2026-12-07 |
| [0014](decisions/0014-in-process-phase-handoff.md) | Each phase runs in a fresh in-process sub-agent through `dispatch_phase.sh`, and the host checks the exit instead of trusting the sub-agent | superseded in practice: its Decision calls `implement` the inline pass; since #314 `implement` is dispatched like every other phase and only a `takeover` answer runs a phase inline | [Review loop and timeline](#review-loop-and-timeline) | yes 2026-12-07 |
| [0015](decisions/0015-parallel-sync-is-the-only-review-dispatch-mode.md) | Cross-model reviewers run in parallel and synchronously; there is no tmux mode | in force | [Review loop and timeline](#review-loop-and-timeline) | yes 2026-12-07 |
| [0016](decisions/0016-session-roots-and-the-user-tier.md) | The workspace and each project are separate session roots, and a user tier carries the workspace layer to project sessions. Decision 3 is superseded for skills by ADR-0018; decision 5 (registration is a workspace script) by ADR-0021 | in force | [Sessions and roots](#sessions-and-roots) | yes 2026-12-07 |
| [0017](decisions/0017-design-document-is-the-current-picture.md) | This file is the current picture and the authority; an ADR is written only when two parts could otherwise choose incompatibly; scoped by ADR-0022 | in force | [The design](#the-design) | yes 2026-12-07 |
| [0018](decisions/0018-plugin-based-skill-delivery.md) | Workspace skills reach project sessions through the `agent-workspace` Claude Code plugin, not `~/.claude/skills/` symlinks. Decisions 3 and 4 (enabled at local scope per registered root; the exception to ADR-0016 decision 2) and decision 6's paragraph on how `run-issue` decides the prefix (`skill_prefix.sh` refusing and `run-issue` stopping) are superseded by ADR-0020 | in force | [Sessions and roots](#sessions-and-roots) | yes 2026-12-07 |
| [0019](decisions/0019-repo-pin-verb.md) | The `repo_pin` adapter verb: the ref a repository is pinned at and whether it is a branch, tag, commit or unknown, so a base never comes from the forge's default branch | in force | [Registry and adapters](#registry-and-adapters) | yes 2026-12-07 |
| [0020](decisions/0020-plugin-enabled-once-at-user-scope.md) | The plugin is enabled once, at user scope; nothing is written into a project checkout; the workspace checkout's tracked settings set it to false, and a session in a subdirectory of the checkout lists each shipped skill under both names (accepted, 2026-11-12). Decision 6's refusal of a subdirectory of a root in no git repository is superseded by ADR-0023 | in force | [Sessions and roots](#sessions-and-roots) | yes 2026-12-07 |
| [0021](decisions/0021-a-project-session-may-register-its-own-folder.md) | A session started in a folder that is not registered may write that folder's own registry line and settings file through one guarded script, `register_session_root.sh`, and nothing else in the workspace; the script is not promoted, so each call asks for permission; registration from the workspace keeps working; the script also takes the manifest setup options (#503, #615, #625) (note, 2026-12) | in force | [Sessions and roots](#sessions-and-roots) | yes 2026-12-07 |
| [0022](decisions/0022-a-part-owns-its-inside.md) | A part of a root may carry its own goals, design and roadmap; the root's design describes it only by what crosses its boundary and points at the part's design, the one current picture of that part; no limit on levels in the rule, one followed by the sit-rep's checker; scopes ADR-0017 | in force | [Documentation layers](#documentation-layers) | yes 2026-12-07 |
| [0023](decisions/0023-a-session-may-start-in-a-subdirectory-of-a-root-outside-git.md) | A session may start in `<root>/<x>/` of a root in no git repository when neither the root nor a directory between it and the session's has a `.claude` or a `.mcp.json`, and not in a dot-directory of the root; `session_root.sh` then prints `subdir=<x>`, a directory, not a distro; memory, history and approvals are per start directory; supersedes ADR-0020 decision 6's second refusal only | in force | [Sessions and roots](#sessions-and-roots) | yes 2026-12-07 |
| [0024](decisions/0024-session-distro-verb.md) | The `session_distro` adapter verb: the distro the calling directory chooses, asked by `worktree_create.sh` before it makes a package worktree and recorded as `distro=` in its header, which `ros2_colcon` reads from inside the worktree | in force | [Registry and adapters](#registry-and-adapters) | yes 2026-12-07 |

Plan-level decisions that never got an ADR: none are listed. The plan for this rewrite names none that
is not already stated in a section above with its issue.

**For the owner, one at a time (C1-c).** Four ADRs are `superseded in practice` (0002, 0011, 0013,
0014). Each is a candidate for a superseding ADR, and each supersession is the owner's call, made one
ADR at a time; none is made here.

## Open questions

**Now**

Status: `open`

Questions this file raised and nobody has answered. An `open` block elsewhere in the file points here
or to an issue. Each row says who decides and what the answer changes. Wire-in questions about
ADR pointers and the roadmap belong to the pull request that does that wiring, not to this table.

| ID | Question | Who decides | What it changes |
|---|---|---|---|
| OQ-1 | Where does a project record its own mapping of the seven documentation roles? Answered for three roles by #551: goals, design and direction are settings in the project's settings file (Now of [Documentation layers](#documentation-layers)). Still open: the other four roles (how it works, principles, decisions, measures), which have no setting | Owner | The Target of [Documentation layers](#documentation-layers); nothing built depends on the other four yet |
| OQ-2 | ADR-0016 stayed Provisional until the `/run-issue` acceptance run from a project root, and its promotion condition names #317, which closed on 2026-09-23. Where is the acceptance run tracked, and who runs it? Answered by #423: the run was tracked in the roadmap's Direction section, and the owner ran it, through `/orchestrator` and `/run-issue` in a session started at the registered project's root, answering the merge checkpoint himself; it passed on 2026-11-09 and ADR-0016 is Accepted | Owner | The [Sessions and roots](#sessions-and-roots) Now block is `decided`; the Registry inventory can now be read to settle #295 |
| C4 | How does one project live on two machines? How are mixed-flavour projects (#310) described? Answered by #332: a project is registered by `register_project.sh` from the workspace (or, since #466, by `register_session_root.sh` from a session in its own folder) and onboarded at its root, and a line written by hand is adopted by the same script; unregistering removes the registry line and the settings file, and leaves the project, its plans, timelines and memory, and the user tier (the plugin is at user scope since #446) alone | Owner | The Target of [Registry and adapters](#registry-and-adapters); no code depends on the open part yet |
| C5 | What must a review finding contain (a principle, a row in the review guide, or design text only), and how independent must its reviewers be? If design text only it goes in [Review loop and timeline](#review-loop-and-timeline); if a principle, it is a separate change | Owner | Whether `## Review loop and timeline` gains a rule, or `docs/principles.md` and the review guide change |
| OQ-3 | Where do "healthy" and the measures live for the workspace (the Direction and Measures roles have no home for them), and how will anyone tell a change helped? Partly answered (#386): the roadmap's Direction section and the sit-rep run record. Still open: what healthy means beyond the acceptance case, and a measure beyond counts of lines true. A first such measure, for background checks only (#644): findings shown, marked wrong and closed afterwards, shown by the sit-rep; still open for the rest | Owner | The two gap rows of [Documentation layers](#documentation-layers); the long-view goal in the README |
| OQ-4 | What budget does the always-loaded instruction layer get (the reference point is under 200 lines per file)? Answered by #259, a host decision of 2026-11-02 for the owner's confirmation at the merge: `AGENTS.md` stays at most 200 lines, held by the `agents-md-line-budget` hook | Owner | [Instruction layers](#instruction-layers); changing `AGENTS.md` is Ask First (the owner's go-ahead for the #259 drive is approval in principle; the final approval is his at the merge) |
| OQ-5 | Should the merge gate get a server-side complement, a required status check asserting the same two conditions? | Owner | [Merge gate](#merge-gate); it changes CI and branch protection, which is Ask First (`merge_pr.sh`, Step 1.5 comment) |

## Change log

**Now**

Status: `decided`

One row per change to this file, appended in the same change that alters a section: date, section, one
line, issue, and the line count of the document after the change. The line count is how growth shows up
as a number (principle "Know whether it works"); a section past about 60 lines says in its row whether
its detail should move next to the code. A change that builds a Target also edits the sentence it
makes untrue in the same change (ADR-0017).

| Date | Section | Change | Issue | Lines |
|---|---|---|---|---|
| 2026-10-09 | Whole file | Skeleton. Rewrite starts from the plan's section table: `# How it works` is a stub (written last), `# The design` opens with the admission rule and the Status key, and everything the old file held that now lives next to the code is gone (destinations landed in #377) | #335 | 40 |
| 2026-10-09 | Purpose | What the file is for, with pointers to the README goals and the principles | #335 | 54 |
| 2026-10-09 | Documentation layers | The seven roles and the workspace's mapping, with the two gaps (healthy, measures) shown; per-project mapping as a proposal | #335 | 94 |
| 2026-10-09 | Rules | Rules table with the enforced-by column: 14 rules, each with the check checked against the hook, script or CI file | #335 | 129 |
| 2026-10-09 | Open questions | Section started with the first gap found while writing: where a project records its role mapping | #335 | 143 |
| 2026-10-09 | Sessions and roots | Three session places, the user-tier mechanisms that are built, the PR 4 items decided but not built, #295 as an open pointer; OQ-2 added. Section is 63 lines, past the 60-line prompt: asked whether the detail moves next to the code; it stays, because the pinned `AGENTS.md` headings, the user-tier rule and the root file are interfaces between the hook, the installer, the skills and `AGENTS.md`, and no one script header shows all four | #335 | 208 |
| 2026-10-09 | Registry and adapters | Registry, the 12-verb contract, resolution, the C2 inventory (8 script rows, 4 scripts without a branch, 12 verbs classified), Target from #332 and #310; C4 added. Section is 83 lines, past the 60-line prompt: asked whether the detail moves next to the code; the registry and contract text already lives there and is one sentence each here, and the rest is the owner-directed inventory, a dated probe for the #295 decision that is cut back once #295 is decided | #335 | 293 |
| 2026-10-09 | Worktrees | Two kinds and where they live, entering, concurrency, the Records Now text citing #379, and the C3 Target (location and tracking, the four combinations, three mechanisms, source-of-truth rule, acceptance test by shape). Section is 79 lines, past the 60-line prompt: asked whether the detail moves next to the code; the layout detail already lives in the worktree guide and is one bullet here, and the Target is design for something not built, so no code or script header can hold it yet. Stays; it splits into its own Records section if the Target grows past 60 lines | #335 | 374 |
| 2026-10-09 | Review loop and timeline | The eight phases in order with what each produces and who decides, the timeline as the only loop state, fresh sub-agent per phase, the exit check, nine checkpoints; Target candidates and the C5 pointer; C5 added. Also the review guide's work-plan row now names this section instead of the removed directory tree. Section is about 70 lines, past the 60-line prompt: asked whether the detail moves next to the code; the lifecycle file and dispatch_phase.sh header already hold the mechanics, so the section keeps only the phase table and one bullet per mechanism, and what it adds is the who-decides column and the code-versus-reported line, which no one file shows | #335 | 446 |
| 2026-10-09 | Merge gate | Who decides a merge, the two conditions, the bookkeeping rule, the CI wait, enforce versus report-only, local-only, the #379 gap | #335 | 478 |
| 2026-10-09 | Identity | Framework identity, ephemeral per session, what refuses to run without it, and what needs Claude Code versus what any tool can do | #335 | 507 |
| 2026-10-09 | Instruction layers | The four layers an agent's instructions load in and a budget for the always-loaded one, all proposed; AGENTS.md is 442 lines against the under-200 target | #335 | 536 |
| 2026-10-09 | Decision register | 17 rows, standing and re-examined, four rows superseded in practice (0002, 0011, 0013, 0014) with what the code does; no ADR file edited; both checker guards are live from here. Section is 46 lines | #335 | 583 |
| 2026-10-09 | Open questions | Table finished: OQ-1 to OQ-5, C4 and C5 | #335 | 588 |
| 2026-10-09 | Change log | Now block: the rule for rows and the line count | #335 | 596 |
| 2026-10-09 | Glossary | Added as the last section: 15 settled entries (7 own terms, 8 standard), the admission rule, WIP limit and appetite left out | #335 | 650 |
| 2026-10-09 | How it works | Agent draft from the fact list and the owner's recorded phrasings, no new ideas, replacing the stub; owner to edit | #335 | 688 |
| 2026-10-09 | How it works, Registry and adapters, Review loop and timeline, Merge gate, Decision register | Review fixes: the next-step routing wording (newest entry, earlier entries for round count and failed-Implementation skill), the repeat-phase resume exception, the `setup` row's stamps, the `merge-refused` condition, the gate flags step 11 lists, the progress.md line count, gate (a) with `External Review`, the worktree_list second path, the `adapter:73` default, the ADR-0011 and ADR-0012 register rows, the register section length; three Review-loop proposals accepted by the owner 2026-10-09 ("candidate" marker dropped) | #335 | 695 |
| 2026-10-09 | Rules, Review loop and timeline | Rules table gains the row for the owner deciding every merge (`review only`; `merge_pr.sh` has no owner check), making 15 rules; the Target's `progress.md` size is stated as more than 800 lines, so it does not go stale with each entry | #335 | 697 |
| 2026-10-12 | How it works, Sessions and roots, Worktrees, Review loop and timeline | Review fixes: `publish` and `merge` are host steps, `publish` writes no entry and `merge` one only when its gate is relaxed, and the owner may have the host take over a failed phase; the per-project footprint is a proposal, and records today sit in the repository that owns the issue; two session roots, with the user tier as the layer injected into them | #335 | 706 |
| 2026-10-12 | Rules | The project-names row states the 2026-10-09 boundary (history, code-origin comments, test fixtures, `tools/ros-manifest/` prose keep real names; examples and guidance use synthetic ones) and the owner's rule of 2026-10-12, a real name only for a public repository; the review guide row it cites gains the same clause, and the worktree guide and review-plan examples drop a real package name | #335 | 707 |
| 2026-10-12 | Review loop and timeline | Review fix: `merge` writes an entry when its gate finds a gap and does not refuse it (a relaxing flag, or a project pull request), not whenever a flag is passed, as the first 2026-10-12 row put it | #335 | 708 |
| 2026-10-12 | Rules | Review fix: the project-names row credits work plans as history to the owner's decision of 2026-10-12, not to the 2026-10-09 boundary, which does not name them | #335 | 709 |
| 2026-10-12 | Review loop and timeline | Review fix: a `merge` entry that no worktree on the pull request's branch can commit and push is posted as a comment on the pull request (`_gate_record` in `merge_pr.sh`) | #335 | 713 |
| 2026-10-12 | Worktrees | Review fix: the Records bullet says an issue in a package repository has no timeline, since a package worktree is a folder of several repositories and `merge_pr.sh` posts its gate record on the pull request | #335 | 717 |
| 2026-10-12 | Glossary | "progress timeline" says the loop records each step and decision, not that every phase writes an entry, which the Review loop section no longer holds (`publish` writes none); owner decision 2026-10-12, revising his C6 wording | #335 | 718 |
| 2026-10-12 | Decision register | `/audit-workspace` reports the `Re-examined` and `Standing` cells to change when it checks an ADR against the code, whenever the standing it finds differs from the cell, and offers a small pull request that applies them; it does not edit the table, and the paragraph says so | #335 | 720 |
| 2026-10-12 | Registry and adapters, Worktrees, Merge gate, Change log | `merge_pr.sh` looks up a project pull request's timeline at the registry-aware project root, the same one the Step 1 roadmap lookup uses, and its main-tree guards include it; the #379 gap text is gone from the Records bullet, Target items 1 and 2, the Merge gate bullets, the `merge_pr.sh` row and the change-log rule, and every `merge_pr.sh` line number is refreshed | #379 | 718 |
| 2026-10-12 | Documentation layers, Registry and adapters, Open questions | Direction row: the roadmap's `## Direction` section, read by the sit-rep; Measures row: the sit-rep run record, a first form; the gaps paragraph says both gaps narrowed and neither closed, status stays machine-local and the five result words are a trial; the Target sentence notes a project may carry the same section; `settings.local` beside the registry; OQ-3 partly answered | #386 | 730 |
| 2026-10-13 | Decision register | Row for ADR-0018 (workspace skills reach project sessions through the `agent-workspace` plugin; Provisional, not yet re-examined), making 18 rows | #345 | 732 |
| 2026-10-13 | Sessions and roots | The root rule (owner, 2026-10-13): a session works only under the root it was launched in, cross-root work is an issue or an inbox line, and `run-issue` and `/start-task` refuse an issue of another root through `session_root.sh`; the user-tier bullet drops the `~/.claude/skills/` symlinks and a new bullet describes plugin skill delivery (ADR-0018). Section is 79 lines, past the 60-line prompt: asked whether the detail moves next to the code; the two new bullets are the interface between the installer, the hook, `run-issue`, `/start-task` and the two location scripts, which no one script header shows, so they stay | #345 | 748 |
| 2026-10-13 | Sessions and roots | Review fixes: the installer refuses a root that is a plain directory inside another repository (its sessions read that repository's settings); the directory a run starts from names its root, rather than the current directory at any point; the `SessionStart` hook counts a root's `worktrees=` directory as the root's; `session_root.sh` and `skill_prefix.sh` refuse the same directories | #345 | 753 |
| 2026-10-15 | Documentation layers | Direction row: the sit-rep names the first Direction line not yet true as the next step and reports problems from the Decision register's Re-examined dates, the research digest's entry dates and the commits since this file last changed, and may start a due read-only check in the background in a workspace session; the gaps paragraph calls that Problems section a first form of health signals | #395 | 756 |
| 2026-10-21 | Registry and adapters, Worktrees | The per-project settings file `.agent/projects.d/<name>` (commands, `bootstrap_url`, the records settings, `instructions`), read before the legacy `.sh` and the shared config (an existing legacy `.sh` is the whole legacy layer, as before), with a fall-through to the shared config reported, a command set in the file run without either config's environment (environment setup goes in the script the key points at), the writer's lock file beside the file or its link target and never removed, `project_setting.sh` named beside `capture.sh` as reading the main checkout's registry from a worktree, and a key the project's type never reads refused (`unused_settings` per type); the Worktrees Target's `location` and `tracking` move from the registry entry to that file, what #332 builds and what the records lookup (#393) builds are marked, every default is provisional and held by `project_records_default`, the refused combinations are named, the "don't prohibit" sentence is replaced by the owner's refusal (a records repository must not be a workspace: remote URL, local path, contents) with its fork-and-pull-request reason, and the mechanism-1 `dispatch_phase.sh` line numbers and the `adapter:73` default citation are refreshed. Registry and adapters is 109 lines, past the 60-line prompt: the new bullet is one paragraph that points at the `_project_registry.sh` header, where the grammar and keys live, so it stays. Worktrees is 95 lines and its Target 57, under the 60-line split point set on 2026-10-09, so it stays one section | #332 | 790 |
| 2026-10-15 | How it works, Documentation layers, Rules, Review loop and timeline, Glossary | Who answers a checkpoint (owner decision 2026-10-15): the owner answers what touches his goals and every merge, the host the rest within `/orchestrator`'s table, recorded `**Decided-by**: host (<reason>)` and listed for veto; the phase table's who-decides wording, the exit-check bullet (take over is the owner's), the checkpoint bullet and the glossary entry follow; a Rules row for host answers (`review only`); the Direction row names the roadmap's two paths and the sit-rep's path word and focus question | #321 | 800 |
| 2026-10-28 | Sessions and roots, Registry and adapters, Open questions | Registration is built (#332 PR 2): `register_project.sh` (register, adopt a hand-written line, `--remove`, `--detect`, `--dry-run`, rollback of a failed registration) and its read-only gate `registration_verify.sh` replace "Registration is by hand"; each type's `registration.conf` sits beside the 12-verb contract, checked by `validate_adapter.sh`; the Sessions and roots registration bullet moves from Target to Now; the Registry Target names the two steps (register from the workspace, onboard at the root); C4 keeps only one project on two machines and mixed-flavour projects | #332 | 819 |
| 2026-10-28 | Documentation layers, Sessions and roots, Registry and adapters | Onboarding is built (#332 PR 3): Sessions and roots names the one exception to working only under the root (a project session writes its own project's settings file through `project_setting.sh set`, guarded to that project) and gains the onboarding bullet (`/agent-workspace:onboard-project`, the footprint questions, `project_integration_audit.sh`, offers only with `instructions=tracked`, the four answers and the `## Onboarding` roadmap section, every write waits for a yes); the Registry Target says both steps are built; Documentation layers says onboarding offers a project's Direction section. Sessions and roots is 101 lines, past the 60-line prompt: the two bullets name how the session-root rule is bent and what the project side does, which no single script header shows, so they stay; the onboarding steps themselves live in the skill | #332 | 836 |
| 2026-10-28 | Sessions and roots | Review fix: the onboarding bullet says where the fix-now batch goes, the onboarding issue's feature branch or, for a project that uses no issues, a `skill/onboard-project-<timestamp>` branch from a project skill worktree (`onboard-project` joins `worktree_create.sh`'s skill allowlist) | #332 | 840 |
| 2026-10-29 | Sessions and roots | Review fix (host decision, listed for the owner's veto): at a parent root onboarding reads, reports and fixes the chosen instance's repository alone (audit categories 1 to 5 read only the instance; category 6 verifies the instance's registration beside the parent's) and does not audit the parent root's own files | #332 | 843 |
| 2026-10-30 | Decision register | Nine Re-examined cells (0001, 0004, 0005, 0006, 0007, 0008, 0009, 0010, 0018) set to `yes 2026-10-27` from the 2026-10-27 audit, each checked against code; 0007 stays in force with a note on how its key behaviours differ here (owner, 2026-10-27); the `in force` definition now admits such a note | #405 | 845 |
| 2026-10-30 | Sessions and roots | `audit-project` takes the hygiene checklist (#332 PR 4, D4): a bullet says onboarding ends by offering it, that it holds the checklist with the items a fact makes moot reported skipped (`project_integration_audit.sh --facts`: `github`, `issues`, `prs`, `windows`, `multi_component`), that onboarding reads the same facts for issues, and that it is report-only with an optional final step answering findings the four ways onboarding does. Sessions and roots is 114 lines, past the 60-line prompt: the bullet names which skill holds the checklist and what decides a skip, which no single script header shows, so it stays; the checklist itself lives in the skill | #332 | 854 |
| 2026-11-02 | Rules, Identity | `gh_create_issue.sh` signs an issue body as `gh_create_pr.sh` signs a pull request (`--no-signature`, exit 2 without an identity): the Rules row is retitled to cover issues and still says comments are signed by habit only, and the Identity bullet names both wrappers | #323 | 855 |
| 2026-11-02 | Registry and adapters, Worktrees | Line citations of `worktree_create.sh`, `merge_pr.sh` and `gh_create_pr.sh` refreshed after #323 moved them (a new branch's start point; the CI target's bookkeeping set and the review-hold SHA; the signing wrappers' shared argument parser, `_gh_create_args.sh`); no statement changes | #323 | 856 |
| 2026-11-02 | Merge gate, Registry and adapters, Worktrees | Review fix: an unreadable review state holds the merge (refused at the CI grace deadline); `merge_pr.sh` line citations refreshed again | #323 | 858 |
| 2026-11-02 | Registry and adapters | `worktree_create.sh` line citations refreshed after its branch fetch was bounded like the default-branch fetch; no statement changes | #323 | 859 |
| 2026-11-02 | Rules | Review fix: the signing row says both wrappers refuse a body gh writes itself (`--fill`, `--template`, `--recover`) without `--no-signature` | #323 | 860 |
| 2026-11-02 | Rules | Review fix: `--recover` is refused even with a body flag (gh loads the recovered input over it) | #323 | 861 |
| 2026-11-02 | Instruction layers, Rules, Open questions, Worktrees | `AGENTS.md` trimmed from 448 lines (33,047 bytes) to 199 (10,513) by moving its reference material to `.agent/knowledge/` and `.agent/WORKTREE_GUIDE.md`; the section's status goes from `proposed` to `decided` with the budget set at most 200 lines (host decision for the owner's confirmation, closing OQ-4) and held by the new `agents-md-line-budget` hook, which gets a Rules row; the Worktrees citation for entering with `cd` now names `WORKTREE_GUIDE.md` | #259 | 860 |
| 2026-11-09 | Documentation layers | The sit-rep reads the session's own root (owner, 2026-11-09): a project session gets the project's Direction lines, worktrees, pull requests and the problems its own files allow, the workspace report lists project work only where a workspace Direction line names it, and a combined view is left to a later personal-root skill; the Measures row says the run record is per root; `sitrep_root.sh` named | #418 | 865 |
| 2026-11-09 | How it works, The design (Status key), Sessions and roots, Registry and adapters, Decision register, Open questions | ADR-0016 is Accepted (owner, 2026-11-09): the `/run-issue` acceptance run from a project root passed the merge checkpoint. How it works says the user tier has passed its acceptance run, no longer that it is not yet proven; the Status key's `decided, not proven` row names no ADR and no longer says a Provisional ADR is untested; Sessions and roots is `decided`, its Now block says ADR-0016 is Accepted and ADR-0018 is still Provisional with its own promotion condition (the same run) met; the Registry inventory sentence names the run's date; register row 0016 is `in force` and notes ADR-0018's supersession of decision 3 for skills; the C1-c sentence keeping ADR-0016 Provisional is dropped; OQ-2 is answered in place (tracked in the roadmap's Direction section, run by the owner through `/orchestrator` and `/run-issue` from the project root). Sessions and roots grows by two lines and is a status edit, so no detail moves | #423 | 867 |
| 2026-11-09 | Sessions and roots, Decision register | ADR-0018 is Accepted (owner, 2026-11-09): its promotion condition, ADR-0016's acceptance run, passed the same day. The Sessions and roots Now block says ADR-0018 is Accepted too, no longer that it is Provisional with promoting it the owner's call; register row 0018 is `in force`. Sessions and roots is 116 lines, past the 60-line prompt; its length is unchanged and this is a status edit, so no detail moves | #425 | 868 |
| 2026-11-10 | Registry and adapters | `worktree_create.sh` line citations refreshed after an existing branch's parent-branch fetch was made to warn when it times out; no statement changes | #323 | 876 |
| 2026-11-10 | Registry and adapters | `worktree_create.sh` line citations refreshed after the named-branch lookup was redesigned (an explicit refspec, the outcome set present / absent / unknown, `--allow-unverified-branch`); no statement changes | #323 | 877 |
| 2026-11-10 | Registry and adapters | `worktree_create.sh` line citations refreshed after review fixes to the named-branch lookup (a branch on origin gets its own upstream settings, not a fetch refspec; a skill branch is not looked up; the project path warns on an existing branch's parent); no statement changes | #323 | 878 |
| 2026-11-10 | Documentation layers | The roadmap's acceptance case is no longer ADR-0016's (met 2026-11-09): the sentence on what the Direction section says drops "(ADR-0016's)" and keeps "one acceptance case", now project11 on a second machine against ROS 2 Rolling | #432 | 869 |
| 2026-11-10 | Registry and adapters, Worktrees | An issue in a package repository has a timeline (issue 429, first pull request): the Records bullet no longer says it has none, and says the records are committed in the owning repository's checkout inside the package worktree under the default records setting, that `dispatch_phase.sh` decides that directory in one place and `run-issue` moves the host there with its `where` subcommand, that every records read and write passes one records gate (`records_path`), which refuses a sibling checkout and the worktree's top folder, and what the gate does not cover, and that the merge gate does not read that timeline yet; the cited line numbers of `dispatch_phase.sh`, `merge_pr.sh`, `review_progress.sh` and `progress_append.sh` are refreshed in the Registry inventory table and sentence, the Records bullet and the Target's mechanism 1. Worktrees is 104 lines, past the 60-line prompt: the bullet names the functions whose headers hold the rule and the guard, and the mechanics stay there, so no detail moves | #429 | 896 |
| 2026-11-10 | Registry and adapters, Worktrees | A timeline write from outside the issue's checkout is refused (issue 437): the Records bullet no longer lists "a write from outside any worktree, which commits on that checkout's own branch" among what the records gate does not cover, and says that a write that changes a timeline is refused unless its target is the issue's own checkout, wherever the command runs, and that reads are not; the cited line numbers of `review_progress.sh` and `progress_append.sh` are refreshed in the Registry inventory sentence, the Records bullet and the Target's mechanism 1. Worktrees grows by four lines and stays past the 60-line prompt: the bullet names the gate whose header holds the rule, and the mechanics stay there, so no detail moves | #437 | 901 |
| 2026-11-12 | Registry and adapters, Worktrees | Review fix (issue 437): the Records bullet states the write rule as one statement, the file a write changes, every symlink resolved, sits at the place its path names in the issue's own checkout, after a file symlink and a records folder linked to a main-checkout folder got past the checkout test; the cited `progress_append.sh` gate lines are refreshed. Worktrees grows by one line and stays past the 60-line prompt: the mechanics stay in the gate's header | #437 | 903 |
| 2026-11-12 | Sessions and roots, Registry and adapters | A fresh clone works with no project (#295, first pull request; part of #265): a Sessions and roots Now bullet says a workspace with no registered project and no `project/` validates, sets up without a prompt, shows its dashboard and syncs, and that the `gh_create_*` repo-safety check accepts every registered root's repository; Table 1's `gh_create_pr.sh` row says registered roots are consulted (lines refreshed); Table 2's `setup` row names the stamps `make setup` depends on now (`git-bug` and `ros-manifest`, no `project`) and the Makefile lines of `setup` and `user-tier-install` are refreshed; Table 1's `worktree_create.sh` line citations are refreshed after this change moved them; the ADR-0007 register row names the setup stamps as they are now. Sessions and roots is 121 lines and Registry and adapters 125, past the 60-line prompt: the bullet names the test and the helper that hold the detail, so no detail moves | #295 | 910 |
| 2026-11-12 | Rules, Identity | No owner address in the infrastructure (#455): the Rules row for commit identity says the hook accepts the checkout's configured git email (`+suffix` removed) or `<local>+<anything>@<domain>` and fails when that email is unset; the Identity bullets say the agent email is `<local>+<framework>@<domain>` derived from `git config user.email` by `identity_base.py` (clone value over global, unset or malformed fails with the fix) and the hook's accepted set is derived the same way | #455 | 914 |
| 2026-11-12 | Registry and adapters, Decision register | The adapter contract gains a 13th verb, `repo_pin` (issue 429, part 2, first pull request; ADR-0019): the contract bullet says 13 verbs and what the verb prints for each type, Table 2 gains its row (tally 5 real), and the decision register gains ADR-0019's row and ADR-0011's verb count. Registry and adapters is past the 60-line prompt: the bullet names the verb, and its rules stay in the ADR and the adapters' headers, so no detail moves | #429 | 921 |
| 2026-11-12 | Worktrees | A package issue's pull request has a base branch (issue 429, part 2, second pull request): a Worktrees bullet says it comes from the owning repository's pin through `repo_pin` (or the owner's `--base`), never the forge's default branch, that a pin that is no branch is refused, that the owning repository's new branch starts from origin's copy of it with no fallback (also with `--allow-unverified-branch`), that the `.worktree-repos` header records it as `base=` (every field read unanchored) and gets it on resume once origin confirms it, and what publish and merge do with it; ADR-0012 gets a cross-reference addendum, its decision text unchanged; the `merge_pr.sh` and `dispatch_phase.sh` line citations in the Records bullet and the Target's mechanism 1 are refreshed. Worktrees grows by 14 lines and stays past the 60-line prompt: the bullet names the functions whose headers hold the mechanics, so no detail moves. Revised after the branch's pre-push reviews: creation of a new owning branch always resolves a base (`--base`, else the pin; with `--parent-issue` the parent's branch), a branch this workspace did not start gets `base=` only from a named `--base` that origin has and that shares history with it, the cleanup pulls origin's base by name, and Table 1's `dispatch_phase.sh` line numbers are made true | #429 | 936 |
| 2026-11-12 | Sessions and roots, Registry and adapters, Decision register, Open questions | The plugin is enabled once, at user scope (#446, ADR-0020, superseding ADR-0018 decisions 3 and 4): the plugin bullet says the installer enables it with `--scope user`, writes nothing into a project checkout and migrates the per-root entries, that the checkout's tracked `.claude/settings.json` sets it to false so a session at the checkout's root or in a worktree lists each skill once, bare, and that a session in a subdirectory of the checkout lists each shipped skill under both names, accepted by the owner on 2026-11-12; the user-tier bullet lists the plugin; the registration bullets say registration runs only the read-only user-tier check (the installer only with `--install-user-tier`) and `--remove` leaves the root alone; the root-rule text gives each `session_root.sh` refusal its own reason, no longer "sessions do not read the root's local settings", and no longer says `skill_prefix.sh` refuses them; register row 0018 notes the supersession (decisions 3 and 4, and decision 6's paragraph on how `run-issue` decides the prefix) and row 0020 is added, making 20 rows; C4 no longer says unregistering removes a plugin enable. Sessions and roots is 137 lines, past the 60-line prompt, and grows by 15: the bullets name the scripts and the ADR that hold the mechanics, so no detail moves | #446 | 928 |
| 2026-11-13 | Worktrees, Review loop and timeline, Merge gate, Registry and adapters | The merge gate reads and records a package issue in its owning checkout (issue 429, part 2, last pull request): the Records bullet no longer says `merge_pr.sh` does not read that timeline, and says the owning repository's pull request is gated and recorded there while a sibling repository's reads none and records on its own pull request; the Base branch bullet adds that the pre-push review diffs against `origin/<base>` and `run-issue` step 8 checks and merges that base (`check_branch_updates.sh --base`); the Review loop's comment-fallback list and a Merge gate bullet say the same; Table 1's `merge_pr.sh` and `dispatch_phase.sh` line numbers, the Records bullet's and the Target's mechanism 1 citations are refreshed. Worktrees grows by six lines and stays past the 60-line prompt: the bullets name the variables and lines that hold the rule, so no detail moves | #429 | 959 |
| 2026-11-13 | Merge gate, Review loop and timeline | Review fix (issue 429): two Merge gate bullets and the Review loop's comment-fallback list say the gate's calls to origin are time-limited, so an SSH prompt with no agent fails at the limit, and when the record is committed in a checkout and when it goes on the pull request with `progress.md` put back | #429 | 968 |
| 2026-11-13 | Merge gate, Review loop and timeline, Worktrees, Registry and adapters | Second review fix (issue 429): the owning checkout's timeline is read only when it is on the pull request's branch and contains origin's copy; a symlinked `progress.md` is left as found; a timed-out record push is settled by `ls-remote`; a package pull request's duplicate check reads its comments; every `merge_pr.sh` line citation (Table 1, the Records bullet, mechanism 1) is refreshed | #429 | 979 |
| 2026-11-13 | Merge gate, Review loop and timeline, Worktrees, Registry and adapters | Third review fix (issue 429): a record push that times out is kept only when origin's branch contains the record commit, else undone and posted on the pull request, also when origin cannot be asked; an owning pull request's duplicate check compares with the newest record across both stores; `merge_pr.sh` citations refreshed | #429 | 983 |
| 2026-11-13 | Merge gate | Triage fix (issue 429, pull request 461): with no timeline read, the duplicate check compares with the newest record comment of either type; `merge_pr.sh` citations refreshed | #429 | 986 |
| 2026-11-13 | Merge gate, Review loop and timeline, Worktrees, Registry and adapters | Second triage fix (issue 429, pull request 461): the owning checkout is read, and the record committed there, only when its HEAD equals origin's copy of the branch and its `progress.md` has no uncommitted change; a record comment is matched only on an exact heading, with trimmed values; the workspace path is unchanged; `merge_pr.sh` citations refreshed | #429 | 993 |
| 2026-11-13 | Merge gate, Review loop and timeline, Worktrees, Registry and adapters | Third triage fix (issue 429, pull request 461): the owning checkout's timeline is not read when its `progress.md` has an uncommitted change or an assume-unchanged or skip-worktree flag; an empty or null comment body is not a record, and unreadable comments are said and recorded over; every `merge_pr.sh` citation refreshed, including the Records bullet's main-tree guard and report-only lines | #429 | 999 |
| 2026-11-13 | Merge gate, Review loop and timeline, Worktrees, Registry and adapters | Owner's decision (issue 429, pull request 461): for a package issue the gate reads the committed `progress.md` at origin's branch head, never the working copy; the record is committed in the owning checkout only when the working copy's file is the committed one; the working-copy read conditions are gone; every `merge_pr.sh` citation refreshed | #429 | 1003 |
| 2026-11-13 | Change log | Main merged into issue 429's branch (pull request 461) after #446 landed: the rows of both sides are kept in date order (#446's 2026-11-12 row before issue 429's 2026-11-13 rows), and their line counts are each side's own file at the time; this row's count is the merged file's | #429 | 1022 |
| 2026-11-13 | Worktrees, Registry and adapters | `merge_pr.sh` citations refreshed after the owning record check came to compare mode as well as content with `git diff` (issue 429, pull request 461); the rule's wording, that the record is committed only when the working copy's `progress.md` is the committed one, does not change | #429 | 1023 |
| 2026-11-13 | Review loop and timeline | An issue delivered in several pull requests (#459, owner decision 2026-11-13): the `review-code` row counts `MAX_ROUNDS` per pull request; the `merge` row says a merge on an open issue was an earlier part and the `plan` checkpoint follows; the routing bullet says `next` reads where the current pull request's work starts and whether a `merge` answer stands (row 3a); a new bullet states the boundary rule (`pr_start.py`, shared by `next`, `round` and `sources`), the issue-state check before the probe, what `proceed` relies on, and who closes the issue. The section grows by 13 lines and stays past the 60-line prompt: the rule's detail is in `pr_start.py`'s docstring and `run-issue/SKILL.md` step 13, so no further detail moves | #459 | 981 |
| 2026-11-13 | Change log | Main merged into issue 459's branch (pull request 467) after issue 429's last pull request (461) landed: the rows of both sides are kept, issue 429's 2026-11-13 rows (already on main) before #459's, and their line counts are each side's own file at the time; the `dispatch_phase.sh` line numbers in Table 1 and the Target's mechanism 1 are refreshed for the merged script (#459 had moved them by six to twenty lines); this row's count is the merged file's | #459 | 1038 |
| 2026-11-13 | Sessions and roots, Registry and adapters, Decision register, Open questions | A project session may register its own folder (#466, ADR-0021, superseding ADR-0016 decision 5): the Sessions and roots Now block names ADR-0021; the exceptions bullet becomes two exceptions, the settings file and a session registering the folder it was started in through `register_session_root.sh`, which is not promoted, so each call asks for permission; the registration bullet says registration is done from the workspace or from the folder's own session; the onboarding bullet says an unregistered folder is offered registration (dry run, one yes in text, the real call's permission prompt as a second gate, build and test not run) and names the no-git gap; Registry and adapters Now says what `register_session_root.sh` takes, refuses and hands over, and that registration needs a git repository today; its Target names both ways to register; register row 0016 notes decision 5 superseded, row 0021 is added and the count says 21 (it said 19, two rows behind); C4's answer names the new way. Sessions and roots is 149 lines and Registry and adapters 139, both past the 60-line prompt, and grow by 12 and 8: the bullets name the script and the ADR that hold the rules, so no detail moves | #466 | 1060 |
| 2026-11-13 | Worktrees, Registry and adapters | `merge_pr.sh` line numbers in Table 1, the Records bullet and the Target's mechanism 1 refreshed after the owning checkout's reason came to cap each value rather than the whole sentence (issue 444, pull request 468: a comment of six lines moved everything after line 750); no statement changes | #444 | 1061 |
| 2026-11-13 | Registry and adapters | The settings keys `source`, `source_ref` and `source_path` (refused for `single_project` through its `unused_settings`), and the `ros2_colcon` manifest route: `source` selects it, the workspace-installed `ros-manifest` resolves the manifest for the registry line's role and distro into `configs/manifest-resolved`, one source only, never silently stale, its network needs and its registration limit. Section is 161 lines, past the 60-line prompt: asked whether the detail moves next to the code; the route's mechanics are in the `ros2_colcon/adapter.sh` header and the key grammar in the `_project_registry.sh` header, and the bullet keeps only what crosses them (the settings file, the registry line, the resolver install and registration) | #436 | 1084 |
| 2026-11-13 | Registry and adapters | The manifest route's fetch and resolve hold a flock on `configs/.lock.source`, never removed, unlocked without `flock` as the settings writer is. One sentence in the existing bullet; the rules live in the `ros2_colcon/adapter.sh` header | #436 | 1086 |
| 2026-11-13 | Registry and adapters | Every verb on the manifest route reads one generated directory throughout, never removed while a run reads it; unguarded without `flock`. The lock sentence grows by one line; the rules live in the `ros2_colcon/adapter.sh` header | #436 | 1088 |
| 2026-11-13 | Registry and adapters | No kept clone (owner's decisions at the rounds checkpoints): a git `source` is fetched afresh by each `setup` and `sync` into a temporary directory removed afterwards, local manifest work uses the path form, and without `flock` the directory before the live one is kept; a URL `source` is `https://` or `file://` with no credentials and the fetch allows the https, ssh and file transports only. The rules live in the `ros2_colcon/adapter.sh` header | #436 | 1092 |
| 2026-11-13 | Registry and adapters | The resolver's clone of an `extends` base runs no user hook or filter driver and is bounded by `ROS_MANIFEST_GIT_TIMEOUT` (owner's decision on pull request 480: in the resolver). One clause in the manifest-route bullet; the rules live in the `ros2_colcon/adapter.sh` header and the `tools/ros-manifest` README | #436 | 1094 |
| 2026-11-15 | Merge gate, Rules, Worktrees, Registry and adapters | Skill pull requests go through `merge_pr.sh` (issue 478, owner's choice G1): report-only like a project pull request, condition (a) always unmet, the record on the pull request, the roadmap step a stated no-op, the worktree removed by its path (`worktree_remove.sh --path`, the one on the head branch); every pull request's remote branch is deleted by one rule (`delete_remote_branch`: already gone counts, any other failure is said and marks the cleanup incomplete), no more silent `|| true` on the workspace and project path; the Rules row, Table 1's `merge_pr.sh` and `worktree_remove.sh` rows, the Records bullet and mechanism 1 citations are refreshed. Merge gate grows by 15 lines to 73, past the 60-line prompt: the two new bullets state what crosses the scripts (gate treatment, cleanup rule) and the mechanics stay in the `merge_pr.sh` header and `delete_remote_branch`, so no detail moves. After the pre-push review rounds: `--path` names a package entry and the repository check, a pull request from a fork touches no branch or worktree, and every `merge_pr.sh` and `worktree_remove.sh` line citation (Table 1, the Records bullet, mechanism 1) is refreshed | #478 | 1118 |
| 2026-11-17 | Sessions and roots, Registry and adapters, Worktrees, ADR register | The registry is the only link from a session to a project (#265 part 4): Discovery becomes registry-only moves from Target to Now; a call that names no project and runs in no registered root refuses with one sentence (`registry_no_project_message`), `sync` excepted (it syncs the workspace alone); the `worktrees/project/<name>/`, `.workspace-worktrees/` and `project/worktrees/` locations are not searched; a registry entry needs its path; a project's commands and URLs come from its settings file alone (the legacy `projects.d/<name>.sh` and the shared `.agent/project_config.sh` are read by no adapter; `ROS_ROOT_DIR` comes from the environment); a retired-shape report names what is left on disk; the main-checkout lookup's separate-git-dir fallback is said (PR 454's F1, F2). What changes on a machine like the owner's first one: every call that named no project used to resolve to the `project` symlink (worktree creation, `session_root.sh`, the adapter for `make build`, `make test` and `make install`, `merge_pr.sh`, `gh_create_*`, `pr_status.sh`, `discover_governance.sh`, `configure_git_identity.sh`); each now refuses, naming the registered projects and `--project <name>`, except `make sync`, which syncs the workspace alone. `make install` for a project whose install command was in the shared `project_config.sh` refuses until it is moved to the settings file, and a `ros2_colcon` instance whose distro was only in its `.sh` stops with "cannot resolve the ROS distro"; `make validate` names both. ADR register rows 0002 and 0011 restated (no ADR edited) | #265 | 1143 |
| 2026-11-18 | Registry and adapters | The manifest-route bullet keeps what crosses the boundary (the settings keys, the resolver call for the recorded role and distro, what `validate` refuses, the worktree `env.sh` note, registration) and points at `docs/manifest/design.md` for the route's mechanics (fetch, lock, generated directory, the `extends` clone) and for the design it is moving to, and at `docs/manifest/roadmap.md`, the workspace's first sub-roadmap. The section is 159 lines, past about 60: the manifest route's detail moved to the part's design in this change, and what remains is the registry, the settings file and the adapter contract, which other sections cite | #487 | 1160 |
| 2026-11-18 | Documentation layers, Rules, Decision register | Parts with their own documents (#488, ADR-0022): a part owns its inside; the Direction row adds the `Sub-roadmap \| Root` pointer, each part's next step in every run and a part's sub-roadmap path as a third kind of focus; a Now paragraph gives the boundary, the citation form, the one level the checker follows and the totals rule; the Target relates parts to OQ-1 without answering it; two Rules rows (the part-citation check, `hook`; the boundary, `review only`); register row 0022. Documentation layers is about 75 lines, past the 60-line prompt: the pointer and citation mechanics are in the `sitrep_checks.sh` and `check_design_anchors.sh` headers, and the section keeps what two parts must agree on | #488 | 1191 |
| 2026-11-18 | Change log | Main merged into issue 488's branch after #487 landed (pull request 496): the rows of both sides are kept, #487's (already on main) before #488's, and their line counts are each side's own file at the time; this row's count is the merged file's | #488 | 1187 |
| 2026-11-18 | Registry and adapters | The manifest-route bullet cites ADR-0022 for the rule for parts, now written, in place of "being written under #488", and links the manifest tool's own design (`tools/ros-manifest/docs/design.md`, its Commands section) as ADR-0022 decision 2 requires, with a section citation into `docs/manifest/design.md`; the roadmap's Direction section gains the pointer rows for both parts' roadmaps | #488 | 1193 |
| 2026-11-18 | Documentation layers, Rules, Registry and adapters, Decision register | The manifest tool is renamed repos-manifest (path `tools/repos-manifest`, package, command, make target `install-repos-manifest`, stamp, environment variable, cache directory), with no change to what it does; `make setup` removes the old install on a machine that has it. Earlier rows keep the old name as history | #497 | 1194 |
| 2026-11-18 | Worktrees | A project root need not be a git repository (issue 503 part 1A): `worktree_create.sh` requires the root to be a directory and checks each repository the worktree is made of before it makes anything; one sentence in the bullet on where project worktrees live, and the `.git/info/exclude` line is said to apply to a root that is a git repository. Registration of a root in no git repository is unchanged (part 1B) | #503 | 1199 |
| 2026-11-18 | Sessions and roots, Registry and adapters | `ros2_colcon` gains the tool route (issue 503 part 1B): a root holding the manifest tool's `.repos-manifest/` is read from its resolved files for the distro the calling directory chooses (the dispatcher's new `ACTIVE_PROJECT_FROM`), checked before the two routes of #436, with `setup`/`sync` running the tool's `sync`; the type bullet names the tool's resolved directory and the routes; the distro sentence names the tool route's rule; registration's "needs a git repository today" and the onboarding bullet's known gap are narrowed to a single-repository folder, as a root the tool set up registers outside git from the workspace or its own session. Registry and adapters grows by 9 lines and Sessions and roots by 1; the route's rules live in the `ros2_colcon/adapter.sh` header and its mechanics in `docs/manifest/design.md` | #503 | 1211 |
| 2026-11-21 | Instruction layers | The skill count is recounted to 24 (`ls -d .claude/skills/*/`): the line said 22 while 23 existed, and `design-discussion` is added (a skill, no new mechanism) | #370 | 1213 |
| 2026-11-21 | Documentation layers | The Decisions row adds the anchor issue's comments as the home of a design discussion's reasons (`/design-discussion` posts each as a signed comment): an entry in the issue's `progress.md` would derail a later `/run-issue` on that issue, which reads its next phase from those entries (owner decision 2026-11-21; workflow kinds sharing that machinery go to #544) | #370 | 1214 |
| 2026-11-23 | Registry and adapters | The tool route's `build` runs the manifest tool's `build` with the distro's environment sourced first, `test` gives colcon the resolved repos on disk, and `validate` reads the tool's `status --json` (issue 503 part 4); the sentence that said `build` and `test` are the colcon loop and `validate` checks the last resolve is replaced. Registry and adapters grows by 1 line; the mapping from `status` to `validate` lives in `docs/manifest/design.md` | #503 | 1216 |
| 2026-11-23 | Documentation layers | The Direction row and the gaps paragraph follow the roadmap's new Direction section: five paths, Paths 1 to 4 with a line table each and one line across the paths, the acceptance case as the test of Path 1, parts with no design yet as deferral rows. Until #563 the sit-rep reads the tables as one list and marks work by the three earlier paths, checking first whether a line names it, so work any path's line names is marked Path 1 and Paths 4 and 5 are never marked (owner's design review, 2026-11-23) | #560 | 1217 |
| 2026-11-23 | Review loop and timeline | Independent review bullet: Gemini and Codex before the push, one cold read after (Copilot asked once before every merge, after the re-fetch for unread reviews, and waited for once, else one cross-model `review-code` read recorded on its `**Depth**` line); no wait for a review the loop did not request, since automatic Copilot review is off everywhere | #452 | 1240 |
| 2026-11-23 | Merge gate | The running review check-run that holds a merge is one the loop or a person requested; an absent or concluded one holds nothing | #452 | 1240 |
| 2026-11-23 | Sessions and roots | The hygiene checklist's Copilot review item becomes independent review (a review by someone other than the author's own session; Copilot one way, asked by hand); no finding without the automatic rule | #452 | 1240 |
| 2026-11-23 | Review loop and timeline | Local draft review bullet: `review_viewer.py` as a way the owner answers on a draft (notes file, decision, window close as the signal, changes since the last round from a `.reviewed` snapshot, exit 2 to a chat review in the same format; no new entry type). The section is past 60 lines: the mechanics stay in the script header and only how it fits the loop is here | #545 | 1253 |
| 2026-11-24 | Documentation layers | The Direction row: the sit-rep reports each path on its own (name, lines true, lines not yet true, in no fixed order; Across a group never behind; a path with no table "no design yet"; lines above the first path a "no path" group; no Path paragraph, one group as before) and marks work in flight by the path whose line names it, else `no path line` with what its issue review says; the sentence on the three earlier paths' marks is replaced. The Measures row: the run record gains per-path counts, compared per path when two runs carry the same paths | #563 | 1254 |
| 2026-11-23 | Documentation layers, Registry and adapters, Open questions | Where a project keeps its goals, design and roadmap (owner decisions 2026-11-23): three settings in its settings file, a file inside the project or `none`, read by every reader through one lookup with the fallback paths for an unset one; the sit-rep's roadmap fallback gains `docs/ROADMAP.md`, `update_roadmap.sh`'s sentence names the root's roadmap, the Target says the mapping's home is decided for three roles, OQ-1 is answered for those three and stays open for the other four. The Target keeps `Status: proposed` (not `decided`, as the plan first said): only three of its seven roles have a home, so the Target as a whole is not yet decided. Documentation layers grows by 14 lines, already past the 60-line prompt (4 of them, from the pre-push reviews, say how a reader treats a setting it cannot read: closed only on a set key that is unusable, open otherwise, and a writer does nothing it cannot tell; and what a roadmap may name): the value grammar, fallbacks and each reader's handling live in the `_project_registry.sh` header and `script_reference.md` | #551 | 1234 |
| 2026-11-23 | Change log | Main merged into issue 551's branch after #452 landed (pull request 566): the rows of both sides are kept, #452's (already on main) before #551's, and their line counts are each side's own file at the time; this row's count is the merged file's | #551 | 1258 |
| 2026-11-23 | Change log | Main merged into issue 551's branch again after #545 landed (pull request 567): the rows of both sides are kept, #545's (already on main) before #551's, and their line counts are each side's own file at the time; this row's count is the merged file's | #551 | 1272 |
| 2026-11-24 | Change log | Main merged into issue 551's branch again after #563 landed (pull request 572): the rows of both sides are kept, #563's (already on main) before #551's, and their line counts are each side's own file at the time; this row's count is the merged file's | #551 | 1274 |
| 2026-11-24 | Registry and adapters | The `ros2_colcon` manifest route is cut (issue 569 part 2): two routes, the tool route and the bootstrap route. The settings keys `source`, `source_ref` and `source_path` stay accepted but are read by no route; a root without `.repos-manifest/` that sets `source` is refused at every manifest-reading verb and at `setup` and `sync`, naming `repos-manifest init` and the `unset`. The rows of 2026-11-13 and 2026-11-18 about the manifest route stay as history. | #569 | 1252 |
| 2026-11-24 | Registry and adapters | What the removal of the manifest route gives up (issue 569 part 2, review fix): a URL `source` was fetched afresh by each `setup` and `sync`, so a root never went on using an old manifest without a word (the 2026-11-13 rows). `init` reads a manifest from a local file only, so such a root is now set up from a clone made by hand that the tool never fetches; it is updated by hand, and can fall behind silently, until the tool reads a manifest from a git repo. The refusal and the text say so; `register_project.sh` refuses a `--set` of `source`, `source_ref` or `source_path` for a `ros2_colcon` project before it writes anything (the type's new `registration_refused` list, named beside `unused_settings` in the settings paragraph). The section grows by 6 lines; the detail is in `docs/manifest/design.md`, under "A root that sets `source`" | #569 | 1262 |
| 2026-11-24 | Change log | Main merged into issue 569's branch after #551 landed (pull request 568): the rows of both sides are kept, #551's (already on main) before #569's, and their line counts are each side's own file at the time; this row's count is the merged file's | #569 | 1283 |
| 2026-11-24 | Sessions and roots | The onboarding bullet's footprint questions add where the project keeps its goals, design and roadmap (issue 551 part 2): the `goals`, `design` and `roadmap` settings, each a file in the project or `none`. Sessions and roots grows by 1 line | #551 | 1285 |
| 2026-11-24 | Registry and adapters | The manifest tool reads a manifest from a git repo (issue 498 part 2b-1): for a URL `source`, the refusal's `init` command is the git form (the URL, `--manifest-ref <source_ref>`, `--manifest-path <source_path>`), and the tool reads the file from the repo afresh at every `sync`, so the clone kept by hand and its falling behind silently are gone. The section keeps its length | #498 | 1286 |
| 2026-11-24 | Registry and adapters | Registration from a manifest (issue 503 part 2): `register_project.sh` and `register_session_root.sh` take `--manifest <file> --distro <d>` and `init`'s options, and the type's `adapter setup` runs the tool's `init` in a new or empty root; nothing about the manifest is recorded in the workspace. `registration.conf` gains a required `manifest` key (`local-file` or `none`). A settings file kept from an earlier registration that sets a key of `registration_refused` is refused too (issue 599). The section grows by 7 lines | #503 | 1293 |
| 2026-11-24 | Change log | Main merged into issue 503's branch after #498 part 2b-1 landed (pull request 611): the rows of both sides are kept, #498's (already on main) before #503's, and their line counts are each side's own file at the time; this row's count is the merged file's | #503 | 1295 |
| 2026-11-24 | Registry and adapters | Registration's refusal of a manifest given to `--manifest` as a URL or git location is made true after #498 part 2b-1 (issue 503 part 2): the tool reads a manifest from a git repo, so the refusal no longer waits on issue 498; `--manifest` still takes a file on the local disk, and the refusal names the tool's `init` in its git form, then registering without `--manifest`. The section grows by 2 lines | #503 | 1298 |
| 2026-11-30 | Sessions and roots, Decision register | A session may start in a subdirectory of a root in no git repository (issue 503 part 3, ADR-0023, owner 2026-11-30, superseding ADR-0020 decision 6's second refusal): the Now block names ADR-0023; the root-rule bullet says `session_root.sh` accepts `<root>/<x>/` when the root holds no `.claude` and no `.mcp.json`, prints `subdir=<x>` then, refuses a root that holds either (naming what was found) and the root's registered worktrees directory, that such a session has its own memory, history and approvals, and that what `<x>` means is the adapter's; register row 0023 is added (23 rows) and row 0020 notes the supersession. Sessions and roots grows by 7 lines, past the 60-line prompt: the bullet names the script and the ADR that hold the rule, so no detail moves | #503 | 1307 |
| 2026-11-30 | Registry and adapters, Worktrees, Decision register | The distro is carried into a package worktree (issue 503 part 3): the contract gains a 14th verb, `session_distro` (what it prints for each type and route), Table 2 its row (tally 4 no-op), register row 0011 its count; the Worktrees base bullet says the `.worktree-repos` header records `distro=` from that verb, asked first, and that `ros2_colcon` reads it from inside the worktree, with the mechanics in `docs/manifest/design.md`. Registry and adapters grows by 4 lines and Worktrees by 3, both past the 60-line prompt: the rule lives in the `ros2_colcon/adapter.sh` header and the manifest design, so no detail moves | #503 | 1316 |
| 2026-11-30 | Registry and adapters, Decision register | The 14th verb, `session_distro`, gets its own ADR, ADR-0024 (a review finding on issue 503 part 3: a verb-count change needs a new ADR per ADR-0008, as ADR-0019 did for `repo_pin`): the contract bullet cites ADR-0024 for 14, register row 0011 says its Status notes 14 verbs, and row 0024 is added (24 rows). No section grows | #503 | 1318 |
| 2026-11-30 | Sessions and roots, Decision register | Review findings on issue 503 part 3: `session_root.sh` checks every directory between the root and the session's for a `.claude` or `.mcp.json` too (ADR-0023, as a consequence of the owner's condition), refuses a dot-directory of the root, and checks the worktrees directory first so its reason is the one given; `subdir=` is said to name a directory, never a distro (only `session_distro` names one, ADR-0024); register row 0023 says so. Sessions and roots grows by 2 lines; the rules stay in the script's header and the ADR | #503 | 1321 |
| 2026-11-30 | Worktrees | `worktree_enter.sh` compares a package worktree's recorded `distro=` with the distro the calling directory chooses and refuses another, naming both (a review finding on issue 503 part 3; ADR-0024); the base bullet says so. Worktrees grows by 1 line | #503 | 1323 |
| 2026-11-30 | Sessions and roots | A session says its distro (a review finding on issue 503 part 3): `/start-task` and `run-issue` ask the adapter's `session_distro` once from the session's directory and report the distro it names, or its refusal; the root-rule bullet says so. Sessions and roots grows by 1 line | #503 | 1325 |
| 2026-11-30 | Registry and adapters | Registration takes a manifest kept as a file in a git repo (issue 615): `--manifest <repo url> --manifest-path <file> [--manifest-ref <ref>]` is handed to `init` in its git form, `registration.conf`'s `manifest=` becomes a word list (`local-file git-repo`), and `onboard-project` offers the git form in an empty session folder. The section grows by 1 line | #615 | 1300 |
| 2026-11-30 | Change log | Main merged into issue 615's branch after #503 part 3 landed (pull request 614): the rows of both sides are kept, #503's (already on main) before #615's, and their line counts are each side's own file at the time; this row's count is the merged file's | #615 | 1328 |
| 2026-11-24 | Sessions and roots | The bullet on the user-tier file says where the four worktree scripts take their root: the main checkout git names for their location, also as the copy inside a linked worktree, refused when there is no such workspace checkout (`wt_main_root`); the other workspace scripts are unchanged. Sessions and roots grows by 2 lines, past the 60-line prompt already: the helper's cases stay in the `_worktree_helpers.sh` header and `script_reference.md` | #585 | 1288 |
| 2026-11-24 | Registry and adapters | Table 1: the `worktree_enter.sh` and `worktree_list.sh` citations in Table 1 refreshed (enter 146-180, list 182), which the four worktree scripts' new root lines moved; the create and remove citations, already off before this change, are left for a refresh of their own | #585 | 1289 |
| 2026-11-30 | Change log | Main merged into issue 585's branch (pull request 609): the rows of both sides are kept, the rows main gained since (#498, #503, already on main) before #585's, and their line counts are each side's own file at the time; the Table 1 citations #585 refreshed (enter 146-180, list 182) still hold in the merged scripts; this row's count is the merged file's | #585 | 1333 |
| 2026-11-30 | Documentation layers | The Direction row: the sit-rep's problems include a failing CI run on the default branch, read from GitHub per workflow by `sitrep_ci_main.sh` (issue 550 part 1), so a red main shows once a merge no longer waits for CI; read only, no gate and no notice | #550 | 1334 |
| 2026-11-30 | Registry and adapters | `ros2_colcon`'s `setup --distro <x>` adds a distro to a root the manifest tool set up (issue 503 part 3b): the tool-route bullet says it runs the tool's `add-distro <x> --yes` for a distro not resolved yet, from outside every other distro's directory; the rule and its refusals live in the `ros2_colcon/adapter.sh` header and `docs/manifest/design.md`. The section grows by 1 line | #503 | 1336 |
| 2026-12-01 | Registry and adapters | `ros2_colcon` reads a flat root, the workspace's default for one distro by the owner's "Flat by default" (issue 625 part 1): the tool-route bullet says such a root holds one distro, read from the `# distro:` head comment of `.repos-manifest/resolved/layers.txt`, cannot gain another until part 2, and that registration and `setup --manifest` pass `--distro-dirs` to `init` only when given; the detail lives in the `ros2_colcon/adapter.sh` header and `docs/manifest/design.md`. The section grows by 6 lines | #625 | 1343 |
| 2026-12-01 | Review loop and timeline, Merge gate | Independent review bullet (issue 550 part 2a): the loop makes no Copilot request (owner, 2026-11-30), so step 9a is the cold read alone, once per pull request; the host's full pass runs again before the merge question and on the owner's merge answer when code changed or main moved, on the branch trial-merged with main, with the manifest tool's suite when the branch touches it, and records the SHAs it read in a checkpoint body. The merge gate's running review check-run is one a person requested by hand. Review loop and timeline grows by 1 line | #550 | 1345 |
| 2026-12-01 | Registry and adapters | A flat `ros2_colcon` root gains a second distro (issue 625 part 2): the tool-route bullet says the tool's `add-distro`, run in the root, moves its distro into `<root>/<distro>/` first, that the adapter never runs that move (`setup --distro` for another distro refuses and prints the command), and that every verb that reads the root refuses while a stopped move's `moving.yaml` is there; the move itself is in the tool's design. The section grows by 2 lines | #625 | 1346 |
| 2026-12-01 | Documentation layers | The Direction row: the sit-rep's problems include carried work gone stale, read by `sitrep_carried.sh` (issue 632): roadmap rows whose issues are all closed, and open issues with a part merged | #632 | 1337 |
| 2026-12-01 | Change log | Main merged into issue 632's branch three times (merge commits ee52cabb, b545966a and 22202012, pull request 636; ee52cabb left this file unchanged): the rows of both sides are kept, the rows main gained since (#625, a flat root for one distro, and #550 part 2a, the review loop makes no Copilot request, already on main) before #632's, and their line counts are each side's own file at the time; this row's count is the merged file's | #632 | 1347 |
| 2026-12-01 | Change log | Main merged into issue 632's branch a fourth time, after #625 part 2 landed (pull request 640): the rows of both sides are kept, #625's part 2 row (already on main) before #632's two, and their line counts are each side's own file at the time; this row's count is the merged file's | #632 | 1351 |
| 2026-12-01 | Merge gate, Rules, Decision register, Registry and adapters | Each root chooses whether a merge waits for CI (issue 550, the merge-script part): `ci_wait`, `wait` (the default) or `never`, the workspace's in the tracked `.agent/workspace_settings` read from the main checkout, a project's in its `projects.d/<name>`; one helper and `ci_wait.sh`; under `never` no CI verdict is read and the review hold stays; the Rules row and the 0004 and 0005 register rows say the wait is per root; Registry and adapters names the new key and file | #550 | 1368 |
| 2026-12-02 | Background checks, Registry and adapters | New section (issue 644 part (a)): the background-check runner `background_checks.sh`, the roots it runs for (`_workspace` by `background_checks` in `.agent/settings.local`, a project by the same key in its settings file), the settings keys, the repo list from the existing `repos` verb (with the `ros2_colcon` gap named), the check contract, ran, skipped and failed with reasons and the time limits, the result file and the read-only backstop; a `Target` block for parts (b) to (d). The settings home and result location are the host's choices (Checkpoint 2026-12-02 08:46), listed for the owner's veto. Registry and adapters names the new keys in two sentences. The new section is 71 lines, past the 60-line prompt: the detail is in the script's header and `.agent/knowledge/background_checks.md` | #644 | 1428 |
| 2026-12-02 | Change log | Main merged into issue 644's branch after #550's merge-script part landed (pull request 642): the rows of both sides are kept, #550's (already on main) before #644's, and their line counts are each side's own file at the time; the Registry and adapters sentence on the settings file names both new keys, `ci_wait` and `background_checks`; this row's count is the merged file's | #644 | 1447 |
| 2026-12-02 | Registry and adapters | `ros2_colcon` bounds its tests (issue 643): the settings bullet names `pytest_timeout` (one pytest test, default 1200 s, through a pytest plugin that sets a default only where nothing else does) and `test_layer_timeout` (one layer's `colcon test`, default 14400 s, its process group ended by `run_bounded.py`), the missing-pytest-timeout warning (in `validate` and at test time, never a failure), and that `single_project` lists both as unused | #643 | 1377 |
| 2026-12-02 | Change log | Main merged into issue 643's branch after #644 part 1 landed (pull request 647): the rows of both sides are kept, #644's two (already on main) before #643's, and their line counts are each side's own file at the time; the Registry and adapters sentence on the settings file names `background_checks` and then the two test limits; this row's count is the merged file's | #643 | 1456 |
| 2026-12-02 | Merge gate, Rules, Decision register | The workspace's CI (`validate.yml`) runs on a push to `main`, daily and by hand, never on a pull request (issue 550, the triggers part): the Merge gate says so and that `ci_wait=wait` no longer works for the workspace unless the pull-request trigger returns; the Rules paragraph and the Hooks row say a `CI` row is caught after the merge; the 0004 and 0005 register rows carry the ADR notes' new wording | #550 | 1375 |
| 2026-12-02 | Change log | Main merged into issue 550's branch after #644 part (a) landed (pull request 647): the rows of both sides are kept, #644's (already on main) before #550's, and their line counts are each side's own file at the time; this row's count is the merged file's | #550 | 1454 |
| 2026-12-02 | Change log | Main merged into issue 550's branch again after #643 landed (pull request 650): the rows of both sides are kept, #643's two (already on main) before #550's, and their line counts are each side's own file at the time; this row's count is the merged file's | #550 | 1464 |
| 2026-12-02 | Registry and adapters | `ros2_colcon`'s `setup --distro <x>` runs the tool's `add-distro <x> --yes` only once the tool's `status --json` says the root has a directory per distro (issue 652 part 1): a flat root whose `resolved/` is gone read as one by its resolved files, and the move ran unasked; the tool-route bullet says so, and the detail is in `docs/manifest/design.md` and the adapter's header. The section grows by 1 line | #652 | 1458 |
| 2026-12-02 | Change log | Main merged into issue 652's branch after #550's triggers part landed (pull request 651; merge commit aca0bb16 of main ccd6c96a, row added later in part 2): the rows of both sides are kept, #550's three (already on main) before #652's, and their line counts are each side's own file at the time; this row's count is the merged file's at aca0bb16 | #652 | 1466 |
| 2026-12-02 | Change log | Issue 652 part 2: no section of this document changes. The defects and untrue sentences are fixed where they live: the `ros2_colcon` adapter (an unreadable flat `layers.txt`, a `.worktree-repos` that is not a regular file, a relative `--manifest` that is no file, a stopped move before "set up already"), registration (a root inside a system the tool set up, a directory named like a location, one URL rule; the dry run checks the location's form only), onboarding with several distros, and `docs/manifest/design.md` | #652 | 1468 |
| 2026-12-02 | Documentation layers | The Direction row follows the roadmap: six paths, the manifest tool as Path 6 with a line table of its own and no checks yet, Paths 1 to 4 and 6 with a table | #657 | 1467 |
| 2026-12-03 | Change log | Main merged into issue 657's branch after #652 part 2 landed (pull request 658): the rows of both sides are kept, #652's two (already on main) before #657's, and their line counts are each side's own file at the time; this row's count is the merged file's | #657 | 1470 |
| 2026-12-03 | Sessions and roots, Documentation layers | Sessions and roots points at the cross-CLI integration design, a part with its own design and roadmap, and its Target (decided, not built) gains the owner's three moves to CLI-neutral locations (workspace location file, skills folder, startup hook context), which change ADR-0016 decision 7 and ADR-0018 decision 2 when built, the decision record to follow with the implementation; the Direction row and the Documentation layers text count seven paths, cross-CLI being Path 7 | #661 | 1482 |
| 2026-12-03 | Identity | Codex and `agy` read `AGENTS.md` directly: `CODEX.md` and the Gemini CLI adapter are retired, their worktree and identity notes now in the CLI compatibility guide; Claude Code and Copilot keep adapter files. ADR-0006's list of adapters is left as recorded | #661 | 1484 |
| 2026-12-03 | Identity | Review fix: a session without the phase tool is a Codex or `agy` session (was "Codex or Gemini"), the Gemini CLI adapter being retired | #661 | 1485 |
| 2026-12-03 | How it works, Review loop and timeline | Review fix: the two remaining "Codex or Gemini" mentions of a session walking the phases by hand read Codex or `agy` | #661 | 1486 |
| 2026-12-02 | Background checks | Issue 644 part (b): the first check, `done_not_closed`, moves from `Target` to `Now` (one bullet: the item readers, git-only evidence across every repo with `_root` outside the backstop, the read-only wrapper, verified citations, the per-item time bound, state and `mark-wrong`); the contract bullet names `BG_DEADLINE` and the finding field checks (evidence entries, `first_seen` a real date). The section grows by 8 lines, to 82 | #644 | 1456 |
| 2026-12-02 | Change log | Main merged into issue 644's branch after #643 landed (pull request 650): the rows of both sides are kept, #643's two (already on main) before #644's part (b) row, and their line counts are each side's own file at the time; the Background checks section is unchanged by main and stays 82 lines; this row's count is the merged file's | #644 | 1466 |
| 2026-12-02 | Change log | Main merged into issue 644's branch again after #550's triggers part landed (pull request 651): the rows of both sides are kept, #550's three (already on main) before #644's two, and their line counts are each side's own file at the time; this row's count is the merged file's | #644 | 1475 |
| 2026-12-02 | Change log | Main merged into issue 644's branch a third time after #652 landed (pull request 655): the rows of both sides are kept, #652's one (already on main) before #644's three, and their line counts are each side's own file at the time; this row's count is the merged file's | #644 | 1478 |
| 2026-12-03 | Change log | Main merged into issue 644's branch a fourth time after #652 part 2, #657 and #661 landed: the rows of both sides are kept, main's eight (already on main) before #644's four, and their line counts are each side's own file at the time; this row's count is the merged file's | #644 | 1499 |
| 2026-12-04 | Background checks, Documentation layers, Open questions | Issue 644 part (c): the sit-rep's read of the results moves from `Target` to `Now` (one bullet: `sitrep_background.sh`, what it reads and ignores, the 48-hour stale limit, new findings never cut, cleaned text, the `mark-wrong` offer printed, never run); the Direction row names the nightly results as an input to the sit-rep, the Measures row a background check's three counts; OQ-3 notes those counts as a first measure for background checks only. The Background checks section grows by 6 lines, to 88, past the 60-line prompt: its detail is in the scripts' headers and `.agent/knowledge/background_checks.md` | #644 | 1506 |
| 2026-12-04 | Background checks | Issue 644 part (d): the nightly timer moves from `Target` to `Now` (one bullet: the fixed unit names, one pair per machine, `background_checks_timer.sh` install, `--enable`, remove and status, off until `--enable`, `Persistent=true`, the recorded `PATH`, no `After=`, `KillMode=mixed`, `TimeoutStartSec` of the run limit plus 600, `TimeoutStopSec=240` from the runner's three graces and its new 60-second cap on the snapshot retaken after a signal, the residual stop during `adapter repos` alone, no probe or check started after a signal, `remove` refusing when the user manager does not answer, units machine-local and never tracked); the `Target` block held nothing more and is removed; the intro says the four pull requests in the past tense. The section is 94 lines, past the 60-line prompt: the timer's mechanics are in the script's header and the knowledge note's "Running it nightly", and the bullet keeps what the parts must agree on | #644 | 1513 |
| 2026-12-02 | Sessions and roots | An optional status line in the user tier (issue 649, owner: registered folders only): `user_tier_install.sh --status-line` records the opt-in, adds `statusLine` when the user has none and two rules for `agent_status.sh`; the `SessionStart` hook prints the instruction text in the workspace checkout and under registered roots on an opted-in machine and nowhere else, so ADR-0016 decision 6 stands unchanged; the live check's result on compaction, resume and sub-agents. The hook bullet's "prints nothing outside every registered root and the workspace checkout" stays true. Sessions and roots grows by 18 lines, past the 60-line prompt already: the mechanics stay in the `user_tier_install.sh` header and the four scripts' headers | #649 | 1388 |
| 2026-12-02 | Change log | Main merged into issue 649's branch after #644 part (a), #643 and #550 landed (pull requests 647, 650 and 651): the rows of both sides are kept, main's seven (already on main) before #649's, and their line counts are each side's own file at the time; this row's count is the merged file's | #649 | 1484 |
| 2026-12-02 | Sessions and roots | The status line bullet: `agent_status.sh` decides the scope by the session's folder, which the draw script records once in scope, not by the shell's current folder (round 1 review of issue 649) | #649 | 1486 |
| 2026-12-04 | Change log | Main merged into issue 649's branch again after #652, #657, #661 and #644 parts (b) to (d) landed: the rows of both sides are kept, main's fifteen (already on main) before #649's, and their line counts are each side's own file at the time; this row's count is the merged file's | #649 | 1536 |
| 2026-12-04 | Background checks | Issue 700: `test_suite` clones its default branch anonymously from the public address (from the origin through `extract_gh_slug`; none: skipped) in the clean environment, bounded, instead of copying the main checkout; the runner's fetch bullet becomes "Nothing fetches", `BG_FETCH` gone. Detail stays in the knowledge note | #700 | 1557 |
| 2026-12-04 | Review loop and timeline, Merge gate | The host's full local pass is dropped (owner, 2026-12-04: "Drop it now"): no pass before the push, before the merge question or on the merge answer, no trial merge; the manifest tool's suite moves to the dispatched pass that changes the tool; the Merge gate says the workspace's `never` rests on CI on `main` and the nightly check, shown in the sit-rep | #696 | 1559 |
| 2026-12-04 | Background checks | Issue 694: `test_suite` runs a project's own command from its `test_suite_*` settings (command, repo, branch, timeout, grace), with `XDG_RUNTIME_DIR` added to its environment; the isolation text says what that reaches. `describe` gets the root, and a check may ask for its own grace (at most 90 s). Detail and the command's contract stay in the knowledge note | #694 | 1575 |
| 2026-12-04 | Background checks | Issue 706: the backstop's reason adds "; if another process (a pull, a merge) made the change, a re-run clears it" (not retried: a pull or merge in the main checkout during the nightly run fails the check that was running). The TERM that stopped the first nightly runs came from a test stub matching any runner by command-line shape; the stubs now match their sandbox's exact path (no design change) | #706 | 1562 |
| 2026-12-05 | Documentation layers, Registry and adapters | The manifest tool lives in a repository of its own, with its history (#674): an external dependency installed by `make install-repos-manifest`, that repository a project of its own (registered where it is worked on) with its own goals, design and roadmap, no longer a part of the workspace, so ADR-0022's rule for parts does not apply to it; the copy in `tools/repos-manifest` and the Direction pointer row for its roadmap stay until #675 removes them, and the links into the copy's docs until #675 points them at the tool's repository; the Rules project-names exception for the copy's prose is moot once the copy goes. The part-citation example becomes `docs/manifest/design.md#<section>`; ADR-0022 gains a Status note that its `tools/repos-manifest` example is a historical path | #674 | 1586 |
| 2026-12-05 | Registry and adapters, Rules, Review loop and timeline, Merge gate | The workspace installs the manifest tool from its own repository at the version pinned in `.agent/repos-manifest.version` (a git tag, `git+https://github.com/rolker/repos-manifest@v<version>`; the stamp depends on the pin, and `make install-repos-manifest` always runs the install; `REPOS_MANIFEST_SRC` installs a local checkout editable), and the copy in `tools/repos-manifest` is removed with its Direction pointer row; the links go to the tool's repository. The `ros2_colcon` adapter refuses a tool older than its version floor (`_RC_MANIFEST_MIN_VERSION`, 0.1.0), naming `make install-repos-manifest`. CI's tool test job goes (the tool's repository runs it on every pull request), and dispatched passes no longer run the tool's suite. The workspace suites that run the tool use an installed one: CI's Lint and adapter-contract jobs install it at the pin, and the nightly check passes the main checkout's venv Python (`REPOS_MANIFEST_TEST_PYTHON`); `register_project.sh --manifest` makes the same tool check, a dry run too. The Rules project-names row says, in the owner's words, that it covers the projects the workspace serves, not its dependencies, and loses the copy's prose exception | #675 | 1600 |
| 2026-12-07 | Sessions and roots, Registry and adapters, Instruction layers | Docs drift (#402 part 1): the registry passage now says `register_project.sh` names both types when it detects one (`ros2_colcon` for a root with `configs/manifest`, `.repos-manifest` or a `bootstrap_url`, else `single_project`, lines 825-829), a known gap against ADR-0011, and the type-name grep finds that detection too; the `_WORKSPACE_ONLY_SYNC_TYPE` citation is `adapter` line 90 (twice); `register_session_root.sh` is said to take the manifest options it passes on (`--manifest`, `--manifest-path`, `--manifest-ref`, `--distro`, `--distro-dirs`, `--role`, `--with`, `--fetch-from`); Table 1's line citations, and those of the two scripts checked beside it, are re-derived; the `AGENTS.md` and `CLAUDE.md` sizes are as of today (200 and 46 lines). No other statement changes. Registry and adapters grows by 8 lines to 254, past the 60-line prompt: the type detection stays in the `register_project.sh` header, and the inventory tables are cut back once #295 is decided, as the section says | #402 | 1609 |
| 2026-12-07 | Rules | New row: every script in `.agent/scripts/` has a header per `.agent/knowledge/script_header_convention.md`, checked by the `script-header-check` hook (`generate_script_reference.sh --check`); the script reference becomes generated from the headers in part 2 | #711 | 1611 |
| 2026-12-07 | Decision register | Docs drift (#402 part 2), from the 2026-10-27 audit: all 24 Re-examined cells set to `yes 2026-12-07`, each standing checked against its ADR and the code; no Standing value changed, only wording: 0001 says accepted ADRs are superseded rather than edited, beyond what ADR-0008 permits; 0006 notes (2026-12) that the Gemini CLI adapter was retired in #661 and Codex and `agy` read `AGENTS.md` directly, its Section now Instruction layers; 0009 notes (2026-12) that repos-manifest is installed into the `.venv` by `make install-repos-manifest` at the tag pinned in `.agent/repos-manifest.version`, not listed in `requirements.txt`, its Section now Registry and adapters; 0011's Standing says `--project` selects a registered project by name, and without it `--from <dir>`, else the cwd, inside a registered root or its `worktrees=` folder, notes the `register_project.sh` type-detection gap, and says a `ros2_colcon` project's build and test come from colcon, not its settings file; 0017 says it is scoped by ADR-0022; 0021 notes (2026-12) that the script also takes the manifest setup options (#503, #615, #625). No section grows | #402 | 1612 |
| 2026-12-07 | Rules | Issue 711 part 2: every script has its header, the pending list is gone, and `script_reference.md` is generated from the headers, so the script-header row loses its pending-list trigger and its "until part 2" sentence; the hook runs on every commit (`always_run`), so a commit that only deletes a script is checked too. The header lines the scripts gained move the line citations of Registry and adapters (`register_project.sh`, Table 1, the no-branch list) and of the records passage (`progress_append.sh`), re-derived from the code; the `merge_pr.sh` citations of the records passage were already off on main and are left for a docs-drift pass | #711 | 1613 |
| 2026-12-08 | Research and inspiration | New section. Now: the research and inspiration-tracker skills, their digests and where each runs. Target (decided, not built, #723): one set of skills for every root, writing to the workspace repository or the project's home repository (#726); a private folder per root, named by a per-machine setting (proposed default outside the workspace's and every project's repositories; the private folder may be a repository of its own, and the private-source list kept inside it); private material read only when asked and made public only on the owner's yes; public text about others' work is diplomatic; tracked sources include forge accounts and websites; new sources are suggested, never added unasked; summaries on request and at the end of a run. Section is 72 lines, past the 60-line prompt: the detail is in the implementation issues (#726, #728, #729, #730), and the Target is design for something not built, so it stays | #723 | 1688 |
| 2026-12-08 | Registry and adapters, Decision register | The manifest tool is installed from PyPI, `repos-manifest==<version>` at the pin in `.agent/repos-manifest.version` (now 0.2.0), by `make install-repos-manifest` and by CI's Lint and adapter-contract jobs, in place of the git tag; the install paragraph loses "a git tag until the tool is on PyPI", and the ADR-0009 row says "the version pinned", from PyPI, its Re-examined cell unchanged. The row of 2026-12-05 stays as history. No section grows | #724 | 1616 |
| 2026-12-08 | Change log | Main merged into issue 724's branch after #723 landed (pull request 732): the rows of both sides are kept, #723's (already on main) before #724's, and their line counts are each side's own file at the time; this row's count is the merged file's | #724 | 1690 |
| 2026-12-08 | Worktrees | The records lookup exists (issue 393, first pull request): mechanism 1 of the Target says `records_root`, with `records_dir` and `records_file`, is the one place that names an issue's records path and lists the scripts that ask it, that its answer is still the checkout's top until the settings are read (the second pull request), and that `merge_pr.sh` reads the committed copy inside the pull request's checkout; the Records bullet lists `worktree_create.sh --workflow`'s scaffold among the paths through the records gate instead of among those it does not cover. Worktrees grows by five lines and stays past the 60-line prompt: the mechanics stay in the header of `_resolve_work_plans_dir.sh`, so no detail moves | #393 | 1696 |
| 2026-12-08 | Research and inspiration | Issue 729 builds the private folder: the private-folder and private-stays-private bullets move from Target to Now, "Proposed:" dropped (the default path, the private list in the folder); the Now bullet that both skills have no private place is rewritten; Now names `private_folder.sh`, the `check-private-sources` hook and the `gh_create_pr.sh` and `gh_create_issue.sh` checks, and their limits (sources only, workspace commits only); a parent root's folder is the `private_folder=` field of its registry line, since it has no settings file; the folder lookup's refusals are named (a folder in a root's repository, a folder holding a checkout of one, a folder another root uses, a link into a checkout or to a folder holding one). Section is 74 lines, past the 60-line prompt: the detail is in `.agent/knowledge/private_research.md` and the skills, and the rest of the Target is for #726, #728 and #730, so it stays | #729 | 1700 |
| 2026-12-08 | Worktrees, Registry and adapters, Research and inspiration | A project's home repository (issue 726): the Worktrees Target gains the rule that project-wide records go to the home repository (or a record about one repository to that one, the caller's choice), the setting `home_repo` and `records_home_root`, which resolves it through `adapter repos` with `--from` the calling directory (the main checkout's adapter, so a branch's adapter change is seen only after the merge) and refuses every miss naming the setting, a link outside the root and a linked worktree included; the home checkout of a `ros2_colcon` root is under the root, and how a caller commits there is the caller's. Registry and adapters lists `home_repo` among the settings and in `single_project`'s unused list, and names `records_owner` as the one step that says which project owns a directory. Research and inspiration's "decided in #726" becomes the rule, and "keeps no public digest" now waits on the research skill writing there (#728). Worktrees grows by 20 lines, Registry and adapters by 9 and Research and inspiration by 2, all three already past the 60-line prompt: the mechanics stay in the header of `_resolve_work_plans_dir.sh`, so no detail moves | #726 | 1728 |
| 2026-12-08 | Worktrees | The home lookup's unset rule (issue 726, review round 2): a root registered at a linked worktree with `home_repo` unset is refused like a `home_repo` naming a linked worktree, since the home is a repository's main checkout; a `single_project` root there, or at a folder that is not a repository's top, is told to register its repository's main checkout, not to set `home_repo`. Worktrees grows by 1 line | #726 | 1730 |
| 2026-12-08 | Worktrees | The home lookup from a parent root's own folder (issue 726, review round 3): `records_home_root` runs the default instance's `adapter repos` with `--from` that instance's root, not the parent's folder. Worktrees grows by 1 line | #726 | 1736 |
| 2026-12-08 | Worktrees | The home lookup from a parent root's `worktrees=` folder (issue 726, review round 4): it belongs to the parent root, so `records_home_root` runs the default instance's `adapter repos` with `--from` that instance's root, as from the parent's own folder; the adapter's guard does not refuse a `worktrees=` folder under the workspace, so the sentence saying it does is dropped. Worktrees grows by 1 line | #726 | 1738 |
| 2026-12-09 | Worktrees, Merge gate, Research and inspiration | Research and inspiration-tracker run for every root (issue 728): "one set of skills for every root" and the owner's summaries move from Target to Now, the clause about a project's other repositories staying in Target; the Now `research` bullet no longer sends a root that is not a git repository to the inbox (only a refused home lookup does), and the tracker's bullet gives its records place per root (the host's decision, open to the owner's veto); the private-sources bullet names the skills' own check before a project-repository commit; the sit-rep line says it reads no project digest yet. Worktrees: a project's research or inspiration-tracker skill worktree is of its home repository, and `worktree_remove.sh --path` takes one. Merge gate: `merge_pr.sh` asks the home repository's origin too and merges only those skills' pull requests from it. Worktrees grows by 7 lines, Merge gate by 5 and Research and inspiration by 9, all three already past the 60-line prompt: the mechanics stay in the headers of `worktree_create.sh` and `merge_pr.sh` | #728 | 1760 |

## Glossary

**Now**

Status: `decided`

One line per term, in plain words, for a reader who has never seen the workspace. A term is here if it
appears in a situation report or a checkpoint, except the eight phase names (`review-issue`,
`plan-task`, `review-plan`, `implement`, `review-code`, `publish`, `triage-reviews`, `merge`). Those are
the workflow, not vocabulary, and are described in order in
[Review loop and timeline](#review-loop-and-timeline). The terms and their definitions were settled
with the owner on 2026-10-09 (C6).

Our own terms:

- **phase**: one of the eight steps an issue passes through (names and order in the Review loop section).
- **round**: one pass of a review phase. Round 2 is the re-review after fixes.
- **convergence**: rounds converge when each finds fewer must-fix items than the last. When they stop
  converging the loop steps back.
- **checkpoint**: a point where the loop stops for an answer (after the plan, before publish,
  before merge). The owner answers the ones that touch his goals and every merge; the host answers
  the rest under his standing rules.
- **progress timeline**: the per-issue file where the loop records each step and decision, so a new
  session can see what happened without re-reading the chat.
- **Integrated Review**: the entry `triage-reviews` writes, with all review sources combined into one
  list of findings and a verdict on each.
- **must-fix / suggestion**: a review finding that blocks the next phase, versus one the implementer may
  take or leave with a reason.

Standard terms:

- **stage gate**: work passes through fixed phases, and a check at each boundary decides whether it goes
  on. Our loop is one.
- **Definition of Done**: the agreed list of what must be true before work counts as finished. Ours is
  the principles "A change includes its consequences" and "Verify before claiming".
- **proposal status**: the labels a proposal carries through its life. Kubernetes uses provisional,
  implementable, implemented; our ADRs use proposed, accepted, superseded; this document uses decided,
  decided not built, decided not proven, proposed, open.
- **ADR, Architecture Decision Record**: a short dated note recording one decision, its context and its
  consequences. It is a record of history, not the current picture.
- **spike**: a short, throwaway experiment that answers one question, usually whether an approach works
  or what it would cost, before committing to it. Ours: the plugin spike (#345) and the interop spike
  (Codex and agy as headless phase workers). It is not the same as prior-art research, which reads what
  others did.
- **backlog**: the ordered list of work not yet started. Ours is the roadmap plus the open issues.
- **circuit breaker**: a rule that stops work automatically when it exceeds a budget. We have none; the
  nearest is the review-round limit, `MAX_ROUNDS`.
- **reference versus record**: a reference says what is true now and is kept current; a record says what
  was decided when and is never rewritten. This document is the reference; the ADRs and the progress
  timeline are records.

Left out on purpose: WIP limit and appetite. The workspace has neither: a search of `docs/`,
`.agent/knowledge/`, `AGENTS.md` and the skills finds no use of either as a workspace term.
