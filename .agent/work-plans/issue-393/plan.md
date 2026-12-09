# Plan: Records lookup: one place that says where a project's work plans and timelines live

## Issue

https://github.com/rolker/agent_workspace/issues/393

## Context

Delivered in two pull requests (owner, "Split as proposed", 2026-12-08). Scope: mechanisms 1 and 3 and the
one rule, honouring `location`, `location_path` and `tracking`; acceptance is the single-repository project
shape. Not here: the merge gate reading records elsewhere and the off-branch question (#727).

**Pull request 1, done (#733, merged 2026-12-08).** `records_root`, `records_dir` and `records_file` in
`.agent/scripts/_resolve_work_plans_dir.sh` (563-605) are the one lookup; `resolve_work_plans_dir` rules 2
and 2b, `progress_append.sh` (99-100), `review_progress.sh` (`round`, `persist`), `dispatch_phase.sh`
(`resolve_issue_dir`, the handoff, `--check-exit`, `next`) and the `worktree_create.sh --workflow` scaffold
ask it. Its answer is still `<dir>`'s git top. Also delivered: the scaffold's records gate and rollback,
and the write-gate test's detector for writers using `records_dir` / `records_file`. Not delivered, by
plan: `records_tracking`, the registry read (F3: its refusals come with pull request 2), `merge_pr.sh`
(still writes `.agent/work-plans/issue-N/progress.md` itself: 1105, 1304-1316, 1386-1396, 1515-1538).

**Changed on main since the plan was written.** #726 added `records_owner [dir]` (624-679: which project
owns a folder, registry read from `registry_main_checkout`; prints `project\t<name>\t<type>\t<path>`,
`workspace\t<top>` or `none\t<top>`; rc 1 for a linked worktree with no main checkout or a folder in no
repository, rc 2 for registry errors) and `records_home_root [dir]` (the project's home checkout, through
`home_repo`), and the key `home_repo`. #729 added `private_folder` (a registry and settings key) and
`check_private_sources.sh`, a fail-closed commit hook that runs on workspace commits only.

**Still to do (pull request 2).** No script reads the records keys. `_project_registry.sh` refuses to store
any combination but (project, project) (3125-3131), `_project_records_check_entries` returns 3 for one
written by hand (2869-2872), and `PROJECT_RECORDS_LOOKUP_ISSUE` (950) is cited by `project_setting.sh`
(82-84, 106, 312), `dashboard.sh` (209), `registration_verify.sh` (20, 133) and `register_project.sh` (1203).

## Approach (pull request 2)

1. **Lookup reads the settings, through `records_owner`.** `records_root <N> [dir]` calls `records_owner
   dir` as its one ownership step (no helper of its own) and then:
   - `workspace` or `none`: B = the git top it printed (today's answer);
   - `project`: the combination from `project_records_check <main> <name>` (location, tracking, resolved
     location_path, provisional default included; its NOTE lines dropped). (project, project): B =
     `dir`'s git top, as today. (project, untracked): B = `records_home_root dir`, the project's home
     checkout (for a single-repository project, its registered main checkout). (outside, untracked) and
     (outside, repo): B = location_path. B keeps `.agent/work-plans/issue-N/` under it, so `records_path`'s
     shape checks apply unchanged;
   - refusals, never a fallback: `records_owner` rc 2 (registry or settings errors) and rc 1; a
     `records_home_root` refusal; `project_records_check` rc 2; a non-default combination for a folder
     inside a package worktree (a `.worktree-repos` manifest encloses it), since issue numbers of several
     repositories would share one records folder (see Open Questions).
   New `records_tracking <N> [dir]` prints project, untracked or repo from the same step.
2. **Write rule (F1).** `records_path --write` asks `records_root <N> <from>`. When B is the caller's
   checkout top, today's rule holds. Otherwise the write is admitted exactly when: the caller's checkout
   top passes `_wpd_checkout_is_issue` (issue N's own worktree; never the default branch or issue M's);
   the physical path is under `phys(B)/.agent/work-plans/issue-N`; and the named path minus its tail
   resolves to `phys(B)`. This admits a non-git B, a B inside another checkout and a records clone on any
   branch. When B is elsewhere, a write to the issue worktree's own `.agent/work-plans/issue-N` is refused
   (the one rule). `records_dir` requires git only of the caller's `dir`.
3. **Committers by tracking.** `progress_append.sh` and `review_progress.sh persist`/`check`: untracked:
   append, no `git add`/commit, print `appended (untracked records, not committed)`; the replay guard
   still runs (an entry already at the end: `no-op ... (untracked records)`, exit 0). repo: `git -C <B>
   add/commit` on the clone's current branch, never pushed, with the identity already exported by
   `set_git_identity_env.sh` (F4: `GIT_AUTHOR_*` / `GIT_COMMITTER_*`, and progress_append's `-c user.*`),
   after `check_private_sources.sh` passes on the clone's staged change (#729's hook does not run there;
   exit 1 or 2 refuses the commit). Skills: `plan-task` step 6 (350-357), `address-findings` step 3-4,
   `run-issue` host commit after `check` (~700): commit per tracking, same text for the identity.
   `review-plan` (461): `--ref` only for project tracking; local form otherwise.
4. **`plan-sha` for untracked records.** `cmd_plan_sha` (749): untracked prints the first 12 hex of
   `git hash-object --no-filters plan.md` with a stderr note; repo: today's code run in the clone.
5. **Exclusion for (project, untracked).** New `project_records_ensure_exclusion <root> <name>` in
   `_project_registry.sh` (modelled on `wt_ensure_exclusion`, `_worktree_helpers.sh` 267, idempotent by
   `grep -qxF`) adds `.agent/work-plans/` to the home checkout's `.git/info/exclude` (from
   `records_home_root`). Called by `project_setting.sh set` when it stores (project, untracked) and by
   `worktree_create.sh` beside `wt_ensure_exclusion` (1039). No git clone: a notice, nothing written.
6. **Honour the settings.** Remove the refusal in `project_file_set` (3125-3131), the exit 3 and its
   WARNING (2833, 2869-2872), the constant (950) and the comments at 244, 1269, 2891. Users of exit 3 or
   the constant: `project_setting.sh` (82-84, 106, 312), `dashboard.sh` (209), `registration_verify.sh`
   (20, 133), `register_project.sh` (1203). `project_records_check` keeps refusing a workspace as records
   repository. Skills: `onboard-project` (515, 771: other combinations accepted; zero-footprint gets "queue
   in the roadmap", D6 on #332), `audit-project` (501), `design-discussion` (123), `run-issue` (1402).
7. **`merge_pr.sh` onto the lookup.** `_gate_rel` (1105) becomes `records_file <N> progress "$_gate_wt"`
   made relative to the PR checkout's top, and 1304-1316, 1386-1396, 1515-1538 use it. Before any gate
   read or cleanup: tracking not project, or the file outside the PR checkout, is refused citing #727.
8. **Audit, one rule.** `project_integration_audit.sh` `records-two-places` (903-908) checks the home
   checkout (`records_home_root`) and each of its worktrees (`git worktree list`) for `.agent/work-plans/`
   files outside B, using the file list, not `git status` (F5: under (project, untracked) the shared
   exclude line hides a stray copy).
9. **`--work-plans-dir`** stays the explicit override and wins over the lookup.
10. **Design and docs, same PR.** `docs/design.md#worktrees` (845-889: mechanisms 1 and 3 and the one rule
    built; mechanism 2 → #727), `#registry-and-adapters` (324, 550: settings honoured, read through
    `records_owner`), the change log, `.agent/knowledge/script_reference.md`.

Tests (`.agent/scripts/tests/`). F2 seam: every suite that runs the records scripts on fixtures runs sandbox
copies of the scripts with their own `projects.local`, as `test_records_owner` and `test_dispatch_phase.sh`
(1336, 1451) already do, factored into a shared fixture helper; no production override of where the
registry is read. `test_resolve_work_plans_dir.sh` (B per combination; registry error, home refusal and
package worktree refused); `test_records_write_gate.sh` (pass: non-git B, B inside another checkout, a
records clone off a feature branch; refuse: from issue M's worktree, from the project root checkout (F1),
the worktree's own copy when B is elsewhere, a symlinked records folder); `test_progress_append.sh`
(untracked: no commit, re-run exit 0; repo: commit in clone, no push, private source refused);
`test_plan_correlation.sh` (untracked id changes with the plan); `test_dispatch_phase.sh` (handoff names B);
`test_merge_pr.sh` (non-default refused citing #727 before the gate; workspace PR passes);
`test_project_integration_audit.sh` (stray copy in a worktree and the home checkout under (project,
untracked)); `test_project_registry.sh` (exclusion helper idempotent, notice with no clone);
`test_project_file.sh`, `test_register_project.sh`, `test_skill_paths.sh`. Acceptance: a scripted run on a
throwaway single-repository project with no forge, (outside, untracked) then (outside, repo) then (project,
untracked): plan, append, dispatch `next`. A new `test_*.sh` gets `chmod +x`.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_root` via `records_owner`; `records_tracking`; write rule with B |
| `.agent/scripts/_project_registry.sh` | exclusion helper; drop refusal, exit 3, constant, comments |
| `.agent/scripts/progress_append.sh`, `review_progress.sh` | commit per tracking; private check in a clone; `plan-sha` hash |
| `.agent/scripts/merge_pr.sh` | path from the lookup; non-default refused citing #727 |
| `.agent/scripts/worktree_create.sh`, `project_setting.sh` | call the exclusion helper; `project_setting.sh` drops exit 3 |
| `.agent/scripts/dashboard.sh`, `registration_verify.sh`, `register_project.sh` | drop "not yet honoured" |
| `.agent/scripts/project_integration_audit.sh` | `records-two-places` over home checkout and worktrees |
| `.claude/skills/plan-task`, `review-plan`, `run-issue`, `address-findings`, `onboard-project`, `audit-project`, `design-discussion` | commit per tracking; settings accepted |
| `docs/design.md`, `.agent/knowledge/script_reference.md` | step 10 |
| `.agent/scripts/tests/` | as listed; shared sandbox fixture helper |

## Prior Art

`records_owner` and `records_home_root` (#726) are the ownership and home steps; `project_records_check`
already resolves a combination with its defaults, so no new getter. `wt_ensure_exclusion` models the
exclude line; the sandbox workspaces in `test_records_owner` and `test_dispatch_phase.sh` model F2.
Rejected: an environment override of the registry location (a production path tests alone would use);
symlinking outside records into the worktree (the #437 write rule refuses symlinks).

## Serves

Light touch on projects and Flexibility, under `docs/design.md#worktrees` (Target).

## Design Picture

Alters `docs/design.md#worktrees` (mechanisms 1 and 3 and the one rule built) and
`docs/design.md#registry-and-adapters` (records settings honoured), in this PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Both design sections and the change log in the same PR |
| Only what's needed | No cross-repository gate walk; (project, project) behaves as today |
| Put each thing at the level it applies to | Ownership is `records_owner`'s alone; location is `records_root`'s |
| A safeguard has to earn its cost | The #437 write rule is extended by B, keeping the issue-checkout test (F1) |
| Verify before claiming | Callers by search; every registry failure refuses |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | Entries through `progress_append.sh`; `**Plan**` stays a hex id |
| 0014 | Yes | Handoff and exit contract carry the looked-up path |
| 0016 | Yes | Records location counts as the root's own (named bend) |
| 0017 | Yes | Design updated with the change |
| 0011/0012 | Watch | Package worktrees keep (project, project); non-default refused there |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Records location | callers, committers, skills, audit, tests | Yes |
| Settings accepted | `project_setting.sh`, `dashboard.sh`, `registration_verify.sh`, `register_project.sh`, onboarding, design | Yes |
| Registry read in every records call | sandbox in suites (F2) | Yes |
| Merge gate reading elsewhere | #727 | No, follow-up there |

## Open Questions

- For the owner: a non-default combination on a multi-repository project instance (a package worktree)
  is refused by the lookup here. Should `project_setting.sh set` refuse storing it there too, or should
  outside records be keyed by repository as well as issue number (a later issue)?
- Host decisions open to veto: untracked `plan-sha` is a 12-character content hash; `tracking=repo`
  commits run `check_private_sources.sh` first. Still provisional: the default combination and the
  `<clone>-records` layout.

## Estimated Scope

Two pull requests: (1) done, #733; (2) this plan's steps 1-10.
