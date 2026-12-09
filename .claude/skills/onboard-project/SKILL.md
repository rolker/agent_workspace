---
name: onboard-project
description: Onboard a project from a session at its root; in a folder that is not registered, it first offers to register it. Shows the recorded choices, asks the footprint questions not yet answered, runs the integration audit (how the project and the workspace fit together), makes the offers the footprint allows, and answers each finding with fix now, open issue, queue in the roadmap, or skip. Every write waits for a yes. Ends by offering audit-project, which holds the hygiene checklist.
session_scope: project
---

# Onboard Project

## Workspace root

This skill can run in a **project** session — a session started in a project
checkout, not in the workspace. There, `.agent/scripts/...` does not resolve:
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
relative path it replaced. With the fallback, `$WS_ROOT` is `.` and the
root check in step 1 says this is no project session.

## Usage

```
/agent-workspace:onboard-project [--dry-run] [--reask <key>]
```

No repository argument: the project is the one whose root this session was
started in.

- `--dry-run` — run the checks and show the recorded choices, the audit, the
  questions it would ask and the offers it would make. Write nothing: no
  setting stored, no file, branch, issue or pull request, nothing queued.
- `--reask <key>` — ask a footprint question again although its answer is
  recorded. `<key>` is `instructions`, `records`, `goals`, `design` or
  `roadmap`.

## Overview

**Lifecycle position**: Utility. Adding a project is two steps (#332 D1):
**register**, then **onboard** from the project, here, in a session at the
project root with the project's own instructions loaded. Registration
writes the registry line and the project's settings file, writes nothing
into the project, and enables nothing per root: the workspace plugin is
enabled once, at user scope, by the user-tier installer. It is done either
from the workspace (`register_project.sh <path>`, in a workspace session)
or here: run in a folder that is not registered, step 1 offers to register
it and then carries on (#466, ADR-0021).

What a project must carry is **nothing** (D3): the registry line and the
settings file are enough, a project with no footprint is fully usable, and
onboarding only offers.

**Re-runs** (D5): onboarding can be run again at any time, and is how a
moved, renamed or changed project is re-checked. A re-run shows the
recorded choices and the audit result, re-asks nothing unless `--reask`
says so, and changes nothing without a yes.

**Every write waits for a yes.** The writes this skill can make are:

- in a folder that is not registered, its registration: its line in the
  workspace's registry and its settings file (through
  `$WS_ROOT/.agent/scripts/register_session_root.sh`, step 1; the yes is
  asked in text after its dry run is shown, and the real call's permission
  prompt is a second gate); for an empty folder, on the same yes, the
  folder set up from a manifest kept in a git repo by the manifest
  tool's `init`, which fetches the repos into it;
- a setting in the project's settings file (through
  `$WS_ROOT/.agent/scripts/project_setting.sh set`);
- a line in the clone's `.git/info/exclude`;
- a project worktree and its branch, files and commits on it, and a push;
- an issue and a pull request on the project's repository.

Each is shown before it is made, and made only on the user's yes to that
write: a yes to the batch covers nothing else. Changes to the GitHub
repository itself (branch protection, labels, a git-bug bridge) belong to
the hygiene checklist, which `audit-project` holds (#332 D4); onboarding
ends by offering it (step 10). Onboarding never turns on automatic Copilot
review (it is off on every repository, owner, 2026-11-23: the quota lasts
a few days a month); Copilot reviews a pull request only when asked by
hand, with `gh pr edit <N> --add-reviewer "@copilot"`: the review loop
makes no Copilot request (its one read after publishing is the cold read,
`run-issue` step 9a).

The settings file `.agent/projects.d/<name>` (at a parent root, the
chosen instance's) lives in the workspace checkout, outside this session's
root. It and, in a folder not yet registered, that folder's registry
line are the only things a project session writes outside its root:
per-machine, gitignored workspace configuration that the project's
onboarding owns, not a tracked change to the workspace (`docs/design.md`,
Sessions and roots). `project_setting.sh set` refuses to
write any other project's file from here (at a parent root, it writes only
its instances').

The file may also hold `ci_wait` (issue 550): whether `merge_pr.sh` waits
for CI on this project's pull requests, `wait` (absent, the default) or
`never`. Onboarding does not ask it; it is the project's choice, set when
the project makes it (`project_setting.sh set <settings-name>
ci_wait=never`), per machine like every key there, so a machine without it
waits. No root has a local pass before the merge (issue 696): with
`never`, what its own CI checks after the merge, if it runs there, and a
nightly check where it is switched on, are its checks. The report
shows the value in use:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/ci_wait.sh" --project <settings-name> --source
```

## Steps

### 1. Resolve the project

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/session_root.sh"
```

It prints `root=`, `type=` and `project=`. Keep `project=` as `<name>` for
the rest of the run.

- **Exit 1** (this directory is no session's root, or a session here does
  not read the root's settings): keep its message and find out whether
  this folder can be registered from here, with the registration's dry
  run. Capture `2>&1`: its notes on the build and test commands go to
  stderr.

  ```bash
  WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
  "$WS_ROOT/.agent/scripts/register_session_root.sh" --dry-run 2>&1
  ```

  The script is not promoted to the user tier, so this call and the real
  one each ask for permission. That is by design (ADR-0021): registering a
  folder makes its build command runnable by the workspace scripts, so the
  owner sees each registration call in full.

  The script also takes `--manifest <file> --distro <distro> [--role
  <role>] [--with <group>]... [--fetch-from <prefix>]`, and for a manifest
  kept as a file in a git repo `--manifest <repo url> --manifest-path
  <file> [--manifest-ref <branch or tag>]` with the same options: an empty
  folder (or one holding only `.claude/`) is then set up from that
  manifest by the manifest tool's `init` and registered in the same call.
  This skill offers the git repo form for an empty folder (**Setting an
  empty folder up from a manifest**, below).

  - **It refuses** (exit 1, nothing handed over: the folder is already
    registered, lies inside or over a registered root or the workspace, is
    not the top of its git repository, is a linked worktree, or its name is
    not a valid project name or is registered): stop and report `session_root.sh`'s message and the
    refusal, as printed. A folder under a registered root is onboarded
    from a session started at that root. Registering under another name, or
    with options this script does not take, is done from a workspace
    session: `$WS_ROOT/.agent/scripts/register_project.sh <path>`, run in
    the workspace checkout. Its last line `NEXT=` says to start a session at
    the root and run this skill.
  - **`STATUS=dry-run`**: the folder is not registered. Show the output as
    printed: the registry line (its second field is the folder's type),
    the settings file and the build and test commands it would write, or
    `no settings file (nothing to write)`, and that the build and test are
    not run. Say what registration is: one line in the workspace's
    per-machine registry and the folder's settings file in the workspace
    checkout, nothing written into the folder. Under this skill's
    `--dry-run`, stop here.

    When `ls -A` shows the folder empty or holding only `.claude/`, ask
    first whether it is to be set up from a manifest kept in a git repo;
    on a yes, follow **Setting an empty folder up from a manifest**
    (below) instead of the rest of this bullet.

    Then make the `--set` list the real call will pass: at most one
    `--set 'build=<command>'` and one `--set 'test=<command>'`, each one
    argument in single quotes (in double quotes a `` ` `` or `$` in the
    command would run now; a `'` in it is written `'\''`); `build=` and
    `test=` are the only keys it takes. A key
    goes on the list only when this first dry run lists it, a kept
    settings file has it, or the folder's type requires it and it has no
    command (below). Pass the detected ones too: without `--set`, the real
    call detects them again from the folder's files at that run, so its
    permission prompt would not show them and the folder could have
    changed since the dry run. Each command comes from one of these:

    - **A line `would write <settings file>:`** lists the commands
      detected, one per line, as `    build=make    (detected (Makefile))`.
      Pass only the command, the text after `build=` (or `test=`) and
      before the spaces and the parenthesised note: `build=make`. The note
      is never part of the value.
    - **A line `settings file kept as it is: <path>`** means a settings
      file under this folder's name is already there (from an earlier
      registration removed with `--keep-settings`, perhaps for another
      folder) and nothing is detected: registering turns every key in it
      on. Read that file with the Read tool. It is in the workspace
      checkout's `.agent/projects.d/`, outside this session's root, so the
      read asks for permission; when that read is refused or fails, stop:
      the yes needs the file's contents. Keep its contents, every line, to
      show with the question. Pass its `build=` and `test=` values, those
      it has.
    - **No command for a key the type requires**: a `note:` line says no
      build (or test) command was detected, or several build systems
      disagree; or a kept file has no `build=` (or `test=`) line and the
      type requires that key (the type's
      `$WS_ROOT/.agent/project_types/<type>/registration.conf` names them
      in `required_commands=`; `none` requires neither). Ask the user for
      the command, or `none`.

    A type whose own tool owns the build and test (`required_commands=none`)
    reads neither key: its first dry run prints `no settings file (nothing
    to write)` and no `note:` line, the list stays empty, and a `--set` for
    either key, even `none`, is refused. Never add one there.

    When the list is complete, run the dry run again with exactly those
    arguments, or with none when the list is empty:

    ```bash
    WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
    "$WS_ROOT/.agent/scripts/register_session_root.sh" --dry-run --set 'build=<command>' --set 'test=<command>' 2>&1
    ```

    It checks the commands as the real call will. When it refuses (exit 1,
    `STATUS=refused`, a command register_project.sh does not take, say
    one with `&&`), show the refusal and ask for another command (a script
    path, when it needs a shell) or stop, and run this dry run again; no
    yes is asked on a refused list. A refusal that a key "is not read for
    project" means that `--set` must come off the list, not get another
    command.

    Then ask one yes in text, for this write alone, on that second dry
    run: show its output as printed (the registry line and the build and
    test commands it would set, or that it writes no settings file), and,
    for a kept settings file, the file's full contents as read, saying
    that every key in it takes effect. A no stops the run. Ask it even
    though the real call raises a permission prompt: that prompt is not
    guaranteed. A "Yes, and don't ask again" on the dry run's prompt
    allows the same command, so the real call can run with no prompt, and
    auto mode or a broader allow rule removes both prompts.

    On the yes, run it with the same `--set` arguments as the second dry
    run, and no others (none, when the list is empty):

    ```bash
    WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
    "$WS_ROOT/.agent/scripts/register_session_root.sh" --set 'build=<command>' --set 'test=<command>' 2>&1
    ```

    The text question shows everything that is written: the registry line,
    the build and test commands, and a kept file in full. The permission
    prompt shows the build and test commands only: a kept file's other keys
    can never appear in it, since the script takes no other key, so the
    question is the only place they are shown.

    The permission prompt for this call, when it appears, shows the full
    command and is a second gate after the yes in text: a no there also
    stops the run.
  - **The real run ends `STATUS=registered`** (followed by `, <verbs> not
    run` for a type whose registration would run its build and test; a
    plain `STATUS=registered` for a type that runs nothing there): run
    `session_root.sh` again; it now prints `type=project` and `project=`,
    and the run carries on with that. Say that the build and test were not
    run, and that this session started before the folder was registered,
    so it lacks the workspace layer the `SessionStart` hook gives a session
    at a registered root; a new session at the root has it.
  - **The real run ends `STATUS=refused` or `STATUS=NOT READY`**: show it
    as printed and stop; its `NEXT=` says what to do. A single-repository
    folder in no git repository is refused there ("not a git repository")
    and rolled back, although its dry run looked clean: for such a folder
    registration needs a git repository today, a known gap, so say it cannot
    be registered yet (a root the manifest tool set up registers outside git).
  - **Setting an empty folder up from a manifest**: the folder is empty
    or holds only `.claude/`, and the user wants it set up from a manifest
    kept as a file in a git repo. Ask, in one message, and wait for the
    answers:

    - which repo holds the manifest: its URL or git location
      (`https://...`, `git@host:org/repo.git`, an ssh host alias). Say
      that the permission prompt shows the full command and that the
      manifest tool keeps the location as given in
      `<folder>/.repos-manifest/config.yaml`, so a user name and password
      in it would be kept there: an ssh location or a git credential
      helper keeps them out;
    - the path of the manifest file in that repo;
    - a branch or tag, if not the repo's default branch;
    - the distro to set up, in the manifest's own words (or the distros,
      when the user wants more than one);
    - the role, if the manifest has roles.

    Do not read the manifest or fetch anything before the yes below: the
    tool's `init` refuses a distro or role the manifest does not have,
    and that refusal is the check. `--with`, `--fetch-from` and
    `--distro-dirs` are not asked; pass them only when the user names
    them (`--distro-dirs` when the user asks for a directory per distro).
    **Several distros**: registration and the adapter's `setup` take one
    `--distro`, so when the user names more than one, set up the first with
    `--distro-dirs` (a directory per distro) in the dry run and the real
    run, and add each other one after `STATUS=registered` (below). A
    flat root would need the manifest tool's move into a directory per
    distro later, which removes its build output. With one distro the
    root stays flat, as below.
    Then run the dry run
    with those answers, each one argument in single quotes (as for
    `--set`), leaving out `--manifest-ref` and `--role` when not given:

    ```bash
    WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
    "$WS_ROOT/.agent/scripts/register_session_root.sh" --dry-run --manifest '<repo url>' --manifest-path '<file>' --manifest-ref '<branch or tag>' --distro '<distro>' --role '<role>' 2>&1
    ```

    When it refuses (exit 1 or 2), show the refusal as printed and ask
    for the answer it names, or stop; no yes is asked on a refusal.
    Otherwise show its output as printed: the registry line, the full
    `init` command it would run in the folder (a user name and password
    in the URL shown masked), and its note that the tool keeps the
    location as given in `.repos-manifest/config.yaml`. Say what the
    call does: the manifest tool's `init` sets the folder up and fetches
    every repo the distro needs into it, then the folder is registered
    (one line in the workspace's per-machine registry; no settings file).
    Say the layout the `init` command gives: without `--distro-dirs`, the
    workspace's default for one distro, a flat root with no directory per
    distro (each layer in a directory at the top), which holds that one
    distro; it gains another by the manifest tool's `add-distro`, run in
    the folder, which first moves that distro into a directory of its own
    and removes its build output, so a full rebuild follows; with
    `--distro-dirs`, a directory per distro, to which more distros are
    added later. When the user
    wants a directory per distro, run the dry run again with
    `--distro-dirs` added.
    Ask one yes in text, for this alone. A no stops the run. On the yes,
    run the same command without `--dry-run`, with the same arguments and
    no others. Its permission prompt, when it appears, is a second gate,
    as for the plain registration.

    - **`STATUS=registered`**: run `session_root.sh` again, as above.
      Say that the folder was set up from the manifest and registered,
      that the repos were fetched, and that this session started before
      the folder was registered, so it lacks the workspace layer: start a
      new session in the folder that was set up, the root. Then list the
      root's `.claude/` and `.mcp.json` (`ls -A <root>/.claude
      <root>/.mcp.json`). A session started at the root always works.
      A flat root (set up without `--distro-dirs`) has no distro's
      directory: its session starts at the root, or in a layer's
      directory (`<root>/<layer>/`) under the rule that follows.
      One started inside a distro's directory (`<root>/<distro>/`) works
      only while the root holds no `.claude` and no `.mcp.json`
      (ADR-0023): `session_root.sh` refuses it otherwise, since a session
      started outside git reads the settings of its own directory only.
      When the root holds `.claude/`, say so: this session's start, or
      answering "don't ask again" on the registration's permission prompt
      (which writes `<root>/.claude/settings.local.json`), can leave it
      there; it holds Claude Code's settings for sessions at the root, it
      is not part of the project, and while it is there a session inside
      a distro's directory (or a flat root's layer directory) is refused.
      The skill removes nothing in it without a yes. When the root holds
      neither, add that a session started in a distro's directory (a
      layer's directory on a flat root) works too.
      With several distros (set up with `--distro-dirs`), add each other
      distro one at a time, from the root, with the adapter's
      `setup --distro`:

      ```bash
      WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
      cd '<root>' && "$WS_ROOT/.agent/scripts/adapter" --project '<name>' setup --distro '<next distro>' 2>&1
      ```

      (`<name>` is the project's name, the first field of the registry
      line the registration printed.) Each such `setup --distro` fetches
      every repo that distro needs, so
      each has its own yes: show the command, say it fetches that
      distro's repos into `<root>/<next distro>/`, and run it only on a
      yes for it. The yes for the first setup does not cover it. A no
      stops at that distro; the ones added stay. Show each run's output
      as printed; on a refusal, stop.
    - **`STATUS=refused` or `STATUS=NOT READY`**: show it as printed and
      stop. A refusal by `init` (a distro or role the manifest does not
      have, a repo that cannot be reached, a file not in the repo at that
      ref) leaves nothing registered. When `init` set the folder up and
      its first fetch did not finish, the folder is kept and `NEXT=` names
      the tool's `sync`: once that has run, run this skill again in the
      same folder, which then registers it with no manifest options (a
      folder the tool set up is registered outside git).
- **`type=workspace`**: stop. Onboarding runs in a session started at the
  project's root, not in the workspace; start a session there and run this
  skill, which offers to register the folder when it is not registered.

**A parent root** (a root that groups instances, such as one per ROS
distro) has no settings, adapter or worktrees of its own: they belong to
its instances, and `project_setting.sh set <name>` refuses a parent's
name. Find out whether `<name>` is one from its registered type
(`session_root.sh`'s `type=` says only `workspace` or `project`, for any
project root), and list its instances:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
source "$WS_ROOT/.agent/scripts/_project_registry.sh"
registry_lookup "$WS_ROOT" <name> | cut -f1
registry_instances "$WS_ROOT" <name>
registry_default_instance "$WS_ROOT" <name>
```

- **A type other than `project`**: `<name>` is no parent root.
  `<settings-name>` below is `<name>`.
- **Type `project`, no instance listed**: a parent root with nothing
  registered under it. Stop: its settings, worktrees and repository are
  an instance's, so there is nothing to onboard yet. Say to register an
  instance first, from a workspace session:
  `$WS_ROOT/.agent/scripts/register_project.sh <path> --parent <name>`.
- **Type `project`, instances listed**: `<settings-name>` is the instance this run's
  settings, branch and pull request belong to. Show the instances and
  propose the one `registry_default_instance` prints (the default, else
  the only instance); when it prints an error instead (several instances,
  no default), ask which. The user may pick any listed instance. Say
  plainly that the parent root's own settings do not exist, and that this
  run reads, reports and fixes the chosen instance's repository alone:
  every setting below is the instance's, and the parent root's own files
  are not audited, because the fix batch can only write in the
  instance's repository.

### 2. Show the recorded choices and the audit

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/project_setting.sh" list <settings-name>
"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --format text [--instance <settings-name>]
"$WS_ROOT/.agent/scripts/project_integration_audit.sh" --facts --format text [--instance <settings-name>]
```

The facts (`--facts`) say, read rather than guessed, whether the project's
repository is on GitHub and uses issues and pull requests (`github`,
`issues`, `prs`, each `yes`, `no` or `unknown`, with the evidence); steps 6
and 7 read them.

`--instance` only at a parent root: the audit then reads that instance's
settings and repository, for categories 1 to 5 alike (without it, the
default or only instance's), and verifies its registration beside the
parent's. `list` prints the
stored keys and the resolved records settings, marking a default as
provisional. The audit prints its findings grouped by category, and a
count. Show both to the user as they are, then a short summary: which
footprint answers are recorded, and how many findings of each severity.

A category 6 `error` means the registration does not work as it stands (a
missing build or test command, the user tier out of date, a root that does
not resolve). Name the fix the finding gives. For a `single_project`
project, a command it lacks is a setting this session may store, after a
yes (`project_setting.sh set <settings-name> 'build=<command>'` or
`test=none`). A `ros2_colcon` project has no `build` or `test` setting:
colcon owns both, and `set` refuses them (the type's
`$WS_ROOT/.agent/project_types/ros2_colcon/unused_settings` says why), so
its fix is the one the finding names. The user tier and the registry line
are fixed from a workspace session.

### 3. Ask the footprint questions not yet answered

Ask only for a key with no recorded value, or the one `--reask` names. Ask
each question on its own, with what it changes, and store the answer only
when the user picks an option that stores it. With `--dry-run`, show the
questions and store nothing.

**a. `instructions`** — "May the workspace offer agent instructions in
tracked files of this project (an agent guide, a Direction section, a
roadmap section)?"

- `tracked`: offers are made (step 5), each still a yes or no.
- `none`: nothing is offered in tracked files; findings whose fix is a
  tracked file are reported as `info`.
- leave unset: the question comes back on the next run, and offers wait
  for it.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/project_setting.sh" set <settings-name> instructions=<tracked|none>
```

The setting records the answer; readers key off the files themselves,
never this key.

**b. Records** (`location`, `tracking`) — where the loop's work plans and
progress timelines for this project's issues live. The four places (D2a):

| Place | `location` | `tracking` |
|---|---|---|
| Committed in the project, on each issue's feature branch | `project` | `project` |
| In the project, ignored through the clone's `.git/info/exclude` | `project` | `untracked` |
| A separate records repository the user names (never a workspace) | `outside` | `repo` |
| Untracked, on this machine only | `outside` | `untracked` |

Show the default from the one function that holds it, and say that it is
**provisional** (owner, 2026-10-13: not settled) and can be overridden:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
source "$WS_ROOT/.agent/scripts/_project_registry.sh"
project_records_default "$WS_ROOT" <settings-name> accepts-footprint
project_records_default "$WS_ROOT" <settings-name> zero-footprint
```

Each prints `location`, `tracking`, the outside layout and `provisional`.
The first is the default for a project that accepts footprint, and what
a project with no records settings resolves to; the second is the
proposal for a project that wants none.

Say plainly which places are not available yet: **until the records lookup
(#393) lands, only (project, project) is stored**, and `project_setting.sh
set` refuses the other three. A user who wants zero footprint is told that
records still land on each issue's feature branch, under the project's
`<root>/.agent/work-plans/issue-N/`, until then. Storing (project, project)
explicitly is optional: a file without the keys already resolves to it.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/project_setting.sh" set <settings-name> location=project tracking=project
```

**c. Documents** (`goals`, `design`, `roadmap`) — "Where does this project
keep its goals? its design? its roadmap?" One key at a time, in that
order, each only when it has no recorded value. Recorded once, every
reader looks in the same place: the sit-rep, the design-anchor check,
`update_roadmap.sh`, the merge gate and design discussions. First see
what the readers find today:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/project_setting.sh" doc <settings-name> goals
"$WS_ROOT/.agent/scripts/project_setting.sh" doc <settings-name> design
"$WS_ROOT/.agent/scripts/project_setting.sh" doc <settings-name> roadmap
```

Each prints one line, or nothing with the reason on stderr:

- `set <path>[#<heading>]` or `none` (exit 0): recorded; not asked, unless
  `--reask` names the key.
- `fallback <path>` (exit 0): not set; the readers use `<path>`, the first
  that exists of a fixed list (roadmap: `docs/roadmap.md`,
  `docs/ROADMAP.md`, `ROADMAP.md`; design: `docs/design.md`). Offer
  `<path>` as the suggestion.
- nothing, exit 1: not set and nothing found (goals is never found: there
  is no fixed place for goals). Offer what the project shows instead: for
  goals, a goals section of its README or design file (`README.md#<heading>`),
  only after reading that heading in the file; for design, a design file
  of another name it has (`ARCHITECTURE.md`, say). Otherwise ask.
- nothing, exit 1 or 2, for a key `list` shows as stored: the setting is
  recorded but cannot be read (exit 1: the file it names is missing; exit
  2: the lookup refuses it, the reason says why). Show the reason and offer
  to set another value or remove the key (`project_setting.sh unset
  <settings-name> <key>`), each its own yes.
- nothing, exit 2 with the reason `the registry <file> has errors`: the
  registry itself is broken, not this setting. Nothing, exit 3: the
  project is not registered under that name. Neither is about the
  document: show the message, ask nothing in 3c, and fix the registry
  (from a workspace session) or the name first.

The options:

- **A file in the project**, its path relative to the project root: the
  suggestion, or one the user names. `goals` and `design` may name a
  section, `<path>#<heading>`; `roadmap` names a whole file, whose
  `## Direction` section the sit-rep reads.
- **`none`**: the project keeps no such document, and the readers stop
  looking: the sit-rep says the project keeps none, `update_roadmap.sh`
  ticks nothing (`roadmap`), and the design-anchor check reads only parts'
  designs (`design`). With `roadmap=none`, steps 5 and 6 offer no
  Direction section and no queue in the roadmap.
- **Decide later**: nothing stored. With no stored value the readers keep
  the fixed list, and the question comes back on the next run; under
  `--reask`, a value already stored stays as it is, and the readers keep
  following it. The answer holds for the rest of this run: the key is not
  asked about again (step 5's offer to record a new roadmap included).

What a stored value changes: `goals` and `design` are what the skills
that read a project's goals and design find through the lookup (this
skill, `audit-project`, `design-discussion`, `brainstorm`, `plan-task`,
`review-plan` and `review-issue`), and `goals` is read by no script;
`design` is also the file the sit-rep and `check_design_anchors.sh` check
citations against (the whole file, also when a heading is given);
`roadmap` is the file the sit-rep reads, the one `update_roadmap.sh`
ticks, the one whose commits after review the merge gate (and
`triage-reviews`' coverage rule) counts as bookkeeping, the one the
integration audit's ignore check follows, and the one `audit-project`,
`design-discussion` and `brainstorm` read.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/project_setting.sh" set <settings-name> '<key>=<value>'
```

Quote `<key>=<value>` as one argument in single quotes: a heading may hold
spaces, and in double quotes a `` ` `` or `$` in it would make the shell
run a command and store something else. A `'` in the value is written
`'\''`.

`set` refuses a value one of the readers cannot follow, and says why; show
its message as printed. It takes only a path inside the project (no
leading `/` or `~`, no `..`, no URL, not a directory) whose characters are
ASCII letters, digits, `.`, `_`, `-` and `/` (no space, no other letter or
sign). A roadmap also must end in `.md`, carry no `#<heading>`, and be
neither the README nor an agent instruction file (`AGENTS.md`,
`CLAUDE.md`, `CODEX.md`), nor `docs/design.md` or the file `design`
names. These are limits of the
workspace's readers, not of the project: a project that keeps its plans
in its README, or its documents under other names, keeps working its own
way. Say so plainly, offer decide later or `none`, and never suggest
moving or renaming the project's files to fit.

After a value is stored, run `doc` for that key again. Exit 0 is done.
Exit 1 means the file it names is not written yet: say that it is
recorded and the readers find nothing until the file exists (a roadmap
the step 5 offer creates, say). Exit 2 means the lookup refuses what `set`
took (a roadmap that is a symbolic link or reached through one, which
`update_roadmap.sh` would replace; a roadmap the design's file links to):
show the reason and offer to remove the key again or name another file,
each its own yes.

**The project's roadmap**, in steps 5 and 6, is the file `doc <settings-name>
roadmap` names (`set` or `fallback`; for a stored key whose file is not
written yet, the path `project_setting.sh get <settings-name> roadmap`
prints); with nothing found, a new `docs/roadmap.md`, and
offer to record it as `roadmap=docs/roadmap.md` (its own yes), unless the
user chose decide later for the roadmap in 3c this run. With
`roadmap=none` there is none. When the lookup refuses the setting (exit
2), there is none until it is fixed: say so.

**d. Home repository** (`home_repo`) — "Which of this project's
repositories holds its project-wide records (a research digest, say)?"
Ask only when `<settings-name>`'s type is not `single_project` (its own
checkout is its home, and `set` refuses the key there), its path is not a
git repository's main checkout (not the top of a git repository, or a linked
worktree), and `home_repo` has no recorded value. At a parent root
`<settings-name>` is the chosen instance, as in b and c: the key is set
per instance. A root that is itself a repository's main checkout is its
own home while the key is unset, so the question is not asked there. First
list the names:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
"$WS_ROOT/.agent/scripts/adapter" --project <settings-name> repos
```

Each line is `<name>:<path>`; offer only the names whose path is the top
of its own git repository, compared as physical paths, as the home
lookup compares them, so a path through a symbolic link is not wrongly
left out: `(cd <path> && pwd -P)` and
`(cd "$(git -C <path> rev-parse --show-toplevel)" && pwd -P)` print the
same folder. `repos` can also list plain folders: a `ros2_colcon` root
lists every folder in a layer's `src` that lies inside some git
repository (the root's own, when the root is one), on either route (the
tool route or the bootstrap route). The home lookup
refuses a name that resolves only to plain folders, so such a name is
not offered; say which were left out and why. A folder inside no git
repository is not listed at all, and a root of several distros lists only
the distro of the folder the command runs from (from the root itself
the adapter refuses: run it from inside one distro's folder). When
`repos` fails or lists nothing (the repositories are not cloned yet),
say so and offer decide later; `set` still takes a name typed by the
user, since it checks the form only.

- **A name**: stored with
  `"$WS_ROOT/.agent/scripts/project_setting.sh" set <settings-name> home_repo=<name>`.
  `set` refuses anything but a folder name (no `/`, no `owner/repo`, no
  URL) and says why; show its message as printed. Then run
  `"$WS_ROOT/.agent/scripts/project_setting.sh" list <settings-name>` and
  show its `# home_repo:` line: the resolved path, or why it is not
  resolved (the name listed twice, say), with the reason as printed.
  `list` resolves from the root, so on a root of several distros the line
  always shows the adapter's refusal (the root holds several distros);
  that says nothing about the name. There, run the lookup itself from
  inside one distro's folder, and show what it prints: the resolved
  path, or its refusal as printed (it refuses what `list` would, a
  linked worktree or a link outside the root included). It sources the
  helper before the `cd`, so a `$WS_ROOT` of `.` still names the
  workspace's folder:
  `(source "$WS_ROOT/.agent/scripts/_resolve_work_plans_dir.sh" && cd <distro-folder> && records_home_root)`.
- **Decide later**: nothing stored; project-wide records have no home
  for this project until it is set, and the question comes back on the
  next run.

When a setting changed, run the audit again (step 2's command): severities
follow `instructions`, the records checks follow the records settings, and
the roadmap's ignore check follows `roadmap`.

### 4. Judge the findings

The script reports; this step judges. Go through the findings by category.

- **1, overrides.** A project skill or command with a workspace skill's
  name no longer shadows it in a project session (the workspace's is
  `/agent-workspace:<skill>`), so a duplicate is optional: say whether the
  copy is identical (drop it, or keep it on purpose) or differs (which is
  the project's own version). Hooks, allow rules, MCP servers and `@`
  imports are reported so the user knows what loads beside the workspace;
  name any that would block or change a workspace script.
- **2, process candidates.** Read each candidate line in its context and
  say whether it really disagrees with the workspace's process (worktrees,
  an issue first, the signature lines, the project's own build and test
  commands). Workspace principles govern process and project rules govern
  the domain; when the two conflict on process, **flag it with both sides
  quoted and never pick one** (Governance Layering in
  `$WS_ROOT/.agent/knowledge/principles_review_guide.md`). The user decides.
- **3 to 6.** Mechanical: the finding's detail names the fix.

### 5. Offers — only when `instructions=tracked`

When `instructions` is unset, ask question 3a first. When it is `none`,
make no offer of a tracked file, and say so. Each offer is its own yes or
no:

1. **Agent guide** — `.agents/README.md` from
   `$WS_ROOT/.agent/templates/project_agents_guide.md`, filled in by reading
   the project's code; every claim verified against source
   (`$WS_ROOT/.agent/knowledge/documentation_verification.md`).
2. **Direction section** — a `## Direction` section in the project's
   roadmap (step 3c; with `roadmap=none`, or a setting the lookup refuses,
   this offer is not made: say why). Its format is the workspace's (the Format paragraph
   of the Direction section in `$WS_ROOT/docs/roadmap.md`, the grammar in
   the header of `$WS_ROOT/.agent/scripts/sitrep_checks.sh`): the lines that
   must be true for the project's current goal, each with a check.
Whatever `instructions` says, offer to run `/agent-workspace:audit-project`
at the end (step 10): it holds the hygiene checklist, and is report-only
unless the user takes its optional final step.

### 6. Answer each finding and each accepted offer

Every audit finding the user did not set aside in step 4, and every offer
accepted in step 5, gets one of four answers:

- **Fix now** — added to the batch of step 7.
- **Open issue** — an issue on the project describing it (step 8).
- **Queue in the roadmap** — a row in the project's roadmap, below.
- **Skip** — nothing done, nothing tracked.

Owner, verbatim (#332 D6): "all that work should be cued up in the roadmap,
if the user approves, so that it can get tackled maybe as other issues are
resolved".

**Queue in the roadmap.** Queued items become rows of an `## Onboarding`
section in the project's roadmap (step 3c):

```markdown
## Onboarding

Queued by /agent-workspace:onboard-project or /agent-workspace:audit-project
on <date>; picked up like any other open roadmap row.

| Item | Issue |
|------|-------|
| <the finding or offer, in plain words> | <#N, or none> |
```

When the project uses issues (`issues=yes` in step 2's facts), each row
gets its issue; with `issues=no` the cell says `none`; when the fact is
`unknown`, ask. Writing the
section is itself a write: it waits for the same yes and rides in the same
batched pull request as the fix-now items. How many queued rows to take on
alongside other work is a later rule, not this skill's.

With `roadmap=none`, or a roadmap setting the lookup refuses, there is no
roadmap to queue in: say so, and offer open issue or skip instead.

A zero-footprint project (`instructions=none`) keeps its roadmap with its
records, so **until the records lookup (#393) lands, queue in the roadmap
is not offered to it**: say so, and offer open issue or skip instead. For
such a project, fix now is offered only for a fix that touches no tracked
file (a setting, a `.git/info/exclude` line).

Fixes that touch no tracked file are made as soon as the user says yes:

- a setting: `project_setting.sh set <settings-name> '<key>=<value>'`,
  quoted as in 3c;
- the worktrees directory: add its line (the finding names it, e.g.
  `worktrees/`) to the file `git rev-parse --git-path info/exclude` prints,
  the same line `worktree_create.sh` adds when it creates the first
  worktree.

### 7. Make the fix-now batch — one pull request

Show the whole batch (files to add or change, the roadmap section) and ask
once more before creating anything. Then:

1. Create the project worktree and work there. If the project uses
   issues (`issues=yes`; ask when it is `unknown`), open one issue for the onboarding work first (step 8's
   pattern, title "Onboard the project with the workspace") and create
   the worktree for it, on `feature/issue-<N>`:

   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
   "$WS_ROOT/.agent/scripts/worktree_create.sh" --issue <N> --type project --project <settings-name>
   ```

   A project that uses no issues gets a skill worktree instead, on a
   `skill/onboard-project-<timestamp>` branch with no issue behind it
   (`onboard-project` is on `worktree_create.sh`'s skill allowlist for
   this):

   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
   "$WS_ROOT/.agent/scripts/worktree_create.sh" --skill onboard-project --type project --project <settings-name>
   ```

   It is a worktree of the root's own repository, so a root that is not
   the top of a git repository gets none: for such a project nothing goes
   on a branch, and only fixes that touch no tracked file are made.

   `--project` is required: at a parent root the instance is a choice the
   current directory does not make, and naming the project keeps the
   worktree on the repository the audit read. `<settings-name>` is step 1's: `<name>` from
   `session_root.sh`, or at a parent root the chosen instance, whose
   repository the worktree is of, and the one repository the audit read
   (the parent root's own files were not audited). Enter the worktree
   with `cd` to the path it prints.
2. Make the changes, commit them (one commit per logical change), and show
   the commits. Each commit carries the agent's identity: shell state does
   not persist between tool calls, so source it in the same command chain
   as every `git commit`, with this session's framework and model ID
   (`--agent <framework> "<model-id>"`, as `/run-issue` does; the email is
   derived from the checkout's git email, `<local>+<framework>@<domain>`):

   ```bash
   WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
   source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" \
     && git commit -m "<what changed>"
   ```
3. Push and open the pull request only on a yes, from the worktree. For a
   project with no remote on github.com (`github=no`), leave the
   edits on the branch, push nothing, and say where the branch is. With
   `github=unknown`, ask which repository on github.com and which remote
   it is before any issue, push or pull request (the fact's evidence
   says why it is unknown); without an answer, open nothing, push
   nothing, and say where the branch is. When the `github` fact's
   evidence says `; its push URL differs from its fetch URL` (a
   `pushurl`, `insteadOf` or `pushInsteadOf` on that remote), `git push`
   would send the branch somewhere other than the repository the fact
   names: say so, show that evidence, have the user check
   `git remote get-url --push <remote>` themselves (the audit never
   prints a URL), and push only on a yes to that; without one, push
   nothing and say where the branch is. When the evidence names other
   remotes (`; other remotes: <names>`), ask which remote to push to.
   For a remote the user names, here or in a `github=unknown` answer,
   compare its push URLs with its fetch URL without printing either:
   `[ "$(git remote get-url --push --all <remote> | sort -u)" = "$(git remote get-url <remote>)" ] && echo same || echo differs`.
   On `differs`, handle it as the push note above: say so, have the user
   check `git remote get-url --push <remote>` themselves, and push only
   on a yes to that. The branch is pushed first: `gh pr create` run without a terminal
   does not offer to push it, and stops.

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" || exit 1
[ -n "${AGENT_NAME:-}" ] && [ -n "${AGENT_MODEL:-}" ] || { echo "AGENT_NAME/AGENT_MODEL not set: no signature" >&2; exit 1; }
git push -u <remote> "$(git branch --show-current)" || exit 1
PR_BODY_FILE="$(mktemp)"
cat > "$PR_BODY_FILE" <<'EOF'
## Summary

Onboarding with the workspace:

- <each item>

Closes #<N>
EOF
printf '\n---\n**Authored-By**: `%s`\n**Model**: `%s`\n' "$AGENT_NAME" "$AGENT_MODEL" >> "$PR_BODY_FILE"
gh pr create -R github.com/<owner>/<repo> --title "Onboard the project with the workspace" \
  --body-file "$PR_BODY_FILE"
rm -f "$PR_BODY_FILE"
```

`<remote>` and `<owner>/<repo>` are the ones step 2's `github` fact
names (`gh repo view resolves the repository to github.com/<owner>/<repo>;
remote '<remote>'`), or the user's
answer when it was `unknown`: a GitHub remote not named `origin` is pushed
by its own name, and the repository is named with its host because a bare
`<owner>/<repo>` goes to `$GH_HOST` when that is set. Step 8's issues go
to the same repository.
Leave out the `Closes #<N>` line when step 1 opened no issue.

Leave the worktree in place. Once the user says to merge, the pull request
is merged, and the worktree and its branches cleaned up, by the workspace's
merge script, never `gh pr merge --delete-branch` from the worktree:

```bash
"$WS_ROOT/.agent/scripts/merge_pr.sh" --pr <M> --project <settings-name>
```

`--project` takes the settings name, as `worktree_create.sh` did (not
`--repo`, which takes a package repository). On a
`skill/onboard-project-<timestamp>` branch the merge gate is report-only
(no issue, so no timeline) and records a `## Merge (report-only)` comment on
the pull request. `merge_pr.sh` finds the pull request through the project
checkout's `origin` remote: with no `origin` it stops before merging ("has no
'origin' remote configured"), and with an `origin` that is not
`<owner>/<repo>` it finds no open pull request. In either case say so and
leave the merge to the user, by hand on GitHub, with the worktree removed
afterwards by
`"$WS_ROOT/.agent/scripts/worktree_remove.sh" --path <worktree> --type project`.

The body's heredoc is quoted (`<<'EOF'`): finding text often carries
backticked commands and `$`, which an unquoted heredoc would run or
expand. The signature is appended after it by `printf`, from the
`AGENT_NAME` and `AGENT_MODEL` the `source` line has just set in the same
shell, and the run stops before creating anything when they are not set,
so a signature is never empty.

### 8. Open the issues

For each "open issue" answer, after showing the title and body:

```bash
WS_ROOT="$(cat ~/.claude/agent-workspace-root 2>/dev/null || echo .)"
source "$WS_ROOT/.agent/scripts/set_git_identity_env.sh" --agent <framework> "<model-id>" || exit 1
[ -n "${AGENT_NAME:-}" ] && [ -n "${AGENT_MODEL:-}" ] || { echo "AGENT_NAME/AGENT_MODEL not set: no signature" >&2; exit 1; }
BODY_FILE="$(mktemp)"
cat > "$BODY_FILE" <<'EOF'
## <item>

<what the audit found, where, and the fix it suggests>

Found by the `onboard-project` skill.
EOF
printf '\n---\n**Authored-By**: `%s`\n**Model**: `%s`\n' "$AGENT_NAME" "$AGENT_MODEL" >> "$BODY_FILE"
gh issue create -R github.com/<owner>/<repo> --title "<item title>" --body-file "$BODY_FILE"
rm -f "$BODY_FILE"
```

The same rules as step 7's pull request: the repository the `github` fact
names, asked for when it is `unknown`, a quoted heredoc for the text, the
signature appended from the identity sourced in the same shell.

### 9. Summary

Report, each line saying whether it is done or still to do:

```markdown
## Onboarding: <name>

### Recorded choices
- instructions: <value, or not set>
- records: <location, tracking> (<default, provisional | stored>)
- goals, design, roadmap: <each: its stored value, none, or not set (the readers use <path> | find nothing)>
- ci_wait: <the line `ci_wait.sh --project <settings-name> --source` prints>

### Done
- <item> — <PR link | setting stored | exclude line added>

### Still to do
- <item> — <issue link | queued in the roadmap>

### Skipped
- <item>

### Next
- /agent-workspace:audit-project (offered in step 10)
```

Look every link up with `gh` (`gh pr view <N> --json url`); never build a
URL by hand.

### 10. Offer audit-project

End by offering `/agent-workspace:audit-project` (#332 D4), whatever
`instructions` says. It checks what onboarding does not: governance
coverage, documentation, tests, and the hygiene checklist (pre-commit, CI,
branch protection, independent review, component labels, git-bug bridge,
license headers), reporting each item the project's facts make moot as
skipped, with the reason. It is report-only unless the user takes its
optional final step, where every write again waits for a yes.

## Guidelines

- **Interactive, not autonomous**: the skill presents and offers; the user
  decides, and every write waits for a yes.
- **One project, the session's own**: no repository argument; another root
  is onboarded from a session started there.
- **Re-runnable**: recorded choices are shown, not re-asked; items already in
  place are reported and skipped.
- **One pull request**: every fix-now item and the roadmap section go into
  one pull request on the project.
- **Defaults are provisional**: say so whenever a records default is shown.
