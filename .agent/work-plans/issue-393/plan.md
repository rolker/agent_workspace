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

Stated limit, plainly: until #727, a project whose records are `outside` or `project`+`untracked` cannot merge
through `merge_pr.sh`. The gate needs a progress.md committed at origin's branch head; records outside the
branch are never there. `merge_pr.sh` refuses such an issue up front, citing #727.

Callers found by search (not by the cited line numbers), all in `.agent/scripts/`:
`progress_append.sh` (`RECORDS=`, `FILE_REL`), `review_progress.sh` (`round`, `persist` rules and
compatibility path, `sources`, `findings`, `check`, `plan-sha`, `cold-read`), `dispatch_phase.sh`
(`resolve_issue_dir` area, the `progress=` and `exit_contract=` lines, `next`, the `implement` hint),
`merge_pr.sh` (gate lookup and the `Merge` entry, the worktree-removal progress check),
`_resolve_work_plans_dir.sh` (`records_dir`, `resolve_work_plans_dir` rules 2 and 2b),
`worktree_create.sh` (`--workflow` scaffold), `cross_model_review.sh` (`--work-plans-dir`),
`project_integration_audit.sh` (work-plans probes), `_project_registry.sh` (refusals, check),
`_bookkeeping.sh` (the bookkeeping pathspec `.agent/work-plans/issue-${issue}/*`, line 239) and
`progress_read.py` (takes the progress.md path as its argument) and the skills that cite the path
(`grep -rl "work-plans" .claude/skills`, found at build time). `_bookkeeping.sh` only matches a pattern for
in-branch bookkeeping between two commits: it stays as is while #727 is open (records outside the branch
are never in that diff). `progress_read.py` reads a path it is given and builds none: no change; its callers
get the path from the lookup.

## Approach

1. **The lookup, one function.** In `_resolve_work_plans_dir.sh` add `records_root <issue> [dir]`: reads
   the project's records combination (`location`, `location_path`, `tracking`, defaults from
   `project_records_default`) through a new reader in `_project_registry.sh` (`project_records_get
   <name>` printing location, tracking, resolved path), and prints the directory that holds
   `issue-N/`. Which project: `registry_resolve_session_dir "$WS_ROOT" <checkout>` (the registry match
   `session_root.sh` uses: a checkout under a project's registered folder, or under its `worktrees=`
   directory, longest match wins). A checkout no registry entry owns (the workspace itself, an unregistered
   folder) gets today's answer: `<top>/.agent/work-plans/issue-N`; workspace records stay (workspace,
   tracked). (project, project) resolves as today; (project, untracked) to the project root checkout (step
   3); (outside, *) to `<location_path>/.agent/work-plans/issue-N` (or the default layout's folder). The
   outside shape keeps `.agent/work-plans/issue-N/` inside the records location on purpose, so
   `records_path`'s existing shape regex (`(^|/).agent/work-plans/issue-<N>`) applies and its mismatch and
   symlink checks run; no new shape check is added. `records_dir` calls the lookup.
   **Write rule per combination** (`records_path --write` -> `_wpd_write_guard`; today it admits only a
   checkout on `feature/issue-N`, or in a folder `issue-*-N`, and refuses a default-branch checkout):
   `_wpd_write_guard` first asks whether the checkout holding the path is the looked-up records root for
   that issue and, if so, admits it whatever its branch: the project root checkout for (project,
   untracked) (on its default branch), the records clone for (outside, repo) and (outside, untracked) (on
   its current branch). Every other checkout keeps today's rule, so a write into a project root checkout
   or a clone that is not the configured records place is still refused. Tests in
   `test_records_write_gate.sh`: pass for each of those three roots; refuse the project root checkout when
   the project's records are (project, project); refuse an unconfigured clone; refuse a symlinked
   records folder; refuse a path naming issue M inside issue N's root.
2. **Every caller goes through it.** Replace each literal `.agent/work-plans/issue-N` build in the
   callers above with `records_dir` / `records_file <issue> plan|progress`; the exit contract and
   handoff text print the looked-up path, so a dispatched phase appends where the lookup says. Pure
   refactor first (own commit, existing tests unchanged and green), then the settings are honoured.
3. **Mechanism 3, untracked records.** `tracking=untracked`: `progress_append.sh` and `review_progress.sh
   persist` write the file and skip the commit (and say so in the printed line). `review_progress.sh
   plan-sha` today refuses an uncommitted plan (`cmd_plan_sha`) and the Plan Authored / Plan Review entries
   correlate on that SHA, so for untracked records it prints `git hash-object` of `plan.md` (a 40-hex
   content id of the same shape, changing whenever the plan changes) and says on stderr which kind it
   printed; the build checks every consumer of `**Plan**` (`round`, `persist`, dispatch) accepts it, and
   `test_plan_correlation.sh` gains a case where a revised plan gets a new id. For `location=project
   tracking=untracked`, the records live in the project root checkout's `.agent/work-plans/` (ignored via
   the clone's `.git/info/exclude`, shared by its worktrees; `project_setting.sh set` adds the line by
   reusing `worktree_create.sh`'s `wt_ensure_exclusion` pattern: idempotent, a line already there is not
   added twice, and when the project folder is not yet a git clone it adds nothing and prints a notice, the
   line then being added when the records are first written. `project_integration_audit.sh`'s existing
   `work-plans-not-ignored` check verifies the result), not in the issue worktree, so `merge_pr.sh` / `worktree_remove` cannot delete the only
   copy. `worktree_remove.sh` removes only the worktree and touches nothing outside it; `test_worktree_remove.sh`
   proves an untracked timeline survives (the test is on that script, since `merge_pr.sh` refuses these
   issues before any cleanup; see the stated limit). A fresh clone or second machine starts empty;
   `project_setting.sh check` and the onboarding text state this cost once.
4. **`tracking=repo`.** The records clone (`location_path`) is a git checkout; the lookup commits there,
   on the clone's current branch, with the same identity rules, one commit per appended entry, and never
   pushes (the host owns every push, as everywhere in the loop). `plan-sha` for (outside, repo) is the last
   commit in the records clone that touched `plan.md`.
5. **The one rule.** When records for an issue exist in two places (a worktree copy and the configured
   place), the lookup reads the configured one; the audit's `records-two-places` offer names it and a
   writer refuses to write the other copy (the write guard admits only the looked-up root). Tested by planting a stray copy.
6. **Honour the settings.** Drop the refusal in `project_setting.sh set`, the "not yet honoured" warning
   in `check`, and `PROJECT_RECORDS_LOOKUP_ISSUE`. `project_setting.sh`'s exit-3 contract (header lines
   63-87: `check` exit 3 "valid, but records settings not yet honoured (#393)", and the note printed at line
   282) loses that records meaning; exit 3 for `doc` usage errors stays, and the build greps every caller
   that tests for 3 (scripts and tests) and updates each; `project_records_check` keeps refusing a workspace as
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
`test_dispatch_phase.sh` (handoff and exit contract name the looked-up path), `test_merge_pr.sh` (a non-(project, project, tracked) combination is refused with the #727 citation
before any gate read), `test_worktree_remove.sh` (untracked records survive removal),
`test_project_file.sh` (11 matches pinning today's refusals and the not-yet-honoured warning),
`test_register_project.sh` (1) and `test_project_integration_audit.sh` (2) (combinations stored, check no
longer flags; `test_project_registry.sh` has no such match). Acceptance: one scripted
scenario on a throwaway single-repository project with no GitHub (`outside` + `untracked`, then `outside` +
`repo`) running plan, append and dispatch's `next` against it. Any new `test_*.sh` gets `chmod +x`.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_root`, `records_file`; `records_dir` and rules 2/2b use the lookup; `_wpd_write_guard` admits a looked-up records root |
| `.agent/scripts/_bookkeeping.sh`, `progress_read.py` | No change (pattern-only / path argument); named so the caller list is complete |
| `.agent/scripts/_project_registry.sh` | `project_records_get`; remove refusals and `PROJECT_RECORDS_LOOKUP_ISSUE`; exclude-file handling |
| `.agent/scripts/progress_append.sh`, `review_progress.sh` | path from the lookup; skip commit when untracked; commit in records clone for repo |
| `.agent/scripts/review_progress.sh` | `plan-sha` for untracked and repo records (Approach 3, 4) |
| `.agent/scripts/dispatch_phase.sh` | handoff, exit contract, `next`, round count use the lookup |
| `.agent/scripts/merge_pr.sh` | lookup for the gate's read and `Merge` entry; refuse other combinations (#727); cleanup keeps untracked records |
| `.agent/scripts/worktree_create.sh` | `--workflow` scaffold uses the lookup |
| `.agent/scripts/project_integration_audit.sh`, `project_setting.sh` | name the source of truth; accept combinations; drop the exit-3 "not yet honoured" meaning; idempotent exclude write |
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

Settled by the host's directions: `tracking=repo` commits on the records clone's current branch and never
pushes; `location=project tracking=untracked` keeps records in the project root checkout. Still provisional
(unchanged by this plan, in `project_records_default`): the default combination and the sibling
`<clone>-records` outside layout.

- For untracked records `plan-sha` prints a content hash instead of a commit SHA (Approach 3). Acceptable,
  or should an untracked project record something else as the correlation key?

## Estimated Scope

Two pull requests: (1) the pure refactor onto the lookup, no behaviour change; (2) honouring the settings
(mechanism 3, `tracking=repo`, the one rule, settings accepted, design and skills).
