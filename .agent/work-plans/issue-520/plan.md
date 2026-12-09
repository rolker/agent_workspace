# Plan: Backport to a second branch (records lookup fallback and a backport kind of work)

## Issue

https://github.com/rolker/agent_workspace/issues/520

## Context

A fix merged on one branch (for example `rolling`) that must also reach a second branch (`jazzy`) of the same repository leaves the review loop: the second branch has no `.agent/work-plans/issue-N/`, so `records_file` points at a missing file, `dispatch_phase.sh next` row 4 answers `review-issue`, and the merge gate finds no review. The owner shelved moving records off code branches (#727) and asked for this fix alone (direction comment and restart checkpoint of 2026-12-09). His roadmap line (PR 716, Path 2): a backport is a short kind of work of its own, CI is its check, and the owner's merge is recorded. So a cherry-pick of already-reviewed commits gets no second code review.

Decided by the host, open to the owner's veto:

- The backport's entries are written only on the backport branch, in a file named per base, `.agent/work-plans/issue-N/backport-<base>.md` (for example `backport-jazzy.md`), not in a `progress.md`. Reason: two branches that each add `.agent/work-plans/issue-N/progress.md` with different contents always conflict add/add when one later merges into the other (rolling into jazzy); a per-base name cannot collide with the source branch's `progress.md`, nor with a second backport of the same issue to another base. This replaces the earlier wording "a progress.md of backport entries only". The merged timeline is read from the ref as context (review option 1; option 2 needs a push to a branch the backport does not own, option 3 is the divergent copy).
- Delivery in two parts on this one timeline (run-issue step 13). Part 1 is the first pull request ("Part of #520"); part 2 follows.
- A backport needs CI plus the owner's merge. The gate accepts a backport entry in place of a code review only when every pick is patch-equal to a non-records commit of the source pull request and CI actually ran and passed (step 11).

## Approach

Part 1: read-only records lookup from a ref (first pull request). Part 1 adds no default read and changes no routing; it is available to callers that ask for it, and has no caller in the loop until part 2.

1. **`records_ref_file <N> progress [<dir>]` in `_resolve_work_plans_dir.sh`** — used only by callers that opt in (step 4). When the checkout has the file it prints that path and exits 0 (nothing fetched). Otherwise `wt_bounded_git fetch origin` (a stale `origin/<ref>` is never read), then looks for the file at `origin/<default branch>`, then at the base of issue N's merged pull request. Merged-PR selection: `gh pr list --state merged --search "<N>"` is only a candidate list; each candidate is confirmed by `closingIssuesReferences` containing N (not the search text), and when several merged PRs close N the newest by `mergedAt` wins, its `baseRefName` is the ref (the local default-branch check runs first; `gh` only when the default branch lacks the file).
2. **Three distinct outcomes** — found: prints `<ref>` and the copy path, exit 0. Not on any ref: exit 3, message naming the refs tried; this is a normal outcome (a new issue's first lookup, `next` row 4's case), reported, not an error. Origin unreachable (fetch fails or times out): exit 4 naming the remote. The caller decides: a routing caller treats 3 as "no records, as today" and 4 as a stop; it never degrades 4 to "no entries" (which routes to `review-issue`).
3. **The copy** — `mktemp -d` under `${TMPDIR:-/tmp}` (a script cannot know a session scratchpad), materialised at `<tmp>/.agent/work-plans/issue-N/progress.md` via `git show <ref>:<path>`, mode 0444, so the path shape keeps `review_progress.sh sources` (the "unverifiable" branch near line 507) and path-derived issue checks working. The function prints paths and cleans nothing: the calling script owns the `mktemp -d` root it passes in (`--into <dir>`; the caller creates it and removes it in its own EXIT trap); without `--into` the function refuses. A test asserts the caller's trap removes it.
4. **Opt-in interface, no default read** — the three `records_file` calls in `dispatch_phase.sh` (lines ~554 handoff, ~705 check-exit, ~980 `next`) are NOT changed. Callers that opt in: `review_progress.sh round --from-ref` (reads the copy, prints `read from <ref> (not this branch)` once), and a new `records_ref_file.sh` thin wrapper that prints `<ref>` and the copy path so a caller can pass `next --progress <copy>` and `progress_read.py --progress <copy>`. The merge gate does not use it in part 1.
5. **Write guard unchanged** — `records_path --write` and `issue_checkout_guard` (`progress_append.sh` goes through `records_path --write`, line ~101) keep refusing the copy since it is in no issue checkout; tested explicitly.
6. **Tests (part 1)** — `test_resolve_work_plans_dir.sh` and new `test_records_ref_fallback.sh` (`chmod +x`), fixture repos with a bare origin: found on default branch; found only via merged-PR base (stub `gh` on PATH); two merged PRs closing N with different bases, newest wins; a search hit not confirmed by `closingIssuesReferences` is ignored; stale `origin/<ref>` refreshed by the fetch; origin unreachable gives exit 4; neither ref has it gives exit 3 (and `next` on a no-folder issue is unchanged, still row 4, with no fetch and no `gh` call); write guard refuses the copy; path shape accepted by `review_progress.sh sources`; no git-bug needed (ADR-0010). Run the suites naming `records_file`: `test_dispatch_phase.sh`, `test_records_write_gate.sh`, `test_merge_pr_gate.sh`, `test_review_progress*`.
7. **Part 1 docs** — `docs/design.md#review-loop-and-timeline` (a timeline can be read from a ref other than the branch; read-only; opt-in; fails loudly; described as available, not as routing), `script_reference.md`, run-issue step 13 note, `docs/roadmap.md` line for #520 left open.

Part 2: the backport operation (second pull request)

8. **`backport.sh --issue N --pr <source PR> --base <branch>`** — branch `feature/issue-N-backport-<base>` (matches the `feature/ISSUE-<N>-<description>` convention, so it never collides with `feature/issue-N`, which may still exist as the source branch). Worktree: `worktree_create.sh --issue N --type workspace --branch feature/issue-N-backport-<base>` plus a start point from `origin/<base>` (the workspace path has `--base` only with `--layer` today; step extends `worktree_create.sh` with `--base` for a named `--branch`, refused with `--parent-issue`, tested). `worktree_create.sh`'s lookup of an issue worktree by issue number gains the branch: `next` and `merge_pr.sh` find the worktree by issue AND branch (the PR's head branch), so the source and the backport worktrees of one issue resolve separately; tests for both. The source pull request must be merged by `--merge` (merge commit with two parents); a squash- or rebase-merged source is refused in part 2 with a message saying so (hand merges bypassing `merge_pr.sh`, like PR 716's, therefore go through normal review). Picks: the source PR's merged commits in order (`git rev-list --reverse --no-merges <merge>^1..<merge>^2`), and every pick EXCLUDES `.agent/work-plans/issue-N/`: records-only commits are skipped, mixed commits are picked with records paths stripped (`git cherry-pick -x --no-commit`, `git restore --staged --worktree -- .agent/work-plans/issue-N` , commit). A conflict stops and reports; never resolved silently. Opens the PR into the base with `gh_create_pr.sh` ("Part of #N") and writes the `## Backport` entry.
9. **`## Backport` entry (ADR-0013 addendum)** — fields: `**Source-PR**`, `**Source-Commits**` (the non-records merged SHAs with their patch-ids), `**Backport-Commits**` (the picks), `**Base**`, `**Read-from**`. Stored in `backport-<base>.md` in the issue folder on the backport branch; `progress_read.py` reads that name (a `--file` form), as do `next` and the gate. The fallback trigger is therefore "the folder exists on the backport branch with a `backport-<base>.md` while `progress.md` does not"; `Backport` is added to `CANONICAL_TYPES`, the row table in `dispatch_phase.sh` and the ADR-0013 addendum.
10. **Route in `dispatch_phase.sh next`** — a row before row 4/3a: when the branch's records folder holds `backport-<base>.md` and its newest entry is `## Backport` whose picks verify (step 11's match), answer `action=backport-ci` while the PR is open and CI is not green, then `action=checkpoint:merge`; never `review-issue` or `plan`. A backport whose picks do NOT match (a changed diff, an extra commit, a hand-resolved conflict) is not on this route: it takes the normal review route (`review-code` first), and the entry is ignored by the gate. Bounded rounds unchanged.
11. **Merge gate (`merge_pr.sh`, condition (a), around line 1164)** — accepts a `## Backport` entry in place of a Local/Integrated Review only when ALL hold: the source PR is merged by `--merge` (squash/rebase refused); the gate computes `git patch-id --stable` of each PR commit over non-records paths and requires a one-to-one match, in order, with the patch-ids of the source PR's non-records commits (records-only commits do not count; extra commits beyond `_bookkeeping.sh`'s bookkeeping, or a missing or different one, refuse; the `-x` trailer alone proves nothing); and CI actually ran and passed: the gate refuses when the CI wait reports `no-ci` (line ~2340, "no CI configured") or under `ci_wait=never`, naming the reason and saying a repository with no CI needs a normal review. Anything else keeps the refusal. Condition (b) unchanged. The owner's merge is recorded by the existing `## Merge` entry.
12. **Acceptance test (part 2)** — new `test_backport.sh` (`chmod +x`): fixture repo with a `rolling` branch carrying a merged issue (records commits, mixed commits, code commits, merged with `--merge`) and a `jazzy` branch with no records folder (the shape of the marine_control#13 case; mechanism and script text name no project). Covers: the picks exclude the records folder and the entry lands in `backport-jazzy.md`; branch name and worktree lookup by issue and branch; `next` routes to `backport-ci` not `review-issue`; the gate accepts on a patch-equal match plus green CI, and refuses with a different diff under the same trailer, an extra commit, a missing source PR, red CI, no CI, `ci_wait=never`, and a squash-merged source; a non-matching backport routes to `review-code`; `--force-unreviewed` unchanged; merging rolling into jazzy afterwards has no add/add conflict (settled by design now, asserted by the test); a second backport of the same issue to another base does not collide.
13. **Part 2 docs** — `docs/design.md#review-loop-and-timeline` and `#merge-gate` (ADR-0017), the ADR-0013 addendum, `run-issue/SKILL.md` step 13 and its action-token table, `script_reference.md`, `worktree_create.sh` header, change-log entry, tick the roadmap line when both parts have landed.

## Files to Change

| File | Change | Part |
|------|--------|------|
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_ref_file`: fetch, find ref, materialise read-only copy, loud failures | 1 |
| `.agent/scripts/records_ref_file.sh` (new), `review_progress.sh` | opt-in read paths (`round --from-ref`) name the ref; `dispatch_phase.sh` records_file calls unchanged | 1 |
| `.agent/scripts/tests/test_resolve_work_plans_dir.sh`, `test_records_ref_fallback.sh` (new) | fallback and guard tests | 1 |
| `docs/design.md`, `.agent/knowledge/script_reference.md` | review loop section; script entry | 1 |
| `.agent/scripts/backport.sh` (new), `worktree_create.sh` | cherry-pick excluding records, PR, entry; `--base` with `--branch`; worktree lookup by issue and branch | 2 |
| `.agent/scripts/progress_read.py`, `dispatch_phase.sh` | `Backport` type, new route | 2 |
| `.agent/scripts/merge_pr.sh` | gate accepts a patch-id-matched backport entry with CI that ran; worktree lookup by branch | 2 |
| `.agent/scripts/tests/test_backport.sh`, `test_dispatch_phase.sh`, `test_merge_pr_gate.sh` | acceptance and gate tests | 2 |
| `docs/decisions/0013-progress-md-entry-type-vocabulary.md` | addendum for `## Backport` | 2 |
| `docs/design.md` (#review-loop-and-timeline, #merge-gate), `.claude/skills/run-issue/SKILL.md`, `docs/roadmap.md` | text and token table; tick line | 2 |

## Prior Art

`records_root`/`records_file` (#393) is the one place the lookup changes. `_bookkeeping.sh` already defines which later changes a review survives; the backport gate reuses it. `git cherry-pick -x` trailers and `git cherry` give the commit match with no new bookkeeping. Rejected: a copy of `progress.md` on the backport branch (divergence), writing to the source branch (a push to a branch the backport does not own), moving records off code branches (#727, shelved).

## Serves

Quality of the work and Trust, control and information (a fix reaches every branch that needs it, with a check and a recorded merge), under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`.

## Design Picture

Yes. `docs/design.md#review-loop-and-timeline` (a timeline can be read from a ref; a short backport kind of work) and `docs/design.md#merge-gate` (what the gate reads for a backport), in the part that lands the behaviour (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design sections updated with each part |
| Ask about what matters | Entry location and entry type listed as decided-by-host for the owner's veto |
| A safeguard has to earn its cost | The gate's refusal stays for code; a backport earns acceptance only by a one-to-one commit match plus CI |
| Only what's needed | One read-only fallback and one entry type; no general cross-branch records |
| Enforcement over documentation | Route and gate are code with suite tests |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | Addendum for `## Backport`; `progress_read.py` and `next` tables |
| 0017 | Yes | Design sections above |
| 0002 | Yes | Backport runs in its own worktree on the pinned base |
| 0010 | Yes | Fallback uses git refs and `gh`, not git-bug |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `records_file` readers | suites naming it | Yes (step 6) |
| `next` rows | `test_dispatch_phase.sh`, run-issue token table | Yes (steps 10, 13) |
| Merge gate | `test_merge_pr_gate.sh`, design `#merge-gate` | Yes (steps 11, 13) |
| New entry type | ADR-0013 addendum, `progress_read.py` | Yes (step 9) |

## Open Questions

- For the owner's veto: backport entries in `backport-<base>.md`, not a `progress.md` (add/add reason above); a squash- or rebase-merged source refused in part 2 (goes through normal review).
- No question blocks part 1.

## Estimated Scope

Two pull requests on this timeline: part 1 (steps 1-7), then part 2 (steps 8-13).
