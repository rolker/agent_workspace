# Manifest support in the workspace

How this workspace uses the manifest tool, repos-manifest, to set up, update and check a
project made of many repos. The tool's own documents do not mention the workspace and are
not repeated here:

- the format: [`docs/spec.md`](https://github.com/rolker/repos-manifest/blob/main/docs/spec.md) in the tool's repository
- the tools: [`docs/design.md`](https://github.com/rolker/repos-manifest/blob/main/docs/design.md) in the tool's repository

The order of work is in [roadmap.md](roadmap.md). The tool's code, command and directory
carry the name repos-manifest.

## Goals

A registered project of many repos is set up, updated and checked from a manifest, on any
machine: the owner's development machine, a field machine, a collaborator's machine.

- Which manifest a project instance uses, and for which role and distros, is recorded once,
  with the instance. The workspace does not hold a copy of the list of repos.
- An agent and a person use the same commands on a project. What an agent does through the
  adapter, a person can do by hand with the tool.
- A project that has no manifest yet can be set up from one written in a scratch place, and
  the manifest added to the project later through the usual workflow, or left where it is.
- The workspace adds what the tool leaves out on purpose: worktrees for issue work, and help
  with package dependencies when a manifest is updated.

## What exists today

This section describes the code as it is. It was checked against
`.agent/project_types/ros2_colcon/adapter.sh`, `.agent/scripts/adapter`,
`.agent/scripts/register_project.sh`, `.agent/scripts/_project_registry.sh` and the `Makefile`.

### What is recorded for a project instance

- The registry, `.agent/projects.local`, is per machine and not committed. A line names the
  instance, its type and its path, and may carry `role=` and `distro=`.
- The settings file, `.agent/projects.d/<name>`, holds one `key=value` per line. The keys
  `source`, `source_ref` and `source_path` once named a manifest for the adapter's manifest
  route, which is removed (issue 569). They are still accepted by `project_setting.sh` but
  read by no route. A `ros2_colcon` root without `.repos-manifest/` whose settings file sets
  them is refused at use, by every verb that reads the manifest and by `setup` and `sync`,
  before anything is fetched; the message names `repos-manifest init` in the root and the
  `project_setting.sh unset` of the three keys (the detail is under "A root that sets
  `source`", below). On the tool route `validate` names them as a
  second record. `register_project.sh` refuses any of them for a `ros2_colcon` project
  before it writes anything, through the type's `registration_refused` list, whether given
  with `--set` or set by a settings file kept from an earlier registration (`--remove
  --keep-settings`), since such a registration could never pass. Their removal is a line of
  [roadmap.md](roadmap.md).
- `register_project.sh` writes both. A root in the new format is set up and registered in one
  step, from a manifest file on the local disk: `register_project.sh <dir> --manifest <file>
  --distro <distro> [--distro-dirs] [--role <role>] [--with <group>]... [--fetch-from
  <prefix>]` writes the registry line (name, type and path only) and runs the adapter's
  `setup` with those options, which runs `repos-manifest init <file> ... --yes` in the
  directory, with `--distro-dirs` only when it is given (under "The tool route" and "A project
  instance is a system directory"). Nothing about the manifest is written to the registry or the settings file.
  A root set up with `init` by hand is registered with `register_project.sh <dir>`. A manifest
  kept as a file in a git repo is given as `--manifest <repo url> --manifest-path <file>
  [--manifest-ref <ref>]` (issue 615).

### Two routes

The `ros2_colcon` adapter has two routes to the list of repos, taken in this order:

- **The tool route** (the root holds `.repos-manifest/`). The root is a system directory the
  manifest tool set up, and the adapter reads the tool's resolved files. It is taken whatever
  the settings file sets. Its own section is below.
- **The bootstrap route** (no `.repos-manifest/`). The adapter fetches a `bootstrap.yaml` with
  `curl` from a URL, clones the repo it names, and links `configs/manifest` to a directory in
  that clone. The directory holds `layers.txt`, `optional_layers.txt` and one `.repos` file
  per layer, written by hand. `setup` runs `vcs import --skip-existing` for each layer into
  `layers/main/<layer>_ws/src`. `sync` goes through the repos one at a time: a repo with
  uncommitted changes is skipped, a clean repo on the branch its `.repos` file names gets
  `git pull --rebase`, and any other gets `git fetch`. `build` runs `colcon build` in each
  layer in order, with `/opt/ros/<distro>` and the layers before it sourced. `validate`
  fails when the distro cannot be worked out, or when a layer file or a checkout the
  directory calls for is missing (a layer marked optional is passed over).

### A root that sets `source`

A `ros2_colcon` root whose settings file sets `source` and that holds no `.repos-manifest/` is
refused by the adapter, by every verb that reads the manifest and by `setup` and `sync`: the
manifest route that `source` selected is removed (issue 569). It is set up again with the
manifest tool, in its own directory:

1. Run `repos-manifest init <manifest> --distro <distro> [--role <role>]` in the root, with
   `--distro-dirs` for a directory per distro. The manifest has to list its distros (a
   `distros:` key): `init --distro` refuses one that does not. The refusal fills in the distro
   and the role from the registry line when it has them.
2. Remove the old keys with `project_setting.sh unset <name> source source_ref source_path`,
   and `role=` and `distro=` from the registry line, which the tool route refuses as a second
   record.

Or the instance is set up in a new, empty directory, which the refusal names too, and the
old root is then removed from the registry with `register_project.sh --remove <name>`. For a
`source` that is a path, the new directory is set up and registered in one step,
`register_project.sh <dir> --manifest <file> --distro <distro> [--role <role>]`. For a URL
`source`, the same with `--manifest <url> --manifest-path <source_path> --manifest-ref
<source_ref>`, or the `init` command below run in the new directory, which is then registered
with `register_project.sh <dir>`.

For a URL `source`, `init` is given the manifest as a file in a git repo: the URL,
`--manifest-ref <source_ref>` and `--manifest-path <source_path>` (`manifest.yaml` when it
is unset), which the refusal prints in its `init` command, each value one shell word (in
single quotes when it holds a character the shell would read) and the URL with any user name
and password in the part before its path masked (an `@` in its path is printed as it is). The
tool records them and reads the
file from the repo afresh at every `sync`, `status` and `show`, so no clone is kept by hand and
the root cannot go on using an old manifest without a word, as the removed route could not.
A `source_ref` that is a commit is not read yet (see "What the tool has to give"); the refusal
says so, and a branch or tag that holds it is given instead.

A root the removed route set up holds its checkouts under `layers/main/<layer>_ws/src`, which
may hold local work, and its generated directories `configs/manifest-resolved*`. `init` in
that root reads neither: it clones every repo again, under `<root>/<layer>/` (under
`<root>/<distro>/` with `--distro-dirs`). Work in the old
checkouts is pushed first, and they are removed by hand once the new ones are in use. Package
worktrees made on the old layout keep the environment script written when they were made,
with the old `layers/main/<layer>_ws` paths, each behind a guard that passes over a missing
file without a word: once the old checkouts are removed, a build in such a worktree no longer
finds the packages of the layers below. The work in those worktrees is saved (committed and
pushed), and they are made again on the tool's layout before the old checkouts are removed.
Setting the instance up in a new, empty directory instead keeps the two apart, as "A project
instance is a system directory" describes.

A new root is never registered with `source`: `register_project.sh` refuses `source`,
`source_ref` or `source_path` for a `ros2_colcon` project before it writes anything, given
with `--set` or set by a settings file kept from an earlier registration; for a kept file the
refusal names it and the lines to remove. The new root is registered from the manifest file
with `--manifest`, or set up with `init` first and registered without it, as above. A
manifest given to `--manifest` as a URL or a git location without `--manifest-path` is
refused before anything is written (under "The tool route").

### The tool route

The first cut of the design below (issue 503 part 1): a directory set up by hand with
`repos-manifest init <manifest> --distro <distro> [--distro-dirs] [--role <role>]` is registered
as one `ros2_colcon` project, from the workspace (`register_project.sh <root>`, the type
detected from `.repos-manifest/`) or from a session at the root (`register_session_root.sh`).
The root need not be a git repository. The registry line holds its name, type and path only.

Registration also sets such a root up itself (issue 503 part 2): `register_project.sh <dir>
--manifest <file> --distro <distro> [--distro-dirs] [--role <role>] [--with <group>]...
[--fetch-from <prefix>]`, or `register_session_root.sh` with the same options from a session
in the folder.
The directory is new, or empty but for a `.claude/` a session may have written there; one that
holds anything else, or is set up already, is refused, and so is one inside a directory that
holds `.repos-manifest` (the tool's `init` looks for a system in its working directory and every
parent, physically, up to `/`, and refuses there; registration walks the same path, from the
nearest existing directory of the root resolved through its links, and refuses a root whose nearest
existing directory cannot be entered, as that walk cannot be made then), a dry run too. The type is the one whose
`registration.conf`'s `manifest=` lists the form given (`local-file`, or `git-repo` with
`--manifest-path`). The adapter's `setup` with those options runs
`cd <dir> && repos-manifest init <file> [--distro-dirs] --distro <distro> [--role <role>]
[--with <group>]... [--fetch-from <prefix>] --yes`, `--distro-dirs` only when it was given
(without it, a flat root, issue 625): `--yes` because the question before
fetching is the session's, asked with `repos-manifest show` first. `<file>` reaches `init`
absolute, since `init` runs in the root: an absolute name as given; the relative name of an
existing file with its directory resolved physically from the calling directory and its
basename kept (a link stays a link); and a relative name that is no file but a path by the
tool's rule (no `:` before the first `/`) made absolute from the calling directory,
lexically, so `init`'s refusal names the path meant; a location is passed as given. Then
the usual gate runs
the adapter's `validate`. When `init` makes nothing, the directories made for it are removed;
when it made the system and a clone or a later check failed, nothing in the directory is
removed and the next step named is the tool's `sync`, then registering the directory without `--manifest`.

A manifest kept as a file in a git repo is given with `--manifest <repo url> --manifest-path
<file> [--manifest-ref <branch or tag>]` (issue 615): the repo's location, by the tool's own
rule a text with a `:` before its first `/` (`scheme://...`, `[user@]host:path`, an ssh host
alias), is handed to `init` as given, the path and the ref straight after it (`init <repo url>
--manifest-path <file> [--manifest-ref <ref>] --distro ...`), and `init` reads the file
from the repo afresh at every `sync`. A location is printed with its user name and password
masked; the tool keeps it as given in `.repos-manifest/config.yaml`, which the dry run says.
The same rule tells a location from a file name with `--manifest-path` and without it, so a
value with nothing after its `:` (`user@host:`) is no location either way, never told to add
`--manifest-path` and then to drop it. Registration's dry run checks the form of the location
only (that rule, the scheme, and the `--manifest-path` value) and leaves the rest of the URL to
`init`, whose refusal rolls the registration back: a location `init` refuses for its host,
user, path or characters (an empty host, `ssh://host` with no path, an invisible character)
passes the dry run. Making the dry run refuse all of them needs the tool to check a location
without fetching (a change to the tool, its own pull request).
A value of `--manifest-path` or `--manifest-ref` that starts with `-` is refused, and so is a
URL or git location without `--manifest-path` (one that names nothing on the disk; a regular
file of that name is read as the file, and a directory or anything else there is refused as not
a regular file), before anything is written, a dry run too. A
manifest at an `http` or `https` URL that is not a git repo is not read by the tool, and the
refusal says to save it to the local disk and give that file. `onboard-project` offers this
form in an empty session folder: it asks for the repo, the file, a ref, the distro and the
role, and reads nothing before the one yes; `init`'s refusal of a distro or role the manifest
lacks is the check. When the user names several distros, it sets the first up with
`--distro-dirs` and, once the folder is registered, adds each other by the adapter's
`setup --distro <next>`, each fetching that distro's repos after a yes of its own; one distro
stays flat.

- **What it reads.** Only the tool's resolved files for one distro,
  `.repos-manifest/resolved/<distro>/`: `layers.txt` (the layers in order, the unnamed layer
  as `_unnamed`), `<layer>.repos` and `optional.txt` (the optional repos, by key). It does not
  read `config.yaml` or `state.yaml`; what they say reaches it through the tool's commands
  (`status` for `validate`, and for the layout before `setup --distro <x>` runs `add-distro`,
  below). A layer is built in `<root>/<distro>/<layer>`, the
  unnamed layer in `<root>/<distro>`, its repos in `src/` below it. A repo's pin, and so the
  base of a package worktree's branch, is the `version` of its entry in `<layer>.repos`.
- **A flat root** (issue 625; `init` without `--distro-dirs`). The tool writes its resolved
  files in `.repos-manifest/resolved/` itself, and the adapter takes
  `.repos-manifest/resolved/layers.txt` there as the sign of this layout, still reading no
  `config.yaml` (it looks for the file once more before it reads a directory per distro, so a
  `sync` replacing `resolved/` between its looks is not misread). The root holds one distro, the one the `# distro:` line of that file's head
  comment names (the tool writes it at the head of every resolved file); `(none)`, a file with
  no such line, a file that cannot be read (said so, not read as one with no such line) and a layer named `worktrees` (its directory would be the default worktrees
  directory) are refused, naming the file. A layer is built in `<root>/<layer>`, the unnamed
  layer in the root, and the tool's build writes `<root>/setup.bash`. Every call, from any
  directory, is for that one distro: the distro-directory rule below is not applied (a
  directory under the root is a layer's), and a package worktree whose `distro=` names another
  distro is refused. While a `sync` has the whole resolve set aside
  (`.repos-manifest/.resolved.new-*` or `.resolved.old-*`, no `resolved/`), the distro is not
  known: `setup` and `sync` run the tool's `sync` with no `--distro`, and every other call is
  refused, naming that `sync`. `setup --distro <x>` runs the tool's `sync --distro <x>` when
  `<x>` is the root's distro, and otherwise refuses before calling the tool, exit 1, printing
  `cd <root> && <tool> add-distro <x>` for the user to run: the tool's `add-distro` moves the
  root's distro into a directory of its own first (see "A project instance is a system
  directory"), with its own question, and the adapter never runs that move. A flat root whose
  `resolved/` is gone reads by its resolved files as a root with a directory per distro. On a
  populated flat root with `resolved/` deleted by hand, the tool's `add-distro <x> --yes`, run
  with the tool's real code (issue 652), asks nothing and exits 0: it moves the root's distro into
  `<root>/<distro>/` and removes every `build/`, `install/` and `log/`; with `state.yaml` gone
  as well it leaves the root half moved (the reserved entries such as `src/` and `build/`
  moved, `config.yaml` switched to a directory per distro, and a named layer left in the root
  with its clone and build output); with `config.yaml` gone it refuses, exit 1, changing
  nothing. A flat `init` cut short before its resolved files were written reads the same way
  (its `config.yaml` is written before any clone); no run of the real tool covered that case.
  An `init --distro-dirs` cut short records a directory per distro in its `config.yaml`. So
  before `setup --distro <x>` runs `add-distro`, the adapter asks the tool for the
  layout its `config.yaml` records (the `layout` of `status --json`, run in the root with no
  `--distro`, read on exit 0 and on exit 1 as `validate` reads it): only a directory per distro
  goes on to `add-distro`. A flat answer is refused, exit 1, naming the recorded distro and
  its `cd <root> && <tool> sync --distro <recorded>` (with no distro recorded, a bare
  `cd <root> && <tool> sync`), which writes the resolved files again,
  after which `setup --distro <x>` refuses as above; no answer (another exit status, no
  document, no `layout`) is refused too, exit 1. While the tool's
  `.repos-manifest/moving.yaml` is there (a move that was stopped), every verb that reads the
  root refuses (all but `install`, `scope_for_pr` and `project_root`) and names `cd <root> && <tool> add-distro <the distro being added>`, which finishes it; a `setup --manifest ...`, or a
  `setup --distro` with other arguments, on such a root gets that refusal too, not "set up
  already". A session may be started at the root or in a
  layer's directory (ADR-0023's rule for a plain subdirectory; `session_root.sh` prints
  `subdir=<layer>`).
- **The distro.** The directory the call comes from decides (the owner, 2026-11-18). A call
  from inside `<root>/<x>/` (the calling directory taken as a physical path), where `<x>` is a
  real directory (not a link) directly under the physical root, other than `worktrees` and names starting with a dot, is for distro `<x>`,
  and only `<x>`: if the
  tool's last resolve for `<x>` cannot be used (no `resolved/<x>/layers.txt`, or it lists no
  layer), the call is refused, naming the tool's own `cd <root> && repos-manifest sync
  --distro <x>`; it never moves on to another distro. `setup` and `sync` from there run that
  sync without needing the resolve. The adapter does not read the tool's settings, so it
  cannot tell a distro's directory from another directory there: a directory under the root
  that is not a distro is taken as one and refused (as not a distro the tool resolved), since
  a wrong distro chosen without a word is worse than a refusal; except by `setup --distro
  <x>`, which takes only a directory the tool resolved, so from inside an unresolved
  `<root>/<y>/` (`<root>/docs`, or a distro recorded but not resolved) it adds or syncs
  exactly the distro `<x>` it names. A call from anywhere else (the
  root itself or a directory in it that this rule does not take, the registered worktrees
  directory outside a worktree that records a distro, or, with `--project <name>`, the
  workspace checkout or a directory inside another registered root; the dispatcher refuses a
  call from a directory inside neither the workspace checkout nor a registered root) is for
  the one distro under `resolved/` when there is exactly one, a
  resolve the tool has set aside while replacing it (`.<d>.old-*`, `.<d>.new-*`) counting as
  `<d>` with no usable resolve;
  otherwise `validate` checks every one, one after another, and fails naming each that fails
  (a `resolved/<d>/` with no usable `layers.txt` included, so a half-written resolve is not
  passed over), and every other call is refused and the distros listed. A call reads
  `layers.txt` once per distro, and every layer loop of the call goes over that read, so a
  `sync` that replaces `resolved/<distro>/` meanwhile (in two renames) cannot leave a loop with
  no layer. The rule, and which distros a call covers, is stated once, in the header of
  `adapter.sh`; the dispatcher passes the calling directory, `--from` or the current
  directory, as `ACTIVE_PROJECT_FROM`. The dispatcher refuses, for every verb and before the
  adapter loads, a call whose directory (`--from <dir>` when given, else the current
  directory), taken as a physical path (a symbolic link counts where it points), is inside
  neither the workspace checkout whose `.agent/scripts/adapter` is run (its own
  `worktrees/workspace/...` included) nor a registered project root. On a root with several distros, then: registration passes from the
  workspace or a session at the root, since its gate runs `validate`; a package worktree is
  made with `worktree_create.sh --project <name>` called from inside `<root>/<distro>/`
  (every adapter call it makes comes from that directory, so all read that distro), and
  from the root it is refused before anything is made; any other verb is run from inside
  `<root>/<distro>/` (a call to the adapter itself may give its own `--from <root>/<distro>`
  instead). A package worktree carries its distro: `worktree_create.sh` asks the adapter's
  `session_distro` first, from the directory it is called from, and records the answer in the
  worktree's `.worktree-repos` header as `distro=`; a call from inside the worktree (wherever the
  registered worktrees directory is) then chooses that distro, after the distro-directory rule
  and before "the one distro". An unresolved recorded distro is refused, naming the tool's sync
  for it, never replaced by another; a worktree made before the field has none and is refused
  on a root with several distros, as before; a `.worktree-repos` that is there but is not a regular file (a link
  to nothing, a directory, a named pipe; refused without being read, so a pipe cannot block the
  call), one that cannot be read, or one whose `distro=` is empty, is refused, never read as no distro recorded. A call from inside the registered worktrees
  directory never takes it for a distro's directory, whatever its name. A session may be started inside `<root>/<distro>/` when the root holds no
  `.claude` and no `.mcp.json` (ADR-0023, owner 2026-11-30; `session_root.sh` then prints
  `subdir=` with the directory's name, never read as a distro), and its calls then come from
  that distro's directory, so the adapter's `session_distro` names that distro; such a session has
  its own memory, history and approvals, apart from a session at the root. A session says
  which distro it is working on through the adapter: `/start-task` and `/run-issue` ask
  `session_distro` once, from the session's directory, and report the name it prints (at the
  top of a root with one distro, that one), or its refusal as it is (several distros and the
  session in none of them); they say nothing about a distro when it prints nothing.
  `setup --distro <x>` names its distro itself, for a distro being added: it is taken from
  a directory that chooses no distro (the root itself, for one, or, with `--project <name>`,
  the workspace checkout or a directory inside another registered root), and from
  inside `<x>`'s own directory or a worktree recorded for `<x>`; from inside another distro
  `<y>`'s directory, or a worktree recorded for `<y>`, it is refused (exit 2), naming both
  and where to run it from. The argument never overrides the calling directory.
- **`setup` and `sync`** run `repos-manifest sync --distro <distro>` in the root: `--distro
  <x>` from inside `<root>/<x>/`, from elsewhere the one resolved distro's name; `sync` with
  no `--distro` only from outside every distro's directory when nothing is resolved yet.
  `setup --distro <x>` (issue 503 part 3b) adds a distro: the adapter checks `<x>` against
  its own distro-name rule (lowercase letters, digits and `_`, narrower than the tool's, and
  not `worktrees`: `<root>/worktrees` is the default worktrees directory, the one used when
  the registry line has no `worktrees=`, and the distro-directory rule never takes a
  directory of that name for a distro; `setup --distro` refuses the name with exit 2 before
  anything runs, `setup --manifest ... --distro` refuses it the same way, and the bootstrap
  route's distro check refuses it with exit 1, while the rules after the distro-directory
  rule still take a recorded `distro=worktrees` or a `resolved/worktrees/`), then, with
  `resolved/<x>/` there (a copy the tool set aside while replacing it, `.<x>.old-*` or
  `.<x>.new-*`, counts as there, as in the adapter's header), runs `repos-manifest sync
  --distro <x>`, and otherwise, once the tool's `status --json` says the layout is a directory
  per distro (a flat root with no resolved files is refused, under "A flat root" above),
  `cd <root> && repos-manifest add-distro <x> --yes`, which records the distro, makes `<root>/<x>/` and syncs it. The tool writes `resolved/<x>/`
  before any clone, so the same command after a first sync that did not finish runs `sync`;
  the tool's own refusals (a distro the manifest does not list, one recorded with no
  resolved files, a `<root>/<x>` already there) are passed through as it words them. After a
  failed `add-distro` the adapter adds one line: if the tool's output names `repos-manifest
  sync --distro <x>` (a distro recorded already, a first sync that did not finish, a stop
  after recording), that step works from any directory as `cd <root> && repos-manifest sync
  --distro <x>` (the adapter reads neither the tool's output nor its settings to tell the
  cases apart, so the line is worded for the case, not claimed). They
  pass its output and exit status through
  (0; 1 when a repo that is not optional failed, a distro was reported, or on a refusal; 128+n
  on a signal). The adapter pulls, fetches and moves no clone on this route. The tool's `sync`
  clones what is missing and updates a clean clone that is there by the rules in the tool's
  design (under "sync"); a clone with local work is left as it is and reported. When the layers changed, `sync` says that
  package worktrees made before keep their old environment script.
- **`build`** runs the tool's build (#503 part 4): with the inherited prefix paths cleared
  and `/opt/ros/<distro>/setup.bash` sourced first in the adapter's shell, it runs
  `cd <root> && repos-manifest build --distro <distro> -- --symlink-install --cmake-args
  -DCMAKE_EXPORT_COMPILE_COMMANDS=ON <the caller's arguments>` and passes its output and exit
  status through. The tool builds the layers in order, gives colcon the repos on disk as
  `--base-paths`, keeps its record of what it built and writes `<root>/<distro>/setup.bash`
  (`<root>/setup.bash` on a flat root).
  The adapter's `build` takes no layer argument; one layer is built with the tool itself.
  The caller's arguments reach every layer, so package selection works through the adapter
  only as far as the tool allows it on every layer: the tool refuses `--packages-select` and
  the like for a layer not built yet, and `--packages-up-to` (and the other selections colcon
  must find in each layer) when the run builds two or more layers. When the tool refuses a run
  so (the adapter recognizes those two refusals on the tool's stderr, which it keeps only when
  the arguments hold an option the tool counts as selection: not `--packages-skip`,
  `--packages-ignore`, their `-regex` forms or `--packages-skip-build-finished`), the
  adapter says to build without selection first, or to run the tool's step with the distro's
  environment sourced, the prefix paths the adapter's own build clears cleared first
  (`unset COLCON_PREFIX_PATH AMENT_PREFIX_PATH CMAKE_PREFIX_PATH AMENT_CURRENT_PREFIX &&
  source /opt/ros/<distro>/setup.bash && cd <root> && repos-manifest build --distro <distro>
  <layer> -- ...`), since the step the tool itself names sources nothing and a shell with
  another workspace sourced would build against it. The adapter does not check the resolved keys before a build (the tool reads the
  resolved files itself), so a key with a directory in it builds; `env`, `test` and the other
  verbs below still refuse it.
- **`test`** stays the adapter's colcon loop over the resolved layers (the tool has no test
  command), each layer's colcon given as `--base-paths` the `src/<key>` directories of the
  repos its resolved `.repos` file lists that are on disk, as the tool's build gives them: a
  clone left on disk after the role or the groups dropped it is not tested. It follows the
  tool's build rule for what is not on disk: a listed repo that the resolved `optional.txt`
  does not name fails the run before colcon runs, naming each such repo and the tool's `sync`;
  an optional repo that is not there is left out; a layer with none of its repos on disk, every
  one of them optional, is skipped with a line. A layer whose resolved `.repos` file is missing
  fails the run before colcon runs, naming the file and the tool's `sync`, as the tool's
  build refuses it; one that cannot be read fails the run before colcon runs too.
- **`validate`** checks, for each distro it covers, the workspace's own records, then the
  checkouts through the tool's `status`. It fails when the registry line carries `role=` or
  `distro=`, or the settings file `source`, `source_ref`, `source_path` or `bootstrap_url`:
  each is a second record beside the tool's. A leftover `configs/manifest` or
  `configs/project_bootstrap.url`, which this route does not read, is noted without failing.
  It fails when the last resolve the adapter's other verbs read cannot be read (each layer's
  `.repos` file is there, and every key line is one the adapter reads). Then it runs
  `cd <root> && repos-manifest status --distro <distro> --json`, which reads the manifest
  from where the tool's `config.yaml` points, looks at each clone as it was last fetched and
  fetches nothing, and reads the document with the tool's own Python (`python3` beside the
  tool's executable). The exit status decides; the document says what to name:

  | `status` says | `validate` says |
  |---|---|
  | a repo that is not optional is `missing` | a ❌ line with the tool's text and its `sync` step; a failure |
  | a repo that is not optional is `not-a-directory`, `blocked-place`, `in-other-layer` or `unusable` (an emptied clone, one with no commit or no `origin`, a version not in the refs of its last fetch) | a ❌ line with the tool's text; a failure |
  | an optional repo in one of those states | a ⚠️ line; no failure |
  | `skipped` (an optional repo that is not there) | counted in the pass line |
  | `different` (another version) or `left-alone` (a rebase in progress, a link, a sparse checkout, ...) | a ⚠️ line; no failure, as `status` exits 0 for them |
  | local changes or unpushed commits | a `NOTE` line; no failure, as `status` exits 0 for them |
  | a `not_in_manifest` path | a ⚠️ line; no failure |
  | the distro's manifest cannot be read or resolved (its `problem`) | a ❌ line; a failure |
  | no document, an exit status other than 0 and 1, a format other than 1, a distro entry with no `problem` and no `repos` or `not_in_manifest` list, a state the adapter does not know, or a document whose verdict and the exit status disagree | a ❌ line naming it; a failure, so a change in the tool's contract is seen |

  The repos `status` names, by layer, are compared with the keys of the last resolve: a
  difference (a manifest change the tool's `sync` has not resolved yet) is a warning naming
  that `sync`, not a failure. The success line, one per distro, counts the manifest's repos
  (as expected, with a warning, optional and skipped, which add up to the total), names a
  `not_in_manifest` path and the out-of-date warning apart from those counts, and says the
  clones were read as last fetched. Since `status` reads the manifest, `validate` now also
  fails when the manifest cannot be read, or when a repo that is not optional was added to it
  and not synced yet.
- **`env`, `repos`, `repo_pin`, `worktree_repos` and `worktree_env`** read the same files and
  directories, so package worktrees work as on the bootstrap route.
- **A `.repos-manifest/` the adapter cannot use** is an error, never another route, so a root
  the tool set up never reaches the bootstrap route's fetch. One message says what is wrong as
  far as the adapter can tell (it is not a directory, or a link to nothing; it cannot be read;
  nothing is resolved yet) and names the way out: the tool's `sync` in the root when nothing
  is resolved; otherwise fixing or removing that path and setting up again with the tool's
  `init` in an empty directory (the tool's `sync` would refuse such a path too).
- **Every next step that is the tool's `sync`**, on this route, is written by one helper as
  `cd <root> && <tool> sync`, with `--distro <d>` when the distro is known, the tool by the
  workspace's installed path: never an adapter verb, because registration refuses such a root
  and rolls the project back before one could run, and from the root of a system with several
  distros the adapter's `sync` refuses.
- **A repo key line the adapter's reader cannot read** in a resolved `.repos` file is refused
  by name, so none is passed over without a word. It reads a key of letters, digits, `.`, `_`
  and `-`, bare or in the single quotes the tool writes around a key YAML would read as a
  number or a boolean (`'123'`, `'on'`). A key with a directory in it, such as
  `grp/repo`, which the tool allows, is one case: the adapter and `worktree_create.sh` do not
  read it yet (a later part reads it). Every verb that reads the resolved `.repos` files
  refuses it; `build` alone does not, since the tool's build reads them itself.

After a package pull request merges, `merge_pr.sh` fast-forwards the root's clone of that
repo, when it is clean and on the pull request's base, past the commit the tool recorded for
it in `state.yaml`. That is the move the tool's `sync` makes to a clean repo that is still
on the manifest's version: the next `sync` finds the clone on the manifest's branch and records
its commit, or fast-forwards it further. The tool's `status` treats such a clone as
expected. `adapter build` (the tool's build) then rebuilds the layer.

### Worktrees

For issue work in a package repo, the adapter makes a worktree of that repo and writes an
environment script for it. The script sources the ROS distro, then each lower layer of the
main checkout, then the main checkout's copy of the same layer, then the worktree's own
build. `layers/main` holds the default checkouts on the bootstrap route, and
`<root>/<distro>/<layer>` on the tool route (`<root>/<layer>` on a flat root); no issue work is
done there. A lower layer with no
`install/local_setup.bash` when the worktree is made is named in a note on its creation. On the
tool route the worktree's `.worktree-repos` header records the distro its creation chose
(`distro=`), and the adapter reads it from inside the worktree (under "The tool route").

### Installing the resolver

`make install-repos-manifest`, which `make setup` includes, installs the pinned release of the
tool (`.agent/repos-manifest.version`, from its repository, rolker/repos-manifest) into the
workspace's shared `.venv` in the main checkout; the adapter refuses a tool older than its
version floor (`_RC_MANIFEST_MIN_VERSION`), naming that target. The adapter runs
`.venv/bin/repos-manifest` from there and does not look on `PATH`.

## The design we are working towards

Nothing in this section is built beyond its first cut, the tool route under "What exists
today". It depends on two things outside the workspace's own code:

- tool commands and options that are not built yet (`--manifest-ref` on `add-distro`;
  `show`, `init`, `add-distro`, `sync`, `build` and `status` are), which the tool's roadmap
  has;
- some of what the adapter relies on today, which the tool's design does not promise yet. It
  is listed under "What the tool has to give".

### The case it is designed for

The owner's example of how setting up a project could start (2026-11-18): make a directory,
start a session in it, and ask for the project to be set up and onboarded from the repo it
lives in, for more than one distro, starting with one. It is an interactive session, and the
agent asks for what the request leaves out.

```
mkdir ~/project11
cd ~/project11
claude
> set up and onboard project11, which lives at rolker/unh_marine_autonomy on GitHub,
  to work on several distros, starting with rolling
```

What has to happen behind that request:

1. The session is in a directory that is not registered. The workspace offers to register
   it as a project root.
2. The agent asks where the manifest is, if the request does not say. The owner
   (2026-11-18): "At first, it might be a local file or not even exist, then once it gets
   added, it would be from github probably." So the answer may be a file on the local disk,
   a file in the named repo, or that there is none yet, in which case one is written in a
   scratch place first.
3. The session shows what the manifest comes to for a role and that distro
   (`repos-manifest show`) and asks before fetching the project's repos. Reading the
   manifest and its parents, which `show` needs, happens before the question.
4. `repos-manifest init --distro-dirs` sets the directory up with one directory per distro,
   holding the first distro only, as the request asks for several distros. Asked for one
   distro and nothing more, the workspace sets the directory up flat instead (below).
5. The distro is built, and the project is onboarded as any other.
6. Later, `repos-manifest add-distro` adds another distro to the same directory, without
   moving the first.

### A project instance is a system directory

The tool sets a system up in one directory, with a `.repos-manifest/` folder that records
the manifest, the role, the distros and where repos are fetched from. A project instance of
type `ros2_colcon` is such a directory, and it is the root a session is started in.

Set up for one distro with nothing else said, the directory is flat, with no directory per
distro: the owner's decision (2026-12-01) was "Flat by default" (issue 625). Registration
and the adapter's `setup --manifest` pass `--distro-dirs` to `init` only when it is given to
them (`register_project.sh`, `register_session_root.sh` and `setup` each take it). A flat
directory holds that one distro, each layer in a directory of its own at the top:

```
~/project11/
  .repos-manifest/
  src/                 (the unnamed layer's repos)
  underlay/  core/  ...
  setup.bash
```

With `--distro-dirs`, each distro has its own directory from the first on, so adding a distro
later moves nothing:

```
~/project11/
  .repos-manifest/
  rolling/
    underlay/  core/  ...
    setup.bash
  jazzy/
    ...
```

A flat directory gains a second distro by the tool's `add-distro`, run in the directory
(issue 625 part 2): it moves the directory's one distro into `<root>/<distro>/` without cloning
again, removes that distro's `build/`, `install/` and `log/` (they hold the old paths; the
owner's "Remove them (Recommended)", 2026-12-01), so its next build is a full one, and then adds
the new distro; after it the directory has a directory per distro. Uncommitted and unpushed
work moves with its clone. It asks first, and refuses with nothing changed when a clone has
linked work trees (a package worktree among them). The adapter does not run it: its
`setup --distro <other>` on a flat root refuses and prints the tool's command, and on a flat
root whose resolved files are gone (where `--yes` would skip the question) it asks the tool
for the layout first and refuses. How the move
goes, and what a stop leaves, is in the tool's design ("On a flat system" under "Adding a
distro").

The adapter becomes thin: each of its verbs calls one of the tool's commands in the
instance's directory, for one distro.

| Adapter verb | Today | Target |
|---|---|---|
| `setup` | On the bootstrap route: fetch `bootstrap.yaml`, clone the repo it names, `vcs import` per layer; run again, it imports what is missing | `repos-manifest init` for a directory that is not set up yet, with `--distro-dirs` when it is asked for (flat otherwise); `repos-manifest add-distro` for a distro an instance with a directory per distro does not have yet (built: the adapter's `setup --distro <x>`, without `--manifest-ref`; on a flat instance the person runs the tool's `add-distro <x>` in the directory, which moves its distro first and which that `setup --distro <x>` prints), with `--manifest-ref` when that distro's manifest is on a branch of its own (how that version is given is part of how a session names its distro, under "Not decided"); `repos-manifest sync` for a distro that is set up, which clones what is missing |
| `sync` | On the bootstrap route: update each repo with git | `repos-manifest sync` |
| `build` | `colcon build` per layer | `repos-manifest build`, with that distro's environment sourced first |
| `test` | `colcon test` per layer | Stays in the adapter: `colcon test` per layer, over the layers the tool resolved. The tool has no test command |
| `validate` | On the bootstrap route: fail when a layer file or a checkout is missing | Fail when `repos-manifest status` exits 1: a repo the manifest calls for is missing, is not at its place, or is there and unusable (not a git repo of its own, no commit checked out, no `origin` url, its version not found among the refs of its last fetch, or git cannot read its state), or a distro's manifest cannot be read or resolved, or the system directory cannot be read. Work in progress and lasting setups that `sync` leaves alone (a rebase or merge in progress, an `index.lock`, a sparse checkout, a link at the repo's place) are reported and do not fail it |

`setup`, `sync`, `build`, `test` and `validate` each act on one distro of the instance: for
the adapter's commands, the one the directory the call comes from chooses, except that
`validate` from outside every distro's directory checks each distro in turn, and `setup
--distro <x>` from outside every distro's directory names the distro it adds, and from inside
`<x>`'s own directory or a worktree recorded for `<x>` it is that same distro (under "The tool
route"). A session may be started inside a distro's directory (ADR-0023). On a flat instance
every call is for its one distro, and a session may be started at the root or inside a
layer's directory.

Which route an instance is on is decided in this order, until the bootstrap route is removed:

1. The instance's directory holds `.repos-manifest/`: the instance is on the tool.
2. Otherwise: the bootstrap route. A `source` set in the settings file selects no route; such
   an instance is refused (under "What is recorded for a project instance").

The test is the folder being there, as built today (`validate` calls `status` once the route
is chosen, not to choose it). A folder the
adapter or the tool cannot use, one whose record cannot be read included, is an error that
names the next step, not a sign that the instance is on another route: falling through would
send a root the tool set up to the bootstrap route's fetch. A `status` that reports a missing
repo has answered: the instance is on the tool, and `validate` fails. The tool's design has `init`
make the folder and its record in one step and then sync, so an interrupted `init` leaves
either nothing, and registration is run again, or a system whose first sync is finished
with `sync`.

An existing instance is not converted in place. Its layout is `layers/main/<layer>_ws`, the
tool's is `<layer>/` (flat) or `<distro>/<layer>/` (with a directory per distro), and its
checkouts may hold work.
It is moved by setting up a new directory with the tool, after work in the old checkouts has
been pushed, and it keeps working on its current route until then.

A person can run the same commands by hand in the instance's directory and get the same
result as an agent going through the adapter.

### What the tool has to give

What the adapter needs from the tool is asked of the tool, not rebuilt in the adapter. The
status it reads and a manifest read from a git repo are given now. The rest is what the removed
manifest route gave and the tool's design does not give yet, so a root on the tool route goes
without it until the tool does:

- **A status a script can read.** The tool gives it now: `repos-manifest status --json`
  prints one document a script can read, which also gives the role and the distros the system
  directory was set up for, and `status` exits 1 when a repo the manifest calls for is missing,
  not at its place or unusable. The adapter's `validate` reads it on the tool route (#503
  part 4, under "The tool route").
- **Protection against two runs at once.** The adapter's manifest route, removed in issue
  569, locked its fetch and resolve. The tool's design has no lock.
- **A manifest read from a git repo.** The tool gives it now: a manifest given to `init` as a
  file in a git repo is read from the repo afresh at every `sync`, `status` and `show`, with
  `git` as it is set up on the machine, so a root never goes on using an old manifest without
  a word, as on the removed manifest route, which fetched a URL `source` afresh on every
  `setup` and `sync`. Until the tool's `local_manifest` is built, a manifest edited in the
  clone of its repo is not read. Registration hands the git form to `init` with
  `--manifest-path` (under "The tool route").
- **Time limits on fetches.** The removed manifest route bounded its fetches, and the
  resolver bounded its clones of parent manifests. The tool bounds its read of a manifest
  from a git repo when there is no terminal, at 60 seconds, and at 1 MiB for the file; its
  design sets no limit on `sync`'s fetches of the repos.
- **A failed resolve changes nothing.** The removed manifest route kept the previous
  generated directory when a fetch or a resolve failed, and swapped the new one in whole.
  The tool's `resolve` replaces its output whole or not at all, which also keeps a reader
  from seeing half of it
  (the tool's design, under "resolve"). The tool's `sync` updates the manifest's own clone
  before it resolves, so a manifest that does not resolve can leave that clone moved
  forward; the resolved output and every other repo have to stay as they were, and `sync`
  has to say that the manifest is what failed.
- **A manifest named by a commit.** `source_ref` could name a commit on the removed manifest
  route. The tool's git form takes a branch or a tag, so a manifest pinned to a commit is set
  up with a branch or tag until the tool takes a commit.

Three of the removed manifest route's guarantees are covered by the tool's design as it is:
it reads the manifest file again on every `sync` (from the local disk, or from its git repo
for a URL `source`), its `sync` deletes nothing and leaves local work alone, and an
interrupted `init` leaves either nothing, in which case registration is run again, or a
system whose first sync `sync` finishes.

One is given up on purpose. The removed manifest route refused plain `http` and a URL that
carried credentials, and cloned a parent manifest's repo with none of the user's git
configuration, so that no hook or filter driver ran. The tool allows `http` for networks a person trusts,
does not look for credentials in a URL, and uses `git` as it is set up on the machine, by
the owner's decision on how far the tool's checks go (2026-11-17): a manifest is read like
any code about to be run. What the
tool does check is in its spec, under "Reading a manifest before using it".

`validate` no longer catches a directory that was set up from the wrong manifest, role or
distro. The removed manifest route's `validate` could, because the workspace held a second
record to compare with. In the
target there is one record, in the instance, and nothing to compare it against; `show` and
`status` say what it holds. The order in which `sync` updates the manifest and the repos, and how it knows
what it last put each repo on, are the tool's and are in its design.

### What the workspace records

The registry line keeps what the workspace needs to find an instance and start a session in
it: its name, its type and its path.

Everything about the manifest is given once, at registration, and passed to `init`: the
manifest's location, the role, the first distro, extra groups, where to fetch from and extra
remotes. After that the tool's record in `.repos-manifest/` is the one record. The workspace
asks the tool for the role and the distros when it needs them, through `status`, and keeps no
second copy that could disagree. The one thing it reads from `.repos-manifest/` directly is
the resolved `.repos` files and layer order, which are the tool's stated output. On the tool
route none of the five records below is read, and `validate` refuses each one it finds.
Registration with `--manifest` (under "The tool route") does this today: the role, the distro, the groups and the fetch prefix go to `init` and nowhere
else, and the same for a manifest in a git repo, given with `--manifest-path`. Until every instance is on the tool, the bootstrap route still reads `distro=` from the
registry line. `source`, `source_ref` and `source_path` are read by no route (the manifest route that
read them is removed); they stay accepted in the settings file until all five go together.

The settings keys map onto the manifest's location in its git form, as given to `init`:

| Settings key | Target, as given to `init` |
|---|---|
| `source` (a URL) with `source_ref` and `source_path` | The target: the manifest as a file in a git repo, its URL, `--manifest-ref` (a branch or a tag; see "What the tool has to give" for a commit) and `--manifest-path`. The path is always passed, `manifest.yaml` when none was given, because `init` refuses a URL given without `--manifest-path`. The tool reads the file from the repo afresh at every `sync` (under "A root that sets `source`") |
| `source` (a path) | The manifest as a path on the local disk |
| `role=` and `distro=` on the registry line | `--role` and `--distro` |
| nothing | `--with`, `--fetch-from`, `--remote` |

Starting a project that has no manifest yet needs nothing more: the instance is registered
with a manifest at a scratch path. When the manifest is later added to one of the project's
repos, the recorded location is changed to the file in that repo and its place in the
checkout, in the way the tool's design gives for changing them after `init`.

### What the adapter stops doing

- Fetching the manifest with its own git code, afresh on every `setup` and `sync` (done:
  the manifest route is removed, issue 569).
- Keeping generated directories, a link to the current one and its lock, and a record of
  where each came from (done, with the manifest route). The tool's `.repos-manifest/` folder
  takes their place.
- Reading `.repos` files with its own parser to update repos one at a time.
- The `layers/main/<layer>_ws` layout. The tool's layout is `<layer>/` in the instance's
  directory (flat), or `<distro>/<layer>/` with a directory per distro.

### What stays in the workspace

- **Worktrees.** Issue work in a package repo is done in a worktree of that repo, never in
  the instance's own checkouts. The environment script for a worktree keeps its order: the
  distro, the layers below, the instance's copy of the same layer, then the worktree's own
  build. It changes to take the layers, their order and the repos in each from the tool's
  resolved output, for the distro the worktree is for. `sync` goes on saying when a
  worktree's environment script no longer matches the layers.
- **The distro's environment.** The tool builds in the environment it is run in. The adapter
  sources the distro's setup file before it calls `build`, as it does today.
- **Sessions, issues and reviews.** Nothing about them changes.

### Installing the tool

`make install-repos-manifest`, part of `make setup`, installs the pinned release of the tool
from its own repository (rolker/repos-manifest, the version in `.agent/repos-manifest.version`)
into the workspace's shared `.venv` (#675). The pin is a git tag until the tool is published
as a package (rolker/repos-manifest#8); the workspace then installs it from there.

### Retiring the bootstrap route

The bootstrap route reads a directory of hand-written layer lists from a clone. Once a
project has a manifest in the new format and its instances are set up from it, the route has
no user and is removed, with `bootstrap_url` and `configs/manifest`.

## Not decided

- How a session gives the version of the manifest for a distro it adds whose manifest is on
  a branch of its own (`add-distro --manifest-ref`; the tool's `add-distro` is built without
  `--manifest-ref`, issue 509). Which
  distro the adapter's commands act on is decided: the directory the call comes from (under
  "The tool route"), and a session may start inside a distro's directory (ADR-0023), or a
layer's directory on a flat root. A
  worktree's environment script is written for one distro, the one its creation chose.
- Which distro runs on the host and which in a container. That is a fact about a machine. It
  would be recorded with the instance, and the adapter would use it to decide where `build`
  runs.
- Help with package dependencies. The tool does not check that a role's repos include what
  their packages depend on. The workspace could, when a manifest is changed.
- Work on field machines. The tool fits fixes made directly on a field machine and pushed to
  a private server. Bringing those changes back for review is a workflow of its own, which
  this workspace does not have.
