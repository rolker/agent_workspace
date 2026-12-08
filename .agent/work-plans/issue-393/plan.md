# Plan: Records lookup: one place that says where a project's work plans and timelines live

## Issue

https://github.com/rolker/agent_workspace/issues/393

## Context

#332 added the settings `location`, `location_path` and `tracking`, validates them
(`_project_records_combination`, `project_records_default`, `project_records_check` in
`.agent/scripts/_project_registry.sh`) and stores only (project, project); every other combination is
refused or flagged "not yet honoured", citing `PROJECT_RECORDS_LOOKUP_ISSUE`. No script reads the keys.
Every reader and writer builds `<checkout>/.agent/work-plans/issue-N/` itself.

Scope after the owner's "Split as proposed" (checkpoint, 2026-12-08): mechanism 1 (one lookup),
mechanism 3 (untracked records) and the one rule, for the single-repository project shape. Not here: the
merge gate reading records elsewhere (mechanism 2) and the off-branch question (#727), and the home
repository of a multi-repository project (#726). Nothing below assumes how #727 is answered: for
(project, project), the only combination `merge_pr.sh` meets today, the gate keeps reading the worktree
path exactly as now; `merge_pr.sh` refuses (clearly, citing #727) an issue whose records are not
(project, project, tracked) instead of guessing.

Callers found by search (not by the cited line numbers), all in `.agent/scripts/`:
`progress_append.sh` (`RECORDS=`, `FILE_REL`), `review_progress.sh` (`round`, `persist` rules and
compatibility path, `sources`, `findings`, `check`, `plan-sha`, `cold-read`), `dispatch_phase.sh`
(`resolve_issue_dir` area, the `progress=` and `exit_contract=` lines, `next`, the `implement` hint),
`merge_pr.sh` (gate lookup and the `Merge` entry, the worktree-removal progress check),
`_resolve_work_plans_dir.sh` (`records_dir`, `resolve_work_plans_dir` rules 2 and 2b),
`worktree_create.sh` (`--workflow` scaffold), `cross_model_review.sh` (`--work-plans-dir`),
`project_integration_audit.sh` (work-plans probes), `_project_registry.sh` (refusals, check) and the
skills that cite the path (`grep -rl "work-plans" .claude/skills`, found at build time).

## Approach

1. **The lookup, one function.** In `_resolve_work_plans_dir.sh` add `records_root <issue> [dir]`: reads
   the project's records combination (`location`, `location_path`, `tracking`, defaults from
   `project_records_default`) through a new reader in `_project_registry.sh` (`project_records_get
   <name>` printing location, tracking, resolved path), and prints the directory that holds
   `issue-N/`. (project, project) and (project, untracked) resolve as today for tracked and to the
   project root checkout for untracked (see step 3); (outside, *) resolve to `location_path` or the
   default layout. `records_dir` calls it; `records_path` (the gate) keeps its checkout guard for the
   in-checkout case and validates an outside path by shape (`issue-N/` under the configured path, no
   symlink on a write). A session not in a project (workspace issues) is unchanged: workspace records
   stay (workspace, tracked).
2. **Every caller goes through it.** Replace each literal `.agent/work-plans/issue-N` build in the
   callers above with `records_dir` / `records_file <issue> plan|progress`; the exit contract and
   handoff text print the looked-up path, so a dispatched phase appends where the lookup says. Pure
   refactor first (own commit, existing tests unchanged and green), then the settings are honoured.
3. **Mechanism 3, untracked records.** `tracking=untracked`: `progress_append.sh` and `review_progress.sh
   persist` write the file and skip the commit (and say so in the printed line). For `location=project
   tracking=untracked`, the records live in the project root checkout's `.agent/work-plans/` (ignored via
   the clone's `.git/info/exclude`, which `project_setting.sh set` adds, and which is shared by its
   worktrees), not in the issue worktree, so `merge_pr.sh` / `worktree_remove` cannot delete the only
   copy. `worktree_remove` and `merge_pr.sh` cleanup refuse or relocate nothing for records outside the
   worktree, and a test proves a timeline survives removal. A fresh clone or second machine starts empty;
   `project_setting.sh check` and the onboarding text state this cost once.
4. **`tracking=repo`.** The records clone (`location_path`) is a git checkout; the lookup commits there,
   on the clone's current branch, with the same identity rules, one commit per appended entry, and never
   pushes (the host owns every push, as everywhere in the loop). Open question below on the push moment.
5. **The one rule.** When records for an issue exist in two places (a worktree copy and the configured
   place), the lookup reads the configured one; the audit's `records-two-places` offer names it and a
   writer refuses to write the other copy. Tested by planting a stray copy.
6. **Honour the settings.** Drop the refusal in `project_setting.sh set`, the "not yet honoured" warning
   in `check`, and `PROJECT_RECORDS_LOOKUP_ISSUE`; `project_records_check` keeps refusing a workspace as
   records repository. Onboarding (`onboard-project`) accepts the other combinations and, per D6 on #332,
   offers "queue in the roadmap" to a zero-footprint project (roadmap rows live with its records).
7. **`--work-plans-dir`.** Stays the explicit override (rule 1 of `resolve_work_plans_dir`): it wins over
   the lookup and still passes the gate. Documented as such; no change of behaviour.
8. **Package-repository issues** (`owner/repo#N`) have no timeline today and stay so; the lookup refuses
   them with the existing message rather than inventing a place.
9. **Design and docs, same PR.** Update `docs/design.md#worktrees` (Target: mechanisms 1 and 3 and the
   one rule built, status, callers listed by function not line number, the single-repository acceptance
   shape; mechanism 2 pointing to #727 and the home repository to #726) and the change log; update
   `docs/design.md#registry-and-adapters` where the settings are described; `.agent/knowledge/
   script_reference.md`; skills citing the path; `.agent/WORKTREE_GUIDE.md` if it names the path.

Tests (all `.agent/scripts/tests/`): extend `test_resolve_work_plans_dir.sh` and
`test_records_write_gate.sh` (lookup per combination, the gate for an outside path, the two-places rule),
`test_progress_append.sh` (untracked: no commit; repo: commit in records clone, no push),
`test_dispatch_phase.sh` (handoff and exit contract name the looked-up path), `test_merge_pr.sh` (worktree
removal keeps untracked records; non-default combination refused with the #727 citation),
`test_project_registry.sh` (combinations stored, check no longer flags). Acceptance: one scripted
scenario on a throwaway single-repository project with no GitHub (`outside` + `untracked`, then `outside` +
`repo`) running plan, append and dispatch's `next` against it. Any new `test_*.sh` gets `chmod +x`.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_root`, `records_file`; `records_dir` and rules 2/2b use the lookup |
| `.agent/scripts/_project_registry.sh` | `project_records_get`; remove refusals and `PROJECT_RECORDS_LOOKUP_ISSUE`; exclude-file handling |
| `.agent/scripts/progress_append.sh`, `review_progress.sh` | path from the lookup; skip commit when untracked; commit in records clone for repo |
| `.agent/scripts/dispatch_phase.sh` | handoff, exit contract, `next`, round count use the lookup |
| `.agent/scripts/merge_pr.sh` | lookup for the gate's read and `Merge` entry; refuse other combinations (#727); cleanup keeps untracked records |
| `.agent/scripts/worktree_create.sh` | `--workflow` scaffold uses the lookup |
| `.agent/scripts/project_integration_audit.sh`, `project_setting.sh` | name the source of truth; accept combinations |
| `.claude/skills/*` (those citing the path), `onboard-project` | follow the lookup; zero-footprint roadmap offer |
| `docs/design.md` | Worktrees Target, Registry and adapters, change log |
| `.agent/scripts/tests/test_*.sh` | as listed above |

## Prior Art

Existing: `records_path`/`records_dir`/`resolve_work_plans_dir` are already the nearest lookup and the
records gate (#429, #437); `registry_worktree_dir` and `session_root.sh` treat a `worktrees=` override as
the root's own, taken as the model for the records location; `test_suite_repo` shows the `owner/repo`
settings form (not needed here). Rejected: a new separate lookup script (a second place to disagree with
the gate); symlinking outside records into the worktree (the write rule of #437 refuses symlinks).

## Serves

Light touch on projects (records outside a project that wants no footprint) and Flexibility, under
`docs/design.md#worktrees` (Target).

## Design Picture

Alters the Worktrees Target (mechanisms 1 and 3 and the one rule move from proposed to built; mechanism 2
and the home repository point to #727 and #726) and the settings description under
`docs/design.md#registry-and-adapters`, both in this PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design sections updated in the same PR |
| Only what's needed | No cross-repository gate walk, no home-repository key; merge gate untouched for (project, project) |
| Put each thing at the level it applies to | One function resolves the location; callers hold no path knowledge |
| A safeguard has to earn its cost | The gate is kept and extended, not duplicated |
| Verify before claiming | Callers by search; tests per combination |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | Entries still written through `progress_append.sh`; vocabulary unchanged |
| 0014 | Yes | Handoff `worktree=` / exit contract carry the looked-up path |
| 0016 | Yes | Records location counts as the root's own (named bend, as `worktrees=`) |
| 0017 | Yes | Design updated with the change |
| 0011/0012 | No | Single-repository only; no adapter verb needed |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Records path building | the seven-plus callers, skills, audit, tests | Yes |
| Settings accepted | `project_setting.sh`, onboarding, design | Yes |
| Merge gate reading elsewhere | #727 | No, follow-up there |
| Home repository | #726 | No, follow-up there |

## Open Questions

- For `tracking=repo`: the plan commits each entry on the records clone's current branch and never pushes.
  Is that right, or should the records clone use a branch per issue and push at a stated moment (for
  example when the issue's pull request merges)?
- For `location=project tracking=untracked`: the plan keeps the records in the project root checkout
  rather than the issue worktree so removing the worktree cannot lose them. Confirm, or say the records
  should stay in the worktree and removal should refuse until they are copied.
- The default combination and outside layout stay provisional in `project_records_default` (unchanged by
  this plan); say whether the sibling `<clone>-records` layout is acceptable now.

## Estimated Scope

Two pull requests: (1) the pure refactor onto the lookup, no behaviour change; (2) honouring the settings
(mechanism 3, `tracking=repo`, the one rule, settings accepted, design and skills).
