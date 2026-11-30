# Plan: ros2_colcon adapter: call the manifest tool's commands, and register a project from a manifest

## Issue

https://github.com/rolker/agent_workspace/issues/503 (part 1 of 4: the first cut; the pull
request says "Part of #503")

## Context

The issue's text predates the owner's decisions of 2026-11-18. The Issue Review in
`progress.md` replaces its "What to build" and "Acceptance" for part 1, and the Checkpoints
after it bind this plan. Part 1 is the owner's first cut: a directory the tool set up
(`repos-manifest init --distro-dirs`) is registered as one `ros2_colcon` project; its
`setup` and `sync` call the tool's `sync`; building stays colcon per layer until the tool's
`build` lands; and `/run-issue` on a package repository's issue, from a session at that
directory, makes a package worktree that builds against the layers built by hand and goes
on to a merged pull request.

Today every verb finds its files through a few helpers in
`.agent/project_types/ros2_colcon/adapter.sh`: `_rc_manifest_dir` (the directory holding
`layers.txt`), `$mdir/repos/<layer>.repos` (spelled out in `adapter_setup`, `adapter_sync`,
`adapter_validate`, `adapter_repo_pin`), and `_rc_layer_dir` (`layers/main/<layer>_ws`). The
tool's layout (`system.py` on `feature/issue-500`) is `<root>/<distro>/<layer>/src/<key>`,
the unnamed layer's repos in `<root>/<distro>/src/`, and the resolved output in
`<root>/.repos-manifest/resolved/<distro>/` as `layers.txt`, `<layer>.repos` and
`optional.txt` (optional repos by key). Part 1 is a third answer from those helpers.

The owner's root (`~/project11`) is a plain directory holding clones, in no git repository.
Two generic refusals stop `/run-issue` there before a worktree exists (Plan Review finding
1); part 1 relaxes them, which widens the first Checkpoint's "kept to the adapter's few path
helpers" (the second Checkpoint decided it). Every other place on the path was read; the
table below says what each does.

## Approach (part 1)

1. **Calling directory.** `.agent/scripts/adapter` sets one more variable before it sources
   the type: `ACTIVE_PROJECT_FROM="$(cd "${FROM_DIR:-$PWD}" && pwd -P)"`, in both the
   `--project` and the discovery branch (today `_FROM` exists only in discovery). The
   header's list of `ACTIVE_PROJECT_*` gains it. No type knowledge.
2. **The route.** `_rc_route` prints `tool` when `[ -e "$(_rc_root)/.repos-manifest" ]`,
   else `manifest` when `source` is set, else `bootstrap`. The helpers that test
   `ACTIVE_PROJECT_SOURCE` themselves (`_rc_manifest_dir`, `_rc_pin_manifest_dir`,
   `_rc_require_manifest`, `_rc_distro`) ask `_rc_route` instead, so a tool root with a stray
   `source` is on the tool route (and `validate` names the `source`). A `.repos-manifest/`
   the adapter cannot use is an error naming the next step, never another route.
3. **The distro rule, in one place.** `_rc_tool_distro_select` (new, tool route only) sets
   `_RC_TOOL_DISTRO`. The distros are the directories `resolved/<d>/` holding `layers.txt`
   (the tool's stated output; `config.yaml` is not read). Refused first: `resolved/layers.txt`
   directly (a flat system: "set up with `--distro-dirs`; move this one aside and run `init`
   again"). Then: (1) `ACTIVE_PROJECT_FROM` is `$(cd <root>/<d> && pwd -P)` or below it: `d`
   (both sides physical, so a registered path through a link still matches; finding 7);
   (2) else exactly one distro: that one; (3) else refuse, listing them; none at all:
   "nothing resolved yet: run `.agent/scripts/adapter --project <name> setup`". The name must
   match today's `^[a-z0-9_]+$` (it is `/opt/ros/<d>`). `_rc_require_manifest` runs it (every
   verb but `setup`/`sync` calls that first, outside a subshell); `_rc_distro`'s tool branch
   prints `_RC_TOOL_DISTRO`. Every verb follows the rule, `validate` included.
4. **Path helpers on the tool route.** `_rc_manifest_dir` → `<root>/.repos-manifest/resolved/<d>`.
   New `_rc_repos_file <layer>` → `$mdir/<layer>.repos` (tool) or `$mdir/repos/<layer>.repos`
   (both older routes); it replaces the spelled-out path in `adapter_setup`, `adapter_sync`,
   `adapter_validate`, `adapter_repo_pin` and `_rc_validate_manifest_route`.
   `_rc_layer_dir <layer>` → `<root>/<d>/<layer>`, and `<root>/<d>` for `_unnamed`.
   `_rc_is_optional_layer` → false (the tool has no optional layers); new
   `_rc_is_optional_repo <key>` reads `optional.txt`. `_rc_pin_manifest_dir` → nothing to pin
   (the tool replaces `resolved/<d>/` whole by rename; no lock, see Risks).
   `_rc_require_manifest` → its messages name the tool: no `resolved/` distro → `adapter setup`
   (which runs `repos-manifest sync`). It also refuses, by name, a repo key with `/` in any
   resolved `.repos` file (see "Layers").
5. **`setup` and `sync`.** On the tool route both run `_rc_tool_sync` and nothing else: the
   resolver binary check (`_rc_resolver_bin`, "run `make install-repos-manifest`"), then
   `(cd <root> && _rc_nofd <bin> sync --distro <d>)`, or `sync` with no `--distro` when
   nothing is resolved yet (an `init` cut short), refusing for several distros and no choice
   as in step 3. The tool's output and exit status pass through (0; 1 for a failed
   non-optional repo or any refusal; 128+n on a signal). The adapter adds no pull, fetch or
   `vcs`. When `layers.txt` differs before and after, `sync` prints today's "existing package
   worktrees keep their old env.sh; recreate them". A root with no `.repos-manifest/`, no
   `source` and no bootstrap URL is today's bootstrap refusal; its message gains one line:
   "Or set the root up with the manifest tool: in <root>, run `<bin> init <manifest>
   --distro-dirs --distro <distro> [--role <role>]`, then register it".
6. **`build` and `test`.** Unchanged loops over the routed layers. On the tool route colcon
   also gets `--base-paths src`, placed before `--cmake-args` (which takes the rest), so the
   unnamed layer, built in `<root>/<d>`, does not take in the named layers below it. The
   header says `build` is interim until `repos-manifest build`, and that it stops at the
   first failing layer (finding 8; the by-hand steps below use `--continue-on-error`).
7. **`validate` on the tool route.** `_rc_require_manifest` and the distro rule; then per
   layer: its `.repos` file must exist; every key in it that `optional.txt` does not name must
   be a directory `<layer dir>/src/<key>`. It fails, naming the fix, on a second record:
   `role=` or `distro=` on the registry line, or `source`, `source_ref`, `source_path` or
   `bootstrap_url` in the settings file (`project_setting.sh unset <name> <keys>`). Success:
   "✅ ros2_colcon checkout matches the tool's last resolve for distro <d>
   (.repos-manifest/resolved/<d>); the manifest itself was not read again (there is no
   `repos-manifest status` yet)".
8. **`env`, `repos`, `repo_pin`, `worktree_repos`:** no code change; they read the routed
   helpers. The pin is the `version` in `resolved/<d>/<layer>.repos`, never `state.yaml`.
9. **`worktree_env` names a lower layer that is not built** (finding 5, every route): in its
   loop over the layers below the target, a layer whose `install/` directory is missing gets
   one line on stderr, "NOTE: layer <l> is not built (<dir>/install missing); this worktree's
   build will not find its packages until it is". stdout, which `worktree_create.sh` writes
   into `env.sh`, is unchanged, so every `assert_eq` on it holds.
10. **Registration.** `register_project.sh` line 623 becomes
    `elif [ -d "$PROJECT_ROOT/configs/manifest" ] || [ -e "$PROJECT_ROOT/.repos-manifest" ] || set_value bootstrap_url ...`,
    and its header (lines 32–36) says so. `registration.conf` keeps its values; its comment
    says a tool root exists already, so registration runs no `setup`.
11. **`worktree_create.sh`: a project root need not be a git repository** (finding 1,
    generic). Lines 545–549 refuse only a root that is not a directory. After the manifest
    is resolved (`REPO_LINES`, before line 755 and so before any directory is made), each
    origin it names must be a git repository: for a `.` entry (the root itself: every
    single-repository project; a skill worktree is refused earlier, at line 698, with its own message) today's message, "Error: project
    checkout is not a git repository: <root>" and its second line; for any other entry
    today's line-868 message "manifest entry is not a git repository: <origin>". Line 868
    stays. A single-repository project is guarded as before: its one entry is its root.
12. **`/start-task` step 1 accepts a root in no git repository** (finding 1, generic). When
    `git rev-parse --git-dir` fails, the step runs `$WS_ROOT/.agent/scripts/session_root.sh`
    (no arguments) and goes on as "the main tree" when it exits 0; otherwise it stops with
    "Not in a git repository, and not a registered project root (above). /start-task runs
    from the workspace checkout or a registered project root." `session_root.sh` accepts a
    directory in no git repository only when it is a registered root itself, and refuses a
    subdirectory of one (`test_session_root.sh` covers both), so a package worktree's top
    folder under such a root is refused with the rest of its subdirectories. A directory in a
    git repository takes today's branch unchanged. The step's heading and "Manual verification"
    gain the case (check 6: a session at a registered root in no git repository).
13. **Headers.** `adapter.sh`'s header: three routes in order, the tool route's layout, the
    distro rule (stated there once; the design documents point at it), interim `build`.

## A project root in no git repository: every place on the path

From `/run-issue owner/repo#N --layer L --package-repos R` in a session at the root to the
merged pull request. "Works" means read in the code and, where noted, run here.

| Place | What it does today for a root in no git repository | Part 1 |
|---|---|---|
| run-issue "This session's root": `session_root.sh` | accepts the root itself (`[[ -z $S_REPO && $DIR != $S_ROOT ]]` refuses only a subdirectory) | none |
| run-issue: `skill_prefix.sh` | `agent-workspace:` (dir not in the workspace's repository) | none |
| run-issue step 1: `dispatch_phase.sh base` | `ROOT_DIR` from the script's own checkout; project from the cwd by registry prefix; `adapter worktree_repos`, `_pr_base.sh` → `adapter repo_pin` | none (the adapter routes) |
| start-task step 1 | `git rev-parse --git-dir` fails: stops, "Not in a git repository" | relaxed (step 12) |
| start-task step 2a: `session_root.sh --type project` | works, as above | none |
| start-task step 3: `worktree_enter.sh --print-path` | refuses the creation flags, so creation runs; on re-entry finds the worktree by its `.worktree-repos` header (the `git rev-parse --show-toplevel` fallback at line 268 fails quietly) | none |
| `worktree_create.sh` 545–549 | refuses: "project checkout is not a git repository" | relaxed (step 11) |
| `worktree_create.sh` 553–605 (slug) | `git -C <root> remote get-url` fails quietly: the slug is the registry name; `PROJECT_GH_SLUG` empty, used only by `--plan-file`, which a package worktree refuses (1145) | none |
| `worktree_create.sh` 698 (skill worktree) | refuses, "not the top of one": a skill worktree is of the root's own repository | none (stays refused) |
| `wt_ensure_exclusion` | skips the git exclude when the root is no repository (line 171 guard) | none |
| `worktree_create.sh` 861–913, hook preflight 1333–1352 | per entry: each clone is a repository, checked at 868 | none |
| `worktree_create.sh` 788 `cd "$ROOT_DIR"` before `worktree_env` | `ROOT_DIR` is the workspace; one distro, so rule 2 (finding 6 for several) | none in part 1 |
| `dispatch_phase.sh` `where`, `next`, handoff | `ROOT_DIR` from the script's checkout; `resolve_worktree` by registry; `issue_checkout_of` reads `.worktree-repos`; `gh repo view` in the owning checkout | none |
| `_resolve_work_plans_dir.sh`, `progress_append.sh`, `review_progress.sh persist` | resolve from the cwd's `git rev-parse --show-toplevel`, which is the owning checkout because every phase starts its chains with `cd <worktree>` (`progress_append.sh` alone also takes `-C`); the timeline is `<wt>/<L>_ws/src/<R>/.agent/work-plans/issue-<N>/`; `records_path` finds the enclosing `.worktree-repos`. A chain that lost its `cd` runs at the root and fails loudly, outside git | none |
| `set_git_identity_env.sh` | `git config user.email` in the cwd; outside a repository it reads the global and system files (run here in a directory outside git: the global address, `+claude-code` added). Sourced in the owning checkout for every dispatch, entry and commit; at the root only for step 11 or `gh_create_issue.sh`, where no clone-level address could apply | none |
| run-issue step 2 PR probe, step 8 `check_branch_updates.sh`, step 7 `git push` | run in `<dir>`, the owning checkout | none |
| `gh_create_pr.sh -R owner/repo --base <b>` | `REPO_ROOT` is the owning checkout; `registry_require_root` passes (cwd under the registered root by path); `-R` skips the repo-safety check | none |
| step 11: `cd <root>`, `merge_pr.sh --pr owner/repo#M` | `ROOT_DIR` from the script's checkout; `registry_require_root` passes at the root; a qualified `--pr` skips the project-root lookup (the `PJ_REPO_ROOT/.git` guards are not reached); the package path finds the worktree in the registry's worktree dirs, fast-forwards the owning clone (below), then `cd "$ROOT_DIR"` and `worktree_remove.sh`; the generic Step 6 `git pull` in the cwd is on the other branch | none |
| `worktree_remove.sh` | owners from each entry's own git dir; removes the container with `rm -rf` | none |
| Hooks on a session's tool calls | user tier: `PreToolUse` `log-tool-use.sh` (no git), `SessionStart` `session_start_project_layer.sh` (`git rev-parse` only on the workspace branch; prints the plugin names here). `.agent/hooks/*` are the workspace repository's pre-commit hooks, not run in a package repository's commits | none |

Found beyond the Plan Review: `merge_pr.sh`'s package path already updates the root's clone
after a merge. It fast-forwards `<root>/<d>/<L>/src/<R>` from `origin/<base>` when that clone
is clean and on the pull request's base branch (where `vcs import` leaves a clone whose pin is
a branch), and otherwise fetches only and says why in its last line. So finding 3's by-hand
step is the rebuild of that layer, plus a `git pull` only when the merge said "fetched only".

## Verbs

| Verb | Today | Tool route, part 1 | Later |
|---|---|---|---|
| `setup` | bootstrap or fetch and resolve, then `vcs import` per layer | `repos-manifest sync --distro <d>` in the root; no `--distro` when nothing is resolved yet | part 2: `init`; part 3: `add-distro` |
| `sync` | fetch and resolve (manifest route), then pull or fetch each clone | as `setup`; never pulls | part 4: the tool updates existing clones |
| `build` | `colcon build` per layer, in order | the same loop over `resolved/<d>/layers.txt`, `--base-paths src`; interim | part 4: `repos-manifest build` |
| `test` | `colcon test` per layer | the same loop, `--base-paths src` | stays in the adapter |
| `validate` | checkouts against the manifest; route checks | checkouts against the last resolve; refuses a second record | part 4: `repos-manifest status` |
| `env` | underlay, then each built layer | the same, from `<root>/<d>/<layer>/install` | part 4: may source the tool's `setup.bash` |
| `repos`, `repo_pin` | from `layers/main`, `repos/<l>.repos` | from `<root>/<d>`, `resolved/<d>/<l>.repos` | unchanged |
| `worktree_repos`, `worktree_env` | from the layer dirs | the same, routed; `worktree_env` names an unbuilt lower layer on stderr (all routes) | part 3: the worktree's distro in its header |

## Layers and the unnamed layer

`layers.txt` lists the layers in build order, the unnamed one as `_unnamed`. The adapter's
"layer directory" is where colcon runs and `install/` lands: `<root>/<d>/<layer>`, and
`<root>/<d>` for `_unnamed`. The worktree's own layout stays `<wt>/<layer>_ws/src/<key>`. On
the tool route no layer is optional; `validate` passes over a missing repo that
`optional.txt` names. A key with a directory in it (`grp/repo`) is refused by name in part 1:
`_rc_repos_entries` would skip it, `repos` lists one level down, and `worktree_create.sh`
names the owning repo by `basename`. The owner's manifest has none, and no unnamed layer.

## The package worktree on the tool route

`adapter worktree_repos` checks `<l>` against `resolved/<d>/layers.txt` and
`<root>/<d>/<l>/src/<a>`; `pr_base_for` → `repo_pin` reads `resolved/<d>/<l>.repos` and asks
the clone's origin for the kind. The worktree is `<root>/worktrees/issue-<name>-<owner>-<repo>-<N>/`,
outside every distro directory, with `COLCON_IGNORE` in `worktrees/`. `env.sh` sources
`/opt/ros/<d>/setup.bash`, each lower layer's `<root>/<d>/<lower>/install/local_setup.bash`
(guarded), `<root>/<d>/<l>/install/local_setup.bash`, then the worktree's own. A lower layer
not built is named at creation (step 9); its symptom later is CMake's "Could not find a
package configuration file provided by <pkg>". One worktree holds one layer and one owning
repository: a port across layers is one issue per repository (acceptance, below).

## Tests (no network)

Fixtures follow `test_ros2_colcon.sh`'s manifest-route ones (stub toolchain, `make_underlay`,
`mr_test` skipping loudly without PyYAML): a new-format manifest (distros `[fakefox,
fakefox2]`, layers `core`, `extra`, one unnamed-layer repo, one optional repo) resolved with
this checkout's `repos-manifest resolve --role dev --distro fakefox --out
<root>/.repos-manifest/resolved/fakefox`; `setup`/`sync` use a stub `.venv/bin/repos-manifest`
recording cwd, arguments and exit status.

**Where the tool root sits (finding 2).** Every suite makes one `SANDBOX="$(mktemp -d)"` at
top level and carves per-test directories from it with `mktemp -d -p "$SANDBOX"`. `mktemp -d`
uses `$TMPDIR`, else `/tmp`: here `TMPDIR` is unset and `/tmp` is a tmpfs in no repository
(checked: `git rev-parse` there stops at the filesystem boundary); in CI the job runs on
`ubuntu-latest` with no `TMPDIR` set and the checkout under the runner's work directory, so
`/tmp` is outside it too. `make_sandbox` makes no repository; `make_worktree_sandbox` runs
`git init` in `$sb`, and today's projects sit in `$sb/projects/<name>`, inside it. So the tool
root is a sibling of the sandbox, never under it: `root="$(mktemp -d -p "$SANDBOX")/p11"`,
registered as `p11 ros2_colcon <absolute root>` in `$sb/.agent/projects.local`, with its
clones' `fake_remotes/github.com/` in `$(dirname "$root")` (the `fakessh` stub looks upward
from git's cwd). Each tool-route test first asserts `! git -C "$root" rev-parse --git-dir`, so
a `TMPDIR` inside a repository fails the test instead of hiding the case. The same in
`test_register_project.sh` (`make_proj`-style `$(mktemp -d -p "$SANDBOX")/<name>`, no `git
init`).

New `test_tool_*` functions in `test_ros2_colcon.sh`:
- route: `.repos-manifest/` beats `source` and bootstrap; a root with `.repos-manifest/` but no
  `resolved/` (and a flat one) errors naming the step, with no curl call and no `configs/`
  made, for `setup`, `validate`, `env` and `build`;
- distro rule: `--from <root>/fakefox/core/src` → fakefox; the same through a symlinked
  registered path; one distro from the workspace → it; two from the root → refused listing
  both; from `<root>/fakefox2` → fakefox2;
- per verb: `env` (order); `setup`/`sync` (cwd = root, `sync --distro fakefox`, status 0/1/130
  passed through, no `vcs` call, a clone behind origin left where it was, the layers-changed
  line); `build`/`test` (colcon in `<root>/fakefox/core` then `extra`, unnamed in
  `<root>/fakefox`, `--base-paths src` before `--cmake-args`); `validate` (pass line; a missing
  repo fails; a missing optional one passes; each second record named); `repos`; `repo_pin`;
  a key with `/` refused by name;
- `worktree_env`'s note: a lower layer with no `install/` is named on stderr, a built one is
  not, stdout identical to today's;
- **`test_tool_package_worktree`**, through `worktree_create.sh` on the root outside git: exit
  0, base from the resolved pin, `env.sh` lines in order. Without step 11 it fails: line 545
  exits 1 with "Error: project checkout is not a git repository: <root>", because the root is
  in no repository (the sandbox's `git init` is not above it), so neither the exit status nor
  `env.sh` assertion holds;
- after #500 merges, one test running the real `init --yes` and `sync` on local `file://`
  repositories, then `adapter validate`, skipped loudly when `vcs` is absent.

`test_worktree_create.sh`: a registered `single_project` root outside git (sibling of the
sandbox workspace) still refuses with "project checkout is not a git repository: <root>" and
makes no `<root>/worktrees/`: passes before and after, and guards step 11's single-repository
case. `test_register_project.sh`: type detected from `.repos-manifest/`, gate passes, line has
no `role=`/`distro=`, root outside git. `test_register_session_root.sh`: a tool root outside
git registers from its own session (the design sentence below depends on it; today's
"not a git repository" case for a plain folder stays). At the end, run unchanged:
`test_ros2_colcon.sh`, `test_adapter.sh`, `validate_adapter.sh`, `test_register_project.sh`,
`test_register_session_root.sh`, `test_worktree_create.sh`, `test_dispatch_phase.sh`,
`test_session_root.sh`, `test_user_tier_guard.sh`, `test_skill_paths.sh` (start-task's new
lines use `$WS_ROOT`), and check `git diff main -- .agent/scripts/tests` removes or changes no
line.

## Documents in the same pull request

- `docs/manifest/design.md`: "two routes … chosen by one fact" → three routes in order, with a
  "The tool route" subsection (what it reads, the distro rule by reference to the adapter
  header, `setup`/`sync` run `repos-manifest sync`, interim `build`, what `validate` checks and
  says, `<root>/<d>/setup.bash` being the tool's stub so the environment is `adapter env`, flat
  and `/` keys refused); "Worktrees": layers at `<root>/<d>/<layer>/`; the route-order
  paragraph: until `status` is built the test is the folder being there, and a folder the
  adapter or the tool cannot use is an error naming the next step, never another route;
  "Nothing in this section is built" → "…except the first cut, under What exists today";
  "How a session says which is not decided yet" → the directory rule, sessions at the root
  until part 3; "What the workspace records": no `role=`, `distro=` or `source` on a tool
  instance, refused by `validate`.
- `docs/manifest/roadmap.md`: new line "The adapter reads an instance in the tool's layout,
  its distro from the calling directory (#503 part 1)" with check `file-contains
  .agent/project_types/ros2_colcon/adapter.sh .repos-manifest/resolved`; "A worktree of a
  package repo builds against an instance in the tool's layout" stays unchecked until the
  owner's acceptance is recorded on #503.
- `docs/design.md#registry-and-adapters`: three routes; `.repos-manifest/resolved/<distro>/`
  beside `configs/manifest`; the calling directory on the tool route; `ACTIVE_PROJECT_FROM`;
  "Registration needs a git repository today (`adapter validate`) … a folder in no git
  repository is refused and rolled back, a named gap" → "A `single_project` folder needs a git
  repository (`adapter validate`); a `ros2_colcon` root does not, from the workspace or from
  its own session"; the same correction in `docs/design.md#sessions-and-roots`, whose
  onboarding bullet says "a folder in no git repository is refused by registration's gate, a
  known gap". `docs/design.md#worktrees` gains one sentence: a project root need not be a git
  repository; each repository a worktree is made of must be. A change-log row with the line
  counts.
- `.agent/WORKTREE_GUIDE.md` "Package Worktrees": the same flags on a tool root; the
  environment is `adapter env`, not the tool's stub `setup.bash`; after a package pull request
  merges, `merge_pr.sh` fast-forwards the root's clone when it is clean and on the base (else
  it says "fetched only": then `git -C <clone> pull`), and the layer is rebuilt by hand until
  the tool builds; a port across several layers is one issue per repository, bottom-up.
- `.claude/skills/start-task/SKILL.md` step 1 (step 12 above).

## Acceptance (owner's machine, after #500 part 1 and this PR merge)

1. `cd ~/agent_workspace && git pull && make install-repos-manifest && vcs --version`.
2. `mkdir ~/project11 && cd ~/project11 && cp <his manifest> ./project11.manifest.yaml`.
3. `~/agent_workspace/.venv/bin/repos-manifest init ./project11.manifest.yaml --distro-dirs --distro rolling --role simulator`.
4. `cd ~/agent_workspace && .agent/scripts/register_project.sh ~/project11 --name project11`:
   type `ros2_colcon` detected, `VERIFY=pass`.
5. `.agent/scripts/adapter --project project11 validate` (the ✅ line for rolling), then
   `... sync` (the tool's "present, not touched (N)").
6. Build by hand while ports fail (#415), each layer in order, in one shell:
   `source /opt/ros/rolling/setup.bash`, then for `underlay`, `core`, … :
   `cd ~/project11/rolling/<layer> && colcon build --symlink-install --base-paths src --continue-on-error && source install/local_setup.bash`
   (plus any `--packages-skip` #415 names). `adapter build` stops at the first failing layer.
   Not `rolling/setup.bash`: the tool's stub until its `build`.
7. `cd ~/project11 && claude`, then the port, worked as below.

**The recommended way to work the Rolling port with this first cut** (for the owner to
confirm): one issue per repository, in that repository's own tracker, each saying "Part of
rolker/unh_marine_autonomy#415"; #415 stays the tracker and lists them. Each is run with its
own `--layer` and `--package-repos`, bottom-up by layer (`underlay`, `core`, `platforms`,
`site`, `sensors`, `simulation`, `ui`; within a layer, a repository others depend on first).
Each branch and pull request base is that repository's pin (`jazzy` for most). After a
lower-layer pull request merges, `merge_pr.sh` fast-forwards the root's clone (or says
"fetched only": `git -C <clone> pull`), and that layer is rebuilt as in step 6 before the
next upper-layer worktree builds against it. #415 lists no underlay repository as needing a
change, so the lowest layer to port is `core`. The first two, from the session at
`~/project11`:

```
WS="$(cat ~/.claude/agent-workspace-root)"
"$WS/.agent/scripts/gh_create_issue.sh" -R rolker/marine_control --title "Port to Rolling: replace ament_target_dependencies" --body-file <file saying "Part of rolker/unh_marine_autonomy#415">
"$WS/.agent/scripts/gh_create_issue.sh" -R rolker/manda_coverage --title "Port to Rolling: replace ament_target_dependencies" --body-file <same>
/agent-workspace:run-issue rolker/marine_control#<M1> --layer core --package-repos marine_control
/agent-workspace:run-issue rolker/manda_coverage#<M2> --layer core --package-repos manda_coverage
```

Each makes `~/project11/worktrees/issue-project11-rolker-<repo>-<M>/`, its branch from
`origin/jazzy`, its `build.sh` building `core_ws` against `~/project11/rolling/{underlay,core}/install`,
and its pull request against `jazzy`. By hand because later parts are not built: step 3
(part 2), step 6 (part 4), the rebuild after a merge (part 4). Sessions start at the root,
not `rolling/`, until part 3.

## Files to Change

| File | Change |
|---|---|
| `.agent/project_types/ros2_colcon/adapter.sh` | route, distro rule, helpers, `setup`/`sync`/`validate` tool branches, `--base-paths src`, `worktree_env` note, header |
| `.agent/project_types/ros2_colcon/registration.conf` | comment only |
| `.agent/scripts/adapter` | `ACTIVE_PROJECT_FROM`, header |
| `.agent/scripts/register_project.sh` | type detection line 623, header lines 32–36 |
| `.agent/scripts/worktree_create.sh` | lines 545–549 and the origin check before any directory is made (step 11) |
| `.claude/skills/start-task/SKILL.md` | step 1 and Manual verification (step 12) |
| `.agent/scripts/tests/test_ros2_colcon.sh`, `test_register_project.sh`, `test_worktree_create.sh`, `test_register_session_root.sh` | new tests only |
| `docs/manifest/design.md`, `docs/manifest/roadmap.md`, `docs/design.md`, `.agent/WORKTREE_GUIDE.md` | as above |
| `AGENTS.md` (separate last commit, only on the owner's yes) | line 11: "A hosting service is optional; git is meant to be, but registration still needs it." → "A hosting service is optional; git is meant to be, and today only a single-repository project's own folder needs it." One line replaced by one: the file stays at 200 lines, within `agents-md-line-budget`. Without his yes, the PR names the sentence as stale |

## Prior Art

Reused: the adapter's own loops, `_rc_resolver_bin`, `_rc_nofd`, the manifest-route fixtures;
`session_root.sh`'s existing acceptance of a root in no git repository (start-task asks it
rather than restating the rule); `worktree_create.sh`'s per-entry check at line 868 (the new
check runs the same test earlier); `merge_pr.sh`'s fast-forward of a package's clone; the
tool's stated output and its cwd rule (`distros_for`), whose step 3 differs because an adapter
verb acts on one distro. Rejected: one registry instance per distro directory (the owner chose
one registration); reading `config.yaml` or `state.yaml` (ADR-0022); making `~/project11` a git
repository (it would hold the clones as nested repositories and change nothing the scripts
need).

## Serves

Easy to use and Modular (`README.md#workspace-goals`); `docs/design.md#registry-and-adapters`,
`docs/manifest/design.md#a-project-instance-is-a-system-directory`.

## Design Picture

Changes: a third route in `docs/design.md#registry-and-adapters` and
`docs/manifest/design.md#what-exists-today`; the distro rule out of "Not decided"; a project
root need not be a git repository (registration of a `ros2_colcon` root, project worktrees),
in this PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Small steps | part 1 only; parts 2–4 outlined |
| Keep one current design | documents above change in the same PR |
| Only what's needed | no new verb, no `init` call, no distro record; two generic checks relaxed, each still refusing what it guards |
| Test what breaks | the tool root sits outside every repository, so the worktree test fails without step 11; today's assertions untouched |
| Put each thing at its level | distro rule in the adapter; no type name in `worktree_create.sh` or start-task |
| Verify before claiming | the owner's acceptance is recorded on #503 with the commands run |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0011 | Yes | no verb added; `validate_adapter.sh`, `test_adapter.sh` pass; no type name in generic scripts |
| 0012 | Yes | composition stays in `worktree_repos`/`worktree_env`; `worktree_create.sh` checks entries, not the root |
| 0016, 0018, 0020 | Yes | `session_root.sh` unchanged; start-task asks it; sessions at the root only (part 3 brings a superseding ADR for `<root>/<d>/`) |
| 0021 | Yes | a tool root outside git registers from the workspace or its own session; the named gap stays for a `single_project` folder |
| 0017, 0022 | Yes | design updated in the PR; only `resolved/` is read |

## Consequences

| If we change… | Also update… | Included? |
|---|---|---|
| `_rc_layer_dir`, `_rc_manifest_dir` | every caller listed in step 4 | Yes |
| type detection | `register_project.sh` header | Yes |
| a new `ACTIVE_PROJECT_*` | dispatcher header | Yes |
| `worktree_create.sh` root check | `docs/design.md` worktrees text, `WORKTREE_GUIDE.md` | Yes |
| start-task step 1 | its Manual verification list | Yes |
| `AGENTS.md` sentence | owner's approval | Asked; last commit only on yes |
| `script_reference.md` | no usage changes | No |

## Risks

- `resolved/<d>/` swapped by a concurrent `sync` between two reads of a run: low; no lock.
- A distro not named as a ROS distribution has no `/opt/ros/<d>`: `_rc_underlay`'s error.
- The tool's `<root>/<d>/setup.bash` returns 1 until its `build`; documented.
- `merge_pr.sh`'s fast-forward moves the clone past what the tool's `state.yaml` recorded, as
  a hand `git pull` does; the tool's `sync` part 1 does not touch a repo that is there.

## Owner's decisions

- 2026-11-18, which distro a call uses: "yes, the directory the session is started in decides."
- 2026-11-18, a session in `<root>/<distro>/`: "yes, starting at ~/project11 is fine for the
  first cut". Part 3 brings that, with a decision superseding that part of ADR-0020.

## Open Questions for the owner

- The `AGENTS.md` sentence (Files to Change): yes or no.
- The port's working pattern (Acceptance): confirm one issue per repository, bottom-up.

## Part 4 (revised 2026-11-23): the adapter calls the tool's `status` and `build`

Parts 1A and 1B are merged (pull requests 513 and 514). This part is the next pull request;
its body says `Part of #503`, because parts 2 and 3 remain. Everything below is the tool route
only: the `source` manifest route and the bootstrap route are not touched (their tests, in
`test_ros2_colcon.sh`, must pass unchanged), and the adapter's own fetch code is not removed
here (it serves those two routes; the Direction line for its removal stays false).

What is there now (read on this branch): `_rc_tool_sync` (adapter.sh:1004) already runs
`repos-manifest sync [--distro <d>]` in the root for both `setup` and `sync`, passing output and
exit status through, so those two verbs need no new code. `_rc_tool_validate` (:1035) compares
`<layer dir>/src/<key>` directories with `resolved/<d>/<layer>.repos` and its success line says
"the adapter does not call repos-manifest status yet". `adapter_build` (:1851) and
`adapter_test` (:1883) run the colcon loop over `layers.txt` with `--base-paths src` on the tool
route too. The tool side, verified in `tools/repos-manifest/src/repos_manifest/status.py`,
`build.py`, `cli.py` and its `docs/design.md` ("build", "status"):

- `status [--distro d]... [--json]` reads only, makes no network call, resolves the manifest in
  memory from where `config.yaml` points (so it also reads the manifest itself, which the old
  validate did not), exits 1 when a repo that is not optional is `missing`, `not-a-directory`,
  `blocked-place`, `in-other-layer` or `unusable`, or a distro `problem` is set, or the system
  directory cannot be found or read (then no document); `format` is 1.
- `build [--distro d] [--keep-going] [<layer> ...] [-- <colcon args>]` runs the layers in order
  in `<root>/<d>` (unnamed) and `<root>/<d>/<layer>`, gives colcon the repos on disk as
  `--base-paths`, refuses `--base-paths`, `--paths`, `--install-base`, `--build-base` after `--`,
  keeps a record `.repos-manifest/built-<d>.yaml`, writes `<root>/<d>/setup.bash`, builds in the
  environment it is run in, and exits 1 on any failure.

### Steps

1. **A status helper** (`adapter.sh`, tool-route section). `_rc_tool_status <distro>`: runs
   `(cd <root> && _rc_nofd <bin> status --distro <d> --json)` with stdout to a temporary file
   under the call's own temporary directory and stderr passed through, keeps the exit status, and
   parses the document with the tool's own interpreter (`$(dirname <bin>)/python`, the venv the
   tool is installed in; refused with the `make install-repos-manifest` hint when it is not
   executable). The parser is a short inline Python program (standard library only, `-I`) that
   prints one tab-separated line per item: a header (`ok`, `problem`), then per repo
   `layer key state optional path detail`, then each `not_in_manifest` path. Tabs and newlines in
   detail are replaced by a space in the parser. No `jq` is needed. A document with `format`
   other than 1, or that is not one JSON object, is a failure that says so.
2. **validate on the tool route** (`_rc_tool_validate`), per covered distro. It keeps: the
   distro rule (`_rc_tool_distro_select --every`), the second-record failures (registry
   `role=`/`distro=`, settings `source`, `source_ref`, `source_path`, `bootstrap_url`) and the
   leftover-`configs/` note, because those are the workspace's own records, not the tool's;
   `_rc_check_manifest` (layers.txt non-empty, layer-name charset, unreadable key lines), because
   `env`, `repos`, `repo_pin` and the worktree verbs read the resolved files and must be able to
   read them; and, per layer, the `.repos` file being there. It drops the per-repo
   `[ -d <layer dir>/src/<key> ]` loop: `status` answers that, and more. Then it calls
   `_rc_tool_status` and maps (next section). One more check of its own: the set of
   `(layer, key)` pairs `status` names against the keys in `resolved/<d>/*.repos`; a difference
   means the last resolve is out of date (a manifest change `sync` has not resolved), reported
   as a warning with the tool's `sync` step, not a failure (decision 4).
3. **build on the tool route** (`adapter_build`): `_rc_tool_distro_select` (the distro rule; a
   refusal as today), `_rc_underlay`, `unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH
   CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX`, `_rc_source_setup <underlay>` (the distro's
   environment sourced first, in the adapter's shell, as the issue says and as
   `docs/manifest/design.md` "What stays in the workspace" says), then
   `cd <root> && <bin> build --distro <d> -- --symlink-install --cmake-args
   -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "$@"`, output and exit status passed through, nothing
   printed by the adapter after it (the tool's report is the report). The adapter's own colcon
   flags are the same as today and move after `--`; the caller's extra arguments follow them as
   today, so they reach every layer. `_rc_check_manifest` is not run for build (the tool reads
   the resolved files itself), so a nested key (`grp/repo`) no longer stops a build; it still
   stops `validate`, `repos` and worktrees until a later part reads such keys. The adapter's
   per-layer sourcing and "Skipping layer" loop is not used on this route. Building one layer
   is the tool's own `cd <root> && <bin> build <layer>`; the adapter takes no layer argument
   (decision 2).
4. **test on the tool route**: stays the adapter's colcon loop (the tool has no `test`). One
   change so it agrees with `build`: the layer's `--base-paths` is the list of
   `src/<key>` directories of the keys in `resolved/<d>/<layer>.repos` that are on disk (what
   the tool gives colcon), not all of `src`, so a clone still on disk that the role or groups
   no longer keep is not tested. `_rc_colcon` takes the paths from `_rc_repos_entries`
   (decision 3). `env` is unchanged: it still sources each built layer's `install/local_setup.bash`,
   which the tool's colcon writes in the same directories.
5. **sync and setup**: no new code. Fix what became wrong: the comment at adapter.sh:1924 ("it
   pulls and fetches nothing") and the header's "moves no clone" paragraph (lines 85 to 98:
   the adapter moves none, the tool updates clean clones, and `build` now writes
   `<root>/<d>/setup.bash`); `docs/manifest/design.md` lines 168 to 177 and 207 to 213 ("rebuilt
   by hand until the tool builds", "interim until the tool's own build", "`setup.bash` is its
   stub"); the test for "never pulls" wording, if any, in `test_tool_setup_and_sync_run_the_tool`.
   One stale line is the tool's, not the adapter's: `cli.py:367` says sync leaves repos that are
   there "not touched yet", false since #535; corrected in this pull request, one line, with
   the tool's own suite untouched (decision 5).
6. **Documents** (same pull request): `docs/manifest/design.md`: "The tool route" verbs
   (`build`, `validate`, `sync`) and the lines that say the adapter does not call `status` (185,
   314, 340), the "What is built" and "not built yet" lines; the design-picture target table
   stays. `docs/manifest/roadmap.md` (below). `tools/repos-manifest/docs/design.md` line 1702
   ("The workspace's `validate` does not run `status` yet") now true: reworded. The adapter
   header comment. Knowledge files: `.agent/knowledge/build_and_test.md` names the adapter's
   verbs for a `ros2_colcon` project (line 16): checked, edited only if it describes `build`
   as a colcon loop. `script_reference.md` lists scripts, not adapter verbs: no change expected.

### Status to validate

Per distro, from the JSON and the exit status (the exit status decides; the document explains):

| Status says | validate says |
|---|---|
| exit 0, every repo `expected` | one pass line per distro: `✅ ros2_colcon distro <d>: <N> repos at their place, read against the manifest by repos-manifest status (E expected, S skipped optional)` |
| `different`, `left-alone` (a link, a rebase, an index.lock, a sparse checkout, several origin urls) | a warning on stderr per repo, `⚠️ distro <d>: <path> <state>: <detail>`; the exit status stays 0, as the tool's design says |
| `skipped` (optional, not there) | counted in the pass line, not listed |
| `not_in_manifest` entries | a warning per path: recorded by sync, still on disk, no longer in the manifest |
| exit 1, a repo that is not optional `missing` | `❌ distro <d>: <path> missing: <detail> (run: <sync step>)`; counts one issue |
| exit 1, `not-a-directory`, `blocked-place`, `in-other-layer`, `unusable` (not a git clone, no commit, no origin url, version not in the refs of the last fetch, `git status` fails) | `❌ distro <d>: <path> <state>: <detail>`, the tool's text unchanged |
| the same states for an optional repo | the warning form; no failure |
| a distro's `problem` (manifest unreadable or unresolvable) | `❌ distro <d> cannot be read or resolved: <problem>` |
| exit 1 and no document (no system directory, a `--distro` not recorded) | the tool's stderr passed through, then `❌ repos-manifest status gave no document (exit 1)` |
| exit 2 (bad option), exit 128+n, output that is not format 1 | `❌` naming the exit status or format, tool stderr passed through |
| exit 0 but the document has a failing non-optional repo or `ok: false`, or exit 1 and the document has none | `❌ status's document and its exit status disagree`; a failure, so a change in the tool's contract is seen |

Validate exits 1 when any distro fails (own checks included), naming each failing distro as now;
0 otherwise. It no longer says it did not read the manifest: `status` reads it from where
`config.yaml` points, so the success line says what was checked and that clones are read as last
fetched, with no fetch.

Issue 517 (heads/ and tags/ versions read as unknown; an emptied clone passes validate):
item 2 is closed for the tool route only: an emptied directory, or one with its `.git` removed,
is `unusable` ("is not a git repository of its own", verified in `update.blocked_early`), so
validate fails, named, and a test pins it. The manifest and bootstrap routes' validate keeps the
weakness. Item 1 is left: `_rc_pin_kind` (the adapter's own `repo_pin` lookup) is not touched
by this part; the tool itself understands `heads/` and `tags/` (`update.py`), so the way to close
it for the tool route is `repo_pin` asking the tool, a later part.

### Tests (no network)

Suites: `.agent/scripts/tests/test_ros2_colcon.sh` (the stub tool, and one real-tool test that
runs in CI's "Validate Adapter Contract" job, where `vcs2l` is installed and
`ROS2_COLCON_TESTS_REQUIRE_VCS=1`); `.agent/scripts/tests/test_adapter.sh` and
`validate_adapter.sh` run unchanged as regression; the tool's own suite is not run for this
part unless step 5's `cli.py` line is changed (then its help-text test, if one asserts the old
words).
- Stub tool (`make_tool_root`'s `repos-manifest` stub): add `status` (prints the file named by
  `TOOL_STATUS_FILE`, exits `TOOL_EXIT`) and `build` (records cwd, arguments, the environment
  variable `SOURCED_UNDERLAY` the underlay's stub `setup.bash` sets, and exits `TOOL_EXIT`);
  the sandbox gets `.venv/bin/python` linking to the suite's `$MR_PY`. New and rewritten tests:
  `test_tool_validate` (rewritten: canned documents for each row of the table above, including
  the optional-repo warning forms, the disagreement case, the no-document case, `format: 2`,
  one distro of two failing and named, the second-record failures and leftover note kept);
  `test_tool_build_runs_the_tool` (rewrites the build half of
  `test_tool_build_and_test_over_the_resolved_layers`: arguments `build --distro fakefox --
  --symlink-install --cmake-args ...`, the underlay sourced before the call, exit status passed
  through, the distro rule refusal from the root with two distros, no `_rc_check_manifest`
  refusal for a nested key); the test half keeps its colcon-loop assertions and gains the
  `--base-paths src/<key>` list with a repo dropped from the `.repos` file but left on disk.
- Real tool (new `test_tool_real_status_and_build`, after `test_tool_real_init_and_sync`,
  same vcs skip/require rule): `init` and `sync` from local `file://` remotes as that test
  does, then `adapter validate` (exit 0, pass line), a clone emptied (`rm -rf` its contents,
  keep the directory) fails validate naming the repo as `unusable` (issue 517 item 2), a clone
  removed passes again after the adapter's `sync` clones it, a clone put on another branch warns
  and exits 0; `adapter build` with a stub `colcon` first on `PATH` that writes
  `install/setup.bash` and `install/local_setup.bash`, then `<root>/<d>/setup.bash` exists and
  `adapter env` still names each layer. The hand-written `config.yaml` of `make_tool_root`
  is not enough for the real `status` (`read_config` needs `distros` for a `distro-dirs`
  layout), which is why this test starts from a real `init`.
- Manifest and bootstrap routes: no new test; their existing tests are the check that nothing
  moved (the suite's pass count for them is quoted in the pull request).

### Direction lines (`docs/manifest/roadmap.md`)

- "The adapter's `setup`, `sync`, `build` and `validate` call the tool, and its own manifest
  fetch and generated directories are removed": this part makes the first half true for the tool
  route, not the second. Split it into two lines: "The adapter's `setup`, `sync`, `build` and
  `validate` call the tool's `sync`, `build` and `status` on the tool route (#503 parts 1 and 4)"
  with the check `file-contains .agent/project_types/ros2_colcon/adapter.sh status --distro` ;
  `file-contains .agent/project_types/ros2_colcon/adapter.sh build --distro`; and "The adapter's
  own manifest fetch and generated directories are removed" with no check (no
  `file-not-contains` kind exists; a check would have to be one added to `update_roadmap.sh`,
  out of scope).
- "A worktree of a package repo builds against an instance in the tool's layout": made true by
  part 1B; its check is empty and stays so (needs a real instance).
- "The tool has the commands the adapter calls": `add-distro` is still missing; no change.

### Decisions made (open to the owner's veto)

1. `status` is called once per covered distro with `--distro <d>`, and the exit status decides
   pass or fail, with the JSON used to name what failed. Undo: one call for all distros.
2. The adapter's `build` takes no layer argument and passes its extra arguments to colcon (after
   `--`, as today); one layer is built with the tool by hand. Undo: a leading `--layer <name>`.
3. The tool route's `test` limits colcon to the repos the resolved files list, as the tool's
   `build` does. Undo: keep `--base-paths src` (a clone kept on disk after a group is
   switched off is then tested).
4. A resolve out of date against `status`'s repo set is a validate warning, not a failure.
5. The one-line stale help text of `repos-manifest sync` is fixed in this pull request.
6. The JSON is read with the tool's own Python, not `jq` or the system `python3`.
7. validate keeps `_rc_check_manifest` and the `.repos`-file-present check, because the
   adapter's other verbs read those files.

### Owner questions

None that change what the work is for. (If the owner wants validate to fail on `different`,
that changes the tool's contract, `different` exits 0 by design, and is a design question for
the tool's own design, not this part.)

### Size

One pull request. About +110/-60 in `adapter.sh` (helper and parser ~80, build ~25, validate
rewrite net ~0, test paths ~20, comments), +1/-1 in `cli.py`, +330/-90 in `test_ros2_colcon.sh`,
+50/-20 in the documents. No split: the verbs share one helper and one stub.

### Could not verify (at planning time)

That the real `status` and `build` run against the suite's fixtures as the plan expects (no code
was run; the order in which the tool finds `colcon`, "on `PATH` and beside the Python", decides
whether the stub `colcon` is the one used); that `.venv/bin/python` exists in every machine's
installed venv (it does for an editable install by `pip` into a venv, which `make
install-repos-manifest` is by its description, not re-read here); the sizes.

## Part 2 (revised 2026-11-24): registration from a manifest

Planned in full against the code of 2026-11-24 (pull requests 513, 514 and 562 merged; issue 569
part 2, pull request 597, cut the adapter's manifest route). Parts 1 and 4 are in the sections
above and are not re-planned.

### What the design says, and what it leaves to this part

- Roadmap line: "Registration passes the manifest's location, role, distro and fetch settings to
  `init`".
- Design, "What the workspace records": "Everything about the manifest is given once, at
  registration, and passed to `init`: the manifest's location, the role, the first distro, extra
  groups, where to fetch from and extra remotes. After that the tool's record in
  `.repos-manifest/` is the one record." So the options are handed to `init` and recorded nowhere
  in the workspace: no settings key, no registry field. The new options therefore do not touch
  `register_project.sh`'s `--set` or `project_setting.sh`.
- Design, mapping table: `source` (a path) is "The manifest as a path on the local disk";
  `role=` and `distro=` on the registry line map to `--role` and `--distro`; "`--with`,
  `--fetch-from`, `--remote`" map from nothing. `--remote` does not exist in the tool's `init`
  today (`cli.py`: `init` takes `manifest`, `--role`, `--with`, `--distro`, `--distro-dirs`,
  `--fetch-from`, `--yes`), so it is not offered.
- Design, `setup` row of the verb table: `repos-manifest init`, "with `--distro-dirs` when the
  project has a distro, for a directory that is not set up yet". Design, "A project instance is a
  system directory": "`setup` passes `--distro-dirs` to `init` whenever the project has a
  distro, even for the first one alone". So the adapter's `setup` is the one place that runs
  `init`; `register_project.sh` names no type and calls the adapter's `setup`, as it does today.
- Design, "A root that sets `source`": `register_project.sh` refuses `--set source=` and the
  other two "before it writes anything. The directory is made, `init` is run in it, and it is
  registered without them." That sentence describes the by-hand route this part replaces with one
  command; it is rewritten in the same pull request.

### The command line

```
register_project.sh <path> --manifest <file> --distro <d> [--role <r>] [--with <group>]...
                    [--fetch-from <prefix>] [--name N] [--skip-run] [--dry-run]
```

- `--manifest <file>`: a manifest file on the local disk (made absolute by the script, since the
  tool records the location as given and reads a relative one from where it runs). Given, the
  type is the one whose `registration.conf` accepts a manifest (a new key, `manifest=local-file`;
  `manifest=none` for the other types, so the script names no type). With no `<type>` argument
  and exactly one type that accepts it, that type is used; with more than one, the script asks
  for the type.
- `--distro` and `--role`, given with `--manifest`, go to `init` and are not written to the
  registry line (they are the same words as the line's fields; the design's mapping sends them to
  `init`). Without `--manifest` they write the line as today. This is the whole of this part's
  step toward "the registry line's `role=` and `distro=` are gone": removal waits for the
  bootstrap route, which still reads `distro=` from the line (design, "What the workspace
  records": "Until every instance is on the tool, the bootstrap route still reads `distro=`"),
  and for `validate`'s refusal to be dropped with it. The reason is recorded in the roadmap's
  line, not acted on here.
- `--with` (repeatable) and `--fetch-from` go to `init` as they are. One `--distro` only: a
  second distro is `add-distro`, the later part 3.
- Refused before anything is written, `--dry-run` included, each naming its reason and the way
  on: `--manifest` with `--no-setup`, with a registered name (adoption keeps the line; a root set
  up already is registered by `register_project.sh <path>` without `--manifest`), with a type
  whose `registration.conf` says `manifest=none`, with a directory that exists and holds
  anything, with a file that does not exist or is not a regular file, and with a location that is
  not a local path (below). `--with` or `--fetch-from` without `--manifest` is a usage error (nothing else would receive
  them).
- `register_session_root.sh` takes the same five options and passes them on, so a session in an
  empty folder registers and sets up the folder it stands in with one command (below, issue 473).

A manifest location that is a URL or a git location (`scheme://`, or `user@host:path`), before
issue 498 lands, is refused by `register_project.sh` before anything is written, with the text:
the manifest tool reads a manifest from the local disk only in this version (issue 498 adds a
URL or a file in a git repo); clone it, keep the clone up to date by hand, and give the file in
the clone (design, "A root that sets `source`"). It is never passed to `init` and never falls
through to another type or a settings key. The tool refuses such a location itself too
(`system.py`, `read_manifest`: "only a manifest given as a file path is read in this version"),
which is the backstop when the adapter's `setup` is called directly. When 498 lands, the change
is: `registration.conf` says `manifest=location` (the script then passes any location through),
and two options `--manifest-ref` and `--manifest-path` are passed to `init` as 498 names them,
about +15 lines in the script, +6 in the adapter and one test each. The plan for 498 is not built,
so the exact option names are read from its pull request then, not guessed here.

### What registration does, step by step (new path or empty existing directory)

1. Parse and refuse (above). No file is touched.
2. Under the registry lock, write the registry line (name, type, path: nothing about the manifest)
   and the settings file (the type's usual keys; the manifest options are not keys).
3. Run `adapter --project <name> setup --manifest <abs file> [--role r] --distro d [--with g]...
   [--fetch-from p]` (new in the script: `setup` runs when the type's `setup=when-missing` and the
   directory is missing, or when `--manifest` is given; `--manifest` on a directory that exists
   and is empty therefore runs it too). The adapter's `setup` with those arguments makes the
   directory when missing, refuses when the root already holds `.repos-manifest/` (it is set up:
   `setup` without arguments is the tool's `sync`; the refusal says so), and runs
   `cd <root> && repos-manifest init <file> --distro-dirs --distro d [--role r] [--with g]...
   [--fetch-from p] --yes`. `--yes` because registration asks nothing; the question "show me what
   this comes to, then fetch?" is the session's, asked with `repos-manifest show <file> --role r
   --distro d` before registration (design, owner's example, step 3), which is the skill's part.
4. The static gate (`registration_verify.sh`, which runs `adapter validate`: the tool's `status`),
   the type's `run=` verbs (none for this type), the user-tier check: unchanged.

`setup=when-missing` stays as it is for a call with no `--manifest`: an existing directory is
never set up by registration; a directory the tool set up needs none.

### When `init` fails: what is left, and what registration removes

`init.py` does all its refusals before creating anything ("Every refusal is checked before
anything is created"), then makes `.repos-manifest/` with its `config.yaml` in one rename, then
syncs; "before that step nothing of the system exists and `init` can be run again; after it,
`sync` finishes what `init` began", and a stop signal ends the run with a line that says whether
the system was made. Two cases, then:

- Nothing made (manifest unreadable, distro not listed, no `distros:` for `--distro-dirs`, an
  existing path in the way, a bad `--fetch-from`, a stop signal early). The adapter removes the
  directories it created itself for this call (`rmdir` only, deepest first, never a directory it
  did not make and never one with anything in it), so the rollback finds no directory and leaves
  no `KEPT=`; the registry line and settings file are removed by the existing rollback.
- The system is made and a clone fails or the run is stopped. Nothing under the root is removed
  (the existing rule: registration never undoes anything in the project root, clones are slow to
  redo). The line and settings file are rolled back, the directory is `KEPT=` when setup created
  it, and the next step printed is the tool's own: `cd <root> && repos-manifest sync --distro d`,
  then `register_project.sh <root>` without `--manifest`. `register_project.sh`'s `failed` text
  ("setup is not run again on the kept <dir>; remove it first to start over") says that with
  `--manifest` too, and is otherwise unchanged. A directory that existed before and was empty is
  not removed and is named in the message; it now holds the partial system.
- A signal during the adapter's `setup`: the adapter's directory removal runs after `init` has
  returned (it handles the signal itself and exits 128+n), and is skipped when `.repos-manifest`
  exists. Tested with the suite's existing fault-injection variable (`FAULT_MODE`, in
  `test_register_project.sh`) for one signal case; if that cannot reach the adapter's step, the
  case is listed as a residual risk, not skipped silently.

### What is recorded, and what is not

Registry line: `<name>  ros2_colcon  <path>` and the fields given for other reasons (`--parent`,
`--worktrees`); never `role=` or `distro=` when `--manifest` is given. Settings file: as before
(for this type, nothing, since `build` and `test` are in `unused_settings`). The manifest, role,
distro, groups and fetch prefix are in the tool's `.repos-manifest/config.yaml` alone; `adapter
validate` and `status --json` read them when needed. The workspace's own records of them are
nothing, so `validate`'s "second record" check passes on a root registered this way.

### The routing decided once (also closes findings of issue 599)

This part rewrites `adapter_setup`, so the fix is made where the code is rewritten.

- Finding 1 (route decided twice in `adapter_setup`, the same in `adapter_sync`): `adapter_setup`
  and `adapter_sync` read `_rc_route` once into a local, and `_rc_refuse_removed_source` takes the
  route as an argument instead of reading it again. Test: `_rc_route` is replaced by a function that counts its calls (and answers `tool`
  once, then `bootstrap`); `setup` and `sync` of a root that sets `source` read it once and are
  refused, with nothing fetched.
- Finding 2 (`registration_refused` reads only `--set`): the script checks the keys of the
  settings file as it will be after the run (the existing file plus `--set`) against the list,
  before the dry-run report and before anything is written. This is on the same path as this
  part: `--remove --keep-settings` then register again with `--manifest` is the way a root with
  the old keys comes to the new route, and today it would write the line, run `init` (a clone of
  every repo) and only then be rolled back by `validate`. Test: the kept-file case, with and
  without `--dry-run`, no line written, no `init` run.
- Finding 3 (design text on package worktrees): the same pull request rewrites "A root that sets
  `source`", so the sentence is added there: save the work in those worktrees and make them
  again on the tool layout before removing the old checkouts.
All three close; the pull request says "Closes #599".

### Issue 473

This part gives 473's flow the one registration command and its checks: `register_project.sh`
and `register_session_root.sh` with `--manifest` register and set up a missing or empty folder in
one step, with `--dry-run` printing what would run, stable `STATUS=` lines, hard refusals and no
prompts, which is the "narrow and checkable script" its text asks for. It leaves: the
`onboard-project` skill's empty-folder branch (finding the repo, confirming the source, running
`repos-manifest show`, the questions, a manifest in a git repo until 498), the single-repository
case, and its type-neutral renames of `bootstrap_url` and `distro` (which this part's direction,
moving `distro` off the line to the tool's record, partly overtakes: the plan for 473 reads the
roadmap line first). The skill's text changes here only where it names registration's command
line: one sentence in step 1 that the session-root command takes the manifest options. 473 stays
open.

### Files to Change (part 2)

| File | Change |
|------|--------|
| `.agent/scripts/register_project.sh` | the options, the refusals, type choice, `setup` run when `--manifest`, dry-run lines, `failed` text, finding 2; header and usage |
| `.agent/scripts/register_session_root.sh` | pass-through of the five options; header |
| `.agent/scripts/_project_registry.sh` | `registration_conf_get` knows `manifest`; `registration_conf_problems` checks it |
| `.agent/project_types/ros2_colcon/registration.conf`, `single_project/registration.conf` | `manifest=local-file`, `manifest=none` |
| `.agent/project_types/ros2_colcon/adapter.sh` | `adapter_setup` takes the manifest arguments and runs `init`; the route read once (findings 1); directory cleanup; `_rc_refuse_removed_source` text points at `--manifest` |
| `.agent/project_types/ros2_colcon/registration_refused` | reason text points at the one command |
| `.agent/scripts/tests/test_register_project.sh`, `test_ros2_colcon.sh`, `test_register_session_root.sh` | below |
| `docs/manifest/design.md` | "What exists today" (what is recorded), "A root that sets `source`" (one command, finding 3), "The tool route"'s registration sentence, "What the workspace records" (what is done now); no new design, the target is as written |
| `docs/manifest/roadmap.md` | the registration line's check: `file-contains .agent/project_types/ros2_colcon/registration.conf manifest=local-file`, and a note on the `role=`/`distro=` line |
| `docs/design.md` | the paragraphs on registration and the adapter's tool route (lines 430-500): one sentence each; no change to the picture of how the parts fit |
| `.agent/projects.local.example`, `.agent/knowledge/script_reference.md` | the command line, the by-hand text replaced by the one command |
| `.claude/skills/onboard-project/SKILL.md` | the one sentence above |

### Tests (no network)

- `test_register_project.sh`, with the suite's stub tool (records the arguments it is given and
  makes `.repos-manifest/` or not, by variable): the command line given to `init` for each option
  (absolute path, `--distro-dirs`, `--yes`, `--with` twice, `--fetch-from`); registry line and
  settings file carry no manifest option; each refusal, with no line, no file and no directory;
  a URL and a `git@host:path` location refused naming 498 and the clone-by-hand way; `--dry-run`
  prints the `init` command and writes nothing; a missing directory is made and removed again
  when `init` makes nothing (stub exits 1 early); a stub that makes the system and then fails
  gives `KEPT=` and the `sync` next step; an empty existing directory is set up, is not removed
  on failure; a non-empty one is refused; a set-up root with `--manifest` is refused naming
  `sync`; adoption with `--manifest` refused; findings 1 and 2.
- One real-tool test in the same file (the suite's real-tool block, loud skip when the tool or
  `vcs` is missing, as the existing ones): a local manifest with `distros:` and two local git
  repos as its sources, registered with `--manifest`, `STATUS=registered`, `adapter validate`
  passes, the line holds no `role=` or `distro=`; a manifest that lacks the distro, registered:
  refused by the tool's message, nothing left, no line.
- `test_ros2_colcon.sh`: `adapter setup` with the manifest arguments against the stub tool
  (arguments, the cleanup, the refusal on a set-up root, the route read once); the existing
  tests keep passing unchanged.
- `test_register_session_root.sh`: the options passed through to the stub, and an empty folder
  registered with `--manifest`.
- `validate_adapter.sh` (run by `make validate`): both `registration.conf` files carry the new key.
- Every new `test_*.sh` needs its exec bit: none is new; the three above exist.
- Each test run names its job count where it runs a parallel build: none here builds.

### Direction lines made true

"Registration passes the manifest's location, role, distro and fetch settings to `init`" (roadmap
line, with its new check). Not made true: "The workspace keeps no copy of what the instance
records" (the line's `role=`/`distro=` stay readable for the bootstrap route and the three
`source` keys stay accepted until the bootstrap route and the keys are removed: a later part, each
with its own line), "A session says which distro of its root it is working on" (part 3), the
acceptance case 1 and 2 (the owner's machine, 473's skill, and 498 for a manifest in a git repo).

### Proof on the owner's machine

After this pull request merges, in the main checkout, with the tool installed (`make
install-repos-manifest`) and a manifest file that lists `distros:` at `~/manifests/m.yaml`:

```
cd ~/agent_workspace
.agent/scripts/register_project.sh ~/try-root --manifest ~/manifests/m.yaml --distro rolling --role dev --dry-run
.agent/scripts/register_project.sh ~/try-root --manifest ~/manifests/m.yaml --distro rolling --role dev --skip-run
grep try-root .agent/projects.local          # name, type and path only
ls ~/try-root ~/try-root/.repos-manifest     # rolling/ and the tool's record
(cd ~/try-root/rolling && ~/agent_workspace/.agent/scripts/adapter validate)
(cd ~/try-root/rolling && ~/agent_workspace/.agent/scripts/adapter build --parallel-workers 4)
.agent/scripts/register_project.sh ~/try-root --manifest ~/manifests/m.yaml --distro rolling   # refused: a registered name or set-up root
.agent/scripts/register_project.sh --remove try-root
.agent/scripts/register_project.sh ~/m2 --manifest https://example.org/m.yaml --distro rolling  # refused naming issue 498, nothing written
```
The build line is the tool's `build` through the adapter; the job count is the tool's argument
passed on to colcon. The last two lines show the refusals.

### Decisions made (open to the owner's veto)

- The options are on `register_project.sh` and handed straight to `init`, recorded nowhere;
  not a new settings key and not a registry field (the roadmap's "keeps no copy", the design's
  "recorded once, with the instance").
- `--role` and `--distro` go to `init` and off the registry line when `--manifest` is given.
- The adapter's `setup` runs `init`; the script names no type (`manifest=` in `registration.conf`).
- `--yes` is always passed; the confirmation is the session's, through `show`.
- A URL or git location is refused before anything is written until 498; the tool's own refusal
  is the backstop.
- `--remote` is not offered (the tool has none); one `--distro`.
- A manifest on a registered name (adoption) is refused; no re-`init` of a set-up root.
- An existing directory is set up only when it is empty.
- Findings 1 to 3 of issue 599 are folded in.
- `register_session_root.sh` passes the options through.
- Size: one pull request, about +90/-10 in `register_project.sh`, +110/-15 in `adapter.sh`, +35 in
  `register_session_root.sh`, +15 in `_project_registry.sh`, +420 test lines, +80 document lines.

### Open questions for the owner

- Existing non-empty directory not yet set up: the design's example is an empty directory, and
  its old-root text says "Setting up the instance in a new, empty directory instead keeps the two
  apart". Recommendation: refuse a non-empty one (an old root's checkouts and generated
  directories are not read by `init`, so a mixed directory is a trap). Change later: one test and
  one line, no data effects.
- Whether registration should run `repos-manifest show` itself on `--dry-run` (it reads the
  manifest and its parents, and may fetch a parent manifest, so a dry run would not be offline
  or purely read-only). Recommendation: no; the session runs `show` first, the dry run prints the
  `init` line. Change later: an added call, no format change.
- Dropping `role=`/`distro=` from the line for a root registered without `--manifest` (a root set
  up by hand, as the by-hand route allowed): this part leaves them accepted, `validate` still
  refuses them on the tool route. Recommendation: leave until the bootstrap route goes (the
  design's own order). Change later: one refusal in `register_project.sh`, plus the roadmap's
  removal line.

## Status of the parts (2026-11-30)

| Part | Pull request | State |
|---|---|---|
| 1 (1A, 1B): the tool route | 513, 514 | delivered (merged) |
| 4: `validate`, `build`, `test` call the tool | 562 | delivered (merged) |
| 2: registration from a manifest | 610 | delivered (merged) |
| 3: sessions in `<root>/<distro>/`, the distro carried into worktrees | 614 | delivered (merged 2026-11-30) |
| 3b: `setup` for a distro not set up yet | next | issue 509 merged (pull request 623, 2026-11-30); planned in full in "Part 3b" below, the last part |

The sections above are the record of what those parts planned; they are not edited.

## Part 3 (revised 2026-11-30, second revision): the session's distro, carried into worktrees

Planned against the code of this branch (equal to main, after pull request 610 merged). Checked
today: `tools/repos-manifest/src/repos_manifest/cli.py` has `resolve`, `validate`, `show`, `init`,
`sync`, `status` and `build` and no `add-distro` (issue 509, "repos-manifest: add-distro adds a
distro to a system directory", is open, not started). Where the adapter would need `add-distro`,
this part says so and builds no substitute. This revision applies the eight findings of the Plan
Review at `1aa2751b` and the owner's answer of 2026-11-30 (below).

### Serves (part 3)

Goal: "Easy to use" and "Modular" (`README.md#workspace-goals`): a person starts a session where
the work is, in `<root>/<distro>/`, and the distro follows into the worktree, with no flag.
Design: `docs/design.md#sessions-and-roots` (what a session may start in; this part changes it),
`docs/manifest/design.md#a-project-instance-is-a-system-directory` (the distro paragraph and the
"Not decided" bullet) and the `.worktree-repos` header (new `distro=` field; the header is described
in `.agent/WORKTREE_GUIDE.md`, `docs/manifest/design.md` and `.agent/knowledge/script_reference.md`).

### Design Picture (part 3)

The design picture changes in the same pull request: `docs/design.md#sessions-and-roots` (the second
refusal becomes conditional, plus its Change log row), `docs/manifest/design.md` (the distro
paragraph of "The tool route", the first "Not decided" bullet, the header field), and a new
ADR-0023 superseding the second refusal of ADR-0020 decision 6. No other section changes.

### Owner's decision (recorded 2026-11-30)

The question "Should part 3 accept a session started inside a distro's directory?" was put to the
owner alone after the Plan Review (the Checkpoint after that review). His answer: "Yes, widened
(Recommended)". The option he chose read: "Accept it when the root has no .claude directory and no
.mcp.json at all (F1's wider condition), and say in the ADR that memory, history and approvals are
per distro directory. Undo: revert one condition and mark ADR-0023 superseded."

So part 3 includes the `session_root.sh` change and ADR-0023. The condition is: `session_root.sh`
accepts `<root>/<x>/` (and below) for a root in no git repository only when the root has no
`.claude` directory and no `.mcp.json`; otherwise today's refusal, with a message that names what
was found. Checked on this machine on 2026-11-30 (read-only, by the host): `/home/roland/project11`
has no `.claude` directory and no `.mcp.json`, and one resolved distro (rolling). Nothing more is
claimed: other machines and other roots are unchecked, and the refusal message is how a root with
leftovers learns what to do (see "What part 3 delivers", item 1).

### What is already true (checked, so not planned again)

- Finding 6 of the first Plan Review (the three adapter calls of `worktree_create.sh` disagreeing
  on the distro) is already closed in part 1: `worktree_create.sh` records `CALLER_DIR="$PWD"` at
  the top (line 40), the calls before its `cd "$ROOT_DIR"` run in it, and `worktree_env` is given
  `--from "$CALLER_DIR"` (line 1074). `worktree_repos` (line 582) and `pr_base_for` (line 837)
  inherit the same directory. Part 3 adds a test that all three read one distro on a two-distro
  root, not new mechanism for it.
- Registering a root that already holds several distros works and is tested
  (`test_register_project.sh` line 1369: two distros, registered from the workspace, `validate`
  covers both). Nothing to build; this part's documents say so.
- `register_project.sh --manifest` takes one `--distro` and `setup` refuses a second ("a second
  distro is the tool's add-distro").

### What part 3 delivers

1. **A session may start in `<root>/<x>/`** (the owner said yes, above). `session_root.sh` stops
   refusing a subdirectory of a root in no git repository when the root has no `.claude` directory
   (any, even empty) and no `.mcp.json` (file or link). Otherwise it refuses with the present
   reason, now naming what was found ("the root holds `.claude/` and `.mcp.json`") and what to do
   ("move or remove it, or put a rule you want in every session in `~/.claude/settings.json`, or
   start the session at the root"); this is how a root with leftovers (the pre-ADR-0020 plugin
   enablement wrote `.claude/settings.local.json` into each registered root, and
   `user_tier_install.sh`'s `legacy_state` still reads such files) learns what to do, since only
   one root was checked. It keeps refusing a git repository nested in a root, now also under a root
   in no git repository: a directory that is a git repository of its own (a package repo under
   `<x>/src/`, and every package worktree, which is one) is refused with the present nested-repo
   message, so a session never starts inside a package repo or a worktree of one under such a root
   (today the second refusal covers them by refusing every subdirectory). The root's registered
   worktrees directory itself is refused as today. It stays free of type knowledge: "a subdirectory
   of the root", not "a distro".
   **Output (finding 5, decided):** one more line, `subdir=<first path component under the root>`,
   printed **only when non-empty**, i.e. only for a session accepted by this new rule. At the root,
   in a worktree, in a git-root project's subdirectory and for the workspace nothing is added, so
   every existing exact-output case in `test_session_root.sh` (the `root` helper at line 71, the
   cases at line 165) is unchanged; callers read the line with `sed -n 's/^subdir=//p'`. The first
   component is taken only after the new rule accepted the directory, never by cutting the path,
   so a worktree (whose first component under the root would be `worktrees`) cannot yield it.
   `registry_resolve_session_dir` already matches the longest registered prefix, so no registry
   change.
   **Per-directory state (ADR-0023 says it plainly):** a session started in `<root>/<x>/` has its
   own memory, its own session history (resume) and its own permission approvals, separate from a
   session at the root, because Claude Code keys them by the start directory; and it reads no
   `.claude/` or `.mcp.json` of the root, which the condition guarantees there is none. The plugin
   is enabled at user scope and reaches it.
2. **A new adapter verb `session_distro`** (required, like `worktree_env`: `ros2_colcon` answers,
   `single_project` prints nothing and exits 0). On the tool route it prints the distro the call
   comes from chooses, by the one function that already decides it (`_rc_tool_distro_select`),
   or exits 1 with that function's message when several distros are set up and the call is in
   none. `worktree_create.sh` calls it once for a package worktree, first, from `CALLER_DIR`
   with `--from "$CALLER_DIR"`, so a refusal happens before anything is made, and keeps the
   answer for the header.
3. **The header records `distro=<d>`.** `wt_write_manifest` gains an optional sixth argument; the
   header reads `# project=<p> issue=<i> layer=<l>[ base=<b>][ distro=<d>]`, written only when the
   verb printed a distro (so `single_project` and older worktrees are unchanged). `wt_read_manifest`
   sets `WT_MANIFEST_DISTRO`, read unanchored like the other fields. `wt_set_manifest_base` already
   preserves the rest of the header; a test pins that it keeps `distro=`.
4. **The adapter reads the header** when the calling directory is inside a package worktree.
   `_rc_tool_distro_select` gains a step between its present 1 and 2: if rule 1 did not match,
   walk up from `ACTIVE_PROJECT_FROM` to the nearest directory holding `.worktree-repos` (stop at
   `/`), and when its header says `project=<ACTIVE_PROJECT_NAME>` and `distro=<d>` with `d`
   matching `^[a-z0-9_]+$`, choose `d` (and only `d`, as rule 1 does: if `d` is not resolved the
   call is refused naming the tool's `sync --distro <d>`). A header with no `distro=` falls through
   to the present rules, so a worktree made before this part behaves as today. This is what makes
   `adapter build`, `validate`, `env` and `/run-issue`'s calls from inside a package worktree
   work on a root with several distros; today they are refused there.
   **Rule 1 and the worktrees directory (finding 7, decided: fix rule 1).** Rule 1 skips only a
   directory named `worktrees` (adapter.sh line 808), so on a root whose `worktrees=` override is
   another directory under the root, rule 1 would choose that directory as a "distro" before the
   header step runs. Rule 1 instead also skips the project's registered worktree directory
   (`registry_worktree_dir "$WORKSPACE_ROOT" "$ACTIVE_PROJECT_NAME"`, compared as a physical path
   with the same `[ -L ]` and prefix test), keeping the `worktrees` name test as well. Test: a root
   registered with `worktrees=<root>/wt`, a worktree there with `distro=d2` and a second distro d1:
   from inside the worktree the call chooses d2 (not `wt`), and from `<root>/wt` itself it is
   refused as in none of the distros.
5. **`session_root.sh`'s output and skills.** `/start-task` and `run-issue` print the `subdir=`
   line when present ("working on `<x>`"); nothing else reads it. No skill is made to depend on it.
6. **Documents, same pull request.** ADR-0023 "A session may start in a subdirectory of a root in
   no git repository when the root has no `.claude` directory and no `.mcp.json`", superseding
   decision 6's second refusal in ADR-0020 only (ADR-0020's status line and the sentence in decision
   6 get a pointer, not a rewrite). Its decision text states the owner's decision in his words
   quoted above with the smallest edit, says plainly the per-directory state of item 1, and records
   the undo (revert one condition, mark ADR-0023 superseded). Also: `docs/design.md#sessions-and-roots`
   (the two-refusals sentence, lines 249 to 254) and its Change log row; `docs/manifest/design.md`
   ("The tool route" distro paragraph, "Not decided" first bullet, the header's `distro=`);
   `.agent/WORKTREE_GUIDE.md` (the header's fields, around lines 267-278: add `distro=`; finding 4);
   `docs/manifest/roadmap.md`: the lines "A session says which distro of its root it is working on"
   and "A worktree of a package repo builds against an instance in the tool's layout" (lines 34-35)
   get checks (`file-contains .agent/scripts/session_root.sh subdir=` and `file-contains
   .agent/project_types/ros2_colcon/adapter.sh session_distro`), once true; the `ros2_colcon`
   `adapter.sh` header's distro rules (the new step and rule 1's change);
   `.agent/knowledge/script_reference.md`.

### What the callers of the adapter do (finding 1, corrected)

`dispatch_phase.sh` line 881 (`adapter ... worktree_repos`) and the `pr_base_for --layer` call at
line 898 (which runs `adapter repo_pin` through `_pr_base.sh`) are both on the "No worktree yet" path
of `dispatch_phase.sh base`, which runs before any header exists. The existing-worktree path calls
`pr_base_for --recorded <base>` (line 839), and `_pr_base.sh` returns the recorded base without
calling the adapter. So both adapter calls always run from the session's own directory (the adapter
defaults `--from` to the cwd), and **no `--from` is added to them**. The earlier plan's "pass
`--from` the worktree" is withdrawn.

What `/run-issue` step 1 (`dispatch_phase.sh base --layer ... --package-repos ...`, SKILL.md line 241)
does on a root with several distros, now that a session in a distro directory is accepted:
- from the root: `adapter worktree_repos` is refused with the several-distros message (the call is in
  none), so `base` exits 2 ("adapter worktree_repos exited 1"), and `/run-issue` cannot start a
  package issue from the root; the message says to run it from inside `<root>/<distro>/`;
- from `<root>/<d>/` (an accepted session): rule 1 chooses `d`, `worktree_repos` and `repo_pin` read
  `d`, `base` prints `base=<pin>`, and `worktree_create.sh` made from the same directory records
  `distro=d`;
- from a worktree of the root: with the header's `distro=`, the adapter chooses it (item 4), though
  `base` takes the recorded branch and calls no adapter there.
A test in `test_worktree_create.sh` (or `test_dispatch_phase.sh` if it already holds `base` cases;
the implementer checks) pins the first two.

### What waits for issue 509

- `setup` (and `register_project.sh --manifest`) for a second distro: the adapter's one-distro
  refusal stays as it is, and its message already names `add-distro`. No adapter-side `init`,
  `resolve` or config edit is built to stand in for it.
- `setup` from inside `<root>/<x>/` where `<x>` is not set up: the tool's own refusal from
  `sync --distro <x>` is passed through, as today; part 3 adds a test that pins that the adapter
  passes it on and writes nothing.
- A later part 3b, planned when 509 merges: `setup --distro <x>` on a set-up root runs
  `add-distro <x>` (with `--manifest-ref` and the vcs arguments, as 509 gives them), the
  roadmap's "Jazzy is set up from the manifest too" line, and the design's `add-distro` step.

### Tests (no network; the stub and the real tool as in parts 1 and 2)

There is no `test_worktree_helpers`: `wt_write_manifest`, `wt_read_manifest` and
`wt_set_manifest_base` are tested in `test_worktree_create.sh` (around line 724), so the test files
are four, plus a `validate_adapter.sh` run (finding 6).

- `test_session_root.sh` (existing cases unchanged, since `subdir=` prints only when non-empty):
  a root in no git repository with neither `.claude` nor `.mcp.json`: a session in `<root>/x` and
  `<root>/x/deep` accepted, output with `subdir=x`; at the root no `subdir=` line; with a `.claude`
  directory (empty), with only `.mcp.json`, and with a `.mcp.json` link: refused, the message
  naming what was found and what to do; the `worktrees` directory of such a root refused; a nested
  git repository under `<root>/x/src/pkg` still refused with the nested-repo message; **a session in
  a worktree** (a git worktree under a git-root project's `worktrees/`, as the existing line 110
  case, and a package worktree of a no-git root) prints no `subdir=` line (a naive first path
  component would be `worktrees`); a git-root project and the workspace unchanged; an issue of
  another root still refused from `<root>/x`.
- `test_ros2_colcon.sh`: `session_distro` from `<root>/d2` prints `d2`; from the root with two
  distros exits 1 with the listing; from the root with one distro prints it; a worktree whose
  header says `distro=d2` chosen from inside it (two distros), also from a subdirectory; a header
  for another project, a bad name, an unresolved distro and a header with no `distro=` each behave as
  stated (the last falls through and is refused with two distros); the `worktrees=` override case of
  item 4; `single_project` prints nothing.
- `test_worktree_create.sh`: from `<root>/d2` the header has `distro=d2` and the `worktree_repos`,
  `pr_base_for` and `worktree_env` calls read d2 (the stub logs the distro each call chose); from the
  root with two distros nothing is made; a one-distro root records `distro=`; `single_project`
  writes no `distro=`; helper round trip, `wt_set_manifest_base` keeps `distro=`, an old header
  reads an empty distro; the two `dispatch_phase.sh base` cases above.
- A skills check: `start-task` and `run-issue` text mentions `subdir=` (the existing skill-text
  tests, if any, are extended; the implementer names them).
- `validate_adapter.sh` run on both types (the verb list changes).

### Files to Change (part 3)

| File | Change |
|---|---|
| `.agent/scripts/session_root.sh` | accept a subdirectory when the root has no `.claude` and no `.mcp.json`; the nested-repo refusal under a no-git root; `subdir=` line when non-empty; messages and header text |
| `.agent/scripts/adapter` | `session_distro` in `REQUIRED_VERBS` and the verb list in its header |
| `.agent/project_types/ros2_colcon/adapter.sh` | `session_distro`; the header step in `_rc_tool_distro_select`; rule 1 skips the registered worktrees directory; header comment |
| `.agent/project_types/single_project/adapter.sh` | `session_distro` prints nothing |
| `.agent/scripts/worktree_create.sh` | call `session_distro` first, record the distro |
| `.agent/scripts/_worktree_helpers.sh` | `distro=` field in write and read |
| `.claude/skills/start-task/SKILL.md`, `.claude/skills/run-issue/SKILL.md` | print `subdir=` when present |
| `docs/decisions/0023-*.md`, `docs/decisions/0020-*.md` (pointer) | the superseding decision |
| `docs/design.md`, `docs/manifest/design.md`, `docs/manifest/roadmap.md`, `.agent/WORKTREE_GUIDE.md`, `.agent/knowledge/script_reference.md` | as item 6 |
| `.agent/scripts/tests/test_session_root.sh`, `test_ros2_colcon.sh`, `test_worktree_create.sh`, `validate_adapter.sh` run | as listed |

Size: about +60/-10 in `session_root.sh`, +85 in `adapter.sh`, +25 in the dispatcher and
`single_project`, +20 in `worktree_create.sh`, +25 in the helpers, +70 document lines and the ADR
(about 60 lines), +370 test lines: one pull request, about 780 lines of which half is tests and
documents. If the code review round finds it too large, the split is: 3a (items 2 to 4, the
adapter and worktree side) first, 3b' (items 1, 5 and the ADR) second; they share no code but
the `subdir=` line.

### Consequences to check at implementation

- Every caller of `.agent/scripts/adapter` in the scripts (`dispatch_phase.sh`, `merge_pr.sh`,
  `_pr_base.sh`, `worktree_*`) is listed in the pull request with the directory it runs from; a
  caller that runs from the host's directory with several distros and no `--from` is still
  refused, as today, and is named, not silently changed. Known now: see "What the callers of the
  adapter do" above; `dispatch_phase.sh` gets no `--from`.
- `ros2_colcon` worktrees made before this part have no `distro=`: unchanged behaviour, refused with
  several distros. Said in the adapter header.
- Principles: only what is needed (no new flag on `worktree_create.sh`: the directory the call
  comes from keeps deciding, as the owner said on 2026-11-18); put each thing at the level it
  applies to (`session_root.sh` names no distro; the type answers in `session_distro`); one record
  (the header is the workspace's own, not a copy of the tool's `config.yaml`).

### Decisions made (owner may veto)

- The accepting condition is the owner's (above). The mechanism beyond it is mine: the refusal
  message names what was found and what to do. Undo: reword the message.
- A package repo or package worktree under a no-git root stays refused (the nested-repo message),
  and so does the registered worktrees directory itself; only plain directories are accepted. Undo:
  drop the one `D_REPO` test; a session in a package repo would then be accepted, as a root's
  `.claude` could not reach it either.
- `session_root.sh` gains `subdir=`, printed only when non-empty, and stays type-free; the distro is
  the adapter's. Undo: delete the line and the two skill lines. (Printing it always would change
  every existing exact-output case; not chosen.)
- A new required adapter verb `session_distro` rather than a new flag on `worktree_create.sh` or the
  dispatcher (a `--distro` flag would collide with `setup --distro`). Undo: remove the verb from both
  adapters and the list; the header field stays harmless.
- The header field is named `distro=`, optional and last. Undo: older readers ignore it (every field
  is read unanchored); remove the writer line.
- A worktree's header beats rules 2 and 3 but not rule 1 (the directory under the root still
  decides). Rule 1 now skips the registered worktrees directory, not only one named `worktrees`, so
  a worktree is never "under a distro" whatever the override. Undo: delete one step in
  `_rc_tool_distro_select`, and one skip test.
- No `--from` is added to the dispatcher's adapter calls (they run before any worktree exists).
- An unresolved recorded distro is refused, never replaced by another (as rule 1).
- No `--distro` on `worktree_create.sh`; the calling directory decides, as on 2026-11-18.
- Registering several distros is not built (it already works, and a second distro in one command
  waits for 509); no adapter-side `add-distro` substitute.
- ADR-0023 supersedes one sentence of decision 6, leaving the rest of ADR-0020.
- One pull request, with the split named above if review finds it too large.

## Later parts

- **Part 2:** delivered (pull request 610): registration from a manifest.
- **Part 3:** delivered (pull request 614): sessions in `<root>/<distro>/` and the distro in worktrees.
- **Part 3b:** planned in full below ("Part 3b"), the next and last pull request.
- **Part 4:** delivered (pull request 562): `build` calls `repos-manifest build`, `validate` calls
  `repos-manifest status`, `sync` relies on the tool updating clones.

## Dependencies, order, size

Merges after #500 part 1 (`init`, `sync`; local branch `feature/issue-500`, no PR yet); its
command line is checked against #500 as merged. Before that, all of part 1 can be built and
tested against main's `resolve`, with the stub tool. Size: one PR, about +175/−20 in
`adapter.sh`, +6 in the dispatcher, +3 in `register_project.sh`, +15/−4 in
`worktree_create.sh`, +14/−4 in start-task, +560 test lines (`test_ros2_colcon.sh` +480,
`test_register_project.sh` +40, `test_worktree_create.sh` +20, `test_register_session_root.sh`
+25), +90 document lines, and the one-line `AGENTS.md` commit if approved.

## Part 3b (2026-11-30): `setup --distro <x>` adds a distro to a root the tool set up

Planned against this branch (equal to main with pull requests 614, 617, 620 and 623 merged). The
sentence of part 3 saying 3b passes `--manifest-ref` and the vcs arguments to `add-distro` no longer
holds and is dropped: `add-distro` takes a name and `--yes`, and nothing else.

### What `add-distro` is, as merged (read from `add_distro.py`, `cli.py` and the tool's design)

`repos-manifest add-distro <name> [--yes]`, run in the system directory (or below it). Exit 0 and
"Distro <name> is added." on success. A refusal is one `ERROR:` line, exit 1, nothing changed (name
rule; a name differing only in case; a flat system; already recorded, whose next step is `sync
--distro <name>`; `<root>/<name>` exists; no system directory; manifest unreadable, without
`distros:`, not listing the name, or not resolving for it). Past the record, a failed clone leaves the
distro recorded, exits 1, and the closing line names `sync --distro <name>`. Usage error: exit 2;
`--manifest-ref` is refused with exit 2. Without `--yes` and without a terminal it refuses. It takes
the distro lock and the config lock itself. Its first sync writes `.repos-manifest/resolved/<name>/`.

### Serves (part 3b)

Goal: "Easy to use" and "Modular" (`README.md#workspace-goals`): a second distro is one command in the
workspace, and the tool keeps the record. Design: `docs/manifest/design.md#the-design-we-are-working-towards`
(the `setup` row of the verb table, and step 6 of the case it is designed for).

### Design Picture (part 3b)

Changes in the same pull request (ADR-0017): `docs/manifest/design.md` (the `setup` row: `add-distro`
is built, without `--manifest-ref`; the tool-route paragraph of "What exists today"; the sentence at
line 339 that lists tool options not built stays true and is not touched), `docs/design.md`
(`#registry-and-adapters`, the tool-route bullet around line 520: `setup` adds a distro; Change log
row). `docs/manifest/design.md` line 565 ("Not decided": `--manifest-ref` on `add-distro`) stays
true. Neither document says a second distro "is not built" in those words; they say `setup` runs the
tool's `sync` only, and that sentence is what changes.

### What is true today (checked in the source)

- `adapter_setup` (adapter.sh line 1499): with arguments it calls `_rc_setup_from_manifest`, without
  it, on the tool route, `_rc_tool_sync` (line 967), which lets `_rc_tool_distro_select --sync` choose
  and runs `sync [--distro <d>]`.
- `_rc_setup_from_manifest` takes exactly one `--distro` ("one --distro only (a second distro is the
  tool's add-distro)", line 1403), needs `--manifest` and `--distro` (line 1419 area), and on a root
  that holds `.repos-manifest/` refuses and names the tool's `sync` (line 1435). So today
  `setup --distro <x>` alone is "needs --manifest", and `setup --manifest m --distro <x>` on a set-up
  root is the "set up already" refusal. That is what 3b replaces for `--distro` alone.
- The adapter takes no lock and sets no time limit on the tool route (`grep lock` finds none outside
  a message): the tool's own config lock and distro lock, and its own fetch limits, apply. 3b adds
  none; a second run at once is the tool's refusal, passed through.
- `_rc_tool_distro_select` begins with the checks that the root is usable (a link to nothing, not a
  directory, unreadable, a flat layout), then rule 1 and the others. With several distros and the call
  in none, its `--sync` mode refuses (step 3), which is wrong for `setup --distro <x>` from the root.

### What part 3b delivers (one pull request)

1. **`setup --distro <x>` and nothing else, on the tool route.** `adapter_setup` sees exactly
   `--distro <x>` (after `_rc_refuse_removed_source`) and calls a new `_rc_tool_setup_distro <x>`.
   The name is checked against `^[a-z0-9_]+$` first (exit 2, a usage error, before any tool call; a
   name that starts with `-` can never reach the tool as an option). Any other argument still goes to
   `_rc_setup_from_manifest`, so on the bootstrap route `setup --distro <x>` still says it needs
   `--manifest`, and `--distro` given twice keeps its refusal. The "set up already" refusal in
   `_rc_setup_from_manifest` gets one more sentence: "to add a distro, run `setup --distro <x>`".
2. **The usability checks are one helper.** The first block of `_rc_tool_distro_select` (link to
   nothing, not a directory, unreadable, flat layout) moves unchanged into `_rc_tool_usable`, called by
   the select function as its first line and by `_rc_tool_setup_distro`. No behaviour of the other verbs
   changes (their tests pin it). The explicit `--distro` wins over the calling directory: no distro rule
   is applied, so `setup --distro jazzy` from `<root>/rolling/` adds jazzy.
3. **Set up, recorded, or new, decided from two outputs the adapter may read.** For `<x>`:
   `resolved/<x>/` is there, or `<root>/<x>` exists (a directory, a link or a file: the tool's own
   `add-distro` refuses "exists" for any of them), then the tool's `sync --distro <x>`
   (`_rc_tool_sync` gains an optional distro argument that skips the select call and keeps its
   before/after layers note). This is what `setup` does today for a distro that is set up, and it
   stays so. Otherwise `add-distro <x> --yes`, run as `sync` is (`cd <root> && _rc_nofd <bin> ...`,
   "Running: ..." printed first), its output and exit status passed through. The adapter reads
   neither `config.yaml` nor `state.yaml` (ADR-0022).
4. **Recorded but not synced.** After `add-distro` leaves the distro recorded (a failed clone, a stop
   signal after the record, a distro lock another run held), `<root>/<x>` exists, so a re-run takes
   item 3's first branch: `sync --distro <x>`, never `add-distro` again. The one gap: a stop between
   the record and `mkdir` leaves it recorded with no directory; the re-run calls `add-distro`, whose
   own refusal "already recorded" names `sync --distro <x>`, passed through (the line names the next
   step; no adapter code for a window of two statements).
5. **Registration is not changed to add a distro.** `register_project.sh` refuses a root that holds
   `.repos-manifest/` (line 914), and that stays: adding a distro is `adapter setup`, not
   registration, and the registry line holds no distro (a `distro=` there is a second record that
   `validate` refuses). One edit in registration: that refusal's text names what to type to add a
   distro (item "What the user types"). Undo of this choice: none needed; a later
   `register_project.sh --distro <second>` would be one more branch there.
6. **Worktrees and sessions: nothing more to build, with a test.** Read from the source: after
   `add-distro`, `resolved/<x>/layers.txt` exists, so `adapter_session_distro` (adapter.sh line 2001)
   from `<root>/<x>/` chooses `<x>` by rule 1 and reads its layers; from the root with two distros it
   refuses (rule 3); `worktree_create.sh` records `distro=<x>` (part 3) and rule 1a reads it inside the
   worktree. The end-to-end test below pins this on a two-distro root.

### What the user types to add a second distro

On the machine that has the registered root (for the owner's project, once he decides to):

```
.agent/scripts/adapter --project <name> setup --distro jazzy
```

run from the workspace checkout, or from anywhere inside the root; `jazzy` must be a distro the
manifest lists. It runs `cd <root> && repos-manifest add-distro jazzy --yes`, which clones the
distro's repos into `<root>/jazzy/`. Then `adapter --project <name> validate` checks both distros, and
a session started in `<root>/jazzy/` works on it. If the clones stop part way, the same command again
finishes it. This is the mechanism for the roadmap line "Jazzy is set up from the manifest too, as a
second distro of the same root or by moving today's Jazzy instance"; that line is the owner's
project, true only when he has run it, and this pull request does not mark it true or reword it.

### Tests (no network; the stub tool of `test_ros2_colcon.sh`, `make_tool_root`)

The stub tool gains an `add-distro` case: it logs `TOOL_RAN_IN:<dir> ARGS:<args>`, and on success
makes `<root>/<name>` and writes `resolved/<name>/` by the fixture's own `resolve` call (the one in
`make_tool_root`), cloning the fixture's repos for it (the fixture's per-distro body is factored into
a helper both use); `TOOL_ADD_FAIL=1` does that and exits 1 (a failed clone); `TOOL_ADD_REFUSE=1`
prints one `ERROR:` line and exits 1 with nothing made.

- A one-distro root (fakefox): `setup --distro fakefox2` runs exactly `add-distro fakefox2 --yes` in
  the root, exit 0, nothing else run (no sync).
- `setup --distro fakefox` (set up) runs `sync --distro fakefox`, no `add-distro`.
- A failed first sync: exit 1 passed through; then the same command runs `sync --distro fakefox2`,
  not `add-distro` (the directory is there).
- A refusal: exit 1 passed through, the tool's `ERROR:` line shown, nothing made, and no sync run.
- A bad name (`-x`, `A`, empty, a second `--distro`, an extra argument) exits 2 before the tool runs.
- From inside `<root>/fakefox/`, `setup --distro fakefox2` adds fakefox2 (the argument wins).
- A flat root and a root with a broken `.repos-manifest/` are refused by `_rc_tool_usable` with the
  existing messages; the bootstrap route's `setup --distro x` gives today's "needs --manifest".
- `setup --manifest m --distro x` on a set-up root: still refused, the message now names
  `setup --distro`.
- **A two-distro root end to end:** after the add, `validate` from the root covers both distros;
  `session_distro` prints `fakefox2` from `<root>/fakefox2` and refuses from the root; a package
  worktree made from `<root>/fakefox2` records `distro=fakefox2`, and `worktree_env` and `repo_pin`
  from inside it read fakefox2, while one made from `<root>/fakefox` reads fakefox.
- `test_register_project.sh`: a root that holds `.repos-manifest/` registered again with `--manifest
  ... --distro <second>` is still refused, and the refusal names the `setup --distro` command.
- `validate_adapter.sh` on both types (no verb is added, so it is unchanged).

One real-tool test is not added: `tools/repos-manifest`'s own tests cover `add-distro`, and the adapter
only builds a command line and passes the result on.

### Files to Change (part 3b)

| File | Change |
|---|---|
| `.agent/project_types/ros2_colcon/adapter.sh` | `_rc_tool_usable` (moved block), `_rc_tool_setup_distro`, optional distro argument of `_rc_tool_sync`, the `adapter_setup` branch, one sentence in the "set up already" message, the header's `setup` description |
| `.agent/scripts/register_project.sh` | the "set up already" refusal (line 914) names `setup --distro` |
| `.agent/scripts/tests/test_ros2_colcon.sh`, `test_register_project.sh` | as above |
| `docs/manifest/design.md`, `docs/design.md` | the `setup` row, the tool-route paragraph and bullet, Change log row |
| `docs/manifest/roadmap.md` | one new Direction line "The adapter's `setup --distro` adds a distro to a root the tool set up (#503 part 3b)" with `file-contains .agent/project_types/ros2_colcon/adapter.sh add-distro`; the Jazzy line untouched |
| `.agent/knowledge/script_reference.md` | only if its adapter or registration rows list `setup` usage (checked at implementation) |

Size: about +70 lines in `adapter.sh` (the moved block is a move), +3 in `register_project.sh`, +200
test lines, +30 document lines: one small pull request, about 300 lines, two thirds tests and
documents.

### Acceptance walk (issue 503, as written and with its review comment's scope notes)

- "The adapter's tests cover an instance on the tool for each verb, and the route order; instances on
  the two older routes still pass": delivered by parts 1A and 1B (pull requests 513, 514: `env`,
  `setup`, `sync`, `test`, `validate`, `repos`, the worktree verbs, the route order) and 4 (562:
  `build`, `validate` through the tool); 3b adds `setup --distro`. Open: nothing.
- "By hand on the owner's machine: project11 registered at a new root from the draft manifest, for
  `developer` on `rolling`; `adapter setup`, `adapter build` and `adapter validate` through the tool; a
  worktree of one package repo builds against the instance": the mechanism is delivered (610
  registration from a manifest; 562; 514); the run itself is the owner's and stays open on the issue.
- "`docs/design.md` and `docs/manifest/design.md` describe the code as it then is": each part updated
  them; 3b updates the last two sentences that said `setup` only syncs. Open: nothing after this
  pull request.
- What to build, "registration passes the manifest's location, role, first distro and extra groups to
  `init`": 610. "The route order": 513 and 514 (the tool's route is the presence of `.repos-manifest/`,
  decided in the plan, not `status`). "`setup` (`init` for a directory or a distro not set up yet,
  `sync` for one that is)": `init` by 610, a distro not set up by 3b, `sync` by 513 and 514. "`build`",
  "`test`", "`validate` (from `status`)": 562 and 514. "Worktrees read the layers from the tool's
  output": 514. "How a session says which distro": 614 (and ADR-0023, ADR-0024).
- The review comment's later scope notes: part 3 (sessions in `<root>/<distro>/`, the distro in
  worktrees) delivered by 614; "together with the tool's `add-distro`", this part. "Removing the older
  routes" is out of scope and stays on its roadmap lines; onboarding from an empty folder is issue 473.

**"Closes #503" or "Part of #503": "Part of #503".** With 3b every item the code can deliver is
delivered, but the issue's second acceptance line is the owner's by-hand run on his machine, and
closing the issue would record it as met. The pull request says "Part of #503" and the issue stays
open, with a comment listing what to run, until he records the run; then he (or the host at his word)
closes it. Undo: edit the pull request body.

### Decisions made (owner may veto)

- `setup --distro <x>` alone is the way to add a distro; registration is not widened. Undo: one more
  branch in `register_project.sh`; nothing built here is wasted.
- Set up, recorded or new is decided from `resolved/<x>/` and the existence of `<root>/<x>`, not from
  `config.yaml`; the stop-between-record-and-mkdir gap is left to the tool's own refusal. Undo: one
  condition.
- The explicit `--distro` beats the calling directory. Undo: one branch.
- The usability checks of `_rc_tool_distro_select` move into one helper (no behaviour change). Undo:
  move them back.
- No adapter lock and no adapter time limit around `add-distro`, as for `sync` and `init`; the tool
  holds its locks. Undo: none needed.
- No `--manifest-ref` or vcs argument on `setup --distro` (the tool takes none).
- A roadmap line is added for 3b; the Jazzy line is left as it is.
- "Part of #503", not "Closes".
- One pull request.

### Question for the owner

None. Nothing here changes what the work is for.
