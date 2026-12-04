---
issue: 644
---

# Issue #644 — Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first

## Issue Review
**Status**: complete
**When**: 2026-12-02 08:55 -05:00
**By**: claude-code (claude-sonnet-5-5)

**Issue**: #644

### Scope Assessment

**Well-scoped?** No, as one PR. The six parts are one design but not one change: runner, check contract, first check (a model tool loop with tests), the sit-rep reading results, state between runs, and a systemd timer. Part 4 edits the sit-rep skill, which the owner said is updated after this lands ("after sitrep gets updated to know about this"). Suggested sub-issues, in order: (a) runner, contract, per-machine settings, result file format, with a trivial test check; (b) the done-and-never-closed check with its item and evidence readers, state and "mark as wrong"; (c) sit-rep reads the result file; (d) timer install script. (a) and the format in (c) must be decided together, since the file is the interface between them.
**Right repo?** Yes. The runner and contract are workspace infrastructure and apply to every root. The item list, evidence and repo enumeration for a project must come through the adapter (ADR-0011), not through project names in workspace scripts.
**Serves**: "Quality of the work" (economical use: a local model does the janitor reading, hosted tokens are not spent), "Trust, control and information" (the owner sees stale work without having to look for it), and "Flexibility" (the reader split keeps issues from being tied to GitHub) — `docs/design.md#registry-and-adapters` (per-root settings and adapter); the sit-rep side has no design section of its own yet (see Design picture).
**Design picture?** Changes. A new unattended runner, a per-machine setting for which checks run per root, a machine-local result store the sit-rep reads, and an adapter question ("which repos does this root have") that may or may not be an existing verb (`worktree_repos` lists repos for a worktree; it is not obviously the same question). None of this is in `docs/design.md` today. This is a design question to put to the owner on its own, with a design section named in the plan (a new section, or one in `#registry-and-adapters`), updated in the same PR as part (a).
**Dependencies**: Part of #621 (local LLM for janitor tasks; open). Part (c) waits on a sit-rep skill change (no issue yet). The model and card exist only on one machine; part (b) cannot be tested end to end elsewhere.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Action needed | The runner, per-machine check settings, result store and the sit-rep's new input change how the parts fit. The plan must name the `docs/design.md` section it adds or changes and update it in the same PR; the owner has not yet been asked about the design itself (result file location and format, settings home). |
| Small steps; step back when they stop converging | Action needed | Six parts in one issue, one of them in another skill. Split as in Scope Assessment before planning; the plan covers part (a) first. |
| Put each thing at the level it applies to | Action needed | The issue says the runner "asks the project's adapter for its repos". Check whether an existing verb answers it (ADR-0011 14-verb contract; adding a verb needs an ADR-0008 addendum or a new ADR and `test_adapter.sh`). The check's tests must use synthetic repo names, and the runner must not name project11 or any real project. The issue also says the check was tried only on the workspace; the owner's requirement that it work on a many-repo project needs a second try on a project that is not the one it was built for. |
| Know whether it works | Action needed | The trial (4 of 5 "done" answers held, 25 items) is the only measure. Say how the owner will tell in use whether findings help: for example, the count of findings marked wrong against findings acted on, kept in the state file and shown in the sit-rep line, and a date when the check is looked at again. Without it a noisy check is kept because it exists. |
| Enforce what matters, as simply as possible | Watch | "Read-only towards the repos and any forge" is the rule that matters for an unattended job. Enforce it at one place (the tool layer exposes only read tools, and the process gets no forge credentials or push rights), with a test that a write attempt fails, instead of relying on each check's author. |
| Look for prior art before building | Watch | The issue names outside tools and the trial scripts. The plan should also say why a systemd timer and a homegrown runner rather than the sit-rep's existing background-check mechanism or a scheduler already in use, and why the state is a custom file rather than git-bug (ADR-0010) which already holds issue state. |
| Only what's needed | Watch | "Checks that only one project has" and a hosted confirmation pass are rightly left out. The reader abstraction for local-file issues is requested by the owner as a boundary, not as a second implementation; build the interface and the GitHub reader only. |
| Leave in a project only what it chose to carry | OK | Results, state and settings are machine-local and live with the registration, nothing is written into a project repo. |
| Leave a trail; start limits strict | OK | Per-check ran/skipped/failed is recorded, a failed or missing run shows as a stale date, the job starts off, and nothing is closed or edited by it. |
| Test what breaks | OK | Tests for everything but the model (item list, tools, output format) are specified. Add the runner's own cases: card in use, per-check and whole-run time limit, one failing check not stopping the rest. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0011 — Project-type adapter contract | Yes | Repo enumeration, items and evidence per project branch on project shape; keep that behind the adapter, and check `validate_adapter.sh` if a verb is added. |
| 0012 — Worktree composition is an adapter concern | Possibly | If the repo list reuses `worktree_repos`, follow its manifest reading and do not check project type in the runner. |
| 0010 — git-bug is optional | Yes | The issue reader should go through `_issue_helpers.sh` (git-bug first, `gh` fallback, graceful degradation), which is also the route to the owner's "less dependent on GitHub". |
| 0016 — Session roots and the user tier | Possibly | The runner runs outside any session and resolves roots through the registry; if any part is promoted to the user tier it must be inert outside registered roots. |
| 0017 — Design document is the current picture | Yes | See Design picture. An ADR is needed only if two parts could choose incompatibly (the result-file format shared by runner and sit-rep may qualify; the plan decides). |
| 0013 — progress.md vocabulary | No | The job writes no progress entries. |

### Consequences

- `docs/design.md`: the new section and its change-log line.
- `.agent/knowledge/script_reference.md` and the `Makefile` if a target is added, for each new script.
- The sit-rep skill (`.claude/skills/sitrep/SKILL.md`) and its tests, once the result file exists (own issue).
- The per-machine settings home (registry or settings files) and its documentation, and `register_project.sh` if enabling a check is part of registration.
- `.agent/knowledge/` note on writing a check (the contract), so adding one is adding one script, as the owner asked.

### Recommendations

- Ask the owner, on its own, the design question: where the result file and the per-machine check settings live, and what the file's format is, since the runner, every check and the sit-rep all depend on it.
- Split into sub-issues (a) to (d) as above and plan (a) first; record the sub-issues under this issue as "Part of #644".
- Answer the open question on items for a project with no roadmap or issues now: the check reports "skipped: no items", not an empty pass, so the sit-rep does not read it as clean.
- Decide the identity of an item and of a change for the state file in the issue (for example issue number plus the hash of its body and comments, and the commit of each repo), including what happens when a repo is added to a project; "changed" must be defined for many repos.
- State the model setting and the not-installed case in the contract (exit code "skipped" with a reason line), as the issue says, and add a test for it.
- Say in the plan how the local-file issue reader is proven without building it, for example a second tiny reader over a fixture file in the tests.

### Actions
- [ ] The runner, per-machine check settings, result store and the sit-rep's new input change how the parts fit. The plan must name the `docs/design.md` section it adds or changes and update it in the same PR; the owner has not yet been asked about the design itself (result file location and format, settings home).
- [ ] Six parts in one issue, one of them in another skill. Split as in Scope Assessment before planning; the plan covers part (a) first.
- [ ] The issue says the runner "asks the project's adapter for its repos". Check whether an existing verb answers it (ADR-0011 14-verb contract; adding a verb needs an ADR-0008 addendum or a new ADR and `test_adapter.sh`). The check's tests must use synthetic repo names, and the runner must not name project11 or any real project. The issue also says the check was tried only on the workspace; the owner's requirement that it work on a many-repo project needs a second try on a project that is not the one it was built for.
- [ ] The trial (4 of 5 "done" answers held, 25 items) is the only measure. Say how the owner will tell in use whether findings help: for example, the count of findings marked wrong against findings acted on, kept in the state file and shown in the sit-rep line, and a date when the check is looked at again. Without it a noisy check is kept because it exists.
- [ ] Ask the owner, on its own, the design question: where the result file and the per-machine check settings live, and what the file's format is, since the runner, every check and the sit-rep all depend on it.
- [ ] Split into sub-issues (a) to (d) as above and plan (a) first; record the sub-issues under this issue as "Part of #644".
- [ ] Answer the open question on items for a project with no roadmap or issues now: the check reports "skipped: no items", not an empty pass, so the sit-rep does not read it as clean.
- [ ] Decide the identity of an item and of a change for the state file in the issue (for example issue number plus the hash of its body and comments, and the commit of each repo), including what happens when a repo is added to a project; "changed" must be defined for many repos.
- [ ] State the model setting and the not-installed case in the contract (exit code "skipped" with a reason line), as the issue says, and add a test for it.
- [ ] Say in the plan how the local-file issue reader is proven without building it, for example a second tiny reader over a fixture file in the tests.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 08:46 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions are directions for the plan; none changes what the owner asked for)
**After**: issue-actions
**Decision**: proceed

The Issue Review left ten open actions. None changes the scope the owner set on 2026-12-02 ("a single job that runs all the background tests we come up with"; results "somewhere where a sitrep will pick it up"; "p11 will have many repos"; "less dependent on github"; state between runs in this issue; search all of a project's repos). They go to the plan as directions.

### Decisions made (owner may veto)
- One issue, delivered in several pull requests, each "Part of #644": (a) the runner, the check contract, the settings and the result format; (b) the done-and-never-closed check with its readers and its state; (c) the sit-rep reads the results; (d) the timer and its install script. The plan covers all four and the first pull request is (a). No sub-issues are opened — undoing it: open sub-issues later and point the remaining parts at them.
- Where the files live follows what docs/design.md already records for per-machine files: the result store's location is a key in `.agent/settings.local` (as `inbox` and `run_record` are), and which checks run for a project is a key in that project's `.agent/projects.d/<name>`. So this is not asked as a design question — undoing it: move one path and one key.
- The design change (a background runner, its results as a new input of the sit-rep) is the one the owner asked for; the matching docs/design.md section is updated in the pull request that adds each part (ADR-0017).
- How anyone tells whether it helps: the state file counts findings shown, findings the owner marked wrong, and findings whose item was closed or removed afterwards; the sit-rep shows the three counts, and they are looked at after the first week of nightly runs — undoing it: drop the counts.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 09:40 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `a9c4fe93`

Four pull requests, each "Part of #644": (a) runner, check contract, settings keys, result file and design section (in full); (b) the done-and-never-closed check with readers, state and measure; (c) the sit-rep reads results; (d) systemd user timer. Uses the existing `repos` adapter verb; the model is stubbed by a fake Ollama server in tests.

## Plan Review
**Status**: complete
**When**: 2026-12-02 08:51 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #644 — Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first
**Plan**: `.agent/work-plans/issue-644/plan.md` at `a9c4fe93`
**Branch**: `feature/issue-644`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Four PRs as the host's Checkpoint decided; part (a) is about eight files plus tests and needs no model. Interfaces for (b)-(d) fixed up front, which is what the Issue Review asked for. |
| Issue alignment | Good | Every Issue Review action is answered: split, design section named, existing `repos` verb (verified: `adapter_repos` in both types, `.agent/scripts/adapter` REQUIRED_VERBS), synthetic names, measure with a look-again point, `skipped: no items`, item identity and "changed" for many repos, model-not-installed skip, fixture reader. Serves: "Quality of the work", "Trust, control and information", "Flexibility" (all README `## Workspace goals` sections); `docs/design.md#registry-and-adapters` (exists) and the new `docs/design.md#background-checks`. |
| File targeting | Needs work | `.agent/projects.local.example` is wrongly excluded (finding 4); `_settings.sh` header keys list missing (finding 5). |
| Consequences | Needs work | As above; the design Status choice breaks the Status key (finding 1). |
| Principle alignment | Needs work | "Leave a trail": the whole-run limit can lose a root's results with no reason recorded (finding 2), and the backstop can blame a check for another process's ref change (finding 3). Otherwise good: one exec wrapper, skipped distinct from ran-empty, strict start, prior art stated. |
| ADR compliance | Good | 0011 (no new verb), 0016 (not promoted), 0017 (section per PR), 0013 (no entries) hold. 0010: git-bug deferred to a later reader, a reasoned departure from the Issue Review's `_issue_helpers.sh` suggestion (finding 8). |
| ROS conventions | N/A | Workspace plan; the `ros2_colcon` case is only a repo-list fixture. |

### Findings

1. **[Consequences] must-fix** — "Status `proposed` until (d)" contradicts the Status key in `docs/design.md` (lines 59-72): `proposed` means not decided, and a `Now` block may carry it only for a part with nothing built; after (a) the runner exists. Write a `Now` block `decided` (owner's request, #644, 2026-12-02) for what (a) builds, and a `Target` block `decided, not built` for (b)-(d), each "Proposed:" item moving to `Now` in the PR that builds it; mark host-made choices the owner may veto as such.
2. **[Principle alignment] must-fix** — The whole-run deadline is checked only between checks: a check started near the limit runs up to its own timeout (default 3600), and (d) sets `TimeoutStartSec` equal to `background_run_limit`, so systemd kills the runner mid-root and that root's `results.json` is never written (old date, no reason). Clip each check's timeout to the time left (record `failed: run time limit reached` or similar), give `TimeoutStartSec` a margin above the limit, and add a test where the deadline falls inside a check.
3. **[Principle alignment] must-fix** — The backstop hashes every repo's full `git for-each-ref` before and after each check. Refs change without the check: another session creating a worktree branch in the workspace main checkout, a fetch, `git bug bridge pull` (refs/bugs). That records a false `failed: modified <repo>`. Narrow it to what a check could write and nothing else plausibly does at night (HEAD, index and working-tree status, the checked-out branch's ref), or word it "repo changed during check" without asserting the cause; add a test with a ref changed by another process during a clean check.
4. **[File targeting] must-fix** — Step 6 says `.agent/projects.local.example` is not changed "(the key is in the settings file)", but that file documents every `.agent/projects.d/<name>` key (lines 66-113, "Every type reads these keys"), and `project_setting.sh`'s header says the keys are listed in both it and `_project_registry.sh`. Add `background_checks` there.
5. **[File targeting] suggestion** — `_settings.sh`'s header has a "Keys in use" list (inbox, run_record); add the six new keys there too.
6. **[Principle alignment] suggestion** — The workspace's `background_checks` in `settings.local` is not validated by any parser (`_settings.sh` accepts any value), yet each word becomes a path under `BG_CHECKS_DIR`. The runner should apply the same `^[a-z][a-z0-9_]*$` check to it, record a bad word as `failed: bad check name`, and test it.
7. **[Consequences] suggestion** — For (c), name the place now: the sit-rep's inputs are described in the Direction row of `docs/design.md#documentation-layers` (line 105), and the three measure counts belong in the Measures row beside the run record (and OQ-3's "a measure beyond counts" is partly answered).
8. **[ADR compliance] suggestion** — The Issue Review suggested reading issues through `_issue_helpers.sh` (git-bug first, ADR-0010). The plan defers git-bug to a later reader; part (b)'s PR should say why `_issue_helpers.sh` is not reused, since the owner asked for "less dependent on github".
9. **[File targeting] suggestion** — If `test_background_checks.sh` copies real scripts from the repo root (as `test_project_registry.sh` does), it needs an entry in `test_script_tests_hook_scope.sh`'s allowlist; check when writing it. Also `mkdir -p` the store before `flock` on `<background_results>/.lock`, and test an absent store directory separately from an absent key.
10. **[Issue alignment] suggestion** — `ros2_colcon`'s `adapter_repos` lists the working checkouts under each layer's `src/`, whatever branch each is on; (b)'s "default-branch head" reads must use the default branch's ref, not HEAD. Note it in the interface text now.

### Summary

The plan is thorough, answers every Issue Review action, and rests on verified code (the `repos` verb, `_PROJECT_FILE_KEYS`, `_settings.sh`, the parent pseudo-type). Four fixes are needed before part (a) starts: the design Status choice, the run-limit/timeout interaction, the backstop's false positives, and the missed `projects.local.example` consequence.

### Recommended Actions

- [ ] Replace "Status `proposed` until (d)" with a `Now` block `decided` for (a) and a `Target` block for (b)-(d), per the Status key.
- [ ] Clip each check's timeout to the run time left; give (d)'s `TimeoutStartSec` a margin over the run limit; test a deadline inside a check.
- [ ] Narrow the backstop's before/after record (or its wording) so another process's ref change is not blamed on the check; test it.
- [ ] Add `background_checks` to `.agent/projects.local.example` and list it in the files table.
- [ ] Add the new keys to `_settings.sh`'s header; validate the workspace's check names in the runner.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 08:52 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review is needs-work with four must-fix items, all mechanism)
**After**: plan
**Decision**: revise

The Plan Review at a9c4fe93 left four must-fix items and six suggestions. None changes scope. The plan is revised for all ten:
must-fix 1 (design status: a Now block marked decided for what part (a) builds, a Target block marked decided, not built for the rest), 2 (a check's timeout is cut to the time left in the run, the timer's limit has a margin over the run limit, and a deadline inside a check is tested), 3 (the backstop compares HEAD, the index, working-tree status and the checked-out branch's ref only, words its result "changed during check", and is tested against a ref changed by another process), 4 (`.agent/projects.local.example` documents the new key); suggestions 5 to 10 as written in the review.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 08:53 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `cea0246c`

Revision after the Plan Review: all four must-fix items (design Now/Target status blocks, run-limit clipping with a timer margin, narrower "changed during check" backstop, projects.local.example key) and six suggestions applied; a "Changes in this revision" section lists each.

## Plan Review
**Status**: complete
**When**: 2026-12-02 08:54 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: ready

**Issue**: #644 — Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first
**Plan**: `.agent/work-plans/issue-644/plan.md` at `cea0246c`
**Branch**: `feature/issue-644`

Second review, after the revision for the first Plan Review (at `a9c4fe93`).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged: four pull requests, part (a) in full and needing no model. |
| Issue alignment | Good | Every Issue Review action still answered. Serves: "Quality of the work", "Trust, control and information", "Flexibility"; `docs/design.md#registry-and-adapters` (exists) and the new `docs/design.md#background-checks`. |
| File targeting | Good | `.agent/projects.local.example`, `_settings.sh` header ("Keys in use", line 7) and the `ROOT_READERS` entry in `test_script_tests_hook_scope.sh` (line 191, `test_project_registry.sh` at 243) now listed; all cited files exist. |
| Consequences | Good | Design Status now fits the key in `docs/design.md` lines 59-72; part (c)'s design places named (Direction row is line 105). |
| Principle alignment | Good | Run deadline clips each check, the backstop no longer blames a check for another process's refs, workspace check names validated. |
| ADR compliance | Good | 0011, 0016, 0017, 0013 as before; 0010: part (b) now states whether `_issue_helpers.sh` is reused, default reuse. |
| ROS conventions | N/A | Workspace plan. |

### Earlier must-fix items

1. Design status: resolved. `Now` block `decided` for what (a) builds, `Target` block `decided, not built` with "Proposed:" items for (b)-(d), matching the Status key.
2. Run limit: resolved. "Time limits" paragraph clips to `min(check timeout, time left - 30)`, distinguishes the two failure reasons, writes a cut-short root's file, and (d) gets a 600 s margin; test with the deadline inside a check is in step 8.
3. Backstop: resolved. Compares HEAD, index hash, porcelain status and the checked-out branch's ref; result "changed during check" with no cause; test with another process creating a branch and a `refs/bugs/*` ref.
4. `projects.local.example`: resolved (step 6 and the files table).

### Findings

1. **[Principle alignment] suggestion** — Step 1 still reads `timeout --kill-after=30 <check timeout>` while "Time limits" says the clipped `min(...)`; follow "Time limits". Step 1 also lists `mkdir -p <background_results>` before reading the key; the key must be read (exit 2 when absent) first.
2. **[Principle alignment] suggestion** — The floor under which a check is skipped rather than started is not given a value; pick one (for example 60 s) and use it in the whole-run-limit test.
3. **[Consequences] suggestion** — The `Now` block cites the owner's request for the runner, but the settings home and result location were host decisions (Checkpoint 08:46); cite that checkpoint and mark them for the owner's veto, as the change log does elsewhere (design.md line 1205).
4. **[File targeting] suggestion** — `background_checks` needs a value validator in `_project_registry.sh` beside the key (the plan says "validate each word"); `test_project_file.sh` covers the refusal.
5. **[Issue alignment] suggestion** — For (d): `TimeoutStartSec` is written at install time from `background_run_limit`; a later change to the key leaves the unit stale. `status` could compare the two.

### Summary

All four earlier must-fix items are resolved in the plan text and match the code cited (`_PROJECT_FILE_KEYS` at `_project_registry.sh:843`, `_settings.sh` header, `adapter_repos` in `ros2_colcon/adapter.sh:2280`, `resolve_default_branch`, the Status key). The revision introduced only small inconsistencies an implementer can settle. Ready for part (a).

### Recommended Actions

- [ ] Use the clipped timeout of "Time limits" in step 1 and read the key before `mkdir -p`.
- [ ] Give the skip floor a value.
- [ ] Cite the host checkpoint for host-made choices in the `Now` block.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 08:54 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the second plan review is ready, with suggestions only)
**After**: plan
**Decision**: proceed

The Plan Review at cea0246c is "ready": the four must-fix items of the first review are resolved, and it leaves five suggestions. They go to the implement handoff as directions: (1) step 1 uses the cut-down time limit and reads the `background_results` key before creating the directory; (2) a check is skipped, not started, when under 60 seconds of the run are left, and the run-limit test uses that value; (3) the design section's Now block cites the 08:46 checkpoint for where the settings and the result store live and marks them open to the owner's veto; (4) `_project_registry.sh` checks each name in a project's `background_checks` value, tested in `test_project_file.sh`; (5) is for part (d) and stays in the plan. The first pull request is part (a) only.

## Implementation
**Status**: complete
**When**: 2026-12-02 09:24 -05:00
**By**: claude-code (claude-opus-5-5)
**Branch**: feature/issue-644 at `1dc5775e`

Part (a) only, in two commits (`bc44a158`, `1dc5775e`):

- `.agent/scripts/background_checks.sh` (new): `run [--root] [--check] [--dry-run]` and `mark-wrong <root> <check> <id>`. Reads `background_results` before creating the store (exit 2 when absent), then `flock -n`; roots are `_workspace` (by `background_checks` in `.agent/settings.local`) and each non-parent registered project (by `background_checks` in its settings file); repos from the main checkout's `adapter --project <name> repos`; model and card pre-skips; each check under `timeout --kill-after=30 min(own timeout, time left - 30)`, not started with under 60 s left (host direction 1 and 2); backstop on HEAD, index, porcelain status and the checked-out branch's ref; `results.json` written under a temporary name and renamed.
- `_project_registry.sh`: `background_checks` key with a value check of each name (direction 4); headers of it and `project_setting.sh`, `.agent/projects.local.example`, `_settings.sh` "Keys in use", `.agent/settings.local.example`.
- `docs/design.md`: new `## Background checks` (Now `decided`, citing the 2026-12-02 08:46 checkpoint for the settings home and result location and marking them for the owner's veto, direction 3; Target `decided, not built` for (b) to (d)), two sentences in Registry and adapters, change-log row.
- `.agent/knowledge/background_checks.md` (new, indexed in the knowledge README), `script_reference.md` row.
- Tests: `test_background_checks.sh` (new), the committed fixture check `.agent/scripts/tests/fixtures/background_checks/example`, a case in `test_project_file.sh`, the allowlist entry in `test_script_tests_hook_scope.sh`.

Departures from the plan:
- A model server that does not answer `/api/tags` is `skipped: model server not answering at <url>`, a reason beside `model <name> not installed`, so a stopped server is not reported as a missing model.
- The card reading (or why its probe failed) is a `card` string in the check's record, not in `counts`, since the contract keeps `counts` to numbers.
- `describe` gains an optional `mark_wrong: yes`, which is how `mark-wrong` tells a check without it ("clear error").
- `BG_KILL_GRACE` and `BG_START_FLOOR` (defaults 30 and 60) let the deadline-inside-a-check test run in seconds; the run-limit skip test uses the defaults.
- With `--check`, the root's other checks keep their entries from the previous file.

Gaps:
- Verify item: `ros2_colcon`'s `repos` lists only package repos under each layer's `src/`, not a repository at the project root or the manifest's; named in the design section, no verb added.
- `mark-wrong` does not take the runner's lock; the knowledge note tells a check to keep its state writes safe against a concurrent run (part (b)).

Suites run, each on its own: test_background_checks.sh `=== Results: 81 passed, 0 failed ===`; test_project_file.sh `=== Results: 723 passed, 0 failed ===`; test_project_registry.sh `=== Results: 423 passed, 0 failed ===`; test_script_tests_hook_scope.sh `395 passed, 0 failed`; test_skill_paths.sh `288 passed, 0 failed`; and every other suite naming a changed script: test_adapter 267/0, test_capture 41/0, test_design_anchors 82/0, test_discover_governance 32/0, test_dispatch_phase 244/0, test_fresh_clone_no_project 26/0, test_gh_create_issue 88/0, test_gh_create_pr 113/0, test_merge_pr_gate 213/0, test_merge_pr 187/0, test_merge_pr_skill 132/0, test_precommit_hook_path 19/0, test_project_documents 204/0, test_project_integration_audit 286/0, test_pr_status 3/0, test_register_project 426/0, test_ros2_colcon 1689/0, test_session_start_layer 52/0, test_sitrep_checks 305/0, test_sitrep_root 93/0, test_user_tier_guard 64/0, test_validate_workspace_stale 126/0, test_worktree_create 113/0, test_worktree_enter_stderr 35/0, test_worktree_main_root 250/0, test_worktree_remove 136/0 (passed/failed). Also `check_design_anchors.sh` exit 0, `validate_workspace.py` passed, shellcheck `--severity=warning` clean. The full pre-commit pass was left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 09:32 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-644 at `ded7d67c`
**Base**: main
**Depth**: Deep (reason: 2041 lines over 16 files, a new unattended runner script, docs/design.md changed)
**Must-fix**: 6 | **Suggestions**: 11
**Round**: 1 | **Ship**: continue — round 1: 6 must-fix; first round always re-reviews after fixes

Outside reviewers: gemini ran (14 findings, substantive), codex ran (5 findings, substantive); Claude adversarial subagent ran (8 findings, reproduced). Static: shellcheck --severity=warning clean on every changed shell file; check_design_anchors.sh exit 0.

### Findings
- [x] (must-fix) Findings and the kept entries go to jq as one argv string (`--argjson`); past 128 KiB jq fails "Argument list too long" and `set -e` kills the whole run, no results.json for any later check or root (reproduced: 200 findings of 1 KB, rc 126); use `--slurpfile`/file input — `.agent/scripts/background_checks.sh:291-297`, `:465-473`
- [x] (must-fix) `output_problem` accepts a `counts.json`/`measure.json` holding two objects (`jq -e` judges the last value only); `record`'s `--argjson` then rejects it and aborts the run; validate with `jq -s 'length == 1 and ...'` — `.agent/scripts/background_checks.sh:318-322`
- [x] (must-fix) Exit 124 or 137 is always read as a timeout: a check that exits 124 itself or is SIGKILLed (OOM) is recorded `failed: timeout after <n>s` and its stderr dropped, against the note's "last five lines of stderr"; count it a timeout only when elapsed >= eff — `.agent/scripts/background_checks.sh:408-411`
- [x] (must-fix) `snapshot_diff` joins on the repo basename under the ambient locale: two repos with one basename (ros2_colcon emits `basename` per layer) cross-match, and en_US collation mispairs names like `a-b`/`ab` (reproduced), so identical snapshots give `failed: changed during check`; key on the path and use `LC_ALL=C sort`/`join` — `.agent/scripts/background_checks.sh:260-281`
- [x] (must-fix) `repo_snapshot`'s `git ls-files -s | sha256sum` and `git status | sha256sum` have no fallback under pipefail: a repo path gone or a `.git` a check broke aborts the runner instead of recording the change — `.agent/scripts/background_checks.sh:265-267`
- [x] (must-fix) `adapter repos` runs with no timeout and even after the deadline, so a stalled adapter holds the lock past `background_run_limit` and no later root gets a file, against the design section's "every root's file is written before the deadline"; bound it by the time left (or soften the claim) — `.agent/scripts/background_checks.sh:172`, `:451`; `docs/design.md` Background checks
- [x] (suggestion) Unquoted `$words`, `$1` and `$check` are glob-expanded against the cwd (`background_checks=*`, `needs: *`); split with `read -r -a` or `set -f` — `.agent/scripts/background_checks.sh:216`, `:438-439`, `:551`
- [x] (suggestion) A leading-zero `background_run_limit` (`090`) passes `is_uint` and then fails bash octal arithmetic, aborting the run; normalise with `10#` — `.agent/scripts/background_checks.sh:123`, `:516`
- [x] (suggestion) An unwritable store exits 1 (lock `exec`, `mktemp -d -p`, mark-wrong's `mkdir`), where the header reserves 2 for "the runner cannot work"; part (d) will read this code — `.agent/scripts/background_checks.sh:511`, `:519`, `:604`
- [x] (suggestion) A store inside a root's repo with `status.showUntrackedFiles=all` fails every check through its own BG_OUT/BG_STATE files; pass `--untracked-files=normal` or refuse such a store — `.agent/scripts/background_checks.sh:267`
- [x] (suggestion) The backstop does not see a check editing a tracked file that was already dirty (porcelain line unchanged); hash `git diff` too, or say so in the note and design — `.agent/scripts/background_checks.sh:264-271`
- [x] (suggestion) "One JSON object per line" is not enforced (a pretty-printed object is accepted); enforce it or reword the note and the reason text — `.agent/scripts/background_checks.sh:310`
- [x] (suggestion) An empty existing results.json makes `keep` empty and `--argjson keep ""` aborts a `--check` run; guard with `jq -e` / default `{}` — `.agent/scripts/background_checks.sh:464-467`
- [x] (suggestion) A killed runner leaves `$STORE/.work.*` forever and there is no INT/TERM trap; remove stale work dirs after taking the lock — `.agent/scripts/background_checks.sh:519-520`
- [x] (suggestion) `dry_run` tests `-x` without `-f` (a directory is listed as a check), does not dedupe, and gives no warning for an unmatched `--root` — `.agent/scripts/background_checks.sh:541-564`
- [x] (suggestion) `mark-wrong` runs the check with no timeout and accepts the name `none` (also `--check none`) — `.agent/scripts/background_checks.sh:571`, `:606-608`, `:492`
- [x] (suggestion) No test for a parent root (run skips it, mark-wrong refuses it) or for the `--root` filter — `.agent/scripts/tests/test_background_checks.sh`

## Implementation
**Status**: complete
**When**: 2026-12-02 09:52 -05:00
**By**: claude-code (claude-opus-5-5)

**Branch**: feature/issue-644 at `13e228b2`
**Addressed**: Local Review (Pre-Push) at `ded7d67c` (2026-12-02 09:32 -05:00)
**Commits**: db2c95ca, 4c2413d8, 12bd7693, e29b8530, ced269ed, 3b94adc3, f6644a7f, 57ea0981, 7f22632a, 20d67b02, 3a69b84b, 46bd8133, 539dcd1f, 436d60f8, 01733759, 213b7810, 13e228b2

Every new test below was written first and run against the code before its fix: each failed there (48 failing assertions across the new tests), except `test_parent_root_and_root_filter`, which covers behaviour that was already right (finding 16 asked for the test), and the `a-b`/`ab` collation half of `test_backstop_repo_identity`, which passed under en_US.UTF-8 on this machine; its shared-basename half failed (`changed during check pkg_a, pkg_a` for a clean root).

### Actions
- [x] (must-fix) findings and kept entries passed to jq as argv: now `--slurpfile` (and `--rawfile` for findings since 46bd8133); reason and card note cut at 2000 characters — `.agent/scripts/background_checks.sh` `record`, `run_root`; test `test_large_output` (db2c95ca)
- [x] (must-fix) measure.json / counts.json with two objects: validated with `jq -s 'length == 1 and ...'` — `output_problem`; test `test_two_values_in_counts_and_measure` (4c2413d8)
- [x] (must-fix) exit 124/137 always read as a timeout: a cut only when the check lasted its limit (timed with `date +%s%N`), else `exit <n>: <stderr>` — `run_one`; test `test_exit_124_and_137_are_not_timeouts` (12bd7693)
- [x] (must-fix) snapshot_diff joined on basename under the ambient locale: snapshots keyed on the path, `LC_ALL=C` sort and join, a shared name reported with its path — `repo_snapshot`, `snapshot_diff`; test `test_backstop_repo_identity` (e29b8530)
- [x] (must-fix) repo_snapshot aborted on a broken or vanished repo: a missing path is its own snapshot, a failing git call leaves a marker — `repo_snapshot`; test `test_backstop_broken_repo` (ced269ed)
- [x] (must-fix) `adapter repos` unbounded: run under `timeout`, bounded by the time left less the grace (600 s with no deadline); a root reached with too little time is skipped without calling the adapter; describe and the probes bounded the same way; design claim kept and extended — `write_repos`, `bounded`, `run_root`; test `test_adapter_repos_bounded` (57ea0981)
- [x] (suggestion) glob expansion of `$words`, needs and dry-run words: split with `read -r -a` — `needs_word`, `run_root`, `dry_run`; test `test_glob_words` (7f22632a)
- [x] (suggestion) leading-zero `background_run_limit`: run limit, describe timeout, card reading, BG_KILL_GRACE and BG_START_FLOOR read with `10#`; `is_uint` at most nine digits — test `test_run_limit_leading_zero` (20d67b02)
- [x] (suggestion) unwritable store exit 1: lock, work dir, root and state dirs, results write and rename now `die_store` exit 2, in run and mark-wrong — test `test_unwritable_store` (3a69b84b)
- [x] (suggestion) `status.showUntrackedFiles=all`: `git status --porcelain --untracked-files=normal` — test `test_store_inside_repo` (3b94adc3)
- [x] (suggestion) backstop missed an edit to an already-modified tracked file: the snapshot hashes `git diff` too (cheap: working tree against the index); the remaining limit (an edit to an untracked file already there) is stated in the header, the knowledge note and the design section — test `test_backstop_already_dirty` (f6644a7f, 13e228b2)
- [x] (suggestion) "one JSON object per line" not enforced: each non-blank line parsed on its own when checked and when recorded — `output_problem`, `record`; test `test_findings_one_object_per_line` (46bd8133)
- [x] (suggestion) empty previous results.json with `--check`: fixed by db2c95ca's file input (`$keep[0] // {}`, fallback `{}`); test `test_check_with_bad_previous_file` (empty and array previous file) came with that commit
- [x] (suggestion) leftover `.work.*` and no INT/TERM trap: stale work dirs removed once the lock is held; HUP/INT/TERM trapped into exit so the EXIT trap cleans up — `set_traps`, `cmd_run`; test `test_work_dirs_cleaned` (539dcd1f)
- [x] (suggestion) dry_run listing: regular-file check, each name once, warning on an unmatched `--root`, a note when `--check` is not switched on for a root — test `test_dry_run_listing` (436d60f8)
- [x] (suggestion) mark-wrong without a timeout and the name `none`: mark-wrong runs under the check's describe timeout (`timed out after <n>s`, exit 1); `none` refused by mark-wrong and `run --check` — test `test_mark_wrong_timeout_and_none` (01733759)
- [x] (suggestion) no test for a parent root or `--root`: test `test_parent_root_and_root_filter` (213b7810)

### Docs
The script header, `.agent/knowledge/background_checks.md` and docs/design.md's Background checks section were brought in line (13e228b2). docs/design.md stays at 1425 lines, the count its change-log row for this change carries.

### Tests
- `bash .agent/scripts/tests/test_background_checks.sh` (the only suite naming `background_checks.sh`; it gained a test-name filter, `bash test_background_checks.sh <test>...`): `=== Results: 144 passed, 0 failed ===`
- `bash .agent/scripts/tests/test_skill_paths.sh` (knowledge text changed): `test_skill_paths: 288 passed, 0 failed`
- The full pre-commit pass and the other suites were left to the host. Every commit ran with `SKIP=validate-script-tests`; every other hook ran.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 10:01 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested
**Dispatch**: resumed (agent ade2b6cd2513b49c4, resume 1 of 3)

**Branch**: feature/issue-644 at `6348776b`
**Base**: main
**Depth**: Deep (reason: whole-branch diff, about 2500 lines over 16 files, a new unattended runner, docs/design.md changed; fix round classified on the whole diff)
**Must-fix**: 1 | **Suggestions**: 12
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 6), not rising — fix and ship rather than another full round

Round 1's six must-fix items are fixed: the current suite (144 passed, 0 failed) run against the pre-fix runner from f89126aa fails 48 assertions, among them each round-1 must-fix test (test_large_output, test_two_values_in_counts_and_measure, test_exit_124_and_137_are_not_timeouts, test_backstop_repo_identity's same-basename case, test_backstop_broken_repo, test_adapter_repos_bounded). The en_US collation half of the snapshot fix is in the code (LC_ALL=C sort, join, awk) but its test passes on the old runner too, so the test does not prove that half. The orphaned `sleep 30` is real: test_lock_held's `flock <lock> sleep 30 &` records flock's PID, cleanup kills flock, and the sleep is reparented to PID 1 for 30 s, holding the suite's stdout open (a piped run waits 30 s).

Outside reviewers: gemini ran (9 findings; none must-fix on judgement, the stderr-in-card-probe and relative BG_CHECKS_DIR points kept as suggestions); codex ran (5 findings; the snapshot timing and the all-checks-off stale file kept as suggestions); Claude adversarial (fresh) ran (4 findings plus the sleep diagnosis, reproduced). Static: shellcheck clean last round; not re-run on the fix diff.

### Findings
- [x] (must-fix) Ctrl-C during a check does not stop the run: `timeout` puts the check in its own process group, so the terminal's SIGINT never reaches it, bash drops the pending INT when its child did not die of it, and the run goes on and exits 0 (reproduced); TERM waits for the check to end. Run the check's subshell with `&` plus `wait`, and have the INT, TERM and HUP traps kill its group; add a test — `.agent/scripts/background_checks.sh:482-485`, `:596-601`
- [x] (suggestion) test_lock_held leaves an orphaned `sleep 30` (cleanup kills flock, not its child), which makes a piped suite run wait 30 s; hold the lock in a process whose PID is recorded, e.g. `( exec 8>lock; flock 8; exec sleep 30 ) &` — `.agent/scripts/tests/test_background_checks.sh:431-432`
- [x] (suggestion) `CHECK_NAME_RE` is matched with `[[ =~ ]]` in the caller's locale, so under en_US.UTF-8 `é` and `x²` pass (verified), unlike `_project_matches_in_c` in the registry; match under C — `.agent/scripts/background_checks.sh:96`, `:426`, `:614`, `:682`, `:706`
- [x] (suggestion) The en_US collation half of the snapshot fix has no test that fails without it (test_backstop_repo_identity's `nothing: ran` passes on the old runner) — `.agent/scripts/tests/test_background_checks.sh:685-705`
- [x] (suggestion) `probe_card` merges stderr into the output it reads numbers from, and its failure note's `printf | head -n 1` can SIGPIPE under pipefail and abort the run on a large failing output; read stdout only and take the first line in bash — `.agent/scripts/background_checks.sh:299-301`
- [x] (suggestion) The two repo snapshots run outside any time bound and after `eff` is computed, so a slow snapshot can carry the run past its deadline; bound them or recompute the budget after the first — `.agent/scripts/background_checks.sh:467-487`
- [x] (suggestion) Switching a root's checks all off (`none` or removed) leaves its old results.json, findings included; remove it, or make part (c)'s reader skip a root with nothing switched on (the plan says it prints nothing) and say so in the design — `.agent/scripts/background_checks.sh:162-182`
- [x] (suggestion) `--root ""` and `--check ""` pass the argument check and silently run every root or check; refuse an empty value — `.agent/scripts/background_checks.sh:608-609`
- [x] (suggestion) A relative `BG_CHECKS_DIR` passes the existence checks and then fails with 127 after the `cd`; make it absolute at startup — `.agent/scripts/background_checks.sh:86`
- [x] (suggestion) The skip reason is read with an unbounded `head` on `$BG_OUT/reason`, which blocks on a FIFO a buggy check left; read it only when it is a regular file — `.agent/scripts/background_checks.sh:503`
- [x] (suggestion) `describe` runs before the baseline snapshot (and in `--dry-run`, said to write nothing), so a write made by `describe` is not seen — `.agent/scripts/background_checks.sh:440`, `:688`
- [x] (suggestion) `BG_KILL_GRACE=0` or `BG_START_FLOOR=0` gives `timeout 0` (no limit) or no KILL; clamp both to at least 1 — `.agent/scripts/background_checks.sh:116-117`
- [x] (suggestion) mark-wrong passes an exported `BG_OUT` through (`env` without `-u BG_OUT`), against "without BG_OUT"; and findings with only an `id` are accepted though the note lists the other fields as present — `.agent/scripts/background_checks.sh:746`, `:402`

## Implementation
**Status**: complete
**When**: 2026-12-02 10:24 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a5d8fc693a4d56a4b, resume 1 of 3)

**Branch**: feature/issue-644 at `62e20f04`
**Addressed**: Local Review (Pre-Push) at `6348776b` (2026-12-02 10:01 -05:00)
**Commits**: 756cdf95, 9179049f, c72bcf8b, 47edf228, c3794382, 6ff8f8f9, 39dc2987, 537e6228, 62e20f04

Each new test was run against the code before its fix and failed there. Where several findings share a commit, it is because they share code: 7/8/11 are input checks, 2/4/9/12 contract reads, 5/10 the restructured run_one.

### Actions
- [x] (must-fix) INT/TERM during a check: the check (and mark-wrong) runs in the background through `run_bounded` and the runner waits on it; the HUP/INT/TERM traps send TERM to the check's process group, KILL after the grace to what is left; the check is `failed: interrupted (<signal>)`, the root's later checks `skipped: run interrupted (<signal>)`, the root's file is written, no later root runs, exit 128 + signal — `.agent/scripts/background_checks.sh` `run_bounded`, `on_signal`, `cmd_run`; test `test_interrupt_stops_the_run` (INT and TERM; before: 37 s and no file) (6ff8f8f9)
- [x] (suggestion) orphaned `sleep 30` in test_lock_held: the holder is `( exec 8>lock; flock 8; exec sleep 30 ) &`, and the test checks the lock is free once the recorded pid is stopped (failed before: held) (756cdf95)
- [x] (suggestion) check name matched in the caller's locale: `is_check_name` and `is_uint` match under `local LC_ALL=C`; test `test_check_name_in_c_locale` (é, x² under en_US.UTF-8) (c72bcf8b)
- [x] (suggestion) no test for the collation half of the snapshot fix: `test_snapshot_diff_collation` runs the runner's own `snapshot_diff` on crafted snapshots under en_US.UTF-8 (installed here); with `LC_ALL=C` removed it reports `a-b, ab, ac, a-c` for identical snapshots, with it nothing (47edf228)
- [x] (suggestion) probe_card read stderr and could SIGPIPE: stdout only, first number of each line by bash regex, the failure note's first line taken in bash (stderr only when stdout is empty); test `test_card_probe_stdout_only` (before: 99% from stderr; a 300000-line failing probe aborted the run) (c72bcf8b)
- [x] (suggestion) snapshots unbounded and outside the budget: each snapshot runs as the internal `__snapshot` subcommand through `run_bounded` (300 s or the time left); the check's budget keeps back twice the first snapshot's time plus 1 s; test `test_snapshots_inside_the_budget` (git shim slowing `ls-files` 3 s, limit 20 s: 25 s before, 13 s after) (39dc2987)
- [x] (suggestion) a switched-off root kept its old results.json: after a whole run (no `--root`, no `--check`) a root in the store no longer switched on loses its results file, state kept; a project with an invalid settings file is listed as such and keeps its file; design section and knowledge note say so; test `test_switched_off_root_loses_its_file` (c3794382)
- [x] (suggestion) empty `--root` / `--check`: refused as usage errors; test `test_empty_root_and_check` (9179049f)
- [x] (suggestion) relative `BG_CHECKS_DIR`: made absolute against the start directory; test `test_relative_checks_dir` (before: exit 127 after the cd) (9179049f)
- [x] (suggestion) skip reason from a FIFO: read only from a regular file, at most 2000 bytes, otherwise `no reason given ($BG_OUT/reason is not a regular file)`; test `test_skip_reason_regular_file` (before: blocked until the test's 30 s timeout) (c72bcf8b)
- [x] (suggestion) describe before the baseline and in --dry-run: the first snapshot is taken before describe, and a skip decided after describe is compared too; the knowledge note says describe must not write, since --dry-run has no backstop; test `test_describe_write_seen` (39dc2987)
- [x] (suggestion) grace or floor 0: both clamped to at least 1; test `test_grace_zero_clamped` (a check ignoring TERM with BG_KILL_GRACE=0 ran until the test's 25 s timeout before) (9179049f)
- [x] (suggestion) mark-wrong passed BG_OUT; findings with only an id accepted: mark-wrong runs under `env -u BG_OUT`; a finding must have a string id, title, verdict, summary and first_seen, a list evidence, and a string url when present (the contract's list), and the tests' fixture findings now carry those fields; tests `test_mark_wrong_without_bg_out`, `test_finding_fields_required` (c72bcf8b)

### Also
- `test_run_limit_leading_zero` uses `0108` (still invalid octal) instead of `090`: the snapshot share left a 90 s limit below the 60 s floor (537e6228).
- The script header, `.agent/knowledge/background_checks.md`, docs/design.md (now 1428 lines, its change-log row updated to match) and the `background_checks.sh` row of `.agent/knowledge/script_reference.md` (62e20f04) match the code.

### Tests
- `bash .agent/scripts/tests/test_background_checks.sh` (the only suite naming `background_checks.sh`): `=== Results: 196 passed, 0 failed ===`
- `bash .agent/scripts/tests/test_skill_paths.sh` (knowledge text changed): `test_skill_paths: 288 passed, 0 failed`
- shellcheck `--severity=warning` (the pre-commit hook's binary) on `background_checks.sh` and `test_background_checks.sh`: no findings, exit 0.
- No process was left running after the suite (`pgrep` for the tests' sleeps and check scripts found none).
- The full pre-commit pass and the other suites were left to the host. Every commit ran with `SKIP=validate-script-tests`; every other hook ran.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 10:34 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-644 at `7843a754`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: round 2's thirteen findings and the fix diff 21ae1d5a..ce07a2d0, then the merge of main (7843a754). Cross-model: skipped (round-3 convergence check, per handoff). Claude adversarial: not dispatched separately; the lead read the fix diff and merge in full.

The must-fix is fixed: the check runs in the background through `run_bounded` and the HUP/INT/TERM traps TERM its process group. `test_interrupt_stops_the_run`, run against 6ff8f8f9^ (the runner before the fix) with the current suite file, fails 8 of 16 assertions (TERM took 37 s, no results file for INT or TERM); on the branch it passes. The twelve suggestions are each in the code as the Implementation entry says. `bash .agent/scripts/tests/test_background_checks.sh`: 196 passed, 0 failed (73 s, no piped wait).

Merge 7843a754: both settings are whole in all four code/doc files (`_PROJECT_FILE_KEYS` has `ci_wait background_checks`, both value checks are in `_project_file_value_error`, both header blocks in `_project_registry.sh`, `project_setting.sh` and `projects.local.example`, the test's known-keys line lists both). docs/design.md: the #550 row keeps main's text and 1368, the #644 row keeps 1428 (ce07a2d0's `wc -l`), the merge row says 1447, which is `wc -l docs/design.md`; the Registry and adapters sentence names both keys. `test_project_file.sh` 741 passed, `test_ci_wait_setting.sh` 50 passed, `test_script_tests_hook_scope.sh` 406 passed, 0 failed each.

### Findings
- [ ] (suggestion) `cut -f1 <<< "$1" | grep -qxF` under pipefail: if the root names pass the pipe buffer (about 4 KB) and grep -q exits early, cut takes SIGPIPE, the test reads as "not found" and a switched-on root's results.json is removed; match in bash (a loop or `grep -qxF` on a here-string) — `.agent/scripts/background_checks.sh:837`
- [ ] (suggestion) A signal that lands after the check has exited but before the outcome is read marks a check that finished `failed: interrupted`, dropping its complete output; decide on the exit code (and test `[ -n "$STOP" ]` only when the wait was cut) — `.agent/scripts/background_checks.sh:631`

## Checkpoint
**Status**: complete
**When**: 2026-12-02 10:45 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: publish
**Decision**: publish

The owner's answer: "Publish (Recommended)".

The host's full pass ran on e4eeecd2 before the dialog and failed in one suite: `run_script_tests: 1 of 63 suites failed in 224s: test_review_viewer.sh`. The failing lines:

    FAIL: test_unsearchable_notes_folder_exits_1_one_line (test_review_viewer.CliTest.test_unsearchable_notes_folder_exits_1_one_line)
    AssertionError: 2 != 1 : review_viewer: cannot open a window (couldn't connect to display ":0"); review in chat instead (see --help)

Every other hook passed. This is the failure of issue 637 (two test suites fail on pickerel on main): the same test fails the same way in the main checkout, and this branch changes no review-viewer file. The owner was shown this and chose to publish; CI runs every suite after the push.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 10:47 -05:00
**By**: claude-code (claude-opus-5-5)
**Reviews-read**: none

**PR**: #647 at `bfaaf052`
**Sources**: 2 (Local Review (Pre-Push) @ `7843a754` (covers bfaaf052 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

No pull-request reviews or conversation comments (no Copilot review requested). CI: Validate Documentation passed on both runs; Lint (pre-commit), Validate Adapter Contract and both repos-manifest test jobs were still pending at triage. Both open suggestions from the round 3 pre-push review were checked against the code at the head and both are real.

### Findings
- [x] (should-fix, Local Review @ `7843a754`) `remove_switched_off` tests membership with `cut -f1 <<< "$1" | grep -qxF -- "$name"` under `set -euo pipefail` (line 91). cut writes to the pipe in 4 KB stdio blocks; once the root names pass 4 KB and the match is in an early block, `grep -q` exits, cut's next write takes SIGPIPE (141), the pipeline fails, `!` turns that into "not switched on" and a switched-on root's `results.json` is deleted with no message. Unlikely at today's root count (it takes roughly 200 roots) but it is a silent deletion, not impossible, and the fix is one line: match in bash (loop over the names, or `grep -qxF -- "$name" <<< "$(cut -f1 <<< "$1")"`), with a test that feeds more than 4 KB of names — `.agent/scripts/background_checks.sh:837`
- [x] (suggestion, deferrable, Local Review @ `7843a754`) `check_body` sets `outcome=interrupted` whenever `$STOP` is set, even when the check had already exited. Two windows: a signal after `wait` returned (lines 490-631, a few ms incl. the `date` fork), and a signal that interrupts `wait` just as the child exits, where `run_bounded` breaks with the wait's 128+n code rather than the child's. Either way a check that finished is recorded `failed: interrupted` and, since `record` reads findings only for `ran`, its findings are not written and that root's previous entry for the check is replaced. Not silent (the status says interrupted, the runner exits 129/130/143, the next run reruns it), so safe to defer; the fix is to re-`wait "$CHILD_PID"` for the child's real status in `run_bounded` and mark interrupted only when the child did not exit on its own — `.agent/scripts/background_checks.sh:631`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-02 10:47 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (two open findings, both real and small; the host may send findings back for fixes)
**After**: findings
**Decision**: address

The Integrated Review for pull request 647 left two open findings and no blocking defect. Both are fixed now, not deferred: `background_checks.sh:837` can silently delete a switched-on root's results file (a silent failure, so not a nit), and `:631` records a check that finished as interrupted and drops its findings. Each fix comes with a test that fails before it.

## Implementation
**Status**: complete
**When**: 2026-12-02 10:54 -05:00
**By**: claude-code (claude-opus-5-5)

**PR**: #647 at `55308ea2`
**Addressed**: Integrated Review at `bfaaf052` (2026-12-02 10:47 -05:00)
**Commits**: `34bb70ec`, `55308ea2`

### Actions
- [x] `remove_switched_off` matched root names through `cut | grep -qxF` under pipefail, so SIGPIPE could read a switched-on root as switched off and delete its `results.json`: the names are now matched in bash (a newline-delimited string, no pipe). New test `test_switched_on_root_kept_with_many_roots` sources the function under `set -euo pipefail` with about 1 MB of root names, the match first; it failed on the old code (3 runs, each `FAIL: the switched-on root keeps its file`) and passes now. Sibling fixed in the same commit: `write_repos`' first non-blank stderr line (`grep -v | head -n 1`) is read in bash; today all its callers run it in an `if`, so its status was ignored, but it no longer depends on that. Checked and left: the skip-reason read (`head -c | head -n 1 ... || true`, status ignored, output correct) and the snapshot hashes (`sha256sum`, `cut`, `awk` read their whole input) — `.agent/scripts/background_checks.sh:837`
- [x] A check that had already exited was recorded `failed: interrupted` when a signal came after `wait` returned or interrupted it as the child exited: `on_signal` now marks the child cut only when it is still running (`child_running`: `kill -0` and, where /proc exists, not a zombie), `run_bounded` waits again for the child's own exit code and returns `RB_CUT`, `check_body` marks interrupted only on `RB_CUT=1`, and `run_one` takes the backstop's second snapshot unless the check was cut (in the foreground once a signal has come), so the kept result is still checked. Test hook `BG_TEST_SIGNAL_AFTER_WAIT=<signal>:<file>` (header documents it as test-only). New test `test_signal_after_check_exited`: the finished check keeps `ran` with its new finding replacing the old, the next check is `skipped: run interrupted (TERM)`, exit 143, and a check that wrote its repo is still `failed: changed during check alpha`. On the old code with only the hook added it failed 3 assertions (`failed: interrupted (TERM)` in place of `ran` and of the backstop's result). The as-it-exits window is handled by the re-wait and `child_running` but not driven deterministically by a test. Script header and `.agent/knowledge/background_checks.md` updated; docs/design.md's Background checks text stays true (no line change, so no Change log count change) — `.agent/scripts/background_checks.sh:631`

### Checks
- `bash .agent/scripts/tests/test_background_checks.sh`: `=== Results: 207 passed, 0 failed ===` (the only suite `grep -lwF background_checks.sh` lists)
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 289 passed, 0 failed` (knowledge text changed)
- shellcheck `--severity=warning` on `background_checks.sh` and `test_background_checks.sh`: clean
- The full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-02 11:04 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: approved

**PR**: #647 at `0456c82e`
**Depth**: Deep (reason: whole diff 3332 lines across 16 files, governance-adjacent scripts; fix-round re-review, tier not lowered)
**Must-fix**: 0 | **Suggestions**: 11

Fix diff bfaaf052..0456c82e read in full, plus run_bounded, run_one, check_body, on_signal and child_running. Both Integrated Review findings are fixed: `remove_switched_off` matches in bash (the new many-roots test fails 3 of 3 on bfaaf052's function, passes on HEAD, per the adversarial pass), and a check that exited before the signal keeps its result. The CHILD_CUT/RB_CUT logic was traced through every window (signal before `CHILD_PID=$!`, during wait with the child running, as it exits as zombie or reaped, after wait returns, during the re-wait; no /proc falls back to "cut"); no path marks a check that was still running when the runner handled the signal as finished, and no stale CHILD_CUT leaks between calls. The test hook `BG_TEST_SIGNAL_AFTER_WAIT` acts only when the variable is set and its file exists; it can only delete that one path and signal the runner itself. shellcheck --severity=warning clean on all eight changed shell files. Cross-model: gemini and codex completed; their must-fix ratings were judged as suggestions (pre-existing code through three pre-push rounds, each needing a misbehaving check, a concurrent suite run or a near-deadline edge, none silently losing a good result in a normal run). CI at review: Validate Documentation passed; the other jobs pending.

### Findings
- [ ] (suggestion) After a signal the second snapshot is retaken in the foreground under bounded(300)+GRACE: stop can wait up to ~330 s, a second ^C/TERM waits it out, and past systemd's default 90 s stop timeout the root's results.json is lost; cap it near the first snapshot's RB_MS or take it only when the check ran — `.agent/scripts/background_checks.sh:584`
- [ ] (suggestion) systemd's default KillMode=control-group sends TERM to the check too; if the check exits before the runner's trap runs, child_running reads it as finished (a TERM handler that exits 0 would be recorded `ran` with partial findings; 12 of 12 scratch trials still recorded interrupted). Use KillMode=mixed in part (d) and say so in the doc — `.agent/scripts/background_checks.sh:797`
- [ ] (suggestion) The test hook is passed on to checks through `env`; add `-u BG_TEST_SIGNAL_AFTER_WAIT` at both `env` calls (or unset it after reading) — `.agent/scripts/background_checks.sh:656`
- [ ] (suggestion) A check's descendants are stopped only after a signal: a worker left behind by a check that exited normally keeps running (and can write after the second snapshot), and one holding describe's stdout keeps `$(...)` open past its bound; stop the group after every run_bounded and bound describe the same way (codex) — `.agent/scripts/background_checks.sh:509`
- [ ] (suggestion) `stop_leftover_sleeps` kills and counts every `sleep 37` on the host, so two concurrent runs of the suite can kill each other's fixture and fail the assertion; scope it to the test's own processes (codex, gemini) — `.agent/scripts/tests/test_background_checks.sh:1100`
- [ ] (suggestion) A first-snapshot failure when lim < SNAPSHOT_TIMEOUT is recorded `skipped: run time limit reached` whatever its exit code; require 124/137 and RB_MS >= lim as check_body does (gemini) — `.agent/scripts/background_checks.sh:561`
- [ ] (suggestion) The second snapshot's bounded() subtracts GRACE again; after a deadline-cut check that used its grace the snapshot gets 1 s and the reason becomes "second snapshot did not finish (exit 124)" in place of "run time limit reached" (gemini) — `.agent/scripts/background_checks.sh:580`
- [ ] (suggestion) STOP is first tested after the model and card probes (up to 40 s more after a signal during describe), and write_repos runs in the foreground (up to its bound) where a signal waits; test STOP after describe and before the probes (gemini) — `.agent/scripts/background_checks.sh:616`
- [ ] (suggestion) Output validation and the results jq pass run outside the time budget with no size bound; a large valid findings file can overrun the deadline or memory, and a jq failure ends the run through die_store; bound the size and fail the producing check (codex) — `.agent/scripts/background_checks.sh:425`
- [ ] (suggestion) `output_problem` checks only that `evidence` is an array and `first_seen` a string; validate `{repo, ref, note}` items and a date as the contract says (codex, gemini) — `.agent/scripts/background_checks.sh:444`
- [ ] (suggestion) In mark-wrong (IN_RUN=0) on_signal exits at once: the EXIT trap removes $WORK (the check's BG_REPOS) while the check is still handling TERM; wait out the grace as a run does (gemini) — `.agent/scripts/background_checks.sh:800`

## Integrated Review
**Status**: complete
**When**: 2026-12-02 11:06 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a76ea506993b9f760, resume 1 of 3)
**Reviews-read**: none

**PR**: #647 at `33f184e9`
**Sources**: 2 (Local Review @ `0456c82e` (covers 33f184e9 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

No pull-request reviews or conversation comments; no Copilot review requested. CI at 33f184e9: Validate Documentation passed; Lint (pre-commit), Validate Adapter Contract and both repos-manifest test jobs pending. Both findings of the previous Integrated Review are fixed (`34bb70ec`, `55308ea2`, each with a test that fails before it, per the Implementation and Local Review entries); the stale round 3 pre-push entry is closed by them. The eleven suggestions of the PR-mode Local Review were each read against the code at the head. None is class A: each needs a misbehaving check, a signal at a narrow moment, a slow snapshot, the last minutes before the deadline, or a concurrent test run, and in every case the previous `results.json` stays whole (written by tmp + `mv`) or the failure is reported, not silent. Classes: A fix before merge, B belongs to a later part of #644 (named), C one follow-up issue.

### Findings
- [x] (B, part (d), Local Review @ `0456c82e`) After a signal the second snapshot runs in the foreground under `bounded(300)` + 30 s grace, and a second signal waits it out. A snapshot takes seconds on a normal root, so the stop is slow only when it hangs (an unresponsive filesystem); then systemd's default 90 s `TimeoutStopSec` kills the runner, that root's file for this run is not written and the previous one stays. Part (d) sets `TimeoutStopSec` to cover the runner's worst-case stop path; capping the post-signal snapshot near the first one's time can go in the same pull request — `.agent/scripts/background_checks.sh:584` (deferred: owner, 2026-12-02: to part (d) of issue 644, the timer)
- [x] (B, part (d), Local Review @ `0456c82e`) With systemd's default `KillMode=control-group`, a stop sends TERM to the check too; if the check exits before the runner's trap runs, it is read as finished. Only a check whose TERM handler exits 0 with partial output would be recorded `ran`; one that dies by the signal is `failed: exit 143`. Part (d) writes the unit with `KillMode=mixed` and says why — `.agent/scripts/background_checks.sh:797` (deferred: owner, 2026-12-02: to part (d) of issue 644, the timer)
- [x] (C, Local Review @ `0456c82e`) `BG_TEST_SIGNAL_AFTER_WAIT` is passed through to checks by `env`. It is set only by the test suite, never in a nightly run, and no check reads it; add `-u BG_TEST_SIGNAL_AFTER_WAIT` at both `env` calls — `.agent/scripts/background_checks.sh:656` (deferred: owner, 2026-12-02: to follow-up issue 648)
- [x] (C, Local Review @ `0456c82e`) A check's descendants are stopped only after a signal: a worker left behind by a check that exited normally runs on (a write after the second snapshot escapes the backstop), and a `describe` grandchild holding stdout keeps `$(...)` open past its bound, hanging the run until systemd's start timeout. Both need a check that backgrounds processes; the first check (part (b)) is synchronous Python. Stop the group after every `run_bounded` and run `describe` through it — `.agent/scripts/background_checks.sh:509` (deferred: owner, 2026-12-02: to follow-up issue 648)
- [x] (C, Local Review @ `0456c82e`) `stop_leftover_sleeps` kills every `sleep 37` on the host, so two concurrent runs of the test suite can fail each other's assertion. Test-only flake, nothing in a nightly run; scope it to the test's own process group — `.agent/scripts/tests/test_background_checks.sh:1100` (deferred: owner, 2026-12-02: to follow-up issue 648)
- [x] (C, Local Review @ `0456c82e`) A first-snapshot failure inside the last 330 s before the deadline is recorded `skipped: run time limit reached` whatever its exit code, so a real snapshot error near the deadline reads as a time skip for that one night. Require 124/137 and `RB_MS >= lim` as `check_body` does — `.agent/scripts/background_checks.sh:561` (deferred: owner, 2026-12-02: to follow-up issue 648)
- [x] (C, Local Review @ `0456c82e`) After a check cut by the deadline the second snapshot's `bounded()` subtracts the grace again and gets 1 s, so the reason reads "second snapshot did not finish (exit 124)" in place of "run time limit reached". Status is `failed` either way; only the reason is wrong, and only for a deadline-cut check — `.agent/scripts/background_checks.sh:580` (deferred: owner, 2026-12-02: to follow-up issue 648)
- [x] (C, Local Review @ `0456c82e`) `$STOP` is first tested after the model and card probes, and `write_repos` runs in the foreground, so a stop during describe can take up to about 40 s longer. Adds to the stop path in the first item; harmless on its own under a 90 s stop timeout. Test `$STOP` after describe and before the probes — `.agent/scripts/background_checks.sh:616` (deferred: owner, 2026-12-02: to follow-up issue 648)
- [x] (C, Local Review @ `0456c82e`) Output validation and the `record` jq pass are outside the time budget with no size bound: a check writing hundreds of MB of valid findings could overrun the deadline or memory, and a jq failure there ends the whole run (later roots not written, their previous files kept). Needs a runaway check; part (b)'s check writes a few dozen findings. Bound the file size and fail that check — `.agent/scripts/background_checks.sh:425` (deferred: owner, 2026-12-02: to follow-up issue 648)
- [x] (B, part (b), Local Review @ `0456c82e`) `output_problem` checks only that `evidence` is an array and `first_seen` a string, not the contract's `{repo, ref, note}` items or a date. No check ships in this pull request; malformed evidence would reach the sit-rep reader (part (c)) unflagged. Tighten it with the first producer in part (b), whose tests exercise it — `.agent/scripts/background_checks.sh:444` (deferred: owner, 2026-12-02: to part (b) of issue 644, the first check)
- [x] (C, Local Review @ `0456c82e`) In `mark-wrong` (`IN_RUN=0`) a signal exits at once and the EXIT trap removes `$WORK` (the check's `BG_REPOS`) while the check is still handling TERM. Only on an interactive ^C of a mark-wrong the owner started, which he sees fail; no check implements mark-wrong until part (b). Wait out the grace as a run does — `.agent/scripts/background_checks.sh:800` (deferred: owner, 2026-12-02: to follow-up issue 648)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-02 12:31 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner's answer: "Defer all eleven (Recommended)". The option read: "The three go into the plan for the timer and the checker. The eight go into one follow-up issue, which I open. Then the cold read runs and the merge question comes back to you."

So this answer defers the eleven open suggestions of the Integrated Review for pull request 647; it is not yet the say to merge. The cold read (step 9a) has not run for this pull request; it is dispatched next, and the merge question goes back to the owner after it and after the full pass.

Deferred to later parts of this issue: items 1 and 2 (the unit's `TimeoutStopSec` and `KillMode=mixed`, and a cap on the snapshot retaken after a signal) to part (d); item 10 (validating `evidence` items and `first_seen`) to part (b). Deferred to one follow-up issue, opened by the host on this answer: items 3, 4, 5, 6, 7, 8, 9 and 11.

## Local Review
**Status**: complete
**When**: 2026-12-02 12:33 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #647 at `81fa7e91`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 2 | **Suggestions**: 4

### Findings
- [x] (must-fix) A check's leftover background process group is never stopped after a normal exit (only on a signal), so a worker can keep writing after the second snapshot, after `ran` is recorded and after the lock is released; stop the group after every run — `.agent/scripts/background_checks.sh:509`
- [x] (must-fix) The backstop snapshot (and the checks) inherit GIT_DIR / GIT_WORK_TREE / GIT_INDEX_FILE, which override `git -C`, so a runner started with them set compares the wrong repository and misses changes silently; unset the repository-local git variables — `.agent/scripts/background_checks.sh:380`
- [x] (suggestion) The second snapshot after late describe/probes can still end up to about grace + 1 s past the deadline (bounded() floors at 1 s plus kill-after), contrary to "the run ends by its deadline"; reserve for it before the probes or state the bound — `.agent/scripts/background_checks.sh:580`
- [x] (suggestion) remove_switched_off deletes results.json in any store subdirectory not switched on, following a symlinked directory out of the store; skip symlinks (and non-root directories) — `.agent/scripts/background_checks.sh:898`
- [x] (suggestion) Finding validation accepts any evidence array (e.g. `[null, 42]`), though the contract says a list of `{repo, ref, note}`; validate each entry — `.agent/scripts/background_checks.sh:453` (deferred: owner, 2026-12-02: to part (b) of issue 644, the first check (validating evidence items with their first producer))
- [x] (suggestion) stop_leftover_sleeps kills every process of the user whose command line is `sleep <n>`, which can hit a parallel test run; track the fixture's own PID — `.agent/scripts/tests/test_background_checks.sh:1102`

## Implementation
**Status**: complete
**When**: 2026-12-02 12:49 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a030d122798f5b32e, resume 1 of 3)

**PR**: #647 at `f0bef91f`
**Addressed**: Local Review at `81fa7e91` (2026-12-02 12:33 -05:00)
**Commits**: `75a3737a`, `9608b9a3`, `4e7a40f3`, `988eebd7`, `f0bef91f`

### Actions
- [x] (must-fix) A check's leftover processes now get stopped after every run, not only after a signal. `run_bounded` stops what is left of the child's process group (TERM, then KILL after the grace) every time the child exits, before the backstop's second snapshot. `describe` now runs through `run_bounded` with its output written to a file, so a leftover that holds its stdout no longer holds up the run. `mark-wrong` already ran through `run_bounded`. Tests: `test_leftover_worker_stopped` (a check exits 0 and leaves a worker that writes to the repo 2 s later; the worker is gone and nothing was written) and `test_describe_leftover_does_not_hold_the_run`. Both failed on the old code ("nothing was written" was yes; the run took 23 s) and pass now. This commit also does issue 648's item "A check's descendants are stopped only after a signal" — `75a3737a`, `.agent/scripts/background_checks.sh:509`
- [x] (must-fix) Git's repository-selecting variables (the fixed list from `git rev-parse --local-env-vars`, plus that command's live output) are unset at the start of the script. That covers the runner's git calls, the adapter, the snapshots and every check. Checks deliberately do not inherit them, because a check gets its repos by path in `BG_REPOS`. The script header and the knowledge note say so. Test: `test_git_dir_from_the_caller_ignored` starts the runner with `GIT_DIR`, `GIT_WORK_TREE` and `GIT_INDEX_FILE` pointing at another repository. It checks that the check's write is still `failed: changed during check alpha` and that the check sees all three unset. Before the fix both assertions failed (`ran:`, and the three paths leaked into the check) — `9608b9a3`, `.agent/scripts/background_checks.sh:380`
- [x] (suggestion) I made the claim true rather than restating the bound. The time held back for the second snapshot is now its share plus the grace. `describe` and the model and card probes are bounded by that, as the check already was. `bounded()` no longer floors a step at 1 s: a step with less than a second left is not started. A describe or probe that is not started is `skipped: run time limit reached`, and since nothing of the check ran, no second snapshot is taken. If the second snapshot itself has no time it is `failed: ... was not taken`; this is only a guard. A worker left behind is stopped within the grace that its own KILL would have had, so it does not push past the bound. Test: `test_second_snapshot_kept_inside_the_deadline` has a 5 s snapshot that ignores TERM and a describe that ignores TERM, under a 40 s limit. On the old code the run took 46 s and ended `failed: the backstop's second snapshot did not finish (exit 124)`. Now it takes 32 s and ends `failed: describe failed (exit 137)` with the snapshot complete. A consequence: a check now also needs the grace kept back. I raised `test_run_limit_skips_later_checks` from 100 to 130 s and `test_run_limit_leading_zero` from 0108 to 0128, with their comments rewritten. The script header's Time limits paragraph, the knowledge note's skip reasons and docs/design.md's Background checks text were updated. design.md stays at 1447 lines, so no Change log count changed — `f0bef91f`, `.agent/scripts/background_checks.sh:580`
- [x] (suggestion) `remove_switched_off` now loops over `"$STORE"/*`, skips any symlink and removes `results.json` only in a real directory directly under the store. Test: `test_switched_off_skips_symlinks` (a symlinked directory pointing outside the store keeps its file; a real directory not switched on still loses its file). It failed on the old code (the file behind the symlink was deleted) — `4e7a40f3`, `.agent/scripts/background_checks.sh:898`
- [x] (suggestion) Evidence-entry validation — `.agent/scripts/background_checks.sh:453` (deferred: owner, 2026-12-02: to part (b) of issue 644, the first check; ticked in `75a3737a`)
- [x] (suggestion) `stop_leftover_sleeps` is replaced by `stop_leftover <pid file>`. The waiter fixture writes its child's pid to a file, and the helper kills only that pid, and only while it is still a `sleep`. It never matches by command line. I checked by hand that it reports 1 for a live sleep and 0 once it is gone. `test_interrupt_stops_the_run` passes with it. This commit also does issue 648's item on `stop_leftover_sleeps` — `988eebd7`, `.agent/scripts/tests/test_background_checks.sh:1102`

### Checks
- `bash .agent/scripts/tests/test_background_checks.sh`: `=== Results: 221 passed, 0 failed ===`. It is the only suite that `grep -lwF background_checks.sh` lists.
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 289 passed, 0 failed` (the knowledge text changed).
- `/home/roland/agent_workspace/.venv/bin/shellcheck -S warning` on `background_checks.sh` and `test_background_checks.sh`: clean.
- The full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-02 12:53 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a565794936a445a07, resume 1 of 3)
**Verdict**: approved

**PR**: #647 at `1e281522`
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1

Scope: the cold read's six findings and the fix diff de17d042..1e281522. Round 3 by the skill's count (PR-mode Local Reviews since the pull request's start: 33f184e9's, the cold read's, this one). Cross-model: skipped (round-3 convergence check, per handoff). Claude adversarial: not dispatched separately; the lead read the fix diff in full and the code around it.

All five addressed findings are in the code as the Implementation entry says; the evidence-validation one stays deferred to part (b). (1) `run_bounded`'s group stop after every run aims at `-$CHILD_PID`, the group `timeout` makes (setpgid unless --foreground). While any member lives, Linux does not reuse that number, so the kill can reach a stranger only if every member is gone and the pid wraps round to a new group leader in the microseconds between the reap and the kill. If `cd` or `exec timeout` fails, no such group exists and the kill gets ESRCH. It is never the runner's own group. `describe` writes to a file through run_bounded and is read back with `cat`; a describe cut by a signal is `skipped: run interrupted`. (2) The unset list holds only repository-selecting variables, plus `GIT_CONFIG_PARAMETERS`/`GIT_CONFIG_COUNT` (a caller's `-c` config), which nothing in the runner, the adapter or a check needs, since each reaches its repo by path. (3) The reserve arithmetic is traced below; `RB_MS` is now taken before the group-stop wait, so the reserve is not inflated by it. Every `bounded()` call site handles the new return 1. The script header, the knowledge note and docs/design.md match the code. design.md's "less than 60 seconds" is now after the kept-back time, as the knowledge note says. `bash .agent/scripts/tests/test_background_checks.sh`: 221 passed, 0 failed (run by the reviewer). shellcheck -S warning clean on both files.

### Findings
- [ ] (suggestion) Here the second snapshot can lose its share. A check exits during its grace after the deadline's TERM, before timeout's KILL, and leaves a worker that ignores TERM. The worker then gets a second grace in the leftover stop, so the check ends at DEADLINE - share, and `bounded()` gives the second snapshot share - GRACE < 1. The check is recorded `failed: the backstop's second snapshot was not taken`. The run still ends by its deadline and the status is failed either way, but the header and the Implementation's "stopped within the grace its own KILL would have had" overstate it. KILL the leftovers at once when the run was cut (rc 124/137 at its limit), or soften the wording — `.agent/scripts/background_checks.sh:578`

## Integrated Review
**Status**: complete
**When**: 2026-12-02 12:54 -05:00
**By**: claude-code (claude-opus-5-5)
**Dispatch**: resumed (agent a76ea506993b9f760, resume 2 of 3)
**Reviews-read**: none

**PR**: #647 at `8c51f1ff`
**Sources**: 2 (Local Review @ `1e281522` (covers 8c51f1ff via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

No pull-request reviews or conversation comments; no Copilot review requested. CI at 8c51f1ff: Validate Documentation passed; Lint (pre-commit), Validate Adapter Contract and both repos-manifest test jobs pending. The eleven suggestions of the previous Integrated Review were deferred by the owner (checkpoint 12:31) and are not re-raised. The cold read's six findings: five fixed in `75a3737a`, `9608b9a3`, `4e7a40f3`, `988eebd7`, `f0bef91f`, each with a test that fails on the old code (per the Implementation entry; the convergence review re-ran the suite, 221 passed, 0 failed), and evidence-item validation deferred by the owner to part (b). One open suggestion, checked against the code at the head (`run_bounded`'s leftover stop at lines 573-583 and the `rc=-1` branch at line 664): it is real and class C. Nothing is class A.

### Findings
- [x] (C, issue 648, Local Review @ `1e281522`) A check cut by the deadline that exits within its grace and leaves a worker ignoring TERM gives that worker a second grace in the leftover stop, so `bounded()` has under a second for the second snapshot and the check is recorded `failed: the backstop's second snapshot was not taken (run time limit reached)` in place of `failed: run time limit reached`. The status is `failed` either way, the run still ends by its deadline, and the check's findings were not going to be recorded; only the reason is less precise, and only for a deadline-cut check that leaves a TERM-ignoring process. Fix in issue 648: KILL the leftovers at once when the child was cut at its limit, or soften the header's "stopped within the grace its own KILL would have had" — `.agent/scripts/background_checks.sh:578` (deferred: owner, 2026-12-02: to follow-up issue 648)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:06 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner's answer: "Merge (Recommended)", to the question "Merge pull request 647, with F1 added to follow-up issue 648 and the F2 failure accepted as issue 637's?"

The dialog showed: F1, the one open suggestion of the Integrated Review (`background_checks.sh:578`, a check cut by the deadline that leaves a TERM-ignoring process is recorded with the reason "the backstop's second snapshot was not taken" instead of "run time limit reached"); F2, the full pass's failure, quoted below; F3, CI with two jobs passed and three still running, under this root's `ci_wait` of `never`. The cold read ran for this pull request (`cold_read=yes`).

Full pass: failed on 8c51f1ffe2e5997c91f11ba82490be1c92569f12, contains main 43054fe3e0b2867b9e04b8f169cfa633f02a20c9

`run_script_tests: 1 of 63 suites failed in 326s: test_review_viewer.sh`:

    FAIL: test_unsearchable_notes_folder_exits_1_one_line (test_review_viewer.CliTest.test_unsearchable_notes_folder_exits_1_one_line)
    AssertionError: 2 != 1 : review_viewer: cannot open a window (couldn't connect to display ":0"); review in chat instead (see --help)

Every other hook and the other 62 suites passed. This is the failure of issue 637 on this machine; the branch changes no review-viewer file. The head has only record commits since 8c51f1ff. F1 goes to follow-up issue 648, which already holds the eight deferred on 2026-12-02; two of those eight were done by the cold read's fix pass (75a3737a, 988eebd7).

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:12 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan must take in what part (a)'s reviews deferred to later parts, so it is no longer the plan that was reviewed)
**After**: plan
**Decision**: revise

Pull request 647 (part (a): the runner, the check contract and the results file) merged on 2026-12-02. The issue is open because parts (b), (c) and (d) remain. The owner asked to continue with this work: "can we continue on the one that setup us the daily tasks?" (2026-12-02). The plan was last reviewed at cea0246c and is unchanged, but it is revised before part (b) for these:

- Part (b), the done-and-never-closed check, is now given in full implementation detail, written against the runner and contract as merged (they changed during review: leftover processes are stopped after every run, time for the second snapshot is held back, the finding fields are validated).
- Deferred to part (b) by the owner on 2026-12-02: each `evidence` entry and `first_seen` are validated against the contract.
- Deferred to part (d) by the owner on 2026-12-02: the unit sets `KillMode=mixed` and a `TimeoutStopSec` that covers the runner's stop, and the snapshot retaken after a signal is capped.
- Part (c): the owner asked whether results "relevant to the context will be reported and considered as well" (2026-12-02). So besides listing the findings under Problems, the sit-rep notes on a path's next step when the nightly check judged that step's issue done or partly done.
- Known gap from part (a): for a `ros2_colcon` project the adapter's `repos` answer lists the package repos only; part (b) says what the check does about a repository at the project's root.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 13:16 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `9f1c3e9d`

Revision of the plan after part (a) merged (pull request 647): part (a) marked delivered, part (b), the done-and-never-closed check, given in full against the merged runner (Python standard-library library behind a bash shim that reuses the tracked helpers; GitHub issues reader through `gh` with the reason `_issue_helpers.sh` is not used; roadmap reader; git-only evidence at the default ref; read-only wrapper; model loop with bounds; verified citations; state with safe mark-wrong; `evidence` and `first_seen` validation), parts (c) and (d) in outline. Follow-up issue 648 is not taken in.

## Plan Review
**Status**: complete
**When**: 2026-12-02 13:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #644 — Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first
**Plan**: `.agent/work-plans/issue-644/plan.md` at `9f1c3e9d`
**Branch**: `feature/issue-644`

Reviewed part (b) against the merged runner (`.agent/scripts/background_checks.sh`: header, `output_problem`, `check_body`, `write_repos`), `.agent/knowledge/background_checks.md`, and the reused helpers. Checked and true: `issue_list_open` returns git-bug short ids and titles only and serves the repo whose checkout holds the store; `sitrep_root.sh --dir` prints `roadmap_default=` and `pr_source=`; `sitrep_carried.sh --repo --roadmap --root --ref` exists and prints `stale_row=`, `part_merged_issue=` and `carried=ok|incomplete|unknown|skipped`; `roadmap_issue_rows` gives empty `<issues>` for a row with no bare #N; `resolve_default_branch` gives the local branch, else `origin/<b>`; the ros2_colcon `adapter_repos` lists only `<layer>/src/*` repos, so a repo at the root is indeed omitted (the plan's open question, first half, is answered yes); `.agent/scripts/tests/run_script_tests.sh` runs only `test_*.sh`.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One check plus its runner validation; the split point is named |
| Issue alignment | Needs work | Serves: Goals "Quality of the work", "Trust, control and information", "Flexibility"; `docs/design.md#background-checks` (goals and anchor exist). Excluding part-merged issues departs from "each open issue" (F2) |
| File targeting | Needs work | Runner must pass the check its effective time limit (F3); the unit-test `.py` needs a `.sh` runner (F4) |
| Consequences | Good | Settings, knowledge note, design, hook-scope table covered |
| Principle alignment | Needs work | "Enforce what matters": the wrapper's deny-list misses option injection (F1) |
| ADR compliance | Good | 0009, 0010, 0011, 0016, 0017 addressed; the 0010 reasoning checks out |
| ROS conventions | N/A | Workspace plan |

### Findings

1. **[Principle alignment] must-fix** — The wrapper refuses `-c`, `--output*`, `--ext-diff`, `--textconv`, `--exec-path`, `..` and absolute paths, but says nothing about model-supplied values that start with `-`. Item text is untrusted (anyone can file an issue) and steers the model, whose search pattern, ref or path then lands in git's argv: `git grep -O<cmd>` / `--open-files-in-pager=<cmd>` runs a command (per git's documentation; not tried here, the sandbox test was denied), `--no-index` and `git blame --contents <file>` read outside the repos. State that model values always follow `-e` / `--end-of-options` / `--`, that a value starting with `-` is refused, and that refs are checked (`rev-parse --verify --end-of-options <ref>^{commit}`); add `-O`, `--open-files-in-pager`, `--no-index`, `--contents` to the refusal tests.
2. **[Issue alignment] must-fix** — "An issue listed as `part_merged_issue` ... a script settles them": the script settles only that something merged for it, not whether it is done. The most common done-and-never-closed case is an issue delivered by "Part of #N" pull requests and left open; leaving all of them out means the check never judges it, against the issue's "for each open issue". Either let the model judge them (with the part-merged pull requests and the "what is left" text in its prompt) or put the exclusion to the owner as a stated gap.
3. **[File targeting] must-fix** — The runner gives the check no effective time limit (`$eff` in `check_body` is not exported) and reads findings only on exit 0; a check cut by the deadline or its timeout is `failed` and its findings are dropped for the night. "Stops starting items 300 s before its own timeout" uses the declared 3000, not the runner's cut, and no per-request HTTP timeout is set, so one hung `/api/chat` loses the night's findings. Export the effective limit (or deadline epoch) from the runner (files table, header, knowledge note, a test), give each request a timeout, and size the margin to the worst-case item (180 s loop plus two verdict requests).
4. **[File targeting] must-fix** — `run_script_tests.sh` runs only `test_*.sh`, so `test_done_not_closed.py` would never run in the hook or CI. Add a `.sh` that execs `python3 -m unittest` (as `test_review_viewer.sh` does), or have `test_done_not_closed.sh` run it, and list it.
5. **[Issue alignment] suggestion** — The quoted finished test `^[\W_]*(done|declined|subsumed)` lacks the sit-rep's `(?![^\W_])` (`sitrep_carried.sh:282`); as written, `doneness` is finished. Copy that line.
6. **[Consequences] suggestion** — jq `strptime("%Y-%m-%d")` accepts `2026-02-31` and `2026-2-3` (tried, jq 1.8.1). Use the round trip `strptime|mktime|strftime("%Y-%m-%d") == .` and add `2026-02-31` to the bad cases.
7. **[Principle alignment] suggestion** — pylint does apply to `test_done_not_closed.py` and `fake_chat_server.py` (its `files:` is `^\.agent/(scripts|project_types)/.*\.py$`); the plan says it applies to none of the new files.
8. **[Principle alignment] suggestion** — 30 tool results of 5000 characters (about 37k tokens) exceed `num_ctx` 32768; Ollama then cuts the prompt silently. Add a per-item total-characters budget, and treat a response whose `prompt_eval_count` reaches `num_ctx` as unjudged.
9. **[Issue alignment] suggestion** — For a many-repo project the reader lists the open issues of every package repo's slug, including upstream third-party repositories, which would fill the 60-item cap with issues the owner does not own. Say which slugs count (e.g. those whose owner matches `pr_source`'s, or a setting) and put it to the owner.
10. **[Issue alignment] suggestion** — The fingerprint includes comments, so any new comment (review-loop and bot comments are common on workspace issues) re-judges an item and can re-show a finding the owner marked wrong, against "an answer the owner rejected stays rejected". Consider title and body only, or a choice the owner makes.
11. **[File targeting] suggestion** — Add `_root` only when the root is the top of its own repository (`sitrep_root.sh`'s `own_repo=yes`), not merely inside one; and say in the knowledge note that `_root` is outside the runner's backstop (the runner snapshots `BG_REPOS` only).
12. **[Issue alignment] suggestion** — A row whose Issue cell holds only `owner/repo#N` (e.g. `docs/roadmap.md` line 302) has empty `<issues>` and would become a roadmap item; decide whether such rows are items.
13. **[Principle alignment] suggestion** — `gh pr list|view|diff` are allowed though evidence is git-only (drop them: only what's needed); "every process the check starts goes through the wrapper" excludes the shim's helper calls (`sitrep_carried.sh`, `sitrep_root.sh`, `resolve_default_branch`), so scope the claim. `carried=incomplete` is not handled; say it is treated as ok for what was listed.

### Summary

The part (b) plan is detailed and its claims about the helpers and the runner hold, but the wrapper as specified is open to option injection from untrusted item text, the part-merged exclusion drops the check's main case, a runner cut loses the night's findings, and the unit tests would not run. Fix these four in the plan; the rest an implementer can settle.

### Recommended Actions

- [ ] Wrapper: argument-placement rule for model values, leading-dash refusal, ref verification, the extra refusal tests (F1)
- [ ] Judge part-merged issues, or record their exclusion as an owner-approved gap (F2)
- [ ] Runner exports the effective limit; per-request timeout; margin sized to the worst-case item (F3)
- [ ] A `.sh` that runs `test_done_not_closed.py` (F4)
- [ ] Settle F5 to F13 in the plan or while implementing

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:20 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review is needs-work with four must-fix items; none changes what the owner asked for)
**After**: plan
**Decision**: revise

The Plan Review at 9f1c3e9d left four must-fix items and nine suggestions for part (b). The plan is revised for all of them as the review words them, with these choices where the review left one open:

### Decisions made (owner may veto)
- Open issues that already have a part merged are judged by the model like any other open issue; they are not skipped. The owner asked for "each open issue", and an issue delivered in parts and never closed is the main case — undoing it: skip them again with one condition.
- For a root of many repos, issues are read only from the repos the signed-in account can push to, so a third-party upstream repo's issues do not fill the night; the model may still search every repo of the root for evidence (owner, 2026-12-02) — undoing it: change one filter, or add a setting that names the repos.
- A finding the owner marked wrong stays wrong until the item is closed or its title or body changes. Comments are shown to the model but are not part of the fingerprint, so a bot's or the review loop's comment does not bring a rejected finding back — undoing it: put comments back into the fingerprint.
- A roadmap row whose issue cell names an issue of another repository is not sent to the model unless that repository is one of the root's — undoing it: one condition.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 13:23 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `8a760fb8`

Part (b) revised for the thirteen plan-review findings and the checkpoint's four decisions: wrapper against option injection with the threat stated, part-merged issues judged, `BG_DEADLINE` exported by the runner with request timeouts and an early stop that keeps the night's findings, a `.sh` that runs the Python tests, and the suggestion fixes (finished test, date round trip, pylint scope, context budget, push-access slugs, comments outside the fingerprint, `_root` only with `own_repo=yes`, cross-repo roadmap rows, no `gh` in the wrapper). Parts (c) and (d) unchanged.

## Plan Review
**Status**: complete
**When**: 2026-12-02 13:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #644 — Nightly background checks with a local model: one runner, a check contract, and the done-and-never-closed check first
**Plan**: `.agent/work-plans/issue-644/plan.md` at `8a760fb8`
**Branch**: `feature/issue-644`

Second review of part (b), after the revision for the Plan Review at `9f1c3e9d` and the Checkpoint's four decisions. The four earlier must-fix items are resolved in the plan text and agree with the code: F1, the wrapper's placement rules, leading-dash refusal, ref verification and the extra refusal tests (plan lines 72-75, 115); F2, part-merged issues judged with a hint (line 58); F3, `BG_DEADLINE` from `check_body` (where `eff` is computed, `background_checks.sh:739-749`), a 120 s request timeout and the 600 s stop (lines 83, 97, 109); F4, `test_done_not_closed_unit.sh` (line 116; `test_review_viewer.sh` exists as the model). Suggestions 5 to 13 are taken in; the `FINISHED` line quoted matches `sitrep_carried.sh:282`, `own_repo=` exists in `sitrep_root.sh`, and `ROOT_READERS` is in `test_script_tests_hook_scope.sh`. Local git is 2.53, so `--end-of-options` is available to every allowed subcommand.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One check, its readers, two runner changes; split point named |
| Issue alignment | Good | Serves: Goals "Quality of the work", "Trust, control and information", "Flexibility"; `docs/design.md#background-checks`. Part-merged issues now judged; owner vetoes listed |
| File targeting | Good | Runner, settings, tests, hook-scope, knowledge note, design all listed |
| Consequences | Good | `BG_DEADLINE` and field-rule consequences each have a row |
| Principle alignment | Needs work | "Know whether it works": the time rule's worst case omits tool time, so one hostile item can lose every night (F1) |
| ADR compliance | Good | 0009, 0010, 0011, 0016, 0017 as before |
| ROS conventions | N/A | Workspace plan |

### Findings

1. **[Principle alignment] must-fix** — The worst-case item (540 s) counts the 180 s loop bound "tested between requests" plus three model requests, but not tool execution: a round may hold up to 30 tool calls of up to 60 s each, and the citation check runs one `exists` per `cited` entry (unbounded) at 60 s each. Issue text can steer the model to slow searches (a backtracking `git grep -e` pattern such as `\(a*\)*\1`, or wide searches across a many-repo root), so one item can run about 30 minutes, past the 600 s margin; the runner cuts the check, the night's findings are dropped, and because the item stays unjudged and oldest-judged it goes first and does the same every night. Test the item's wall bound before each tool call, cap each git call's timeout at the item's remaining time, bound the number of citations checked, recompute the worst case, and add a test with a slow tool.
2. **[Principle alignment] suggestion** — `rev-parse --verify <value>^{commit}` accepts any commit the repo can name: `refs/stash` and `stash@{n}`, reflog entries, other local branches, `:/<text>` (searched across all refs), and replaced objects via `refs/replace`. Reads stay inside the repo, but uncommitted stashed work can reach the model and the finding's summary. Pass the sha `rev-parse` prints, not the model's string, require it reachable from the default ref (as the citation check already does), and set `GIT_NO_REPLACE_OBJECTS=1`.
3. **[Principle alignment] suggestion** — Global and system config are switched off, but each repo's own `.git/config` is still read, and the blanket `-c` refusal stops the wrapper adding its own overrides. A tracked `.gitattributes` cannot start a command alone (drivers come only from config), so this is defence in depth: put `--no-ext-diff --no-textconv` in the fixed argv of `show`, `log -p`, `diff` and `blame`; set `core.fsmonitor=false`, `diff.external=` and `core.pager=cat` through `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_n`/`GIT_CONFIG_VALUE_n` (added to the allowed environment names); and set `GIT_LITERAL_PATHSPECS=1` so a path after `--` cannot use pathspec magic (`:(attr:...)`, `:(top)`, `:/`).
4. **[File targeting] suggestion** — The placement rules do not fit two of the planned commands: `read_file` is `git show <ref>:<path>`, where the path sits inside the object name and not after `--`, and a change search in `git log` takes its pattern as `--grep=<p>` (or `-G`), not `-e`. Say how these are built (the verified sha plus a lexically checked path; the pattern attached to `--grep=`), and that options always come before `--end-of-options <ref>` (the plan's `git log <ref> --first-parent` order would not work after it).
5. **[File targeting] suggestion** — The path rule resolves against the checkout's filesystem, but reads are at the default ref: a file at the ref but absent from the checked-out branch is refused, and the symlink test checks the wrong tree. Make the check lexical (relative, no `..`, no leading `/` or `:`); a tree read never follows a symlink, it prints the link's target text.

### Summary

The revision resolves all four earlier must-fix items and the nine suggestions, and its claims about the runner and helpers hold. One new problem: the time rule added for the earlier F3 leaves tool execution out of the worst case, so a single hostile or slow item can make the runner cut the check every night. The wrapper's rules close the option-injection threat; the remaining wrapper points are hardening an implementer can settle.

### Recommended Actions

- [ ] Count tool and citation time inside the per-item bound, recompute the worst case, test with a slow tool (F1)
- [ ] Settle F2 to F5 in the plan or while implementing

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:29 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

The owner's answer: "Build with F1-F5 as directions (Recommended)". The option read: "The implementer gets all five as requirements, each with a test, and the code review checks them."

The Plan Review at 8a760fb8 is needs-work with one must-fix and four suggestions; the owner was shown them and chose to build without a third plan revision. They are requirements of the implement pass for part (b), not suggestions:

- F1 (must-fix): the per-item time limit is checked before each tool call; each git call is capped at the item's remaining time; the number of citations verified is limited; the worst case per item is recomputed and the margin before the deadline follows from it; a test uses a slow tool.
- F2: a ref from the model is resolved once and the resolved sha is what is used; it must be reachable from the repo's default ref; `GIT_NO_REPLACE_OBJECTS=1`.
- F3: `--no-ext-diff --no-textconv` in the fixed arguments; `core.fsmonitor=false`, `diff.external=` and `core.pager=cat` through `GIT_CONFIG_COUNT`/`KEY`/`VALUE`; `GIT_LITERAL_PATHSPECS=1`.
- F4: each git command's construction is written down and tested: `git show <sha>:<path>`, `git log --grep=<p>`, and options before `--end-of-options <ref>`.
- F5: the path check is textual (no resolving against the checked-out files); a read from a git tree does not follow a symlink.

## Implementation
**Status**: complete
**When**: 2026-12-02 13:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-644 at `5fbccbfd`

Part (b): the done-and-never-closed check, its readers, state, mark-wrong, the measure, and the two runner changes. Parts (c) and (d) not built.

- `354c7974` runner: `output_problem` requires each `evidence` entry to be an object of string `repo`, `ref`, `note`, and `first_seen` a real `YYYY-MM-DD` date (strptime, mktime, strftime round trip), the field named; `check_body` exports `BG_DEADLINE`; header, knowledge contract table, design `Now` text; tests for each bad case and both deadline cases.
- `48e61c4d` `.agent/background_checks/done_not_closed` (shim on the tracked helpers) and `done_not_closed_lib/` (`main`, `items`, `evidence`, `readonly_exec`, `tools`, `model`, `judge`, `state`); setting `background_max_items` in `_settings.sh` and `settings.local.example`.
- `16514f33`, `5fbccbfd` `test_done_not_closed.py` (61 tests, through `test_done_not_closed_unit.sh`), `test_done_not_closed.sh` (real runner and shim), `fixtures/background_checks/fake_chat_server.py`, `ROOT_READERS` entries.
- `c5c4aa2f` knowledge note section on the check; design: first-check item moved to `Now`, Change log row (file 1456 lines).

F1 to F5 (owner's checkpoint), each with a test in `test_done_not_closed.py`:
- F1: the item wall (180 s) is tested before every request and every tool call; each git call is capped at the item's time left (`GitEvidence.deadline`); at most 5 citations checked within 30 s. Worst item, in `judge.py`: 20 (prompt counts) + 180 + 120 + 2 x 120 + 30 = 590 s; margin 620 s before `BG_DEADLINE`. Tests `test_slow_tool_ends_in_time` (a git that sleeps 60 s on grep: the item ends at its wall, the run exits 0 with the other item's finding), `test_time_bound`, `test_at_most_max_cites_checked`, `test_worst_case_numbers`, `test_deadline_near_keeps_findings`.
- F2: a model ref is resolved once (`rev-parse --verify --end-of-options <v>^{commit}`), must be reachable from the default ref (`rev-list --max-count=1 <sha> ^<default>`), and only the sha is used after; `GIT_NO_REPLACE_OBJECTS=1`. Tests `test_ref_resolved_once_and_reachable_only` (other branch, stash, `refs/stash`, reflog refused; later argv holds the sha, not the text), `test_replace_objects_ignored`.
- F3: `--no-ext-diff --no-textconv` in `show`, `log`, `grep` (`blame` has `--no-textconv`); `core.fsmonitor=false`, `diff.external=`, `core.pager=cat` via `GIT_CONFIG_COUNT/KEY/VALUE`; `GIT_LITERAL_PATHSPECS=1`. Tests `test_repo_config_cannot_run_a_command` (repo config with diff.external, a textconv driver, fsmonitor and pager each set to touch a marker: never touched), `test_literal_pathspecs`.
- F4: every command form written down in `readonly_exec.py`'s header and built by one builder each. Test `test_argv_forms` (`git show <sha>:<path>`, `git log --grep=<p>` with no `-e`, options before `--end-of-options <ref>`, each form run against the fixture).
- F5: `check_path` is textual (relative, no `..`, no leading `/`, `:` or `-`); reads are `git show <sha>:<path>`. Tests `test_path_check_is_textual` (a file only at the default ref reads), `test_symlink_read_from_tree` (prints the link target).

Suites run (each on its own):
- `test_background_checks.sh`: `=== Results: 233 passed, 0 failed ===`
- `test_done_not_closed_unit.sh`: `Ran 61 tests in 8.594s` `OK`
- `test_done_not_closed.sh`: `=== Results: 36 passed, 0 failed ===`
- `test_script_tests_hook_scope.sh`: `test_script_tests_hook_scope: 426 passed, 0 failed`
- `test_skill_paths.sh`: `test_skill_paths: 289 passed, 0 failed`
- `test_sitrep_checks.sh` (names `_settings.sh`): `test_sitrep_checks: 305 passed, 0 failed`
- `test_capture.sh` (names `settings.local.example`): `test_capture: 41 passed, 0 failed`
black, flake8 and pylint pass on the new Python files (pre-commit `--files`); shellcheck on the shim and suites. The full pre-commit pass is left to the host.

Departures from the plan:
- Margin 620 s, not 600: recomputed for F1 with the prompt's change counts (20 s) and the citation budget (30 s).
- The shim runs `python3 -I -B`: the plan's `env PYTHONDONTWRITEBYTECODE=1 python3 -I` writes bytecode, since `-I` ignores `PYTHON*` variables (the chain test caught it); `main.py` also sets `sys.dont_write_bytecode`.
- Order is never-tried first, then longest since tried (not since judged), so an item left unjudged (malformed, transport) does not take the head of every night.
- `slugs.tsv` keeps every slug with `ok`, `denied` or `unchecked`; only `ok` is read.
- A symlink is never refused by resolving on disk (F5 replaces that rule): a tree read prints its target.
- `git blame` takes the resolved sha bare before `--` (it reads the argument after `--end-of-options` as a revision even past `--`); only fixed values reach it.
- A row whose Issue cell names any issue is never a roadmap item (same outcome as the plan's rule: its issue is read when open and the root's).
- A standing finding whose item was edited is not shown until judged on the new text.

Gaps: not run against a real model or server (the owner's to switch on); no `--dry-run` run separately (the chain suite drives the real runner); the library files map to every suite in `suites_for_files.sh` (no code names them); `context_full` uses `prompt_eval_count >= num_ctx` as the plan says, untested against a real server's truncation; no `script_reference.md` row, as no script was added under `.agent/scripts/` other than tests.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 14:04 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-644 at `fef7ee78`
**Base**: origin/main
**Depth**: Deep (reason: security-relevant: a read-only exec wrapper driven by untrusted issue text and model output; 4309 added lines in 20 files)
**Must-fix**: 4 | **Suggestions**: 9
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

Part (b) only; parts (c) and (d) absent by plan. F1 to F5 from the owner's checkpoint are each in the code with a test. The adversarial pass reproduced findings 1 to 4 against scratch repos; the wrapper held against option injection, pathspec magic, symlinks, revision syntax, inherited GIT_* variables and repo-config diff/textconv/filter/fsmonitor/pager drivers. Cross-model: gemini failed twice (empty response, a tool auto-denied in headless mode); codex failed (usage limit). Tests: test_done_not_closed_unit.sh (61 OK), test_done_not_closed.sh (36/0), test_script_tests_hook_scope.sh (434/0), test_background_checks.sh 232/1 then 233/0 on rerun (the failing test, "the deadline falls inside a check", is not touched by this branch and is timing-sensitive under load). Pre-commit lint hooks clean on the changed files.

### Findings
- [x] (must-fix) Repo config `log.showSignature=true` makes the wrapper's git log/show run gpg.program (or ssh-keygen), which writes temp files and may reach a keyserver; add `--no-show-signature` to log/show argv and `log.showSignature=false` to _CONFIG — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:96`
- [x] (must-fix) In a partial (blobless) clone, read_file/search_files lazy-fetch from the promisor remote (network plus a pack written; an `ext::` remote runs a command); set `GIT_NO_LAZY_FETCH=1` in env() and `protocol.allow=never` in _CONFIG, and say in the note that such a repo's searches come back short — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:129`
- [x] (must-fix) Unexpected shapes in model output raise uncaught exceptions that end the run before _finish (non-string tool name: unhashable in `name not in NAMES`; `start` of Infinity: OverflowError; verdict content neither str nor dict: TypeError; non-numeric prompt_eval_count); the item is never recorded and goes first every night; check types and catch per item as item_errors with the try recorded — `.agent/background_checks/done_not_closed_lib/tools.py:82`, `tools.py:112`, `judge.py:132`, `judge.py:181`
- [x] (must-fix) Output cut at 200 KB is mishandled: the killed git's rc -9 makes a broad but valid search_files fail ("the search failed ... no message"), and read_file past the cut returns empty text with a wrong line count; treat `res.cut` as partial with a marker — `.agent/background_checks/done_not_closed_lib/evidence.py:129`, `evidence.py:204`
- [x] (suggestion) The citation check is weak: `HEAD`, any old commit, README.md or a `.agent/work-plans/` file verifies; accept only shas or paths seen in this item's tool results, commits after `since`, and not under IGNORED_PREFIXES — `.agent/background_checks/done_not_closed_lib/evidence.py:215`
- [x] (suggestion) context_full relies on `prompt_eval_count >= num_ctx`, but Ollama drops old messages or truncates and reports only newly evaluated (uncached) tokens, so an overflow that drops the item text may go undetected; bound the prompt size client-side as well — `.agent/background_checks/done_not_closed_lib/judge.py:181`
- [x] (suggestion) Model `note` and `summary` pass control characters and newlines into findings.jsonl; strip C0/C1 here before part (c) renders them — `.agent/background_checks/done_not_closed_lib/main.py:314`
- [x] (suggestion) check_argv's refusal list ignores git's long-option abbreviations (`--open-files=`, `--outp=`, `--ext-d`); no builder places a model value there, so it is defence in depth only; also drop the unused `diff`, `ls-tree`, `for-each-ref` from ALLOWED_SUBCOMMANDS — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:75`
- [x] (suggestion) `GIT_CONFIG_GLOBAL=/dev/null` drops the owner's safe.directory entries, so a repo owned by another user shows only "default ref does not resolve"; pass safe.directory for the allowed repos through GIT_CONFIG_COUNT — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:134`
- [x] (suggestion) gh issue list (60 s per slug, 1000 issues with comments), blame and newest_time run before the first MARGIN test and are not counted against BG_DEADLINE; a large repo's list may also time out every night — `.agent/background_checks/done_not_closed_lib/main.py:156`
- [x] (suggestion) A saved log_offset past the end of a truncated or replaced marked_wrong.log means new marks are never applied; reset when it exceeds the file size — `.agent/background_checks/done_not_closed_lib/state.py:84`
- [x] (suggestion) A bad port in BG_MODEL_URL raises ValueError from `parsed.port` (a traceback, not a TransportError) — `.agent/background_checks/done_not_closed_lib/model.py:45`
- [x] (suggestion) "the deadline falls inside a check" in test_background_checks.sh failed once under load (long: skipped instead of failed) and passed on rerun; not this branch's test, worth a follow-up for flakiness — `.agent/scripts/tests/test_background_checks.sh:419`

## Implementation
**Status**: complete
**When**: 2026-12-02 14:29 -05:00
**By**: claude-code (claude-opus-5-5)

**Branch**: feature/issue-644 at `d1f85d3a`
**Addressed**: Local Review (Pre-Push) at `fef7ee78` (2026-12-02 14:04 -05:00)
**Commits**: 6450e3ae 79dbde29 46e20048 8d2ccac8 52c58964 689b73eb c6302eee 29418e89 68f345ad e6a874f2 bb7281f3 be65b114 d1f85d3a

### Actions
- [x] (must-fix) log.showSignature runs gpg.program: `--no-show-signature` on log and show, `log.showSignature=false` forced; git runs as `git --no-pager`; `diff.submodule=short`, `submodule.recurse=false` forced; blame takes `--no-ignore-revs-file`; the module header lists every repo-config key the allowed subcommands read that can start a program, write a file or reach the network, and how each is neutralised ([T] marks those a test exercises). Test `test_signature_check_runs_nothing` (failed before: the fake gpg ran), `test_repo_config_cannot_run_a_command` extended (pager.<cmd>, diff.<driver>.command, blame.ignoreRevsFile) — `readonly_exec.py` (6450e3ae)
- [x] (must-fix) Partial clones fetch on a read: `GIT_NO_LAZY_FETCH=1` and `protocol.allow=never`, tested on a blobless clone of a local fixture repo; a partial clone is detected (a promisor pack), a search that could not read every file says "may be short", a failed read or diff names the partial clone, the prompt marks the repo, `counts.json` holds `partial_repos` and `short_answers`. Tests `test_partial_clone_never_fetches` (failed before: the ext:: remote's command ran, and a file:// remote wrote a pack) and `test_partial_clone_answers_say_short` — `readonly_exec.py`, `evidence.py`, `main.py` (6450e3ae)
- [x] (must-fix) Unexpected shapes: a non-string tool name, a start of Infinity/NaN, verdict content neither text nor object, a non-numeric prompt_eval_count are handled at their source; anything else an item raises is caught per item (Exception only), counted in item_errors, recorded with its reason and try time. Tests `test_odd_shapes_never_raise`, `test_item_error_recorded_and_run_goes_on` (both failed before: TypeError, RuntimeError ended the run) — `tools.py`, `judge.py`, `main.py`, `state.py` (79dbde29)
- [x] (must-fix) Output cut at 200 KB: a cut search shows the whole lines before the cut with a marker; a cut file read says which lines could be read and claims no line count; cut change text and diffs end with a marker; trimmed tool results end with a cut marker. Test `test_output_cut_is_a_partial_answer` (failed before: "the search failed in beta: no message") — `evidence.py`, `judge.py` (46e20048)
- [x] (suggestion) Citation check: a commit is an id (hex, 7+), reachable from the default ref and committed after the item; a file exists at the default ref, is not under `.agent/work-plans/`, and was last changed after the item; no item date verifies nothing; MAX_CITES and CITE_BUDGET kept; rule stated in the knowledge note. Test `test_citation_is_evidence_since_the_item` (HEAD, main, an old commit, README, frob.txt, a work-plan file all refused; failed before on the new signature) — `evidence.py`, `judge.py`, `readonly_exec.py` (8d2ccac8)
- [x] (suggestion) Client-side prompt size bound (PROMPT_CHARS, 3 characters a token) backing prompt_eval_count. Test `test_prompt_size_bounded_before_sending` (failed before: no bound) — `judge.py` (52c58964)
- [x] (suggestion) Control characters and line separators made spaces in summary, notes and title. Test `test_control_characters_stripped` (failed before) — `judge.py`, `main.py` (689b73eb)
- [x] (suggestion) Abbreviated long options of refused ones and -O bundles refused; diff, ls-tree, for-each-ref dropped from ALLOWED_SUBCOMMANDS. `test_refusals` extended (failed before on `--open-files=`) — `readonly_exec.py` (c6302eee)
- [x] (suggestion) safe.directory: isolation kept; a dropped repo is counted (`repos_not_searched`), named with git's reason on stderr, and the skip reason is `no repo searchable (<repo>: owned by another user ...)`. Test `test_repo_owned_by_another_user` (stub git; failed before) — `main.py` (29418e89)
- [x] (suggestion) Listing calls bounded by BG_DEADLINE less the write slack: blame and newest-change lookups, and each gh issue list (LIST_TIMEOUT 180 s, cut to the time left, not started with none). Test `test_listing_bounded_by_the_deadline` (failed before: took 180 s) — `items.py`, `main.py` (68f345ad)
- [x] (suggestion) marked_wrong.log offset validated (in range, hash of the bytes before it); a truncated or replaced log is read from the start, skipping lines older than the last applied, and a repeat mark is not counted twice. Test `test_mark_log_truncated_or_replaced` (failed before) — `state.py` (e6a874f2)
- [x] (suggestion) A bad port in BG_MODEL_URL is a TransportError naming the URL. Test `test_bad_url_is_a_transport_error` (failed before: ValueError) — `model.py` (bb7281f3)
- [x] (suggestion) Flaky runner test: the run limit was 6 s, so the time before the check started could leave it under its 1 s floor under load (skipped, not cut); now 15 s, with the run still required to end within 3 s of the limit. Not reproduced as a failure here; one full suite run passed — `test_background_checks.sh` (be65b114)

### Checks
- `bash .agent/scripts/tests/test_done_not_closed_unit.sh`: Ran 79 tests, OK
- `bash .agent/scripts/tests/test_done_not_closed.sh`: Results: 36 passed, 0 failed
- `bash .agent/scripts/tests/test_background_checks.sh`: Results: 233 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_paths.sh`: 289 passed, 0 failed
- shellcheck -S warning on `test_background_checks.sh`: clean; black, flake8 and pylint ran as commit hooks
- The full pre-commit pass is left to the host. docs/design.md is unchanged (its bullet stays true).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 14:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-644 at `7e1640a8`
**Base**: origin/main
**Depth**: Deep (reason: security-relevant: a read-only exec wrapper driven by untrusted issue text, model output and repo config; 5671 added lines in 22 files)
**Must-fix**: 2 | **Suggestions**: 9
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 4), not rising — fix and ship rather than another full round

Round-1 must-fixes: all four fixed, and each test fails without its fix (checked in a scratch worktree: removing --no-show-signature and log.showSignature fails test_signature_check_runs_nothing; removing GIT_NO_LAZY_FETCH and protocol.allow fails test_partial_clone_never_fetches; reverting 79dbde29 fails test_odd_shapes_never_raise and test_item_error_recorded_and_run_goes_on; reverting 46e20048 fails test_output_cut_is_a_partial_answer). Merge 7e1640a8: the design.md Change log keeps main's three #550 rows, then this branch's two, then the new merge row; its count 1475 matches the file. The adversarial pass, on git 2.53, found that an include.path file cannot re-enable any forced key (the GIT_CONFIG_COUNT values are command scope and win), and that nothing ran and nothing was written through any tool, .git/index included. The remaining work is two mechanical fixes; the suggestions are edge cases or a hostile config changing the output's shape. Cross-model: codex ran (8 findings, judged below: 1 must-fix kept, the rest suggestions or dropped); gemini failed (empty response, a Bash tool auto-denied in headless mode). Tests: test_done_not_closed_unit.sh (79 OK), test_done_not_closed.sh (36/0), test_background_checks.sh (233/0); pre-commit clean on the changed files.

### Findings
- [x] (must-fix) show_diff of a merge commit (every PR merge on the first-parent line) uses the combined diff, which is empty for a clean merge, so the model is told "no changes in <sha>" (checked: ccd6c96a gives 0 bytes); add --diff-merges=first-parent to argv_show_diff (and argv_show_commit for consistency) with a test on a merge fixture — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:509`
- [x] (must-fix) On git < 2.44 (Ubuntu 24.04 ships 2.43) GIT_NO_LAZY_FETCH does nothing, and a repo-local protocol.ext.allow=always overrides the forced protocol.allow=never, so a config with extensions.partialClone and an ext:: promisor remote runs a command when a model ref or cited commit is a missing 40-hex id (reproduced by removing GIT_NO_LAZY_FETCH); set GIT_ALLOW_PROTOCOL=none in env(), correct the header, and test with the variable removed — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:229`
- [x] (suggestion) color.ui=always / color.grep in repo config puts ANSI codes in results and defeats the `<sha>:` strip and the .agent/work-plans/ filter on grep output; pass --no-color to log, show and grep — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:174`
- [x] (suggestion) A non-ASCII path under .agent/work-plans/ comes out of git grep quoted and passes the IGNORED_PREFIXES filter (citations still refused); force core.quotePath=false or unquote — `.agent/background_checks/done_not_closed_lib/evidence.py:245`
- [x] (suggestion) The citation rule accepts any recent reachable commit or recently changed file, whether or not the item's tool results showed it (codex); the note's "evidence that the work was done" overstates it; either require a citation seen in this item's tool results or say "evidence of a change since the item" — `.agent/background_checks/done_not_closed_lib/judge.py:300`
- [x] (suggestion) A mark-wrong written during a run that re-judges an edited item is applied by the final apply_marks to the new fingerprint, hiding a verdict the owner never saw (codex); log the fingerprint with the mark — `.agent/background_checks/done_not_closed_lib/state.py:128`
- [x] (suggestion) Roadmap ids can collide: two notes "X" plus a note titled "X~2" share the id "x~2" (codex) — `.agent/background_checks/done_not_closed_lib/items.py:209`
- [x] (suggestion) The shim's roadmap read (git ls-tree / cat-file) runs outside the wrapper's environment, so in a partial clone it may lazy-fetch from the root's own remote (codex); run it with GIT_NO_LAZY_FETCH and GIT_ALLOW_PROTOCOL=none — `.agent/background_checks/done_not_closed:113`
- [x] (suggestion) git and gh children run in their own session (start_new_session), so if the runner kills the check's group they outlive it until done (codex) — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:353` (deferred: left for a follow-up; no nightly run is likely to meet it. They escape because _spawn starts each git and gh child with start_new_session (its own group, so a call's timeout kills the whole call), which the runner's kill of the check's group does not reach; they are reads and end on their own)
- [x] (suggestion) A standing finding is never re-checked when its cited commit or file later disappears or is reverted (codex) — `.agent/background_checks/done_not_closed_lib/state.py:143` (deferred: left for a follow-up; no nightly run is likely to meet it)
- [x] (suggestion) A failed git grep in one repo (EvidenceError) drops the matches already collected from the other repos in the same search_files call — `.agent/background_checks/done_not_closed_lib/evidence.py:165`

## Implementation
**Status**: complete
**When**: 2026-12-02 15:01 -05:00
**By**: claude-code (claude-opus-5-5)

**Branch**: feature/issue-644 at `5484194c`
**Addressed**: Local Review (Pre-Push) at `7e1640a8` (2026-12-02 14:42 -05:00)
**Commits**: ba779d4b c60378c3 e8dc3b1a 48fc5a1f d093c659 75d86dfd a6135aaa 5484194c

### Actions
- [x] (must-fix) A merge commit's diff reached the model empty: show_commit and show_diff pass `--diff-merges=first-parent` (git 2.31 and later, so 2.43 and the installed 2.53 accept it). Test `test_merge_commit_diff_is_its_first_parent_diff` (failed before: "no changes in <sha>") — `readonly_exec.py:509` (ba779d4b, one commit with the next fix)
- [x] (must-fix) No protocol on git before 2.44: env() sets `GIT_ALLOW_PROTOCOL=none` (git documents only a colon-separated list; a list naming no real protocol allows none, and it overrides any `protocol.<name>.allow`; local object reads are not transports and still work). The header's table is corrected and states: tested on 2.53, written for 2.43 (what changes there: a lazy fetch is refused, the read fails), none of the guarantees below 2.31 (no GIT_CONFIG_COUNT, no --diff-merges). Test `test_no_protocol_even_without_no_lazy_fetch` removes GIT_NO_LAZY_FETCH from env() (failed before: the ext:: command ran) — `readonly_exec.py:229` (ba779d4b)
- [x] (suggestion) `--no-color` on every log, show and grep builder; blame has no `--no-color` and its `--line-porcelain` prints none. Test `test_repo_color_config_puts_no_escape_codes` (failed before: escape codes and a work-plan line in a search) — `readonly_exec.py:174` (c60378c3)
- [x] (suggestion) Literal paths: grep reads `-z` output, parsed field by field (`grep_records`), a control character in a shown path is `?`; `core.quotePath=false` forced for stats. Test `test_unusual_paths_filtered_and_literal` (failed before: three work plans listed, quoted) — `evidence.py:245` (e8dc3b1a)
- [x] (suggestion) Citation rule: GitEvidence records what each answer named with the text naming it; the judge keeps it per item only when that text is in the result the model was given; a citation counts when so shown and still a change since the item. Judge header and note say it proves the model saw a change newer than the item, not that the change did the work. Test models in the suite now look at what they cite. Test `test_citation_counts_only_when_shown_to_this_item` (failed with the seen check removed: the never-seen commit and file were kept) — `judge.py:300` (d093c659)
- [x] (suggestion) A mark-wrong carries the fingerprint it was made on (`<epoch> <fingerprint> <id>`); one on text since edited counts once in the measure and hides nothing. Test `test_mark_applies_to_the_text_it_was_made_on` (failed before: the new verdict was hidden) — `state.py:128` (a6135aaa)
- [x] (suggestion) Roadmap ids: `roadmap_key` doubles `~` in a title and names an untitled row `~line <n>`, so a repeat's `~<n>` never equals another key; header and note say a body edit keeps the id (judged again) and a title edit makes a new item (the old one gone). Test `test_roadmap_ids_never_collide` (failed before: `x~2` twice) — `items.py:209` (75d86dfd)
- [x] (suggestion) The shim reads the roadmap through `readonly_exec.py read-file` (`read_fixed_file`: rev-parse, ls-tree for a regular file, cat-file, all with env()). Test `test_shim_roadmap_read_never_fetches` (the shim's former plain `git cat-file` runs the ext:: command in the same fixture; the wrapper's read runs nothing, also without GIT_NO_LAZY_FETCH) — `done_not_closed:113` (5484194c)
- [x] (suggestion) git and gh children outliving a runner kill — `readonly_exec.py:353` (deferred: left for a follow-up; no nightly run is likely to meet it; they run in their own session, start_new_session, so a call's timeout kills the whole call, which the runner's kill of the check's group does not reach)
- [x] (suggestion) A standing finding not re-checked when its citation disappears — `state.py:143` (deferred: left for a follow-up; no nightly run is likely to meet it)
- [x] (suggestion) One repo's failed search is a line beside the other repos' matches; a file git could not read says "may be short" in any repo. Test `test_one_repo_failing_keeps_the_others_matches` (failed before at its first step: the unreadable file was silent) — `evidence.py:165` (48fc5a1f)

### Checks
- `bash .agent/scripts/tests/test_done_not_closed_unit.sh`: Ran 89 tests, OK
- `bash .agent/scripts/tests/test_done_not_closed.sh`: Results: 36 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_paths.sh`: 292 passed, 0 failed
- `bash .agent/scripts/tests/test_script_tests_hook_scope.sh` (names the shim): 439 passed, 0 failed
- black, flake8, pylint and shellcheck ran as commit hooks on the changed files. The full pre-commit pass is left to the host. docs/design.md is unchanged (its bullet stays true).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 15:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-644 at `b37065bf`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 3 | **Ship**: recommended — no must-fix findings; the one suggestion is an edge case no nightly run is likely to meet

Scope: the round-2 entry's findings and `git diff cc567977 90167435`, plus merge b37065bf. Both must-fix tests fail without their fix (checked in a scratch copy of the tree: without `--diff-merges=first-parent`, test_merge_commit_diff_is_its_first_parent_diff fails with "no changes in <sha>"; without GIT_ALLOW_PROTOCOL, test_no_protocol_even_without_no_lazy_fetch and test_shim_roadmap_read_never_fetches fail because the ext:: command ran). GIT_ALLOW_PROTOCOL=none: on git 2.53, `ls-remote` refuses both ext:: and file:// ("transport ... not allowed"); an allow-list naming no real protocol refuses every transport, and local object reads still work (the test resolves and searches in the partial clone). read-file: only the shim calls it; it checks an absolute repo, a ref not starting with `-` (passed after --end-of-options), check_path on the path, requires a 100xxx blob from ls-tree, and cuts at 8 MB, returning failure on a cut. grep -z parsing: a path holds no NUL and a text line no newline, so the fields cannot shift (a NUL inside a line past -I's 8000-byte probe stays in the text); a cut record is dropped. "Shown" tracking: entries come only from git's output, never from the model's arguments, and a search pattern echoed in "no line matches" adds none; commit-message or file-content text can mark a real path as shown (a message line with " | ", an added line "++ b/x"), but exists() must still find it a change since the item, so it fails closed. Merge b37065bf: the Change log keeps main's #652 row, then this branch's three rows, then the new merge row, whose count 1478 equals `wc -l docs/design.md`; main's side has no row removed, and the other merged files are identical to main's. Tests: test_done_not_closed_unit.sh (89, OK), test_done_not_closed.sh (36/0). Static analysis: not run here (shellcheck not installed; black, flake8 and pylint ran as commit hooks per the Implementation entry). Cross-model: skipped (round-3 convergence check, per handoff).

### Findings
- [ ] (suggestion) A path with a space comes out of git diff as `+++ b/a b.txt<TAB>`, so change_diff records "a b.txt\t" as shown and a citation of that file seen only through a diff is refused (fails closed: "uncited"); strip a trailing tab — `.agent/background_checks/done_not_closed_lib/evidence.py:265`

## Checkpoint
**Status**: complete
**When**: 2026-12-03 08:10 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: publish
**Decision**: publish

The owner's answer: "Publish (Recommended)", to "Publish the issue checker's pull request with the F2 failure recorded as the known one?"

Round 3 of the pre-push review of part (b) approved with no must-fix and one suggestion (`evidence.py:265`, a path with a space cited from a diff). The host's full pass did not pass, so the answer was the owner's:

Full pass: failed on 537f970deaddbb7ef85592f900178faa37168ee3, contains main fd83ef95d787e787fb0591f8ce07d2a204270ec1

`run_script_tests: 1 of 67 suites failed in 275s: test_review_viewer.sh`:

    FAIL: test_unsearchable_notes_folder_exits_1_one_line (test_review_viewer.CliTest.test_unsearchable_notes_folder_exits_1_one_line)
    AssertionError: 2 != 1 : review_viewer: cannot open a window (couldn't connect to display ":0"); review in chat instead (see --help)

Every other hook and the other 66 suites passed. This is the failure of issue 637 on this machine; the branch changes no review-viewer file. To fix after publishing, in the first fix round: the round 3 suggestion, and the test "a whole run: no file for the parent" of `test_background_checks.sh`, which fails on another machine of the owner's (expected `_workspace inst`, actual `inst _workspace`: a listing compared in locale order), recorded on issue 649's timeline on 2026-12-02.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 08:12 -05:00
**By**: claude-code (claude-opus-5-5)
**Reviews-read**: none

**PR**: #659 at `cb7a3eb`
**Sources**: 2 (Local Review (Pre-Push) @ `b37065b` (covers cb7a3eb via bookkeeping), publish checkpoint's known defect; CI rollup empty)
**Cross-source confirmations**: 0
**CI**: none

No reviews and no conversation comments on the pull request; no check-run on the head (the workspace's CI does not run on pull requests, `ci_wait` is `never`). Round 3 of the pre-push review approved.

### Findings
- [x] (must-fix, publish checkpoint) The test "a whole run: no file for the parent" compares the store listing in locale order and fails on another machine (expected `_workspace inst`, got `inst _workspace`). The order comes from the test's own `ls` in `$d/store`, not from the runner's output: the runner only creates the two store files. Fix in the test: list with `LC_ALL=C ls` (C order puts `_` (0x5F) before `i`, so the expected string stays `_workspace inst`), as the file already does with `LC_ALL=C` elsewhere — `.agent/scripts/tests/test_background_checks.sh:913`
- [x] (suggestion, Local Review (Pre-Push) @ b37065b, covers cb7a3eb via bookkeeping) A path with a space comes out of git diff as `+++ b/a b.txt<TAB>`, so change_diff records "a b.txt\t" as shown and a citation of that file seen only through a diff is refused (fails closed: "uncited"); strip a trailing tab, and add a test with a spaced file name. Still present at head — `.agent/background_checks/done_not_closed_lib/evidence.py:265`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 08:13 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (two open findings, one must-fix, both small; the host may send findings back for fixes)
**After**: findings
**Decision**: address

The Integrated Review for pull request 659 left two open findings. Both are fixed now: the test "a whole run: no file for the parent" of `test_background_checks.sh` lists the store in locale order and fails on another machine (the fix is `LC_ALL=C` on the test's own listing), and `evidence.py:265` records a spaced path seen in a diff with git's trailing tab, so citing it is refused.

## Implementation
**Status**: complete
**When**: 2026-12-03 08:19 -05:00
**By**: claude-code (claude-opus-5-5)

**PR**: #659 at `a2bb44ae`
**Addressed**: Integrated Review at `cb7a3eb` (2026-12-03 08:12 -05:00)
**Commits**: 742462dd, a2bb44ae

### Actions
- [x] (must-fix) The store listing in "a whole run: no file for the parent" now uses `LC_ALL=C ls`, as does the `--root inst` listing beside it. Seen failing first: this machine's default `ls` is uutils 0.10.0, which ignores the locale (every installed locale gives `_workspace inst`); with GNU coreutils put first on PATH (`/usr/bin/gnu*`) under `LC_ALL=en_US.UTF-8`, the old test failed (`expected: _workspace inst`, `actual: inst _workspace`) and the fixed one passes — `.agent/scripts/tests/test_background_checks.sh:915`
- [x] (must-fix, audit) No other order-dependent place unpinned. test_background_checks.sh: the other `ls` uses compare to "" (lines 226, 257), every `find` is counted with `wc -l`, and the en_US.UTF-8 runs at 713, 966, 970, 1099, 1102 are deliberate. test_done_not_closed.sh: one `find` compared to empty; its Python uses `sorted`, which is code-point order. Runner: `snapshot_diff` already pins sort/join/awk to C; the store glob in `remove_switched_off` only removes files (order free); git's own path order is bytewise. Shim and lib: no shell sort/ls/glob order; Python sorts by code point; git runs with `LC_ALL=C` (readonly_exec)
- [x] (suggestion) `change_diff` reads the `+++` header through `_diff_new_path`: a trailing tab is stripped (`+++ b/a b.txt<TAB>`), and git's quoted form (`+++ "b/q\"u.txt"`, C escapes and octal) is decoded. The `--- a/` side is deliberately left: a path only there was deleted or renamed away, no file at the default ref, so `exists()` refuses it. Tests `test_files_cited_from_a_diff_with_spaced_and_quoted_names` (judge end to end, files `a b.txt`, `q"u.txt`, `b\s.txt` cited from a diff) and `test_diff_header_paths`; seen failing before the fix (cited `[]`, verdict `uncited`) — `.agent/background_checks/done_not_closed_lib/evidence.py:265`

### Checks
- `bash .agent/scripts/tests/test_background_checks.sh`: `=== Results: 233 passed, 0 failed ===` (also with GNU coreutils first on PATH and `LC_ALL=en_US.UTF-8`: 233 passed, 0 failed)
- `bash .agent/scripts/tests/test_done_not_closed_unit.sh`: `Ran 91 tests` / `OK`
- `bash .agent/scripts/tests/test_done_not_closed.sh`: `=== Results: 36 passed, 0 failed ===` (also under GNU coreutils and `LC_ALL=en_US.UTF-8`: 36 passed)
- The full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 08:23 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #659 at `6564950a`
**Depth**: Deep (reason: whole diff 6522+/137- across 22 files, security-relevant parsing of untrusted git output; fix-round re-review, tier not lowered)
**Must-fix**: 2 | **Suggestions**: 7

Fix diff 7f328c5d..6564950a read in full with change_diff, exists, check_path, check_value, _verify and _note_shown. Both Integrated Review findings are fixed: the two store listings use `LC_ALL=C ls` (correct: `_` 0x5F sorts before `i`), and `_diff_new_path` reads tab-ended and quoted headers. The decoder was probed with hostile inputs (unterminated quote, lone or trailing backslash, unknown escape, short octal, `\777`, `\000`, `\n`, `\057` for `/`, `\055` for `-`, invalid UTF-8) and never raised; multi-byte octal (`\303\251`, a 4-byte emoji) decodes right; every decoded `..`, leading `-`, NUL or newline is refused by check_path inside exists(), and since a citation counts only when the model's own ref passes exists() (a blob at the default ref, changed since) and is in the seen set, a decoded value cannot widen what is accepted. flake8 (max-line-length 100) clean on both Python files; shellcheck --severity=warning clean on the shell test; `python3 -I .agent/scripts/tests/test_done_not_closed.py`: Ran 91 tests, OK. Cross-model: codex completed (whole PR; one must-fix confirmed in the code, the rest judged suggestions or already deferred); gemini failed (agy: empty response, a Bash tool call auto-denied in headless mode).

### Findings
- [x] (must-fix) A path that git quotes and that also holds a space ends `"<TAB>` (`+++ "b/a \"b.txt"<TAB>`, seen in real git output), so the `endswith('"')` guard returns None and the file is never recorded: strip one trailing tab before the quoted check and add the case to test_diff_header_paths — `.agent/background_checks/done_not_closed_lib/evidence.py:420`
- [x] (must-fix, codex, confirmed) mark-wrong takes no store lock and reads the fingerprint from state the run saves after every judgment (main.py:294, shown_first kept by record), so a mark made during a run on an item edited and re-judged as standing is logged with the new fingerprint and hides a verdict the owner never saw, against the PR's own rule that a mark on since-edited text hides nothing: take the store lock in cmd_mark_wrong or take the fingerprint from the published finding, with a test — `.agent/background_checks/done_not_closed_lib/main.py:417`
- [x] (suggestion) An added content line `++ b/X` (or `++ "b/X"`) prints as a `+++` header and records X as seen; pre-existing for the plain form, widened to the quoted one; exists() still bounds it. Accept `+++` only right after a `---` line of a `diff --git` header — `.agent/background_checks/done_not_closed_lib/evidence.py:264`
- [x] (suggestion) A new empty file, a binary file, a pure rename or a mode-only change has no `+++` line, so it cannot be cited from a diff (fails closed; pre-existing) — `.agent/background_checks/done_not_closed_lib/evidence.py:264` (deferred: fails closed or affects only unusual histories; left for a follow-up)
- [x] (suggestion, codex) read_file registers its file with the "" marker even when it returned no lines (start past the end, a read cut with no whole line), so the file counts as shown without content — `.agent/background_checks/done_not_closed_lib/evidence.py:301`
- [x] (suggestion, codex) The no-change-since shortcut takes each repo's tip committer time as an upper bound on its history; a tip dated before an ancestor (clock skew) skips judging; exists() uses the same %ct rule, so the effect is limited to skewed histories — `.agent/background_checks/done_not_closed_lib/main.py:320` (deferred: fails closed or affects only unusual histories; left for a follow-up)
- [x] (suggestion, codex) The per-slug `gh repo view` permission lookups (GH_TIMEOUT each) and sitrep_carried run before BG_DEADLINE is consulted; many slugs during a GitHub outage can eat the run's time — `.agent/background_checks/done_not_closed:149`
- [x] (suggestion, codex) sitrep_carried reads pr_source's issues and merged pull requests before the push-permission check; its hints are applied only to issues from pushable repos, so no text reaches the model, but the reads are wasted for a non-pushable source — `.agent/background_checks/done_not_closed:128` (deferred: fails closed or affects only unusual histories; left for a follow-up)
- [x] (suggestion, codex) The roadmap is read at a symbolic ref in the shim and the ref is resolved again in Python for blame and evidence; pin one sha and pass it through — `.agent/background_checks/done_not_closed:117`

## Implementation
**Status**: complete
**When**: 2026-12-03 08:43 -05:00
**By**: claude-code (claude-opus-5-5)

**PR**: #659 at `69a90e73`
**Addressed**: Local Review at `6564950a` (2026-12-03 08:23 -05:00)
**Commits**: 16acaf5e, 59368615, 93851544, 6a1abc4e, d7eb8de8, 69a90e73

### Actions
- [x] (must-fix) A quoted diff path that also holds a space ends `"<TAB>` and was never recorded: one trailing tab is stripped before the quoted check; test_diff_header_paths and test_files_cited_from_a_diff_with_spaced_and_quoted_names cover it, both seen failing first — `.agent/background_checks/done_not_closed_lib/evidence.py:420` (16acaf5e)
- [x] (must-fix) mark-wrong logged the fingerprint from live state: each finding now carries `fingerprint`, the runner passes BG_RESULTS (the root's results.json) to mark-wrong, and the mark takes the fingerprint from the published finding, refusing one not published or published without it; test_mark_takes_the_published_text (state re-judged with a new fingerprint, result file still showing the old finding) seen failing first; test_background_checks.sh's test_mark_wrong_without_bg_out checks BG_RESULTS (seen failing against the old runner) and that a check's own finding field is kept — `.agent/background_checks/done_not_closed_lib/main.py:417` (6a1abc4e)
- [x] (suggestion) A `+++` line names a file only right after the `---` line of a `diff --git` header, before its first hunk (diff_new_paths); test_added_line_like_a_header_names_no_file seen failing first — `.agent/background_checks/done_not_closed_lib/evidence.py:264` (59368615)
- [x] (suggestion) No `+++` line for an empty, binary, renamed or mode-only change — `.agent/background_checks/done_not_closed_lib/evidence.py:264` (deferred: fails closed or affects only unusual histories; left for a follow-up)
- [x] (suggestion) read_file marks its file as shown only when it returned at least one whole line; test_read_with_no_line_shows_no_file (start past the end, a read cut before its first line ended) seen failing first — `.agent/background_checks/done_not_closed_lib/evidence.py:301` (93851544)
- [x] (suggestion) The no-change-since shortcut assumes commit times never decrease — `.agent/background_checks/done_not_closed_lib/main.py:320` (deferred: fails closed or affects only unusual histories; left for a follow-up)
- [x] (suggestion) The permission lookups and sitrep_carried.sh are cut to the time left before BG_DEADLINE less 60 s; one with no time left is not started and written `no_time`, counted as slug_no_time / carried_no_time; test_prepare_bounded_by_the_deadline (shell, seen failing first: took 61 s) and the count asserts in test_slug_filter / test_part_merged_hint_and_carried_counts (seen failing first) — `.agent/background_checks/done_not_closed:149` (69a90e73)
- [x] (suggestion) sitrep_carried reads pr_source before the push-permission check — `.agent/background_checks/done_not_closed:128` (deferred: fails closed or affects only unusual histories; left for a follow-up)
- [x] (suggestion) The shim resolves the roadmap repo's ref once (`readonly_exec.py resolve`), reads the roadmap and the carried rows at that sha and passes it in roadmap_repo.tsv; load_repos reads that repo at it without resolving its ref; test_roadmap_repo_read_at_the_shims_sha and the shell test test_roadmap_repo_pinned_to_the_shims_sha (main moved on between the shim and the library) both seen failing first — `.agent/background_checks/done_not_closed:117` (d7eb8de8)

### Checks
- `bash .agent/scripts/tests/test_done_not_closed_unit.sh`: `Ran 96 tests`, `OK`.
- `bash .agent/scripts/tests/test_done_not_closed.sh` in this worktree: `=== Results: 48 passed, 1 failed ===`; the one failure is "no bytecode written into the workspace copy", caused by a `__pycache__` under done_not_closed_lib/ that was in the worktree before this pass began (dated 08:20, ignored, not mine, left in place) and that the suite's sandbox copies. The same suite on a copy of this tree's `.agent/` without `__pycache__`: `=== Results: 49 passed, 0 failed ===`.
- `bash .agent/scripts/tests/test_background_checks.sh` (after the runner change in 6a1abc4e, the last runner change): `=== Results: 235 passed, 0 failed ===`.
- shellcheck at warning level on the shim: clean. black, flake8 and pylint passed in each commit's hooks.
- The full pre-commit pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 09:13 -05:00
**By**: claude-code (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #659 at `a08d2853`
**Depth**: Deep (reason: whole diff 6996+/146- across 22 files, security-relevant read-only exec wrapper fed untrusted issue text and model output; fix-round re-review, tier not lowered)
**Must-fix**: 1 | **Suggestions**: 7

All six fixes of 505b5651..a08d2853 hold, and each new test fails with its fix reverted (adversarial pass, reverting each in a scratch copy). mark-wrong: the runner stores each finding object whole and checks only the required fields, BG_RESULTS is the file run_root writes, and a missing file, bad JSON, unpublished id or bad fingerprint is refused. `readonly_exec.py resolve` and read-file are called with `-I -B`, take only BG_REPOS paths and the resolved default ref (absolute repo, a ref starting `-` refused, `--end-of-options`), and load_repos takes the pinned value only when it matches SHA_RE and resolves to itself; sitrep_carried.sh accepts a sha as `--ref`. step_time falls back to the cap on a non-numeric BG_DEADLINE, gives 0 (not started, `no_time`) with no time left, and both `timeout -k 5` calls use it. The `__pycache__` under done_not_closed_lib/ (evidence and readonly_exec .pyc, 08:20:51 and 08:20:55) was written by the previous PR-mode reviewer's two ad hoc `python3 -I -c` imports at those exact seconds (session transcript); `-I` does not imply `-B`. No code path writes it: the shim runs `python3 -I -B` everywhere, main.py sets dont_write_bytecode before its imports, and the helpers' `python3 -c` code imports only the standard library. Checks: on a git-archive copy of a08d2853, test_done_not_closed_unit.sh Ran 96 OK, test_done_not_closed.sh 49 passed 0 failed, test_background_checks.sh 235 passed 0 failed; flake8 (100) clean on the library and its test; shellcheck --severity=warning clean on the shim, runner and both shell tests. Cross-model: codex completed (whole PR; one must-fix confirmed and reproduced, one false positive: sitrep_carried's plain-git roadmap read cannot lazy-fetch because the wrapped read at the same sha already found the blob local; three already deferred); gemini failed (agy: empty response, a Bash tool call auto-denied in headless mode).

### Findings
- [x] (must-fix, codex, reproduced) Roadmap blame runs `--line-porcelain` under the 200 KiB OUTPUT_LIMIT; the workspace's own docs/roadmap.md (731 lines) gives 406 KB, so the call is cut (rc -9), blame_times returns {}, every roadmap item has no written date and no citation of it can verify. Use a larger fixed limit or `--porcelain` and keep whole records of a cut read, with a test past the limit — `.agent/background_checks/done_not_closed_lib/evidence.py:370`
- [x] (suggestion, codex) change_diff marks the commit shown before looking at the output, so a path-limited diff with no changes or a call cut before any output still counts it as shown; mirror the read_file rule — `.agent/background_checks/done_not_closed_lib/evidence.py:262`
- [x] (suggestion, codex) A standing `partly done` is not judged again when a repo moves, so it stays after the rest ships while the item is open (documented design choice; worth reconsidering) — `.agent/background_checks/done_not_closed_lib/state.py:165`
- [x] (suggestion) The roadmap sha is pinned by repo name; a second BG_REPOS entry with the same name is also resolved at it; key it by path — `.agent/background_checks/done_not_closed_lib/main.py:91`
- [x] (suggestion) sitrep_carried.sh keeps its own 60 s SITREP_CARRIED_DEADLINE when `t` is shorter, so `timeout` kills it before it can print `carried=incomplete` with the rows it has; pass a deadline under `t` — `.agent/background_checks/done_not_closed:161`
- [x] (suggestion, codex) load_repos' ref resolutions and partial-clone checks use the 60 s per-call timeout, not BG_DEADLINE — `.agent/background_checks/done_not_closed_lib/main.py:106`
- [x] (suggestion) The sandbox copies `.agent/background_checks` with `cp -r`, so an ignored `__pycache__` in the developer's tree fails "no bytecode written into the workspace copy" falsely; copy tracked files only or prune `__pycache__` before the run — `.agent/scripts/tests/test_done_not_closed.sh:107`
- [x] (suggestion) The skip-in-time bound, clock-skew shortcut, own-session children and pr_source-before-permission findings stay as deferred earlier; codex raised them again as must-fix, not re-opened here — `.agent/background_checks/done_not_closed:155` (deferred: stays deferred as recorded in the earlier rounds; not re-opened here (host direction))

## Implementation
**Status**: complete
**When**: 2026-12-03 16:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #659 at `7a5b3eaf`
**Addressed**: Local Review at `a08d2853` (2026-12-03 09:13 -05:00)
**Commits**: 2f2552c3, cdc1d9b6, 698b6242, 121e452d, 298a74f9, 0c4e1703, 7a5b3eaf

### Actions
- [x] (must-fix) Roadmap blame cut at the 200 KB limit: blame now runs with `--incremental` (one record per run of lines, a commit's headers once, no line text; 43 KB for the workspace roadmap against 396 KB with `--line-porcelain`), and a cut read keeps the lines of its whole records (`blame_record_times`); test_blame_of_a_large_roadmap (a 1200-line roadmap whose `--line-porcelain` blame is past the limit, shown failing on the old code) and test_blame_records_cut_short — `.agent/background_checks/done_not_closed_lib/evidence.py:366`
- [x] change_diff marks its commit shown only when a whole line of diff came; test_diff_with_no_line_shows_no_commit — `.agent/background_checks/done_not_closed_lib/evidence.py:256`
- [x] A partly done item is judged again when a repo moves (fixed, not deferred: the rest may ship while it is open; only done waits); knowledge doc updated; test_partly_done_judged_again_when_a_repo_moves — `.agent/background_checks/done_not_closed_lib/state.py:35`
- [x] The roadmap sha is pinned by name and path: roadmap_repo.tsv carries the repo's resolved path, another entry of the same name resolves its own ref, and the roadmap is read only when the repo of that name is at that path; test_roadmap_sha_pinned_by_path, shell test updated — `.agent/background_checks/done_not_closed_lib/main.py:91`
- [x] sitrep_carried.sh gets SITREP_CARRIED_DEADLINE of the time left less 2 s (1 to 60) so it stops itself before `timeout`; its own out-of-time answer counts as no_time; test_prepare_bounded_by_the_deadline asserts the deadline the helper got — `.agent/background_checks/done_not_closed:155`
- [x] load_repos' resolutions and partial-clone checks are capped at the time left before BG_DEADLINE less the write slack; test_repo_loading_bounded_by_the_deadline — `.agent/background_checks/done_not_closed_lib/main.py:80`
- [x] The sandbox prunes `__pycache__` after copying, so the no-bytecode assertion sees only what a run writes (this worktree holds an ignored `__pycache__`, the case that failed) — `.agent/scripts/tests/test_done_not_closed.sh:107`
- [x] Earlier deferrals (skip-in-time bound, clock-skew shortcut, own-session children, pr_source before permission) — `.agent/background_checks/done_not_closed:155` (deferred: stay deferred as recorded in earlier rounds; not re-opened, per the host)

### Tests
- test_done_not_closed.sh: `=== Results: 50 passed, 0 failed ===`
- test_done_not_closed_unit.sh: `Ran 104 tests in 29.796s` `OK`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 439 passed, 0 failed`
- test_skill_paths.sh (knowledge text changed): `test_skill_paths: 292 passed, 0 failed`
- The full pre-commit pass and the other suites were left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 16:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #659 at `64f0f45b`
**Depth**: Deep (reason: whole diff 7253+/146- across 22 files, read-only exec wrapper fed untrusted issue text and model output; fix-round re-review, tier not lowered)
**Must-fix**: 1 | **Suggestions**: 8

Fix diff a08d2853..7a5b3eaf read in full, plus the merge 64f0f45b. The must-fix of the last round holds: `--incremental` blame was compared with a `--line-porcelain` parse on real output (boundary commit, `previous` lines, a rename, a quoted name with spaces, one commit in non-contiguous out-of-order records, the workspace's docs/roadmap.md at 46 KB against 412 KB) and matched; about 3000 cut points per file never gave a wrong line time. change_diff's `"\n" in out` is right (`--format= --patch` of an unchanged path prints 0 bytes). `partly done` in OPEN_VERDICTS is used only by needs_judging; STANDING still carries findings. Each new test fails without its fix (adversarial pass). The merge: docs/design.md keeps main's eight change-log rows before #644's four plus one merge row; the file is 1499 lines, as the row says; main changed none of the PR's other files except two comment/usage lines of sitrep_carried.sh (`--ref <ref>`), which agree with the shim passing a sha. Checks at 64f0f45b in this worktree: test_done_not_closed_unit.sh Ran 104 OK; test_done_not_closed.sh 50 passed 0 failed; test_background_checks.sh 235 passed 0 failed; flake8 (100, pre-commit's E203 ignore) clean; shellcheck --severity=warning clean on the shim and its shell test. Cross-model: codex completed (whole PR; three already deferred or judged false positive in earlier rounds, the rest below as suggestions); gemini failed (agy: empty response, a Bash tool call auto-denied in headless mode).

### Findings
- [x] (must-fix) Pinning by (name, path) keeps both entries of a duplicated repo name, but GitEvidence keys repos by name (last wins): when the roadmap's entry is the first, read_items' new path check fails and every roadmap item is dropped with no line and no count (before the fix the second entry was dropped with a reason and the roadmap kept); the model's tools and judged_at also merge the two. Refuse a duplicate name in load_repos (dropped, saying so) or key evidence uniquely, with a read_items-level test — `.agent/background_checks/done_not_closed_lib/main.py:213`
- [x] (suggestion) The helper's deadline is min(60, t-2) while t can reach CARRIED_TIMEOUT=300; a helper that stops at its own 60 s cap with time left is rewritten `carried=no_time` and counted carried_no_time; map it only when the deadline was lowered by t (carried_deadline < 60) — `.agent/background_checks/done_not_closed:178`
- [x] (suggestion) A rev-parse cut by the new time cap returns timed_out, rc -9, no stderr, and _unreadable reports "default ref main does not resolve" (reproduced); say it ran out of time — `.agent/background_checks/done_not_closed_lib/main.py:113`
- [x] (suggestion) The plan still says a "partly done" is not judged again until the item changes, against 698b6242 — `.agent/work-plans/issue-644/plan.md:97`
- [x] (suggestion, codex) change_text takes any output line holding ` | ` as a --stat line, so a commit message line `x | 1 +` marks file x as shown; message lines are indented four spaces, stat lines one — `.agent/background_checks/done_not_closed_lib/evidence.py:248`
- [x] (suggestion, codex) Any line starting with three backticks or tildes toggles the fence, so a four-backtick block holding a three-backtick example misreads the roadmap's bullets; match the opening delimiter and length — `.agent/background_checks/done_not_closed_lib/items.py:259`
- [x] (suggestion, codex; owner call) A standing `done` is never judged again while the item is unchanged, so a reverted implementation stays published as done; the argument for re-judging `partly done` applies to it in part — `.agent/background_checks/done_not_closed_lib/state.py:168`
- [x] (suggestion, codex) The permission lookup uses the bare slug (gh's default host) while the issue list names `github.com/<slug>`; use the same host for both — `.agent/background_checks/done_not_closed:206`
- [x] (suggestion) Own-session children, plain-git roadmap read in sitrep_carried, and the clock-skew shortcut stay as recorded in earlier rounds; codex raised them again as must-fix, not re-opened here — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465` (deferred: stays deferred as recorded in earlier rounds; not re-opened (host direction))

## Implementation
**Status**: complete
**When**: 2026-12-03 16:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ab7243e87d4fd9748, resume 1 of 3)

**PR**: #659 at `4e7bdcd6`
**Addressed**: Local Review at `64f0f45b` (2026-12-03 16:12 -05:00)
**Commits**: 487bb827, b6c7ea75, 197351ae, 23ef0dba, 9bee1f1a, 95339176, 04607bbb, 4e7bdcd6

### Actions
- [x] (must-fix) Duplicate repo name: load_repos searches a name once; the entry the roadmap was read from wins its name wherever it stands, else the first; any other is dropped with a reason and counted in repos_not_searched. test_duplicate_repo_name_keeps_the_roadmap (run level; errors on the old code, where every roadmap item was dropped) and test_roadmap_sha_pinned_by_path (both orders) — `.agent/background_checks/done_not_closed_lib/main.py:105`
- [x] The helper's out-of-time stop counts as no_time only when its deadline was lowered under 60 s by the time left; at its own cap it stays unknown; test_prepare_bounded_by_the_deadline (a stubbed helper) — `.agent/background_checks/done_not_closed:178`
- [x] A rev-parse cut by the time cap says "ran out of time resolving default ref <ref>"; test_repo_loading_bounded_by_the_deadline — `.agent/background_checks/done_not_closed_lib/main.py:153`
- [x] plan.md matched to 698b6242 (then to 04607bbb below) — `.agent/work-plans/issue-644/plan.md:97`
- [x] change_text shows the message indented four spaces (%w(0,4,4)) and takes only one-space-indented lines as --stat lines; test_message_line_is_no_stat_line — `.agent/background_checks/done_not_closed_lib/evidence.py:248`
- [x] A roadmap code fence closes only on the same character, at least as long, with nothing after it; test_roadmap_fence_closes_on_its_own_delimiter — `.agent/background_checks/done_not_closed_lib/items.py:259`
- [x] A standing done is judged again when a repo it was judged against moves (host decision, listed for the owner's veto: the issue's part 5, "checked again only when it or the repo changed"); a shown finding keeps first_seen and a mark wrong on the same text keeps hiding it; background_checks.md and plan.md updated; test_every_verdict_judged_again_when_a_repo_moves and test_state_table — `.agent/background_checks/done_not_closed_lib/state.py:168`
- [x] The permission lookup names github.com (`gh repo view github.com/<slug>`); the shell suite's stub gh now refuses a bare slug — `.agent/background_checks/done_not_closed:206`
- [x] Own-session children, plain-git roadmap read in sitrep_carried, clock-skew shortcut — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465` (deferred: stay deferred as recorded in earlier rounds; not re-opened, per the host)

### Tests
- test_done_not_closed.sh: `=== Results: 51 passed, 0 failed ===`
- test_done_not_closed_unit.sh: `Ran 108 tests in 30.807s` `OK`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 439 passed, 0 failed`
- test_skill_paths.sh (knowledge text changed): `test_skill_paths: 293 passed, 0 failed`
- The full pre-commit pass and the other suites were left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 16:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ab84567e546c0c184, resume 1 of 3)
**Verdict**: changes-requested

**PR**: #659 at `907f0e95`
**Depth**: Deep (reason: whole diff over 7000 lines across 22 files, read-only exec wrapper fed untrusted issue text and model output; fix-round re-review, tier not lowered)
**Must-fix**: 2 | **Suggestions**: 7

Fix diff 64f0f45b..907f0e95 read in full (main has not moved). Held: duplicate names searched once with the roadmap's entry winning (both orders tested, a run-level test); the carried helper's stop rewritten as no_time only under `carried_deadline < 60` (the new shell case fails without the guard); a time-cut rev-parse says it ran out of time; the permission lookup names github.com (`gh repo view github.com/cli/cli` answers on this gh); plan.md, background_checks.md and the PR body's State line agree with every verdict being judged again (04607bbb, a host decision listed for the owner's veto; it matches the issue's part 5 words "checked again only when it or the repo changed"); a re-judgment keeps shown_first and a mark wrong on the same text. Each new test fails without its fix (adversarial pass). Checks at 907f0e95 in this worktree: test_done_not_closed_unit.sh Ran 108 OK; test_done_not_closed.sh 51 passed 0 failed; test_background_checks.sh 235 passed 0 failed; flake8 (100, pre-commit's ignores) clean; shellcheck --severity=warning clean on the shim and its shell test. Cross-model: codex completed (whole PR; three already deferred, the rest below); gemini failed (agy: empty response, a Bash tool call auto-denied in headless mode).

### Findings
- [x] (must-fix) change_text splits git's output with str.splitlines, which also breaks at \x0c, \x85, U+2028 and \r; %w(0,4,4) indents only after \n, so a message `body\x0c fake.txt | 2 +` yields a one-space line and fake.txt counts as shown (reproduced with git's default cleanup: shown files fakeff.txt, fakels.txt, real.txt). Split on "\n" only, with a test of those separators; a path holding ` | ` is also recorded by its first part — `.agent/background_checks/done_not_closed_lib/evidence.py:248`
- [x] (must-fix) A line starting with inline code (```` ```inline``` code ````) opens a fence, so every roadmap bullet after it is hidden with no count (reproduced: only the bullet before it is read); a backtick fence's info string holds no backtick (CommonMark), as the shim's own `_roadmap_issue_rows.sh:105` already rules; add the case to test_roadmap_fence_closes_on_its_own_delimiter — `.agent/background_checks/done_not_closed_lib/items.py:270`
- [x] (suggestion) The name's winner is picked before any resolve: when the roadmap's pinned entry then fails (time, ownership, sha), the readable entry of the same name was already dropped as "another repo ... which is searched", which is false, and nothing of that name is searched; resolve the pinned entry first and fall back — `.agent/background_checks/done_not_closed_lib/main.py:110`
- [x] (suggestion, codex + adversarial) With every verdict re-judged, a repo missing tonight (dropped, or removed) is ignored: a move elsewhere re-judges a shown done without the repo holding the work, so it flaps off and back when the repo returns; a finding citing a removed repo stays published. Hold standing verdicts while a repo of judged_at is missing — `.agent/background_checks/done_not_closed_lib/state.py:157`
- [x] (suggestion) An item marked wrong stays hidden whatever the new verdict until its text changes, yet is now re-judged on every repo move, spending item time; skip it in needs_judging while is_hidden and the fingerprint is unchanged — `.agent/background_checks/done_not_closed_lib/state.py:157`
- [x] (suggestion, codex) read_file registers its file with the "" marker, which matches any result, so a read cut by the total-characters budget to one character still counts the file as shown; give it its first whole line as the marker — `.agent/background_checks/done_not_closed_lib/judge.py:326`
- [x] (suggestion, codex) mark-wrong takes the fingerprint of the newest published finding by id; a run publishing edited text between the owner's reading and the mark makes it hide a verdict he never saw; let the caller pass the fingerprint seen — `.agent/background_checks/done_not_closed_lib/main.py:499`
- [x] (suggestion) The PR body's test counts (89 unit, 36 and 233) are stale against 108, 51 and 235 — PR #659 description (deferred: the host edits the PR body (not this pass); the replacement line is in this Implementation entry)
- [x] (suggestion) Own-session children, carried helper before the permission check, and the clock-skew shortcut stay as recorded in earlier rounds; codex raised them again, not re-opened here — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465` (deferred: stays deferred as recorded in earlier rounds; not re-opened (host direction))

## Implementation
**Status**: complete
**When**: 2026-12-03 16:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ab7243e87d4fd9748, resume 2 of 3)

**PR**: #659 at `c327a2b1`
**Addressed**: Local Review at `907f0e95` (2026-12-03 16:30 -05:00)
**Commits**: a60f0501, 95dad607, 8f2d33a6, 5504f798, afb420d6, f92e256d, c327a2b1

### Actions
- [x] (must-fix) git's output is split at "\n" only (`_lines`), in change_text, search_changes, read_file and diff_new_paths, and the roadmap reader's lines too; a stat line's path is everything before its last ` | `. test_git_lines_end_at_newline_only (\x0c, U+2028, \x85 and \r in a message, a file and a diff; shown failing on the old code) — `.agent/background_checks/done_not_closed_lib/evidence.py:248`
- [x] (must-fix) A backtick run with another backtick later on its line opens no fence (as _roadmap_issue_rows.sh:105); the case is in test_roadmap_fence_closes_on_its_own_delimiter — `.agent/background_checks/done_not_closed_lib/items.py:270`
- [x] A name's entry is picked among the entries that resolved (the roadmap's, else the first); a pinned entry that fails leaves the other searched, with no false "which is searched" reason; test_roadmap_sha_pinned_by_path, both orders — `.agent/background_checks/done_not_closed_lib/main.py:110`
- [x] A standing done or partly done is held while a repo of its judged_at is missing that night; a not done is judged again; an edit judges it whatever is missing. Knowledge doc and plan updated; test_standing_verdict_held_while_a_repo_is_missing — `.agent/background_checks/done_not_closed_lib/state.py:157`
- [x] An item marked wrong on its current text is not judged again for a move (only an edit or a new check version); test_every_verdict_judged_again_when_a_repo_moves — `.agent/background_checks/done_not_closed_lib/state.py:157`
- [x] read_file and change_diff mark what they showed with their first whole line, so a result cut by the budget before it ends counts nothing; test_result_cut_before_its_first_line_shows_nothing — `.agent/background_checks/done_not_closed_lib/judge.py:326`
- [x] mark-wrong takes the fingerprint the owner read: `background_checks.sh mark-wrong <root> <check> <id> [<fingerprint>]` (64 hex digits, else a usage error) passes it to the check, which refuses when the finding was published again on other text since. Runner header, contract note and script reference updated; test_mark_wrong_with_the_fingerprint_read, test_mark_wrong (runner) and the shell finding test — `.agent/background_checks/done_not_closed_lib/main.py:499`
- [x] PR #659 description test counts — PR #659 description (deferred: the host edits the PR body; replace its line 26 with: "`test_done_not_closed_unit.sh`: 114 tests, OK. `test_done_not_closed.sh`: 52 passed, 0 failed. `test_background_checks.sh`: 238 passed, 0 failed. No test needs a GPU, a model server, the network or systemd. Reviewers removed each must-fix's fix in a scratch copy and saw its test fail.")
- [x] Own-session children, carried helper before the permission check, clock-skew shortcut — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465` (deferred: stay deferred as recorded in earlier rounds; not re-opened, per the host)

### Tests
- test_background_checks.sh: `=== Results: 238 passed, 0 failed ===`
- test_done_not_closed.sh: `=== Results: 52 passed, 0 failed ===`
- test_done_not_closed_unit.sh: `Ran 114 tests in 29.885s` `OK`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 439 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 293 passed, 0 failed`
- The full pre-commit pass and the other suites were left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 16:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ab84567e546c0c184, resume 2 of 3)
**Verdict**: changes-requested

**PR**: #659 at `123edbb4`
**Depth**: Deep (reason: whole diff over 7000 lines across 24 files, read-only exec wrapper fed untrusted issue text and model output; fix-round re-review, tier not lowered)
**Must-fix**: 1 | **Suggestions**: 8 (for the follow-up issue, per the owner's "must fix only")

Fix diff 907f0e95..123edbb4 read in full (main has not moved). Both must-fixes of the last round hold: git output and roadmap text split at "\n" only (a real commit with \r and \x0c in its message stays one four-space-indented line; a CRLF roadmap gives the same ids, titles and fingerprints as its LF copy), and a backtick run with another backtick later on its line opens no fence. Also correct: load_repos picks a name's entry among those that resolved; read_file and change_diff mark what they showed with their first whole line (a one-line file, a CRLF file and a start at the last line still match, since read_file always appends a `[...]` line; a cut result cannot credit a file it did not show); mark-wrong's optional fingerprint (runner checks 64 hex, a mismatch is refused before the log is written, an id starting `-` is safe). Each new test fails without its fix (adversarial pass). Checks at 123edbb4 in this worktree: test_done_not_closed_unit.sh Ran 114 OK; test_done_not_closed.sh 52 passed 0 failed; test_background_checks.sh 238 passed 0 failed; flake8 (pre-commit's settings) clean; shellcheck --severity=warning clean on the shim, the runner and both shell tests. Cross-model: codex completed (whole PR; two items deferred in earlier rounds, three below for the follow-up, none a must-fix of this fix round); gemini failed (agy: empty response, a Bash tool call auto-denied in headless mode).

### Findings
- [x] (must-fix) The hold added in 5504f798 tests `name not in repo_shas` for every name of judged_at, so a repo removed from the list or renamed (not only one dropped for a night) holds every done and partly done judged against it for good: only an edit or a CHECK_VERSION bump clears it, a revert elsewhere is never seen, a partly done never becomes done, and the finding keeps publishing citations into the removed repo, with no line or count (reproduced: judged_at {alpha, gone}, repo_shas {alpha: moved}, needs_judging False on every run). Hold only for the repos load_repos dropped tonight (pass their names in) and keep a repo no longer listed as ignored; test_standing_verdict_held_while_a_repo_is_missing asserts the current behaviour and changes with it — `.agent/background_checks/done_not_closed_lib/state.py:176`

### For the follow-up issue
- [x] (suggestion) The contract bullet still says `an optional mark-wrong <id>`; it now takes an optional fingerprint too — `docs/design.md:1156` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion) `"${seen[@]}"` with an empty array fails under `set -u` on bash older than 4.4 (mark-wrong without a fingerprint, the common case); the file's own guarded form `${a[@]+"${a[@]}"}` (lines 375, 839) avoids it — `.agent/scripts/background_checks.sh:1127` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion) When the roadmap's pinned entry does not resolve, another entry of that name is searched and the roadmap is skipped by read_items' path check with no line saying so — `.agent/background_checks/done_not_closed_lib/main.py:126` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion) In a CRLF roadmap a line `-\r` now matches BULLET and becomes a note with an empty title — `.agent/background_checks/done_not_closed_lib/items.py:35` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, codex) A failed or capped issue list keeps the items' state but publishes only the items it read, so a shown finding of an unread item vanishes from that night's results — `.agent/background_checks/done_not_closed_lib/main.py:447` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, codex) An `uncited` caused by a transient evidence failure (a tool error, no roadmap blame) is reused until the item or a repo changes — `.agent/background_checks/done_not_closed_lib/state.py:208` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, codex) A multi-line roadmap note takes its written date from its first line, so an edit on a continuation line keeps the old date for citations — `.agent/background_checks/done_not_closed_lib/items.py:240` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion) Own-session children, the carried helper's plain-git roadmap read and run before the permission check, and the clock-skew shortcut stay as deferred in earlier rounds (codex raised the first two again) — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465` (deferred: owner: must-fix only; goes to the follow-up issue)

## Implementation
**Status**: complete
**When**: 2026-12-03 16:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ab7243e87d4fd9748, resume 3 of 3)

**PR**: #659 at `5dde4af2`
**Addressed**: Local Review at `123edbb4` (2026-12-03 16:53 -05:00)
**Commits**: 5dde4af2

### Actions
- [x] (must-fix) The hold now applies only to repos listed tonight but dropped by load_repos (not read): needs_judging takes `dropped`, which the run builds from load_repos' dropped names less those searched; a repo no longer listed (removed or renamed) holds nothing, as before 5504f798. Knowledge doc and plan updated. test_standing_verdict_held_while_a_repo_is_missing changed to match; new test_removed_repo_holds_no_verdict (a run-level test: listed-but-unreadable holds, removed judges again) fails on the old code (`AssertionError: 0 != 1`) — `.agent/background_checks/done_not_closed_lib/state.py:176`
- [x] Contract bullet names the optional fingerprint — `docs/design.md:1156` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] `"${seen[@]}"` with an empty array under set -u on bash before 4.4 — `.agent/scripts/background_checks.sh` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] Roadmap skipped with no line when the pinned entry does not resolve — `.agent/background_checks/done_not_closed_lib/main.py` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] A CRLF line `-\r` becomes a note with an empty title — `.agent/background_checks/done_not_closed_lib/items.py:35` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] A failed or capped issue list drops shown findings of unread items from that night's results — `.agent/background_checks/done_not_closed_lib/main.py` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] A transient `uncited` is reused until the item or a repo changes — `.agent/background_checks/done_not_closed_lib/state.py` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] A multi-line roadmap note's date comes from its first line — `.agent/background_checks/done_not_closed_lib/items.py` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] Own-session children, the carried helper's roadmap read and order, the clock-skew shortcut — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465` (deferred: owner: must-fix only; goes to the follow-up issue)

### Tests
- test_done_not_closed.sh: `=== Results: 52 passed, 0 failed ===`
- test_done_not_closed_unit.sh: `Ran 116 tests in 29.920s` `OK`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 439 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 293 passed, 0 failed`
- The full pre-commit pass and the other suites were left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-03 17:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ab84567e546c0c184, resume 3 of 3)
**Verdict**: approved

**PR**: #659 at `05d362ca`
**Depth**: Deep (reason: whole diff over 7000 lines, read-only exec wrapper fed untrusted input; a narrow must-fix check of 123edbb4..05d362ca per handoff, no cross-model reviewers per handoff)
**Must-fix**: 0 | **Suggestions**: 1 (for the follow-up issue, per the owner's "must fix only")

The must-fix of the last round is fixed (5dde4af2): needs_judging holds a standing done or partly done only for a repo of its judged_at that load_repos dropped tonight (listed, unreadable), taken from the dropped reasons less any name searched through another entry; a repo no longer listed is ignored as before the hold. test_removed_repo_holds_no_verdict (run level: unreadable alpha held, judged 0, repos_not_searched 1; alpha unlisted, judged 1) and the state-level assert both fail on the old rule. Knowledge doc and plan say the same. Checks at 05d362ca in this worktree: test_done_not_closed_unit.sh Ran 116 OK; test_done_not_closed.sh 52 passed 0 failed; flake8 (pre-commit's settings) clean. Cross-model: skipped (narrow one-function fix, per handoff). No must-fix found in the fix diff.

### Findings
- [ ] No issues found. LGTM.

### For the follow-up issue
- [ ] (suggestion) A repo the shim leaves out of repos.tsv because no default branch resolves (stderr "not searched" only) is not in load_repos' dropped list, so it counts as no longer listed and a standing verdict judged against it is re-judged without it, the flap the hold is meant to stop; pass the shim's drops through to the library — `.agent/background_checks/done_not_closed:110`

## Integrated Review
**Status**: complete
**When**: 2026-12-03 17:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #659 at `05d362ca`
**Sources**: 2 (Local Review @ `05d362ca` (exact; committed in ecfdbb92, not yet pushed), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments on #659 (no Copilot request, per the loop). The fetch found 0 check-runs on head 05d362ca with no fetch warning, so CI is recorded as none (ci_wait is never). The only earlier entry with open boxes not covering the head is the stale Local Review (Pre-Push) at b37065b, closed by later rounds. The Local Review at 05d362ca found no must-fix; its one suggestion was checked against the code and holds (add_repo in the shim only writes to stderr for a repo with no default branch, so that repo never reaches load_repos' dropped list), and it is a gap in the new hold, not a regression from before 5504f798. The eight suggestions deferred in the Implementation at 05d362ca are carried forward unchanged. Owner's decision for this PR (2026-12-03): "must fix only", so every suggestion goes to one follow-up issue that the host files. Line numbers are the ones each review cited.

### Findings
- [x] (suggestion, Local Review @ 05d362ca) A repo the shim leaves out of repos.tsv because no default branch resolves is not in load_repos' dropped list, so a standing verdict judged against it is judged again without it, the flap the hold is meant to stop; pass the shim's drops through to the library. `.agent/background_checks/done_not_closed:110` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, Local Review @ 123edbb4) The contract bullet still says `an optional mark-wrong <id>`, with no mention of the optional fingerprint. `docs/design.md:1156` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, Local Review @ 123edbb4) `"${seen[@]}"` with an empty array fails under `set -u` on bash older than 4.4; use the guarded `${a[@]+"${a[@]}"}` form. `.agent/scripts/background_checks.sh:1127` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, Local Review @ 123edbb4) When the roadmap's pinned entry does not resolve, another entry of that name is searched and the roadmap is skipped with no line saying so. `.agent/background_checks/done_not_closed_lib/main.py:126` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, Local Review @ 123edbb4) In a CRLF roadmap a `-\r` line matches BULLET and becomes a note with an empty title. `.agent/background_checks/done_not_closed_lib/items.py:35` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, codex via Local Review @ 123edbb4) A failed or capped issue list publishes only the items it read, so a shown finding of an unread item disappears from that night's results. `.agent/background_checks/done_not_closed_lib/main.py:447` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, codex via Local Review @ 123edbb4) An `uncited` caused by a transient evidence failure is reused until the item or a repo changes. `.agent/background_checks/done_not_closed_lib/state.py:208` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, codex via Local Review @ 123edbb4) A multi-line roadmap note takes its written date from its first line, so an edit on a continuation line keeps the old date. `.agent/background_checks/done_not_closed_lib/items.py:240` (deferred: owner: must-fix only; goes to the follow-up issue)
- [x] (suggestion, Local Review @ 123edbb4 and earlier rounds) Own-session children, the carried helper's plain-git roadmap read and its order relative to the permission check, and the clock-skew shortcut. `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465` (deferred: owner: must-fix only; goes to the follow-up issue)

### False positives

## Local Review
**Status**: failed
**When**: 2026-12-03 17:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: none (the cold read did not run)

**PR**: #659 at `e0524b2`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff; 24 files, +7815 -151)
**Must-fix**: 0 | **Suggestions**: 0

Codex failed: its usage limit ran out ("You've hit your usage limit ... try again at 6:25 PM"), `cross_model_review.sh --pr 659 --agents codex --issue 644` gave EXIT=1, script exit 3. The first attempt, without `--issue`, stopped before any agent ran, because the PR body has no `Closes #N` (part 2 of #644). No other specialist ran, as cold-read mode requires, so this entry holds no review of the diff. The cold read is still owed for PR #659: re-run it with `--issue 644` after Codex's limit resets.

### Findings
- [ ] Cold read not done: Codex was over its usage limit; re-run `/review-code 659 (cold read, cross-model only: codex; ...)` after 6:25 PM

## Checkpoint
**Status**: complete
**When**: 2026-12-03 17:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (Codex hit its usage limit, resetting at 18:25 local; Gemini failed twice today with an empty response in headless mode, so no other agent is available today; retry the Codex cold read after the reset)
**After**: phase-failed
**Decision**: retry

The cold read is re-dispatched after 18:25 -05:00 with the cold-read task line, Codex, and --issue 644 for cross_model_review.sh (the PR body has no Closes line).

## Local Review
**Status**: complete
**When**: 2026-12-03 18:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #659 at `ff812321`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 6

Codex ran (EXIT=0) on the title, URL and final diff only and rated seven findings; the lead judged each in the code. One is confirmed as must-fix; six are kept as suggestions for the follow-up issue under the owner's must-fix-only rule.

### Findings
- [x] (must-fix) git and gh calls start in a new session (`start_new_session=True`) and there is no TERM handler, so when the runner stops the check's process group (timeout or interrupt) the in-flight git/gh survive, contradicting the runner's "A check leaves nothing running"; confirmed in code (no signal handler in the library, the shim execs main.py) — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465`

### For the follow-up issue (#687)
- [x] (suggestion) sitrep_carried.sh rereads the roadmap blob with plain `git cat-file` after the protected read; pass the prepared file so both use the protected read (the blob was just read locally, so a lazy fetch needs it pruned in between) — `.agent/background_checks/done_not_closed:172` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) a repo removed from the list is ignored by needs_judging (documented), so a standing finding citing only that repo stays shown — `.agent/background_checks/done_not_closed_lib/state.py:180` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) a blame timeout leaves roadmap items with no date, no citation verifies, and the verdict is cached on the same fingerprint until a repo moves; keep such items eligible for retry — `.agent/background_checks/done_not_closed_lib/main.py:250` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) citation visibility is a substring test on the shown text, so a visible line containing another match's `repo:path:` marker credits a hidden match — `.agent/background_checks/done_not_closed_lib/judge.py:326` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) the no-change fast path assumes the tip's commit time bounds every reachable commit; skewed timestamps can give a model-free "not done" — `.agent/background_checks/done_not_closed_lib/main.py:390` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) when the last item closes the Skip path saves state but writes no measure.json, so that run's closed_after is not published — `.agent/background_checks/done_not_closed_lib/main.py:297` (deferred: owner: must-fix only; goes to the follow-up issue #687)

## Implementation
**Status**: complete
**When**: 2026-12-03 18:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #659 at `09b4b5c4`
**Dispatch**: fresh (address-findings agent was resumed 3 of 3)
**Addressed**: Local Review at `ff812321` (2026-12-03 18:31 -05:00)
**Commits**: 20d56bfb (fix and test), 09b4b5c4 (deferrals)

### Actions
- [x] (must-fix) in-flight git/gh calls (own session) survived the runner's stop of the check's process group: both entry points (main.py, the shim's readonly_exec.py reads) now install stop_calls_on_signal(); a TERM, INT or HUP kills the group of every live call (tracked in _spawn) and ends the process with that signal; a signal during a call's start is handled once its group is recorded; per-call timeouts unchanged — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:465`
- [x] (suggestion) sitrep_carried.sh rereads the roadmap blob with plain `git cat-file` — `.agent/background_checks/done_not_closed:172` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) a repo removed from the list is ignored by needs_judging — `.agent/background_checks/done_not_closed_lib/state.py:180` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) a blame timeout leaves items undated and the verdict cached — `.agent/background_checks/done_not_closed_lib/main.py:250` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) citation visibility is a substring test — `.agent/background_checks/done_not_closed_lib/judge.py:326` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) no-change fast path assumes the tip's commit time bounds every commit — `.agent/background_checks/done_not_closed_lib/main.py:390` (deferred: owner: must-fix only; goes to the follow-up issue #687)
- [x] (suggestion) the Skip path writes no measure.json when the last item closes — `.agent/background_checks/done_not_closed_lib/main.py:297` (deferred: owner: must-fix only; goes to the follow-up issue #687)

### Test
New: `WrapperTest.test_stopped_check_leaves_no_call_running` (test_done_not_closed.py): runs `main.py run` and `readonly_exec.py resolve` with a stub git that records its pid and sleeps, sends TERM and INT to the check's process group, and asserts the stub is gone and the exit status is the signal's. On the old code all four cases failed ("git call <pid> left running"); with the fix they pass.

### Suites (only those for the changed files; the full pre-commit pass is left to the host)
- test_done_not_closed_unit.sh: `Ran 117 tests in 29.602s` / `OK`
- test_done_not_closed.sh: `=== Results: 52 passed, 0 failed ===`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 439 passed, 0 failed`
- test_project_documents.sh not run: its `main.py` match is an unrelated `src/main.py` fixture.
- No suite names readonly_exec.py by file; it is covered by test_done_not_closed_unit.sh.

## Local Review
**Status**: complete
**When**: 2026-12-03 18:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: fresh (the PR reviewer was resumed 3 of 3)
**Verdict**: changes-requested

**PR**: #659 at `e0451254`
**Depth**: Deep (reason: whole diff over 7000 lines, read-only exec wrapper; a narrow must-fix check of ff812321..e0451254 per handoff, no cross-model reviewers per handoff)
**Must-fix**: 1 | **Suggestions**: 1 (for the follow-up issue, per the owner's "must fix only")

The fix in readonly_exec.py is sound for what it covers: every _spawn call is tracked (pid = pgid under start_new_session), a TERM/INT/HUP kills those groups and re-raises with SIG_DFL (exit status is the signal's; os._exit(128+n) as fallback), a signal during Popen is deferred and handled once the pid is recorded, the handler only calls killpg/kill and cannot hang, the model thread runs no calls, and per-call timeouts are unchanged. test_stopped_check_leaves_no_call_running passed here (Ran 1 test, OK). But the must-fix is not closed for the whole check: the shim runs `gh repo view` and sitrep_carried.sh (git and gh) under `timeout`, and `timeout` makes a process group of its own (confirmed here: `timeout 5 sleep 3` from bash got its own PGID; a TERM to a bash group left `timeout -k 5 20 sleep 20` and its sleep running). So a stop of the check's group during those steps leaves gh/git running for up to the step's time plus 5 s, the same defect. Cross-model: skipped (narrow check, per handoff).

### Findings
- [x] (must-fix) the shim's `timeout -k 5 "$t"` around sitrep_carried.sh and `gh repo view` leads a process group of its own, so the runner's TERM to the check's group leaves those gh/git calls running (confirmed by a group-TERM test); keep them in the check's group (e.g. `timeout --foreground`, or a TERM/INT/HUP trap in the shim that kills the timeout's group) and extend the new test to that step — `.agent/background_checks/done_not_closed:172` (also :177, :212)

### For the follow-up issue (#687)
- [x] (suggestion) an exception escaping _spawn between `_LIVE.add` and `_LIVE.discard` (e.g. an OSError from os.read) leaves the pid in _LIVE with the child unkilled; once reaped the pgid can be reused and a later signal would killpg it; discard in a finally and kill the group on the way out — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:501` (deferred: owner: must-fix only; goes to the follow-up issue #687)

## Implementation
**Status**: complete
**When**: 2026-12-03 20:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #659 at `eee1417d`
**Dispatch**: resumed (agent a248ee01287764197, resume 1 of 3)
**Addressed**: Local Review at `e0451254` (2026-12-03 18:47 -05:00)
**Commits**: f2f02f2f (fix and test), eee1417d (deferral)

### Actions
- [x] (must-fix) the shim's `timeout -k 5` around sitrep_carried.sh and `gh repo view` led a group of its own, out of the runner's stop: the shim now runs them through `bounded()` (a background job it waits on) and a TERM/INT/HUP trap kills each job's group, then ends the shim with that signal; the per-call timeout still cuts the whole call; the permission lookup reads gh's output through a file so its job is the shim's own — `.agent/background_checks/done_not_closed:172` (also :177, :212)
- [x] (suggestion) discard/kill in a finally in _spawn — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:501` (deferred: owner: must-fix only; goes to the follow-up issue #687)

### Test
Extended `WrapperTest.test_stopped_check_leaves_no_call_running` with a third entry, the shim's `done_not_closed run`, with a stub gh that records its pid and sleeps (it is reached in prepare under `timeout`). On the old shim both cases failed: TERM left the gh call running ("gh call <pid> left running"), and INT made the shim wait out the call (proc.wait timed out after 20 s). With the fix all six cases pass.

### Suites (only those for the changed files; the full pre-commit pass is left to the host)
- test_done_not_closed_unit.sh: `Ran 117 tests in 30.299s` / `OK`
- test_done_not_closed.sh: `=== Results: 52 passed, 0 failed ===`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 439 passed, 0 failed`

## Local Review
**Status**: complete
**When**: 2026-12-03 20:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a07f65d25aa5cc462, resume 1 of 3)
**Verdict**: approved

**PR**: #659 at `88bb5622`
**Depth**: Deep (reason: whole diff over 7000 lines, read-only exec wrapper; a narrow must-fix check of e0451254..88bb5622 less the main merge (f2f02f2f) per handoff, no cross-model reviewers per handoff)
**Must-fix**: 0 | **Suggestions**: 0

The must-fix of the last round is fixed (f2f02f2f). bounded() runs each shim call that was under `timeout` (sitrep_carried.sh at done_not_closed:197 and :202, gh repo view at :239) as a background job of the shim's own shell, prepare runs in that shell (not a subshell), and `wait` returns at once on a trapped signal; on_stop KILLs each job's group (timeout leads one, and sitrep_carried.sh's gh calls stay in it), falling back to the pid when the child has not yet set its group, then resets the trap and re-raises, so the exit status is the signal's. The gh call writes through a file so its job is the shim's, not a command substitution's. No other `timeout`, setsid or trap in the shim's sourced helpers or sitrep_root.sh. Per-call timeouts unchanged (`timeout -k 5 "$t"` as before; rc 124/137 still reach the caller). test_stopped_check_leaves_no_call_running passed here at 88bb5622 (Ran 1 test, OK), no leftover processes; I could not rerun it against the old shim (the swap was denied), so "fails on the old shim" rests on the implementation entry. Cross-model: skipped (narrow check, per handoff). No new must-fix found.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-03 20:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac86659ac97193824, resume 1 of 3)
**Reviews-read**: none

**PR**: #659 at `1c6603b9`
**Sources**: 2 (Local Review @ `88bb5622` (covers 1c6603b9 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

Read the entries after the Integrated Review at e0524b20. The PR has no reviews or conversation comments (no Copilot request). The fetch found 0 check-runs on head 1c6603b9 and printed no warning, so CI is none (ci_wait is never). The failed cold read at e0524b2 was redone at ff812321. Both must-fixes since then are closed: the cold read's (in-flight git and gh calls outlived a stop of the check's group) was fixed in 20d56bfb, and dc656996's (the shim's `timeout` led a group of its own outside the runner's stop) was fixed in f2f02f2f. The re-review at 88bb5622 approved both fixes, and I checked the code: `bounded()` and the TERM/INT/HUP trap in `.agent/background_checks/done_not_closed` (lines 70-87, used at 197, 202, 239), and `_LIVE` with `stop_calls_on_signal()` in `readonly_exec.py` (lines 271-288, 501, 542). 88bb5622..1c6603b9 changes only this issue's progress.md. Owner's rule "must fix only": the seven suggestions are deferred to #687 (items 10-16 there).

### Findings
- [x] (suggestion, Local Review @ ff812321) sitrep_carried.sh rereads the roadmap blob with plain `git cat-file` after the protected read — `.agent/background_checks/done_not_closed:172` (deferred: owner: must-fix only; follow-up issue #687)
- [x] (suggestion, Local Review @ ff812321) a repo removed from the list is ignored by needs_judging, so a standing finding citing only that repo stays shown — `.agent/background_checks/done_not_closed_lib/state.py:180` (deferred: owner: must-fix only; follow-up issue #687)
- [x] (suggestion, Local Review @ ff812321) a blame timeout leaves items undated and the verdict cached until a repo moves — `.agent/background_checks/done_not_closed_lib/main.py:250` (deferred: owner: must-fix only; follow-up issue #687)
- [x] (suggestion, Local Review @ ff812321) citation visibility is a substring test on the shown text — `.agent/background_checks/done_not_closed_lib/judge.py:326` (deferred: owner: must-fix only; follow-up issue #687)
- [x] (suggestion, Local Review @ ff812321) the no-change fast path assumes the tip's commit time bounds every reachable commit — `.agent/background_checks/done_not_closed_lib/main.py:390` (deferred: owner: must-fix only; follow-up issue #687)
- [x] (suggestion, Local Review @ ff812321) the Skip path writes no measure.json when the last item closes — `.agent/background_checks/done_not_closed_lib/main.py:297` (deferred: owner: must-fix only; follow-up issue #687)
- [x] (suggestion, Local Review @ e0451254) an exception escaping _spawn between `_LIVE.add` and `_LIVE.discard` leaves a pid tracked and its child unkilled; discard in a finally — `.agent/background_checks/done_not_closed_lib/readonly_exec.py:501` (deferred: owner: must-fix only; follow-up issue #687)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-03 20:19 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner chose "Merge (Recommended)" for PR #659 (part 2 of #644).

## Checkpoint
**Status**: complete
**When**: 2026-12-04 08:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (part (c) is only an outline in the plan, and the plan changed after its last review; the owner said "yes, start part c")
**After**: plan
**Decision**: revise

Plan part (c) in full (the sit-rep reads the nightly results), against what parts (a) and (b) merged.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 09:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `084e5060`

Revised the plan: parts (a) and (b) marked delivered (pull requests 647 and 659), part (c) given in full against the merged code (`sitrep_background.sh --root <dir>` and `--finding <owner/repo#N>`, key=value output, skill steps 5, 6 and 8, `test_sitrep_background.sh`, design, knowledge and script-reference text). Interface changes from the outline: `--root` takes a directory, output is key=value lines with `background=off`. Part (d) stays an outline.

## Plan Review
**Status**: complete
**When**: 2026-12-04 08:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #644 — nightly background checks with a local model
**Plan**: `.agent/work-plans/issue-644/plan.md` at `084e5060`
**Branch**: `feature/issue-644`
**Scope of this review**: part (c) only, against what merged in pull requests 647 and 659 (`background_checks.sh`, `.agent/background_checks/done_not_closed_lib/`, `.claude/skills/sitrep/SKILL.md`, `sitrep_root.sh`, `sitrep_ci_main.sh`, `_project_registry.sh`, `docs/design.md#background-checks`).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One script, one skill edit, one test suite, docs; one pull request. |
| Issue alignment | Needs work | Issue part 4 (findings with evidence and run date under Problems; a failed or missing run shows as a stale date) is covered, but the 20-finding cap with oldest first can hide new findings (finding 1), against part 5's "a finding already shown is ... not repeated as new". Serves: Goals "Quality of the work", "Trust, control and information", "Flexibility"; `docs/design.md#background-checks`, `docs/design.md#documentation-layers` — goals exist under README.md#workspace-goals, anchors exist. |
| File targeting | Good | Files table matches the consequences; `script_reference.md`, hook-scope entry and knowledge note included. |
| Consequences | Needs work | The offered `mark-wrong` command lacks a printed root name and safe quoting of ids (findings 2, 3); a parent root's behaviour is unstated (finding 4). |
| Principle alignment | Good | Read-only, failed/skipped never read as clean, skill calls tested from SKILL.md text, design updated in the same pull request. |
| ADR compliance | Good | 0011, 0016, 0017 addressed as stated; 0013 not triggered. |
| ROS conventions | N/A | Workspace plan. |

Verified against merged code: `results.json` shape and the `--check` keep rule (`background_checks.sh` lines 860-895), `record()` storing no findings for a non-`ran` check, `list_roots` (main checkout settings, exit-2 invalid project file, parent roots skipped), `mark-wrong <root> <check> <id> [<fingerprint>]` with a 64-hex fingerprint, `done_not_closed` measure `{shown, marked_wrong, closed_after}`, finding `fingerprint` and `roadmap:<repo>:<key>` ids, `sitrep_root.sh` keys (`type`, `project`, `pr_source`), step 5's block already guarding `pr_source=none`, and the design Target bullet (which already names "a run older than two days").

### Findings

1. **[Issue alignment]** Cap order hides new findings. `done_not_closed` republishes every finding still shown each night (`state.shown`), so the list grows; printing the 20 oldest `first_seen` first means once 20 accumulate, a new finding is only in `background_findings_more=`. Print newest `first_seen` first (or always print findings first seen in this run, then the rest up to the cap), and mark each line new or "shown since <first_seen>" so an old finding is not read as news. Add the test: 25 findings with 3 new, all 3 printed.
2. **[Consequences]** The `mark-wrong` offer needs the root's store name, which no output line carries (the plan says the command is built only from `check`, `id` and `fingerprint`). Print `background_root=<_workspace|project name>` and build the offer from it. The command path must run from where the owner is: the absolute `background_checks.sh` path (the main checkout's, or `$WS_ROOT`'s), not a bare name, since a project session's cwd is not the workspace.
3. **[Consequences]** Ids are not safe as cleaned text. A roadmap id is `roadmap:<repo>:` plus the lower-cased title (`roadmap_key`), so it can hold `'`, `$`, backticks; plain single quotes break on `'`. The `id` and `fingerprint` fields must be printed exactly (not cut at 300, not cleaned), the offer quoted with `'\''` escaping (or `printf %q`), and an id holding a tab, newline or control character gets no offer (a line saying why) rather than a cleaned id that `mark-wrong` would not match. Test: a roadmap id with `'` and `$` whose printed offer, run against a stub, receives the exact id.
4. **[Consequences]** Parent roots. `sitrep_root.sh` gives `project=<parent name>` for a session in a parent root, and `background_checks` may be set in a parent's file (`_project_registry.sh` validates it for every type), but the runner never runs a parent. As planned the script would print `background=none (no background run recorded)` forever. State and test: a parent root prints `background=off` (or `skipped (a parent root: checks run for its instances)`), matching `list_roots`.
5. **[Issue alignment]** The staleness rule is ambiguous: "whole days from `finished`" with "older than two days" can mean age_days > 2, which needs about three missed nights before a line shows. Define it on elapsed time (stale past 48 hours) so one missed night shows by the next morning's sit-rep, and make the threshold test exact (47 h, 48 h, 49 h).

Suggestions (not blocking):
- A skipped night (card busy, run limit) records the check with no findings, so earlier findings vanish from the sit-rep until the next run; word the skipped line so it says findings from earlier nights are not shown until the check runs again.
- `--finding` for step 5: say explicitly that the call is inside the existing `src != none` guard, so no `none#N` usage error reaches stderr.

### The host's four choices

- `--root <dir>`: agreed; matches `sitrep_carried.sh`/`sitrep_ci_main.sh` and avoids one flag with two meanings. Mechanism.
- `key=value` output and `background=off`: agreed; it is the Problems convention, and telling "nothing on" from "did not run" is the right call. Mechanism.
- Two-day limit: already in the design's Target bullet from the reviewed part (a) plan, so not a new decision; only its exact rule needs fixing (finding 5).
- 20-finding cap: the cap is mechanism; the oldest-first order changes what the owner sees (finding 1).
- `mark-wrong` printed with the fingerprint, never run: agreed; it keeps the sit-rep read-only, and `mark-wrong` uses the fingerprint to refuse a mark on text that changed since the owner read it (`main.py` lines 497-523). Needs findings 2 and 3 to be runnable.

### Summary

Part (c) is well grounded in the merged code and its interface changes are sound mechanism. Five small fixes before implementing: newest findings must not fall behind the cap, the offer needs the root name, exact ids and safe quoting, a parent root must read as off, and the stale threshold needs one exact rule.

### Recommended Actions

- [ ] Order findings newest first (or new ones always shown) and mark new vs shown before; test with 25 findings
- [ ] Print `background_root=` and build the offer with an absolute script path
- [ ] Print `id` and `fingerprint` exactly; shell-quote the offer safely; no offer for an id with control characters; test with `'` and `$`
- [ ] Define and test a parent root's output (`off`)
- [ ] Define staleness on elapsed hours (past 48 h) and test at the threshold

## Checkpoint
**Status**: complete
**When**: 2026-12-04 08:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review needs-work: five must-fixes, all mechanism; the four interface choices accepted as mechanism, listed for the owner's veto)
**After**: plan
**Decision**: revise

## Plan Authored
**Status**: complete
**When**: 2026-12-04 09:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a1e96c2ea4a817daf, resume 1 of 3)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `966f0bce`

Revised part (c) after the plan review of 084e5060: newest findings first with new ones never cut by the cap, `background_root=` and an absolute `background_script=`, exact id and fingerprint with safe quoting and no offer for a control-character id, a parent root prints `background=off`, stale means more than 48 hours (tested at 47, 48 and 49), skipped lines say earlier findings are not shown, and the step 5 call sits inside the `pr_source` guard. Parts (a), (b) and (d) untouched.

## Plan Review
**Status**: complete
**When**: 2026-12-04 08:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready
**Dispatch**: resumed (agent aaa04a3579d3dc32e, resume 1 of 3)

**Issue**: #644 — nightly background checks with a local model
**Plan**: `.agent/work-plans/issue-644/plan.md` at `966f0bce`
**Branch**: `feature/issue-644`
**Scope of this review**: narrow re-review of part (c): whether the revision at `966f0bce` answers the five must-fixes and two suggestions of the Plan Review at `19d7cc21` (plan `084e5060`), and whether the answers add a new must-fix. Read: the Checkpoint `a69a8cba` (host: revise; the four choices and the 20 cap stand), the plan diff `084e5060..966f0bce`, and `done_not_closed_lib/state.py` (`today()`, `shown_first`).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged: one script, one skill edit, one suite, docs. |
| Issue alignment | Good | New findings are never cut and are marked new or old (issue part 5); one missed night shows as stale (issue part 4). |
| File targeting | Good | Unchanged. |
| Consequences | Good | The offer now has the root, an absolute script path, the exact id and fingerprint, and shell-safe quoting; a parent root is `off`. |
| Principle alignment | Good | Each answer comes with its test case. |
| ADR compliance | Good | Unchanged. |
| ROS conventions | N/A | Workspace plan. |

### Earlier findings, as answered

1. Cap order: answered. Newest `first_seen` first, every `new` finding printed past the cap, up to 20 `old` after, `<new|old>` field, tested with 25 findings of which 3 are new and with 25 old.
2. Root name and path: answered. `background_root=` and `background_script=` (the main checkout's, absolute) printed, the offer built from them, tested from a project root.
3. Exact ids: answered. `id` and `fingerprint` neither cleaned nor cut, `'\''` quoting, no offer and a `background_finding_note=` line for an id with a control character or a bad fingerprint, tested by running the skill's own step 6 offer against a stub that records its arguments.
4. Parent root: answered. `background=off` when `project` is a parent-type registration, tested with a parent that has `background_checks` set and a results file present.
5. Staleness: answered. Stale when more than 172800 seconds, `background_age_hours=`, tested at 47, 48 and 49 hours (stale only at 49).
- Suggestion (skipped night): answered; the skipped and failed lines say earlier findings are not shown until the check runs again.
- Suggestion (`--finding` guard): answered; the call sits inside the `pr_source` not `none` guard.

### Findings

No new must-fix. Two suggestions for implementation, not blocking:

1. **[Issue alignment]** `new` is defined as `first_seen` equal to the date of the check's `started`. `first_seen` is the local date when the finding is first shown (`state.today()`, written at the end of the run), and `started` the start, so a run that crosses midnight (a manual evening run) labels its new findings `old`, and they could then fall behind the cap. Use `first_seen` on or after the `started` date instead; same tests plus one run started 23:50 with `first_seen` the next day.
2. **[Scope]** With new findings exempt from the cap, a first night on a large root prints every finding. That is the intended trade (new is never cut); mention it in the knowledge note's sit-rep section so a long first list is expected.

### Summary

All five must-fixes and both suggestions are answered correctly and each has a test. Ready for implementation; the two notes above can be taken during it.

### Recommended Actions

- [ ] Compare `first_seen` on or after the check's `started` date for `new` (and test a run crossing midnight)
- [ ] Say in the knowledge note that new findings are not capped, so a first run can list many

## Checkpoint
**Status**: complete
**When**: 2026-12-04 08:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review ready, no must-fix; the two notes go to the implementer)
**After**: plan
**Decision**: proceed

## Implementation
**Status**: complete
**When**: 2026-12-04 09:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Plan**: `.agent/work-plans/issue-644/plan.md` at `966f0bce`, part (c)
**Commits**: c8bd5f7b (script, skill, tests), c5cc6a00 (design, knowledge, script reference)

### Built
- `.agent/scripts/sitrep_background.sh --root <dir> [--finding <owner/repo#N>]`: read-only, bash and jq; states off, none, unknown, ok; per switched-on check its status (ran, skipped, failed, missing), start, age and reason; findings of checks that ran, new first and never cut, old ones filling to 20 lines, then a count; stale past 172800 s; the measure's three counts; id and fingerprint exact or empty with a note; other text cleaned and cut at a word.
- Sitrep skill: step 5 notes a `nightly` row on the next step's issue (inside the `pr_source` guard); step 6 gains a second block that prints the facts and a `'\''`-quoted `mark-wrong` offer after each finding with an id, and a Background checks bullet; step 8 template and "What it is" updated; step 7 and the run record untouched.
- Plan-review notes taken: new is `first_seen` on or after the check's start date (tested with a run started 23:50); the knowledge note says new findings are never cut, so a first night lists every finding.

### Tests
`test_sitrep_background.sh` (new, 75 checks): every state in the plan, the skill's step 5 and step 6 blocks read from SKILL.md, the offer run against a stub runner with an id holding `'`, `$` and a backtick. Without the code each fails (the script is new); mutations checked one at a time, each making the suite fail: `>=` to `==` for new (midnight case), cap applied to new ones, stale at `>=`, parent check removed, control-character id check removed, failed/skipped findings shown, cleaning removed, case-sensitive repo match, off check removed, the skill's quoting removed, the step 5 call's argument changed.

### Suites (only those for the changed files; the full pre-commit pass is left to the host)
- test_sitrep_background.sh: `Results: 75 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 450 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 293 passed, 0 failed`
- test_sitrep_checks.sh: `test_sitrep_checks: 312 passed, 0 failed` (first run 311/1: a "; " inside a step 8 template bullet; reworded, rerun)
- test_background_checks.sh: `=== Results: 238 passed, 0 failed ===`
- test_checkpoint_269.sh 43/0, test_issue_repo.sh 116/0, test_plugin_manifest.sh 12/0, test_package_issue_loop.sh 228/0, test_design_anchors.sh 82/0, test_dispatch_phase.sh 244/0, test_review_code_convergence.sh 54/0, test_project_integration_audit.sh 286/0, test_user_tier_install.sh 276/0, test_discover_governance.sh 32/0, test_update_roadmap.sh 26/0, test_project_documents.sh 204/0, test_real_case_path.sh 10/0, test_sitrep_root.sh 94/0, test_ros2_colcon.sh 1810/0, test_merge_pr.sh 187/0, test_run_script_tests.sh 170/0 (each "<n> passed, 0 failed")
- check_design_anchors.sh: exit 0

### Deviations from the plan
- The cap is 20 lines in all with new findings exempt (3 new + 17 old in the plan's own test), not "20 old after the new ones" as one sentence of the plan reads; the test is the plan's.
- `_issue_helpers.sh` is not sourced: nothing in the script uses it (the `--finding` grammar is the plan's own regex).
- A finding with no fingerprint keeps its id and gets an offer without one (the runner's `mark-wrong` takes it as optional); only a fingerprint present and not 64 hex digits blanks both.
- The "never writes" check compares a listing with mtimes and a sha256 of every file, not a single tree hash.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 09:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-644 at `61fd45f8`
**Base**: main
**Depth**: Standard (reason: new sit-rep script and skill change touching governance files (SKILL.md, docs/design.md); about 1000 lines)
**Must-fix**: 5 | **Suggestions**: 2
**Round**: 1 | **Ship**: continue — round 1: 5 must-fix; first round always re-reviews after fixes

### Findings
- [ ] (must-fix) A check whose own run is more than 48 hours old is never reported: a `--check` run refreshes the file's `finished`, and the skill says a `ran` check "prints nothing of its own", so the per-check age is ignored. Its findings can even stay marked "New." Surface per-check staleness (script line or skill rule) and test it (all three reviewers) — `.claude/skills/sitrep/SKILL.md:1184`, `.agent/scripts/sitrep_background.sh:36`
- [ ] (must-fix) The mark-wrong offer is shown in a single-backtick code span, but roadmap ids keep backticks (normalise_key only lowercases), so the displayed command is cut short. Use a fence longer than any backtick run, or a fenced block; test the displayed form, not only the raw line (all three reviewers) — `.claude/skills/sitrep/SKILL.md:1192`, `.claude/skills/sitrep/SKILL.md:1367`
- [ ] (must-fix) Deviation 3 rejected: a finding with no or null fingerprint still gets an offer. done_not_closed refuses it (main.py:511-517) and, once a later run publishes a fingerprint, would mark a text the owner never saw. The header and knowledge note already say no offer. Give it no offer plus a note — `.agent/scripts/sitrep_background.sh:267`, `.claude/skills/sitrep/SKILL.md:1063`
- [ ] (must-fix) Malformed entries get past `problem`: `$d.checks[$c] // empty` skips `false`/`null` entries, which are then shown as `missing`. `findings: false` is read as no findings, and an unknown `status` string passes. Test `has($c)`, require an array for `findings`, and check `status` is ran, skipped or failed (codex, gemini, claude) — `.agent/scripts/sitrep_background.sh:219`
- [ ] (must-fix) When the store or root directory cannot be searched, `-e`/`-L` on results.json are false, so the result reads "no background run recorded" instead of unknown. Check that the parent directories are searchable directories first (codex, gemini; reasoned from stat semantics, not probed, since chmod is not allowed in this run) — `.agent/scripts/sitrep_background.sh:167`
- [ ] (suggestion) `clean` and `has_control` let Unicode format characters through (U+200B-200F, U+202A-202E, U+2066-2069, U+FEFF). Text anyone can write can make a title or offered id look unlike what it is; drop them from text and refuse them in ids — `.agent/scripts/sitrep_background.sh:181`
- [ ] (suggestion) The test says "U+2028 made blanks", but its fixture has no U+2028 or U+2029; add one — `.agent/scripts/tests/test_sitrep_background.sh:371`

## Implementation
**Status**: complete
**When**: 2026-12-04 09:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Dispatch**: resumed (agent a88171577522a2feb, resume 1 of 3)
**Addressed**: Local Review (Pre-Push) at `8aa04ab9` (2026-12-04 09:13 -05:00)
**Commits**: 91ac8670 (fixes, tests, docs)

### Actions
- [x] (must-fix) per-check staleness: a check whose own start is past 48 h while the file is not prints `background_check_stale=<name>\t<started>\t<hours>`; the skill prints "Nightly check <name> last ran <n> days ago (<date>)"; its findings are never new — `.agent/scripts/sitrep_background.sh`, `.claude/skills/sitrep/SKILL.md` step 6
- [x] (must-fix) offer display: step 6 prints `background_offer_shown=`, the command in a code span whose fence is one longer than the longest backtick run, padded with a space; the skill prints that form as written — SKILL.md step 6 block and bullet, step 8 template
- [x] (must-fix) no or null fingerprint: no offer, id blanked, note "no mark-wrong offer: no fingerprint"; the block also requires a fingerprint — sitrep_background.sh, SKILL.md
- [x] (must-fix) strict entries: a present switched-on entry must be an object with status ran, skipped or failed and a findings list of objects (`has($c)`, not `//`), else `unknown (results.json: a switched-on check's entry is malformed)`
- [x] (must-fix) unsearchable store or root folder: each of the store and the root folder, when it exists, must be a searchable directory; a missing results.json is "none" only when `stat` says "No such file or directory", else unknown
- [x] (suggestion) U+200B–U+200F, U+202A–U+202E, U+2066–U+2069, U+FEFF dropped from text; an id holding one gets no offer ("id has an invisible format character")
- [x] (suggestion) the cleaning fixture holds U+2028 and U+2029 (and the hidden characters), checked in the fixture file itself

### Test
test_sitrep_background.sh 75 → 95 checks. Run against the script and skill as they were before the fix (c5cc6a00), 19 fail: store under a file, root folder a file, store a file, stat permission denied (stub `stat`, no chmod); entries `false`, `null`, `findings: false`, no findings, status `weird`; the check-stale line and its finding not new; cleaning of hidden characters; the notes list, no/null fingerprint, bidi id; one offer only, the no-fingerprint note, the shown code span (CommonMark read-back, id holding a double-backtick run); the step 6 note list. The fixture's U+2028/U+2029 check is a fixture check and passes either way. The real /proc/1/root case was skipped: /proc/1/root is readable here.

### Suites (only those for the changed files; the full pre-commit pass is left to the host)
- test_sitrep_background.sh: `Results: 95 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 450 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 293 passed, 0 failed`
- test_sitrep_checks.sh: `test_sitrep_checks: 312 passed, 0 failed`
- test_checkpoint_269 43/0, test_issue_repo 116/0, test_plugin_manifest 12/0, test_package_issue_loop 228/0, test_design_anchors 82/0, test_dispatch_phase 244/0, test_review_code_convergence 54/0, test_project_integration_audit 286/0, test_user_tier_install 276/0, test_discover_governance 32/0, test_update_roadmap 26/0, test_project_documents 204/0, test_real_case_path 10/0, test_sitrep_root 94/0, test_ros2_colcon 1810/0 (each "<n> passed, 0 failed")
- check_design_anchors.sh: exit 0 (design bullet rewrapped, still 8 lines; section 88, file 1506, the change-log row stands)

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 09:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a89ace787896d7fb1, resume 1 of 3)

**Branch**: feature/issue-644 at `f80cb79a`
**Base**: main
**Depth**: Standard (reason: narrow fix-round check of the round 1 findings and fix diff 8aa04ab9..f80cb79a, per handoff; no cross-model reviewers this round)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 2 | **Ship**: recommended — no must-fix findings; all 7 round 1 findings fixed and tested

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 09:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 2 approved with no findings; full pre-commit pass on d72fab59 passed, every hook and suite)
**After**: publish
**Decision**: publish

## Local Review
**Status**: complete
**When**: 2026-12-04 09:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #688 at `41ea5c4b`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 2 | **Suggestions**: 3

### Findings
- [ ] (must-fix) Fingerprint check `test("^[0-9a-f]{64}$")` accepts 64 hex digits plus a trailing newline (jq's `$` matches before a final newline; confirmed with jq), so the newline is printed and splits the background_finding record; anchor with `\z` or check length, and add a test — `.agent/scripts/sitrep_background.sh:304`
- [ ] (must-fix) The reader never checks results.json's `root` field (the runner writes it, background_checks.sh:892) and follows a symlinked store entry the runner itself refuses (background_checks.sh:1016), so another root's findings can show with a mark-wrong offer naming this root; read `unknown` when `.root` differs from the root, or the entry is a symlink — `.agent/scripts/sitrep_background.sh:179`
- [ ] (suggestion) An unreadable settings file reads as `background=off` (settings_get returns 1 for absent key and unreadable file alike); the runner behaves the same, so this is a shared-helper gap rather than a reader bug — `.agent/scripts/sitrep_background.sh:151`
- [ ] (suggestion) Use `printf '%s\n'` rather than `echo` for the two offer lines, so a backslash in an id is never interpreted — `.claude/skills/sitrep/SKILL.md:1068`
- [ ] (suggestion) Finding url is rendered as a link without a scheme check; show it only when it is https:// — `.claude/skills/sitrep/SKILL.md:1207`

## Implementation
**Status**: complete
**When**: 2026-12-04 09:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #688 at `b71ea6f9`
**Dispatch**: resumed (agent a88171577522a2feb, resume 2 of 3)
**Addressed**: Local Review at `bff94741` (2026-12-04 09:34 -05:00)
**Commits**: b71ea6f9 (fixes, tests, docs)

### Actions
- [x] (must-fix) fingerprint check anchored with `\\A[0-9a-f]{64}\\z`: one with a trailing newline gets no id, no fingerprint and the note — `.agent/scripts/sitrep_background.sh:320`
- [x] (must-fix) a results.json whose `root` is not this root (or has none) reads `unknown (results.json: written for root <x>, not <name>)`; `<store>/<root>` or its results.json being a symlink reads unknown — `.agent/scripts/sitrep_background.sh`
- [x] (suggestion) the first settings candidate that exists must be a readable regular file, else `unknown (the settings file <path> cannot be read)`; `settings_get` unchanged
- [x] (suggestion) the step 6 offer lines use `printf '%s\n'` — `.claude/skills/sitrep/SKILL.md:1068`, `:1077`
- [x] (suggestion) `url` is passed only when it is one `https://` address with no blank or control character, else empty; the skill says so — `sitrep_background.sh:332`, `SKILL.md:1207`

### Test
test_sitrep_background.sh 95 → 105 checks. The fixture helper now writes the root's name as `root`, as the runner does. Run against the script and skill before the fix (f80cb79a), 12 fail: another root's file (state and --finding), no root field, the root folder a symlink, results.json a symlink, a folder and a dangling symlink in the settings file's place, the notes list and the fingerprint with a newline, the http/javascript/spaced urls, and under `bash -O xpg_echo` with an id holding `\\n` and `\\c` the shown offer and the recorded mark-wrong arguments (echo cut the line at `\\c`).

### Suites (only those for the changed files; the full pre-commit pass is left to the host)
- test_sitrep_background.sh: `Results: 105 passed, 0 failed`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 450 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 293 passed, 0 failed`
- test_sitrep_checks.sh: `test_sitrep_checks: 312 passed, 0 failed`
- test_checkpoint_269 43/0, test_issue_repo 116/0, test_plugin_manifest 12/0, test_package_issue_loop 228/0, test_design_anchors 82/0, test_dispatch_phase 244/0, test_review_code_convergence 54/0, test_project_integration_audit 286/0, test_user_tier_install 276/0 (each "<n> passed, 0 failed")

## Local Review
**Status**: complete
**When**: 2026-12-04 09:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved
**Dispatch**: resumed (agent a89ace787896d7fb1, resume 2 of 3)

**PR**: #688 at `378ca31e`
**Depth**: Standard (reason: narrow fix-round re-review of the cold read's five findings and diff 41ea5c4b..378ca31e, per handoff; no cross-model reviewers, the cold read ran)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-04 09:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac86659ac97193824, resume 2 of 3)
**Reviews-read**: none

**PR**: #688 at `ea6f763c`
**Sources**: 2 (Local Review @ `378ca31e` (covers ea6f763c via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

This is the first triage of #688 (part (c) of #644: the sit-rep shows the nightly results); I read only the entries after my #659 triage at 39e7da62. The PR has no reviews or conversation comments (no Copilot request). The fetch found 0 check-runs on head ea6f763c and printed no warning, so CI is none (ci_wait is never). The cold read at 41ea5c4b raised two must-fixes and three suggestions. b71ea6f9 fixed all five, and the re-review at 378ca31e approved with no findings. 378ca31e..ea6f763c changes only this issue's progress.md. I checked the two must-fixes in the code. The fingerprint test in `.agent/scripts/sitrep_background.sh:320` is now `\A[0-9a-f]{64}\z`: jq returns false for 64 hex digits plus a newline and true without it. A results.json written for another root, a symlinked store entry and a symlinked results.json now read unknown (lines 193 and 263). test_sitrep_background.sh at the head: Results: 105 passed, 0 failed. The two stale entries the helper listed (Local Review (Pre-Push) at 61fd45f and the cold read at 41ea5c4b) were closed by b71ea6f9 and the later approvals. No open findings.

### Findings

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 09:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner chose "Merge (Recommended)" for PR #688 (part (c) of #644).

## Checkpoint
**Status**: complete
**When**: 2026-12-04 10:04 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (part (d) is only an outline in the plan; the owner said "yes, start part d")
**After**: plan
**Decision**: revise

Plan part (d) in full (the nightly timer), against what parts (a) to (c) merged.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 11:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a1e96c2ea4a817daf, resume 2 of 3)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `2ee2ac5c`

Revised the plan: part (c) marked delivered (pull request 688), part (d) given in full against the merged runner: the two user units (off until `--enable`, `install` neither enables nor starts), `KillMode=mixed`, `TimeoutStartSec` of the run limit plus 600, `TimeoutStopSec=240` derived from a new 60-second cap on the snapshot retaken after a signal, `status` comparing the unit's limit with `background_run_limit`, tests that install nothing (stub `systemctl`, sandbox unit directory, `systemd-analyze --user verify` only when present), and the design and knowledge text changed. Five changes to the outline are listed with reasons.

## Plan Review
**Status**: complete
**When**: 2026-12-04 10:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work
**Dispatch**: resumed (agent aaa04a3579d3dc32e, resume 2 of 3)

**Issue**: #644 — nightly background checks with a local model
**Plan**: `.agent/work-plans/issue-644/plan.md` at `2ee2ac5c`
**Branch**: `feature/issue-644`
**Scope of this review**: part (d) only (the nightly timer), against what merged: `.agent/scripts/background_checks.sh` (signal handling `on_signal`, `run_bounded`, `run_one`'s two snapshots, `model_installed`, `probe_card`, `cmd_run`'s lock and work-directory cleanup), `.agent/settings.local.example`, `.agent/knowledge/background_checks.md`, `docs/design.md#background-checks`. Read: Checkpoint `728e9bcd`, Plan Authored `6e5795b2`, and the host's decisions in the dispatch. Also checked on this machine: `ollama.service` is a system unit (`/etc/systemd/system/ollama.service`; `systemctl --user cat ollama.service` fails); systemd 259; `Linger=yes` for this user.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One script, one small runner change, tests, docs; one pull request. |
| Issue alignment | Needs work | Covers issue part 6 and the four deferred items. `--after` cannot order a user unit after the system `ollama.service` (finding 1). Serves: unchanged goals and `docs/design.md#background-checks`; anchors exist. |
| File targeting | Good | Runner, new script, tests, hook scope, knowledge note, script reference, settings example, design. |
| Consequences | Needs work | The residual stop is described against the wrong steps (finding 2); `status` would compare a PATH that depends on the caller's shell (finding 3). |
| Principle alignment | Good | Installs nothing in tests, `status` read-only, the stop-time number tied to the runner's text by a test, a skip printed as SKIP. |
| ADR compliance | Good | 0016 (not promoted to the user tier), 0017 (design in the same pull request); 0009 not triggered. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment]** `--after` does nothing for the model server this machine runs. `ollama.service` is a system unit, and a user manager's `After=` cannot name a system unit (the user manager does not see it), so `After=ollama.service` in a user unit is silently dead. The `Persistent=true` catch-up at boot is when ordering matters, and it would not hold. Either drop `--after` (the runner already probes the model and records `skipped` when it does not answer, which the sit-rep shows), or keep it for user units only and have `install` refuse, and `status` say, when the named unit is not a user unit (`systemctl --user cat <unit>` fails). Test the refusal with the stub. The knowledge note says what happens at a boot catch-up when the server is not up yet (that night's model checks are skipped).
2. **[Consequences]** The residual stop names the wrong steps. In the merged runner the first snapshot runs through `run_bounded` in the background (`run_one`, the `before` snapshot) and is cut at once by a signal (recorded `skipped: run interrupted`). The steps that run in the foreground, and therefore delay the trap, are `adapter repos` (600 s), the model probe (`curl --max-time` up to 10 s), the card probe (up to 30 s plus the grace) and the retaken second snapshot. Only `adapter repos` can outlast `TimeoutStopSec=240`. Name that one in the plan, the knowledge note, the design bullet and the header, and check that the probes fit inside the 240 s derivation (a probe of 30 + grace, then a retake of 60 + grace, plus the leftover sweep, is under 240).
3. **[Consequences]** `status` and a second `install` compare against "what `install` would write now", but the unit records the installer's `PATH`. Run from another shell (an agent session, a venv), every `status` would report a differing `Environment=PATH` line and a second `install` would rewrite the unit. `status` should read `PATH` from the file, as it reads `--after` and the time, compare the other lines, and show `PATH` as a fact. Test: `status` from a different `PATH` reports the units as matching.

Suggestions (not blocking):
- Record a cleaned `PATH`: absolute directories that exist, without the session's scratch directories (under `/tmp`) or relative entries, so an install from an agent session does not bake its temporary directories into the unit.
- `remove` runs `daemon-reload` after deleting the files (the plan says it disables first, not that it reloads after), and the test checks the stub's log for it.
- The stub-`systemctl` text says the real `systemctl` is not reachable because `PATH` is "the system directories without it"; `/usr/bin` holds `systemctl` and `jq`, `git`, `bash` alike. Build the test's `PATH` as a sandbox directory of symlinks to the tools the script needs (no `systemctl`) plus the stub directory; that makes both the "not reachable" claim and the "no `systemctl` on `PATH`" case true.
- `status` prints the lingering state read-only (`loginctl show-user "$USER" -p Linger`), so "will it fire when I am logged out" is answered where the owner looks; the script still never enables it.

### The host's decisions

- 02:30 default, no default `--after`: right; but `--after` itself needs finding 1.
- KILL of the whole cgroup when a stop outlasts `TimeoutStopSec`, documented, not shortened: right as a decision, and safe (the results file is renamed whole, the lock is released with the process, the next run removes the leftover work directory, all in the merged `cmd_run`); the residual's list needs finding 2.
- 60 s snapshot cap and `TimeoutStopSec=240`: right. After TERM the worst case is the check cut within the grace (`timeout --kill-after` in `run_bounded`), the leftover sweep (grace), the retake (cap + grace): 3 x 30 + 60 = 150 s.
- Lingering documented, not done by the script: right; it is a per-user machine choice. It is already on for this user.

### The outline changes

- `--time`, `--unit-dir`, `--force`: agreed (`--unit-dir` is what keeps the tests out of the real directory).
- `install` does not enable: agreed; "off until `--enable`" then holds for files too.
- Refuse when `background_results` is unset: agreed; the runner would exit 2 every night with the same message.
- `PATH` recorded: agreed as needed for a user service; needs finding 3, and the cleaning suggestion.
- Fixed unit names, one pair per machine: agreed; the main checkout's runner already covers every root, and `--force` covers a unit of another checkout.

### Summary

Part (d) is sound and grounded in the merged runner; the stop-time derivation is right. Three fixes before implementing: `--after` cannot reach the system `ollama.service`, the residual stop is about `adapter repos` and not the first snapshot, and `status` must not compare the shell-dependent `PATH`.

### Recommended Actions

- [ ] Drop `--after`, or limit it to user units with a refusal and a `status` line when the unit is not one; document the boot catch-up case
- [ ] Correct the residual stop to `adapter repos` (the first snapshot is cut at once; the probes fit in 240 s) in plan, header, knowledge note and design
- [ ] `status` and a repeat `install` read `PATH` from the unit and compare the other lines; test from a different `PATH`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 10:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review needs-work: three must-fixes, all mechanism; --after is dropped, since the model server here is a system unit a user timer cannot order after, and the runner already records skipped when the model does not answer)
**After**: plan
**Decision**: revise

## Plan Authored
**Status**: complete
**When**: 2026-12-04 12:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a1e96c2ea4a817daf, resume 3 of 3)
**Plan**: `.agent/work-plans/issue-644/plan.md` at `6cc29944`

Revised part (d) after the plan review of 2ee2ac5c: `--after` dropped (boot catch-up consequence documented), the residual stop names `adapter repos` alone, the recorded `PATH` is cleaned and read back from the installed file by `status` and a repeat `install` (tested from a different `PATH`), `remove` runs `daemon-reload`, the tests build `PATH` from a folder of links with no `systemctl`, and `status` shows the lingering setting read-only.

## Plan Review
**Status**: complete
**When**: 2026-12-04 10:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready
**Dispatch**: resumed (agent aaa04a3579d3dc32e, resume 3 of 3)

**Issue**: #644 — nightly background checks with a local model
**Plan**: `.agent/work-plans/issue-644/plan.md` at `6cc29944`
**Branch**: `feature/issue-644`
**Scope of this review**: narrow re-review of part (d): whether the revision at `6cc29944` answers the three must-fixes and four suggestions of the Plan Review at `37ab5dc2` (plan `2ee2ac5c`), and whether the answers add a new must-fix. Read: Checkpoint `349b0c59` (host: revise, `--after` dropped), the plan diff `2ee2ac5c..6cc29944`, and `background_checks.sh` `check_body` (describe before the probes, `R_TOUCHED`).

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Unchanged, one option fewer. |
| Issue alignment | Good | No dead `After=`; the boot catch-up consequence is documented. |
| File targeting | Good | Unchanged. |
| Consequences | Good | Residual names `adapter repos` alone in all four places; `PATH` read from the unit, not compared. |
| Principle alignment | Good | Each answer has its test. |
| ADR compliance | Good | Unchanged. |
| ROS conventions | N/A | Workspace plan. |

### Earlier findings, as answered

1. `--after`: answered by dropping it and the `After=` line, with the boot catch-up skipping that night's model checks stated in the knowledge note; `--after` now exits 1 as an unknown option, tested.
2. Residual stop: answered. `adapter repos` alone is named in the plan, runner header, knowledge note and design bullet; the first snapshot and describe are said to be cut at once.
3. `PATH` in `status`: answered. `status` and a repeat `install` read `PATH` from the file, compare the other lines, show `PATH` as a fact; tested from a different `PATH` (matching, mtime kept).
- Cleaned `PATH`: answered (absolute existing directories, none under `/tmp`, no duplicates; empty refuses, exit 2; tested).
- `remove` reloads: answered (disable, delete, `daemon-reload`, order checked in the stub log).
- Test `PATH`: answered (a folder of links with no `systemctl`, then the stub folder; the "no `systemctl`" case leaves the stub folder out).
- Lingering in `status`: answered (read-only, `Linger=yes`/`no`/not asked, tested with a stub `loginctl`).

### Findings

No new must-fix. Two notes for implementation, not blocking:

1. **[Consequences]** "A stop during a probe is at most 60 s" understates it. Describe runs before the probes (`check_body`), so `R_TOUCHED` is 1 and `R_CUT` 0 when a signal lands in a probe, and the second snapshot is then retaken: card probe 30 + grace 30, then the retake 60 + grace 30, about 150 s. Still under 240, so the number stands; word the header and the knowledge note as "a probe and the retake, at most about 150 s".
2. **[Consequences]** The lingering line uses `"$USER"`; in a stripped environment `USER` can be unset. Use `id -un`.

### Summary

All three must-fixes and four suggestions are answered correctly, each with a test, and no new must-fix follows from them. Ready for implementation.

### Recommended Actions

- [ ] Word the probe-stop bound as the probe plus the retake (about 150 s) in the header and knowledge note
- [ ] Use `id -un` rather than `$USER` for the lingering query

## Checkpoint
**Status**: complete
**When**: 2026-12-04 10:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review ready, no must-fix; the two notes go to the implementer)
**After**: plan
**Decision**: proceed

## Implementation
**Status**: complete
**When**: 2026-12-04 10:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Plan**: `.agent/work-plans/issue-644/plan.md` at `6cc29944`, part (d), with the Plan Review notes at `939e343b`
**Commits**: 0b86f5d0 (runner: stop-snapshot cap and its tests), 382c7733 (timer script, its suite, hook-scope entry, design, knowledge, script reference, settings example)

### Built
- `background_checks.sh`: the second snapshot retaken after a signal is capped at `STOP_SNAPSHOT_CAP` (60 s; test hook `BG_STOP_SNAPSHOT_CAP`, at least 1); a cut retake is `failed: the backstop's second snapshot did not finish (exit 124)`. Header Interrupts paragraph: worst-case stop during a check 3 x 30 + 60 = 150 s, during a probe the probe and its kill then the retake, about 150 s (review note 1), and the `adapter repos` residual.
- `background_checks_timer.sh install|remove|status` as the plan gives it: fixed unit names, oneshot service with `Environment=PATH=` (cleaned), `Nice=10`, `KillMode=mixed`, `TimeoutStartSec` = run limit + 600, `TimeoutStopSec=240`, no `After=`; timer 02:30 / `--time`, `Persistent`, `RandomizedDelaySec=10m`. install never enables without `--enable`; refuses (exit 2) without `background_results`, with an empty cleaned PATH, over another ExecStart without `--force`. remove: disable when enabled or active, delete, daemon-reload. status read-only, lingering via `loginctl show-user "$(id -un)"` (review note 2).
- Docs: design section's timer item to `Now`, `Target` block removed, intro past tense, change-log row; anchor check rc 0. Knowledge note: "Running it nightly", interrupt paragraph with the cap and stop times, line 9 plain. Script reference row; settings example comment (three wrapped lines); hook-scope entry `[test_background_checks_timer.sh]=".agent/scripts"`.

### Deviations from the plan
- The recorded PATH also drops entries under `$TMPDIR` (not only `/tmp`) and entries holding a character outside `[A-Za-z0-9._/+@-]` (a unit file would read a blank, `%`, `$` or a quote as syntax); install also refuses a main checkout path with such a character. Needed so the tests' sandbox (under TMPDIR) is never recorded and a unit file never misparses.
- A repeat `install` without `--time` keeps the installed timer's time (the plan was silent); `--time 02:30` sets it back.
- `remove` also deletes a leftover `timers.target.wants/` link to the timer in the unit directory; `--enable`, `--time`, `--force` are install-only (exit 1 elsewhere).
- `systemd-analyze --user verify` runs with `XDG_RUNTIME_DIR` also in the sandbox; it accepted the units with no output, so nothing was weakened.

### Tests, each failing without its code
- test_background_checks_timer.sh (new, 21 cases, 140 checks): with the timer script absent every case fails (91 failed checks, at least one per case); the derivation case also fails against the runner before 0b86f5d0 (cap unread). Every run uses `env -i`, a sandbox HOME/XDG_CONFIG_HOME/unit directory and a built PATH with stub systemctl/loginctl; each case checks the real `~/.config/systemd/user` listing unchanged. No real unit installed, no timer enabled, no daemon-reload run against the user manager.
- test_background_checks.sh, 3 new cases: the capped retake (took 21 s and was not failed against the old runner), header naming the cap (fails against the old header), no cap without a signal (fails under a mutation that caps the ordinary snapshot too; passes against the old runner by design, it guards the cap's scope).
- test_script_tests_hook_scope.sh: removing the new entry fails it (451 passed, 1 failed).

### Suites (only those for the changed files; the full pre-commit pass is left to the host)
- test_background_checks_timer.sh: `=== Results: 140 passed, 0 failed, 0 skipped ===`
- test_background_checks.sh: `=== Results: 247 passed, 0 failed ===`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 455 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 293 passed, 0 failed`
- test_done_not_closed.sh 52/0, test_sitrep_background.sh 105/0, test_design_anchors.sh 82/0, test_merge_pr.sh 187/0, test_run_script_tests.sh 170/0, test_discover_governance.sh 32/0, test_project_documents.sh 204/0, test_real_case_path.sh 10/0, test_sitrep_root.sh 94/0, test_update_roadmap.sh 26/0, test_sitrep_checks.sh 312/0, test_ros2_colcon.sh 1810/0 (each "<n> passed, 0 failed")
- shellcheck --severity=warning on the four changed shell files: clean; commit hooks passed with `SKIP=validate-script-tests`.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 10:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-644 at `f2ba60cc`
**Base**: 04ca91f4
**Depth**: Deep (reason: ~1500 lines, new script driving systemd plus the runner's stop path; part (d) only)
**Must-fix**: 3 | **Suggestions**: 9
**Round**: 1 | **Ship**: continue — round 1: 3 must-fix; first round always re-reviews after fixes

### Findings
- [ ] (must-fix) Stop bound "about 150 s during a probe" is false: no `STOP` check between describe and the model/card probes, so a stop can run curl 10 + card 30+30 + retake 60+30 (and up to a further GRACE in describe's leftover loop), ~160-190 s; the derivation test checks only 3 x GRACE + cap. Add `[ -n "$STOP" ]` → skipped "run interrupted" after describe and before each probe (makes 150 true), or correct the docs and the test's sum — `.agent/scripts/background_checks.sh:747`
- [ ] (must-fix) `--unit-dir` moves only the files: `install --enable`, `remove` (disable --now) and `status` still drive the real user manager, so `remove --unit-dir <scratch>` disables the real installed timer and `install --unit-dir X` reloads/enables the real one. Skip every `systemctl --user` call (and say so) when the unit dir is not the default, or refuse `--enable`/disable there; test it (Claude lead, codex 1, gemini 2) — `.agent/scripts/background_checks_timer.sh:325`
- [ ] (must-fix) A failed or skipped `daemon-reload` (reload error, or no systemctl) is never retried: a repeat `install` sees "unchanged", skips the reload and exits 0 while the manager runs the old units. Reload whenever systemctl exists (cheap), or check `NeedDaemonReload`; test the retry (codex 2, gemini 4) — `.agent/scripts/background_checks_timer.sh:325`
- [ ] (suggestion) `for entry in $1` glob-expands a PATH entry such as `/opt/*/bin` into real directories that then pass the checks; `local -; set -f` (Claude adversarial, gemini 1) — `.agent/scripts/background_checks_timer.sh:139`
- [ ] (suggestion) A PATH reused from the installed unit is not re-checked against `SAFE_PATH_RE`/the tmp filter, and `unit_value Environment` reads only the first `Environment=` line — `.agent/scripts/background_checks_timer.sh:283`
- [ ] (suggestion) `remove` deletes the files when `systemctl --user` does not answer, leaving a loaded timer that keeps firing while `status` says not installed; refuse (exit 2, files kept) as the "could not be asked" rule implies — `.agent/scripts/background_checks_timer.sh:366`
- [ ] (suggestion) Real `systemctl is-enabled` on an unknown unit prints nothing on stdout (error on stderr), so `status` says "enabled: could not be asked" beside an answered `is-active`, and `remove` warns falsely; the stub prints `disabled` and masks it (gemini 3; not checked against a real manager here) — `.agent/scripts/background_checks_timer.sh:440`
- [ ] (suggestion) `install` does not check that the main checkout's runner exists and is executable before writing and enabling (codex 3) — `.agent/scripts/background_checks_timer.sh:274`
- [ ] (suggestion) A retake that needs KILL exits 137, not 124; the header and knowledge note promise "(exit 124)" (still failed, never unchanged) — `.agent/scripts/background_checks.sh:42`
- [ ] (suggestion) `first_difference` (mapfile) ignores a missing final newline, so `status` can say "matches" where `install` rewrites — `.agent/scripts/background_checks_timer.sh:210`
- [ ] (suggestion) `remove`'s "nothing installed" test misses dangling symlinks at the unit paths that the delete loop would handle (gemini 5) — `.agent/scripts/background_checks_timer.sh:340`
- [ ] (suggestion) Tests: `clean_path` with blanks, `%`, `$`, quotes, globs; `remove` with a failing `disable --now` (exit 2, files kept) — `.agent/scripts/tests/test_background_checks_timer.sh:209`

Deviations judged: all five accepted (PATH filters for $TMPDIR and unit syntax plus the checkout-path refusal; repeat install keeps the time; remove deletes the wants link; install-only options; systemd-analyze with a sandboxed XDG_RUNTIME_DIR).
Cross-model: codex complete (6 findings: 2 taken as must-fix, 2 as suggestions, 2 dropped as contrived: `/var/../tmp` spellings and `mv` onto a directory); gemini complete (13 findings: 2 merged into must-fix, 7 kept as suggestions; LC_ALL, SIGPIPE in `unit_value`, `ExecStart` " run" display, `--runtime` disable and the `settings_get` empty-value worry dropped as low-value or unverified).
Verified: test_background_checks_timer.sh 140 passed, 0 failed, 0 skipped (real ~/.config/systemd/user listing unchanged before and after); shellcheck --severity=warning clean on the four shell files; no unit installed, no systemctl run against the real manager.

## Implementation
**Status**: complete
**When**: 2026-12-04 10:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Dispatch**: resumed (agent ab6f643c303f7d76a, resume 1 of 3)
**Addressed**: Local Review (Pre-Push) at `e043e1bd` (2026-12-04 10:30 -05:00)
**Commits**: 50e81d94 (runner: no probe after a signal, exit 137 wording), a096d4f7 (timer fixes, tests, docs)

### Actions
- [x] (must-fix) No probe and no check is started once a signal has come (`skipped: run interrupted`), so the 150 s bound holds on the probe path; probe timeouts are now `MODEL_PROBE_TIMEOUT`/`CARD_PROBE_TIMEOUT` and the derivation test takes the max of the check, card-probe and model-probe sums — `background_checks.sh` check_body. Test `test_no_probe_after_signal` (card probe not run; model case skipped as interrupted): both fail against the runner before the fix; the derivation test fails against it too (probe constants unread).
- [x] (must-fix) A `--unit-dir` other than the user manager's directory makes no systemctl call at all and says so; `install --enable` with it exits 1; status says "not asked"; the default spelled out (trailing slash) still counts as default. Test `test_unit_dir_makes_no_systemctl_call`: 6 checks fail against the old script.
- [x] (must-fix) `install` runs daemon-reload whenever systemctl is used, so a failed (exit 2, "run install again") or skipped reload is retried. Test `test_install_reload_retried`: 3 checks fail against the old script; `test_install_repeat_unchanged` now expects the reload.
- [x] (suggestion) `clean_path` uses `local -; set -f`. Test `test_clean_path_characters_and_globs` (blank, %, $, both quotes, a glob, via test hook `BG_TIMER_TEMP_ROOTS`): fails with `set -f` removed.
- [x] (suggestion) The kept PATH is re-cleaned and read from the last `Environment=PATH=` line. Test `test_install_reused_path_recleaned`: fails under either mutation (no re-clean; first `Environment=` line only).
- [x] (suggestion) `remove` refuses (exit 2, files kept) when is-active prints nothing. Test `test_remove_refuses_without_answer`: fails against the old script.
- [x] (suggestion) An empty is-enabled is "not enabled"; "could not be asked" now keys on is-active; the stub answers an unknown unit as a real manager does (no stdout, exit 1; is-active `inactive`, exit 3). Tests in `test_status_timer_state` and `test_remove_unknown_unit`: fail against the old script.
- [x] (suggestion) `install` refuses when the runner is not an executable file. Test `test_install_no_runner`: fails against the old script.
- [x] (suggestion) Header and knowledge note say exit 124, or 137 when the retake needed KILL; header test checks it (fails against the old header).
- [x] (suggestion) `first_difference` reports a missing final newline. Check in `test_status_other_execstart_and_hand_edit`: fails against the old script.
- [x] (suggestion) `remove` sees dangling links at the unit paths. Test `test_remove_dangling_links`: fails against the old script.
- [x] (suggestion) Test `test_remove_disable_fails` added (exit 2, files kept, no reload). It passes against the old script too: the old code already stopped on a failed disable; the test pins it.
- Docs: knowledge note ("Running it nightly": runner check, reload every install, remove refusing, `--unit-dir`, globs; interrupt paragraph), script reference row, design bullet and the part (d) change-log row (section 94 lines, file 1513); anchor check rc 0.

### Suites (only those for the changed files; the full pre-commit pass is left to the host)
- test_background_checks_timer.sh: `=== Results: 192 passed, 0 failed, 0 skipped ===`
- test_background_checks.sh: `=== Results: 253 passed, 0 failed ===`
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 455 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 293 passed, 0 failed`
- test_done_not_closed.sh 52/0, test_sitrep_background.sh 105/0, test_design_anchors.sh 82/0, test_merge_pr.sh 187/0, test_run_script_tests.sh 170/0, test_discover_governance.sh 32/0, test_project_documents.sh 204/0, test_real_case_path.sh 10/0, test_sitrep_root.sh 94/0, test_update_roadmap.sh 26/0, test_sitrep_checks.sh 312/0, test_ros2_colcon.sh 1810/0 (each "<n> passed, 0 failed")
- shellcheck --severity=warning on the four shell files: clean. No real unit installed, no systemctl --user run against the real manager; the real unit directory listing was checked unchanged in every timer case.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 10:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7a2ba88588d65fd0, resume 1 of 3)
**Verdict**: approved

**Branch**: feature/issue-644 at `52047840`
**Base**: 04ca91f4
**Depth**: Deep (reason: round 2 narrow re-review of the round-1 findings and the fix diff e043e1bd..52047840, per handoff; no cross-model reviewers this round)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

### Findings
- [ ] (suggestion) The second `STOP` guard (between the model probe and the card probe) has no test: without it a signal during the model probe would still start the card probe (10 + 60 + 90 = 160 s, past the documented 150); `test_no_probe_after_signal` covers only the guard after describe. Add a case with an answering model stub and the signal armed in the model probe — `.agent/scripts/background_checks.sh:772`

All 12 round-1 findings checked fixed: STOP guards before each probe and the derivation test now takes max(check, card probe, model probe) from the runner's named constants; `--unit-dir` other than the manager's directory makes no systemctl call and `--enable` with it is a usage error (a dir resolving to the default stays the default); daemon-reload on every install with systemctl; `set -f` in `clean_path`; a reused PATH is re-cleaned and read from the last `Environment=PATH=` line; `remove` refuses (exit 2, files kept) when is-active prints nothing; empty is-enabled read as "not enabled"; runner checked executable; exit 137 named; missing final newline reported; dangling links handled; the new tests present. BG_TIMER_TEMP_ROOTS: replaces only the `/tmp` default when set explicitly (an unset or empty value keeps `/tmp`, and `$TMPDIR` and the character, absolute and existing-directory filters still apply), the same pattern as the runner's BG_* test hooks; no must-fix.
Verified: test_background_checks_timer.sh 192 passed, 0 failed, 0 skipped (real ~/.config/systemd/user listing hash identical before and after); test_background_checks.sh test_no_probe_after_signal, test_stop_snapshot_capped, test_stop_snapshot_cap_in_header: 13 passed, 0 failed; shellcheck --severity=warning clean on the four shell files. No real install, enable, daemon-reload or systemctl --user call.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 10:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 2 approved; its one suggestion is a missing test for a documented stop bound, a few minutes to add)
**After**: publish
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-04 10:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Dispatch**: resumed (agent ab6f643c303f7d76a, resume 2 of 3)
**Addressed**: Local Review round 2 at `bc54f886` (approved, one suggestion)
**Commits**: 994881e2 (test only)

### Actions
- [x] (suggestion) The signal check between the model probe and the card probe has a test: `test_no_card_probe_after_signal_in_model_probe` in `test_background_checks.sh`. A stub curl answers that the model is installed, then sends TERM to the runner (its farthest ancestor whose argv is exactly `bash <path>/.agent/scripts/background_checks.sh run`, since the command substitution's subshell has the same command line); the runner exits 143, the card probe does not run, the check is `skipped: run interrupted (TERM)`. With the check removed from `check_body` it fails ("the card probe did not run": expected no, actual yes). Five repeat runs passed.

### Suites (only test_background_checks.sh, as asked; the full pre-commit pass is left to the host)
- test_background_checks.sh: `=== Results: 256 passed, 0 failed ===`
- shellcheck --severity=warning on the suite: clean.

## Implementation
**Status**: complete
**When**: 2026-12-04 10:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Dispatch**: resumed (agent ab6f643c303f7d76a, resume 3 of 3)
**Addressed**: the host's full pre-commit pass: `test_background_checks_timer.sh` failed "verify says nothing" under `run_script_tests`
**Commits**: 4cd6b925 (test only)

### Actions
- [x] Cause confirmed: with a long TMPDIR (reproduced with `TMPDIR=<scratchpad>/run-script-tests.XXXXXX/tmp/test_background_checks_timer.sh/tmp`, the case failed "verify says nothing"), the sandbox `XDG_RUNTIME_DIR` given to `systemd-analyze --user verify` puts the socket paths of the system's own user socket units (gpg-agent, snapd, systemd-ask-password) past the socket path limit; verify reports those units ("File name too long ... Refusing"), not ours, and still exits 0.
- [x] Fix in `test_systemd_analyze_verify`: verify gets a short runtime dir, `mktemp -d /tmp/bgv.XXXXXX`, removed after (none left behind); only output lines naming our two units are judged ("verify says nothing about our units"), other lines are printed as a NOTE. Neither run printed a NOTE. Not vacuous: with the generated service changed to `Type=bogus` the case fails on "Failed to parse Type=bogus".

### Suites (test_background_checks_timer.sh only, both ways, as asked; the full pass is left to the host)
- with the long TMPDIR: `=== Results: 192 passed, 0 failed, 0 skipped ===`
- alone: `=== Results: 192 passed, 0 failed, 0 skipped ===`
- shellcheck --severity=warning on the suite: clean. No real systemctl call.

## Implementation
**Status**: complete
**When**: 2026-12-04 10:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Dispatch**: fresh (the implementer was resumed 3 of 3)
**Branch**: feature/issue-644 at `42f07f05`
**Addressed**: host full pass at `c7bb97ec` (script-suite hook guard: "absolute /tmp mktemp destination" at `test_background_checks_timer.sh:712`, `mktemp -d /tmp/bgv.XXXXXX`)
**Commits**: 73696373, 42f07f05 (test only)

### Actions
- [x] The /tmp runtime dir from 4cd6b925 is gone: `test_systemd_analyze_verify` gives verify `XDG_RUNTIME_DIR="$SANDBOX/runtime"` again (inside TMPDIR), and relies on the our-units-only assertion. Under a long TMPDIR verify reports the machine's `systemd-ask-password.socket` ("File name too long ... ignoring") and still exits 0; that line is printed as a NOTE, not failed — `.agent/scripts/tests/test_background_checks_timer.sh:697`
- [x] The NOTE now prints only lines not naming our two units (before, a broken unit of ours showed under "about other units" too) — `.agent/scripts/tests/test_background_checks_timer.sh:719`
- [x] Not vacuous: with the generated service's `Type=` set to `Type=bogus` (temporary edit, reverted) the case fails "verify says nothing about our units" on `agent-workspace-background-checks.service:5: Failed to parse Type=bogus` under the long TMPDIR (2 passed, 1 failed), and the NOTE shows only the socket unit.

### Suites (test_background_checks_timer.sh only; the full pass is left to the host)
- alone: `=== Results: 192 passed, 0 failed, 0 skipped ===` (no NOTE)
- with `TMPDIR=<scratchpad>/run-script-tests.Ab12Cd/tmp/test_background_checks_timer.sh/tmp`: `=== Results: 192 passed, 0 failed, 0 skipped ===` (NOTE about systemd-ask-password.socket); nothing left in that TMPDIR
- guard: `run_script_tests.sh --files .agent/scripts/tests/test_background_checks_timer.sh` passed its /tmp-mktemp lint (no "absolute /tmp mktemp" error) and ran 5 scoped suites, all passed; the lint's grep flags the old file's line 712 and nothing in the current tests dir
- shellcheck (pre-commit hook on both commits): passed. No real systemctl call.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 10:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7a2ba88588d65fd0, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-644 at `5419c88c`
**Base**: 04ca91f4
**Depth**: Deep (reason: round 3 convergence check per handoff: the round-2 suggestion and the test-only diff bc54f886..5419c88c; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

### Findings
- [ ] No issues found. LGTM.

The round-2 suggestion is covered: `test_no_card_probe_after_signal_in_model_probe` has a stub curl answer "installed" and TERM the runner mid-probe, then asserts exit 143, no card probe, `skipped: run interrupted (TERM)`; removing the guard at `background_checks.sh:772` makes the card probe run, which the test catches (implementer's mutation run, consistent with the code). The verify case still judges our units: `rc` must be 0 and no output line may name `agent-workspace-background-checks` (verify prefixes its file and unit messages with the unit's path or name; the implementer's `Type=bogus` mutation failed it), while other units' lines (the long-TMPDIR socket-path noise) are printed as a NOTE only. No change outside tests.
Verified: test_background_checks_timer.sh test_systemd_analyze_verify 3 passed, 0 failed, 0 skipped; test_background_checks.sh test_no_card_probe_after_signal_in_model_probe and test_no_probe_after_signal 8 passed, 0 failed; real ~/.config/systemd/user listing hash identical before and after. My own sandboxed `systemd-analyze verify` run on a deliberately broken unit was denied by the permission system and not retried; the not-vacuous claim rests on the implementer's recorded mutation and my reading. No systemctl call.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 10:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved with no findings; full pre-commit pass on 5419c88c passed, every hook and suite)
**After**: publish
**Decision**: publish

## Local Review
**Status**: complete
**When**: 2026-12-04 10:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #689 at `6a0caa2d`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 2 | **Suggestions**: 4

### Findings
- [ ] (must-fix) install accepts a relative background_results, which the runner rejects every night (background_checks.sh:229); apply the runner's absolute-or-~/ check before writing — `.agent/scripts/background_checks_timer.sh:349`
- [ ] (must-fix) PATH temp filter compares raw strings: an entry with `..` or a symlink resolving under /tmp or $TMPDIR passes and is recorded in the unit; compare resolved paths — `.agent/scripts/background_checks_timer.sh:157-181`
- [ ] (suggestion) a card command whose worker ignores TERM and holds stdout can keep the probe's $(...) open past the stop bound; write the probe's output to a file — `.agent/scripts/background_checks.sh:432`
- [ ] (suggestion) a directory (or symlink to one) at the unit path makes `mv -f` move the temp file inside it and report "wrote"; use `mv -T` or refuse a directory — `.agent/scripts/background_checks_timer.sh:277`
- [ ] (suggestion) remove after a failed daemon-reload: a retry finds no files and exits 0 without reloading — `.agent/scripts/background_checks_timer.sh:421`
- [ ] (suggestion) a signal during the model or card probe is reported as "model server not answering"/"card busy" instead of "run interrupted"; check STOP right after each probe — `.agent/scripts/background_checks.sh:763`

## Implementation
**Status**: complete
**When**: 2026-12-04 11:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Dispatch**: resumed (agent a2a6f36d33ff24f65, resume 1 of 3)
**PR**: #689 at `b1a1e463`
**Addressed**: Local Review at `6a0caa2d` (2026-12-04 10:58 -05:00, cold read, 2 must-fix, 4 suggestions)
**Commits**: b8f26c7d (runner: card probe and STOP), b1a1e463 (timer: four fixes)

### Actions
- [x] (must-fix) install applies the runner's absolute-or-~/ rule to background_results, same wording ("background_results must be an absolute or ~/ path, got '<v>'"), exit 2, nothing written. Test `test_install_relative_store` (relative refused, ~/ accepted); fails against the old script (4 assertions) — `.agent/scripts/background_checks_timer.sh:374`
- [x] (must-fix) `clean_path` compares each entry and each temp root both as written and resolved (`cd -P`/`pwd -P`), so `..` entries and links into a temp root are dropped. Test `test_clean_path_resolves_links_and_dots` (a `x/../../troot/bin` entry, a link into the root, and a root given through a link; all built under the sandbox with the BG_TIMER_TEMP_ROOTS hook); fails against the old script (2 assertions) — `.agent/scripts/background_checks_timer.sh:166`
- [x] (suggestion) the card probe runs through `run_bounded` (output to a file, a signal stops its group at once, its group stopped after it exits). Test `test_card_probe_worker_does_not_hold_the_run`: a worker ignoring TERM on the probe's stdout (no signal: the run took 27 s before, under 15 now, reading 5% kept, worker gone), and a card command ignoring TERM with a stop mid-probe (took 33 s before, under 15 now, exit 143, `skipped: run interrupted (TERM)`). Stop bound during the card probe is now grace + grace + cap + grace = 150 s (header, timer comment and `test_stop_timeout_derivation` updated) — `.agent/scripts/background_checks.sh:432`
- [x] (suggestion) install refuses a directory, or a link to one, at either unit path before writing anything (exit 2, "Nothing written"); `mv -fT` besides. Test `test_install_directory_at_unit_path`; fails against the old script (exit 0, file moved in) — `.agent/scripts/background_checks_timer.sh:277`
- [x] (suggestion) `remove` with nothing installed still runs daemon-reload when systemctl is called (failure: exit 2; --dry-run says it would; no call without systemctl or with --unit-dir). Test `test_remove_reload_retried`; `test_remove`'s "absent" case now expects the reload. Fails against the old script — `.agent/scripts/background_checks_timer.sh:421`
- [x] (suggestion) STOP is checked right after the model probe and right after the card probe. Test `test_signal_during_probe_is_interrupted`: before, "model server not answering" and "card busy (99%)"; now `skipped: run interrupted (TERM)` both — `.agent/scripts/background_checks.sh:763`

### Suites (no full pass; the host owns it)
- test_background_checks.sh: `=== Results: 268 passed, 0 failed ===`
- test_background_checks_timer.sh alone: `=== Results: 221 passed, 0 failed, 0 skipped ===`
- test_background_checks_timer.sh with TMPDIR=`<scratchpad>/run-script-tests.Ab12Cd/tmp/test_background_checks_timer.sh/tmp`: `=== Results: 221 passed, 0 failed, 0 skipped ===`, nothing left in that TMPDIR
- test_done_not_closed.sh: `=== Results: 52 passed, 0 failed ===`; test_script_tests_hook_scope.sh: `455 passed, 0 failed`; test_sitrep_background.sh: `Results: 105 passed, 0 failed`
- the runner's /tmp-mktemp lint regex: no hit in the tests dir. shellcheck hook passed on both commits. No real install, enable, daemon-reload or systemctl --user call.

## Local Review
**Status**: complete
**When**: 2026-12-04 11:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a7a2ba88588d65fd0, resume 3 of 3)
**Verdict**: approved

**PR**: #689 at `4eaf9f40`
**Depth**: Deep (reason: fix-round re-review of the cold read's six findings, narrow per handoff: diff 6a0caa2d..4eaf9f40; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.

All six cold-read findings fixed. (1) install applies the runner's own `read_store` rule (`settings_get` already expands `~/`, so `[[ $store == /* ]]` is the same test). (2) `clean_path` drops an entry when it or its resolved form is under a temp root, written or resolved; it cannot drop a good entry the other way: a root of `/` or an empty root matches nothing (`under` requires a non-root absolute path), resolution only adds a drop when the real directory is under a temp root, and an entry that cannot be entered is now dropped, which the service could not use either. (3) The card probe through `run_bounded` keeps its reading (stdout read from the file; `the reading is kept` 5%, rc unchanged since the subshell execs `timeout`, which leads its own group), and the stop bound holds: TERM to the group, `timeout`'s kill-after GRACE, then the leftover loop GRACE, then the retake 60 + 30 = 150 s, which `test_stop_timeout_derivation` now sums as 3 x GRACE + cap; a worker left after a normal exit costs at most one GRACE. (4) A directory or link to one at a unit path refuses before anything is written; `mv -fT`. (5) `remove` with nothing installed still reloads where systemctl is called, not with `--unit-dir`. (6) `STOP` checked right after each probe.
Verified: test_background_checks_timer.sh 221 passed, 0 failed, 0 skipped; test_background_checks.sh test_card_probe_worker_does_not_hold_the_run, test_signal_during_probe_is_interrupted, test_no_card_probe_after_signal_in_model_probe, test_no_probe_after_signal: 20 passed, 0 failed; shellcheck --severity=warning clean on both scripts; real ~/.config/systemd/user listing hash identical before and after. No systemctl call.

## Integrated Review
**Status**: complete
**When**: 2026-12-04 11:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac86659ac97193824, resume 3 of 3)
**Reviews-read**: none

**PR**: #689 at `5244f5fe`
**Sources**: 2 (Local Review @ `4eaf9f40` (covers 5244f5fe via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

This is the first triage of #689 (part (d) of #644: the nightly timer). I read only the entries after my #688 triage at 191adbaf. The PR has no reviews or conversation comments (no Copilot request). The fetch found 0 check-runs on head 5244f5fe and printed no warning, so CI is none (ci_wait is never). The cold read at 6a0caa2d raised two must-fixes and four suggestions. b8f26c7d and b1a1e463 fixed all six, each with a test, and the re-review at 4eaf9f40 approved with no findings. 4eaf9f40..5244f5fe changes only this issue's progress.md. I checked the two must-fixes in the code. install now refuses a relative background_results with the runner's own rule (`.agent/scripts/background_checks_timer.sh:375`). clean_path compares both written and resolved paths (`resolved()` at line 174). test_background_checks_timer.sh at the head: 221 passed, 0 failed, 0 skipped. The stale entries the helper listed (Local Review (Pre-Push) at 52047840 and f2ba60c, and the cold read at 6a0caa2d) were closed by later rounds and by these fixes. No open findings.

### Findings

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-04 11:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner chose "Merge (Recommended)" for PR #689 (part (d) of #644, the last part).
