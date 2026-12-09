# Plan: Records lookup: one place that says where a project's work plans and timelines live

## Issue

https://github.com/rolker/agent_workspace/issues/393

## Context

Delivered in two pull requests (owner, "Split as proposed", 2026-12-08). Scope: mechanisms 1 and 3 and the
one rule, honouring `location`, `location_path` and `tracking`; acceptance is the single-repository project
shape. Not here: the merge gate reading records elsewhere and the off-branch question (#727), and outside
records for a project of several repositories (#737, owner 2026-12-09: "Accept, open a follow-up").

**Pull request 1, done (#733, merged 2026-12-08).** `records_root`, `records_dir` and `records_file` in
`.agent/scripts/_resolve_work_plans_dir.sh` (563-605) are the one lookup; `resolve_work_plans_dir` rules 2
and 2b, `progress_append.sh` (99-100), `review_progress.sh` (`round`, `persist`), `dispatch_phase.sh`
and the `worktree_create.sh --workflow` scaffold ask it. Its answer is still `<dir>`'s git top.
`merge_pr.sh` still writes `.agent/work-plans/issue-N/progress.md` itself (1105, 1304-1316, 1386-1396,
1515-1538).

**On main since (#726, #729).** `records_owner [dir]` (624-679: `project\t<name>\t<type>\t<path>`,
`workspace\t<top>` or `none\t<top>`; rc 1 linked worktree with no main checkout or no repository, rc 2
registry errors), `records_home_root [dir]` (home checkout via `home_repo`; a parent root goes to its
default instance), `private_folder` and `check_private_sources.sh` (hook on workspace commits only).

**Still to do.** No script reads the records keys. `project_file_set` refuses any combination but
(project, project) (`_project_registry.sh` 3125-3131), `_project_records_check_entries` (2835) returns 3
for one written by hand, and `PROJECT_RECORDS_LOOKUP_ISSUE` (950) is cited by `project_setting.sh` (82-84,
106, 312), `dashboard.sh` (209), `registration_verify.sh` (20, 133) and `register_project.sh` (1203).

## Approach (pull request 2)

1. **One records rule, in `_project_records_check_entries`.** Its codes become 0 (valid, honoured) and 2
   (refused); exit 3 goes. set, check, `dashboard.sh`, `registration_verify.sh`, the audit and the lookup
   all go through it, so they agree. New refusals, each with the remedy in the message:
   a. **Several repositories (#737).** A project whose registry type is not `single_project` (an instance
      of a multi-repository type, read from the registry line) with any combination but (project,
      project): "refused: outside or untracked records for a project of several repositories are #737".
   b. **location_path missing on disk** (outside, either tracking, the provisional default included):
      refused, naming `mkdir -p <path>` (untracked) or `git clone <url> <path>` (repo). Nothing creates it.
   c. **(outside, repo) and location_path not a clone's top** (a plain folder, or inside another
      repository): refused (today a NOTE from `_records_repo_workspace_reason` rc 3); the workspace
      refusal stays.
   d. **(project, untracked) while the home checkout tracks `.agent/work-plans/`** (`git -C <home>
      ls-files .agent/work-plans` non-empty, home as `records_home_root` finds it): refused, naming the
      untracking commit to land first (`git rm -r --cached .agent/work-plans`); otherwise appends would
      dirty tracked files on the default branch.
   e. **location_path shared**: refused when another registered instance's resolved location_path is
      the same folder or one contains the other (physical paths), since issue numbers would collide.
2. **Lookup reads the settings, through `records_owner`.** `records_root <N> [dir]`: `workspace`/`none`:
   B = the printed git top (today). `project`: a parent root goes to its default instance
   (`registry_default_instance`, as `records_home_root` does), then `project_records_check`; (project,
   project): B = `dir`'s git top; (project, untracked): B = `records_home_root dir`; outside: B =
   location_path. Refusals, never a fallback: `records_owner` rc 1 or 2, a `records_home_root` refusal,
   `project_records_check` rc 2, and, as a second guard to 1a, a non-default combination for a folder
   inside a package worktree (`.worktree-repos`). Fail-closed: a broken `projects.local` now refuses
   workspace timeline writes too (records_owner reads the registry before it knows the folder is the
   workspace's). New `records_tracking <N> [dir]` prints project, untracked or repo.
3. **Write rule (F1).** `records_path --write` asks `records_root <N> <from>`. B is the caller's checkout
   top: today's rule. Otherwise admitted exactly when the caller's top passes `_wpd_checkout_is_issue`,
   the physical path is under `phys(B)/.agent/work-plans/issue-N`, and the named path minus its tail
   resolves to `phys(B)`. A write to the worktree's own `.agent/work-plans/issue-N` while B is elsewhere
   is refused. `records_dir` requires git only of the caller's `dir`.
4. **Committers by tracking.** `progress_append.sh`, `review_progress.sh persist`/`check`: untracked:
   append, no add/commit, print `appended (untracked records, not committed)`; replay guard kept (`no-op
   ... (untracked records)`, exit 0). repo, in this order: `check_private_sources.sh --text` on the entry
   before appending (a refusal leaves nothing behind), append, `--text` on the commit message, then from
   inside the clone (`cd <B>`: the script reads git from the cwd) `git add` and the staged check, then
   `git -C <B> commit` on the clone's branch, never pushed, with the exported identity (F4). Any refusal
   exits 1 or 2 with the commit not made. Skills: `plan-task` step 6, `address-findings` steps 3-4,
   `run-issue` host commit after `check` (~700): commit per tracking. `review-plan` (461): `--ref` only for
   project tracking.
5. **`plan-sha` for untracked records: new ADR-0025** (scoped exception to ADR-0013's plan-commit key;
   untracked records have no commit). `cmd_plan_sha` (749): untracked prints the first 12 hex of `git
   hash-object --no-filters plan.md` with a stderr note; repo: today's code run in the clone. ADR-0013 gets
   a cross-reference addendum (ADR-0008) pointing to 0025; `plan-task` (357-358, "never a blob SHA") and
   `plan-sha`'s header (743-748) name the exception; a row in `principles_review_guide.md`.
6. **Exclusion for (project, untracked).** `project_records_ensure_exclusion <root> <name>` in
   `_project_registry.sh` (as `wt_ensure_exclusion`, `_worktree_helpers.sh` 267; idempotent `grep -qxF`)
   adds `.agent/work-plans/` to the home checkout's `.git/info/exclude`. Called by `project_setting.sh set`
   on storing (project, untracked) and by `worktree_create.sh` beside `wt_ensure_exclusion` (1039).
7. **Honour the settings.** Remove the refusal (3125-3131), exit 3 and its WARNING (2869-2872), the
   constant (950) and comments at 244, 1269, 2891; drop "not yet honoured" from `project_setting.sh`,
   `dashboard.sh`, `registration_verify.sh`, `register_project.sh`. Skills: `onboard-project` (515, 771),
   `audit-project` (501), `design-discussion` (123), `run-issue` (1402).
8. **`merge_pr.sh` onto the lookup.** `_gate_rel` (1105) becomes `records_file <N> progress "$_gate_wt"`
   relative to the PR checkout's top, used at 1304-1316, 1386-1396, 1515-1538. Before any gate read or
   cleanup: tracking not project, or the file outside the PR checkout, is refused citing #727.
9. **Audit (F5).** `records-two-places` (`project_integration_audit.sh` 903-908) checks the home checkout
   and each of its worktrees (`git worktree list`) for `.agent/work-plans/` files outside B by file list.
10. **`--work-plans-dir`** stays the explicit override and wins over the lookup.
11. **Design and docs, same PR.** `docs/design.md#worktrees` (845-851: drop "until #393 lands" and "chosen
    when #393 is built"; mechanisms 1 and 3 and the one rule built; the default and `<clone>-records`
    layout stay provisional, owner 2026-10-13, now as "provisional, revisable after the first real
    onboarding"; mechanism 2 → #727; multi-repository → #737); `#sessions-and-roots` (324: other
    combinations stored); `#registry-and-adapters` (550: the lookup reads the settings);
    `#review-loop-and-timeline` (1043: the lookup is built, not Proposed); `project_records_default`'s
    comment (1267-1273) to match; the change log; `script_reference.md`.

Tests (`.agent/scripts/tests/`), one per step:
- 1: `test_project_file.sh`: each refusal a-e through `set` and `check` (same text), a valid outside pair
  accepted; `test_project_registry.sh`: `_project_records_check_entries` codes 0/2 only.
- 2: `test_resolve_work_plans_dir.sh`: B per combination; parent root → default instance; refusals
  (registry error also for a workspace folder, home refusal, package worktree, 1a-1e via the lookup).
- 3: `test_records_write_gate.sh`: pass non-git B, B inside another checkout, records clone on a feature
  branch; refuse issue M's worktree, the project root checkout, the worktree copy when B is elsewhere, a
  symlinked records folder.
- 4: `test_progress_append.sh` (untracked: no commit, re-run exit 0; repo: commit in clone, no push,
  identity; private source in entry or message refused with nothing appended); `test_issue_review_entry.sh`
  (`persist` untracked/repo); `test_review_code_convergence.sh` (`check` untracked/repo).
- 5: `test_plan_correlation.sh` (untracked id is the content hash and changes with the plan; Plan Review
  matches it; repo uses the clone's commit).
- 6: `test_project_registry.sh` (helper idempotent, notice with no clone); `test_worktree_create.sh` and
  `test_project_file.sh` (the callers write the line once).
- 7: `test_project_file.sh` also runs sandbox copies of `dashboard.sh` and `registration_verify.sh` on a
  valid outside project and a refused one (no "not yet honoured"; refusal shown); `test_register_project.sh`;
  `test_skill_paths.sh`.
- 8: `test_merge_pr_gate.sh` (non-default refused citing #727 before the gate; workspace PR passes).
- 9: `test_project_integration_audit.sh` (stray copy in a worktree and in the home checkout).
- 10: `test_cross_model_review.sh` (the override wins over a non-default setting).
- F2 seam: a shared helper `tests/_records_sandbox.sh` (sourced, not a suite) makes a sandbox workspace
  with copies of the scripts and its own `projects.local`. Moved onto it (they run the records scripts in
  place today): `test_progress_append.sh`, `test_plan_correlation.sh`, `test_address_findings.sh`,
  `test_review_code_convergence.sh`, `test_triage_reviews_integration.sh`, `test_records_write_gate.sh`,
  `test_resolve_work_plans_dir.sh`, `test_merge_pr.sh`, `test_merge_pr_gate.sh`, `test_package_issue_loop.sh`,
  `test_worktree_create.sh`, `test_cross_model_review.sh`, `test_project_integration_audit.sh`. Already
  sandboxed, switched to the helper: `test_dispatch_phase.sh`, `test_merge_pr_skill.sh`,
  `test_issue_review_entry.sh`. Text-only suites untouched (`test_checkpoint_269.sh`,
  `test_sitrep_carried.sh`, `test_project_documents.sh`, `test_skill_paths.sh`).
- Acceptance: a scripted run on a throwaway single-repository project with no forge, (outside, untracked),
  (outside, repo), (project, untracked): plan, append, dispatch `next`.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_project_registry.sh` | refusals 1a-1e in `_project_records_check_entries`; exclusion helper; drop refusal, exit 3, constant |
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_root` via `records_owner`; `records_tracking`; write rule with B |
| `.agent/scripts/progress_append.sh`, `review_progress.sh` | commit per tracking; private checks; `plan-sha` hash and header |
| `.agent/scripts/merge_pr.sh` | path from the lookup; non-default refused citing #727 |
| `.agent/scripts/worktree_create.sh`, `project_setting.sh` | exclusion helper; drop exit 3 |
| `.agent/scripts/dashboard.sh`, `registration_verify.sh`, `register_project.sh` | drop "not yet honoured" |
| `.agent/scripts/project_integration_audit.sh` | `records-two-places` over home checkout and worktrees |
| `docs/decisions/0025-untracked-records-plan-key-is-a-content-hash.md`, `0013-*.md` | new ADR; addendum |
| `.agent/knowledge/principles_review_guide.md`, `script_reference.md` | ADR-0025 row; scripts |
| `.claude/skills/plan-task`, `review-plan`, `run-issue`, `address-findings`, `onboard-project`, `audit-project`, `design-discussion` | commit per tracking; settings accepted; plan-sha text |
| `docs/design.md` | step 11 |
| `.agent/scripts/tests/` | as listed; `_records_sandbox.sh` |

## Prior Art

`records_owner`, `records_home_root` and `registry_default_instance` (#726) are the ownership, home and
instance steps; `project_records_check` resolves a combination with its defaults; `_records_repo_workspace_reason`
already tells a clone's top. `wt_ensure_exclusion` models the exclude line; the sandboxes in
`test_records_owner` and `test_dispatch_phase.sh` (1336) model F2. ADR-0014 models a scoped exception to
ADR-0013. Rejected: an environment override of the registry location; symlinking outside records into the
worktree (the #437 rule refuses symlinks); creating a missing location_path (a typo would make a stray folder).

## Serves

Light touch on projects and Flexibility, under `docs/design.md#worktrees` (Target).

## Design Picture

Alters `docs/design.md#worktrees`, `#sessions-and-roots`, `#registry-and-adapters` and
`#review-loop-and-timeline` (step 11), in this PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Four design sections, the default's comment and the change log in the same PR |
| Only what's needed | No cross-repository gate walk; multi-repository outside records left to #737 |
| Put each thing at the level it applies to | One records rule in `_project_records_check_entries`; ownership is `records_owner`'s |
| A safeguard has to earn its cost | #437 write rule extended by B (F1); private checks only where no hook runs |
| Test what breaks | A named test per step; F2 suite list |
| Verify before claiming | Every registry failure refuses; callers by search |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | Entries through `progress_append.sh`; untracked plan key by new ADR-0025, addendum on 0013 |
| 0008 | Yes | The 0013 addendum is a cross-reference only |
| 0014 | Yes | Handoff and exit contract carry the looked-up path |
| 0016 | Yes | Records location counts as the root's own (named bend) |
| 0017 | Yes | Design updated with the change |
| 0011/0012 | Yes | Multi-repository types keep (project, project) (1a, #737) |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Records location | callers, committers, skills, audit, tests | Yes |
| Settings accepted | `project_setting.sh`, `dashboard.sh`, `registration_verify.sh`, `register_project.sh`, onboarding, design | Yes |
| Registry read in every records call | sandbox helper (F2); fail-closed for the workspace | Yes |
| Plan key for untracked records | ADR-0025, 0013 addendum, plan-task, plan-sha | Yes |
| Merge gate reading elsewhere | #727 | No, follow-up there |
| Outside records for several repositories | #737 | No, follow-up there |

## Open Questions

- None for the owner. Host decisions open to veto: refusing (not creating) a missing location_path;
  refusing (project, untracked) while `.agent/work-plans/` is tracked; the 12-hex content hash.
  Still provisional (owner, 2026-10-13): the default combination and the `<clone>-records` layout.

## Estimated Scope

Two pull requests: (1) done, #733; (2) this plan's steps 1-11. This keeps project11 on (project, project).
