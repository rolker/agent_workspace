# Plan: Backport to a second branch (records lookup fallback and a backport kind of work)

## Issue

https://github.com/rolker/agent_workspace/issues/520

## Context

A fix merged on one branch (for example `rolling`) that must also reach a second branch (`jazzy`) of the same repository leaves the review loop: the second branch has no `.agent/work-plans/issue-N/`, so `records_file` points at a missing file, `dispatch_phase.sh next` row 4 answers `review-issue`, and the merge gate finds no review. The owner shelved moving records off code branches (#727) and asked for this fix alone. His roadmap line (`docs/roadmap.md` 68, acceptance `gh-issue 520 closed`): "a merged fix goes to a second branch of the same repository with CI as its check, and the owner's merge is recorded".

Delivered in three pull requests on this one timeline (run-issue step 13): part 1 (**delivered**, [PR 744](https://github.com/rolker/agent_workspace/pull/744), merged 2026-12-09, "Part of #520"), part 2a (**delivered**, [PR 747](https://github.com/rolker/agent_workspace/pull/747), merged 2026-12-10, "Part of #520") and part 2b ("Closes #520"; its merge ticks the roadmap line through `merge_pr.sh` Step 1 on `main`).

Host decisions, accepted with the plan by the owner's "Yes" (Checkpoint 2026-12-10 06:34):

- A backport branch's records live in their own folder, `.agent/work-plans/issue-N/backport-<slug>/progress.md` (`<slug>` = `<base>` lower-cased, `/` as `~`): every writer keeps writing `progress.md`, and the folder cannot collide (add/add) with the source's `issue-N/progress.md` when one branch later merges into the other.
- The branch form `feature/issue-N-backport-<base>` is reserved for backports.
- Only a source pull request merged by `--merge` (two-parent merge commit) is backported; squash and rebase merges go through normal review.

## What parts 1 and 2a delivered (on main)

Part 1 ([PR 744](https://github.com/rolker/agent_workspace/pull/744)): `records_ref_file` (`_resolve_work_plans_dir.sh` 770) and `records_ref_file.sh`, a read-only marked copy of the merged timeline from origin's default branch or the newest merged closing PR's base.

Part 2a ([PR 747](https://github.com/rolker/agent_workspace/pull/747), merged 2026-12-10, **delivered**): `records_backport_sub` (706: `feature/issue-<N>-backport-<base>` gives `/backport-<slug>`, `<slug>` = `<base>` lower-cased with every `/` as `~`), `records_dir` (716) and `records_file` (750) answer the backport folder, `records_issue_dir` (740) the issue's own folder; `records_file.sh`; `_wpd_refuse_link_on_way` (810) refuses a symlink on the way to the timeline; the marker carries `repo=`; issue-level NOT_FOUND is exit 3; run-issue step 3 reads the fallback before `next`; `next --read-from` answers `action=backport` (`dispatch_phase.sh` 1044-1060); `merge_pr.sh`'s gate reads the backport folder from the PR branch (1398-1407); `backport` is a stop with "start as new work here" (`run-issue/SKILL.md` 403-414, 1438-1449). Ordinary branches route as before.

## Approach, part 2b: the backport kind of work (this PR says "Closes #520")

1. **Worktree and branch** — `worktree_create.sh --issue N --type <t> --backport <base>`: branch `feature/issue-N-backport-<base>` from `origin/<base>` (fetched), directory `<DIR_PREFIX>-backport-<slug>` (`<slug>` from `records_backport_sub`, so the folder and the directory name agree); refused with `--parent-issue`, `--layer`, `--workflow`; `--branch feature/issue-N-backport-*` without `--backport` refused (reserved form). `find_worktree_by_issue`'s glob `issue-*-<N>` (`_worktree_helpers.sh` 446) never matches the backport directory, so source lookups are unchanged; `dispatch_phase.sh`, `worktree_enter.sh` and `worktree_remove.sh` gain `--backport <base>`. `merge_pr.sh` finds the worktree by branch (`find_worktree_for_branch`, 340): unchanged, tested with source and backport worktrees both open.
2. **Package worktree: one owning-branch rule (input 3)** — today three lookups demand the owning checkout be on exactly `feature/issue-<N>`: `issue_checkout_of` (`_resolve_work_plans_dir.sh` 356), `merge_pr.sh`'s package lookup (1028) and its recorded-base check (1593). A package backport worktree's header gains `backport=<base>`; a new `owning_branch_of <wt> <N>` prints `feature/issue-<N>-backport-<base>` when the header has it, `feature/issue-<N>` otherwise, and all three take the branch from it. Decided this way because one rule read from the header keeps the three from drifting apart, and a header without `backport=` answers exactly as today. Tested on a package fixture: the owning entry is found on the backport branch, the base check compares against `<base>`, and an ordinary package worktree is unchanged.
3. **`backport.sh --issue N --pr <source PR> --base <branch>`** (run by the host after the owner names the PR and base) — refuses a source not merged by `--merge`, of another repository, or whose merge commit is already in `origin/<base>` (`git merge-base --is-ancestor`: nothing to carry). Reads the source timeline with `records_ref_file.sh` (exit 3, 4 or 1 stops and writes nothing). Creates the worktree (step 1), picks `git rev-list --reverse --no-merges <merge>^1..<merge>^2` with `git cherry-pick -x --no-commit`, drops `.agent/work-plans/issue-N/` from each pick, skips records-only commits. A conflict aborts and writes a `## Backport` entry with **Status**: failed naming the commit. On success writes the entry, pushes, opens the pull request into `<base>` with `gh_create_pr.sh` ("Part of #N", a `## Decision summary` naming the source PR, the picks and CI as the check). `--no-push` for tests.
4. **`## Backport` entry (ADR-0013 addendum)** — `**Source-PR**`, `**Source-Commits**` (non-records SHAs, each with its `git patch-id --stable`), `**Backport-Commits**`, `**Base**`, `**Read-from**` (ref and commit from the marker). Added to `CANONICAL_TYPES` (`progress_read.py` 67), check-exit's table (`--skill backport`) and `next`'s rows: complete with `--pr open` → `checkpoint:merge` (reason: a backport, CI is its check); `--pr none|draft` → `publish`; failed → `checkpoint:phase-failed phase=backport`; after the merge checkpoint, `merge`; `--pr merged` → `done`; never `review-issue` or `plan`.
5. **run-issue's backport step and the two entries to it** — `action=backport` (run-issue 1438-1449) stops being a stop: the host asks the owner which merged PR goes to which base, with "start as new work here" kept, then runs `backport.sh`.
   - *Closed issue (input 1)*: step 2 (run-issue 342) still ends a `CLOSED` issue with `done`, except when the owner asked for a backport (`/run-issue N --backport <base>`) or the worktree is on a backport branch (a resume); then it goes on to step 3. Decided on the owner's word rather than on what the records show, because a closed issue with a merged timeline is the ordinary finished case and only the owner knows another branch needs it; the `done` message names the `--backport` form. Tested: a closed issue without `--backport` is `done`; with it, it reaches `backport.sh`.
   - *Stale branch of an open issue (input 2)*: `next` stays free of `gh` and keeps answering `backport` for any matching copy; it cannot tell a branch cut for another base from one cut before the merge. Decided to leave the telling to the owner's answer (which PR, which base, or "start as new work here"), with `backport.sh`'s already-in-base refusal (step 3) as the git-only check behind it; a `gh` read in `next` was rejected in part 1 and nothing has changed that.
6. **review-plan's PR-number form on a backport PR (deferred from 2a)** — the backport route has no plan phase, and the PR-number form reads `issue-<issue>/plan.md` at the head (review-plan 159, 470), which on a backport branch is the base's file or none. On a PR whose head branch is a backport branch (`records_backport_sub` non-empty) it stops and says a backport carries no plan of its own, naming the source's plan (`--issue N` from the source checkout). Tested in its suite or by a grep-free fixture where review-plan has one; otherwise covered by the text and `test_backport.sh` not dispatching it.
7. **`merge_pr.sh` on a backport PR** (branch `feature/issue-N-backport-*`) —
   - *Step 1 (1161-1167) skips the roadmap update*, as for package and skill PRs, with "backport PR: the issue's roadmap row belongs to its default-branch merge". Tested: a workspace backport fixture leaves the base's roadmap untouched.
   - *CI is its check (owner-approved 2026-12-10)*: when the backport folder has no review that meets condition (a), the merge needs CI that ran and passed: at least one check registered on the target commit and every one succeeded. `no-ci` (2639/2656), `never-registered` (2642/2674), `timeout` (2647/2681), `ci_wait=never` (2162) and `--no-wait` are refused for it; the refusal texts that now point at `--no-wait` and `ci_wait=never` (2663-2678) get a backport variant saying a backport without CI goes to `review-code` first. `--force-unreviewed` still overrides with its `## Merge (unreviewed)` record. Tested for each result, `never-registered` and `timeout` included.
   - The gate is otherwise unchanged: a workspace backport (enforced, 1251; the workspace runs no PR CI) is refused to `checkpoint:merge-refused` and takes a normal review; a project backport's gate stays report-only until #265 and writes its record in the backport folder.
8. **Acceptance test** — new `test_backport.sh` (`chmod +x`): a fixture repository with `rolling` carrying a merged issue (records, mixed and code commits, merged with `--merge`) and `jazzy` without records, as a single-repository checkout and as a package worktree (no project named in script text). Covers: picks exclude the records folder; the `## Backport` entry, the owner's merge `## Checkpoint` and the gate's record land in `issue-N/backport-jazzy/progress.md`, never `issue-N/progress.md`; a base with `/` uses the `~` slug in folder and directory; worktree lookup with both open; step 4's `next` rows; step 7's roadmap skip and CI refusals; squash-merged and already-in-base sources refused; merging rolling into jazzy afterwards has no add/add conflict; a second backport to another base does not collide.
9. **Docs (2b)** — ADR-0013 addendum; `docs/design.md#merge-gate` (a backport PR: roadmap skipped, CI required without a review) and `#review-loop-and-timeline` (the backport kind of work, replacing 2a's "added by the last part" text); `run-issue/SKILL.md` steps 2, 3, 13, usage and the `backport` token; `review-plan/SKILL.md` PR-number form; `script_reference.md` (`backport.sh`, `--backport`, `owning_branch_of`); `worktree_create.sh` header; change-log entry.

**Follow-up, named and not opened**: once project gate enforcement lands (issue 265), the gate may accept a `## Backport` in place of a review when every pick is patch-equal to a reviewed source commit. It needs the source's own review checked (no `## Merge (unreviewed|report-only)` for it), the source commits recomputed from its merge commit rather than read from the entry, and a test of a pick whose context lines differ (`patch-id` hashes context). The `## Backport` entry's `**Source-Commits**` patch-ids are its evidence.

## Files to Change (2b)

| File | Change |
|---|---|
| `backport.sh` (new), `worktree_create.sh`, `worktree_enter.sh`, `worktree_remove.sh`, `_worktree_helpers.sh` | steps 1, 3 |
| `_resolve_work_plans_dir.sh` (`owning_branch_of`, `issue_checkout_of`) | step 2 |
| `dispatch_phase.sh`, `progress_read.py` | `## Backport` rows and type; `--backport` |
| `merge_pr.sh` | owning branch (step 2); Step 1 skip and CI rule (step 7) |
| `run-issue/SKILL.md`, `review-plan/SKILL.md` | steps 5, 6 |
| tests: `test_backport.sh` (new), `test_worktree_create.sh`, `test_worktree_remove.sh`, `test_dispatch_phase.sh`, `test_merge_pr_gate.sh`, `test_resolve_work_plans_dir.sh`, `test_package_issue_loop.sh` | steps 1-8 |
| ADR-0013, `docs/design.md`, `script_reference.md` | step 9 |

## Prior Art

`records_root`/`records_dir`/`records_file` (#393) are the one place the lookup changes. Part 1's `records_ref_file` is the only reader of another ref. `merge_pr.sh` already skips Step 1 for package and skill PRs and already waits for CI; part 2b adds a backport case to each. `cherry-pick -x` records the source; `git patch-id --stable` is recorded, not enforced. `owning_branch_of` replaces three copies of one branch test. Rejected: a `backport-<base>.md` file (every writer would need it), copying `progress.md` to the backport branch (add/add), writing to the source branch, moving records off code branches (#727, shelved), a `gh` call inside `next`, the patch-id gate now (changes no merge today: workspace PRs have no CI, project gates are report-only).

## Serves

Quality of the work and Trust, control and information (a fix reaches every branch that needs it, with a check and a recorded merge), under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`.

## Design Picture

Yes. Part 2a changed `docs/design.md#review-loop-and-timeline` (delivered); part 2b changes it again and `docs/design.md#merge-gate` in its own pull request (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Each part updates the design sections it changes |
| Ask about what matters | The host decisions and the CI rule were put to the owner and approved; the closed-issue entry waits on his `--backport` word; the patch-id gate is deferred with its reason |
| Enforce what matters, as simply as possible | One `owning_branch_of` rule for three lookups; CI is required only where no review stands in for it |
| Only what's needed | No gate change that alters no merge; one folder rule, one entry type, one `next` input |
| Test what breaks | `next` runs on fixtures, not a grep; the acceptance test asserts no `issue-N/progress.md` on the backport branch |
| Use the main tool fully; keep the work tool-neutral | The merged-PR base from `gh` with the repository named; off GitHub the lookup ends at the default branch (exit 3) |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | Addendum for `## Backport` (2b); records folder per backport branch (2a) |
| 0017 | Yes | Design sections in each part |
| 0002 | Yes | The backport runs in its own worktree on the pinned base |
| 0010 | Yes | Git refs and `gh`, not git-bug |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `records_dir`, marker, `next --read-from` | writers, readers, run-issue step 3, suites | Done (2a) |
| `next` rows for `## Backport` | `test_dispatch_phase.sh`, run-issue token table | Yes |
| Package owning branch | `issue_checkout_of`, `merge_pr.sh` 1028/1593, package suites | Yes |
| run-issue step 2 on a closed issue | run-issue usage, design text | Yes |
| Backport PR and review-plan | review-plan PR-number form | Yes |
| `merge_pr.sh` Step 1 and CI wait on a backport | `test_merge_pr_gate.sh`, design `#merge-gate` | Yes (2b) |
| Worktree naming | create, enter, remove and their suites | Yes (2b) |
| New entry type | ADR-0013 addendum, `progress_read.py` | Yes (2b) |
| Patch-id gate | issue 265 follow-up | No — named follow-up |

## Open Questions

None for the owner. Already decided and kept: the host decisions above (unvetoed through the owner's "Yes" of 2026-12-10), and the CI rule as the owner approved it (Checkpoint 2026-12-10 06:34). The three inputs from 2a are decided in step 2 (one owning-branch rule) and step 5 (closed issue on the owner's `--backport` word; stale branch left to the owner's answer plus the already-in-base refusal). No AGENTS.md or CLAUDE.md change is needed.

## Estimated Scope

One pull request, part 2b (steps 1-9), into `main`, saying "Closes #520"; its merge ticks the roadmap line.
