---
issue: 726
---

# Issue #726 — A project's home repository for project-wide records

## Issue Review
**Status**: complete
**When**: 2026-12-08 14:41 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #726

### Scope Assessment

**Well-scoped?** Yes, with one gap. One setting, one rule, one design edit: a single PR. The gap: the setting holds a repository *name*, but the issue does not say which code turns the name into a checkout path, and acceptance needs that ("resolves to the home repository's checkout"). No existing function does it: `worktree_repos` (adapter verb, ADR-0012) answers per issue, and `registry_repo_slugs` returns forge slugs of registered roots, not folder names inside a root. The plan has to say where "name -> checkout" lives (a function in `_project_registry.sh` fed by the root's manifest layout) and what it does when the folder is missing or is not a git repository.
**Right repo?** Yes: `.agent/scripts`, `docs/design.md`, workspace skills.
**Serves**: Flexibility (projects of several repositories, no forge assumed) — `docs/design.md#worktrees` (Target) and `docs/design.md#registry-and-adapters` (settings bullet)
**Design picture?** Changes `docs/design.md#worktrees` (Target: records) and the settings-file bullet of `docs/design.md#registry-and-adapters`. The issue states the owner's decision and names both edits, so no new question. `docs/design.md#research-and-inspiration` (from #723) says "decided in #726"; that sentence must change when this lands.
**Dependencies**: Depends on #393 (same files, see below). #723 and #728 wait on this. #723's research skill falls back to the inbox until `home_repo` is readable.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | OK | A per-project setting in the per-machine settings file, rule stated once in the design |
| Only what's needed | OK | No setting for a single-repository project; no `owner/repo` form; no per-record override beyond "about one repository goes there" |
| Keep one current design | OK | Owner's decision recorded; the Worktrees Target and the Registry bullet are named in the issue |
| Verify before claiming / no silent failure | Action needed | Define the failure cases of the lookup: setting names a folder that does not exist, exists but is not a git repository, or the root has no manifest layout. Each must refuse with the setting named, not fall back to the root or the inbox. Add tests for them, not only the two acceptance lines |
| Don't depend on a forge | OK | Name form chosen for this reason; keep validation free of any forge or `gh` call |
| Keep sequencing safe with parallel work | Action needed | #393 is being built in parallel and edits `_project_registry.sh` (the `_PROJECT_FILE_KEYS` list, the settings header, `project_records_default`), `project_setting.sh` (header, `set`/`check`/`get` paths, records-key grouping) and `_resolve_work_plans_dir.sh`, plus the same two design sections. Sequence this after #393 merges, or rebase on it; add `home_repo` as an independent key (not part of the records group `location location_path tracking` that is set and removed together) |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0011 / ADR-0012 (adapter contract, worktree composition) | Watch | If the name -> checkout step needs layout knowledge, it belongs behind an adapter verb or in the registry, not in a script branching on project type |
| ADR-0016 (session roots) | Watch | A project-wide record written from a session at the root lands in another repository's checkout; that is another bend of "a session works only under its root", like the `worktrees=` and records-location bends in #393. Name it |
| ADR-0017 (design is the current picture) | Yes | Same-change design edits, as in the issue |
| ADR-0022 (a part owns its inside) | No | |
| ADR-0013 | No | |

### Consequences

- `project_setting.sh` header, `_project_registry.sh` header and `_PROJECT_FILE_KEYS`, `docs/design.md` settings bullet and Worktrees Target.
- `.agent/knowledge/script_reference.md` if the lookup is a new function/script.
- `docs/design.md#research-and-inspiration` sentence "decided in #726" and the research skill's inbox fallback (owned by #723, but the sentence names this issue).
- Tests: `test_project_registry.sh` / project_setting tests for accept, validation (empty, `owner/repo`, path separators, control characters), unset, and the refusal cases.

### Recommendations

- Add an acceptance line for the lookup's failure cases (named folder missing, not a git repository) and for validation of the value: a bare folder name only, with `/`, `..`, whitespace and control characters refused.
- Say in the plan where "name -> checkout path" lives and how it finds the project's source tree (manifest layout), since no existing function does; check it against project11's real layout on the Jazzy test before claiming it.
- Sequence after #393: key-list, header and design-section edits collide with it. Keep `home_repo` outside the records group and outside `project_records_default`.
- Decide the single-repository case in code, not prose: with no setting, home = the root's own repository; with the setting present on a single-repository project, refuse or ignore, and test it.
- Leave the per-record "about one repository" choice to the callers (#723, #728); this issue provides only the setting and the default-resolution function.

### Actions
- [ ] Define the failure cases of the lookup: setting names a folder that does not exist, exists but is not a git repository, or the root has no manifest layout. Each must refuse with the setting named, not fall back to the root or the inbox. Add tests for them, not only the two acceptance lines
- [ ] #393 is being built in parallel and edits `_project_registry.sh` (the `_PROJECT_FILE_KEYS` list, the settings header, `project_records_default`), `project_setting.sh` (header, `set`/`check`/`get` paths, records-key grouping) and `_resolve_work_plans_dir.sh`, plus the same two design sections. Sequence this after #393 merges, or rebase on it; add `home_repo` as an independent key (not part of the records group `location location_path tracking` that is set and removed together)
- [ ] Add an acceptance line for the lookup's failure cases (named folder missing, not a git repository) and for validation of the value: a bare folder name only, with `/`, `..`, whitespace and control characters refused.
- [ ] Say in the plan where "name -> checkout path" lives and how it finds the project's source tree (manifest layout), since no existing function does; check it against project11's real layout on the Jazzy test before claiming it.
- [ ] Sequence after #393: key-list, header and design-section edits collide with it. Keep `home_repo` outside the records group and outside `project_records_default`.
- [ ] Decide the single-repository case in code, not prose: with no setting, home = the root's own repository; with the setting present on a single-repository project, refuse or ignore, and test it.
- [ ] Leave the per-record "about one repository" choice to the callers (#723, #728); this issue provides only the setting and the default-resolution function.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the actions keep the issue's scope)
**After**: issue-actions
**Decision**: proceed

The plan takes the Issue Review's rows: home_repo is its own key outside the records group; a name-to-checkout lookup with refusals (folder missing, not a git repository, no manifest layout, value not a bare folder name) and tests; the single-repository case decided and tested; the bend of "a session works only under its root" named in the design. Sequencing: #393 (records lookup) is implementing its first pull request in the same files; the plan builds on that lookup, and the host holds implementation until #393's first pull request merges, then rebases this branch on main.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-726/plan.md` at `7fc3a94d`

New key `home_repo` (bare folder name, outside the records group, refused on single_project) and a lookup `records_home_root [dir]` in `_resolve_work_plans_dir.sh` that resolves the name through the existing `adapter repos` verb and refuses, naming the setting, when unset on a non-git root, not found, ambiguous, or not a git top; plus `list` line, onboarding question and design edits. Implementation waits for #393 PR 1; the plan lists what it expects from it.
