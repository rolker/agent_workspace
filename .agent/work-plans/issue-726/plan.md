# Plan: A project's home repository for project-wide records

## Issue

https://github.com/rolker/agent_workspace/issues/726

## Context

A project of several repositories needs one place for project-wide records (the research digest of
#723, #728's runs). No setting names it, and no function turns a repository's name inside a project
into a checkout path: `registry_repo_slugs` (`_project_registry.sh` 879) returns forge slugs of
registered roots, and `adapter worktree_repos` answers per issue. The adapter verb `repos` already does
the name-to-path step: `adapter_repos` prints `name:path` for every package repository of every layer
(`ros2_colcon/adapter.sh` 2798-2816, skipping a folder that is not a git repository, 2807) and the
root's own checkout for `single_project` (`single_project/adapter.sh` 147-157).
`background_checks.sh` 337-338 calls it through the dispatcher from the main checkout.

Checked on this machine (read only): project11's root `/home/roland/project11` is no git repository;
its manifest layout is `distro-dirs` with one distro, and `unh_marine_autonomy` is at
`rolling/core/src/unh_marine_autonomy`, under the root.

Sequencing: implementation starts after #393's first pull request merges, then this branch rebases on
main. Expected from #393 PR 1 (check after the rebase, and adjust this plan inline if any differs):
`_resolve_work_plans_dir.sh` sources `_project_registry.sh`; its step "which project owns `dir`" reads
the registry from `registry_main_checkout` and refuses on a parse error or an unfound main checkout;
`project_records_get <root> <name>` in `_project_registry.sh` is the settings-reader pattern. If that
ownership step is inline in `records_root`, this change factors it into a helper both call, with no
change to `records_root`'s answers. #393 PR 2 (removing `PROJECT_RECORDS_LOOKUP_ISSUE` and exit 3) does
not touch what this plan adds; whichever lands second rebases.

## Approach

1. **The key.** `_PROJECT_FILE_KEYS` (901) gains `home_repo`; it stays out of `_PROJECT_RECORDS_KEYS`
   (903) and out of `project_records_default`, so it is set and unset alone. `_project_file_value_error`
   gets a branch: `^[A-Za-z0-9][A-Za-z0-9._-]*$` in the C locale (`_project_matches_in_c`), which
   refuses `/`, `..`, a leading `.`, blanks, control characters and any `owner/repo` or URL, naming the
   form ("the repository's folder name inside the project, as `adapter repos` lists it"). No forge or
   `gh` call. `single_project/unused_settings` lists it (a single-repository project's home is its own
   checkout), so `set` refuses it there and `check` fails a hand-written one.
2. **The settings reader.** `project_home_repo_get <root> <name>` in `_project_registry.sh`: prints
   the value, returns 1 when unset, 2 when the settings file is invalid (`project_file_entries`).
3. **The lookup.** `records_home_root [dir]` in `_resolve_work_plans_dir.sh`, beside #393's
   `records_root`; prints the checkout that holds the project's project-wide records:
   - `dir` in the workspace: the workspace checkout's top. Not registered: its git top (as #393's
     rc 1), or refuse when `dir` is in no git repository.
   - registered: the entry `dir` resolves to; a parent root to its default instance, the dispatcher's
     rule (`adapter` 260-262). `home_repo` set: run `<main>/.agent/scripts/adapter --project <name>
     --from <dir> repos` and keep the lines named `home_repo`. Unset: the root, when it is the top of a
     git repository (`git -C root rev-parse --show-toplevel` equals its physical path).
   - refuse (exit 1, stderr naming `home_repo` and `project_setting.sh set <name> home_repo=<repo>`),
     never falling back to the root or the inbox, when: unset and the root is not a git top; the
     adapter fails (no manifest layout, several distros and `dir` in none: its message is passed on);
     no line has the name (the message lists the names `repos` printed and says a folder that is not a
     git clone is not listed); two or more lines have it (the paths listed); the path is not the top of
     its own git repository. Exit 2: registry or settings file unreadable.
   The per-issue `records_root` is unchanged: records of an issue stay where #393 puts them.
4. **`project_setting.sh`.** `get` and `list` already print any stored key; the header gains a
   `home_repo` paragraph. `list` adds `# home_repo: <path>` or the refusal's first line, from the
   lookup run on the project's root. `set` checks the form only, since the repositories may not be
   cloned yet on a new machine.
5. **Onboarding.** `onboard-project` step 3 gains question b: for a project whose root is not a git
   repository and with `home_repo` unset, ask which of the names `adapter repos` prints is the home
   repository; store on a pick.
6. **Design, same PR.** `docs/design.md#worktrees` Target gains the rule: project-wide records go to the
   home repository; a record about one repository may go to that one, the caller's choice (#723,
   #728). The settings bullet of `docs/design.md#registry-and-adapters` lists `home_repo`. Named in the
   Worktrees text: the home checkout of a `ros2_colcon` root lies under the root, so a session at the
   root writing there stays under its root and no exception to "a session works only under its root"
   is needed. If #723's `Research and inspiration` section is on main by then, its sentence "decided in
   #726" becomes the rule; the research skill's fallback stays #723's. Change-log line.

Tests: `test_project_file.sh`: `set home_repo=unh_marine_autonomy` accepted and `get` prints it;
refused `a/b`, `..`, `.x`, `owner/repo`, a URL, a blank, a tab; refused on `single_project`; unset
alone leaves the records keys. `test_resolve_work_plans_dir.sh` (fixtures as `test_ros2_colcon.sh`
1558 and 4388 build them): non-git root with `home_repo` set resolves to `<layer>/src/<repo>`;
unset refuses naming the setting; name absent; same name in two layers; a plain folder of that name
(not listed); several distros from the root refuses; single-repository root resolves to the root;
workspace dir. `test_project_registry.sh`: `project_home_repo_get` set, unset, invalid file.
`validate_adapter.sh` passes with the new `unused_settings` line.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_project_registry.sh` | key, value check, header, `project_home_repo_get` |
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_home_root` (and the shared ownership helper if needed) |
| `.agent/scripts/project_setting.sh` | header; `list` line |
| `.agent/project_types/single_project/unused_settings` | `home_repo` with its reason |
| `.agent/projects.local.example` | the key |
| `.claude/skills/onboard-project/SKILL.md` | step 3 question b |
| `docs/design.md`, `.agent/knowledge/script_reference.md` | step 6; `_resolve_work_plans_dir.sh` summary |
| `.agent/scripts/tests/test_project_file.sh`, `test_resolve_work_plans_dir.sh`, `test_project_registry.sh` | as above |

## Prior Art

Taken: the adapter verb `repos` for name to path (layout stays the adapter's, ADR-0011/0012);
`unused_settings` for the single-repository refusal; the registry name grammar (header line 19) for
the value form. Rejected: an `owner/repo` value (forge-bound, the issue's decision); a new adapter verb
(`repos` already answers); reading layers in the registry (layout knowledge outside the adapter).

## Serves

Flexibility (projects of several repositories, no forge assumed), under `docs/design.md#worktrees`
(Target) and `docs/design.md#registry-and-adapters`.

## Design Picture

Changes the Worktrees Target (home repository rule) and the settings bullet of Registry and adapters,
in this PR (ADR-0017); #723's sentence too when it is on main.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | One key, one lookup; per-record choice left to callers |
| No silent failure | Every unresolved case refuses naming the setting; tested |
| Put each thing at the level it applies to | Layout from the adapter, value in the settings file |
| Verify before claiming | project11's layout checked; line numbers read on this branch |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0011/0012 | Yes | Through the existing `repos` verb, no type branching in scripts |
| 0016 | Yes | Home checkout under the root: no bend, stated in the design |
| 0017 | Yes | Design edits in the same PR |
| 0013 | No | No entry shape changes |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Settings keys | headers, example, design bullet, tests | Yes |
| A new lookup | `script_reference.md` summary | Yes |
| #723's sentence | `docs/design.md#research-and-inspiration` | Yes, if on main |
| Research skill writing to the home repo | #723 / #728 | No, follow-up there |

## Open Questions

- A root with several distros holds a checkout of the home repository per distro; the lookup uses
  the calling directory's (the adapter's rule) and refuses from the root itself. Host decision, open
  to the owner's veto: no guess of a distro.

## Estimated Scope

Single PR, after #393 PR 1 merges.
