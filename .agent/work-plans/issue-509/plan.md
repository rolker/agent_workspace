# Plan: repos-manifest: `add-distro` adds a distro to a system directory

## Issue

https://github.com/rolker/agent_workspace/issues/509

## Context

`init --distro-dirs` sets up a system with a directory per distro; nothing adds a second one.
The scope is fixed by the `## Checkpoint` in `progress.md`: the core command only. Verified on
this branch: `cli.py` has no `add-distro` parser; `sync.sync_distros(system, config, plan, env)`
syncs given `Planned` distros, each under the per-distro lock (`sync_distro` calls
`hold_build_lock(..., holder="sync")`, refusing when held); `sync.resolve_for` resolves one
distro under the system's role, groups and `fetch_from`; `system.read_recorded_manifest` reads
the manifest as every command does; `system.replace_file` writes aside and renames; `Config`
holds `distros` as a list of names (`read_config` takes no key inside a `distros` entry).
Fetch time limits (`fetch.TIME_LIMIT`, 60 s) sit inside the manifest read and the clone, so
`add-distro` gets them by using those paths.

## Approach

1. **New module `src/repos_manifest/add_distro.py`, `run_add_distro(name, yes) -> int`**, shaped
   like `init.run_init`: `signals_end_the_run`, a `recorded` flag for the stop message, one
   `reporting_oserror` block. Order, per the design's table (no fetch first):
   a. `find_system(current_directory())` (so it works from inside a distro directory); none: the
      same error `sync` gives. `read_config`.
   b. Name not matching `manifest._NAME` (export it as a public name; do not copy the regex), or
      `casefold()` equal to a recorded distro that is not the same string: Refusal "Use another name".
   c. `config.layout == flat`: Refusal "Set up a new directory with `init --distro-dirs`".
   d. `name in config.distros`: Refusal, next step `sync --distro <name>`.
   e. `system/<name>` exists (`os.path.lexists`, so a dangling link counts): Refusal "Move it out of the way".
   f. Git form: `require_tools()` before the read (as `sync` does); `read_recorded_manifest`;
      then a manifest with `distros is None`: Refusal "no distro to add"; not listing `name`:
      Refusal "add the distro to its `distros:`" (the manifest is read from git afresh, so the
      next step names the file the manifest is, not a branch).
   g. Resolve before anything is written: `resolve_for(manifest, new_config, name, fetch_from_named(system))`
      with `new_config` = config plus the new name, then `plan_distros`. A manifest that lacks the
      system's role, a group, or whose files cannot be written out refuses with the resolver's
      message plus "nothing was changed"; this settles the design's open question.
   h. No `--yes` and stdin not a terminal: Refusal "Give --yes" (same wording as `init`).
   i. Print the summary: reuse `init.summary(new_config, plan)` and `init.ask` (import, no copy);
      declined: print "Nothing was changed.", exit 1.
2. **Record, then sync that distro only.** Under a short lock on `.repos-manifest/config.lock`
   (new `hold_config_lock` in `system.py`, the `flock` open of `hold_build_lock` without its
   holder text; nothing else writes `config.yaml`, so only two `add-distro` runs contend),
   re-read `config.yaml` after taking the lock, repeat checks b to d on what was read (a run
   that lost the race is refused as "already recorded", not overwritten), then
   `replace_file(system, config path, config_text(new_config))` with signals held, set the
   `recorded` flag, `os.mkdir(system/name)`, release the lock. Then
   `sync_distros(system, new_config, plan, env)`: the per-distro sync, with its own distro lock,
   state entry, resolved files and `setup.bash`; no second clone path. `run_add_distro` prints
   "Distro <name> is added." when `closing(results)` is 0, and `closing`'s lines otherwise.
   A failure or stop after the record says `sync --distro <name>` finishes it.
3. **`cli.py`**: `add-distro` parser with the positional `name` and `--yes`; `cmd_add_distro`.
   `--manifest-ref` and `--` arguments are not offered (argparse exit 2, "unrecognized arguments").
4. **`init`'s messages now name `add-distro`** (consequence): row 1 ("`sync`, or `add-distro <name>`
   for a system set up with `--distro-dirs`"; the second half only when `found`'s config has that
   layout) and the unlisted `--distro` with `--distro-dirs` row ("set up with the distros it
   lists, add the distro to its `distros:`, then `add-distro <name>`"; no `--manifest-ref`, which
   `add-distro` does not take yet). `tests/test_init_refusals.py`: drop `add-distro` from
   `NOT_BUILT`; the two rows' tests assert the new next step; add an assertion that no `init`
   message names `add-distro ... --manifest-ref`.
5. **Tests** (new `tests/test_add_distro.py`, local git repos, the `two`-style fixtures of
   `test_sync_distros.py`, run through `helpers.run`): success (second distro cloned, its
   `resolved/<name>/`, `state.yaml` entry and `setup.bash`; the first distro's directories,
   `resolved/<first>/` and its state entry unchanged by `snapshot`; `config.yaml` gains exactly
   the entry); from inside the first distro's directory; one test per refusal row, each with
   `snapshot` equal before and after, exit 1 and the next step in the message, covering: name
   rule, case twin (and the exact repeat giving "already recorded", not the twin row), flat
   system, already recorded, `<name>/` exists (a file, a directory, a dangling link), manifest
   with no `distros:`, manifest not listing it, role missing for the distro, group missing,
   non-terminal without `--yes`, declined at the question, `--manifest-ref` rejected (exit 2),
   a lock held on the new distro by another sync (nothing changed, as `sync` refuses), a held
   config lock. Interruption: `Stopped` raised from `sync_distros` after the record (monkeypatch,
   as `test_interrupted.py` does for `init`) gives "stopped by SIGINT; run `repos-manifest sync --distro <name>` to finish" and exit 130;
   the directory made, no `state.yaml` entry; `sync --distro <name>` then gives a tree equal to
   a system that ran `add-distro` whole (commits dropped from the comparison, as there). A
   clone that fails (missing remote): exit 1, the distro stays recorded, `sync --distro` is the
   next step. Update `test_cli.py` if it lists subcommands.
6. **Docs, same change (ADR-0017)**: `tools/repos-manifest/docs/design.md`: "Adding a distro"
   states what is built (`add-distro <name> [--yes]`, the order above, the lock, stdout and exit
   status) and moves `--manifest-ref`, `manifest_version` and `--` to "Not built yet"; the
   Refusals note ("The `add-distro` rows are not built") becomes "the `--manifest-ref` row is not
   built"; the `init, sync` tools row becomes `init, sync, add-distro`; a row for a terminal
   input and `--yes` extended to `add-distro`; "Which manifest a distro reads" and the sync edge
   case "lacks the system's role" lose their "not built" notes; "What is built" gains the
   command and `add-distro` leaves "Not built yet"; the Open questions entry goes.
   `docs/manifest/design.md` line 339 (drop `add-distro` from the not-built list) and the
   `--manifest-ref` "Not decided" entry at 564 (the tool's `add-distro` exists, without it);
   `docs/manifest/roadmap.md` line 28 (all six commands are built; give it a check as its
   neighbours have, if the vocabulary allows a file check); the tool's `README.md` and
   `docs/roadmap.md` where they list commands.

## The command line the adapter will call

`repos-manifest add-distro <name> --yes`, run from the system directory or below it. Success:
the summary and per-repo lines on stdout, then `Distro <name> is added.`, exit 0. A refusal:
one `ERROR: <condition>. <next step>` line on stderr, exit 1, nothing changed. Declined or
non-terminal without `--yes`: exit 1 (the latter a refusal). A clone failure after the record:
`ERROR` lines, a closing line naming `sync --distro <name>`, exit 1, the distro stays recorded.
A stop signal: one line, exit 128 plus the signal, and it says whether the record was made.
The adapter's `setup` is not changed in this pull request (issue 503, later part).

## Files to Change

| File | Change |
|------|--------|
| `tools/repos-manifest/src/repos_manifest/add_distro.py` | New: the command |
| `tools/repos-manifest/src/repos_manifest/system.py` | `hold_config_lock` |
| `tools/repos-manifest/src/repos_manifest/manifest.py` | Public name for the name rule |
| `tools/repos-manifest/src/repos_manifest/cli.py` | Parser, `cmd_add_distro`, module docstring |
| `tools/repos-manifest/src/repos_manifest/init.py` | Two messages name `add-distro` |
| `tools/repos-manifest/tests/test_add_distro.py` | New |
| `tools/repos-manifest/tests/test_init_refusals.py` | `NOT_BUILT`, two rows |
| `tools/repos-manifest/docs/design.md`, `docs/roadmap.md`, `README.md` | As step 6 |
| `docs/manifest/design.md`, `docs/manifest/roadmap.md` | As step 6 |

## Prior Art

`init.py` (refusals before anything is made, aside-and-rename of `config.yaml`, the stop
message with `FINISH`), `sync.py` (`sync_distros`, `resolve_for`, the distro lock),
`test_interrupted.py` (the interruption test). Taken as they are. Rejected: a second clone
path, and a lock held across the sync (it would collide with `sync_distro`'s own lock on the
same file).

## Serves

"Flexibility" (`README.md#workspace-goals`): one root holding several distros, starting with
one, adding more; `tools/repos-manifest/docs/design.md#adding-a-distro` (root:
`docs/design.md#registry-and-adapters`).

## Design Picture

Changes the tool's own design: "Adding a distro", "Refusals", "What is built", "Not built yet",
"Open questions"; and the root's manifest-part lines in `docs/manifest/design.md` (339, 564) and
`docs/manifest/roadmap.md` (28), as in step 6.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | Core command only; three items cut, listed below |
| Keep one current design | Step 6, same change |
| Enforcement over documentation | A test per refusal row; the `NOT_BUILT` helper stays |
| A change includes its consequences | Step 4 and the doc lines |
| Test what you ship | Step 5, local repos only |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 | Yes | Step 6 |
| ADR-0022 | Yes | Part's design edited; root lines named |
| ADR-0013 | Yes | `progress.md` entries |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| `add-distro` exists | `init` rows 1 and 9 messages, `NOT_BUILT` | Yes |
| `add-distro` exists | design rows and notes, manifest-part design and roadmap | Yes |
| `add-distro` exists | the adapter's `setup` (call it) | No: issue 503, later part |

## Decisions made (owner may veto)

Left out, as beyond adding a distro to a root that has one:

- **`--manifest-ref` and `manifest_version`.** Not offered on `add-distro` (argparse refuses it,
  exit 2) rather than parsed and refused with a message: smaller. Later cost: a per-distro
  version in `Config`, `read_config`, `config_text`, and one manifest read per version in `sync`,
  `status`, `show`, `resolve`, `validate` and `add-distro`; a second pull request.
- **`-- <vcs import arguments>`.** Not built for `init` or `sync` either; later cost: one change
  for all three commands together.
- **The manifest's own local copy** (`local_manifest`, `sync` step 1). Not built; the acceptance
  line is dropped. Later cost: with `local_manifest`.
- **`--yes` and a terminal check for `add-distro`** are added to the design's table, since the
  command asks before it fetches; the adapter passes `--yes`.
- **`config.lock`** (step 2) is added so two `add-distro` runs of different names cannot lose
  one entry. Without it the second replace silently drops the first. About 20 lines. If vetoed,
  the race is written into the design as a known limit.
- **Removing a distro, a different manifest per distro:** out of scope as in the issue.

## Open Questions

None for the owner.

## Estimated Scope

Single PR. About 150 lines of source, 450 of tests, 80 of docs: smaller than `init`.
