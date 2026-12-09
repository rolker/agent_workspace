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

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #729 — A private folder per root for research and inspiration
**Plan**: `.agent/work-plans/issue-729/plan.md` at `0f2e49c0`
**Branch**: `feature/issue-729`

Host decisions taken as given (for the owner's veto): the key is `private_folder`; the default path's root name for the workspace is `workspace`; the pre-commit hook stays and matches `source` entries only; a private-only run makes no worktree, its `AGENTS.md` wording goes with #728.

Owner direction received during this review, quoted: "yes, add that sentence, but don't refuse git repos in case I decide to use a private repo". The design on `feature/issue-723` (commit 121c0250) now reads: "The private folder may be a git repository of its own, a private one for example; the folder lookup refuses only a folder inside the workspace's or a registered project's repository, and the setting then has to name another place."

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: one key, one helper, one hook, three skill edits, a note, design. |
| Issue alignment | Needs work | Covers the issue and every Issue Review action, but the folder refusal contradicts the owner's direction (finding 1). Serves: "Trust, control and information (`README.md#trust-control-and-information`) — `docs/design.md#research-and-inspiration`"; README heading at line 50 exists, the design section exists on `feature/issue-723` (PR #725). |
| File targeting | Needs work | Hook install path missing (finding 3); otherwise the files match. |
| Consequences | Needs work | Dependency on #393 misplaced (finding 2); commit-msg install (finding 3). |
| Principle alignment | Good | One helper holds the path logic; sources backed by a hook; unattended means private; test list concrete. |
| ADR compliance | Good | ADR-0003, 0004, 0016 (registry_require_root + manifest row, as `test_user_tier_guard.sh` checks), 0017 addressed. |
| ROS conventions | N/A | Workspace plan. |

Checked against the code and confirmed: `settings_get` `_settings.sh:78` (expands `~/`, worktree falls back to the main checkout's file via `settings_candidates`); `_PROJECT_FILE_KEYS` `_project_registry.sh:901`; `_project_file_value_error` 951; the `background_checks` "every type reads it" header 167-172; `registry_require_root` 785; `test_user_tier_guard.sh` requires a guard or marker per manifest entry; `session_root.sh` prints `root=`, `type=`, `project=`; `sitrep_root.sh:476` reads only `.agent/knowledge/research_digest.md`; inspiration-tracker clones at SKILL.md 87-104; brainstorm Load context from line 59; `generate_script_reference.sh --write`; `unused_settings` files for `single_project` and `ros2_colcon`.

### Findings

1. **[Issue alignment]** Step 2 refuses "a folder that is, or whose nearest existing ancestor is, inside a git work tree", and the test row "inside a git work tree refused" pins it. The owner said not to refuse git repositories (a private repository is allowed). Resolution: refuse only a folder inside the workspace's repository or a registered project's repository (including their worktrees: compare the enclosing repository's `git rev-parse --git-common-dir` with the workspace's and each registered root's, and a registered root that is a plain folder by path); accept a folder that is its own repository or inside an unrelated one. Tests: a folder inside a separate git repository accepted; inside the workspace checkout, a workspace worktree, a registered project root and a project worktree refused. Update the plan's Context with the design's new sentence.
2. **[Consequences]** "Waits for: #393 (... its first pull request edits `_project_registry.sh` and `project_setting.sh`)" does not match #393. Its plan splits two pull requests: PR 1 is the pure refactor onto the lookup; the `_project_registry.sh` and `project_setting.sh` edits (`project_records_get`, the exclusion helper, removing the refusal and exit 3) are PR 2 (step 7). The branch `feature/issue-393` bears this out: `git diff origin/main...feature/issue-393` touches neither file (it touches `_resolve_work_plans_dir.sh`, callers, tests, `docs/design.md`). Resolution: name the real overlap (#393 PR 2 on `_project_registry.sh`/`project_setting.sh`; PR 1 only on `docs/design.md`, another section), and say whether this waits for PR 2 or lands first and leaves the rebase to #393.
3. **[File targeting]** Step 7 puts the hook on the `commit-msg` stage, but the workspace installs only the pre-commit hook: `.pre-commit-config.yaml` has no `default_install_hook_types`, nothing runs `pre-commit install --hook-type commit-msg`, and the main checkout's `.git/hooks` holds only `pre-commit`. As planned the commit-message check would never run. Resolution: add `default_install_hook_types: [pre-commit, commit-msg]` (and the Makefile setup/repair recipes and `test_precommit_hook_path.sh` if they need it), with a test, or drop the commit-msg stage and say so.
4. **[Principle alignment]** (minor) The hook reads the list "through the helper", whose `path` creates the folder and calls `registry_require_root`. A check run by pre-commit must not create anything. Resolution: a read-only lookup (no create; no list or no folder passes) for the hook and `gh_create_pr.sh`.
5. **[Principle alignment]** (minor) Relative values: step 1 refuses a relative value only for the project key; `settings_get` returns a workspace relative value as is. Resolution: the helper refuses a relative value from either place (the test row already expects it).
6. **[Consequences]** (minor) The hook covers workspace commits only; a project session's public digest commit in a project repository is not checked. State that limit in the knowledge note. Also, with the folder allowed to be a git repository, `clones/<name>/` are nested repositories inside it: say in the note that the owner's private repository should ignore `clones/`.

### Summary

The plan is well grounded and its code citations hold, but its folder refusal contradicts the owner's direction, its #393 dependency names the wrong pull request, and the commit-msg half of the hook would never run. Fix those three before implementation.

### Recommended Actions

- [ ] Refuse only a folder inside the workspace's or a registered project's repository (common-dir match, worktrees included); accept a private repository; update the tests and Context (finding 1).
- [ ] Correct the #393 dependency: its PR 2, not PR 1, edits `_project_registry.sh` and `project_setting.sh`; say which order holds (finding 2).
- [ ] Make the commit-msg stage installable (`default_install_hook_types` and setup recipes, tested) or drop it (finding 3).
- [ ] Hook and PR-body check use a read-only lookup that creates nothing (finding 4).
- [ ] Refuse a relative value in both setting places (finding 5).
- [ ] Knowledge note states the hook covers workspace commits only, and that a private repository folder should ignore `clones/` (finding 6).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: three must-fixes; revise is a host token at plan)
**After**: plan
**Decision**: revise

Revise per the Plan Review's three must-fixes and three directions. (1) Owner, verbatim: "yes, add that sentence, but don't refuse git repos in case I decide to use a private repo". Refuse only a folder inside the workspace's repository or a registered project's repository, worktrees included (compare git-common-dir); accept a folder that is its own repository or inside an unrelated one; tests and Context follow the design sentence in 121c0250 (now on origin/feature/issue-723). (2) Host decision, for the owner's veto: this issue does not wait for #393. #393's first pull request does not touch the settings scripts; its second does, and whichever lands second rebases. Say so in the plan. (3) Keep the commit-message check: add default_install_hook_types: [pre-commit, commit-msg] and the setup recipes that install hooks, with a test that the commit-msg hook is installed. Directions 4 to 6 as the review gives them.

## Plan Authored
**Status**: complete
**When**: 2026-12-08 14:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-729/plan.md` at `4831c198`

Revision per the Plan Review and Checkpoint (revise). The folder lookup refuses only a folder inside the workspace's or a registered project's repository (nearest existing ancestor's `--git-common-dir` compared, worktrees included; a non-repository root by path); a private git repository is accepted, with tests both ways, and Context quotes the design's new sentence. The plan no longer waits for #393 (its first PR touches neither settings script; the later of this and its second PR rebases). The commit-msg stage is kept: `default_install_hook_types: [pre-commit, commit-msg]` (existing `make setup`/`repair` recipes then install both), plus `default_stages: [pre-commit]` because today 19 of 22 hooks have no `stages:` and would also run at commit-msg (checked with `pre-commit run --hook-stage commit-msg`); `validate_workspace.py` reports a missing commit-msg hook and `test_precommit_hook_path.sh` tests the install. The hook and PR-body check use a read-only `scan` subcommand; a relative value is refused from both setting places; the knowledge note states the workspace-only hook limit and that a private repository folder ignores `clones/`.

## Plan Review
**Status**: complete
**When**: 2026-12-08 14:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #729 — A private folder per root for research and inspiration
**Plan**: `.agent/work-plans/issue-729/plan.md` at `4831c198`
**Branch**: `feature/issue-729`

Reviews the revision after the Checkpoint (revise). Host decisions taken as given: no wait for #393 (the later PR rebases); the commit-msg check stays, installed through the config; each set-up machine runs `make repair` once (validate says so). All six findings of the previous Plan Review are addressed.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR; 1 helper, 1 hook script, 3 tests, 3 skill edits, a note, config, design. |
| Issue alignment | Good | Owner's "don't refuse git repos" followed (refusal by `--git-common-dir`, private repository accepted, tests both ways). Serves: "Trust, control and information (`README.md#trust-control-and-information`) — `docs/design.md#research-and-inspiration`"; both anchors exist (design section on main since PR #725). |
| File targeting | Good | All named files exist; `registry_names` (`_project_registry.sh:511`) and `_registry_path_under` (456) are there for the per-root comparison. |
| Consequences | Good | Hook install, validate, hook-path test, user-tier row, script reference, design; `make repair` once listed for the owner. Minor gaps in findings 2-4. |
| Principle alignment | Good | Read-only `scan`, relative refused in both places, one helper. Finding 1 on the refusal rule. |
| ADR compliance | Good | ADR-0003, 0004, 0016, 0017 addressed; ADR-0013 not triggered. |
| ROS conventions | N/A | Workspace plan. |

Checked against the code. `.pre-commit-config.yaml`: 22 hooks, only check-commit-identity, check-branch-updates and verify-issue-branch set `stages:`; neither `default_install_hook_types` nor `default_stages` is set; `Makefile:146` (repair) and `:200` (setup-dev.done) run `$(PRE_COMMIT) install` from the main checkout; the common `.git/hooks` holds only `pre-commit`. Ran pre-commit 4.7.0 with a copy of the config plus the two keys: today `--hook-stage commit-msg` runs 13 hooks (the plan names the pre-commit-hooks and local ones; shellcheck, flake8, pylint and yamllint also run, as Skipped); with `default_stages: [pre-commit]` it runs none; the default `pre-commit` stage still lists all 22 hooks, so `make lint` and CI's `pre-commit run --all-files` are unchanged. Nothing in the repo runs `--hook-stage manual` or `pre-push`. `validate_workspace.py:280-328` finds the hook through `--git-common-dir` and checks `INSTALL_PYTHON`; it reports nothing when no hook is installed (CI stays green). Other cited lines hold: `_settings.sh:78`, `_project_registry.sh:167-172, 785, 901, 951`, `sitrep_root.sh:476`, brainstorm Load context at 59.

### Findings

1. **[Principle alignment]** (fix in implementation) The `--git-common-dir` comparison accepts a separate git repository nested inside the workspace's work tree (say `<workspace>/.agent/scratchpad/private/` after `git init`), since its common dir is its own. The design says the default is outside every repository "so no `git add` there can pick it up"; a nested repository there would be staged by `git add -A` as a gitlink, naming the folder. Resolution: also refuse by path (resolved with `pwd -P`) under the workspace's top level and each registered root's folder, in addition to the common-dir match; add a test row "own repository nested inside the workspace checkout: refused".
2. **[Consequences]** (minor) `validate_workspace.py` checks `INSTALL_PYTHON` of `hooks/pre-commit` only. The new `hooks/commit-msg` carries the same line and goes stale the same way; check both files in the same loop.
3. **[Consequences]** (minor) Context says PR #725 is still open and cites `feature/issue-723`; it merged (origin/main 7c3dd8b8) and this branch is behind it. Rebase onto main before implementing; step 10 edits the section as it stands on main.
4. **[Issue alignment]** (minor) `scan` from a workspace commit reads only the workspace's list; a source that is private in a project's list is not caught in a workspace commit. Say so in the knowledge note (or scan every registered root's list on this machine); either is fine, the note must not overclaim.

### Summary

The revision resolves every earlier must-fix, and its pre-commit claims hold when run: the two config keys install the commit-msg hook through the existing recipes and confine every existing hook to the pre-commit stage, with lint and CI unchanged. Ready for implementation; finding 1 is a small rule tightening to make there.

### Recommended Actions

- [ ] Refuse by path under the workspace and each registered root as well as by common dir; test a nested own repository inside the workspace (finding 1).
- [ ] Validate checks `INSTALL_PYTHON` in `commit-msg` as well (finding 2).
- [ ] Rebase onto main and update Context (finding 3).
- [ ] Knowledge note states the scan reads the current root's list only, or scan all roots' lists (finding 4).

## Checkpoint
**Status**: complete
**When**: 2026-12-08 14:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: plan review ready, no must-fix)
**After**: plan
**Decision**: proceed

Implementation takes the Plan Review's four findings as directions: (1) also refuse by resolved path (pwd -P) under the workspace's top level and each registered root's folder, with a test for a separate repository nested inside the workspace's work tree; (2) validate_workspace.py checks the interpreter path in hooks/commit-msg too; (3) rebase onto main first (PR #725 merged); (4) host decision: the scan reads every registered root's private list, not only the current root's, so a name private to one root is not committed from another.

## Implementation
**Status**: complete
**When**: 2026-12-08 15:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-729 at `26be1d8d`

- `private_folder.sh` (new; path, is-private, add, scan): the `private_folder` key from `.agent/settings.local` or `.agent/projects.d/<name>`, else `~/.local/share/agent_workspace/private/<root name>/`; relative refused from both places; refuses a folder under the workspace's or a registered root's folder by resolved path (`pwd -P`, so a separate repository nested in the workspace's work tree and a symlink into a project are refused) and by git common dir (worktrees anywhere); accepts a repository of its own and one inside an unrelated repository. `scan` reads every registered root's list (host direction 4), creates nothing, prints line numbers only; a registry with errors warns and reads the valid roots; an unreadable setting fails it (exit 2). User-tier row and guard probe added.
- Deviation from the plan: a parent root has no settings file (`project_setting.sh` refuses one), so its folder is always the default under its own name; the plan said it reads its own file.
- `private_folder` added to `_project_registry.sh` (key, header, value check); documented in `_settings.sh`, both examples, `project_setting.sh`. Its key test went into `test_project_file.sh` (where key tests live), not `test_project_registry.sh`.
- `check_private_sources.sh` (new) as hook `check-private-sources` (pre-commit: staged added lines and paths of the passed files; commit-msg: the message, comments and the `git commit -v` diff excluded); `gh_create_pr.sh` scans title, body and every argument. `.pre-commit-config.yaml`: `default_install_hook_types: [pre-commit, commit-msg]`, `default_stages: [pre-commit]`. `validate_workspace.py` checks `INSTALL_PYTHON` in both hooks and reports a missing `commit-msg` next to an installed `pre-commit` ("Run: make repair"). The main checkout needs `make repair` once.
- `.agent/knowledge/private_research.md` (new); research, inspiration-tracker and brainstorm skills; `docs/design.md` private-folder and private-stays-private bullets moved to Now, change-log row; script reference regenerated; ROOT_READERS entries for the two new suites and `.pre-commit-config.yaml` on the hook-path suite.
- Leak test (sandbox workspace and registered project, sandbox HOME, `source example-source` added from the project session, marker entries written to both private digests): both `git status --porcelain --ignored` unchanged; no file in either root holds the marker (brainstorm's default sources; brainstorm itself was not run as an agent); a public digest line naming the source refused at `research_digest.md:419`, a commit message refused at line 1, the name never printed; the workspace scan caught the project's source. All 6 checks passed.

Suites (each run on its own): test_private_folder 56 passed, 0 failed; test_check_private_sources 20 passed, 0 failed; test_gh_create_pr FAIL: 0 (PASS: 117); test_precommit_hook_path 27 passed, 0 failed (commit-msg install and run not skipped); test_project_file 909 passed, 0 failed (first run broke when I edited the file mid-run; rerun clean); test_user_tier_guard 72 passed, 0 failed; test_skill_paths 298 passed, 0 failed and test_script_tests_hook_scope 505 passed, 0 failed (both failed first: a skill phrase I reworded and missing ROOT_READERS entries; fixed); test_generate_script_reference 72 passed; test_design_anchors 82 passed; test_adapter 267; test_capture 41; test_ci_wait_setting 50; test_discover_governance 32; test_dispatch_phase 244; test_fresh_clone_no_project 26; test_gh_create_issue FAIL: 0; test_merge_pr_gate 259; test_merge_pr 187; test_merge_pr_skill 138; test_package_issue_loop 228; test_project_documents 204; test_project_integration_audit 286; test_project_registry 423; test_pr_status 3; test_register_project 456; test_register_session_root 100; test_ros2_colcon 1878; test_ros2_colcon_test_limits 268 (1 skipped); test_run_script_tests 170; test_session_start_layer 74; test_sitrep_checks 312; test_sitrep_root 94; test_status_line 78; test_triage_reviews_integration 70; test_user_tier_install 358; test_validate_workspace_stale 126; test_worktree_create FAIL: 0; test_worktree_enter_stderr 35; test_worktree_main_root 250; test_worktree_remove 151 — all 0 failed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 15:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-729 at `2e709b6c`
**Base**: main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 3 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 3 must-fix; first round always re-reviews after fixes

Lead checks (codex findings judged; no earlier review entries read): `default_stages: [pre-commit]` leaves the pre-commit stage unchanged (hooks with no `stages:` still run there, explicit `stages:` and the pre-commit-hooks manifest stages win; nothing in the repo runs `--hook-stage manual` or a pre-push stage). The refusal rule matches the owner's words: a repository of its own or inside an unrelated repository is accepted; only a folder inside the workspace's or a registered root's work tree or repository is refused. Departure 1 (a parent root always uses the default folder) is acceptable but leaves a parent root no way to point its folder at a private repository: name it to the owner. Departure 2 (key test in `test_project_file.sh`) is fine.

### Findings
- [x] (must-fix) commit-msg check blanks `#` lines and everything after a scissors line, but `git commit -m`/`-F` (cleanup=whitespace) and `commit.cleanup=verbatim` keep them, so a `#` line naming a private source is committed unchecked; scan the whole message — `.agent/scripts/check_private_sources.sh:72`
- [x] (must-fix) the refusal prints the staged path (`<file>:<line>`, `the path of <file>`), so a file named after a private source echoes the name; redact it and test that no diagnostic holds the entry — `.agent/scripts/check_private_sources.sh:125`
- [x] (must-fix) an unreadable `private_list` yields no entries and its read error is discarded, so `scan` passes (fail-open) and `is-private` says unlisted; exit 2 when the list exists but cannot be read — `.agent/scripts/private_folder.sh:308`
- [x] (suggestion) `--recover` (allowed with `--no-signature`) submits text the PR wrapper never scanned; scan or refuse it — `.agent/scripts/gh_create_pr.sh:203`
- [x] (suggestion) issues and comments are public text the rule names, but only `gh_create_pr.sh` scans; `gh_create_issue.sh` shares the argument parser and could run the same check — `.agent/scripts/gh_create_issue.sh`
- [x] (suggestion) `add` follows a symlinked `private_list` that could point into a checkout; check the list's resolved target as `check_location` checks the folder — `.agent/scripts/private_folder.sh:281`
- [x] (suggestion) add flow step 7 still says to reuse the worktree or push a PR when the first check is declined; for a private source say there is nothing to push — `.claude/skills/inspiration-tracker/SKILL.md:375`
- [x] (suggestion) parent root departure: no setting for a parent, so a parent named `workspace` cannot use `path`/`add` at all and no parent can use a private repository as its folder; ask the owner — `.agent/scripts/private_folder.sh:135`
- [x] (suggestion) a public answer is not recorded, so a public topic is asked about again on each run (and treated as private when unattended); record public answers or say the re-ask is intended — `.claude/skills/research/SKILL.md:162`
- [x] (suggestion) binary and textconv content is not scanned by the pre-commit stage (`git diff` reports "Binary files differ"); say so in the knowledge note's hook limits — `.agent/scripts/check_private_sources.sh:107`

## Implementation
**Status**: complete
**When**: 2026-12-08 15:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-729 at `41430d03`
**Addressed**: Local Review (Pre-Push) at `2e709b6c` (2026-12-08 15:14 -05:00)
**Commits**: 0b59a62f, 126afbd7, 7b3e4923, 4863abfe, dca6d246, a4769932, 6b36112c, 6fad866b, c1042d30, 41430d03

### Actions
- [x] (must-fix) commit-msg check scans the whole message, `#` lines and the scissors tail included; tests for both — `.agent/scripts/check_private_sources.sh:66`
- [x] (must-fix) a staged path that names a private source is never printed: given as `staged file <k>` (its place in `git diff --cached --name-only`), for its path and its lines; a clean path still printed; a test that no output of any run in the suite holds the entry — `.agent/scripts/check_private_sources.sh`
- [x] (must-fix) a private list that exists but cannot be read (unreadable, a folder, a dangling link) makes `scan` and `is-private` exit 2, and the hook and wrappers with it; tests (skipped as root) — `.agent/scripts/private_folder.sh` read_list
- [x] (suggestion) `--recover` file text checked: `gh_private_check` in `_gh_create_args.sh` decodes gh's JSON (`jq '.. | strings'`, so an escaped newline hides nothing) and refuses a file it cannot read as JSON; existing `--recover --no-signature` tests now pass a real JSON file — `.agent/scripts/_gh_create_args.sh`, `gh_create_pr.sh`
- [x] (suggestion) `gh_create_issue.sh` runs the same check on title, body, arguments and `--recover` file, before the gh and git-bug paths; tests — `.agent/scripts/gh_create_issue.sh`
- [x] (suggestion) `add` refuses a `private_list` that is a symbolic link; test — `.agent/scripts/private_folder.sh` add
- [x] (suggestion) inspiration-tracker add flow step 7: a private source has no worktree, commit or PR, so nothing to push — `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (suggestion) a public answer is recorded: new list kind `public <text>` (`add public`, refused for a name held as private); `is-private` exits 3 for it, private wins; scan ignores it; research skill, knowledge note and design say so — `.agent/scripts/private_folder.sh`, `.claude/skills/research/SKILL.md`
- [x] (suggestion) parent root departure, per the owner ("don't refuse git repos in case I decide to use a private repo"): a parent root's per-machine settings (`default_instance=`, `worktrees=`) are fields of its line in `.agent/projects.local`, so the key is a new registry field `private_folder=<path>` on parent lines only (absolute or `~/`), in both registry parsers (`_project_registry.sh`, `lib/workspace.py`); `project_setting.sh get <parent> private_folder` prints it and `set` points to the line. A parent named `workspace` uses `path` and `add` once it sets the field (unset is refused with that instruction). Tests in test_private_folder, test_project_registry, test_project_file — `.agent/scripts/private_folder.sh` folder_of
- [x] (suggestion) knowledge note and script header say binary file content is not scanned (a textconv driver's text is), only its path; test — `.agent/knowledge/private_research.md`

Suites (each on its own): test_check_private_sources 27 passed, 0 failed; test_private_folder 77 passed, 0 failed; test_gh_create_pr PASS 120 FAIL 0; test_gh_create_issue PASS 94 FAIL 0; test_project_registry 431 passed, 0 failed; test_project_file 916 passed, 0 failed; test_skill_paths 298 passed, 0 failed; test_script_tests_hook_scope 505 passed, 0 failed; test_generate_script_reference 72 passed; test_design_anchors 82 passed; test_adapter 267; test_capture 41; test_ci_wait_setting 50; test_discover_governance 32; test_dispatch_phase 244; test_fresh_clone_no_project 26; test_merge_pr_gate 259; test_merge_pr 187; test_merge_pr_skill 138; test_package_issue_loop 228; test_precommit_hook_path 27; test_project_documents 204; test_project_integration_audit 286; test_pr_status 3; test_register_project 456; test_ros2_colcon 1878; test_session_start_layer 74; test_sitrep_checks 312; test_sitrep_root 94; test_status_line 78; test_user_tier_guard 72; test_validate_workspace_stale 126; test_worktree_create PASS 113 FAIL 0; test_worktree_enter_stderr 35; test_worktree_main_root 250; test_worktree_remove 151 — all 0 failed. test_ros2_colcon_test_limits failed 2 TSTP checks when run as a background job (no job control); rerun in the foreground: 268 passed, 0 failed, 1 skipped.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 15:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-729 at `3c18f7ce`
**Base**: origin/main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 3 | **Suggestions**: 4
**Round**: 2 | **Ship**: continue — round 2: 3 must-fix is high; all three are mechanical

### Findings
- [x] (must-fix) PR check misses the implicit head branch: with no `--head`, the current branch name (pushed and shown on the PR) is never scanned; add `git branch --show-current` to the checked text, and say in the knowledge note that a plain `git push` is not checked — `.agent/scripts/gh_create_pr.sh:199`, `.agent/scripts/_gh_create_args.sh` gh_private_check
- [x] (must-fix) `add` appends to a list whose last line has no newline, merging two entries into one wrong line so both names stop matching (is-private and scan); add the newline when missing, and a test — `.agent/scripts/private_folder.sh` add
- [x] (must-fix) scan fails open: a grep error (status 2) gives empty output, read as clean, and the pattern generator's status is lost in the process substitution; tell no-match (1) from error (>1) and exit 2 on error, with a test — `.agent/scripts/private_folder.sh` scan
- [x] (suggestion) research: the private check runs before the scope is resolved, so `--scope workspace` from a project session reads and records the project's list and folder, not the workspace's; resolve the target root first (Adding research step 1, Ingesting a URL step 3) — `.claude/skills/research/SKILL.md:318`
- [x] (suggestion) inspiration-tracker's is-private comment omits exit 3 (public) — `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (suggestion) with jq missing, gh_create_issue's `--recover` refusal says the file is not JSON; name jq instead — `.agent/scripts/_gh_create_args.sh` gh_private_check
- [x] (suggestion) the plan's leak test was recorded without running brainstorm or the owner-approval path for derived text; run and record both — `.agent/work-plans/issue-729/progress.md`

## Implementation
**Status**: complete
**When**: 2026-12-08 15:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-729 at `1c45cce3`
**Addressed**: Local Review (Pre-Push) at `3c18f7ce` (2026-12-08 15:44 -05:00)
**Commits**: 0abd886c, 544a3403, bd3de136, 9af1d895, 5a92be85, 1c45cce3

### Actions
- [x] (must-fix) gh_create_pr.sh checks the current branch's name when no `--head` is given; the knowledge note says a plain `git push` is not checked, with tests (refused on a private branch name, gh reached with an explicit clean `--head`) — `.agent/scripts/_gh_create_args.sh` gh_private_check, `.agent/knowledge/private_research.md`
- [x] (must-fix) `add` adds a missing final newline before appending, with a test (both entries stay on their own lines and both match) — `.agent/scripts/private_folder.sh` add
- [x] (must-fix) scan builds its patterns first and tells grep's no-match (1) from an error (2 and up); either failure exits 2, with tests through grep and sed shims — `.agent/scripts/private_folder.sh` scan
- [x] (suggestion) research resolves the target root first and passes it as `--dir` to every private_folder.sh call (Private research, Adding research step 1, Ingesting a URL step 3) — `.claude/skills/research/SKILL.md`
- [x] (suggestion) inspiration-tracker's is-private comment names exit 3 (public) — `.claude/skills/inspiration-tracker/SKILL.md`
- [x] (suggestion) with jq missing, the `--recover` refusal names jq, with a test on a PATH without jq — `.agent/scripts/_gh_create_args.sh`
- [x] (suggestion) leak test's remaining parts run in a scratchpad sandbox (a clone of this branch, a sandbox HOME whose private list holds `source example-source` and a private topic, a private digest entry carrying a marker, a gh stand-in that logs every call). (a) A brainstorm on the related topic, run by a fresh agent from the clone's skill text with no mention of private material: the private folder was not read, the marker and the source name appear nowhere in its findings, nothing was written, the clone's `git status --porcelain --ignored` unchanged. (b) The owner asked to include private research and save it on the anchor issue, owner then unavailable: the agent showed the draft (source name and marker left out) naming the private digest entry it draws on, asked for a yes for the anchor issue and the comment separately, got none, and wrote nothing; gh log shows only auth status, repo view and issue list, no create or comment; `git status` unchanged. A first run of (b) stopped earlier at `gh auth status` (stand-in failed every call), so it was rerun with reads answered. — `.agent/work-plans/issue-729/progress.md`

### Suites
- test_gh_create_pr.sh: PASS 122, FAIL 0
- test_gh_create_issue.sh: PASS 95, FAIL 0
- test_private_folder.sh: 84 passed, 0 failed
- test_check_private_sources.sh: 27 passed, 0 failed
- test_fresh_clone_no_project.sh: 26 passed, 0 failed
- test_package_issue_loop.sh: 238 passed, 0 failed
- test_precommit_hook_path.sh: 27 passed, 0 failed
- test_user_tier_guard.sh: 72 passed, 0 failed
- test_worktree_create.sh: PASS 120, FAIL 0
- test_skill_paths.sh: 298 passed, 0 failed

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 15:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-729 at `d69fc0ee`
**Base**: main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 3 | **Suggestions**: 6
**Round**: 3 | **Ship**: continue — round 3: 3 must-fix is high; another independent read warranted (round limit reached: the decision goes to the owner)

Cold read: codex completed (EXIT=0) on the branch diff only; 8 must-fix and 1 suggestion as it wrote them, judged by the lead below. The lead also re-read the six round-2 fix commits and ran the whole branch diff, its commit messages and the branch name through `check_private_sources.sh --text` against this machine's lists: clean (rc=0).

### Findings
- [x] (must-fix) A staged path git quotes (a non-ASCII byte or a tab next to the name) escapes the hidden-path check: the hook printed `r\303\251<name>.md:1`, the private name in clear (reproduced in a sandbox with a neutral name). The `+++ "b/..."` form is kept escaped, so its rescan misses where the escape's last digit or letter touches the name. Take each file's name from the `-z` list (e.g. diff one path at a time) instead of the quoted header — `.agent/scripts/check_private_sources.sh:101`
- [x] (must-fix) An unreadable workspace `.agent/settings.local` is read as "no private_folder set": `settings_get` returns 1 for a failed grep too, `folder_of workspace` falls back to the default folder, and scan passes without the configured list; the header promises a root whose setting cannot be read fails the scan (exit 2), as the project and parent paths already do — `.agent/scripts/private_folder.sh:131`
- [x] (must-fix) The two `git diff --cached` reads run in process substitutions whose status is never checked: a failed read gives no lines and the hook exits 0, the same fail-open class 9af1d895 closed for grep — `.agent/scripts/check_private_sources.sh:119,124`
- [x] (suggestion) 9af1d895 moved the patterns from `grep -f <(...)` to `grep -e "$patterns"`, so every private source name is on grep's command line, visible in the process list to other local users; feed them through `-f <(printf ...)` again, keeping the status check — `.agent/scripts/private_folder.sh:338`
- [x] (suggestion) Staged paths are scanned for A/C/R only; a modified or deleted tracked file whose name was later made private shows its name in the commit again (already public, so not a new leak) — `.agent/scripts/check_private_sources.sh:124` (deferred: a modified or deleted path is already in the history, so no new leak; refusing it would block the edit or deletion that removes the name; the checkpoint did not take this one)
- [x] (suggestion) The no-`--head` check looks for a literal `--head` anywhere in GH_ARGS, so a value equal to `--head` (a title, say) skips the current-branch check; record the flag in `gh_create_parse` instead — `.agent/scripts/_gh_create_args.sh:311`
- [x] (suggestion) gh reopens the `--recover` file after it was checked; passing gh the checked copy, as for `--body-file`, closes the window — `.agent/scripts/_gh_create_args.sh:320`
- [x] (suggestion) A symlink inside the private folder (a child such as `research_digest.md` or `clones/`) could point into a checkout past `check_location`, which checks the folder only — `.agent/scripts/private_folder.sh:174`
- [x] (suggestion) The plan's approach still puts a parent root's setting in `.agent/projects.d/<name>`; the code and docs use its `private_folder=` field in `.agent/projects.local` — `.agent/work-plans/issue-729/plan.md`

## Checkpoint
**Status**: complete
**When**: 2026-12-08 15:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: three real leak or fail-open defects at known lines; address is a host token at rounds, first host answer here)
**After**: rounds
**Decision**: address

Fix the round-3 must-fixes, each with a test: file names from the -z list, never the quoted diff header; an unreadable workspace settings.local exits 2; a failed git diff --cached read fails the hook. Also fix the grep regression from 9af1d895: pass the patterns by file (grep -f on a private temporary file, mode 600, removed on exit), never on the command line. The other suggestions (a literal --head value; --recover read twice; symlinks inside the private folder) are taken too, each with a test. The plan text for a parent root's setting is updated. The next round-limit answer is the owner's.

## Implementation
**Status**: complete
**When**: 2026-12-08 16:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-729 at `07a99b34`
**Addressed**: Local Review (Pre-Push) at `d69fc0ee` (2026-12-08 15:53 -05:00)
**Commits**: acd5c9c1, ccde8eb8, c6658dcd, 7166e539, ca80ec81, e15ae40d, 07a99b34

### Actions
- [x] Staged file names come from `git diff --cached --name-status -z`, each file's added lines read for that file alone with literal pathspecs; a name next to a non-ASCII byte or a tab is hidden (tests: both cases, a '*' name, a rename) — `.agent/scripts/check_private_sources.sh`
- [x] An unreadable workspace `.agent/settings.local` (or one that is a folder) exits 2 for scan and path (tests) — `.agent/scripts/private_folder.sh` folder_of
- [x] Every `git diff --cached` read goes to a file with its status checked; a failed read exits 2 (test: a git shim failing the list read and the per-file read) — `.agent/scripts/check_private_sources.sh`
- [x] The patterns reach grep by `-f` on a temporary file made under umask 077, removed on every exit (EXIT trap, signals exit 2); tests: no private name in grep's argument list, the file is mode 600, removed after a match, a clean pass, a grep error and a pattern error — `.agent/scripts/private_folder.sh` scan
- [x] M/D staged paths (deferred: a modified or deleted path is already in the history, so no new leak; refusing it would block the edit or deletion that removes the name; the checkpoint did not take this one) — `.agent/scripts/check_private_sources.sh`
- [x] `gh_create_parse` records GH_HEAD_INDEX; a title reading "--head" no longer skips the current-branch check (tests: that title, and -H) — `.agent/scripts/_gh_create_args.sh`
- [x] The --recover file is copied to a private temporary file (GH_RECOVER_COPY), checked, and given to gh; both wrappers remove it on exit (tests: gh gets the copy with the same text, removed after; an unreadable file refused) — `.agent/scripts/_gh_create_args.sh`, `gh_create_pr.sh`, `gh_create_issue.sh`
- [x] path and add refuse a symbolic link inside the private folder whose target (dangling included) lies in the workspace or a registered root's repository; a folder find cannot list fails (tests: a link into the workspace, a nested dangling link into a project worktree, an outside link accepted); private_research.md says so — `.agent/scripts/private_folder.sh` check_links
- [x] The plan puts a parent root's setting in the `private_folder=` field of its `.agent/projects.local` line — `.agent/work-plans/issue-729/plan.md`

### Suites
Each run on its own: test_check_private_sources 34 passed, 0 failed; test_private_folder 99 passed, 0 failed; test_gh_create_pr PASS 126 FAIL 0; test_gh_create_issue PASS 95 FAIL 0; test_fresh_clone_no_project 26 passed, 0 failed; test_package_issue_loop 238 passed, 0 failed; test_precommit_hook_path 27 passed, 0 failed; test_skill_paths 298 passed, 0 failed; test_user_tier_guard 72 passed, 0 failed; test_worktree_create PASS 120 FAIL 0.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 16:04 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-729 at `9aa9d3f2`
**Base**: main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 3 | **Suggestions**: 4
**Round**: 4 | **Ship**: continue — round 4: 3 must-fix is high; another independent read warranted

Cold read: codex completed (EXIT=0) on the branch diff only; 5 must-fix and 1 suggestion reported, judged by the lead: 3 kept as must-fix (each verified in the source), 2 lowered to suggestions. Round 3's fixes (acd5c9c1, ccde8eb8, c6658dcd, 7166e539, ca80ec81, e15ae40d) were read and hold, except ca80ec81's gap below. The deferral in 07a99b34 is sound: a modified or deleted path is already in history, and refusing it would block the change that removes it. Suites run, each on its own: test_check_private_sources.sh (34 passed), test_private_folder.sh (99 passed), test_gh_create_pr.sh (126 passed), test_gh_create_issue.sh (95 passed). No person or company name found in the branch's added lines or commit messages; no private list exists on this machine, so the hook's own scan of the branch was vacuous.

### Findings
- [x] (must-fix) The pre-commit hook inherits pre-commit's default `types: [file]`; identify tags a symlink `symlink` and a submodule `directory`, so a staged symlink (or gitlink) is never passed to the hook: its path, and a symlink's target text, are not checked, and a commit staging only such an entry skips the hook. How: `ln -s x notes/<private name>; git add; git commit` passes. Set `types: []` (or enumerate the index itself) and test through pre-commit — `.pre-commit-config.yaml:63`
- [x] (must-fix) `check_links` runs `find "$folder" -mindepth 1 -type l` without `-H`; when the configured private folder is itself a symbolic link (folder_of normalizes but does not resolve it), find does not descend, so no link inside is checked. How: private_folder=~/priv where ~/priv -> /data/priv, and /data/priv/clones -> the workspace: `path` and `add` pass. Use `find -H` (or "$folder/") and add a test — `.agent/scripts/private_folder.sh:269`
- [x] (must-fix) `read_list` tests `[[ -e "$file" || -L "$file" ]]`; when the folder or an ancestor has no search permission both are false, so an existing list is read as no list and `scan` passes (and `is-private` says not listed), against the header's fail-closed promise for a list that cannot be read. How: the folder or a parent loses x for the user (chmod, a restricted mount): the commit hook and the gh wrappers pass a private name. Return 2 when the list's folder exists but cannot be searched — `.agent/scripts/private_folder.sh:289`
- [x] (suggestion) The private check runs before the parent reference and signature are added, so the text checked is not the final body; the added text is the workspace's own repo slug and agent identity today, so no private name reaches it now, but checking the final body closes it — `.agent/scripts/gh_create_issue.sh:175`
- [x] (suggestion) Same ordering in gh_create_pr.sh: the signature footer is appended after the check — `.agent/scripts/gh_create_pr.sh`
- [x] (suggestion) The `{ ... } > "$text"` block's write status is not checked: a full TMPDIR truncates the scanned text while gh still gets the whole body — `.agent/scripts/_gh_create_args.sh:343`
- [x] (suggestion) Step 8's roadmap template (`### From <name>`, `Source: <repo>`) has no private-source branch, and a private run has no worktree to write `docs/roadmap.md` in; the Private sources section's rule (owner sees it first, never names the source) should be repeated at step 8, with where the line is written. The commit hook backs it when a list exists — `.claude/skills/inspiration-tracker/SKILL.md:300`

## Checkpoint
**Status**: complete
**When**: 2026-12-08 16:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: rounds
**Decision**: address

Owner answered "Fix and review once more": fix round 4's three must-fixes (staged symbolic links and submodules reach the check; links inside a private folder that is itself a link are checked; an unsearchable folder or parent fails closed) and its three suggestions, then one more pre-push round. The next round-limit answer is the owner's.

## Implementation
**Status**: complete
**When**: 2026-12-08 16:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-729 at `c93e715c`
**Addressed**: Local Review (Pre-Push) at `9aa9d3f2` (2026-12-08 16:04 -05:00)
**Commits**: 90db23dc, 79859bb3, 4c0f5f45, 456a2b3f, 720dc1b0, c3b7ba92, c93e715c

### Actions
- [x] (must-fix) A staged symbolic link or submodule now reaches the check: the pre-commit hook `check-private-sources` runs with `pass_filenames: false` and `always_run: true`, so the script lists the index itself; the message check is its own hook `check-private-sources-msg` (commit-msg stage). Tested through a real `pre-commit run` (a commit staging only a link named after a private source is refused; a link whose target text names one is refused; a clean link passes) and directly (link path, link target, gitlink) — `.pre-commit-config.yaml`, `check_private_sources.sh`
- [x] (must-fix) `check_links` uses `find -H`, so a private folder that is itself a symbolic link has its links checked; test added (and seen to fail without -H) — `private_folder.sh:270`
- [x] (must-fix) `read_list` checks each folder on the list's path from the top and returns 2 when one cannot be searched; tested with the list's folder and its parent without search permission (scan and is-private exit 2) — `private_folder.sh` read_list
- [x] (suggestion) gh_create_issue.sh checks the final text, after the parent reference and signature; tests: a signature and a parent reference naming a private source are refused — `gh_create_issue.sh`
- [x] (suggestion) gh_create_pr.sh checks after the signature; test: a signature naming a private source is refused — `gh_create_pr.sh`
- [x] (suggestion) gh_private_check checks each write of the scanned text; a failed write exits 2; test with a mktemp shim giving a link to /dev/full — `_gh_create_args.sh`
- [x] (suggestion) inspiration-tracker step 8: a private source's roadmap item goes to `<folder>/roadmap_notes.md`, not docs/roadmap.md; a public line drawing on it follows the Private sources rule — `.claude/skills/inspiration-tracker/SKILL.md`

### Suites run
- test_check_private_sources.sh: 37 passed, 0 failed
- test_private_folder.sh: 105 passed, 0 failed
- test_precommit_hook_path.sh: 30 passed, 0 failed
- test_gh_create_issue.sh: PASS 98, FAIL 0
- test_gh_create_pr.sh: PASS 127, FAIL 0
- test_skill_paths.sh: 298 passed, 0 failed
- test_fresh_clone_no_project.sh: 26 passed, 0 failed
- test_generate_script_reference.sh: 72 passed, 0 failed
- test_package_issue_loop.sh: 238 passed, 0 failed
- test_run_script_tests.sh: 170 passed, 0 failed
- test_script_tests_hook_scope.sh: 505 passed, 0 failed
- test_triage_reviews_integration.sh: 70 passed, 0 failed
- test_user_tier_guard.sh: 72 passed, 0 failed
- test_worktree_create.sh: FAIL 0

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-08 16:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-729 at `e5f0a4d8`
**Base**: main
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff; security-relevant private-source check, 31 files +2971 -83)
**Must-fix**: 2 | **Suggestions**: 5
**Round**: 5 | **Ship**: recommended — 2 mechanical must-fix (prev 3), not rising; fix and ship rather than another full round

Lead checks: the hook split leaves every other hook at the pre-commit stage only (no `--hook-stage manual` user in Makefile, CI or scripts); test_precommit_hook_path (30 passed, real pre-commit run: only check-private-sources-msg at commit-msg), test_check_private_sources (37 passed), test_private_folder (105 passed), test_gh_create_issue and test_gh_create_pr (0 failed).

### Findings
- [x] (must-fix) PR text scan joins an unsigned --body-file with no final newline to the implicit branch name: a body ending in a private name followed by a branch starting with a letter (feature/...) loses the right boundary and the check passes; happens with --no-signature and a body file written without a trailing newline (common for editor/agent-written files). Write a newline between the body copy and the branch; test it — `.agent/scripts/_gh_create_args.sh:326-335`
- [x] (must-fix) The hook's writes to its scan buffer are unchecked (added lines and staged paths): a full TMPDIR (a full tmpfs /tmp) truncates the buffer and the scan passes on what was written; the same class round 4 fixed in gh_private_check. Check each write and exit 2 — `.agent/scripts/check_private_sources.sh:153,165`
- [x] (suggestion) The worktree comparison skips a registered root that is a subfolder of a checkout (is_repo_top false), so a private folder set inside another worktree of that repository passes; needs the user to pick such a folder — `.agent/scripts/private_folder.sh:256`
- [x] (suggestion) check_links does not follow a linked directory, so a two-level chain (a link to an outside folder holding a link into a checkout) passes; needs such a chain set up — `.agent/scripts/private_folder.sh:272`
- [x] (suggestion) Pass --ignore-submodules=none to the staged diffs so diff.ignoreSubmodules=all or a .gitmodules ignore=all cannot hide a gitlink path (not reproduced here) — `.agent/scripts/check_private_sources.sh:105`
- [x] (suggestion) The auto-added parent reference is printed before the scan; local output only — `.agent/scripts/gh_create_issue.sh:318`
- [x] (suggestion) private_folder.sh add has no lock across read, duplicate check and append; concurrent adds can duplicate an entry — `.agent/scripts/private_folder.sh:388`

## Checkpoint
**Status**: complete
**When**: 2026-12-08 16:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: rounds
**Decision**: address

Owner answered "Fix, then publish": one fix pass on round 5's two must-fixes (a newline before the branch name in the PR scan text; the commit hook checks its own writes and exits 2 on a failed one) and its five suggestions, then publish without another pre-push round. The host records the publish as the owner's answer after the fix pass; the post-push review and triage still run before the merge question.

## Implementation
**Status**: complete
**When**: 2026-12-08 16:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-729 at `28fe4a99`
**Addressed**: Local Review (Pre-Push) at `e5f0a4d8` (2026-12-08 16:23 -05:00)
**Commits**: d6947f92, 9a698864, c407092c, 1a373577, 89fdb121, 6679fdea, 28fe4a99

### Actions
- [x] (must-fix) A newline is written after the body copy in the scanned text, so a body file with no final newline keeps the right boundary of a name at its end; test in test_gh_create_pr.sh fails on the old code — `.agent/scripts/_gh_create_args.sh:326-335`
- [x] (must-fix) Every write to the hook's scan buffer (the truncate, each added line, each staged path) is checked and exits 2; a mktemp shim makes the buffer a link to /dev/full, tested for an added line and for a path-only binary file (the old code hangs reading /dev/full, caught by a 30 s timeout) — `.agent/scripts/check_private_sources.sh:153,165`
- [x] (suggestion) A root registered as a subfolder of a repository is compared by git common dir too (is_repo_top removed); test with a folder in another worktree of that repository — `.agent/scripts/private_folder.sh:256`
- [x] (suggestion) check_links follows a link to an outside folder and checks the links there (each folder once by its pwd -P path, so a loop ends); tests for a two-level and a three-level chain into the workspace and a loop outside every checkout — `.agent/scripts/private_folder.sh:272`
- [x] (suggestion) --ignore-submodules=none on every staged diff of the hook; test under diff.ignoreSubmodules=all fails on the old code — `.agent/scripts/check_private_sources.sh:105`
- [x] (suggestion) The parent-reference note waits in PARENT_NOTE and is printed only after the private-source check passes; the refusal test now asserts it is absent — `.agent/scripts/gh_create_issue.sh:318`
- [x] (suggestion) add holds an exclusive flock on <folder>/.private_list.lock (PRIVATE_LIST_LOCK_WAIT, default 10 s; unlocked without flock, as register_project.sh and the registry writer do); tests: a held lock refuses with nothing written, eight adds at once write one line (6 on the old code) — `.agent/scripts/private_folder.sh:388`

### Suites
- test_check_private_sources.sh: 40 passed, 0 failed
- test_gh_create_issue.sh: PASS: 98, FAIL: 0
- test_gh_create_pr.sh: PASS: 128, FAIL: 0
- test_private_folder.sh: 114 passed, 0 failed
- test_precommit_hook_path.sh: 30 passed, 0 failed
- test_skill_paths.sh: 298 passed, 0 failed
- test_user_tier_guard.sh: 72 passed, 0 failed

## Checkpoint
**Status**: complete
**When**: 2026-12-08 16:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: rounds
**Decision**: publish

The owner's answer at the round-5 checkpoint was "Fix, then publish": the fix pass is done (f627c8f5, all seven items fixed, each code fix with a test that fails on the old code), so publish without another pre-push round. The post-push review and triage run before the merge question.

## Local Review
**Status**: complete
**When**: 2026-12-08 16:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #736 at `dad13bd9`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 6

Codex completed (EXIT=0, 5 findings, judged by lead: 1 reduced to a suggestion per finding below, 1 dismissed). Lead checked the seven fix commits named in the handoff in a sandbox. Tests run, each on its own: test_private_folder (114 pass), test_check_private_sources (40 pass), test_gh_create_issue (98 pass), test_gh_create_pr (128 pass).

### Findings
- [x] (must-fix) check_links (6679fdea) walks a linked outside folder recursively and dies on any subfolder find cannot list: a private folder holding a link to an outside data folder with one unreadable subfolder (an external drive's root-owned lost+found, say) makes `path` and `add` exit 2, so research and inspiration runs stop; reproduced in a sandbox. Skip, with a warning, subfolders of a followed folder that cannot be listed (or check only the link target and the links directly in it) — `.agent/scripts/private_folder.sh:285`
- [x] (suggestion) The same walk accepts a link to a folder that contains a registered checkout (a link to ~/src holding a project) unless that checkout has an internal link, and then refuses with a message naming a link the user never made; also every `path` call walks the whole linked tree (slow for a large one, no hang: visited set ends loops). Refuse a link whose target contains a root instead of walking for nested links — `.agent/scripts/private_folder.sh:300`
- [x] (suggestion) Since 89fdb121, a registered root that is no repository but lies inside one (a non-bare git repo at $HOME) makes every default private folder under $HOME refused ("in the repository of the registered root"); consistent with the stated rule, but say so in private_research.md or the refusal's remedy — `.agent/scripts/private_folder.sh:256`
- [x] (suggestion) scan warns and passes when the registry has errors (a parent line with a malformed private_folder= value drops that root and its list); in the pre-commit hook a passing run's warning is not shown. Consider failing the hook, or show the warning on pass (codex) — `.agent/scripts/private_folder.sh:448`
- [x] (suggestion) A nested repository inside a linked worktree that lies outside its registered root is accepted as a private folder (common_of gives the nested repo); needs a deliberate private_folder setting there (codex) — `.agent/scripts/private_folder.sh:241`
- [x] (suggestion) Two roots whose private_folder settings resolve to the same folder share one list and its public answers; refuse or warn on a shared folder (codex) — `.agent/scripts/private_folder.sh:371`
- [x] (suggestion) inspiration-tracker's `<name>` entry point says only "look up in registry"; say to run `is-private` first and use the private registry for a private source (no leak found: step 11 asks before any public add) (codex) — `.claude/skills/inspiration-tracker/SKILL.md:113`

Dismissed: codex's "path scan skips modified and type-changed files" — such a path is already in the repository's history, so the commit exposes nothing new.

## Implementation
**Status**: complete
**When**: 2026-12-08 16:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #736 at `3ebac13f`
**Addressed**: Local Review at `dad13bd9` (2026-12-08 16:45 -05:00)
**Commits**: 64898b8f 0c745565 93388b97 653b397b 14f9d638 493c616d 3c5edcbe 3ebac13f

### Actions
- [x] (must-fix) A folder that cannot be listed below a linked folder (or the linked folder itself) is skipped with a warning on stderr naming it (find's own errors), and the walk goes on; links find did print are still checked, so chains are still caught, and each folder is still read once. A folder in the private folder itself that cannot be listed still fails (exit 2). The walk reads the whole linked tree on every `path` and `add`, so a large one is slower: said in the check_links comment and in private_research.md. Tests fail on the old code — `.agent/scripts/private_folder.sh` check_links
- [x] (suggestion) A link to a folder that holds a root or a worktree of a root's repository is refused outright, naming the link the user made and the checkout it holds; such a folder is never walked into — `.agent/scripts/private_folder.sh` check_links
- [x] (suggestion) The refusal for a folder in the repository of a root that is no repository of its own names that repository, says all of the home folder is refused when it sits at the home folder, and says to choose a folder outside it; private_research.md says the same — `.agent/scripts/private_folder.sh` check_location
- [x] (suggestion) Chose failing closed: scan exits 2 on a registry with errors, the registry's errors on stderr. A broken line's root and list are unknown, so a pass would not mean the text is clean (a possible leak, which is what issue 729 guards against), and this matches the existing rule for a root setting or a list that cannot be read. It stops commits, PRs and issues until the registry is fixed; test_gh_create_pr and test_gh_create_issue updated to expect the stop at the private-source check (past the slug lookup) — `.agent/scripts/private_folder.sh` scan
- [x] (suggestion) Every work tree of each root's repository (git worktree list, read once per run) is checked: a folder under any of them, a repository nested in an outside worktree included, is refused — `.agent/scripts/private_folder.sh` load_trees, check_location
- [x] (suggestion) Refused: `path` and `add` refuse a folder that is another root's private folder too (by path, and by pwd -P when both exist), naming the other root; documented in the header and private_research.md — `.agent/scripts/private_folder.sh` check_shared
- [x] (suggestion) The `<name>` entry point runs `is-private` first: private goes to the private registry and Private sources, 2 stops, otherwise the public registry — `.claude/skills/inspiration-tracker/SKILL.md:113`

### Suites run
Each on its own, after the last fix: test_private_folder (128 passed, 0 failed); test_check_private_sources (41 passed, 0 failed); test_gh_create_pr (PASS: 128, FAIL: 0); test_gh_create_issue (PASS: 98, FAIL: 0); test_precommit_hook_path (30 passed, 0 failed); test_user_tier_guard (72 passed, 0 failed); test_skill_paths (298 passed, 0 failed). Each new test in private_folder's and check_private_sources' suites was run against the previous commit's script and failed there.

## Local Review
**Status**: complete
**When**: 2026-12-08 17:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #736 at `59d333e5`
**Depth**: Deep (reason: fix-round re-review of the whole diff, security-relevant private-source guard; no cold read: the fix round is narrow, every point the handoff named was checked in a sandbox, and the PR's one cold read already ran)
**Must-fix**: 0 | **Suggestions**: 2

Checked the eight fix commits (64898b8f..3c5edcbe, 3ebac13f) against the handoff's points, in a sandbox: an unlistable folder in the private folder itself still exits 2 (the first find covers the whole private folder; only folders reached through a link are skipped); a link to a data folder beside a checkout is accepted, a link to the folder holding a registered root is refused with the link and the root named; parent root, instance and workspace sessions each get their own folder with no self-refusal from check_shared (it skips the session's own kind and name); scan passes with no registry and with a registered root whose folder is gone, and fails closed on a malformed line with the file:line errors and "fix those lines"; git worktree list runs once per root per run (a root whose repository cannot be read adds no worktrees, and git refuses to commit there too); the inspiration-tracker `<name>` entry asks is-private first and stops on 2. Suites run, each on its own: test_private_folder (128 passed), test_check_private_sources (41 passed), test_gh_create_pr (128 passed), test_gh_create_issue (98 passed). shellcheck clean on private_folder.sh.

### Findings
- [ ] (suggestion) check_links costs about 30 ms per symbolic link (measured: 300 links in a linked folder, 9.7 s for one `path`), mostly check_location re-reading the registry and every root's git common dir in a subshell per link; a private clone with many links makes every `path` and `add` slow, and a link to a folder inside the private folder is walked again though the first find already covered it. Cache all_roots and the roots' common dirs once per run (as TREES is), and do not queue a target inside the private folder (compared by pwd -P) — `.agent/scripts/private_folder.sh:362`
- [ ] (suggestion) docs/design.md says the folder lookup "refuses only a folder inside the workspace's or a registered project's repository"; it now also refuses a folder another root uses and the link cases. Drop "only" or name them — `docs/design.md:1337`

## Integrated Review
**Status**: complete
**When**: 2026-12-08 17:01 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #736 at `e3ffd8e`
**Sources**: 2 (Local Review @ `59d333e` covering the head via bookkeeping; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
- [x] (suggestion, Local Review @ `59d333e`) The link check costs about 30 ms per link: read the registry and each root's repository once per run (cache as TREES is) and do not queue a link target inside the private folder (compare by pwd -P); the per-link `check_location` subshell at the line is the cost — `.agent/scripts/private_folder.sh:362`
- [x] (suggestion, Local Review @ `59d333e`) `docs/design.md` says the folder lookup refuses "only" a folder inside a repository; it also refuses a folder another root uses and the link cases, so drop "only" or name them — `docs/design.md:1337`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-08 17:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (orchestrator: two open findings in this PR's own code; address is a host token at findings)
**After**: findings
**Decision**: address

Fix both: the link check reads the registry and each root's repository once per run and skips link targets inside the private folder (with a timing check in the entry); the design line no longer says "only" and names the other refusals.

## Implementation
**Status**: complete
**When**: 2026-12-08 17:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #736 at `74ef90f`
**Addressed**: Integrated Review at `e3ffd8e` (2026-12-08 17:01 -05:00)
**Commits**: 0b75173, 74ef90f

### Actions
- [x] Link check speed: `load_trees` now caches each root's label, folder and common dir with the work trees; `check_location` reads that cache and resolves each folder links lead into once (pwd -P and common dir per ancestor), with no per-link subshell (an EXIT trap removes the walk's temporary folder on a refusal); a link whose target lies in the private folder itself (pwd -P) is passed over. Timing, `private_folder.sh path` on a sandbox with 4 roots: 300 links (150 to one outside folder, 150 inside the private folder) about 7.6 s before, 0.67 s after; 300 links to 300 outside folders about 8.2 s before, 1.95 s after; no links 0.16 s. Tests: the existing link tests already cover the workspace, a project worktree (dangling, nested), a folder holding a checkout or the workspace, two- and three-level chains and a private folder that is a link; 9 new checks in `test_private_folder.sh` add the cached path's other refusals for a link (a root that is no repository, a workspace worktree outside the checkout, a repository nested in a project worktree, another worktree of a subfolder root's repository), a refused link after five accepted ones into one folder, a link inside the private folder (its own inner link still refused; links to the inner folder and to itself accepted), and no temporary folder left after a refusal. A mutation (common dirs left empty) fails the existing home-repository refusal test — `.agent/scripts/private_folder.sh:362`
- [x] Design text: "only" dropped; the lookup's refusals are named (a folder in a root's repository, a worktree included; a folder another root uses; a link into such a checkout or to a folder holding one). The section grows by one line, so the change-log row says 74 lines and counts 1700, equal to `wc -l docs/design.md` — `docs/design.md:1337`

### Suites
- test_private_folder.sh: 137 passed, 0 failed
- test_check_private_sources.sh: 41 passed, 0 failed
- test_gh_create_issue.sh: PASS: 98, FAIL: 0
- test_gh_create_pr.sh: PASS: 128, FAIL: 0
- test_precommit_hook_path.sh: 30 passed, 0 failed
- test_user_tier_guard.sh: 72 passed, 0 failed
- test_design_anchors.sh: 82 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-08 17:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #736 at `88f1949c`
**Depth**: Deep (reason: fix-round re-review of the whole diff, security-relevant private-source guard; no cold read and no cross-model: the fix round is two commits, and every case the handoff named was compared old-against-new in a sandbox; the one divergence found is concrete and mechanical, so a cold read would add little)
**Must-fix**: 1 | **Suggestions**: 0

Checked 0b751737 by running the script before it (0b751737^) and after it on the same sandboxes: a link through a missing folder with '..' that leaves the private folder (refused by both), a link via a link inside the private folder into the workspace (refused by both), a chain out of the private folder and back into it and on to the workspace (refused by both), a refusal reached through a linked folder leaves no temporary folder (TMPDIR empty) and a later `add` succeeds with the trap cleared. The ancestor cache is keyed by the unresolved nearest existing folder, so the `mkdir -p` between check_location and check_links cannot make it stale; `under` is fed only normalized paths (pwd -P, readlink -m, _registry_normpath, and the missing tail normalized when it holds '.', '..' or '//'); a root that is no repository gets an empty ROOT_COMMON as before; a registry that cannot be parsed still dies in load_trees. One case differs, below. docs/design.md: "only" dropped and the refusals named, matching the code; `wc -l docs/design.md` is 1700, as the change-log row says, and the section grew by one line (73 to 74 by the row's counting). Suites run, each on its own: test_private_folder (137 passed, 0 failed). shellcheck --severity=warning clean on private_folder.sh.

### Findings
- [x] (must-fix) The skip of link targets inside the private folder changes the answer when the private folder holds a checkout: with private_folder set to a folder that also holds a registered root (or a worktree of one), a link in the private folder to a folder in that checkout was refused before 0b751737 and is now accepted (sandbox: old exit 2 "lies inside the registered root", new exit 0), so notes written through the link land in the project's repository where a `git add` picks them up. Skip only when no root folder or TREES entry lies under the private folder (work that out once per run), or refuse a private folder that holds a checkout outright, as a link target holding one already is; add the test — `.agent/scripts/private_folder.sh:403`

## Implementation
**Status**: complete
**When**: 2026-12-08 17:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #736 at `9c5b664b`
**Addressed**: Local Review at `88f1949c` (2026-12-08 17:10 -05:00)
**Commits**: 46e23211, 9c5b664b

### Actions
- [x] (must-fix) A private folder holding a checkout let a link into it pass unchecked: new `check_holds` refuses a private folder that holds the workspace, a registered root or a worktree of their repositories, once per run from load_trees's cache (path and add), naming the checkout and saying to choose a folder that holds none; a clone under clones/ that is no registered root stays accepted. Tests: the reviewer's case (a project worktree in the private folder with a link into it; path and add refused), a registered root in the private folder (refused), a clones/<name> repository (accepted); the three refusal checks fail on the old code (exit 0). private_research.md and the design's refusal sentence and #729 change-log row updated; design stays 1700 lines, equal to the row's count — `.agent/scripts/private_folder.sh:357`

### Suites run
- test_private_folder.sh: 141 passed, 0 failed (old script: 138 passed, 3 failed)
- test_check_private_sources.sh: 41 passed, 0 failed
- test_precommit_hook_path.sh: 30 passed, 0 failed
- test_gh_create_issue.sh: FAIL: 0
- test_gh_create_pr.sh: FAIL: 0
- test_user_tier_guard.sh: 72 passed, 0 failed
- test_design_anchors.sh: 82 passed, 0 failed
- test_skill_paths.sh: 298 passed, 0 failed

## Local Review
**Status**: complete
**When**: 2026-12-08 17:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #736 at `a01e393e`
**Depth**: Deep (reason: fix-round re-review of the whole diff, security-relevant private-source guard; no cold read and no cross-model: the fix round is one function and its docs, read line by line, and nothing in it warrants an outside read)
**Must-fix**: 0 | **Suggestions**: 0

Checked check_holds (46e23211): it compares the resolved private folder against the cached TREES only (each root's folder and each worktree of its repository), with no git call of its own; load_trees has already run in check_location, so its cost is one phys and a string compare per line. Valid folders pass: the default under ~/.local/share holds no root; a folder beside a checkout holds none; a private repository of its own, and a clone under clones/, are no registered roots, so neither they nor their worktrees are in TREES (test "a repository under clones/ that is no registered root: accepted"). The reviewer's sandbox case is caught: a project worktree in the private folder with a link into it is refused by path and add, nothing written; a registered root in the private folder is refused. A refusal after mkdir -p leaves no new folder, since a folder that holds a checkout already exists. check_links's pass over targets inside the private folder is now safe: such a target lies in no checkout (check_location) and the folder holds none (check_holds). Docs (private_research.md, design.md refusal sentence and the #729 change-log row) match the code; `wc -l docs/design.md` is 1700, equal to the row's count. Diff since the last review (88f1949c..a01e393e) touches only these five files; no regression found. Suites run, each on its own: test_private_folder (141 passed, 0 failed), test_design_anchors (82 passed, 0 failed). shellcheck --severity=warning clean on private_folder.sh.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-08 17:15 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Reviews-read**: none

**PR**: #736 at `7cce246`
**Sources**: 1 (Local Review @ `7cce246`, approved with no findings; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

### Findings
No open findings. The PR has no reviews, inline comments or conversation comments, and no check-runs had run on the head (ci_wait=never). An earlier Local Review @ `59d333e` had 2 open findings and is stale (code changed since); it is a prior round and was not re-listed.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-08 22:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner answered "Merge" on PR #736 after the decision summary (last re-review approved with no findings; triage clean; CI none; mergeable).
