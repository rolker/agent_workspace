# Plan: Backport to a second branch (records lookup fallback and a backport kind of work)

## Issue

https://github.com/rolker/agent_workspace/issues/520

## Context

A fix merged on one branch (for example `rolling`) that must also reach a second branch (`jazzy`) of the same repository leaves the review loop: the second branch has no `.agent/work-plans/issue-N/`, so `records_file` points at a missing file, `dispatch_phase.sh next` row 4 answers `review-issue`, and the merge gate finds no review. The owner shelved moving records off code branches (#727) and asked for this fix alone. His roadmap line (`docs/roadmap.md` 68, acceptance `gh-issue 520 closed`): "a merged fix goes to a second branch of the same repository with CI as its check, and the owner's merge is recorded".

Delivered in three pull requests on this one timeline (run-issue step 13): part 1 (**delivered**, [PR 744](https://github.com/rolker/agent_workspace/pull/744), merged 2026-12-09, "Part of #520"), part 2a ("Part of #520") and part 2b ("Closes #520"; its merge ticks the roadmap line through `merge_pr.sh` Step 1 on `main`).

Host decisions, open to the owner's veto (unchanged from the last revision, upheld by the third plan review):

- A backport branch's records live in their own folder, `.agent/work-plans/issue-N/backport-<base>/progress.md`: every writer keeps writing `progress.md`, and the folder cannot collide (add/add) with the source's `issue-N/progress.md` when one branch later merges into the other.
- The branch form `feature/issue-N-backport-<base>` is reserved for backports.
- Only a source pull request merged by `--merge` (two-parent merge commit) is backported; squash and rebase merges go through normal review.

## What part 1 delivered (PR 744, on main)

`records_ref_file <N> plan|progress --into <dir> [<from-dir>]` (`_resolve_work_plans_dir.sh` 671) and its wrapper `records_ref_file.sh`: one line `<source><TAB><path>`, `local` or `origin/<ref>` with a read-only copy (0444), read from origin's default branch, then from the base of the newest merged pull request that closes issue N. Exit 3 not found, 4 could not ask, 1 usage/gate/fork origin/symlink. The copy's root holds `.agent/records-ref` (`issue=<N> ref=origin/<ref> commit=<sha>`); `records_path --write` refuses it. Nothing in the loop calls it yet; `test_records_ref_fallback.sh` 398-401 greps `dispatch_phase.sh` to show that.

## Approach, part 2a: records folder and routing (no route change for an ordinary branch)

1. **`records_dir` per backport branch** — `records_dir N <dir>` (643) answers `issue-N/backport-<base-slug>/` when `<dir>`'s branch is `feature/issue-<N>-backport-<base>` (case ignored; `<base-slug>` is `<base>` with `/` as `-`), `issue-N/` on every other branch. New `records_issue_dir N <dir>` (the issue's own folder on any branch) is used only by `records_ref_file`, so the merged timeline is still found where the source keeps it. `_wpd_checkout_is_issue` already accepts the backport branch through `(-|$)`; tested.
2. **Writers and readers follow `records_dir`** — `progress_append.sh` (100), `review_progress.sh` `round` (168) and `persist` (337, 375; the message at 339 names the folder `records_dir` gives), `dispatch_phase.sh` (375, 554, 560, 705, 980) and the phases using `resolve_work_plans_dir` need no change. Changed: `merge_pr.sh` `_gate_rel` (1390) from `records_dir` relative to the worktree top, and the hand-built paths at 1589, 1597-1601, 1671, 1681, 1800-1801 and 1822-1823 use it; `cross_model_review.sh`'s `WORK_PLANS_DIR_OVERRIDE` (737) via `records_dir`; `review_progress.sh sources` (path regex, 498) and `progress_read.py`'s path-derived issue check accept `issue-N/backport-<slug>/progress.md`; `_bookkeeping.sh`'s `issue-N/*` pattern (239) is asserted to cover the subfolder, widened if not. None writes the read-only copy.
3. **The owner's merge is a `## Checkpoint`** (After: merge, Decided-by: owner) appended by run-issue before `merge_pr.sh` runs, as for every pull request; on a backport branch it lands in the backport folder (step 1). No new entry type.
4. **Marker names the repository** — `issue=<N> repo=<owner/repo|none> ref=origin/<ref> commit=<sha>`. From a package worktree the copy is accepted only when the manifest header's repository equals `repo=` (case ignored); `none` or an old-form marker is refused there. Tests: another repository's same issue number refused, matching accepted, old form refused.
5. **NOT_FOUND is a definite answer** — the GraphQL query adds `nameWithOwner`; when it equals the repository and every error is the issue-level `NOT_FOUND` (path `["repository","issue"]`, checked 2026-12-09 on issue 999999 and on PR number 744), exit 3. Repository-level `NOT_FOUND`, any other error, empty or non-JSON output stay exit 4. Tests with a stub `gh` printing each body and exiting 1.
6. **run-issue reads the fallback before `next`; `next` stays free of `gh`** — when the branch's own `progress.md` is absent, run-issue runs `records_ref_file.sh N progress --into <mktemp -d>`: exit 3 → `next` as today (row 4, `review-issue`); exit 4 → stop and tell the owner, never `review-issue`; exit 1 → stop with its message; `origin/<ref>` → `next --read-from <copy>`. `next --read-from` on a branch with no records answers `action=backport read_from=origin/<ref>`; until part 2b the host stops there and tells the owner the issue has merged work on another branch. `--read-from` is refused (exit 2) when the branch has its own `progress.md` or the copy is not marked for this issue and repository (step 4).
7. **`next` tested on fixtures** (replaces the grep at `test_records_ref_fallback.sh` 398-401) — a no-folder fixture without `--read-from` answers `review-issue` with a logging `gh` stub first on PATH and origin set to a missing path, asserting an empty stub log and no fetch; with `--read-from`, `backport`; with its own file, or a copy of another issue or repository, exit 2; on a hand-made `feature/issue-N-backport-jazzy` branch, writers land in `issue-N/backport-jazzy/` and `issue-N/progress.md` is not created; an ordinary branch's routes are unchanged (the existing `test_dispatch_phase.sh` suite).
8. **Docs (2a)** — `docs/design.md#review-loop-and-timeline` (records folder per backport branch; run-issue reads the merged timeline before `next`); `run-issue/SKILL.md` start step and token table (`backport`, stop for now); `script_reference.md` (marker, `--read-from`); design change-log entry.

## Approach, part 2b: the backport kind of work

9. **Worktree and branch** — `worktree_create.sh --issue N --type <t> --backport <base>`: branch `feature/issue-N-backport-<base>` from `origin/<base>` (fetched), directory `<DIR_PREFIX>-backport-<base-slug>`; refused with `--parent-issue`, `--layer`, `--workflow`; `--branch feature/issue-N-backport-*` without `--backport` refused (reserved form). `find_worktree_by_issue`'s glob `issue-*-<N>` (`_worktree_helpers.sh` 446) never matches the backport directory, so source lookups are unchanged; `dispatch_phase.sh`, `worktree_enter.sh` and `worktree_remove.sh` gain `--backport <base>`. Package worktree: the manifest header gains `backport=<base>` and `issue_checkout_of` takes the owning entry on the backport branch. Input from 2a's review: today a package worktree's owning checkout is picked by an exact `feature/issue-<N>` branch match (`issue_checkout_of`, `_resolve_work_plans_dir.sh`, and `merge_pr.sh`'s package lookup), so an owning checkout on `feature/issue-<N>-backport-<base>` has none; 2a creates no such branch, and 2b's change to both lookups is what gives it one, tested on a package worktree. `merge_pr.sh` finds the worktree by branch (`find_worktree_for_branch`, 340): unchanged, tested with both worktrees open.
10. **`backport.sh --issue N --pr <source PR> --base <branch>`** (run by the host after the owner names the PR and base) — refuses a source not merged by `--merge`, or of another repository. Reads the source timeline with `records_ref_file.sh` (exit 3, 4 or 1 stops and writes nothing). Creates the worktree (step 9), picks `git rev-list --reverse --no-merges <merge>^1..<merge>^2` with `git cherry-pick -x --no-commit`, drops `.agent/work-plans/issue-N/` from each pick, skips records-only commits. A conflict aborts and writes a `## Backport` entry with **Status**: failed naming the commit. On success writes the entry, pushes, opens the pull request into `<base>` with `gh_create_pr.sh` ("Part of #N", a `## Decision summary` naming the source PR, the picks and CI as the check). `--no-push` for tests.
11. **`## Backport` entry (ADR-0013 addendum)** — `**Source-PR**`, `**Source-Commits**` (non-records SHAs, each with its `git patch-id --stable`), `**Backport-Commits**`, `**Base**`, `**Read-from**` (ref and commit from the marker). Added to `CANONICAL_TYPES` (`progress_read.py` 67), check-exit's table (`--skill backport`) and `next`'s rows: complete with `--pr open` → `checkpoint:merge` (reason: a backport, CI is its check); `--pr none|draft` → `publish`; failed → `checkpoint:phase-failed phase=backport`; after the merge checkpoint, `merge`; `--pr merged` → `done`; never `review-issue` or `plan`. 2a's `action=backport` gains run-issue's step: ask the owner which merged PR goes to which base, run `backport.sh`. Where a closed issue enters (2a review round 2): run-issue step 2 ends the run on a `CLOSED` issue before step 3's records lookup, and a source PR merged with `Closes #N` closes the issue, so the usual backport never reaches the `backport` stop. 2b settles the entry; a proposal: step 2 goes on to step 3 for a closed issue when the branch is a backport branch (`feature/issue-N-backport-*`) or when the host was asked to backport it, and otherwise still ends with `done`; tested on a closed issue with a merged timeline.
12. **`merge_pr.sh` on a backport PR** (branch `feature/issue-N-backport-*`) —
    - *Step 1 (1154) skips the roadmap update*, as for package and skill PRs, with the message "backport PR: the issue's roadmap row belongs to its default-branch merge". Tested: a workspace backport fixture leaves the base's roadmap untouched.
    - *CI is its check*: when the backport folder has no review that meets condition (a), the merge needs CI that ran and passed: `no-ci` (2624), `ci_wait=never` and `--no-wait` are refused for it, saying a backport without CI goes to `review-code` first. `--force-unreviewed` still overrides with its `## Merge (unreviewed)` record. Tested for each.
    - The gate itself is unchanged: a workspace backport (enforced, 1244, and the workspace runs no PR CI) is refused to `checkpoint:merge-refused` and takes a normal review; a project backport's gate stays report-only until #265 and writes its `## Merge (report-only)` record in the backport folder.
13. **Acceptance test** — new `test_backport.sh` (`chmod +x`): a fixture repository with `rolling` carrying a merged issue (records, mixed and code commits, merged with `--merge`) and `jazzy` without records, as a single-repository checkout and as a package worktree (no project named in script text). Covers: picks exclude the records folder; the `## Backport` entry, the owner's merge `## Checkpoint` and the gate's record land in `issue-N/backport-jazzy/progress.md`, never `issue-N/progress.md`; worktree lookup with both open; step 11's `next` rows; step 12's roadmap skip and CI refusals; squash-merged source refused; merging rolling into jazzy afterwards has no add/add conflict; a second backport to another base does not collide.
14. **Docs (2b)** — ADR-0013 addendum; `docs/design.md#merge-gate` (a backport PR: roadmap skipped, CI required without a review) and `#review-loop-and-timeline` (the backport kind of work); `run-issue/SKILL.md` step 13 and the `backport` route; `script_reference.md` (`backport.sh`, `--backport`); `worktree_create.sh` header; change-log entry.

**Follow-up, named and not opened**: once project gate enforcement lands (issue 265), the gate may accept a `## Backport` in place of a review when every pick is patch-equal to a reviewed source commit. It needs the source's own review checked (no `## Merge (unreviewed|report-only)` for it), the source commits recomputed from its merge commit rather than read from the entry, and a test of a pick whose context lines differ (`patch-id` hashes context). Part 2b's `**Source-Commits**` patch-ids are its evidence.

## Files to Change

| Part | File | Change |
|---|---|---|
| 2a | `_resolve_work_plans_dir.sh` | backport folder in `records_dir`, `records_issue_dir`, marker `repo=` and its check, NOT_FOUND exit 3 |
| 2a | `dispatch_phase.sh` | `--read-from`, `action=backport` |
| 2a | `merge_pr.sh` | `_gate_rel` and the hand-built record paths from `records_dir` |
| 2a | `review_progress.sh`, `progress_read.py`, `cross_model_review.sh`, `_bookkeeping.sh` (if needed) | backport folder accepted; override via `records_dir` |
| 2a | tests: `test_records_ref_fallback.sh`, `test_dispatch_phase.sh`, `test_resolve_work_plans_dir.sh`, `test_merge_pr_gate.sh` | steps 4, 5, 7 |
| 2a | `docs/design.md`, `run-issue/SKILL.md`, `script_reference.md` | step 8 |
| 2b | `backport.sh` (new), `worktree_create.sh`, `worktree_enter.sh`, `worktree_remove.sh`, `_worktree_helpers.sh` | steps 9, 10 |
| 2b | `dispatch_phase.sh`, `progress_read.py`, `merge_pr.sh` | `## Backport` rows and type; Step 1 skip and CI rule |
| 2b | tests: `test_backport.sh` (new), `test_worktree_create.sh`, `test_worktree_remove.sh`, `test_dispatch_phase.sh`, `test_merge_pr_gate.sh` | steps 11-13 |
| 2b | ADR-0013, `docs/design.md`, `run-issue/SKILL.md`, `script_reference.md` | step 14 |

## Prior Art

`records_root`/`records_dir`/`records_file` (#393) are the one place the lookup changes. Part 1's `records_ref_file` is the only reader of another ref. `merge_pr.sh` already skips Step 1 for package and skill PRs and already waits for CI; part 2b adds a backport case to each. `cherry-pick -x` records the source; `git patch-id --stable` is recorded, not enforced. Rejected: a `backport-<base>.md` file (every writer would need it), copying `progress.md` to the backport branch (add/add), writing to the source branch, moving records off code branches (#727, shelved), a `gh` call inside `next`, the patch-id gate now (changes no merge today: workspace PRs have no CI, project gates are report-only).

## Serves

Quality of the work and Trust, control and information (a fix reaches every branch that needs it, with a check and a recorded merge), under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`.

## Design Picture

Yes. Part 2a changes `docs/design.md#review-loop-and-timeline`; part 2b changes it again and `docs/design.md#merge-gate`, each in its own pull request (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Each part updates the design sections it changes |
| Ask about what matters | The three host decisions and the CI rule are listed for veto; the patch-id gate is deferred with its reason |
| Enforce what matters, as simply as possible | One `records_dir` change moves every writer; CI is required only where no review stands in for it |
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
| `records_dir` | writers and readers (step 2), their suites | Yes (2a) |
| `next` inputs and rows | `test_dispatch_phase.sh`, run-issue start step and token table | Yes (2a, 2b) |
| Marker format | the guard, `next --read-from`, part 1's tests | Yes (2a) |
| `merge_pr.sh` Step 1 and CI wait on a backport | `test_merge_pr_gate.sh`, design `#merge-gate` | Yes (2b) |
| Worktree naming | create, enter, remove and their suites | Yes (2b) |
| New entry type | ADR-0013 addendum, `progress_read.py` | Yes (2b) |
| Patch-id gate | issue 265 follow-up | No — named follow-up |

## Open Questions

For the owner (approve or veto, one line each):

- Backport records in `issue-N/backport-<base>/progress.md`; `feature/issue-N-backport-<base>` reserved; squash/rebase-merged sources take a normal review.
- New: a backport PR without a review must have CI that ran and passed (no `no-ci`, `ci_wait=never` or `--no-wait`); `--force-unreviewed` still overrides.

Not a question: the SSH-alias origin refusal from part 1 stays (no project clone on this machine uses an alias).

## Estimated Scope

Two more pull requests: 2a (steps 1-8), then 2b (steps 9-14), each through its own implement and review on this timeline.
