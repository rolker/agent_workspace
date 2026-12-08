---
issue: 729
---

# Issue #729 — A private folder per root for research and inspiration

## Issue Review
**Status**: complete
**When**: 2026-12-08 14:41 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #729

### Scope Assessment

**Well-scoped?** Mostly. One PR can hold it, but it bundles three kinds of change: a settings key with a default (scripts and two registries), skill edits in `research` and `inspiration-tracker`, and a cross-skill rule (`brainstorm` too). The issue does not name the key, and it does not say which part is code and which is skill prose; that decides how the leak test can be checked (see Recommendations).
**Right repo?** Yes. Workspace infrastructure (scripts, skills, knowledge note, design); nothing project-specific.
**Serves**: Trust, control and information (the owner decides what leaves the machine) and "A safeguard has to earn its cost" (a default-off rule with one small helper, not a screening system) — `docs/design.md#research-and-inspiration`
**Design picture?** No change beyond what the owner approved. The two "Proposed:" bullets are recorded in the issue as approved as written, so the design update is moving Target to Now and dropping the "Proposed:" labels (the change-log row for 2026-12-08 should get a companion row). Not re-asked.
**Dependencies**: Part of #723 (design, PR #725). Overlaps #393 (records lookup, in parallel): it edits `_project_registry.sh` and `project_setting.sh`, and this issue adds a known key to the same per-project key list (header, parser, `known` list, the per-type `unused_settings` files, `test_project_registry.sh`). Land order or a rebase is needed; the key list is the likely conflict. #728 (research and inspiration-tracker in project sessions) is a sibling that edits the same two skills and the worktree rules; both depend on the private-folder reader. #726 is not needed here. #378 (diplomatic public text) is separate.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Trust, control and information | OK | The issue builds the owner's veto: private by default, public only on his yes for the exact text. |
| Enforce rules mechanically where possible (ADR-0004 hierarchy) | Action needed | "No skill or agent loads the private folder by default" and "never named in public text" are prose in three skills. A skill is only as reliable as its reading. Add one helper script that resolves the folder and the private list (so the path logic exists once), and have the skills call it. State in the issue which parts stay prose, and how the leak test (a brainstorm on a related topic) is run so it can fail. |
| Put each thing at the level it applies to | Action needed | The issue does not say where the setting is read for a project session. A project's setting lives in `.agent/projects.d/<name>`, a workspace's in `.agent/settings.local`; `_settings.sh` accepts any key, but `projects.d` refuses unknown keys and each project type lists keys it never reads. Name the key (same name in both places) and say how the project type lists are handled. |
| A change includes its consequences | Action needed | The issue lists the design update but not the other places: `.agent/settings.local.example`, the `_settings.sh` and `_project_registry.sh` headers, `docs/design.md` change log, `script_reference.md` for any new helper, tests in `test_project_registry.sh` and a new test for the resolver. |
| Verify before claiming / test the failure paths | Action needed | The acceptance is "git status unchanged in every repository". With the setting pointing at a folder inside a repository (a synced folder is the owner's choice, but a path inside a checkout is a mistake), items would become committable. The resolver should refuse or warn on a folder inside a git work tree; test it. Also test: unset setting uses the default, `~/` expansion, a relative value, a worktree session (settings fall back to the main checkout), folder missing (create with mode 700) and unreadable. |
| Only what's needed | Watch | The layout of the folder is part of the build and unspecified. Keep it to: the private list, one digest-style file per source or topic. No index files or schema beyond that. |
| Ask about what matters | Action needed | "A new item on no list is asked about once" cannot be done by a dispatched phase or an unattended run (including the nightly checks): say what happens with no one to ask (default private, held in the private folder, never public). Private-by-default when unanswered is the safe choice. |
| Public text rule (owner) | Action needed | The rule covers items "named in public text". Also cover what a public entry reveals indirectly: a commit message, branch name, PR description or the sit-rep's digest dates (`sitrep_root.sh` reads the workspace digest entry dates; private entries must not count or show there). Say that the digest's public text, the list's presence and the folder's contents never appear in a PR body or issue comment, and that the default folder path is not private but the list's contents are. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0004 enforcement hierarchy | Yes | See the first Action row: a helper plus tests, then prose. |
| ADR-0003 workspace infrastructure is project-agnostic | Yes | The helper takes the root name; no project name in the workspace repo. |
| ADR-0016 session roots and user tier | Yes | A project session has no `$WS_ROOT/.agent/...` by relative path: the skills must resolve the helper as the other skills do. New scripts need the `user-tier` header line the others carry. |
| ADR-0017 design document is the current picture | Yes | Target to Now in the same change, including the Research and inspiration rows. |
| ADR-0013 progress.md vocabulary | No | No new entry type. |
| ADR-0021/0022 | No | No new part. |

### Consequences

- `.agent/settings.local.example`, `_settings.sh` header (keys in use), `_project_registry.sh` header and key list, per-type `unused_settings` files, `test_project_registry.sh`.
- `docs/design.md` Research and inspiration (Target to Now), the Now bullet "Everything both skills write is public" becomes false, the change log, and the sit-rep line about digest dates if private entries could reach it.
- `.agent/knowledge/script_reference.md` and the new knowledge note; `make generate-skills` only if a skill's description changes.
- The worktree rule: a private-only run writes nowhere in a repository, so it needs no worktree, issue or PR; today both skills require a skill worktree. Say how that squares with `AGENTS.md` (an instruction file, so owner approval; #728 is already changing the same rule).

### Recommendations

- Name the setting key in the issue (one key, used in both places), and decide the order against #393: either #393 lands first and this adds one key to its list, or this lands the key and #393 rebases. Check the diff against `_project_registry.sh` before the first commit.
- Put the resolution in one helper (path from the setting or the default, refuse a folder inside a git work tree, create it private, print the list path) with tests, and call it from the skills, rather than repeating path logic in prose.
- State the unattended case for "ask once": with no owner to ask, treat the item as private and write nothing public.
- Make the leak test concrete and repeatable: the fixture is one private item with a distinctive marker; check that a brainstorm's output and the files it writes contain the marker nowhere, and that the public-write path stops and names the item before writing. Record the run in the PR.
- Settle whether a private-only run needs a worktree (it changes nothing in a repository), and coordinate the answer with #728 so the two issues do not make opposite changes to the worktree allowlist.
- Keep the private list's format simple (one source or topic per line) and make sure no public file, log line, commit message or sit-rep output echoes a private name; add the sit-rep digest-dates read to the checks.

### Actions
- [ ] "No skill or agent loads the private folder by default" and "never named in public text" are prose in three skills. Add one helper script that resolves the folder and the private list, have the skills call it, and state how the leak test is run so it can fail.
- [ ] The issue does not say where the setting is read for a project session. Name the key (same name in both places) and say how the project type lists are handled.
- [ ] Name the other consequences: settings.local.example, the _settings.sh and _project_registry.sh headers, the design change log, script_reference.md, tests in test_project_registry.sh and for the resolver.
- [ ] The resolver should refuse or warn on a folder inside a git work tree; test it, with the other resolver cases.
- [ ] Say what happens to "ask once" when no one can ask (dispatched or unattended run): treat the item as private and write nothing public.
- [ ] Cover indirect leaks: commit messages, branch names, PR descriptions and the sit-rep's digest-date read must not reveal private entries.
- [ ] Name the setting key in the issue (one key, used in both places), and decide the order against #393: either #393 lands first and this adds one key to its list, or this lands the key and #393 rebases. Check the diff against _project_registry.sh before the first commit.
- [ ] Put the resolution in one helper (path from the setting or the default, refuse a folder inside a git work tree, create it private, print the list path) with tests, and call it from the skills, rather than repeating path logic in prose.
- [ ] State the unattended case for "ask once": with no owner to ask, treat the item as private and write nothing public.
- [ ] Make the leak test concrete and repeatable: the fixture is one private item with a distinctive marker; check that a brainstorm's output and the files it writes contain the marker nowhere, and that the public-write path stops and names the item before writing. Record the run in the PR.
- [ ] Settle whether a private-only run needs a worktree (it changes nothing in a repository), and coordinate the answer with #728 so the two issues do not make opposite changes to the worktree allowlist.
- [ ] Keep the private list's format simple (one source or topic per line) and make sure no public file, log line, commit message or sit-rep output echoes a private name; add the sit-rep digest-dates read to the checks.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: the actions keep the issue's scope; the landing order is mechanism, listed for the owner's veto)
**After**: issue-actions
**Decision**: proceed

The plan takes the Issue Review's actions: one helper script that resolves the private folder and private list, called by the skills, with a leak test using a marker string; one named setting key in both places, with the per-type unused-settings lists handled; the full consequences list; the resolver refuses a folder inside a git work tree, tested with the other cases; indirect leaks (commit messages, branch names, PR bodies, the sit-rep digest-date read) covered. Host decisions for the owner's veto: (1) landing order: #393 (records lookup) lands first and this issue adds its key to that list, so the host holds implementation until #393's first pull request merges; (2) "ask once" in a dispatched or unattended run: the item is treated as private and nothing public is written; (3) whether a private-only run needs a worktree is settled in #728, which changes the same allowlist; the AGENTS.md line stays the owner's.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-729/plan.md` at `0f2e49c0`

One `private_folder` key (workspace settings.local and projects.d, every type reads it; absolute or `~/` only), one helper `private_folder.sh` (path with default `~/.local/share/agent_workspace/private/<root name>/`, refuses a folder inside a git work tree or registered root, creates it 700; is-private; add) with tests, the research, inspiration-tracker and brainstorm flows for private items (ask once, unattended means private, no worktree for a private-only write), a knowledge note for the public-write rule, a workspace pre-commit and PR-body backstop that refuses private source names, and the design Target-to-Now move. Implementation waits for #393's first PR and #725.
