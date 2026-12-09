# Plan: Backport to a second branch (records lookup fallback and a backport kind of work)

## Issue

https://github.com/rolker/agent_workspace/issues/520

## Context

A fix merged on one branch (for example `rolling`) that must also reach a second branch (`jazzy`) of the same repository leaves the review loop: the second branch has no `.agent/work-plans/issue-N/`, so `records_file` points at a missing file, `dispatch_phase.sh next` row 4 answers `review-issue`, and the merge gate finds no review. The owner shelved moving records off code branches (#727) and asked for this fix alone (direction comment and restart checkpoint of 2026-12-09). His roadmap line (PR 716, Path 2): a backport is a short kind of work of its own, CI is its check, and the owner's merge is recorded. So a cherry-pick of already-reviewed commits gets no second code review.

Decided by the host, open to the owner's veto:

- The backport's entries are written only on the backport branch, in a `progress.md` that holds only backport entries. The merged timeline is read from the ref as context (review option 1; options 2 and 3 rejected: option 2 needs a push to a branch the backport does not own, option 3 is the divergent copy).
- Delivery in two parts on this one timeline (run-issue step 13). Part 1 is the first pull request ("Part of #520"); part 2 follows.
- A backport needs CI plus the owner's merge; the gate accepts a backport entry in place of a code review only when the commits match the source pull request's merged commits.

## Approach

Part 1: read-only records fallback (first pull request)

1. **Fallback finder in `_resolve_work_plans_dir.sh`** — new `records_ref_file <N> progress [<dir>]`: when the current checkout has no `.agent/work-plans/issue-N/progress.md`, fetch origin (`wt_bounded_git fetch`, so a stale `origin/<ref>` is never read), then look for the file at `origin/<default branch>` first, then at the base branch of issue N's merged pull request (`gh pr list --state merged --search`, closed-by or `Closes #N`; local first, `gh` only when the default branch lacks it). Print `<ref>` and the materialised read-only copy (`git show <ref>:<path>` into a `mktemp` file under the session scratchpad, mode 0444, removed by the caller's trap). Output names the ref, so every reader can say where it read from.
2. **Fail loudly** — an unreachable origin (fetch fails or times out) returns a distinct non-zero code and a message naming the remote; "neither ref has the folder" returns another code and says which refs were tried. Neither ever degrades to "no entries" (which routes to `review-issue`).
3. **Write guard unchanged** — `records_path --write` and `issue_checkout_guard` keep refusing the materialised copy (it is in no issue checkout); tested explicitly. `progress_append.sh` never calls the fallback.
4. **Readers opt in** — only read paths take the fallback: `dispatch_phase.sh next` (line ~980 `records_file`), `review_progress.sh round/sources/findings`, `progress_read.py` callers via `--progress <copy>`. Each prints `read from <ref> (not this branch)` once. The merge gate does not use it in part 1.
5. **No route change yet** — in part 1 a found merged timeline still gives `next` row 3a/`checkpoint:plan`; to avoid a wrong start, `next` prints `reason=timeline read from <ref>; backport route not yet available` and exits with the existing non-action code `3`? (Decision at implementation: `next` returns the fallback read only to `--debug`/`records` queries in part 1 and keeps its old answer otherwise, so part 1 changes no run-issue behaviour.)
6. **Tests (part 1)** — `test_resolve_work_plans_dir.sh` and a new `test_records_ref_fallback.sh` (`chmod +x`), fixture repos with a bare origin: found on default branch; found only via merged-PR base (stub `gh` on PATH); stale `origin/<ref>` refreshed by the fetch; origin unreachable fails with the loud code; neither ref has it; write guard refuses the copy; no git-bug needed (ADR-0010). Run the suites that name `records_file`: `test_dispatch_phase.sh`, `test_records_write_gate.sh`, `test_merge_pr_gate.sh`, `test_review_progress*`.
7. **Part 1 docs** — `docs/design.md#review-loop-and-timeline` (a timeline can be read from a ref other than the branch; read-only; fails loudly), `script_reference.md`, run-issue step 13 note, `docs/roadmap.md` line for #520 left open.

Part 2: the backport operation (second pull request)

8. **`backport.sh`** — `backport.sh --issue N --pr <source PR> --base <branch>` : creates a worktree on the pinned base (check `worktree_create.sh`'s pinned-base option covers a workspace-side backport; extend if not), `git cherry-pick -x` of the source pull request's merged commits (from `gh pr view --json commits` / merge commit, in order), opens a PR into the base with `gh_create_pr.sh` and "Part of #N", and writes the `## Backport` entry. Stops on a conflict and reports it; never resolves silently.
9. **`## Backport` entry (ADR-0013 addendum)** — fields: `**Source-PR**`, `**Source-Commits**` (merged SHAs), `**Backport-Commits**` (the `-x` picks), `**Base**`, `**Read-from**` (the ref of the merged timeline). Add to `CANONICAL_TYPES`/type tables in `progress_read.py`, the row table in `dispatch_phase.sh`, the addendum in `docs/decisions/0013-…md`. The file is the branch's own `progress.md` holding only backport entries; the merged timeline is read via part 1's fallback as context.
10. **Route in `dispatch_phase.sh next`** — a row before row 4/3a: when the newest entry is `## Backport` (or the branch has no records but the fallback finds a merged timeline and the branch carries `-x` cherry-picks), answer `action=backport-ci` while the PR is open and CI is not green, then `action=checkpoint:merge`; never `review-issue` or `plan`. Bounded rounds unchanged.
11. **Merge gate (`merge_pr.sh` around line 1164)** — condition (a) accepts a `## Backport` entry in place of a Local/Integrated Review only when: the entry's source PR is merged, `git cherry` / the `(cherry picked from commit …)` trailers of the PR's commits equal the source PR's merged commits one to one (no extra commits beyond bookkeeping per `_bookkeeping.sh`), and CI is green by the existing CI wait. Anything else keeps the refusal. Condition (b) (Decision summary) unchanged. The owner's merge is recorded by the existing `## Merge` entry.
12. **Add/add conflict check** — acceptance test merges the source branch into the backport branch in the fixture and records whether `progress.md` conflicts add/add. If it does, backport entries move to a non-colliding name (`progress.backport.md`, read by `progress_read.py` and the gate) and the design text says so.
13. **Acceptance test (part 2)** — new `test_backport.sh` (`chmod +x`): fixture repo with a `rolling` branch carrying a merged issue with reviewed commits and a `jazzy` branch with no records folder (the shape of the marine_control#13 case; mechanism and script text name no project). Covers: cherry-pick -x and entry; `next` routes to the backport route, not `review-issue`; gate accepts when commits match, refuses with a different or extra commit, with a missing source PR, with red CI; `--force-unreviewed` unchanged; the later merge of rolling into jazzy.
14. **Part 2 docs** — `docs/design.md#review-loop-and-timeline` and `#merge-gate` (ADR-0017), the ADR-0013 addendum, `run-issue/SKILL.md` step 13 and its action-token table, `script_reference.md`, change-log entry, tick the roadmap line when both parts have landed.

## Files to Change

| File | Change | Part |
|------|--------|------|
| `.agent/scripts/_resolve_work_plans_dir.sh` | `records_ref_file`: fetch, find ref, materialise read-only copy, loud failures | 1 |
| `.agent/scripts/dispatch_phase.sh`, `review_progress.sh` | read paths use the fallback and name the ref | 1 |
| `.agent/scripts/tests/test_resolve_work_plans_dir.sh`, `test_records_ref_fallback.sh` (new) | fallback and guard tests | 1 |
| `docs/design.md`, `.agent/knowledge/script_reference.md` | review loop section; script entry | 1 |
| `.agent/scripts/backport.sh` (new), `worktree_create.sh` if needed | cherry-pick, PR, entry | 2 |
| `.agent/scripts/progress_read.py`, `dispatch_phase.sh` | `Backport` type, new route | 2 |
| `.agent/scripts/merge_pr.sh` | gate accepts matching backport entry | 2 |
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
| `next` rows | `test_dispatch_phase.sh`, run-issue token table | Yes (steps 10, 14) |
| Merge gate | `test_merge_pr_gate.sh`, design `#merge-gate` | Yes (steps 11, 14) |
| New entry type | ADR-0013 addendum, `progress_read.py` | Yes (step 9) |

## Open Questions

- Step 5: how much of `next` changes in part 1 (decided at implementation: nothing visible, so part 1 changes no run-issue behaviour).
- Step 12: whether the add/add conflict needs the distinct file name; settled by the fixture test, not by guess.
- No question blocks part 1.

## Estimated Scope

Two pull requests on this timeline: part 1 (steps 1-7), then part 2 (steps 8-14).
