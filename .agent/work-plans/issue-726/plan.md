# Plan: A project's home repository for project-wide records

## Issue

https://github.com/rolker/agent_workspace/issues/726

## Context

A project of several repositories needs one place for project-wide records (the research digest of
#723, #728's runs). No setting names it, and no function turns a repository's name inside a project
into a checkout path: `registry_repo_slugs` (`_project_registry.sh` 879) returns forge slugs of
registered roots, and `adapter worktree_repos` answers per issue. The adapter verb `repos` already does
the name-to-path step: `adapter_repos` prints `name:path` for every package repository of every layer
(`ros2_colcon/adapter.sh` 2798-2816, skipping a folder git does not see as a repository, 2807) and the
root's own checkout for `single_project` (`single_project/adapter.sh` 147-157). The dispatcher reads
the registry from its own checkout (`adapter` 81; `registry_file`, `_project_registry.sh` 246-248),
so `background_checks.sh` 338 calls the main checkout's `adapter --project <name> repos`.

Checked on the test machine (read only): project11's root is not a git repository; its manifest
layout is distro-dirs with one distro; `unh_marine_autonomy` is at
`<root>/rolling/core/src/unh_marine_autonomy`.

No "which project owns this directory" step exists in `_resolve_work_plans_dir.sh` today, on main or
on `feature/issue-393`: there `records_root <issue> [dir]` returns the git toplevel and defers reading
the registry to #393's second pull request. Host decision (open to the owner's veto): this issue
builds that ownership step as a shared helper with its own tests, and #393's second pull request uses
it; it does not wait for #393. Implementation still starts after #393's first pull request merges
(both edit `_resolve_work_plans_dir.sh` and its test file), rebased on main; it needs nothing from
that pull request beyond the file's shape.

## Approach

1. **The key.** `_PROJECT_FILE_KEYS` (901) gains `home_repo`; it stays out of `_PROJECT_RECORDS_KEYS`
   (903) and out of `project_records_default`, so it is set and unset alone. `_project_file_value_error`
   (951) gets a branch: `^[A-Za-z0-9][A-Za-z0-9._-]*$` in the C locale (`_project_matches_in_c`, 944),
   the registry's name grammar (header line 19), which refuses `/`, `..`, a leading `.`, blanks,
   control characters, any `owner/repo` and any URL, naming the form ("the repository's folder name
   inside the project, as `adapter repos` lists it"). No forge or `gh` call. Read with the existing
   `project_file_get <root> <name> home_repo` (1543: 1 unset, 2 invalid file); no new reader.
   `single_project/unused_settings` lists it (a single-repository project's home is its own
   checkout), so `set` refuses it there and `check` fails a hand-written one. A parent root has no
   settings file (`project_setting.sh` `parent_note`, 195-204): `home_repo` is set per instance.
2. **The ownership helper.** `records_owner [dir]` in `_resolve_work_plans_dir.sh`, which now sources
   `_project_registry.sh` from `_WPD_SCRIPT_DIR` (319). `ws` is the git top of `_WPD_SCRIPT_DIR`;
   `main=$(registry_main_checkout "$ws")` (824). In order:
   - unless `registry_main_checkout_fallback "$ws"` (831): `registry_resolve_session_dir "$main" "$dir"`
     (724); rc 0 prints `project\t<name>\t<type>\t<path>`; rc 2 returns 2. Registered roots first,
     as `registry_derive_type_from_dir` (762) does, so a non-git root inside the workspace tree is
     the project's;
   - `dir`'s git common dir equals `_WPD_SCRIPT_DIR`'s (the comparison `_wpd_write_guard` makes,
     391-395): prints `workspace\t<dir's git top>`;
   - the fallback case: refuse (1), saying no registry was found from this linked worktree because git
     names no main checkout for it;
   - otherwise `dir`'s git top: prints `none\t<top>` (not registered); refuse (1) when `dir` is not a
     directory or in no git repository.
   It is the step #393's second pull request reads the records settings through; noted on #393 by the
   host, not by this branch.
3. **The lookup.** `records_home_root [dir]` beside it prints the checkout that holds the project's
   project-wide records:
   - `workspace` or `none`: the git top `records_owner` printed.
   - `project`: a parent root goes to `registry_default_instance "$main" <name>` (572; several
     instances and no default refuses, its message passed on), as the dispatcher does (`adapter`
     258-272). `project_file_get "$main" <instance> home_repo`; rc 2 returns 2. Set: run
     `"$main/.agent/scripts/adapter" --project <instance> --from <dir> repos` and keep the lines named
     `home_repo`. Unset: the instance's path, when it is the top of a git repository
     (`git -C <path> rev-parse --show-toplevel` equals its physical path).
   - Host decision, open to the owner's veto: a root with several distros holds a checkout of the home
     repository per distro, and the lookup uses the calling directory's, by passing `--from <dir>`
     (the adapter's own rule, `_rc_tool_distro_select` step 3, `ros2_colcon/adapter.sh` 1128-1148).
     From the root itself the adapter refuses and the lookup passes that on; no distro is guessed.
   - Refuse (1, stderr naming `home_repo` and `project_setting.sh set <instance> home_repo=<repo>`),
     never falling back to the root or the inbox, when: unset and the path is not a git top; the
     adapter fails (no manifest layout, several distros from the root: its message passed on); no
     line has the name (the message lists the names `repos` printed and says a folder git does not
     see as a repository is not listed); two or more lines have it (the paths listed); the path is
     not the top of its own git repository. Exit 2: registry or settings file unreadable.
   The per-issue `records_root` is unchanged: records of an issue stay where #393 puts them.
4. **`project_setting.sh`.** `get` and `list` already print any stored key; the header gains a
   `home_repo` paragraph. `list` on an instance adds `# home_repo: <path>` or the refusal's first line,
   from `records_home_root <instance path>`; on a parent root `list` stays `parent_note` and prints no
   `home_repo` line. `set` checks the form only, since the repositories may not be cloned yet.
5. **Onboarding.** `onboard-project` step 3 gains **d. Home repository** (`home_repo`) after **c.
   Documents** (526) and before "After a value is stored" (616): for `<settings-name>` (at a parent
   root, the chosen instance, as b and c) whose path is not a git repository and with `home_repo`
   unset, ask which of the names `adapter --project <settings-name> repos` prints is the home
   repository; store on a pick, then run `project_setting.sh list` to show the resolved path.
6. **Design, same PR.** `docs/design.md#worktrees` Target gains the rule: project-wide records go to
   the home repository; a record about one repository may go to that one, the caller's choice (#723,
   #728). The lookup returns the home repository's main checkout; how a caller commits there (a
   branch and a pull request, never the default branch directly) is the caller's. The settings
   bullet of `docs/design.md#registry-and-adapters` lists `home_repo` (per instance) and names
   `records_owner` as the one "which project owns this directory" step. Named in the Worktrees
   text: the home checkout of a `ros2_colcon` root lies under the root (`_rc_layer_dir`,
   `ros2_colcon/adapter.sh` 408-422), so no exception to "a session works only under its root" is
   needed. If #723's `Research and inspiration` section is on main by then, its sentence "decided in
   #726" becomes the rule. Change-log line.

**Tests.** `test_project_file.sh`: `set home_repo=unh_marine_autonomy` accepted and `get` prints it;
refused `a/b`, `..`, `.x`, `owner/repo`, a URL, a blank, a tab; refused on `single_project`; unset
alone leaves the records keys; `list` on a parent root prints no `home_repo` line.
`test_resolve_work_plans_dir.sh`, `records_owner` (a sandbox workspace git repository with copies of
both scripts and a `projects.local`; the separate-git-dir fixture of `test_worktree_main_root.sh`
278-300): a workspace dir and a linked worktree of it give `workspace`; a registered root and an
instance under a parent give `project` with the instance; a registered non-git root inside the
workspace tree gives `project`; an unregistered git repository gives `none`; a dir in no repository
refuses; from the separate-git-dir linked worktree's scripts, a dir outside that workspace refuses naming
the missing registry; a malformed registry returns
2. `records_home_root` there: workspace dir gives its top; a registered `single_project` root with
`home_repo` unset gives the root. `test_ros2_colcon.sh`, `records_home_root` (its `make_sandbox`, 96,
also copying `_resolve_work_plans_dir.sh`), each case naming fixture and expected path:
- `make_tool_root "$sb" fakefox` (2595, distro-dirs): `home_repo=pkg_a` gives
  `$root/fakefox/core/src/pkg_a` from the root; unset refuses naming `home_repo`; `home_repo=pkg_x`
  refuses listing `pkg_u pkg_a pkg_b pkg_c`; a plain folder `$root/fakefox/core/src/pkg_x` is not
  listed and still refuses;
- `make_tool_root "$sb" fakefox fakefox2`: from `$root` refuses with "several distros"; from
  `$root/fakefox2/` gives `$root/fakefox2/core/src/pkg_a`;
- bootstrap route, `make_colcon_project` (175) with `populate_layer` as at 1554-1555 plus a second
  `pkg_a` in `l2`: `home_repo=pkg_a` refuses listing both paths; `home_repo=pkg_c` gives
  `$proj/layers/main/l2_ws/src/pkg_c`.
`validate_adapter.sh` passes with the new `unused_settings` line.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_project_registry.sh` | key, value check, header |
| `.agent/scripts/_resolve_work_plans_dir.sh` | source the registry; `records_owner`, `records_home_root`; header |
| `.agent/scripts/project_setting.sh` | header; `list` line |
| `.agent/project_types/single_project/unused_settings` | `home_repo` with its reason |
| `.agent/projects.local.example` | the key |
| `.claude/skills/onboard-project/SKILL.md` | step 3 question d |
| `docs/design.md`, `.agent/knowledge/script_reference.md` | step 6; `_resolve_work_plans_dir.sh` summary |
| `.agent/scripts/tests/test_project_file.sh`, `test_resolve_work_plans_dir.sh`, `test_ros2_colcon.sh` | as above |

## Prior Art

Taken: the adapter verb `repos` for name to path (layout stays the adapter's, ADR-0011/0012), run from
the main checkout as `background_checks.sh` does; `registry_derive_type_from_dir`'s order (registered
roots first) and `_wpd_write_guard`'s common-dir test for the ownership step; `project_file_get` as
the reader; `unused_settings` for the single-repository refusal; the registry name grammar for the
value. Rejected: an `owner/repo` value (forge-bound, the issue's decision); a new adapter verb (`repos`
already answers); reading layers in the registry (layout knowledge outside the adapter); a
`project_home_repo_get` (duplicates `project_file_get`); waiting for #393's second pull request.

## Serves

Flexibility (projects of several repositories, no forge assumed), under `docs/design.md#worktrees`
(Target) and `docs/design.md#registry-and-adapters`.

## Design Picture

Changes the Worktrees Target (home repository rule, the caller's commit route) and the settings
bullet of Registry and adapters (`home_repo`, the ownership step), in this PR (ADR-0017); #723's
sentence too when it is on main.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | One key, one helper, one lookup; existing reader and verb reused |
| No silent failure | Every unresolved case refuses naming the setting; tested |
| Put each thing at the level it applies to | Layout from the adapter, value in the settings file, ownership in one helper |
| Verify before claiming | project11's layout checked; line numbers read on this branch and `feature/issue-393` |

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
| A new helper and lookup | `script_reference.md` summary, file header | Yes |
| The ownership step | #393's second pull request uses it | No, host carries it to #393 |
| #723's sentence | `docs/design.md#research-and-inspiration` | Yes, if on main |
| Research skill writing to the home repo | #723 / #728 | No, follow-up there |

## Open Questions

- None open. Two host decisions stand for the owner's veto: the ownership helper is built here
  (Context), and a several-distros root uses the calling directory's distro (Approach step 3).

## Estimated Scope

Single PR, after #393's first pull request merges.
