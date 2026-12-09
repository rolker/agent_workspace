# Plan: Backport to a second branch (records lookup fallback and a backport kind of work)

## Issue

https://github.com/rolker/agent_workspace/issues/520

## Context

A fix merged on one branch (for example `rolling`) that must also reach a second branch (`jazzy`) of the same repository leaves the review loop: the second branch has no `.agent/work-plans/issue-N/`, so `records_file` points at a missing file, `dispatch_phase.sh next` row 4 answers `review-issue`, and the merge gate finds no review. The owner shelved moving records off code branches (#727) and asked for this fix alone (direction comment and restart checkpoint of 2026-12-09). His roadmap line (PR 716, Path 2): a backport is a short kind of work of its own, CI is its check, and the owner's merge is recorded. So a cherry-pick of already-reviewed commits gets no second code review.

Delivery in two parts on this one timeline (run-issue step 13). **Part 1 is delivered**: [PR 744](https://github.com/rolker/agent_workspace/pull/744), merged into `main` on 2026-12-09 ("Part of #520"). Part 2 follows and builds on what landed there, summarised below.

Decided by the host, open to the owner's veto:

- **Where the backport's entries live (revised).** Every timeline writer keeps writing a file named `progress.md`; on a backport branch the records lookup names the backport's own folder, `.agent/work-plans/issue-N/backport-<base>/`, so the backport's `progress.md` is `issue-N/backport-jazzy/progress.md`. Reason: two branches that each add `issue-N/progress.md` with different contents conflict add/add when one later merges into the other (rolling into jazzy); a subfolder per base cannot collide with the source's `progress.md` nor with a backport to another base, and no writer needs a new file name. This replaces the earlier `backport-<base>.md` file, which every writer would have had to learn (second plan review, finding 1). The merged timeline is read only, from the ref, through part 1's read-only copy.
- A backport needs CI plus the owner's merge. The gate accepts a `## Backport` entry in place of a code review only when every pick is patch-equal to a non-records commit of the source pull request and CI actually ran and passed (step 14).

## What part 1 delivered (PR 744, on main)

- `records_ref_file <N> plan|progress --into <dir> [<from-dir>]` in `_resolve_work_plans_dir.sh` and its wrapper `records_ref_file.sh`. One output line `<source><TAB><path>`: `local` when the checkout has the file, else `origin/<ref>` and a read-only copy (0444) at `<into>/.agent/work-plans/issue-N/<kind>.md`, read from origin's default branch, then from the base of the newest merged pull request of the issue's repository that closes issue N (`closedByPullRequestsReferences`, `gh api graphql`). Exit 3: on no ref tried (a normal outcome; also when the checkout names no GitHub repository, after the default branch). Exit 4: origin or GitHub could not be asked. Exit 1: usage, the records gate, a fork origin (origin is not the repository `issue_repo.sh` names; this includes an SSH-alias origin in a package worktree), or a symbolic link on the ref.
- The copy's root holds a marker `.agent/records-ref` (`issue=<N> ref=origin/<ref> commit=<sha>`); `issue_checkout_guard` accepts a read of a copy marked for the same issue from a package worktree. `records_path --write` refuses the copy (it is in no checkout). Nothing in the loop calls it; `dispatch_phase.sh` is unchanged.
- Tests: `test_records_ref_fallback.sh` (125 checks at merge). Its "no default read goes through the fallback" check is still a grep of `dispatch_phase.sh` (line ~400).

## Approach (part 2)

8. **The records folder of a backport branch** — `records_dir N <dir>` answers `<top>/.agent/work-plans/issue-N/backport-<base-slug>/` when `<dir>`'s branch is `feature/issue-<N>-backport-<base>` (case ignored, as `_wpd_checkout_is_issue` reads branches; `<base-slug>` is `<base>` with `/` as `-`), and `issue-N/` as today on every other branch. New `records_issue_dir N <dir>`: the issue's own folder on any branch, used only by `records_ref_file` (its local check and the copy's path), so the merged timeline is still found where the source branch keeps it. `_wpd_checkout_is_issue` already accepts the backport branch as issue N's through `(-|$)`; tested. The branch form is reserved for backports (step 10).
9. **Where each writer writes** (answers finding 1: every writer still writes `progress.md`; none writes the read-only copy, which `records_path --write` refuses, part 1's test). On a backport branch each writes `issue-N/backport-<base>/progress.md`, through `records_dir`/`records_file`:

    | Writer | Today | Part 2 change |
    |---|---|---|
    | `progress_append.sh` | `records_file ... progress` (line 100) | none (follows step 8) |
    | `review_progress.sh persist` | compat `records_file` (375); strict `resolve_work_plans_dir` (318) checked against `records_dir` (337) | message at 339 names the folder `records_dir` gives |
    | run-issue checkpoints, the owner's `checkpoint:merge` included | `progress_append.sh` | none |
    | `backport.sh`'s `## Backport` entry | new | through `progress_append.sh` |
    | `merge_pr.sh` `## Merge (report-only|unreviewed)` | `progress_append.sh -C "$_gate_wt"` (1790), but `_gate_rel` and the checks at 1390, 1589-1601, 1671-1681, 1800, 1822 build `issue-N/progress.md` by hand | `_gate_rel` from `records_dir` relative to the worktree top; the hand-built paths go |
    | phases using `resolve_work_plans_dir` (plan-task, reviews) | `records_dir` | none |
    | `cross_model_review.sh` `WORK_PLANS_DIR_OVERRIDE` (737) | hand-built `issue-N` | `records_dir` of the explicit dir |

    Readers follow the same folder: `dispatch_phase.sh` handoff (554/560), check-exit (705), `next` (980), `review_progress.sh round` (168), the gate (1390-1423). `review_progress.sh sources` (path regex at 498) and `progress_read.py`'s path-derived issue check accept `issue-N/backport-<slug>/progress.md`. `_bookkeeping.sh` 239's `issue-N/*` pattern must cover the subfolder: a test asserts it, the pattern is widened if not.
10. **The owner's merge is a `## Checkpoint`** (After: merge, Decided-by: owner) that run-issue appends in the backport worktree, through `progress_append.sh`, before `merge_pr.sh` runs, as for every pull request. An enforced merge writes no `## Merge` entry (only the report-only and unreviewed forms exist, `progress_read.py` CANONICAL_TYPES 77-78); the earlier "recorded by the existing `## Merge` entry" is withdrawn.
11. **Worktree and branch** (answers the second review's finding 2) — `worktree_create.sh --issue N --type <t> --backport <base>`: branch `feature/issue-N-backport-<base>`, started from `origin/<base>` (fetched), directory `<DIR_PREFIX>-backport-<base-slug>`; refused with `--parent-issue`, `--layer` and `--workflow`; a `--branch feature/issue-N-backport-*` without `--backport` is refused (the form is reserved). `find_worktree_by_issue` globs `issue-*-<N>` (`_worktree_helpers.sh` 446), which never matches the backport directory, so every source lookup is unchanged; `dispatch_phase.sh` (handoff, check-exit, `next`), `worktree_enter.sh` and `worktree_remove.sh` gain `--backport <base>` to pick it. A package worktree (the test case's shape): the manifest header gains `backport=<base>` and `issue_checkout_of` takes the owning entry on `feature/issue-N-backport-<base>` when it is there. `merge_pr.sh` already finds the worktree by branch (`find_worktree_for_branch`, 340) and reads issue N from the branch: unchanged, tested. Tests with the source and backport worktrees both open.
12. **`backport.sh --issue N --pr <source PR> --base <branch>`** (run by the host) — refuses a source pull request not merged by `--merge` (a two-parent merge commit; squash and rebase merges go through normal review, with a message saying so) or of another repository. Reads the source timeline with `records_ref_file.sh N progress --into <mktemp -d>` in the new worktree: `origin/<ref>` is recorded as `**Read-from**` (ref and commit from the marker); exit 3, 4 or 1 stops with its message and writes nothing (no backport without the reviewed timeline). Creates the worktree (step 11), picks `git rev-list --reverse --no-merges <merge>^1..<merge>^2` with `git cherry-pick -x --no-commit`, drops `.agent/work-plans/issue-N/` from each pick, skips records-only commits. A conflict aborts the pick and writes a `## Backport` entry with **Status**: failed naming the commit; nothing is resolved by the script. On success writes the `## Backport` entry, pushes, opens the pull request into `<base>` with `gh_create_pr.sh` ("Part of #N", a `## Decision summary` naming the source PR, the picks and CI as the check). `--no-push` for tests.
13. **`## Backport` entry (ADR-0013 addendum)** — `**Source-PR**`, `**Source-Commits**` (non-records SHAs with patch-ids), `**Backport-Commits**`, `**Base**`, `**Read-from**`. Added to `CANONICAL_TYPES`, check-exit's table (`--skill backport`) and `next`'s row table.
14. **Merge gate** (`merge_pr.sh` condition (a), ~1164) — reads the backport folder (step 9) and accepts a `## Backport` entry in place of a Local/Integrated Review only when all hold: the source pull request was merged by `--merge`; `git patch-id --stable` of each pull-request commit over non-records paths matches the source's non-records commits one to one, in order (bookkeeping commits per `_bookkeeping.sh` aside; an extra, missing or different commit refuses; the `-x` trailer proves nothing); CI ran and passed (refused on `no-ci`, ~2340, and under `ci_wait=never`, saying a repository with no CI, the workspace included, needs a normal review). A refusal reaches the existing `checkpoint:merge-refused` row; the owner may then send it to `review-code`, whose entries land in the backport folder and satisfy condition (a) the normal way. Condition (b) unchanged.
15. **Routing `next` through the fallback** — `next` keeps "no `gh` call inside `next`, ever" (its header): the fetch and the GitHub ask happen before it, in run-issue, and `next` gets the result as a file.
    - run-issue, when the branch's own `progress.md` is absent, runs `records_ref_file.sh N progress --into <mktemp -d>` first: exit 3 → `next` as today (row 4, `review-issue`); exit 4 → stop and tell the owner, never `review-issue`; exit 1 → stop with its message; `origin/<ref>` → `next --read-from <copy>`.
    - `next --read-from <copy>` on a branch with no records of its own answers `action=backport` with `read_from=origin/<ref>`: the issue has merged work on another branch and this one has none of its records; the host asks the owner which merged pull request goes to which base and runs `backport.sh`. Nothing is written on that branch. `--read-from` is refused (exit 2) when the branch has its own `progress.md`, or the path is not a copy marked for this issue and repository (step 16).
    - On a backport branch (its folder holds `## Backport`): complete with `--pr open` → `checkpoint:merge` (reason: a backport; CI is its check and the gate waits for it); `--pr none|draft` → `publish`; failed → `checkpoint:phase-failed phase=backport` (row 3's mapping); after the merge checkpoint, `merge`; `--pr merged` → `done`. Never `review-issue` or `plan`.
    - Tests run `next` on fixtures (replacing the grep at `test_records_ref_fallback.sh` ~400, part 1's deferral): a no-folder fixture without `--read-from` answers `review-issue` with a logging `gh` stub first on PATH and origin set to a missing path, asserting the stub log is empty and no fetch ran; with `--read-from` it answers `backport`; with its own file, or a copy of another issue or repository, exit 2; each backport-branch row above.
16. **Part 1's other deferrals** —
    - *The marker names the repository*: `issue=<N> repo=<owner/repo|none> ref=origin/<ref> commit=<sha>` (`none` when `issue_repo.sh` gave exit 4). Read from a package worktree, the copy is accepted only when the manifest header's repository equals the marker's (case ignored); `none` or no `repo=` is refused there. `next --read-from` applies the same check against the issue's repository. Tests: same issue number of another repository refused, matching repository accepted, an old-form marker refused.
    - *A definite answer for NOT_FOUND*: `gh api graphql` exits 1 on a GraphQL error but prints the body (checked 2026-12-09: issue 999999 and PR number 744 give `repository.issue: null` with one `NOT_FOUND` error at path `["repository","issue"]`; a missing repository gives `repository: null`, `NOT_FOUND` at `["repository"]`). The query adds `nameWithOwner`; when it equals the repository and every error is that issue-level `NOT_FOUND`, exit 3 ("GitHub has no issue N in <repo>, so no merged pull request closes it"). Repository-level `NOT_FOUND` (the same answer as no access), any other error, empty or non-JSON output stay exit 4. An empty `nodes` list is already exit 3. Tests with a stub `gh` printing each body and exiting 1.
    - *The SSH-alias origin refusal stays*: part 2 needs no change for its own logic; `backport.sh` stops on it with part 1's message (origin and repository named). See the open question.
17. **Acceptance test (part 2)** — new `test_backport.sh` (`chmod +x`): a fixture repository with `rolling` carrying a merged issue (records, mixed and code commits, merged with `--merge`) and `jazzy` with no records folder, as a single-repository checkout and as a package worktree (the marine_control#13 shape; no project named in script text). Covers: picks exclude the records folder; the `## Backport` entry, the owner's merge `## Checkpoint` and any merge record land in `issue-N/backport-jazzy/progress.md`, and no `issue-N/progress.md` appears on the backport branch after the full route (backport, checkpoint, merge); worktree lookup with both worktrees open; the `next` routes of step 15; the gate accepts a patch-equal backport with green CI and refuses a different diff under the same trailer, an extra commit, a missing source PR, red CI, no CI, `ci_wait=never` and a squash-merged source; `--force-unreviewed` unchanged; merging rolling into jazzy afterwards has no add/add conflict; a second backport of the same issue to another base does not collide.
18. **Part 2 docs** — `docs/design.md#review-loop-and-timeline` (records folder per backport branch; run-issue reads the fallback before `next`) and `#merge-gate` (ADR-0017); the ADR-0013 addendum; `run-issue/SKILL.md` step 13, its start step (fallback before `next`) and token table (`backport`); `script_reference.md`; `worktree_create.sh` header; design change-log entry; tick the roadmap line.

## Files to Change (part 2)

| File | Change |
|------|--------|
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_dir` per backport branch, `records_issue_dir`; marker `repo=`; guard checks it; NOT_FOUND exit 3 |
| `.agent/scripts/backport.sh` (new) | the backport operation |
| `.agent/scripts/worktree_create.sh`, `worktree_enter.sh`, `worktree_remove.sh`, `_worktree_helpers.sh` | `--backport <base>`; reserved branch form; manifest `backport=` and `issue_checkout_of` |
| `.agent/scripts/dispatch_phase.sh` | `--read-from`, `--backport`; backport rows; `backport` check-exit type |
| `.agent/scripts/merge_pr.sh` | `_gate_rel` from `records_dir`; backport acceptance in condition (a) |
| `.agent/scripts/review_progress.sh`, `progress_read.py`, `cross_model_review.sh`, `_bookkeeping.sh` (if the test shows it) | backport folder path accepted; `Backport` type; override via `records_dir` |
| `.agent/scripts/tests/test_backport.sh` (new), `test_records_ref_fallback.sh`, `test_dispatch_phase.sh`, `test_merge_pr_gate.sh`, `test_worktree_create.sh`, `test_worktree_remove.sh`, `test_resolve_work_plans_dir.sh` | step 17, the fixture `next` runs, marker and NOT_FOUND tests |
| `docs/decisions/0013-progress-md-entry-type-vocabulary.md`, `docs/design.md`, `.claude/skills/run-issue/SKILL.md`, `.agent/knowledge/script_reference.md`, `docs/roadmap.md` | step 18 |

## Prior Art

`records_root`/`records_dir`/`records_file` (#393) are the one place the lookup changes; step 8 adds the backport folder there, so writers need no change of their own. Part 1's `records_ref_file` is the only reader of another ref. `_bookkeeping.sh` defines which later changes a review survives; the gate reuses it. The commit match is per-pick `git patch-id --stable` over non-records paths; a `cherry-pick -x` trailer only points at the source and survives a hand-resolved conflict. `next`'s rule of no `gh` call is kept by having run-issue do the lookup. Rejected: a separate `backport-<base>.md` (every writer would need it), a copy of `progress.md` on the backport branch (divergence and add/add), writing to the source branch (a push to a branch the backport does not own), moving records off code branches (#727, shelved), a `gh` call inside `next`.

## Serves

Quality of the work and Trust, control and information (a fix reaches every branch that needs it, with a check and a recorded merge), under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`.

## Design Picture

Yes. `docs/design.md#review-loop-and-timeline` (a backport branch's records folder; run-issue reads the merged timeline before `next`; a short backport kind of work) and `docs/design.md#merge-gate` (what the gate reads for a backport), in part 2's pull request (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design sections and the ADR-0013 addendum change with part 2 |
| Ask about what matters, and show how much | Folder layout and the reserved branch form are host decisions listed for the owner's veto; the SSH-alias limit is put to him |
| Enforce what matters, as simply as possible | One change in `records_dir` moves every writer; the gate accepts a backport only on a one-to-one patch-id match plus CI that ran |
| Only what's needed | One folder rule, one entry type, one `next` input; no general cross-branch records |
| Test what breaks | `next` is run on fixtures, not grepped; the acceptance test asserts no `issue-N/progress.md` on the backport branch |
| Use the main tool fully; keep the work tool-neutral | The merged-PR base comes from `gh` with the repository named; off GitHub the lookup ends at the default branch with exit 3 |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | Addendum for `## Backport`; `progress_read.py`, check-exit and `next` tables |
| 0017 | Yes | Design sections above |
| 0002 | Yes | The backport runs in its own worktree on the pinned base |
| 0010 | Yes | Git refs and `gh`, not git-bug |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `records_dir` | every writer and reader (step 9 table), suites naming them | Yes (steps 8, 9) |
| `next` rows and inputs | `test_dispatch_phase.sh`, run-issue start step and token table | Yes (steps 15, 18) |
| Merge gate | `test_merge_pr_gate.sh`, design `#merge-gate` | Yes (steps 14, 18) |
| Worktree naming | create, enter, remove and their suites | Yes (step 11) |
| Marker format | the guard, `next --read-from`, part 1's tests | Yes (step 16) |
| New entry type | ADR-0013 addendum, `progress_read.py` | Yes (step 13) |

## Open Questions

- For the owner's veto: the backport's records in `issue-N/backport-<base>/progress.md` (replacing `backport-<base>.md`); `feature/issue-N-backport-<base>` reserved for backports; squash- or rebase-merged sources refused (normal review).
- For the owner: does any distro-branch project's checkout reach GitHub through an SSH host alias (`git@<alias>:owner/repo.git`)? In a package worktree part 1 refuses that origin, so `backport.sh` would stop there; if yes, accepting an alias whose path names the manifest's repository becomes part of part 2.
- The workspace runs no CI on pull requests, so a workspace backport is always refused by the gate and takes a normal review; projects with CI get the short route.

## Estimated Scope

Part 1 delivered (PR 744). Part 2 is one pull request (steps 8-18); if it grows past review size, steps 8-10 and 16 (records folder, writers, marker, NOT_FOUND) can go first as their own part.
