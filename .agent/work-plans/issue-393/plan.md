# Plan: Records lookup: one place that says where a project's work plans and timelines live

## Issue

https://github.com/rolker/agent_workspace/issues/393

## Context

#332 added the settings `location`, `location_path` and `tracking`, validates them
(`_project_records_combination` 1240, `project_records_default` 1224, `project_records_check` 2817 in
`.agent/scripts/_project_registry.sh`) and stores only (location, tracking) = (project, project); every other
combination is refused (`project_file_set`, 3058) or flagged "not yet honoured" (exit 3, 2807-2808), citing
`PROJECT_RECORDS_LOOKUP_ISSUE` (909). No script reads the keys. Every reader and writer builds
`<checkout>/.agent/work-plans/issue-N/` itself.

Scope after the owner's "Split as proposed" (checkpoint, 2026-12-08): mechanism 1 (one lookup), mechanism 3
(untracked records) and the one rule, for the single-repository project shape. Not here: the merge gate
reading records elsewhere (mechanism 2) and the off-branch question (#727), and the home repository of a
multi-repository project (#726). For (project, project), the only combination `merge_pr.sh` meets today, the
gate keeps reading the worktree path exactly as now.

Stated limit, plainly: until #727, a project whose records are not (project, project) cannot merge through
`merge_pr.sh`. The gate needs a progress.md committed at origin's branch head; records outside the branch are
never there. `merge_pr.sh` refuses such an issue up front, citing #727, before any gate read or cleanup.

Callers found by search, all in `.agent/scripts/`: `progress_append.sh` (`RECORDS=` 94, `FILE_REL`),
`review_progress.sh` (`round`, `persist` and its compatibility path, `sources`, `findings`, `check`,
`plan-sha`, `cold-read`), `dispatch_phase.sh` (`resolve_issue_dir` area, `progress=` and `exit_contract=`,
`next`, the `implement` hint), `merge_pr.sh` (gate lookup 1105, `Merge` entry), `_resolve_work_plans_dir.sh`
(`records_dir` 474, `resolve_work_plans_dir` rules 2 and 2b, 506-534), `worktree_create.sh` (`--workflow`
scaffold), `cross_model_review.sh` (`--work-plans-dir`), `project_integration_audit.sh` (work-plans probes,
891-909). No change, named so the list is complete: `_bookkeeping.sh` (pathspec
`.agent/work-plans/issue-${issue}/*`, 239, in-branch bookkeeping only) and `progress_read.py` (reads the path
it is given). Records committers, besides the scripts: `plan-task` step 6 (`git add` + `git commit` of
plan.md, `.claude/skills/plan-task/SKILL.md` 350-353), the `run-issue` host's plain commit of progress.md after
`review_progress.sh check` (`run-issue/SKILL.md` 716), and `address-findings` step 3-4 (box-check commit).

## Approach

1. **The lookup.** `_resolve_work_plans_dir.sh` sources `_project_registry.sh` and gains `records_root <issue>
   [dir]`, printing the base B whose `.agent/work-plans/issue-N/` holds the records, plus `records_file <issue>
   plan|progress` and `records_tracking <issue> [dir]` (project|untracked|repo). Which project owns `dir`:
   - a checkout sharing the workspace's git common dir (found from `_WPD_SCRIPT_DIR`) is the workspace's:
     B = its top, tracked; no registry read;
   - otherwise the registry is read from the main workspace checkout, `registry_main_checkout` (824) of the
     scripts' checkout, as `session_root.sh` (105) and `project_setting.sh` (115-121) do (projects.local and
     projects.d are gitignored, so a workspace worktree has none). `registry_main_checkout_fallback` true
     (main checkout not found) refuses; `registry_resolve_session_dir` (724) rc 2 (parse error) refuses,
     naming the registry; rc 1 (no entry owns the folder) gives today's answer, B = the checkout top;
   - a registered project: its combination via a new `project_records_get <root> <name>` (prints location,
     tracking, resolved location_path, defaults from `project_records_default`). (project, project): B = the
     issue checkout top, as today; (project, untracked): B = the registered project root; (outside, *): B =
     `location_path` (or the provisional layout). The outside shape keeps `.agent/work-plans/issue-N/` under B,
     so `records_path`'s regex (414) and its mismatch and symlink checks apply unchanged.
   Package-repository issues (`owner/repo#N`) keep today's path; the lookup changes nothing for them.
2. **The write rule per combination.** `records_path --write` (453-470) today needs a git top: `_wpd_write_guard`
   (358) refuses a path in no git checkout (360-368) and the named-versus-physical check compares against
   `git rev-parse --show-toplevel` (456-460). New rule, applied first: if B (from step 1, for the issue and
   `from`) is not the caller's checkout top, the write is admitted exactly when the physical path is under
   `phys(B)/.agent/work-plans/issue-N` and the named path minus its tail resolves to `phys(B)` (the same
   named-versus-physical test, with B in place of the git top), whatever B is: a non-git folder, a folder
   inside another checkout (the workspace scratchpad), a records clone on any branch, the project root
   checkout on its default branch. In that case a write into the issue worktree's own `.agent/work-plans/`
   is refused (the one rule, step 6). When B is the checkout top, today's rule holds unchanged. `records_dir`
   (474) stops refusing a non-git records location: it requires git only of the caller's `dir`.
   `issue_checkout_guard` (209) still runs and passes a path with no `.worktree-repos` above it.
3. **Every caller goes through it** (pull request 1, pure refactor, existing tests green): each literal
   `.agent/work-plans/issue-N` build above becomes `records_dir` / `records_file`; dispatch's exit contract
   and handoff print the looked-up path.
   Deviation, as built: `merge_pr.sh` still writes out the repository-relative
   `.agent/work-plans/issue-N/progress.md` itself (its gate lookup, the record write and its messages,
   lines 1105, 1304-1316, 1386-1396 and 1515-1538). An owning package pull request's gate reads the
   committed copy at a commit (`git cat-file blob <sha>:<path>`), and the record is committed in the pull
   request's checkout, so it needs a path relative to that checkout, which the lookup does not give; the
   path still passes the records gate (`records_path`, or its checkout rule `issue_checkout_guard` for the
   committed copy). Under the one combination stored today, (project, project), the lookup's answer is
   that checkout's top, so the two agree. Step 9 (pull request 2) puts the lookup in front of the gate
   when other combinations are honoured.
4. **Untracked records.** Each committer, per `records_tracking`:
   - `progress_append.sh`, `review_progress.sh persist`: untracked → append and skip `git add`/commit, print
     `appended (untracked records, not committed) ...`. The replay guard (126) still runs: when the file
     already ends with this exact entry the re-run appends nothing, prints `no-op: ... already present
     (untracked records)` and exits 0; the "nothing staged" test (140-147) is skipped, since nothing is ever
     staged.
   - `plan-task` step 6: untracked → no `git add`/commit; repo → `git -C <records clone> add/commit` of
     plan.md with the identity; its text at 357 ("never a blob SHA", "refuses an uncommitted plan") is
     rewritten per tracking. `address-findings` step 4 and `run-issue` 716: untracked → no commit after
     `check`; repo → commit in the records clone. `review-plan` (461): `--ref` reads a plan at a PR head,
     which outside records never are; it uses the local form for those.
   - `review_progress.sh plan-sha` (`cmd_plan_sha` 742) prints `%h` (760, 773). Untracked: it prints the
     first 12 hex characters of `git hash-object --no-filters plan.md` (works outside a repository), with a
     stderr note `plan-sha: untracked records: content hash, not a commit`. It parses through
     `progress_read.py`'s `[0-9a-fA-F]+` (172) and is compared as a string, as the commit form is
     (`run-issue` 1320-1323, review-plan); a fixed length keeps two calls on one plan equal.
     `test_plan_correlation.sh` gains: a revised untracked plan gets a new id, an unchanged one the same.
   - (project, untracked) records sit in the project root checkout's `.agent/work-plans/`, ignored through the
     clone's `.git/info/exclude`. A new `project_records_ensure_exclusion <root> <name>` in
     `_project_registry.sh`, modeled on `wt_ensure_exclusion` (`_worktree_helpers.sh` 267-287: `grep -qxF`
     before appending, so idempotent), adds `.agent/work-plans/`. Called by `project_setting.sh set` when it
     stores (project, untracked) and by `worktree_create.sh` beside its `wt_ensure_exclusion` call (986), so
     the line is present before the first issue worktree writes a record. A project folder that is not a git
     clone: nothing written, a notice printed (unlike `wt_ensure_exclusion`, which is silent);
     `project_integration_audit.sh`'s `work-plans-not-ignored` (897) reports the gap.
   - `worktree_remove.sh` touches nothing outside the worktree; `test_worktree_remove.sh` proves an untracked
     timeline in the project root survives. A fresh clone or second machine starts empty;
     `project_setting.sh check` and the onboarding text state this cost once.
5. **`tracking=repo`.** The records clone (`location_path`) is a git checkout; writers commit there on its
   current branch, with the identity rules, one commit per entry, and never push. `plan-sha` there is the
   last commit in the records clone touching plan.md (today's code, run in that clone).
6. **The one rule.** Records found in two places: the lookup reads B, writers refuse the other copy (step 2).
   `records-two-places` (`project_integration_audit.sh` 904, 908) today checks only the project root; it also
   checks each worktree of the project (`git -C <root> worktree list`) for `.agent/work-plans/` files outside
   B. Tested with a stray copy planted in an issue worktree and in the project root.
7. **Honour the settings** (pull request 2). Remove `PROJECT_RECORDS_LOOKUP_ISSUE` (909), the refusal in
   `project_file_set` (3058) and the exit 3 of `_project_records_check_entries` (2806-2808; it returns 0 for
   every valid combination), and the comments at 215, 1206, 2770, 2828. Each user of exit 3 or the constant:
   `project_setting.sh` (header 61-87 and 282: exit 3 keeps only `doc`'s usage errors), `dashboard.sh`
   (204-210: the rc-3 warning branch goes), `registration_verify.sh` (20, 126-136: case 3 goes, a valid file
   is `ok`), `register_project.sh` (1197-1205: the "not stored until" refusal goes; validity is
   `_project_file_parse`'s). `project_records_check` keeps refusing a workspace as records repository.
   Skills: `onboard-project` (515, 717: accepts the other combinations and, per D6 on #332, offers "queue in
   the roadmap" to a zero-footprint project), `audit-project` (501), `design-discussion` (123).
8. **`--work-plans-dir`** stays the explicit override (rule 1, 499-503) and wins over the lookup.
9. **`merge_pr.sh`**: before the gate, the lookup for the PR's issue; anything but (project, project) is
   refused citing #727. A workspace PR (no registry entry) and a project at (project, project) pass as today.
10. **Design and docs, same PR.** `docs/design.md#worktrees` (Target: mechanisms 1 and 3 and the one rule
    built; mechanism 2 → #727, home repository → #726), `docs/design.md#registry-and-adapters` (settings
    honoured), the change log, `.agent/knowledge/script_reference.md`, skills citing the path.

Tests (`.agent/scripts/tests/`): `test_resolve_work_plans_dir.sh` (B per combination; workspace worktree
reads the main checkout's registry; parse error refuses; main checkout not found refuses);
`test_records_write_gate.sh` (pass: non-git outside folder, outside folder inside another checkout, records
clone on a non-feature branch, project root on its default branch for (project, untracked); refuse: issue
worktree's own copy when B is elsewhere, project root when (project, project), an unconfigured clone, a
symlinked records folder, issue M's path inside issue N's root); `test_progress_append.sh` (untracked: no
commit, re-run no duplicate and exit 0; repo: commit in records clone, no push); `test_plan_correlation.sh`;
`test_dispatch_phase.sh` (handoff names B); `test_merge_pr.sh` (non-(project, project) refused citing #727
before any gate read; workspace PR passes); `test_worktree_remove.sh`; `test_project_file.sh`,
`test_register_project.sh` (371-372), `test_project_integration_audit.sh` (390-391, and two-places in a
worktree), `test_skill_paths.sh` (561, 593, 734 pin the #393 wording), `test_project_registry.sh` (exclusion
helper idempotent; notice with no clone). Acceptance: a scripted run on a throwaway single-repository project
with no GitHub, (outside, untracked) then (outside, repo), running plan, append and dispatch's `next`. A new
`test_*.sh` gets `chmod +x`.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_resolve_work_plans_dir.sh` | source the registry; `records_root`, `records_file`, `records_tracking`; write rule by B; `records_dir`, rules 2/2b via the lookup |
| `.agent/scripts/_project_registry.sh` | `project_records_get`, `project_records_ensure_exclusion`; drop refusal, exit 3, constant, comments |
| `.agent/scripts/progress_append.sh`, `review_progress.sh` | path from the lookup; untracked: no commit, replay guard; repo: commit in records clone; `plan-sha` content hash |
| `.agent/scripts/dispatch_phase.sh`, `worktree_create.sh`, `cross_model_review.sh` | lookup; `worktree_create.sh` also calls the exclusion helper |
| `.agent/scripts/merge_pr.sh` | refuse non-(project, project) citing #727 before the gate |
| `.agent/scripts/project_setting.sh`, `dashboard.sh`, `registration_verify.sh`, `register_project.sh` | drop the exit-3 / not-yet-honoured meaning (step 7); `set` calls the exclusion helper |
| `.agent/scripts/project_integration_audit.sh` | `records-two-places` checks the project's worktrees too |
| `.agent/scripts/_bookkeeping.sh`, `progress_read.py` | No change |
| `.claude/skills/plan-task`, `review-plan`, `run-issue`, `address-findings`, `onboard-project`, `audit-project`, `design-discussion` | commit per tracking; `plan-sha` text; settings accepted |
| `docs/design.md`, `.agent/knowledge/script_reference.md` | step 10 |
| `.agent/scripts/tests/test_*.sh` | as listed above |

## Prior Art

`records_path`/`records_dir`/`resolve_work_plans_dir` are already the nearest lookup and the records gate
(#429, #437); `session_root.sh` and `project_setting.sh` show how a worktree reads the main checkout's registry;
`wt_ensure_exclusion` is the model for the exclude line. Rejected: a separate lookup script (a second place to
disagree with the gate); symlinking outside records into the worktree (the #437 write rule refuses symlinks).

## Serves

Light touch on projects (records outside a project that wants no footprint) and Flexibility, under
`docs/design.md#worktrees` (Target).

## Design Picture

Alters the Worktrees Target (mechanisms 1 and 3 and the one rule move to built; mechanism 2 and the home
repository point to #727 and #726) and the settings description under `docs/design.md#registry-and-adapters`,
both in this PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design sections updated in the same PR |
| Only what's needed | No cross-repository gate walk, no home-repository key; gate untouched for (project, project) |
| Put each thing at the level it applies to | One function resolves the location; callers hold no path knowledge |
| A safeguard has to earn its cost | The write gate is extended by B, not duplicated |
| Verify before claiming | Callers and committers by search; a registry failure refuses, never falls back |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | Entries still go through `progress_append.sh`; `**Plan**` keeps its shape (hex id) |
| 0014 | Yes | Handoff and exit contract carry the looked-up path |
| 0016 | Yes | Records location counts as the root's own (named bend, as `worktrees=`) |
| 0017 | Yes | Design updated with the change |
| 0011/0012 | No | Single-repository only; no adapter verb |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Records path building | callers, committers, skills, audit, tests | Yes |
| Settings accepted | `project_setting.sh`, `dashboard.sh`, `registration_verify.sh`, `register_project.sh`, onboarding, design | Yes |
| Merge gate reading elsewhere | #727 | No, follow-up there |
| Home repository | #726 | No, follow-up there |

## Open Questions

Settled by the host: `tracking=repo` commits on the records clone's current branch and never pushes;
(project, untracked) keeps records in the project root checkout; for untracked records `plan-sha` prints a
content hash with a note (open to the owner's veto). Still provisional, unchanged here (in
`project_records_default`): the default combination and the sibling `<clone>-records` outside layout.

## Estimated Scope

Two pull requests: (1) the pure refactor onto the lookup, no behaviour change; (2) honouring the settings
(untracked records, `tracking=repo`, the one rule, settings accepted, design and skills).
