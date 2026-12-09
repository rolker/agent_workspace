---
issue: 520
---

# Issue #520

## Merge (unreviewed)
**Status**: complete
**When**: 2026-12-08 09:15 -05:00
**By**: merge_pr.sh (Claude Code Agent)

**PR**: #716 at `be16849`
**Mode**: enforce, --force-unreviewed
**Scope**: workspace
**Conditions**: no progress.md for issue #520 in an open worktree (looked for /home/roland/agent_workspace/worktrees/workspace/issue-workspace-520);no "## Decision summary" heading in the PR body or a PR comment

## Checkpoint
**Status**: complete
**When**: 2026-12-09 13:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner merged PR #716 (the roadmap line "A backport is a short kind of work of its own") by hand on 2026-12-08, with --force-unreviewed. Recorded on his answer of 2026-12-09: "Record + restart (Recommended)", to the question whether to record that merge as his and restart the loop at issue review.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 13:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: restart

"shelve it and open the backport fix issue" / "start working on 520 while we wait" (owner, 2026-12-09). Then, to the question how to proceed: "Record + restart (Recommended)".

## Issue Review
**Status**: complete
**When**: 2026-12-09 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #520

### Scope Assessment

**Well-scoped?** Not yet as one pull request. The issue's "Wanted" is two pieces: (a) the records lookup falls back to a ref when the issue's folder is not on the current branch, and (b) a backport as its own short operation with its own records. They can ship in order (a, then b), each as its own pull request on one timeline (run-issue step 13). The plan should say so.
**Right repo?** Yes. The routing and gate scripts (`dispatch_phase.sh`, `merge_pr.sh`, `_resolve_work_plans_dir.sh`), `run-issue` and ADR-0013 are all workspace infrastructure. The mechanism text names no project (owner's rule); marine_control#13 is the test case only.
**Serves**: Quality of the work (a fix reaches every branch that needs it with a check and a recorded merge); Trust, control and information (the owner's merge is recorded); Easy to use (a distro-branch project does not leave the loop for each fix) — `docs/design.md#review-loop-and-timeline`, `docs/design.md#merge-gate`.
**Design picture?** Changes `docs/design.md#review-loop-and-timeline` (a timeline can be read from a ref other than the current branch; a new short kind of work) and `docs/design.md#merge-gate` (what the gate reads for a backport pull request). The owner's decision on the roadmap line (PR 716) covers the "CI plus owner's merge, no second review" point; it does not cover where the entries live or the new entry type, so those go to him (see the Action below).
**Dependencies**: Records lookup #393 (done: `records_root`/`records_dir`/`records_file` are the one place to change). #727 shelved, so no dependency on it. `docs/roadmap.md` line `gh-issue 520 closed` waits on this issue.

What the source shows (checked in this worktree):
- `records_root` answers only `git rev-parse --show-toplevel`; `records_path` and `records_file` then hand a file path to every reader (`progress_read.py`, `review_progress.sh round`, the gate). A ref fallback therefore cannot just return another path: it has to materialise `git show <ref>:.agent/work-plans/issue-N/progress.md` into a read-only scratch copy (or the readers take stdin), and the write guard (`records_path --write`, `issue_checkout_guard`) must keep refusing writes to it.
- `dispatch_phase.sh next` row 4 answers `review-issue` when the file is absent. Even with the fallback, a found merge entry gives row 3a (`checkpoint:plan`), the start of a full second round. The backport needs its own route (a short plan-less path), or the first fallback read gives the wrong next step.
- "The ref that has it" is not fixed: origin's default branch holds the timeline only if part 1 merged there; "the branch the earlier part merged into" needs `gh pr list --state merged` (network) or a recorded base. The read needs a fetch first, a stale `origin/<ref>` is a stale timeline, and an unreachable origin must fail loudly, not fall back to "no entries" (a silent route to `review-issue`).

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Action needed | The change alters how the parts fit (timeline read from another ref, a backport kind of work, the gate's read for a backport pull request). Update `docs/design.md#review-loop-and-timeline` and `#merge-gate` in the same change (ADR-0017), and bring the open question to the owner: where the backport's entries are written (see Recommendations). |
| Ask about what matters, and show how much | Action needed | The open point (where entries live) is a design choice with a trade-off the owner should see: (1) entries only on the backport branch, in their own file, with the merged timeline read-only from the ref; (2) entries only on the branch that holds the timeline, which needs a push to a branch the backport does not own; (3) a copy of `progress.md` on the backport branch (the divergence the issue names). The plan should recommend (1) and ask. |
| Workspace improves itself | OK | The trial's failure report is the evidence; the test case is real. |
| A safeguard has to earn its cost | Watch | The gate's "no review to read" refusal is right for code; the backport path should replace it with its own reading (CI result plus the recorded source PR and commits), not weaken it for everything. A backport entry that names the source pull request and verifies the cherry-picks match its merged commits (`git cherry-pick -x` trailers) earns it. |
| Only what's needed | Watch | Do not generalise to arbitrary cross-branch records; one read-only fallback plus one short entry type is enough. |
| Enforcement over documentation | Watch | The route and the gate acceptance should be code in `dispatch_phase.sh`/`merge_pr.sh` with suite tests, not skill prose only. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0013 progress.md entry-type vocabulary | Yes | A backport entry type (and the checkpoint/merge entries it uses) is a vocabulary change: an addendum per ADR-0008 style, plus `progress_read.py`'s type table and `dispatch_phase.sh`'s row table. |
| 0017 design document is the current picture | Yes | Design sections above change in the same change. |
| 0002 worktree isolation | Yes | The backport runs in its own worktree of the issue's checkout on the target base; `worktree_create.sh` already takes a pinned base for package issues (check it covers a workspace-side backport). |
| 0010 git-bug is optional | Watch | The fallback read must not need git-bug; it reads git refs and `gh`. |
| 0011 / 0012 adapter contracts | Watch | Only if a project adapter owns the branch layout; a distro-branch project is a repo-level fact, not an adapter one. |

### Consequences

- Tests: `test_dispatch_phase.sh` (new row or route), the records-lookup suite (fallback read, write refusal, stale or unreachable origin), `merge_pr.sh` gate tests for a backport pull request.
- `run-issue` step 13 and its action-token table, the `docs/roadmap.md` line for #520, `.agent/knowledge/script_reference.md`, and the design change-log entry.
- The lookup change touches every reader of `records_file`; run the suites that name it.

### Recommendations

- Split the delivery on one timeline: part 1, the read-only records fallback with its tests (fails loudly when origin does not answer, fetches before reading, never writes); part 2, the backport operation (script that cherry-picks a named merged pull request with `-x` onto a pinned base, opens the pull request, records the source and the owner's merge) and the gate/route changes.
- Write the backport's entries only on the backport branch, in a progress.md that holds only backport entries (a `## Backport` entry naming the source pull request, its commits and the base), and read the merged timeline from the ref as context only. Raise as the owner's question in the plan with the alternatives above; check the add/add conflict if the two branches are later merged into each other (rolling into jazzy), and if it arises pick a file name that cannot collide.
- Give `dispatch_phase.sh next` an explicit backport route so a fallback read does not start a full second plan/review round; the backport's check is CI plus the owner's merge (settled by the PR 716 roadmap line), and the gate accepts the backport entry in place of a code review only when the commits match the source pull request's merged commits.
- Define how the fallback ref is found (origin's default branch first, then the base of the merged pull request from `gh`), and what is reported when neither has the folder.
- Add ADR-0013 addendum text for the new entry type and update `docs/design.md#review-loop-and-timeline` and `#merge-gate` in the same pull request as the behaviour.
- Use the marine_control#13 case as the acceptance test shape (a merged part on one branch, a second pinned branch with no records folder) in a fixture repo; no project name in script or skill text.

### Actions
- [ ] The change alters how the parts fit (timeline read from another ref, a backport kind of work, the gate's read for a backport pull request). Update `docs/design.md#review-loop-and-timeline` and `#merge-gate` in the same change (ADR-0017), and bring the open question to the owner: where the backport's entries are written (see Recommendations).
- [ ] The open point (where entries live) is a design choice with a trade-off the owner should see: (1) entries only on the backport branch, in their own file, with the merged timeline read-only from the ref; (2) entries only on the branch that holds the timeline, which needs a push to a branch the backport does not own; (3) a copy of `progress.md` on the backport branch (the divergence the issue names). The plan should recommend (1) and ask.
- [ ] Split the delivery on one timeline: part 1, the read-only records fallback with its tests (fails loudly when origin does not answer, fetches before reading, never writes); part 2, the backport operation (script that cherry-picks a named merged pull request with `-x` onto a pinned base, opens the pull request, records the source and the owner's merge) and the gate/route changes.
- [ ] Write the backport's entries only on the backport branch, in a progress.md that holds only backport entries (a `## Backport` entry naming the source pull request, its commits and the base), and read the merged timeline from the ref as context only. Raise as the owner's question in the plan with the alternatives above; check the add/add conflict if the two branches are later merged into each other (rolling into jazzy), and if it arises pick a file name that cannot collide.
- [ ] Give `dispatch_phase.sh next` an explicit backport route so a fallback read does not start a full second plan/review round; the backport's check is CI plus the owner's merge (settled by the PR 716 roadmap line), and the gate accepts the backport entry in place of a code review only when the commits match the source pull request's merged commits.
- [ ] Define how the fallback ref is found (origin's default branch first, then the base of the merged pull request from `gh`), and what is reported when neither has the folder.
- [ ] Add ADR-0013 addendum text for the new entry type and update `docs/design.md#review-loop-and-timeline` and `#merge-gate` in the same pull request as the behaviour.
- [ ] Use the marine_control#13 case as the acceptance test shape (a merged part on one branch, a second pinned branch with no records folder) in a fixture repo; no project name in script or skill text.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 13:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (issue-actions: the eight Actions keep the issue's scope; the split into two pull requests and where the backport's entries go are mechanism, decided and listed for the owner's veto)
**After**: issue-actions
**Decision**: proceed

Decided by the host, open to the owner's veto: the backport's entries are written only on the backport branch, in a progress.md holding only backport entries, with the merged timeline read from the ref as context (the review's option 1). Delivery in two parts on this timeline: (1) the read-only fallback in the records lookup, (2) the backport operation with its own route in next and its gate entry.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 14:40 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-520/plan.md` at `f96c2f56`

Two parts on this timeline. Part 1 (steps 1-7): read-only records fallback (fetch, default branch then merged-PR base, loud on unreachable origin, write guard unchanged), changing no run-issue behaviour. Part 2 (steps 8-14): `backport.sh`, a `## Backport` entry (ADR-0013 addendum), its own `next` route, and a merge-gate acceptance only on a one-to-one match with the source PR's merged commits plus CI. Entries live only on the backport branch (host-decided, open to the owner's veto); the add/add conflict is settled by the fixture test. Design sections review-loop-and-timeline and merge-gate update with each part.

## Plan Review
**Status**: complete
**When**: 2026-12-09 13:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #520
**Plan**: `.agent/work-plans/issue-520/plan.md` at `f96c2f56`
**Branch**: `feature/issue-520`
**Serves**: Quality of the work and Trust, control and information, under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate` (goals exist in README.md#workspace-goals; both anchors exist in docs/design.md)

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Two pull requests on one timeline, as the issue review asked. |
| Issue alignment | Needs work | All eight issue-review actions are addressed on paper; the host decisions (backport-only entries on the backport branch, two parts) are carried. Part 1's routing promise is contradicted inside the plan (finding 1). |
| File targeting | Needs work | Part 1 names `dispatch_phase.sh` but not which of its three `records_file` calls (lines 554, 705, 980) change; part 2 omits where the backport branch is named and how `next`/the gate find its worktree (finding 5). |
| Consequences | Needs work | Missed: the source PR's commits carry the records folder, so a whole-PR cherry-pick copies the timeline (finding 2); add/add is certain, not an open question (finding 4). |
| Principle alignment | Needs work | "A safeguard has to earn its cost": the commit-match rule as written is satisfiable by a conflict-resolved, changed diff and by a repo with no CI (finding 3). |
| ADR compliance | Good | 0013 addendum, 0017 design sections, 0002 worktree, 0010 no git-bug all addressed. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment / must-fix]** Step 4 lists `dispatch_phase.sh next` line ~980 (`records_file`) as a reader that takes the fallback; step 5 says `next` keeps its answers and the fallback reaches it only via `next --progress <copy>`. If the default read at 980 falls back, part 1 changes routing (a backport branch reads a merged timeline and lands on row 3a `checkpoint:plan`), and every new issue's first `next` (no folder anywhere, row 4, the normal start) runs a fetch plus `gh` and, by step 2, exits with "neither ref has the folder" or fails offline. Settle: part 1 wires no default read; name the opt-in interface (for example `--from-ref` on `review_progress.sh round` and a helper that prints the copy for `next --progress`); and make "not on any ref" a reported, non-error outcome for callers that route, distinct from "origin unreachable".
2. **[Consequences / must-fix]** `merge_pr.sh` merges with `--merge` (line 2542), so a source PR's commits include the records commits (plan.md, progress.md entries; many are records-only, some mixed). Step 8's `cherry-pick -x` of all merged commits copies the full timeline onto the backport branch: the rejected option 3, and it breaks the host decision that the branch's file holds only backport entries. The plan must say the picks exclude `.agent/work-plans/issue-N/` (skip records-only commits, strip records paths from mixed ones), and define the gate's one-to-one match over the non-records commits and diff.
3. **[Principle alignment / must-fix]** Step 11's match ("git cherry / the -x trailers equal the merged commits") is not enough: a trailer survives a hand-resolved conflict, so a changed diff would pass with no review. Require per-pick patch equality (`git patch-id --stable` over non-records paths, or diff equality) and refuse otherwise, with the route that a non-matching backport takes (normal review, not `backport-ci`). Also: define or refuse a source PR merged by squash or rebase (hand merges, like PR 716's, bypass `merge_pr.sh`'s `--merge`); and since CI is the backport's only check, the acceptance must refuse when the CI wait reports "no CI configured" (line 2340) or under `ci_wait=never`, not count them as green.
4. **[Consequences / must-fix, settle before part 2]** The add/add conflict is not an open question for a fixture to record: two branches that each add `.agent/work-plans/issue-N/progress.md` with different contents always conflict add/add when one later merges into the other (rolling into jazzy). Decide the backport file name now (per base, so two backports of one issue do not collide either, e.g. `backport-<base>.md` in the issue folder), because the ADR-0013 addendum, `progress_read.py`, the fallback trigger (the folder then exists on the backport branch while `progress.md` does not) and the gate all read that name. This changes the host's "a progress.md of backport entries only" wording, so list it for the owner's veto with the reason.
5. **[File targeting / should-fix]** Step 8 does not name the backport branch. `feature/issue-N` may still exist as the source branch, and the gate and `next` find the worktree by issue and branch. Name the branch pattern (for example `feature/issue-N-backport-<base>`) and say how `worktree_create.sh`, `next` and `merge_pr.sh`'s worktree lookup resolve it; add that to the tests.
6. **[Approach / should-fix]** The materialised copy: a script cannot know the Claude session scratchpad, so use `mktemp -d` under `TMPDIR`; keep the path shape `<tmp>/.agent/work-plans/issue-N/progress.md` so `review_progress.sh sources` does not drop to "unverifiable" (line 507) and path-derived issue checks still hold; say who removes it when the function only prints a path.
7. **[Approach / should-fix]** The merged-PR-base lookup: say which PR wins when several merged PRs close N with different bases (newest merged), and confirm the match with `closingIssuesReferences` rather than the search text alone.
8. **[Scope / note]** Part 1 alone is safe to merge once finding 1 is settled (read-only, no routing, write guard unchanged since `progress_append.sh` goes through `records_path --write` at line 101), but it has no caller in the loop until part 2; the design text should describe it as available, not as routing.

### Summary

The split, the host decisions and part 1's failure modes are mostly sound, but part 1's routing promise contradicts itself and would break new issues if the default read falls back, and part 2's commit-matching rule misses that the source commits carry the records folder and that trailers survive a changed diff. The add/add conflict is certain and should be settled in the plan before part 2. Revise before implementation.

### Recommended Actions

- [ ] Settle step 4 vs step 5: no default fallback in part 1, a named opt-in, and "not on any ref" as a non-error outcome for routing callers.
- [ ] Exclude `.agent/work-plans/issue-N/` from the picks and define the gate's one-to-one match over non-records commits and diff.
- [ ] Require patch-id (or diff) equality per pick, name the route for a non-matching backport, handle or refuse squash/rebase-merged sources, and refuse acceptance when no CI ran.
- [ ] Decide the backport file name (per base) now and list it for the owner's veto with the add/add reason.
- [ ] Name the backport branch pattern and how the worktree, `next` and the gate find it.
- [ ] Specify the copy's location, path shape and cleanup, and the merged-PR selection rule.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 13:35 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review verdict revise with four must-fix findings; first host revise)
**After**: plan
**Decision**: revise

Revise per the Plan Review: all four must-fix and the three should-fix findings. Host decision on finding 4, open to the owner's veto: the backport's entries go in a file named per base (for example backport-<base>.md) in the issue's folder on the backport branch, not in a progress.md, so a later merge between the branches cannot conflict.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 15:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-520/plan.md` at `78afcf75`

Revision answering the plan review's seven findings. Part 1 wires no default read (the three records_file calls in dispatch_phase.sh stay); opt-in `round --from-ref` and a wrapper; exit 3 "not on any ref" is a normal outcome, exit 4 unreachable origin is loud; the copy is `mktemp -d` under TMPDIR keeping the issue-N/progress.md shape, removed by the caller's trap; merged-PR base confirmed by closingIssuesReferences, newest merged wins. Part 2: picks exclude `.agent/work-plans/issue-N/`; gate matches per pick by `git patch-id --stable` over non-records paths, a non-match takes normal review, squash/rebase-merged sources refused, acceptance refused with no CI or `ci_wait=never`; branch `feature/issue-N-backport-<base>` found by issue and branch. Host decision (owner's veto open): entries in `backport-<base>.md`, not a progress.md, so rolling merged into jazzy cannot conflict add/add.
