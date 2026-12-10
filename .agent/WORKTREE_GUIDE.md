# Git Worktree Guide

**Purpose**: Enable parallel development through isolated working directories. Each
worktree has its own branch, uncommitted changes, and build artifacts — completely
separate from the main workspace.

## Quick Start

`--type` is **optional** on the worktree scripts (create, enter, remove)
when the current directory already says which checkout you are in: a cwd
under a registered project root derives `--type project --project <name>`,
and a cwd inside the workspace checkout derives `--type workspace` (#317).
An explicit `--type` always wins, and the scripts print what they derived.
Pass it explicitly whenever the session is not already in the checkout you
mean.

```bash
# Infrastructure work (docs, scripts, skills)
.agent/scripts/worktree_create.sh --issue 42 --type workspace
source .agent/scripts/worktree_enter.sh --issue 42 --type workspace
# work, commit, push
.agent/scripts/worktree_remove.sh --issue 42 --type workspace

# Project repo work
.agent/scripts/worktree_create.sh --issue 42 --type project
source .agent/scripts/worktree_enter.sh --issue 42 --type project
# work in the project worktree, commit, push to project repo
.agent/scripts/worktree_remove.sh --issue 42 --type project

# Skill worktrees (no GitHub issue needed)
.agent/scripts/worktree_create.sh --skill research --type workspace
source .agent/scripts/worktree_enter.sh --skill research --type workspace
.agent/scripts/worktree_remove.sh --skill research --type workspace
# research and inspiration-tracker also take --type project (a project's home
# repository, under the project root's worktrees/); onboard-project is project-only

# List active worktrees
.agent/scripts/worktree_list.sh
```

For Codex or any tool that runs each shell command independently, use one of
the execution-safe entry modes:

```bash
WT_PATH=$(.agent/scripts/worktree_enter.sh --issue 42 --type workspace --print-path)
# WT_PATH is just the resolved path; it does not change directories:
git -C "$WT_PATH" status

eval "$(.agent/scripts/worktree_enter.sh --issue 42 --type workspace --shell-snippet)"
```

## Worktree Entry

Skills that auto-enter a worktree (currently `/start-task`; potentially others
in the future) use `Bash cd <path>`, not framework-native worktree-entry tools.
Native tools that key off `git worktree list` (e.g. Claude Code's
`EnterWorktree`) only accept worktrees of the *current* repo, so they reject
project worktrees from a workspace session — the workspace and project are
separate git repos. Using `cd` uniformly avoids a mode-dependent branch in
entry skills and keeps behaviour consistent regardless of which repo owns the
worktree.

- **Exit a worktree**: `cd -` returns the session to the previous directory.
  Any `cd` works; the worktree stays on disk.
- **Delete a worktree**: `.agent/scripts/worktree_remove.sh --issue <N> --type
  <type>` (or `--skill <name> --type workspace`). `make merge-pr PR=<N>` also
  removes the worktree as part of the merge flow.
- **Running the scripts from inside a worktree**: `.agent/scripts/` there is
  the worktree's own copy, and the four worktree scripts still take the
  workspace's main checkout as their root (the one git names for their
  location, `wt_main_root`): they make, find, list and remove worktrees where
  the main checkout keeps them and read its registry. Where git names no
  workspace checkout for them they refuse and do nothing. A worktree's copy
  can remove that worktree itself, run with the shell outside it (removal
  from inside the worktree is refused).

## Why Worktrees?

Git worktrees create separate checkouts of the same repository:
- Each worktree is a separate directory
- Each has its own branch, builds, and uncommitted files
- All worktrees share the same git history
- No conflicts between concurrent agents

## Directory Structure

Worktrees live under whichever root owns them (issue #265). The workspace's
own worktrees stay inside the workspace checkout; a registered project's
worktrees live under that project's own root, wherever it is on disk:

```
agent_workspace/
├── worktrees/
│   └── workspace/                 # Workspace repo worktrees
│       └── issue-workspace-42/
│           └── ... (workspace files)

/anywhere/on/disk/<registered-root>/   # e.g. ~/src/boat_sim, ~/shore_tools/rolling
└── worktrees/                         # <root>/worktrees/ by default; a
    └── issue-<name>-42/               # registry `worktrees=` field overrides
        └── ...                        # the location per project
```

`registry_worktree_dir` (`.agent/scripts/_project_registry.sh`) is the single
source of truth for where a project's worktrees live: a registered name
resolves to its own root (or its `worktrees=` override); an unregistered name
is refused with the registration command (issue #265 part 4: only a registered
project has worktrees). A project root need not be a git repository (a
plain directory holding clones, issue 503); each repo a worktree is made of
must be the top of its own git repository (not a directory inside an
enclosing one), and `worktree_create.sh` refuses one that is not before it makes
anything (a single-repository project's one repo is its root). On first
worktree creation under a registered root that is a git repository, the
workspace appends `worktrees/` to that root's own
`.git/info/exclude` (never a tracked file) so the worktree dir never shows up
in the project's own `git status`. Type-specific markers are the adapter's
job (ADR-0012): the `ros2_colcon` adapter's `worktree_env` verb writes an
untracked `worktrees/COLCON_IGNORE` so colcon never descends into a package
worktree's own colcon workspace(s).

**Retired locations.** Issue #265 part 4 retired the transition fallback
`worktrees/project/<name>/` and the pre-#25 `.workspace-worktrees/` and
`project/worktrees/` shapes: no script finds, enters, removes or counts a
worktree there any more. `worktree_list.sh` and `make dashboard` still show a
workspace worktree git has under `.workspace-worktrees/`, as `[retired]`
(never `main`), and count it in no total. `make validate` and `make dashboard` warn while
`worktrees/project/` or `.workspace-worktrees/` holds a checkout, and while
`project` itself is not registered (which covers `project/worktrees/`; a
registered `project` root's `worktrees/` is its own worktree dir). Remove
such a worktree with `git -C <its repository> worktree remove <path>` and
recreate it under the project's root.

## Worktree Types

### Workspace Worktrees

For infrastructure changes: `.agent/`, `docs/`, `.claude/skills/`, `Makefile`, etc.

```bash
.agent/scripts/worktree_create.sh --issue <N> --type workspace
```

- Created in: `worktrees/workspace/issue-<slug>-<N>/`
- Git worktree of the **workspace repo**
- Branch: `feature/issue-<N>` in the workspace repo (or
  `feature/issue-<N>-<description>`)
- PRs target the workspace repo
- `feature/issue-<N>-backport-<base>` is reserved for a backport of issue
  `<N>`'s merged work to the branch `<base>`: its timeline lives in
  `.agent/work-plans/issue-<N>/backport-<slug>/` instead of the issue's
  folder (`records_backport_sub`, `_resolve_work_plans_dir.sh`). Never start
  an ordinary branch's description with `backport-`. The same holds in a
  project repo.

### Project Worktrees

For changes to a project repo registered in `.agent/projects.local`.

```bash
.agent/scripts/worktree_create.sh --issue <N> --type project
```

- Created in: `<registered root>/worktrees/issue-<slug>-<N>/` (or the root's
  `worktrees=` override)
- Git worktree of the **project repo**
- Branch: `feature/issue-<N>` in the project repo
- PRs target the project repo with `-R <project-remote>`

### Where a New Branch Starts

A new branch, for an issue or a skill and in every repo of the worktree,
starts from that repo's default branch as origin has it (`origin/<default>`,
fetched first), whichever branch the invoking checkout is on, and is not
set to track it (the first `git push -u` sets the upstream). Every fetch
worktree creation makes (that one, the branch itself, a parent branch)
never asks for credentials (`GIT_TERMINAL_PROMPT=0`) and is ended after
`WT_FETCH_TIMEOUT` seconds (default 60) where `timeout` is installed.

Before a new issue branch is made, origin is asked whether it already has
it (or, with `--parent-issue`, the parent branch), and the answer is one of
three: it has it, it does not, or there is no telling: a timeout, or any
failure that leaves the question open, unreachable origin included. A
branch origin has is checked out from `origin/<branch>` with its upstream
set to it (also in a `--single-branch` or `--depth` clone, whose fetch
settings are left as they were); if that checkout fails, creation stops
and the branch it made is removed. In such a narrowed clone `@{u}` does
not resolve, since no fetch setting maps `origin/<branch>`, so `git status`
shows no ahead/behind count there; `git pull` and `git push` still work. On "no telling" creation stops, saying
why, since a branch started then could diverge from one on origin: nothing
is made in that repository, and in a project worktree of several
repositories the ones already added are rolled back. Retry when origin
answers, or pass `--allow-unverified-branch` to start the branch anyway
(working offline): the warning then says what is at risk. A skill
worktree's branch is named with a timestamp when it is made, so origin is
not asked about it, and a skill worktree is created offline without the
flag.

When the default-branch fetch fails, the local default branch is used,
with a warning that says why; when no default branch resolves, creation
stops and suggests `git remote set-head origin -a`. Only `--parent-issue`
(below) starts a branch elsewhere. An existing branch, local or on origin,
is checked out as it is; when its parent branch is then not on origin, or
origin cannot say, a warning gives the reason, says that a draft PR opened
by `--plan-file` targets the default branch, and how to retarget it (the
workspace and project types alike).

## Naming Convention

| Mode | Directory name |
|------|----------------|
| Issue | `issue-<repo_slug>-<N>` |
| Skill | `skill-<repo_slug>-<YYYYMMDD-HHMMSS>` |

`<repo_slug>` is auto-detected from the remote URL (e.g., `workspace`, `myproject`).
For registry-selected projects (see below) the registry name is used instead.
Use `--repo-slug` to override.

## Disambiguation

An explicit `--type` is never ambiguous. When it is omitted, the scripts
derive it from `$PWD` through the registry (longest-prefix ancestor match,
registered roots checked before the workspace checkout), so the answer is
still deterministic — it just depends on where you are. If the cwd is
neither, the scripts refuse rather than guess.

For multiple registered projects, use `--project`:

```bash
.agent/scripts/worktree_create.sh --issue 42 --type project --project <name>
source .agent/scripts/worktree_enter.sh --issue 42 --type project --project <name>
.agent/scripts/worktree_remove.sh --issue 42 --type project --project <name>
```

On `worktree_create.sh`, `--project <name>` selects a registered project from
`.agent/projects.local` (issue #227); the worktree is created under that
project's own root (`registry_worktree_dir`, issue #265) so `enter`/`remove
--project <name>` find it by the same key. Without `--project`, the registered root the
current directory is in is used, else the one registered project; with several
registered and none found from the directory, the script refuses and lists them (a
`project/` checkout in the workspace is never used, issue #265 part 4). Parent roots
(registry pseudo-type `project`, issue #265) are never auto-selected;
`--project <parent>` resolves to the parent's `default_instance`, else its
only instance, and the worktree is keyed by the instance name.

`--repo` remains accepted as a silent alias for `--project` on all three
worktree scripts.

For multiple worktrees of the same type with different repo slugs, use `--repo-slug`:

```bash
source .agent/scripts/worktree_enter.sh --issue 42 --type workspace --repo-slug workspace
```

## Package Worktrees (`ros2_colcon`, ADR-0012)

For a hosted `ros2_colcon` instance, worktree one or more package repos inside
one layer instead of the whole hosting dir. Nothing is inferred — layer,
package repos, and issue are all explicit:

```bash
.agent/scripts/worktree_create.sh --type project --project shore_tools-jazzy \
    --issue acme/sonar_driver#111 \
    --layer platforms --package-repos sonar_driver,sonar_msgs
```

- `--issue` **must** be the qualified `owner/repo#N` form for a package
  worktree (a bare number is a usage error — the qualified ref is how
  `worktree_repos` tells the issue's own repo from its siblings).
- `--package-repos` takes package-repo **directory names** (what
  `.agent/scripts/adapter repos` prints), not ROS package names.
- `--layer`/`--package-repos` are creation-only, like `--branch`/`--plan-file`
  (see the SKILL.md compatibility note below); re-entry and removal use the
  qualified `--issue owner/repo#N --type project --project <name>` form only.
- Branch names: the repo that owns the issue gets `feature/issue-<N>`; every
  other named repo gets `feature/<repo>-issue-<N>` (e.g.
  `feature/sonar_driver-issue-111` in `sonar_msgs`).
- Base branch (issue 429): a new owning-repo branch always starts from a
  base, `--base <branch>` or else the project's pin of that repo
  (`adapter repo_pin`), as origin has it; a pin that is no branch, or an
  origin that lacks the base or does not answer, stops creation before
  anything is made. It is never started from origin's default branch by
  omission, and `--branch` is refused for a package worktree. With
  `--parent-issue` the pin is not read: the branch starts from the parent's
  branch, which `base=` records when found. The manifest header records the
  base as `base=`. An owning branch that already exists (locally or on
  origin) needs `--base` naming the branch it started from; it is recorded
  once origin has it and the branch shares history with it, and otherwise
  creation refuses and rolls back. The exception is `--parent-issue`
  (where `--base` is refused): an existing owning branch is accepted, no
  `base=` is recorded (a note says so), and `dispatch_phase.sh base --base
  <branch>` records one later. Sibling repos start from their default
  branch.
- Distro (issue 503 part 3): `worktree_create.sh` asks the adapter's
  `session_distro` first, from the directory it is called from, and the
  header records the answer as `distro=` (a type with no distro, such as
  `single_project`, prints nothing and no field is written). On a
  `ros2_colcon` root with several distros, call it from inside
  `<root>/<distro>/` (a session may start there, ADR-0023); from the root it
  is refused before anything is made. Every adapter call from inside the
  worktree then chooses that distro. A worktree made before the field has
  none and is refused there with several distros, as before.
  `worktree_enter.sh` refuses (exit 3, naming both) to enter a worktree
  whose `distro=` differs from the distro the calling directory chooses
  (ADR-0024); from the root, which chooses none on a root with several
  distros, it enters, and the worktree's own `distro=` decides inside it.
  The header
  reads `# project=<p> issue=<i> layer=<l>[ base=<b>][ distro=<d>]`; fields
  after `layer=` are read unanchored, in any order.
- Directory: `<project root>/worktrees/issue-<project>-<owner>-<repo>-<N>/`
  (under the instance's own worktree dir, issue #265) — cosmetic only. Every
  script that needs project/issue/layer reads the `.worktree-repos` manifest
  header, never this name.
- Untouched sibling packages and lower/other layers are **not symlinked** —
  colcon's own overlay resolves them via the hosted instance's already-built
  installs (design B in the issue #252 plan). No code path in this workflow
  ever falls back to `ln -s`; a `git worktree add` failure on any named repo
  rolls back every repo already added in the same run and hard-stops.
- If the worktree has anything to overlay, `worktree_create.sh` also writes:
  - `env.sh` — sourceable; the entry point for a shell that needs to keep
    the overlay (`source env.sh`).
  - `build.sh` — one-shot `colcon build` wrapper (sources `env.sh`, builds).
  - `test.sh` — one-shot: builds if not yet built, **re-sources `env.sh`**
    so the fresh overlay is on top, then `colcon test` +
    `colcon test-result --verbose`.
  - Both pass `--allow-overriding` to `colcon build`, computed at **run
    time** from `colcon list --names-only --base-paths src` (never
    hard-coded at generation time — this always matches whatever's under
    `src/`, including packages added after the worktree was created).
    Overriding the hosted instance's same-layer install is the entire
    reason a package worktree exists; without `--allow-overriding` colcon
    warns on every build (`colcon-override-check`) and may hard-error in a
    future release.
- `--plan-file` draft-PR creation is not supported for package worktrees (the
  aggregate dir is not itself a git repo); open PRs per package repo by hand.
- A root the manifest tool set up (`repos-manifest init`; issue 503) takes
  the same flags. Its layers are `<root>/<distro>/<layer>` when it was set up
  with `--distro-dirs`, and `<root>/<layer>` on a flat root (set up without
  it, the workspace's default for one distro, issue 625), which holds one
  distro. The base is the pin in the tool's resolved `<layer>.repos`, for the
  distro the directory the call comes from chooses (with one distro set up,
  that one).
  With several distros set up, call `worktree_create.sh --project <name>`
  from inside `<root>/<distro>/`: every adapter call it makes comes from that
  directory, so the pin, the layers and `env.sh` are that distro's; from the
  root it is refused before anything is made, listing the distros. A session
  is still started at the root, so on a root with several distros
  `/run-issue` and `/start-task`, run from that session, cannot make a
  package worktree yet: run `worktree_create.sh` from inside
  `<root>/<distro>/`. See `docs/manifest/design.md`, "The tool
  route". Its environment is `adapter env`, not the tool's
  `<root>/<distro>/setup.bash` (`<root>/setup.bash` on a flat root), which is
  a stub until the tool builds. A lower
  layer not built yet is named in a note when the worktree is made. After a
  package pull request merges, `merge_pr.sh` fast-forwards the root's clone
  when it is clean and on the base; otherwise it fetches only and prints
  "fetched only: <reason>" (no base known, a detached HEAD, another branch,
  or not clean). You can then bring the clone up to date yourself, for example with
  `git -C <clone> pull` once it is clean and on the base. That layer is
  rebuilt by hand until the tool builds.

### Merging Package-Worktree PRs

Each package repo's PR is a normal `gh` PR against its own repo — merge it with
`merge_pr.sh`'s repo-qualified resolution, not the plain `--pr <N>` form (PR
numbers are repo-local, and a package repo is never the workspace or the
registered project's own remote):

```bash
.agent/scripts/merge_pr.sh --pr acme/sonar_msgs#57
# equivalently:
.agent/scripts/merge_pr.sh --pr 57 --repo acme/sonar_msgs

make merge-pr PR=acme/sonar_msgs#57
# equivalently:
make merge-pr PR=57 REPO=acme/sonar_msgs
```

- `--repo owner/repo` (or the equivalent qualified `--pr owner/repo#N`) skips
  the workspace/project auto-detection entirely and queries only that repo.
- The worktree is found by scanning every `.worktree-repos` manifest for an
  entry whose repo and branch match the merged PR — never by parsing the
  worktree's directory name. If the same repo and branch are worktreed under
  more than one registered instance, the merge is refused until you pass
  `--project <name>` to say which worktree it cleans up.
- A head branch GitHub already auto-deleted on merge counts as cleaned up; only
  a branch that is still on origin goes through `push --delete`.
- Merging one package repo's PR does **not** remove the worktree by itself.
  After deleting that repo's remote branch and fast-forwarding its own main
  checkout, `merge_pr.sh` checks every *other* repo named in the manifest for
  an open PR on its branch (`gh pr list`). If any sibling PR is still open,
  the worktree is kept and the blocking repo/branch is printed; the local
  branch just merged stays checked out too, since it's still part of the kept
  worktree. Only once no other named repo has an *open* PR on its branch
  (merged, closed without merging, or never opened all count as "not open")
  does the aggregate worktree (and its local branches) actually get removed,
  via the normal `worktree_remove.sh` preflight-and-remove path.
- The sibling-PR check fails **closed**: if `gh pr list` itself fails for a
  repo (network, auth, rate limit), the worktree is kept — not removed on the
  optimistic assumption that no PR was open — and the message names which
  repo's check failed and why, with the `worktree_remove.sh` command to rerun
  once you've confirmed by hand that repo has no open PR.
- When the worktree is finally removed (no sibling PR open, or none left
  unchecked), `merge_pr.sh` sweeps *every* named repo's local branch, not just
  the one just merged — a repo whose PR merged earlier, while a sibling PR
  was still open, only had its remote branch deleted at the time (its local
  branch was deferred, since it was still checked out). The sweep deletes a
  local branch only when its remote ref is gone *and* git's safe delete
  accepts it; a branch still on origin, or one holding unmerged work (a
  sibling PR closed without merging), is reported and left in place with the
  command to delete it by hand.
- The final banner says what actually happened: cleaned up and synced; merged
  with the worktree kept pending sibling PRs; or merged with cleanup
  incomplete (a failed branch delete, sync, or worktree removal is never
  reported as success).
- The roadmap update (`update_roadmap.sh`) is skipped for a package-repo PR
  with a one-line note — the roadmap file lives in this repo, not the package
  repo, so there's nothing to commit there.
- Both branch shapes are recognized when extracting the issue number:
  `feature/issue-<N>` (the repo that owns the issue) and
  `feature/<repo>-issue-<N>` (every other named repo).

## Draft PRs with Plan File

Pass `--plan-file` to create a draft PR immediately and post the plan as a PR comment:

```bash
.agent/scripts/worktree_create.sh --issue 42 --type workspace --plan-file /tmp/plan.md
.agent/scripts/worktree_create.sh --issue 42 --type project --plan-file /tmp/plan.md
```

If the branch push fails, the script warns, prints the commands to push the branch, open the draft PR and, if the plan file was found, post the plan by hand, and still makes the worktree: the failed push alone does not make it exit non-zero.

## Sub-Issue Worktrees (Stacked PRs)

Use `--parent-issue` to branch from a parent issue's feature branch and target the
draft PR at that branch:

```bash
.agent/scripts/worktree_create.sh --issue 43 --type workspace --parent-issue 42
```

## Troubleshooting

**"Worktree already exists"**: The directory already exists. Use `worktree_enter.sh`
to enter it, or `worktree_remove.sh` to clean it up.

**"Your shell is currently inside this worktree"**: `cd` to the workspace root first:
```bash
cd ~/agent_workspace
.agent/scripts/worktree_remove.sh --issue 42 --type workspace
```

**"No worktree found"**: Check `worktree_list.sh` to see what exists. The slug
may differ from what you expect — use `--repo-slug` to disambiguate.

**`gh pr merge --delete-branch` fails with "main is already used by worktree"**:
`gh` tries to checkout `main` after merging, but the main tree already has it.
Use `make merge-pr PR=<N>` or `gh pr merge <N> --merge` (without `--delete-branch`).

**Branch already exists**: The script reuses an existing local branch, or tracks
the remote branch if one exists.

**A worktree in a retired location is not found**: worktrees under
`.workspace-worktrees/`, `project/worktrees/` or `worktrees/project/<name>/` are no
longer found (issue #265 part 4). Remove one with `git -C <its repository> worktree
remove <path>` and recreate it with `worktree_create.sh`.
