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

## Plan Review
**Status**: complete
**When**: 2026-12-09 13:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #520 — The review loop cannot backport a merged fix to a second branch
**Plan**: `.agent/work-plans/issue-520/plan.md` at `78afcf75`
**Branch**: `feature/issue-520`
**Serves**: Quality of the work and Trust, control and information, under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate` (both goals exist under README.md#workspace-goals; both anchors exist in docs/design.md, lines 924 and 1055)

Second plan review, after the revision answering the first one. Part 1 (steps 1-7) is coherent and mergeable on its own: it changes no routing (the three `records_file` calls in `dispatch_phase.sh` at 554, 705, 980 stay), the write guard refuses the copy (`_wpd_write_guard`: "it is in no git checkout"), and it has no caller in the loop until part 2. The must-fix below is part 2's and must be settled in the plan before part 2 starts; part 1 can go ahead with the should-fix items.

### Earlier findings, checked against the code

| # | Finding | Answered? |
|---|---|---|
| 1 | Default read vs routing | Yes. Step 4 leaves the three `records_file` calls; opt-in only; exit 3 normal, exit 4 loud. |
| 2 | Picks carry the records folder | Yes. Step 8 skips records-only commits and strips `.agent/work-plans/issue-N/` from mixed ones. |
| 3 | Trailer is not proof; no CI | Yes. Per-pick `git patch-id --stable` over non-records paths; `no-ci` (merge_pr.sh 2322/2340) and `ci_wait=never` refused; squash/rebase source refused; non-match takes normal review. Bookkeeping already covers the whole issue folder (`_bookkeeping.sh` 239), so the backport file's commits are not "extra". |
| 4 | Add/add conflict | The file name is settled (`backport-<base>.md`), but the writers are not: see new finding 1. |
| 5 | Branch and worktree lookup | Partly: branch named; the lookup change is put in the wrong places (finding 2). |
| 6 | Copy location and cleanup | Yes (`--into`, caller's trap, path shape kept). One gap: finding 3. |
| 7 | Merged-PR selection | Yes (`closingIssuesReferences`, newest `mergedAt`). One gap: finding 4. |

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Two pull requests on one timeline; part 1 stands alone. |
| Issue alignment | Good | All eight issue-review actions are carried; host decisions kept. |
| File targeting | Needs work | Part 2 names `merge_pr.sh` for a branch lookup it already has and misses the worktree directory name and `find_worktree_by_issue` (finding 2); the writers that must learn `backport-<base>.md` are missing (finding 1). |
| Consequences | Concern | Every existing timeline writer targets `progress.md`, so the backport branch would still get a `progress.md` (finding 1). |
| Principle alignment | Needs work | The merged-PR lookup is GitHub-only with no stated outcome off GitHub ("Use the main tool fully; keep the work tool-neutral"; finding 4). Self-check names principles no longer in docs/principles.md (finding 6). |
| ADR compliance | Good | 0013 addendum, 0017 design sections, 0002 worktree, 0010 no git-bug. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences / must-fix, before part 2]** Every timeline writer writes `progress.md`, so the backport branch still gets a `progress.md` and the add/add conflict comes back. `records_file` takes only `plan|progress` (`_resolve_work_plans_dir.sh` 592-603). `progress_append.sh` writes `records_file ... progress` (line 100). The run-issue checkpoints, including the owner's `checkpoint:merge` decision, go through `progress_append.sh` (run-issue SKILL.md 216, 305). `merge_pr.sh` records `## Merge (report-only|unreviewed)` with `progress_append.sh -C "$_gate_wt"` (line 1505). `dispatch_phase.sh check-exit` reads `progress.md` (705). The plan's "the owner's merge is recorded by the existing `## Merge` entry" is also wrong: an enforced pass records no `## Merge` entry (only the report-only and unreviewed forms exist, `progress_read.py` CANONICAL_TYPES 77-78; merge_pr.sh 965-976). His merge is a `## Checkpoint` (After: merge) in `progress.md`. Fix: say how writes on a backport branch reach `backport-<base>.md`, for example a `backport` kind in `records_file` chosen when the branch is `feature/issue-N-backport-<base>`, used by `progress_append.sh`, `review_progress.sh persist`, check-exit and the gate's read and record (merge_pr.sh 1100-1141, 1505). Add files and tests for each, and have the acceptance test assert that no `progress.md` appears on the backport branch after a full route (backport, checkpoint, merge).
2. **[File targeting / should-fix, part 2]** The worktree lookup change is in the wrong places. `merge_pr.sh` already finds the worktree by branch (`find_worktree_for_branch`, 334, 1021), and it parses `feature/issue-520-backport-jazzy` as issue 520 (634). The actual collisions: (a) `worktree_create.sh` names the directory `issue-<slug>-<N>` (989) and refuses when it exists (1001), so a backport worktree cannot be made while the source worktree is open; (b) `dispatch_phase.sh resolve_worktree` (293) uses `find_worktree_by_issue`, which globs `issue-*-<N>` (`_worktree_helpers.sh` 393), so `next --issue N` would not find a differently named backport directory, or would find the source one; (c) `worktree_enter.sh` and `worktree_remove.sh --issue` go by the same name. Name the backport directory (for example `issue-<slug>-<N>-backport-<base>`; the branch rule in `_wpd_checkout_is_issue` still matches `feature/issue-N-backport-<base>` through `(-|$)`, but the folder fallback `issue-*-N` would not). Say how `next`, enter and remove pick it (by branch, or a `--branch`/`--base` argument), and test with both worktrees open.
3. **[Approach / should-fix, part 1]** A read of the copy goes through `records_path` (`next --progress` 958, `round` 170, `sources` 457), and `issue_checkout_guard` refuses it when the caller's cwd is in a package worktree. The copy has no git toplevel, so the guard falls back to the cwd's `.worktree-repos` and refuses because the copy's top is not the issue checkout (`_resolve_work_plans_dir.sh` 281-323). A distro-branch project may well use a package worktree. Either let the guard accept a read-only copy made by `records_ref_file`, or say that reads from a package worktree are refused, and test that case.
4. **[Principle alignment / should-fix, part 1]** The merged-PR-base lookup asks `gh` with no named repository and no outcome when there is no GitHub repository. Use `-R` from `issue_repo.sh`, and give exits 4 and 5 (no GitHub repository, or `gh` cannot answer) a defined result: exit 3 with the reason, or a forge-neutral search of origin's fetched branches for the path. The owner's direction is away from GitHub-only mechanisms.
5. **[Approach / note]** The output contract has two shapes: a local hit prints only the path (step 1), while a ref hit prints `<ref>` and the copy path (step 2), and `--into` is required even when nothing gets copied. Fix one output form (for example always `<ref or "local">` then the path) so the wrapper and `round --from-ref` parse one shape. `round` already takes `--progress <file>` (review_progress.sh 11, 160), so `--from-ref` is a convenience; keep it only if the wrapper is not enough.
6. **[Principle alignment / note]** Stale text. Prior Art still says "`git cherry-pick -x` trailers and `git cherry` give the commit match", which step 11 rejects. The self-check names "A safeguard has to earn its cost" and "Enforcement over documentation", neither of which is in `docs/principles.md`; the current names are "Enforce what matters, as simply as possible", "Test what breaks" and "Use the main tool fully; keep the work tool-neutral".

### Summary

The revision answers the first review's findings 1, 2, 3, 6 and 7 at code level, and part 1 is coherent and safe to merge once findings 3 and 4 are settled. Part 2's per-base file name is undermined because every existing writer (checkpoints, merge records, check-exit) targets `progress.md`, and the worktree change is aimed at code that already works by branch instead of at the directory name and `find_worktree_by_issue`. Revise part 2's steps before part 2 begins.

### Recommended Actions

- [ ] Say how every write on a backport branch (progress_append, persist, run-issue checkpoints, merge_pr records, check-exit read) goes to `backport-<base>.md`. Correct the "`## Merge` entry records the owner's merge" claim. Add an acceptance assertion that no `progress.md` appears on the backport branch.
- [ ] Name the backport worktree directory and the `find_worktree_by_issue` / enter / remove disambiguation, and drop the `merge_pr.sh` lookup change it already has.
- [ ] Settle the copy's read through `issue_checkout_guard` from a package worktree, and test it.
- [ ] Give the merged-PR lookup `-R` and a defined outcome when there is no GitHub repository.
- [ ] Use one output shape for `records_ref_file`. Fix the Prior Art and principle names.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 13:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (second plan review: part 1 is coherent and mergeable on its own; its must-fix is in part 2 only, which is planned again at the plan checkpoint after part 1 merges)
**After**: plan
**Decision**: proceed

Implement part 1 only (plan steps 1-7), as the first pull request, "Part of #520". Directions for part 1 from the second Plan Review: (a) issue_checkout_guard refuses to read the copy from a package worktree: allow it or say so, with a test; (b) the merged-PR lookup through gh takes -R from issue_repo.sh, with a defined result when there is no GitHub repository; (c) records_ref_file prints one output shape; (d) fix the stale plan text (Prior Art's -x trailer claim, principle names in the self-check). Part 2's must-fix (every timeline writer still writes progress.md; the owner's merge is a Checkpoint, not a Merge entry) and its worktree-lookup should-fix are left for the part 2 plan revision.

## Implementation
**Status**: complete
**When**: 2026-12-09 13:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-520 at `21f44878`

Part 1 only (plan steps 1-7); part 2 not started.

- `records_ref_file <N> plan|progress --into <dir> [<from-dir>]` in `_resolve_work_plans_dir.sh`, and the wrapper `records_ref_file.sh` (kind defaults to progress). One output line `<source><TAB><path>`: `local` when the checkout has the file (nothing fetched), else `origin/<ref>` and a 0444 copy at `<into>/.agent/work-plans/issue-N/<kind>.md` with a marker `<into>/.agent/records-ref`. Lookup: ls-remote for origin's default branch, fetch of every branch (no stale ref read), origin/<default>, then the base of the newest merged PR closing N (`gh pr list -R github.com/<issue_repo.sh N>`, confirmed by closingIssuesReferences). Exit 3 on no ref (normal; also when no GitHub repository, saying only the default branch was searched, no gh call); exit 4 when origin or gh does not answer; exit 1 usage or a refusal. `--into` is the caller's (mktemp -d, in no git checkout, removed by its own trap).
- Direction (a): `issue_checkout_guard` accepts a read of a copy marked for the same issue from a package worktree; an unmarked copy or one marked for another issue is still refused. `records_path --write` still refuses the copy (in no git checkout).
- Direction (b): gh takes `-R` from `issue_repo.sh`; no GitHub repository gives exit 3 with the reason, gh not answering gives exit 4.
- Direction (c): one output shape. Plan step 4's `round --from-ref` dropped: `round`, `next` and `progress_read.py` already take the copy's path (second review, note 5).
- Direction (d): plan's Prior Art (-x trailer) and self-check principle names fixed; plan part 1 text updated to what was built.
- `dispatch_phase.sh` and `review_progress.sh` unchanged (no default read, no routing change).
- Docs: `docs/design.md` Review loop and timeline bullet (available, not routed) and change-log row; run-issue step 13 note; script reference regenerated. `test_records_sandbox.sh` counts `records_ref_file` as a records lookup. Roadmap line for #520 left open.

Suites run (each with bash, all exit 0):
- test_records_ref_fallback.sh (new): === Results: 54 passed, 0 failed ===
- test_records_sandbox.sh: 144 passed, 0 failed
- test_resolve_work_plans_dir.sh: === Results: 113 passed, 0 failed ===
- test_skill_paths.sh: 298 passed, 0 failed
- test_records_write_gate.sh: 68 passed, 0 failed
- test_dispatch_phase.sh: 244 passed, 0 failed
- test_merge_pr_gate.sh: 259 passed, 0 failed
- test_cross_model_review.sh: === Results: 891 passed, 0 failed ===
- test_merge_pr_skill.sh: 138 passed, 0 failed
- test_merge_pr.sh: === Results: 187 passed, 0 failed ===
- test_project_file.sh: === Results: 954 passed, 0 failed ===
- test_package_issue_loop.sh: 238 passed, 0 failed
- test_worktree_create.sh: PASS: 120, FAIL: 0
- test_ros2_colcon.sh: === Results: 1924 passed, 0 failed, 0 skipped ===

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 14:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-520 at `c10614fd`
**Base**: origin/main
**Depth**: Deep (reason: records gate in `_resolve_work_plans_dir.sh`, a network fetch and gh lookup; 9 files, +1086 -6)
**Must-fix**: 4 | **Suggestions**: 6
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

Part 1 only (part 2 deliberately absent, not flagged). Merge c10614fd checked: the design.md change-log keeps both 2026-12-09 rows; the 520 row's 1752 matches `wc -l`, and the section's 143 lines match. shellcheck clean; test_records_ref_fallback.sh 54/0 and test_resolve_work_plans_dir.sh 113/0 rerun here. Cross-model: Gemini and Codex both ran and found substance. Dismissed: Gemini's set -e claim (a failing non-last command of an && list does not trip errexit) and its records_home_root concern (records_root is the toplevel of <from-dir>, the same `top`).

### Findings
- [x] (must-fix) The fetch `+refs/heads/*:refs/remotes/origin/*` takes every branch: it ignores the clone's refspec (a single-branch or shallow clone gains origin/* refs a normal fetch never updates again), pays for all branches under the 60 s bound (a slow fetch is a false exit 4), runs before the no-HEAD check, and has no prune, so a base branch deleted on origin is still read from a stale ref with exit 0, against the "no stale origin/<ref>" claim. Fetch only `$def`, then only `$base`, by name, and check `$base` against ls-remote's heads (gone = exit 3); test with a single-branch clone and a deleted base (Claude adversarial, Gemini, Codex) — `.agent/scripts/_resolve_work_plans_dir.sh:764`
- [x] (must-fix) A gh answer that is JSON but not a list (`null`, `{"message":...}`) is treated as no PRs and gives exit 3, not 4; reject non-list with exit 2, and test it (all three reviewers; the adversarial reviewer reproduced it) — `.agent/scripts/_resolve_work_plans_dir.sh:825`
- [x] (must-fix) `gh pr list --search "<N>" --limit 100` is a free-text search: PRs linked only in the sidebar, or a closing PR pushed past 100 hits (small issue numbers), give a false exit 3 or an older PR's base. Ask the issue's closing PRs directly (e.g. `closedByPullRequestsReferences`), or treat a full page with no match as inconclusive (exit 4) (Codex, Gemini, Claude adversarial) — `.agent/scripts/_resolve_work_plans_dir.sh:806`
- [x] (must-fix) In a package worktree issue_repo.sh names the manifest's repository, which origin may only be a fork of; the base is still read from origin, so a fork's stale or missing branch is copied as `origin/<base>` with exit 0, or gives a false exit 3. Check that origin's slug is `$repo` and refuse or say so otherwise, with a test (lead, Claude adversarial) — `.agent/scripts/_resolve_work_plans_dir.sh:780`
- [x] (suggestion) The marker is trusted from any non-git ancestor and for any path under it, and from any caller's package worktree. Require `<dir>` under `<root>/.agent/work-plans/issue-<N>` — `.agent/scripts/_resolve_work_plans_dir.sh:666,335`
- [x] (suggestion) `--into` under a package worktree's root (a manifest, no git) is accepted, but every read of the copy is then refused. Refuse it up front, check "already holds a copy" before any network call, and use `cd --` — `.agent/scripts/_resolve_work_plans_dir.sh:715`
- [x] (suggestion) A failed `git show` leaves a half-written copy, so a retry with the same folder says "already holds a copy". Remove the file, and check that the path is a blob, not a tree — `.agent/scripts/_resolve_work_plans_dir.sh:871`
- [x] (suggestion) The origin URL is printed verbatim in errors and may carry HTTPS credentials. Print the remote name or strip the userinfo — `.agent/scripts/_resolve_work_plans_dir.sh:753`
- [x] (suggestion) It returns 1 with no message when `<from-dir>` is in no git checkout — `.agent/scripts/_resolve_work_plans_dir.sh:731`
- [x] (suggestion) Untested paths: issue_repo.sh exit 5, a base equal to the default branch, a base gone from origin, an origin with no HEAD. Plan step 6's runtime `next` row-4 check is only a grep, and `stat -c` is GNU-only — `.agent/scripts/tests/test_records_ref_fallback.sh:134,240`

## Implementation
**Status**: complete
**When**: 2026-12-09 14:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-520 at `8d9e4f8e`
**Addressed**: Local Review (Pre-Push) at `c10614fd` (2026-12-09 14:03 -05:00)
**Commits**: 070b1238, 326e87c1, 50c36afd, b610b3ce, c2770687, 5db3f27f, 6370f477, 8d9e4f8e

### Actions
- [x] (must-fix) Fetch only what is read: ls-remote names the default branch and its tip (no HEAD: exit 4 before any fetch), that one branch is fetched by name with no destination (the clone's refspec decides which origin/* refs move), and the file is read at the tip ls-remote gave; the base is checked with ls-remote (gone on origin: exit 3, even with a stale origin/<base>), then fetched the same way. Tests: single-branch clone keeps its refspec, deleted base with stale ref, no-HEAD origin leaves no FETCH_HEAD — `.agent/scripts/_resolve_work_plans_dir.sh` (`_wpd_rrf_fetch`)
- [x] (must-fix) gh JSON of another shape (null, an object, a string, `[]` now, a null issue or nodes) is exit 4; tested — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (must-fix) The base comes from the issue's own `closedByPullRequestsReferences` (gh api graphql, includeClosedPrs, checked live against issue 696), not a text search: only a merged PR of the issue's repository counts, newest mergedAt wins, a further page is exit 4. Tests: unmerged and other-repository PRs ignored, a further page is exit 4, gh asked with no --search. Plan step 1 and step 6 text updated — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (must-fix) issue_repo.sh is now asked before anything is read; when origin's slug is not that repository (a fork in a package worktree) nothing is read (exit 1, naming both). issue_repo.sh exit 4/5 still read the default branch; step 3 then says why it stops. Tests: fork origin with gh resolving acme/lib (refused, nothing fetched, no PR lookup), and gh resolving the fork (refused through issue_repo.sh exit 2) — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) The marker is trusted only for the copy root itself and its `.agent/work-plans/issue-<N>` folder; tested with records nested elsewhere under a copy root. The "any caller's package worktree" half is left: the copy is in no checkout, so the caller's package worktree is the only context there is, and writes stay refused — `.agent/scripts/_resolve_work_plans_dir.sh` (`_wpd_ref_copy_root`)
- [x] (suggestion) `--into` under a package worktree's root, or already holding a copy, is refused before any network call; `cd --`; tested — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) The copy and marker are written beside their places and moved there (marker last), removed on failure; a folder at the records path is not a file (`cat-file -t` blob). Tests: tree at the path is exit 3, a failed write leaves nothing and a retry into the same folder succeeds — `.agent/scripts/_resolve_work_plans_dir.sh` (`_wpd_rrf_copy`, `_wpd_rrf_has_file`)
- [x] (suggestion) A URL's user:password part is dropped before any message; tested with a token in an unreachable HTTPS origin — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) A message when `<from-dir>` is in no checkout: records_file already says "is not inside a git repository" in that case; a message was added for the `rev-parse` step too, and a test pins the message — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) Untested paths now tested: issue_repo.sh exit 5 (default branch still read, otherwise exit 4), base equal to the default branch, base gone from origin, origin with no HEAD; file modes read with Python, not GNU `stat -c`. Left: a runtime `next` row-4 check with a fetch probe — `test_dispatch_phase.sh` already runs `next` on a missing progress.md (row 4), and that it fetches nothing follows from dispatch_phase.sh not calling records_ref_file, which the suite checks — `.agent/scripts/tests/test_records_ref_fallback.sh`

Also: `records_ref_file.sh` header (exit 1 now covers a fork's origin; the fetch wording) and `docs/design.md` (the records-fallback bullet, same line count) brought in line.

### Suites run (each on its own)
- `test_records_ref_fallback.sh`: === Results: 101 passed, 0 failed ===
- `test_resolve_work_plans_dir.sh`: === Results: 113 passed, 0 failed ===
- `test_records_write_gate.sh`: test_records_write_gate: 68 passed, 0 failed
- `test_records_sandbox.sh`: test_records_sandbox: 144 passed, 0 failed
- `test_dispatch_phase.sh`: test_dispatch_phase: 244 passed, 0 failed
- `test_package_issue_loop.sh`: test_package_issue_loop: 238 passed, 0 failed
- `test_project_file.sh`: === Results: 954 passed, 0 failed ===
- `test_merge_pr_skill.sh`: test_merge_pr_skill: 138 passed, 0 failed
- `test_merge_pr_gate.sh`: test_merge_pr_gate: 259 passed, 0 failed
- `test_merge_pr.sh`: === Results: 187 passed, 0 failed ===
- `test_worktree_create.sh`: === Summary === PASS: 120, FAIL: 0
- `test_ros2_colcon.sh`: === Results: 1924 passed, 0 failed, 0 skipped ===
- `test_cross_model_review.sh`: === Results: 891 passed, 0 failed ===

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 14:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-520 at `ec96a378`
**Base**: origin/main
**Depth**: Deep (reason: records gate in `_resolve_work_plans_dir.sh`, a network fetch and gh lookup; whole-diff classification, fix round)
**Must-fix**: 2 | **Suggestions**: 7
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 4), not rising; fix and ship rather than another full round

Part 1 only (part 2 deliberately absent, not flagged). Round-1 fixes checked against their findings: the named-branch fetch with ls-remote tips (single-branch refspec respected, deleted base is exit 3, force-push between ask and fetch is exit 4), non-list gh JSON as exit 4, closedByPullRequestsReferences through gh api graphql (-F number is Int; hasNextPage is exit 4; includeClosedPrs returns merged PRs, checked live by the adversarial reviewer), the atomic copy-then-marker write with cleanup, and the narrowed marker trust (its one caller can only return 0 early, so narrowing cannot turn a refusal into an allowance) all hold. The fork check holds for issue_repo.sh exit 0 but not exit 5 (must-fix 1). shellcheck clean; test_records_ref_fallback.sh 101/0 rerun here. Cross-model: Gemini and Codex both ran and found substance; all three reviewers found the stale header. Dropped: the git-stderr token leak (speculative, git anonymizes URLs), Bash 3.2 `${,,}`, CDPATH in `_wpd_ref_copy_root`, a bare repository as --into, and a kill between the two moves (callers use a fresh mktemp -d).

### Findings
- [x] (must-fix) issue_repo.sh exit 5 skips the fork check: exit 5 happens exactly when gh must disambiguate (a fork origin with an upstream remote, or a package worktree whose header repository differs from origin's slug), and the default branch of that possibly-fork origin is then read and returned with exit 0; the suite pins it (`test_records_ref_fallback.sh:305-316`, origin plus upstream other/lib, gh down, exit 0). Return 4 on irc=5 before any fetch, update that test, the design bullet and the header (Gemini, Codex) — `.agent/scripts/_resolve_work_plans_dir.sh:795`
- [x] (must-fix) The function's header still describes the round-1 design: "every branch fetched", `gh pr list --search` with closingIssuesReferences, "gh pr list fails" for exit 4; it omits exit 4 for a further page and exit 1 for a fork origin or a package-worktree --into (Claude adversarial, Gemini, Codex) — `.agent/scripts/_resolve_work_plans_dir.sh:104-129`
- [x] (suggestion) A pull-request number or a nonexistent issue makes gh api graphql exit 1 with a NOT_FOUND error on stdout, reported as exit 4 "GitHub could not be asked"; parse stdout on a gh failure and give a definite answer (exit 1 or 3) for NOT_FOUND on the issue; skip null nodes (inaccessible cross-repository PRs) the same way (Claude adversarial, Gemini) — `.agent/scripts/_resolve_work_plans_dir.sh:847-870` (deferred: NOT_FOUND parsing changes the exit contract for a rare input (exit 4 is loud and names the gh error); left for the backport route part, which is its first caller)
- [x] (suggestion) issue_repo.sh's `gh repo view` now runs before the default-branch read with no timeout, so a default-branch hit can hang on GitHub; bound it like the GraphQL call (Codex) — `.agent/scripts/_resolve_work_plans_dir.sh:785`
- [x] (suggestion) `_wpd_rrf_has_file` accepts a symlink entry (mode 120000 is a blob), copying the link target as the file; check the tree entry's mode with ls-tree (Gemini, Codex) — `.agent/scripts/_resolve_work_plans_dir.sh:977`
- [x] (suggestion) Every cat-file failure reads as "no file": a partial clone whose lazy blob fetch fails gives exit 3, not 4 (Codex) — `.agent/scripts/_resolve_work_plans_dir.sh:977` (deferred: a partial clone's failed lazy fetch is rare and the ls-tree read now fails only on a missing tree; not worth a new path in the last pass)
- [x] (suggestion) In a package worktree an SSH-alias origin of the right repository (issue_repo.sh exit 0 through gh, extract_gh_slug empty) is refused as "may be a fork's"; accept it or name the alias in the message (Claude adversarial) — `.agent/scripts/_resolve_work_plans_dir.sh:791` (deferred: refusing an SSH-alias origin is the safe side (exit 1 names origin and the repository); accepting aliases needs alias resolution beyond this part)
- [x] (suggestion) The marker binds only the issue number: a copy for acme/lib#10 passes the read guard from a package worktree for acme/other#10; consider recording and checking the repository (Codex) — `.agent/scripts/_resolve_work_plans_dir.sh:334` (deferred: binding the marker to the repository changes the marker format and the guard; follow-up with the backport route, which is the caller that reads copies from package worktrees)
- [x] (suggestion) The no-folder `next` regression (plan step 6) is still a grep of dispatch_phase.sh; run `next` on a fixture and assert row 4 with no remote call (Gemini, Codex; left in round 1 with a reason) — `.agent/scripts/tests/test_records_ref_fallback.sh:388` (deferred: already left in round 1 with a reason: a fixture-run of next needs the dispatch_phase.sh fixture harness, out of scope for this part)

## Implementation
**Status**: complete
**When**: 2026-12-09 14:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-520 at `122035bb`
**Addressed**: Local Review (Pre-Push) at `ec96a378` (2026-12-09 14:41 -05:00)
**Commits**: 428f5173, c9a97069, 122035bb

### Actions
- [x] (must-fix) issue_repo.sh exit 5 now returns 4 before any fetch ("origin may be a fork's"); the suite's exit-5 case now expects 4, nothing copied, nothing fetched; design bullet updated; header in c9a97069 — `.agent/scripts/_resolve_work_plans_dir.sh:795`
- [x] (must-fix) Function header rewritten for the current design (issue_repo.sh first, ls-remote then named-branch fetch, gh api graphql closedByPullRequestsReferences, exit 4 for a further page or gh not naming the repository, exit 1 for a fork origin or bad --into) — `.agent/scripts/_resolve_work_plans_dir.sh:104-129`
- [x] (suggestion) NOT_FOUND / null nodes from gh api graphql — `.agent/scripts/_resolve_work_plans_dir.sh:847-870` (deferred: changes the exit contract for a rare input; exit 4 is loud and names the gh error; left for the backport route, its first caller)
- [x] (suggestion) issue_repo.sh now runs under `timeout -k 5 $(wt_fetch_limit)`; a hang maps to exit 4 "timed out", tested with a sleeping gh stub (commit 428f5173) — `.agent/scripts/_resolve_work_plans_dir.sh:785`
- [x] (suggestion) `_wpd_rrf_has_file` reads the tree entry's mode with ls-tree: a symbolic link or submodule at the records path is refused (exit 1, mode named), not copied; new suite case; records_ref_file.sh exit-1 doc updated — `.agent/scripts/_resolve_work_plans_dir.sh:977`
- [x] (suggestion) partial-clone lazy blob fetch — `.agent/scripts/_resolve_work_plans_dir.sh:977` (deferred: the file check now reads only the tree via ls-tree, so a failed lazy blob fetch surfaces in the copy step as exit 1 with a message, not exit 3; no further path added in the last pass)
- [x] (suggestion) SSH-alias origin refused in a package worktree — `.agent/scripts/_resolve_work_plans_dir.sh:791` (deferred: refusing is the safe side and the message names origin and the repository; alias resolution is beyond this part)
- [x] (suggestion) marker binds only the issue number — `.agent/scripts/_resolve_work_plans_dir.sh:334` (deferred: changes the marker format and guard; belongs with the backport route, the caller that reads copies from package worktrees)
- [x] (suggestion) fixture-run of `next` for the no-folder regression — `.agent/scripts/tests/test_records_ref_fallback.sh:388` (deferred: left in round 1 with the same reason; needs the dispatch_phase.sh fixture harness, out of scope for this part)

### Suites (each run on its own)
- test_records_ref_fallback.sh: Results: 108 passed, 0 failed
- test_resolve_work_plans_dir.sh: Results: 113 passed, 0 failed
- test_cross_model_review.sh: Results: 891 passed, 0 failed
- test_merge_pr_gate.sh: 259 passed, 0 failed
- test_dispatch_phase.sh: 244 passed, 0 failed
- test_merge_pr.sh: Results: 187 passed, 0 failed
- test_merge_pr_skill.sh: 138 passed, 0 failed
- test_package_issue_loop.sh: 238 passed, 0 failed
- test_project_file.sh: Results: 954 passed, 0 failed
- test_records_sandbox.sh: 144 passed, 0 failed
- test_records_write_gate.sh: 68 passed, 0 failed
- test_worktree_create.sh: PASS: 120, FAIL: 0
- test_ros2_colcon.sh: Results: 1924 passed, 0 failed, 0 skipped

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-09 14:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-520 at `4e6d5504`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; both round-2 must-fix items fixed and tested

Cross-model: skipped (round-3 convergence check, per handoff). Checked: issue_repo.sh exit 5 (and a timeout, 124/137 mapped to 5) returns 4 before any ls-remote or fetch, suite asserts exit 4, nothing copied, no FETCH_HEAD (428f5173); records_ref_file header rewritten for the current design (c9a97069); ls-tree mode check refuses 120000/160000 with exit 1, folder stays exit 3, new symlink case (122035bb). Merge 4e6d5504 takes main's dropped Change log; no conflict residue. shellcheck clean; test_records_ref_fallback.sh 108/0, test_resolve_work_plans_dir.sh 113/0 (run one at a time).

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 14:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round-3 pre-push review approved, 0 must-fix, ship recommended)
**After**: publish
**Decision**: publish

Publish part 1 (the read-only records fallback) as its own pull request; part 2 follows on the same issue (step 13).

## Integrated Review
**Status**: complete
**When**: 2026-12-09 14:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #744 at `16e58650`
**Sources**: 2 (Local Review (Pre-Push) @ `4e6d5504` round 3, approved, covers head via bookkeeping; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments on the PR (no Copilot review requested, as usual), and no check-runs on the head (the workspace runs no CI on pull requests). `review_progress.sh sources` returned no open local findings and no dropped entries: rounds 1 and 2's must-fix items are all ticked in their fix entries and round 3 approved with 0 findings. PR body says "Part of #520" (part 1 of 2) and carries a `## Decision summary`.

### Findings
- [x] (deferred, Local Review R2, suggestion) gh api graphql NOT_FOUND / null nodes reported as exit 4 rather than a definite answer — `.agent/scripts/_resolve_work_plans_dir.sh`. Deferral accepted: exit 4 is loud and names the gh error, no silent wrong answer; belongs with part 2's first caller.
- [x] (addressed in part, Local Review R2, suggestion) partial-clone lazy blob fetch read as "no file" — `.agent/scripts/_resolve_work_plans_dir.sh`. The ls-tree check reads only the tree, so a failed blob fetch now fails the copy step with exit 1 and a message, not a false exit 3.
- [x] (deferred, Local Review R2, suggestion) SSH-alias origin refused in a package worktree — `.agent/scripts/_resolve_work_plans_dir.sh`. Deferral accepted: refusal is the safe side and the message names origin and the repository.
- [x] (deferred, Local Review R2, suggestion) records-ref marker binds only the issue number, not the repository — `.agent/scripts/_resolve_work_plans_dir.sh`. Deferral accepted for part 1: no caller reads copies from package worktrees until part 2; part 2 must take it up when it adds that caller.
- [x] (deferred, Local Review R1/R2, suggestion) fixture-run of `next` for the no-folder regression instead of a grep — `.agent/scripts/tests/test_records_ref_fallback.sh`. Deferral accepted: dispatch_phase.sh does not call records_ref_file in part 1 and test_dispatch_phase.sh already covers row 4; revisit when part 2 routes `next` through the fallback.

### False positives
- (Gemini, R1) `set -e` trips on a failing non-last command of an && list — errexit ignores it there, dismissed in R1 with that reason.
- (Gemini, R1) records_home_root mismatch — records_root is the toplevel of <from-dir>, the same `top`, dismissed in R1.

## Local Review
**Status**: complete
**When**: 2026-12-09 14:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #744 at `16e58650`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 5

Cold read by Codex alone, on the PR's title, URL and diff (no earlier entries or findings given). The first launch was refused by cross_model_review.sh (the part-1 body has no closing keyword); re-run with `--issue 520`. Each finding below was checked against the code at `16e58650` by the lead; Codex's must-fix 1, 2, 4 and 5 are downgraded to suggestions with the reason given.

### Findings
- [x] (must-fix) A failed `git ls-tree` (corrupt or unfetchable tree) is read as "file absent", so the lookup moves on and can end in exit 3, which the contract reserves for confirmed absence; propagate it as exit 4 — `.agent/scripts/_resolve_work_plans_dir.sh:1005`
- [x] (suggestion) Object reads (`cat-file`, `ls-tree`, `git show`) honour local `refs/replace`, so the copy could hold replaced content while the marker names origin's commit; set `GIT_NO_REPLACE_OBJECTS=1` for them (downgraded: needs a deliberate local replace ref) — `.agent/scripts/_resolve_work_plans_dir.sh:987`
- [x] (suggestion) The GraphQL check accepts `nodes: [{}]` or `hasNextPage: null` and can answer exit 3; validate `merged`, `mergedAt`, `baseRefName` and a boolean `hasNextPage` as exit 4 (downgraded: GitHub's schema makes these non-null) — `.agent/scripts/_resolve_work_plans_dir.sh:893`
- [x] (suggestion) `issue_repo.sh` (which may call `gh repo view`) runs before the default-branch read, so a gh outage stops with exit 4 even when the default branch has the file; this is the documented fork-safety trade in design.md, but plan step 1's "gh only when the default branch lacks the file" reads otherwise: align the plan wording or the order (downgraded: documented, fails loud, no wrong data) — `.agent/scripts/_resolve_work_plans_dir.sh:802`
- [x] (suggestion) `--into` is checked only for an existing copy; a symlinked `<into>/.agent` would be written through. Require an empty directory (downgraded: the caller makes it with mktemp -d) — `.agent/scripts/_resolve_work_plans_dir.sh:982`
- [x] (suggestion) "no default read goes through the fallback" is a grep of dispatch_phase.sh plus a direct records_file call; run `dispatch_phase.sh next` on the no-folder fixture and assert `review-issue` with no fetch or gh call, as plan step 6 lists — `.agent/scripts/tests/test_records_ref_fallback.sh:401` (deferred: part 2 routes next through the fallback; the next-on-a-fixture test belongs with it)

## Implementation
**Status**: complete
**When**: 2026-12-09 15:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #744 at `fc83a179`
**Addressed**: Local Review at `16e58650` (2026-12-09 14:53 -05:00)
**Commits**: f93b84eb, 850d4917, ca9635cb, baa34bbb, fc83a179

### Actions
- [x] (must-fix) A failed `git ls-tree` is now exit 4 with the reason, never "file not there" (exit 3); tested directly (missing object answers 4, a readable tree without the file 1) and end to end (ls-tree failing in a lookup: exit 4, nothing copied) — `.agent/scripts/_resolve_work_plans_dir.sh` `_wpd_rrf_has_file`
- [x] (suggestion) `GIT_NO_REPLACE_OBJECTS=1` on the cat-file, ls-tree and show reads; tested with a local `git replace` of the file's blob: the copy holds the commit's own content — `.agent/scripts/_resolve_work_plans_dir.sh` `_wpd_rrf_copy`
- [x] (suggestion) GitHub's answer needs each node's `merged` (boolean), `baseRefName` (string), `mergedAt` (string or null), `repository.nameWithOwner` (string) and a boolean `hasNextPage`, else exit 4; tested with `nodes:[{}]`, `hasNextPage` null and "false", and `merged` as a string — `.agent/scripts/_resolve_work_plans_dir.sh` GraphQL check
- [x] (suggestion) `issue_repo.sh` order: plan step 1 now says it is asked before any ref is read (the fork-safety choice design.md records), so a gh outage is exit 4 even when the default branch has the file; order unchanged — `.agent/work-plans/issue-520/plan.md`
- [x] (suggestion) `--into` must be an empty folder (refused 1 otherwise, before origin is asked); a failed write now removes the folders it made, so a retry into the same folder works; tested with an `.agent` symbolic link (nothing written through), another file, and a stubbed failing chmod (folder empty again, retry succeeds); header comments in both scripts updated — `.agent/scripts/_resolve_work_plans_dir.sh`, `.agent/scripts/records_ref_file.sh`
- [x] (suggestion) `dispatch_phase.sh next` on the no-folder fixture — `.agent/scripts/tests/test_records_ref_fallback.sh` (deferred: part 2 routes next through the fallback; the next-on-a-fixture test belongs with it)

### Suites run
- test_records_ref_fallback.sh: === Results: 125 passed, 0 failed ===
- test_resolve_work_plans_dir.sh: === Results: 113 passed, 0 failed ===
- test_records_write_gate.sh: test_records_write_gate: 68 passed, 0 failed
- test_records_sandbox.sh: test_records_sandbox: 144 passed, 0 failed
- test_dispatch_phase.sh: test_dispatch_phase: 244 passed, 0 failed
- test_project_file.sh: === Results: 954 passed, 0 failed ===
- test_package_issue_loop.sh: test_package_issue_loop: 238 passed, 0 failed
- test_merge_pr_skill.sh: test_merge_pr_skill: 138 passed, 0 failed
- test_merge_pr.sh: === Results: 187 passed, 0 failed ===
- test_merge_pr_gate.sh: test_merge_pr_gate: 259 passed, 0 failed
- test_cross_model_review.sh: === Results: 891 passed, 0 failed ===
- test_worktree_create.sh: PASS: 120, FAIL: 0
- test_ros2_colcon.sh: === Results: 1924 passed, 0 failed, 0 skipped ===
records_ref_file.sh has no suite of its own beyond test_records_ref_fallback.sh (its only change is a header comment).

## Local Review
**Status**: complete
**When**: 2026-12-09 15:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #744 at `9c71f19f`
**Depth**: Deep (reason: narrow convergence check on the cold read's must-fix and the fix diff since 39eb6a64, per handoff; no cross-model reviewers, no second cold read)
**Must-fix**: 0 | **Suggestions**: 0

Checked: `_wpd_rrf_has_file` captures git ls-tree's status and returns 4 with the reason; both callers map hf=4 to return 4 (default branch and merged-PR base). GIT_NO_REPLACE_OBJECTS=1 is on the cat-file, ls-tree and show reads. The GraphQL check needs typed `merged`, `baseRefName`, `mergedAt`, `repository.nameWithOwner` and a boolean `hasNextPage`, else exit 4; the selection loop's direct indexing is safe behind it. `--into` is resolved with `pwd -P` (an existing directory) and refused unless `ls -A` is empty and readable; the failed-write cleanup removes only `$dest` (refused up front if present), its own `.part.$$` files, and with `rmdir` (empty folders only) the three folders under `<into>`, never `<into>` itself, so it cannot remove anything it did not create. Plan step 1 wording matches the code order. Merge 9c71f19f: `git diff-tree --cc` empty, files changed versus 144cded8 equal main's since the merge base, and every one but docs/design.md is identical to main; design.md's merge hunks equal main's. shellcheck --severity=warning clean on the three changed scripts.

Suites at 9c71f19f, each run on its own:
- test_records_ref_fallback.sh: === Results: 125 passed, 0 failed ===
- test_resolve_work_plans_dir.sh: === Results: 113 passed, 0 failed ===
- test_records_write_gate.sh: test_records_write_gate: 68 passed, 0 failed

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-09 15:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #744 at `d1cb76b7`
**Sources**: 3 (Local Review @ `16e58650` Codex cold read, changes-requested, all items closed in the following Implementation entry; Local Review @ `9c71f19f` convergence check, approved, covers head via bookkeeping; CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments on the PR (no Copilot review requested, as usual), and no check-runs on the head: validate.yml runs on pushes to main only, so the workspace runs no CI on pull requests. d1cb76b7 differs from 9c71f19f only in this issue's progress.md (bookkeeping). `review_progress.sh sources` returned no open local findings and no dropped entries. The cold read's must-fix (failed `git ls-tree` read as absence) and its four taken suggestions (GIT_NO_REPLACE_OBJECTS, typed GraphQL check, plan step 1 wording, empty `--into`) are fixed and were confirmed by the convergence check at 9c71f19f; main merged in cleanly there. PR body says "Part of #520" (part 1 of 2) and carries a `## Decision summary`.

### Findings
- [x] (deferred, Local Review R2, suggestion) gh api graphql NOT_FOUND / null nodes reported as exit 4 rather than a definite answer — `.agent/scripts/_resolve_work_plans_dir.sh`. Deferral stands: loud exit 4 naming the gh error, no wrong answer; part 2's first caller takes it up.
- [x] (deferred, Local Review R2, suggestion) SSH-alias origin refused in a package worktree — `.agent/scripts/_resolve_work_plans_dir.sh`. Deferral stands: refusal is the safe side and names origin and the repository.
- [x] (deferred, Local Review R2, suggestion) records-ref marker binds only the issue number, not the repository — `.agent/scripts/_resolve_work_plans_dir.sh`. Deferral stands for part 1; part 2 must take it up when it adds the package-worktree caller.
- [x] (deferred, Local Review R1/R2 and Codex cold read, suggestion) fixture-run of `dispatch_phase.sh next` for the no-folder regression instead of a grep — `.agent/scripts/tests/test_records_ref_fallback.sh`. Deferral stands: part 2 routes `next` through the fallback and the test belongs with it.

### False positives
- (Local Review @ `16e58650`, Codex) must-fix 1, 2, 4 and 5 as must-fix — downgraded to suggestions by the lead with reasons recorded in that entry (each needs a deliberate local replace ref, a GitHub schema violation, a documented fork-safety order, or a non-mktemp `--into`); all four were fixed anyway, so nothing remains open.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 15:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"Yes" (owner, 2026-12-09, to "Merge the backport-fix part 1 pull request (#744) into main?"). Part 1 of issue 520; the issue stays open for part 2.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 15:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (step 13: part 1 merged as PR 744; the plan's part 2 must answer the second plan review's open part-2 findings and the deferrals part 1 handed on)
**After**: plan
**Decision**: revise

Revise part 2: every timeline writer still writes progress.md; the owner's merge is recorded as a Checkpoint. Also take up what part 1 deferred to part 2: the marker names the repository, not only the issue number; a NOT_FOUND from the closing-PR query gives a definite answer; the next-on-a-fixture test of the no-folder route.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 15:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-520/plan.md` at `abe734eb`

Part 2 revision after part 1 merged (PR 744, marked delivered). Every timeline writer still writes progress.md: on a feature/issue-N-backport-<base> branch records_dir names issue-N/backport-<base>/, so writers follow without change (merge_pr.sh's hand-built _gate_rel and cross_model_review.sh's override move to records_dir), and none writes the read-only copy. The owner's merge is a Checkpoint, not a Merge entry. Part 1 deferrals: the marker carries repo= and the guard and next --read-from check it; an issue-level NOT_FOUND with the repository resolved is exit 3, everything else stays exit 4; run-issue runs records_ref_file before next (next keeps no gh call) and next is tested on fixtures; the SSH-alias refusal stays, with an owner question. Backport worktree directory and --backport lookup answer the second review's finding 2.

## Plan Review
**Status**: complete
**When**: 2026-12-09 15:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #520 — The review loop cannot backport a merged fix to a second branch
**Plan**: `.agent/work-plans/issue-520/plan.md` at `abe734eb`
**Branch**: `feature/issue-520`
**Serves**: Quality of the work and Trust, control and information, under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate` (both goals under README.md#workspace-goals, lines 33 and 50; both anchors in docs/design.md, lines 935 and 1079)

Third plan review: part 2 (steps 8-18) after part 1 merged as PR 744. Part 1's summary in the plan matches main (`records_ref_file` at `_resolve_work_plans_dir.sh` 671, marker `.agent/records-ref`, the three `records_file` calls in `dispatch_phase.sh` 554/705/980 unchanged). The second review's part-2 findings are answered. The must-fix below is new: it comes from what the merge gate actually enforces today.

### Earlier findings and deferrals, checked against the code

| Item | Answered? |
|---|---|
| R2 #1: every writer still writes progress.md, none reaches the copy | Yes. Step 8 moves `records_dir` on a `feature/issue-N-backport-<base>` branch to `issue-N/backport-<base>/`; `progress_append.sh` (100), `review_progress.sh` (168, 337, 375) and `dispatch_phase.sh` (554, 560, 705, 980) all go through `records_dir`/`records_file`, so they follow without change. The hand-built `_gate_rel` (`merge_pr.sh` 1390) and `cross_model_review.sh`'s override are named for change. `records_path --write` refuses the copy (part 1). The acceptance test asserts no `issue-N/progress.md` on the backport branch. |
| R2 #1: owner's merge is a Checkpoint | Yes (step 10; the `## Merge` claim withdrawn). |
| R2 #2: worktree lookup | Yes. Directory `<DIR_PREFIX>-backport-<slug>`; `find_worktree_by_issue`'s glob `issue-*-<N>` (`_worktree_helpers.sh` 446) does not match it; `--backport` on dispatch, enter, remove; `merge_pr.sh` left alone (`find_worktree_for_branch`, 340). |
| Deferral: marker names the repository | Yes (step 16, `repo=`; old-form marker refused from a package worktree). |
| Deferral: NOT_FOUND | Yes (issue-level NOT_FOUND with `nameWithOwner` matching is exit 3; all else exit 4). |
| Deferral: `next` on a fixture | Yes (step 15, logging `gh` stub, missing origin; replaces the grep). |

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Concern | About 25 files: 12 scripts (one new), 7 suites (one new), 5 docs. Past one reviewable pull request; split (finding 2). |
| Issue alignment | Good | The issue's "Wanted" first option, with the owner's roadmap line (docs/roadmap.md 68). Host decisions listed for veto. |
| File targeting | Good | Writers and readers named with lines that match main (merge_pr.sh "~1164" for condition (a) is stale: the gate text is at 1234 and the check at 1449; note). |
| Consequences | Needs work | `merge_pr.sh`'s other steps on a backport PR (roadmap update, Step 1 ~1155, would tick issue N on the base's roadmap for a workspace backport) are not in the table (finding 4). |
| Principle alignment | Concern | "Only what's needed": the patch-id acceptance changes no merge outcome today (finding 1). |
| ADR compliance | Good | 0013 addendum, 0017 design sections, 0002, 0010. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle alignment / must-fix]** The patch-id acceptance (step 14) changes no merge anywhere today. The gate enforces only workspace PRs (`merge_pr.sh` 1244: "project/package PRs stay report-only until #265 settles", 2063), and the workspace runs no CI on pull requests, so a workspace backport is always refused to a normal review. The motivating project (its `ci.yml` runs on `pull_request` into `jazzy`, checked) is a package PR, so the gate there is report-only: acceptance only turns a `## Merge (report-only)` "would have refused" into "would have accepted", while `merge_pr.sh` already waits for that CI (`ci_wait`). Drop step 14's acceptance from part 2 and open a follow-up tied to project enforcement; keep `backport.sh` recording Source-Commits with patch-ids so the later gate has its evidence. If it is kept, it also needs finding 3.
2. **[Scope / should-fix]** Split part 2. Suggested: part 2a = steps 8-10 and 16, plus step 15's `next` fixture tests and the run-issue fallback read (records folder, writers, `_gate_rel`, marker, NOT_FOUND, `--read-from` and `action=backport`); part 2b = steps 11-13 and 17 (worktree `--backport`, `backport.sh`, `## Backport` entry, acceptance test), with docs (18) split to match. Each is mergeable alone: 2a changes no route for an ordinary branch.
3. **[Approach / must-fix if step 14 stays]** The gate as written accepts a backport of a source that was itself merged unreviewed. Nothing checks that the source PR passed review: this very timeline opens with `## Merge (unreviewed)` for PR 716, and a project source merged under report-only may have no review at all. The gate (and `backport.sh`) must require the source timeline's review to cover the source head and no `## Merge (unreviewed|report-only)` refusal for that PR. It must also recompute the source's commits from the source PR's merge commit (same repository, closing or "Part of" issue N), never from the entry's `**Source-Commits**`, which the backport branch writes itself.
4. **[Consequences / should-fix]** On a backport PR, `merge_pr.sh` Step 1 runs `update_roadmap.sh --issue N` in the backport worktree (package PRs skip it). For a workspace backport that marks issue N on the base branch's roadmap. Say what a backport PR does at Step 1 (skip, as for package PRs, is the plain answer) and test it.
5. **[Approach / note]** `git patch-id --stable` hashes context lines, so a pick onto a branch whose surrounding lines differ (the usual distro-branch case) does not match and is refused. That is the safe side, but the short route may rarely fire. When the gate is built, say which diff is compared and test a pick with changed context.
6. **[Open questions / note]** The SSH-alias question is answered by the host's check (every clone in the project root has an `https://github.com` origin; the one SSH alias is a file share), so it can leave the owner's list; the refusal blocks no known checkout. The three host decisions (folder `issue-N/backport-<base>/`, reserved branch form, squash/rebase sources to normal review) are sound: the folder avoids add/add and needs no writer change; the reserved form is needed because `_wpd_checkout_is_issue` already treats it as issue N's branch; refusing squash/rebase keeps the commit match one to one.

### Summary

Part 2 answers the second review's findings and part 1's deferrals at code level. It is too large for one pull request, and its riskiest piece, the patch-id gate, buys nothing today: the workspace has no PR CI and project merges are report-only. Split part 2, defer the gate (or add the source-review check if kept), and settle the roadmap step for a backport PR.

### Recommended Actions

- [ ] Drop step 14's acceptance from part 2 (follow-up issue tied to project gate enforcement), or keep it with the source-review and recomputed-commits checks.
- [ ] Split part 2 into 2a (steps 8-10, 16, `next` fixture tests and fallback read) and 2b (steps 11-13, 17).
- [ ] Say what `merge_pr.sh` Step 1 (roadmap) does on a backport PR, with a test.
- [ ] Remove the answered SSH-alias question; fix the "~1164" reference.

## Checkpoint
**Status**: complete
**When**: 2026-12-09 15:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (part-2 plan review needs-work; second host revise in a row, so the next plan answer is the owner's)
**After**: plan
**Decision**: revise

Revise per the Plan Review at fc85c337: drop the patch-id merge gate from part 2 (merge_pr.sh enforces the gate only for workspace PRs, which have no CI, and a project PR's gate is report-only, so it changes no merge today); keep backport.sh recording the source PR, its commits and their patch-ids in the ## Backport entry as evidence for a later gate, and name that follow-up (tied to project gate enforcement, issue 265) without opening it. The owner's roadmap line ("CI as its check, the owner's merge recorded") is still met: merge_pr.sh waits for CI and the merge is a Checkpoint. Split part 2 into 2a (records_dir and next routing, run-issue reading the fallback, next fixture tests; no route change for an ordinary branch) and 2b (worktree --backport, backport.sh, the ## Backport entry, acceptance test), docs split to match. Say that merge_pr.sh Step 1's roadmap update is skipped on a backport PR, with a test. Refresh the merge_pr.sh line citations. Drop the SSH-alias question (no project clone on this machine uses an alias). The three host decisions (folder, branch form, squash/rebase to normal review) stand.

## Plan Authored
**Status**: complete
**When**: 2026-12-09 15:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-520/plan.md` at `d9f1c8b9`

Revised per the Plan Review at fc85c337 and the host checkpoint. Part 2 is split: 2a (records_dir per backport branch with every writer following, merge_pr.sh's hand-built record paths via records_dir, marker repo=, NOT_FOUND exit 3, run-issue reads the fallback before next, next --read-from answering backport, next tested on fixtures; ordinary branches unchanged) and 2b (worktree --backport, backport.sh, the ## Backport entry with source PR, commits and patch-ids, merge_pr.sh skipping Step 1's roadmap update on a backport PR and requiring CI that ran when no review stands in, acceptance test), each its own pull request; 2b closes the issue. The patch-id merge gate is dropped and named as a follow-up tied to issue 265, not opened. SSH-alias question dropped; merge_pr.sh citations refreshed.

## Plan Review
**Status**: complete
**When**: 2026-12-09 15:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #520 — The review loop cannot backport a merged fix to a second branch
**Plan**: `.agent/work-plans/issue-520/plan.md` at `d9f1c8b9`
**Branch**: `feature/issue-520`
**Serves**: Quality of the work and Trust, control and information, under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate` (unchanged from the last review, anchors checked there)

Fourth plan review: the revision after the Plan Review at fc85c337 and the host's revise Checkpoint. Every item of that checkpoint is answered; nothing below changes the plan's shape. The next plan answer is the owner's, so the findings are suggestions implementation can settle, plus the cost of the new CI rule for his decision.

### Earlier findings, checked

| Item (fc85c337 / checkpoint) | Answered? |
|---|---|
| #1 drop the patch-id gate, keep the evidence | Yes. No gate step remains; step 11 records `**Source-Commits**` with `git patch-id --stable`; the follow-up is named, tied to issue 265, not opened, and carries #3 (source review checked, commits recomputed from the merge commit) and #5 (context-line test). Rejected list says why. |
| #2 split into 2a / 2b | Yes. 2a = steps 1-8 (records folder, writers, marker, NOT_FOUND, run-issue fallback read, `--read-from`, fixtures, docs); 2b = 9-14. 2a ships alone: no 2a step creates a backport branch, and an ordinary branch's `records_dir` answer is unchanged. |
| #4 roadmap step on a backport PR | Yes. Step 12: Step 1 (`merge_pr.sh` 1154) skipped with a message, tested on a workspace fixture. |
| #6 SSH-alias question removed | Yes (kept as a "not a question" line). |
| Line citations | Checked against this branch (scripts equal `origin/main` 147cc033): `merge_pr.sh` 340, 1154, 1244, 1390, 1589, 1597-1601, 1671, 1681, 1800-1801, 1822-1823, 2624 all match, and grep finds no other hand-built `issue-${ISSUE_NUM}` path in it. `_resolve_work_plans_dir.sh` 643/671, `progress_append.sh` 100, `review_progress.sh` 168/337/339/375/498, `dispatch_phase.sh` 375/554/560/705/980, `cross_model_review.sh` 737, `_bookkeeping.sh` 239, `progress_read.py` 67, `_worktree_helpers.sh` 446, `test_records_ref_fallback.sh` 398-401 match. One miss: finding 3. |

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | 2a: 5 scripts, 4 suites, 3 docs; 2b: 1 new script plus 7, 5 suites, 4 docs. Each is one reviewable PR. |
| Issue alignment | Good | The owner's roadmap line (CI as the check, merge recorded as a Checkpoint) is met in 2b; 2b closes the issue. |
| File targeting | Needs work | Skill texts that hand-build the progress path are missing (finding 2); one cited check does not exist (finding 3). |
| Consequences | Good | Table covers records_dir, `next`, marker, merge_pr.sh, worktree naming, entry type; follow-up named. |
| Principle alignment | Good | "Only what's needed": the gate that changes no merge is gone. "Test what breaks": `next` on fixtures, acceptance asserts no `issue-N/progress.md` on the backport branch. |
| ADR compliance | Good | 0013 addendum (2b), 0017 design sections per part, 0002, 0010. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Approach / suggestion] The interim `action=backport` is sensible, but give the stop an exit, and say the offline case.** Before 2a, an issue whose records sit only on another branch gets `review-issue` and starts a second, unlinked timeline; a stop is strictly better, and emitting the token now lets 2a test it and 2b add one step. Two things to settle in run-issue's text: (a) the stop should offer the owner "treat as new work here" (run `next` without `--read-from`, i.e. `review-issue`); otherwise, until 2b, a reopened issue that needs a fresh fix on another branch has no way into the loop, since every start without a local `progress.md` re-reads the fallback. (b) Step 6's exit 4 → stop applies to every new issue's first start: offline, with `gh` failing, or a fetch error, run-issue now stops where it used to answer `review-issue`. That is a route change for an ordinary branch, contrary to 2a's heading. It is the safe side; say it in the plan/design and give that stop the same "start as new" choice.
2. **[File targeting / suggestion] Skill texts that pass a hand-built `--progress` path.** `triage-reviews/SKILL.md` 171 (and the canonical-path rule at 197) and `address-findings/SKILL.md` 97 pass `$(git rev-parse --show-toplevel)/.agent/work-plans/issue-<N>/progress.md`; on a backport branch that names the source's folder (absent there, or, after a later merge, the wrong timeline). 2b's CI rule sends an unreviewed backport through `review-code`, so triage and address-findings do run there. Have them take the path from `records_file` (or `records_path`), in 2a with the folder change; `review-code/SKILL.md` 773 and `sitrep/SKILL.md` 390 (a backport worktree's timeline is invisible to sitrep) belong to the same sweep.
3. **[File targeting / note] `progress_read.py` has no path-derived issue check.** It takes the issue from the file's frontmatter (`parse_progress`, 317-321); the only path regex is `review_progress.sh` 498. Drop it from step 2 or name what was meant. Separately, `_bookkeeping.sh` 239's `issue-${issue}/*` is a git pathspec, where `*` crosses `/`, so the subfolder is likely covered already; step 2's assertion settles it.
4. **[Approach / for the owner] The new CI rule (2b step 12) is sound; its costs.** Sound because it is the roadmap line itself: without a review, CI is the only check, so a merge with no CI is a merge with no check. Where it bites: a workspace backport is already refused by the enforced gate, so the rule matters only for project backports and for `--force-unreviewed`, which overrides it. Costs: (a) it is the first refusal `merge_pr.sh` enforces on a project PR before issue 265 settles (project gates are otherwise report-only), narrow to the reserved branch form; (b) it overrides the owner's own `ci_wait=never` root setting for backports; (c) a project whose CI does not run on PRs into the backport base (workflow `on:` limited to the default branch) gets `no-ci` or `never-registered` and every backport there goes to `review-code`; (d) the existing refusal texts point at `--no-wait` and `ci_wait=never` (`merge_pr.sh` near 2636-2650), which the rule now refuses, so those messages need a backport variant; (e) "CI ran" counts any check run, so a lone bot check would satisfy it; implementation should say which checks count (all registered checks on the target SHA succeeded, at least one) and test the `never-registered` and `timeout` results too.
5. **[Approach / note] 2a without 2b leaves `action=backport` documented as a stop.** Fine as long as 2a's run-issue and design text say plainly that 2b adds the step, so a reader of main between the two PRs is not told of a route that does nothing.

### Summary

The revision does what the checkpoint asked: gate dropped with its evidence kept and its follow-up spelled out, part 2 split so 2a ships alone, Step 1's roadmap skip planned and tested, citations accurate except one. Ready for implementation of 2a; the suggestions (an escape from the interim and offline stops, and the skills' hand-built progress paths) fit inside 2a without changing its shape. The CI rule is sound; the owner should accept it knowing it is the first enforced refusal on project PRs and that it overrides `ci_wait=never` for backports.

### Recommended Actions

- [ ] run-issue's backport and exit-4 stops offer "start as new work here"; state the exit-4 route change (finding 1).
- [ ] Route `triage-reviews` and `address-findings`' `--progress`, `review-code` 773 and `sitrep` 390 through the records lookup (finding 2).
- [ ] Drop or correct the `progress_read.py` path-check citation (finding 3).
- [ ] Owner: approve or veto the CI rule with costs (a)-(e) in view; implementation adjusts the `--no-wait`/`ci_wait=never` hints and defines which checks count (finding 4).

## Checkpoint
**Status**: complete
**When**: 2026-12-10 06:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: proceed
**Owner's words**: "Yes" (to "proceed with the backport part 2 plan, and adopt the backport CI rule?")

Directions for implementation, from the plan review's suggestions the owner accepted with the plan:
- run-issue's backport stop and its exit-4 stop (offline, gh failing, fetch error) offer "start as new work here"; the exit-4 route change for a new issue's first start is stated in run-issue and the design (review finding 1).
- triage-reviews and address-findings take their --progress path from the records lookup; review-code (~773) and sitrep (~390) go through it too (finding 2).
- Drop or correct the progress_read.py path-check citation (finding 3).
- The backport CI rule (2b) is adopted: "CI ran" means at least one check registered on the target commit and every one succeeded; the --no-wait and ci_wait=never refusal texts get a backport variant; never-registered and timeout are tested (finding 4).
- 2a's run-issue and design text say plainly that 2b adds the backport step (finding 5).

## Implementation
**Status**: complete
**When**: 2026-12-10 07:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-520 at `92c28000`

Part 2a only (plan steps 1-8); 2b not started. Commits 2875ea78, 052734fc, 92c28000 (after merging origin/main).

- `records_dir` answers `issue-N/backport-<base-slug>/` on `feature/issue-N-backport-<base>` (case ignored, / as -); new `records_issue_dir` (issue folder on any branch) gives `records_ref_file` its path on origin's refs. Writers follow without change (`progress_append.sh`, `review_progress.sh`); changed: `merge_pr.sh` `_gate_rel`/`_gate_rel_dir` from `records_dir` (unsafe check, snapshot, record messages), `cross_model_review.sh --work-dir` via `records_dir` when it is a checkout top, `review_progress.sh sources` path regex and the strict-mode message. `_bookkeeping.sh` unchanged: its `issue-N/*` already covers the subfolder (asserted). `progress_read.py` dropped from step 2 (no path check there; finding 3).
- Marker `issue=N repo=<owner/repo|none> ref=... commit=...`; from a package worktree a copy is read only when `repo=` is the manifest's repository (repo=none and the old form refused there). New `records_ref_check` (no gh): copy shape, issue and repository (origin slug, manifest, or none).
- Issue-level GraphQL NOT_FOUND with `nameWithOwner` equal to the repository: exit 3; repository-level NOT_FOUND, other errors, empty or non-JSON: exit 4.
- `dispatch_phase.sh next --read-from <copy>`: `action=backport`, `read_from=origin/<ref>`; exit 2 without --issue, when the branch has its own progress.md, or the copy fails `records_ref_check`. Without it nothing changes.
- New `records_file.sh <N> [plan|progress] [<dir>]` (command form of records_file). triage-reviews, address-findings, sitrep and run-issue's three hand-built PF lines use it; review-code's text names the lookup (finding 2).
- run-issue step 3: records_ref_file.sh before `next` when the branch has no progress.md; exit 3 plain next, copy → `--read-from`, exit 4 stop offering retry or "start as new work here" (route change for every new issue's first start stated), exit 1 stop. `backport` token: a stop offering start as new work; says the last part of 520 adds the step (findings 1, 5). Step 13 paragraph and token list updated.
- docs/design.md Review loop and timeline: backport folder, the read-before-next, `--read-from`, the exit-4 route change, backport as a stop until the last part. No design change log exists any more (#734), so no entry. CI rule (finding 4) left for 2b.
- Tests: fixtures for next --read-from (backport, own file, other issue/repository, old marker, no gh call and no fetch with a logging gh stub and a missing origin), backport records_dir/writers, gate on a backport branch, marker/NOT_FOUND/records_ref_check cases, records_file.sh; test_records_ref_fallback's grep replaced; test_package_issue_loop counts the new step-3 where block.

Suites run (each alone, SKIP=validate-script-tests on commits):
- test_resolve_work_plans_dir.sh: 127 passed, 0 failed
- test_records_ref_fallback.sh: 156 passed, 0 failed
- test_dispatch_phase.sh: 264 passed, 0 failed
- test_merge_pr_gate.sh: 262 passed, 0 failed
- test_records_file.sh: 11 passed, 0 failed
- test_package_issue_loop.sh: 243 passed, 0 failed (3 failed before the suite was updated for the new block)
- test_skill_paths.sh: 321 passed, 0 failed (4 failed before skill text was fixed to `<worktree>/.agent/...`)
- test_address_findings.sh 24/0; test_checkpoint_269.sh 43/0; test_cross_model_review.sh 891/0; test_gh_create_pr.sh FAIL: 0; test_issue_review_entry.sh 6/0; test_merge_pr_root_resolution.sh 6/0; test_merge_pr.sh 187/0; test_merge_pr_skill.sh 294/0; test_plan_correlation.sh 18/0; test_progress_append.sh 23/0; test_project_documents.sh 204/0; test_project_file.sh 954/0; test_project_registry.sh 429/0; test_records_sandbox.sh 146/0; test_records_write_gate.sh 68/0; test_review_code_convergence.sh 54/0; test_ros2_colcon.sh 1924/0; test_sitrep_carried.sh 78/0; test_triage_reviews_integration.sh 70/0; test_user_tier_guard.sh 72/0; test_worktree_create.sh FAIL: 0; test_worktree_main_root.sh 250/0

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 07:16 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-520 at `df63b60d`
**Base**: origin/main
**Depth**: Deep (reason: ~1230 lines across 24 files, governance files touched (skills, docs/design.md), merge gate change)
**Must-fix**: 3 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 3 must-fix; first round always re-reviews after fixes

Part 2a reviewed against the plan's steps 1-8 and the owner's plan checkpoint (2026-12-10 06:34): directions 1, 2, 3 and 5 are met; 4 (the CI rule) belongs to 2b. Specialists: shellcheck (clean), governance, plan drift, Claude adversarial, gemini and codex (both complete).

### Findings
- [x] (must-fix) `next --progress <missing file> --issue N --read-from <copy>`: `from_dir=$(dirname "$progress")` is usually a missing folder, so `_wpd_records_repo` answers `none` and every valid `repo=owner/repo` copy is refused (reproduced; tests cover only the `--issue` form with a non-GitHub origin); nothing checks `--progress` is the issue's records file either. Take the checkout top / nearest existing ancestor, require the path `records_file` names, add a github.com-origin test — `.agent/scripts/dispatch_phase.sh:972-980`
- [x] (must-fix) Merge gate fails open: when `records_dir` refuses on a backport branch (e.g. a working-tree symlink at the backport folder), `_gate_rel_dir` silently falls back to `issue-N/` and the gate reads the source's committed timeline, against the gate's "the working copy cannot change what it reads" rule; `_gate_rtop` also not canonicalized. Derive the backport folder from `PR_BRANCH` (string only) or refuse — `.agent/scripts/merge_pr.sh:1396-1403`
- [x] (must-fix) run-issue step 3 runs `(cd "$D" && $WS_ROOT/.agent/scripts/records_ref_file.sh ...)`; with the `WS_ROOT=.` fallback the relative path is looked up inside `$D` (exit 127, not in the routing). Make WS_ROOT absolute before the cd and quote it — `.claude/skills/run-issue/SKILL.md:390`
- [x] (suggestion) `records_dir` claims every `feature/issue-N-backport-*` branch, including an ordinary description such as `backport-fix-docs`; state the reserved form where branch naming is documented now, not only in 2b's worktree_create check — `.agent/scripts/_resolve_work_plans_dir.sh:696`
- [x] (suggestion) Base slug: `/`→`-` maps `ros/jazzy` and `ros-jazzy` to one folder, and case is kept in the folder while ignored in the match; slice by the fixed prefix length too (lowercasing can change length) — `.agent/scripts/_resolve_work_plans_dir.sh:695-698`
- [x] (suggestion) review-plan and plan-task still hand-build `issue-<N>/plan.md`, which disagrees with `records_file plan` on a backport branch — `.claude/skills/review-plan/SKILL.md:218-241`
- [x] (suggestion) NOT_FOUND classifier runs whatever gh's exit status and treats a missing `issue` key as null; require gh exit 1 and an explicit `"issue": null`, as documented — `.agent/scripts/_resolve_work_plans_dir.sh:1068-1092`
- [x] (suggestion) `records_ref_check` accepts `ref=origin/` (empty branch), and `next --read-from` accepts a `plan.md` copy — `.agent/scripts/_resolve_work_plans_dir.sh:872`, `.agent/scripts/dispatch_phase.sh:1019`
- [x] (suggestion) Every non-GitHub origin shares `repo=none`, so a copy from one local origin passes for another with the same issue number; bind the marker to the origin or refuse unbound copies for routing — `.agent/scripts/_resolve_work_plans_dir.sh:827`
- [x] (suggestion) `--read-from` header says it answers backport "after --pr merged (row 1)"; say "for every --pr but merged (row 1 first)" — `.agent/scripts/dispatch_phase.sh:133`

## Implementation
**Status**: complete
**When**: 2026-12-10 07:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-520 at `ade9d550`
**Addressed**: Local Review (Pre-Push) at `df63b60d` (2026-12-10 07:16 -05:00)
**Commits**: 60e7388c, 896cf9fa, 08843940, 3316b401, 2db66f3a, dd874038, ade9d550

### Actions
- [x] (must-fix) next --progress <missing> --read-from: the checkout is the nearest existing folder of --progress, --progress must be the file records_file names, github.com-origin test added — `.agent/scripts/dispatch_phase.sh`
- [x] (must-fix) merge gate: the backport folder comes from PR_BRANCH alone (records_backport_sub), and the working-copy read refuses a symlink anywhere on the timeline's path; test bp-4 (symlinked backport folder) — `.agent/scripts/merge_pr.sh`
- [x] (must-fix) run-issue step 3: records_ref_file.sh by an absolute WS_ROOT, quoted; package-loop test runs the block with WS_ROOT=. — `.claude/skills/run-issue/SKILL.md`
- [x] (suggestion) backport- branch form reserved, stated in WORKTREE_GUIDE.md, docs/design.md and the resolver header (AGENTS.md branch-naming line not edited: instruction file, ask first) — `.agent/WORKTREE_GUIDE.md`
- [x] (suggestion) base slug: lower case, / as ~ (no branch name has ~), prefix sliced at its fixed length; records_backport_sub shared by records_dir and the gate — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) review-plan --issue form and plan-task path text go through records_file.sh; Plan field template no longer hand-built — `.claude/skills/review-plan/SKILL.md` (deferred in part: the PR-number form still reads issue-<issue>/plan.md at the PR head, since it has no checkout of the head branch for the lookup; whether a backport PR carries a plan is 2b's backport step)
- [x] (suggestion) NOT_FOUND needs gh exit 1 and an explicit "issue": null — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) records_ref_check needs a branch after origin/; next --read-from takes only a progress.md copy — `.agent/scripts/_resolve_work_plans_dir.sh`, `.agent/scripts/dispatch_phase.sh`
- [x] (suggestion) a non-GitHub origin's copy is bound to origin (repo=origin-<git hash of its URL>); repo=none refused for routing and by the package gate — `.agent/scripts/_resolve_work_plans_dir.sh`
- [x] (suggestion) --read-from header: "for every --pr but merged (row 1, done, is decided first)" — `.agent/scripts/dispatch_phase.sh`

### Suites (each run on its own)
test_checkpoint_269 43/0; test_cross_model_review 891/0; test_dispatch_phase 271/0; test_gh_create_pr 131/0; test_merge_pr_gate 263/0; test_merge_pr_root_resolution 6/0; test_merge_pr 187/0; test_merge_pr_skill 294/0; test_package_issue_loop 244/0; test_project_documents 204/0; test_project_file 954/0; test_project_registry 429/0; test_records_file 11/0; test_records_ref_fallback 162/0; test_records_sandbox 146/0; test_records_write_gate 68/0; test_resolve_work_plans_dir 130/0; test_review_code_convergence 54/0; test_ros2_colcon 1924/0; test_sitrep_carried 78/0; test_skill_paths 321/0; test_user_tier_guard 72/0; test_worktree_create 135/0; test_worktree_main_root 250/0; test_address_findings 24/0; test_issue_review_entry 6/0; test_plan_correlation 18/0; test_progress_append 23/0; test_triage_reviews_integration 70/0. New tests were checked to fail on the pre-fix code (dispatch_phase 3, records_ref_fallback 7, package_issue_loop 1, merge_pr_gate bp-4).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 07:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-520 at `08c9a968`
**Base**: origin/main
**Depth**: Deep (reason: ~1485 lines across 27 files, governance files touched (skills, docs/design.md), merge gate change)
**Must-fix**: 0 | **Suggestions**: 6
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

All three round-1 must-fix findings and the seven suggestions are fixed as the fix pass says (read in fd546ebc..ade9d550): next --read-from takes the nearest existing folder and requires records_file's path; the gate takes the backport folder from PR_BRANCH via records_backport_sub and refuses a symlink on the timeline's path; run-issue step 3 uses an absolute, quoted WS_ABS. The review-plan PR-number form's deferral to 2b is accepted. Specialists: shellcheck (non-test scripts clean; test files only show the suites' existing SC2319 pattern), governance, plan drift, Claude adversarial, gemini and codex (both complete). Suites rerun: test_resolve_work_plans_dir 130/0, test_dispatch_phase 271/0, test_merge_pr_gate 263/0, test_records_ref_fallback 162/0, test_records_file 11/0, test_package_issue_loop 244/0.

### Findings
- [x] (suggestion) Origin binding hashes the URL as configured: a relative origin (`../x.git`) hashes alike in clones that point at different repositories, a token in an https URL changes it, and `git hash-object` follows the cwd repository's object format; hash the credential-stripped URL with a relative path made absolute against the checkout, with a fixed hash (claude adversarial, codex) — `.agent/scripts/_resolve_work_plans_dir.sh:802`
- [x] (suggestion) records_ref_file step 1 takes a symlinked backport folder (e.g. backport-jazzy -> .) as the branch's own timeline, so `next` routes on the source timeline; the gate refuses this case, the shared lookup does not (codex, gemini) — `.agent/scripts/_resolve_work_plans_dir.sh:980`
- [x] (suggestion) A closed issue ends run-issue at step 2, before step 3's read-before-next, and a merge with `Closes #N` closes it, so the usual backport case never reaches the `backport` stop; 2b's plan should say where a closed issue enters (codex) — `.claude/skills/run-issue/SKILL.md:342`
- [x] (suggestion) `next --read-from` answers backport for any matching copy, including a stale branch of an open issue whose base predates the merged timeline; the stop could say so, or check whether the copy's ref is the branch's own base (codex) — `.agent/scripts/dispatch_phase.sh:1044` (deferred: the stop now says next cannot tell a branch for another base from one cut before the merge and asks the owner, whose 'start as new work here' covers a later part or stale branch; checking the branch's own base needs the base, which next cannot know without gh)
- [x] (suggestion) `_wpd_ref_marker_repo_ok` compares `none` case-sensitively, so a hand-written `repo=NONE` passes when the checkout has no origin; compare lower-cased (gemini) — `.agent/scripts/_resolve_work_plans_dir.sh:869`
- [x] (suggestion) step 3 runs `mktemp -d` before WS_ABS, so a failed cd leaves the folder; compute WS_ABS first (gemini) — `.claude/skills/run-issue/SKILL.md:388`

## Checkpoint
**Status**: complete
**When**: 2026-12-10 07:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 2 approved with 0 must-fix, but suggestions 1, 2, 5 and 6 are cheap fixes for silent wrong reads or leftovers; Quality Standard: fix before publishing)
**After**: publish
**Decision**: address

Address suggestions 1 (origin hash from the URL as written: relative URLs, tokens, hash format), 2 (records_ref_file treats a symlinked backport folder as the branch's own timeline), 5 (repo=NONE passes a case-sensitive check), 6 (temp folder left when cd fails). Suggestion 4 (a stale branch of an open issue offered a backport): fix if cheap, else record why the "start as new work here" choice covers it. Suggestion 3 (a closed issue stops at run-issue step 2 before the backport check) is input for 2b's plan: note it in the plan's 2b section, no code in 2a.

## Implementation
**Status**: complete
**When**: 2026-12-10 08:07 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-520 at `9a5df933`
**Addressed**: Local Review (Pre-Push) at `08c9a968` (2026-12-10 07:54 -05:00)
**Commits**: 74d51d4c, c73a5e54, 9bcadf58, 656e275f, 401c0a4a, 9a5df933

As the checkpoint of 2026-12-10 07:55 asked: suggestions 1, 2, 5 and 6 fixed, each with a test that fails on the old code (checked by running the suites against the previous helper and SKILL.md: 4, 4 and 2 failures); 4 answered in the stop's text, its code check deferred; 3 written into the plan's 2b section only.

### Actions
- [x] Origin binding: origin's URL with the userinfo of a `<scheme>://` URL dropped and a local path made absolute against the checkout's top folder, hashed with SHA-256 (sha256sum, else shasum -a 256) whatever the repository's object format — `.agent/scripts/_resolve_work_plans_dir.sh` (`_wpd_origin_url_key`, `_wpd_sha256`, `_wpd_origin_binding`); tests in `test_resolve_work_plans_dir.sh` (`test_origin_binding`), expectations updated in `test_dispatch_phase.sh` and `test_records_ref_fallback.sh`
- [x] records_ref_file step 1 refuses (exit 1) a local timeline reached through a symlink on its path from the checkout's top (a backport folder linked to `.`, or a linked progress.md), as the merge gate does — `.agent/scripts/_resolve_work_plans_dir.sh` (`_wpd_link_on_way`); tests in `test_records_ref_fallback.sh`
- [x] Step 3 of run-issue makes WS_ROOT absolute before `mktemp -d`, so a stop there leaves no folder behind — `.claude/skills/run-issue/SKILL.md`; test in `test_package_issue_loop.sh`
- [x] `repo=none` is compared without regard to case, so `repo=NONE` with no origin is refused — `.agent/scripts/_resolve_work_plans_dir.sh` (`_wpd_ref_marker_repo_ok`); test in `test_dispatch_phase.sh`
- [x] A stale or earlier-cut branch offered a backport — `.agent/scripts/dispatch_phase.sh:1044` (deferred: the backport stop in run-issue now says `next` cannot tell a branch for another base from one cut before the merge and asks the owner, whose "start as new work here" covers a later part or a stale branch; checking the branch's own base needs that base, which `next` cannot know without gh)
- [x] A closed issue ends run-issue at step 2 before the backport check — `.agent/work-plans/issue-520/plan.md` step 11 (text only, input for 2b's plan; no code in 2a)

### Suites run
- test_resolve_work_plans_dir.sh: === Results: 137 passed, 0 failed ===
- test_records_ref_fallback.sh: === Results: 167 passed, 0 failed ===
- test_dispatch_phase.sh: test_dispatch_phase: 272 passed, 0 failed
- test_package_issue_loop.sh: test_package_issue_loop: 246 passed, 0 failed
- test_skill_paths.sh: test_skill_paths: 321 passed, 0 failed
- the other suites naming `_resolve_work_plans_dir.sh`: test_cross_model_review 891/0, test_records_sandbox 146/0, test_merge_pr_skill 294/0, test_gh_create_pr PASS 131 FAIL 0, test_project_file 954/0, test_worktree_create PASS 135 FAIL 0, test_merge_pr_gate 263/0, test_merge_pr 187/0, test_ros2_colcon 1924/0/0 skipped, test_records_write_gate 68/0

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 08:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-520 at `8e672a44`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Narrow check of the six fix commits after round 2 (74d51d4c..9a5df933); cross-model skipped (round-3 convergence check, per handoff). Origin key: userinfo is dropped only from the authority part (an @ in the path is kept), scp form kept as written, a relative path made absolute against the checkout top (where records_ref_file's own fetch runs), SHA-256 via sha256sum/shasum independent of object format; write side (`_wpd_rrf_copy` with `$top`) and read side (`_wpd_records_repo` with `$dir`) normalise through the same toplevel. `_wpd_link_on_way` compares against the same `git rev-parse --show-toplevel` that records_root builds local_path from, so the prefix always matches; no tracked symlinks under .agent, so no legitimate checkout is refused. `${mrepo,,}` and step 3's WS_ABS-before-mktemp are correct; the backport stop text and plan 2b note read clearly. shellcheck clean; suites rerun here: test_resolve_work_plans_dir 137/0, test_records_ref_fallback 167/0, test_dispatch_phase 272/0, test_package_issue_loop 246/0. A scratch-repo probe of git's relative-URL resolution was denied by the permission classifier and not run; judged from the code instead.

### Findings
- [ ] (suggestion) With no SHA-256 tool, `_wpd_origin_binding` returns 1 but the copy callers use `${repo:-$(_wpd_origin_binding "$top")}`, so the copy is still written (exit 0) with `repo=none` and refused later as "bound to nothing"; fail the copy (exit 4/1) when the binding fails — `.agent/scripts/_resolve_work_plans_dir.sh:1168,1312`

## Checkpoint
**Status**: complete
**When**: 2026-12-10 08:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, 0 must-fix; the one suggestion, no SHA-256 tool, already fails closed, and sha256sum ships with coreutils)
**After**: publish
**Decision**: publish

## Integrated Review
**Status**: complete
**When**: 2026-12-10 08:13 -05:00
**By**: Claude Code Agent (opus)
**Reviews-read**: none

**PR**: #747 at `813fc09`
**Sources**: 2 (Local Review (Pre-Push) @ `8e672a4` (covers 813fc09 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments; no check-runs on the head (the workspace runs no CI on pull requests). Rounds 1 and 2's findings are all ticked; round 3 carries one open suggestion, confirmed against the code: at `_resolve_work_plans_dir.sh:1168,1312` the command substitution inside `${repo:-...}` drops `_wpd_origin_binding`'s exit status, so with no SHA-256 tool the copy is written and exits 0 with `repo=none` (the ERROR line is printed, but the exit says success). Downstream it fails closed (`_wpd_ref_marker_repo_ok` refuses `repo=none`), but the later refusal names the wrong cause ("bound to no repository or origin"). Low impact (sha256sum ships with coreutils), small fix; kept open rather than dismissed.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `8e672a4`) With no SHA-256 tool the copy callers still write the copy with `repo=none` and exit 0; compute the binding before `_wpd_rrf_copy` and return 4 when it fails, with a test that hides sha256sum/shasum — `.agent/scripts/_resolve_work_plans_dir.sh`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-10 08:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one open suggestion: a lost exit status writes a copy that is later refused for the wrong reason; small fix with a test, Quality Standard)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-10 08:20 -05:00
**By**: Claude Code Agent (opus)

**PR**: #747 at `46e16f0`
**Addressed**: Integrated Review at `813fc09` (2026-12-10 08:13 -05:00)
**Commits**: 46e16f0

### Actions
- [x] With no SHA-256 tool the copy was written with `repo=none` and exit 0: the binding is now computed first (`_wpd_rrf_binding`) at both copy sites; on failure records_ref_file names sha256sum/shasum on stderr, writes nothing and returns 4. New test hides both tools behind a PATH of links (fails 3 checks on the old code) — `.agent/scripts/_resolve_work_plans_dir.sh`, `.agent/scripts/tests/test_records_ref_fallback.sh`

### Suites
- test_records_ref_fallback.sh: === Results: 172 passed, 0 failed ===
- test_resolve_work_plans_dir.sh: === Results: 137 passed, 0 failed ===
- test_cross_model_review.sh: 891 passed, 0 failed; test_dispatch_phase.sh: 272 passed, 0 failed; test_merge_pr_skill.sh: 294 passed, 0 failed; test_package_issue_loop.sh: 246 passed, 0 failed; test_gh_create_pr.sh: PASS 131 FAIL 0; test_project_file.sh: 954 passed, 0 failed; test_merge_pr.sh: 187 passed, 0 failed; test_records_sandbox.sh: 146 passed, 0 failed; test_records_write_gate.sh: 68 passed, 0 failed; test_merge_pr_gate.sh: 263 passed, 0 failed; test_worktree_create.sh: PASS 135 FAIL 0; test_ros2_colcon.sh: 1924 passed, 0 failed, 0 skipped

## Local Review
**Status**: complete
**When**: 2026-12-10 08:21 -05:00
**By**: Claude Code Agent (opus)
**Verdict**: approved

**PR**: #747 at `a6ce7dcb`
**Depth**: Standard (reason: round 3 convergence check per handoff; scope commit 46e16f09 and its test)
**Must-fix**: 0 | **Suggestions**: 0

Narrow check of 46e16f09: both copy paths in `_wpd_records_ref_file` now compute the binding through `_wpd_rrf_binding` before `_wpd_rrf_copy`, returning 4 with nothing written when `_wpd_origin_binding` fails (its only failure is the missing SHA-256 tool; no origin still yields `none` with exit 0, unchanged). `bind` is declared local; exit 4 is already a documented records_ref_file exit. Verified: test_records_ref_fallback.sh 172 passed, 0 failed (the five new no-SHA-256 checks included); shellcheck --severity=warning clean on both files. Cross-model skipped (round-3 convergence check, per handoff). Commits after it (a6ce7dcb) touch progress.md only.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-10 08:22 -05:00
**By**: Claude Code Agent (opus)
**Reviews-read**: none

**PR**: #747 at `a4eecaf`
**Sources**: 2 (Local Review @ `a6ce7dcb` (covers a4eecaf via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments; no check-runs on the head (the workspace runs no CI on pull requests). The one open finding from the Integrated Review at `813fc09` (with no SHA-256 tool the copy was written with `repo=none` and exit 0) is fixed by 46e16f0 and confirmed against the code: both copy sites in `_wpd_records_ref_file` (`_resolve_work_plans_dir.sh:1169,1315`) now call `_wpd_rrf_binding` before `_wpd_rrf_copy` and return 4 with nothing written when the binding fails. test_records_ref_fallback.sh re-run here: 172 passed, 0 failed. The Local Review at `a6ce7dcb` approved it with 0 findings; the only stale entry with an open box (Local Review (Pre-Push) @ `8e672a4`) is that same finding, now fixed. No open findings.

### Findings

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-10 08:24 -05:00
**By**: Claude Code Agent (opus)
**Verdict**: changes-requested

**PR**: #747 at `70dc10a`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 5

### Findings
- [x] (must-fix) The symlink refusal is only in records_ref_file and the merge gate: records_file / records_file.sh (so run-issue step 3's `[[ -f "$PF" ]]`, every reader and writer) follow a backport-<slug> folder linked to its parent, so the source timeline routes the backport while the gate refuses the same path; the PR body says "the lookup" refuses it — `.agent/scripts/_resolve_work_plans_dir.sh:744`
- [x] (suggestion) Merge gate's issue parse is greedy: `feature/issue-520-backport-jazzy-issue-42` parses as issue 42 (verified with the sed); match the owning `feature/issue-<N>` form first — `.agent/scripts/merge_pr.sh:865`
- [x] (suggestion) A package worktree's owning checkout is picked by an exact `feature/issue-<N>` branch match (issue_checkout_of, merge_pr.sh package lookup), so a package backport branch has no owning checkout; nothing creates one in 2a, so 2b must handle it — `.agent/scripts/_resolve_work_plans_dir.sh:351`
- [x] (suggestion) `next --progress ... --read-from` drops the owner/repo of `--issue owner/repo#N` and binds the copy to the --progress checkout's repository; check the named repository matches — `.agent/scripts/dispatch_phase.sh:983`
- [x] (suggestion) Lower-casing the base folds `Jazzy` and `jazzy` into one folder (a documented trade-off; reject or encode a case-only clash if it matters) — `.agent/scripts/_resolve_work_plans_dir.sh:707` (deferred: host direction: leave; folding Jazzy and jazzy is the documented trade-off (records_backport_sub header, design.md))
- [x] (suggestion) Step 3 passes `--project` to `where` but not to `next`; pass the same project option to both — `.claude/skills/run-issue/SKILL.md:421`

## Implementation
**Status**: complete
**When**: 2026-12-10 08:45 -05:00
**By**: Claude Code Agent (opus)

**PR**: #747 at `f543dd30`
**Addressed**: Local Review at `70dc10a` (2026-12-10 08:24 -05:00)
**Commits**: f60d3b21, 2e95da9f, 78ac73c9, a764a20c, f543dd30

### Actions
- [x] (must-fix) records_dir and records_file (so records_file.sh, resolve_work_plans_dir, run-issue step 3, every reader and writer) refuse a symlink on the way from the checkout's top folder, one helper `_wpd_refuse_link_on_way` over `_wpd_link_on_way`, which records_ref_file and the merge gate now share; tests: a backport-jazzy folder linked to issue-9 refused by records_file.sh and by next (both fail on the old code); write-gate suites now expect the lookup's refusal and check `records_path --write` on each shape directly — `.agent/scripts/_resolve_work_plans_dir.sh`, `.agent/scripts/merge_pr.sh`
- [x] (suggestion) Merge gate matches the owning `feature/issue-<N>` form first; test bp-5 (`feature/issue-7-backport-jazzy-issue-42` reads as 7; fails on the old parse) — `.agent/scripts/merge_pr.sh:865`
- [x] (suggestion) Package backport branch's owning checkout recorded as a 2b input in the plan's step 9 — `.agent/work-plans/issue-520/plan.md`
- [x] (suggestion) `next --progress --read-from` refuses `--issue owner/repo#N` naming another repository than the checkout's; tests both ways — `.agent/scripts/dispatch_phase.sh`
- [x] (suggestion) Lower-casing the base — `.agent/scripts/_resolve_work_plans_dir.sh:707` (deferred: host direction, the documented trade-off)
- [x] (suggestion) run-issue step 3 passes `next` the same `--type`/`--project` as `where` — `.claude/skills/run-issue/SKILL.md`

### Suites
- test_dispatch_phase: 276 passed, 0 failed
- test_merge_pr_gate: 264 passed, 0 failed
- test_records_write_gate: 74 passed, 0 failed
- test_records_ref_fallback: 172 passed, 0 failed
- test_resolve_work_plans_dir: 137 passed, 0 failed
- test_records_sandbox: 146 passed, 0 failed
- test_package_issue_loop: 246 passed, 0 failed
- test_worktree_create: PASS 135, FAIL 0
- test_merge_pr: 187 passed, 0 failed; test_merge_pr_skill: 294 passed, 0 failed; test_merge_pr_root_resolution: 6 passed, 0 failed
- test_checkpoint_269 43/0; test_cross_model_review 891/0; test_gh_create_pr PASS 131 FAIL 0; test_project_documents 204/0; test_project_file 954/0; test_project_registry 429/0; test_review_code_convergence 54/0; test_ros2_colcon 1924/0; test_sitrep_carried 78/0; test_skill_paths 321/0; test_user_tier_guard 72/0; test_worktree_main_root 250/0

## Local Review
**Status**: complete
**When**: 2026-12-10 08:50 -05:00
**By**: Claude Code Agent (opus)
**Verdict**: approved

**PR**: #747 at `f6d2708e`
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Narrow check of the fixes after the cold read (f60d3b21, 2e95da9f, 78ac73c9, a764a20c, f543dd30). The symlink refusal now sits in records_dir and records_file through `_wpd_refuse_link_on_way`; it walks only the folders below git's top level (physical), so a checkout reached through a symlinked path to its root is not refused (checked by hand: records_file.sh 520 from a symlink to this worktree, and records_path --write on the result, both pass; test_records_write_gate's "linked parent folder of its worktree: allowed" covers it). No `.agent` or `.agent/work-plans` symlink exists in the main checkout or any worktree, and no script creates one. The merge gate's walk is the same walk over `_gate_wt/_gate_rel`. The write gate keeps its own coverage: gate_refused checks `records_path --write` on each link shape, and the dangling-link "cannot be resolved" case stays. The owning `feature/issue-<N>` parse is matched first (bp-5); `next --read-from` compares `--issue owner/repo#N` against `_wpd_records_repo` (case ignored); run-issue step 3 and the plan text match the findings. Verified: test_dispatch_phase 276/0, test_merge_pr_gate 264/0, test_records_write_gate 74/0, test_package_issue_loop 246/0, test_worktree_create FAIL 0, test_records_ref_fallback 172/0, test_resolve_work_plans_dir 137/0 (run with 4 jobs); shellcheck --severity=warning clean on the three changed scripts (the test files carry the suite's existing SC2319 idiom only). Cross-model skipped (round-3 convergence check, per handoff).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-10 08:51 -05:00
**By**: Claude Code Agent (opus)
**Reviews-read**: none

**PR**: #747 at `bd6ab43`
**Sources**: 2 (Local Review @ `f6d2708e` (covers bd6ab43 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No pull-request reviews or conversation comments; no check-runs on the head (the workspace runs no CI on pull requests). The cold read (Local Review @ `70dc10a`, codex) raised 1 must-fix and 5 suggestions; the Implementation at `f543dd30` addressed all six (the case-folding suggestion deferred by host direction as the documented trade-off) and every box is ticked. Spot-checked against the code: records_dir and records_file call `_wpd_refuse_link_on_way` (`_resolve_work_plans_dir.sh:732,761`); merge_pr.sh matches the owning `feature/issue-<N>` form first (`merge_pr.sh:857-867`). The Local Review @ `f6d2708e` approved with 0 findings; bd6ab43 adds only progress.md. The only stale entry with an open box (Local Review (Pre-Push) @ `8e672a4`) was ruled fixed in the Integrated Review at `a4eecaf`. No open findings.

### Findings

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-10 15:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge
**Owner's words**: merged PR 747 himself on GitHub (2026-12-10 20:39 UTC), then "yes, start 2b"

Recorded after the fact: the merge went around merge_pr.sh, so the gate wrote no  record; the worktree and the local branch were cleaned up by hand and recreated from main.

## Checkpoint
**Status**: complete
**When**: 2026-12-10 15:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan.md changed since its last review, d9f1c8b9 → f543dd30: three 2b inputs were added during 2a; step 13 allows only revise)
**After**: plan
**Decision**: revise

Refresh the 2b part against main as merged (2a's records_file.sh, records_backport_sub, the ~ slug, the symlink helper) and fold in the three inputs now in the plan: a closed issue stops at run-issue step 2 before the backport check; a stale branch of an open issue can't be told from a backport without gh; a package worktree's owning checkout must be on exactly feature/issue-<N>. Keep the owner-approved CI rule ("CI ran" = at least one check, all succeeded; backport variants of the --no-wait / ci_wait=never refusals; never-registered and timeout tested) and review-plan's PR-number form, deferred from 2a.

## Plan Authored
**Status**: complete
**When**: 2026-12-10 15:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-520/plan.md` at `354d521d`

Part 2b revision after 2a merged (PR 747, marked delivered); 2b's PR says "Closes #520". Re-cited against main (records_backport_sub with the ~ slug, records_dir/records_file, the symlink helper, next --read-from, merge_pr.sh Step 1 at 1161, CI results at 2639-2681). Inputs decided: package worktrees get one owning_branch_of rule (header backport=<base>) used by issue_checkout_of and merge_pr.sh 1028/1593; a closed issue enters the backport route only on the owner's /run-issue N --backport <base> or from a backport branch; a stale branch is left to the owner's answer at the backport stop, backed by backport.sh refusing a source already in the base (next stays gh-free). review-plan's PR-number form stops on a backport PR (no plan of its own). CI rule kept as approved; no owner question, no AGENTS.md change.

## Plan Review
**Status**: complete
**When**: 2026-12-10 15:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #520 — The review loop cannot backport a merged fix to a second branch
**Plan**: `.agent/work-plans/issue-520/plan.md` at `354d521d`
**Branch**: `feature/issue-520`

Fifth plan review: part 2b revision after PR 747 merged. Branch is on top of origin/main (c9a0dd8d); citations re-checked there.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, steps 1-9; large but one kind of work, already split from 2a. |
| Issue alignment | Needs work | Serves: "Quality of the work and Trust, control and information ..., under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`" (both anchors exist). The closed-issue entry as written does not reach the backport step (finding 1). |
| File targeting | Needs work | Package backport creation path not covered (finding 2). |
| Consequences | Good | Table covers next rows, owning branch, review-plan, merge_pr Step 1/CI, worktree scripts, ADR-0013. |
| Principle alignment | Good | owning_branch_of is the simple one-rule fix; tests named per step; design sections named. |
| ADR compliance | Good | 0013 addendum, 0017 design, 0002 worktree, 0010. |
| ROS conventions | N/A | Workspace plan. |

Citations checked against main and accurate: `_resolve_work_plans_dir.sh` 356 (issue_checkout_of), 706 records_backport_sub, `merge_pr.sh` 340, 1028, 1161-1167, 1251, 1593, 2162, 2639/2656, 2642/2674, 2647/2681, 2663-2678, `dispatch_phase.sh` 1044-1060, `_worktree_helpers.sh` 446, `progress_read.py` 67, review-plan 159/470, run-issue 342 and 1438-1449, roadmap 68. merge_pr.sh merges with `--merge` (2859), so the "--merge sources only" rule covers this workspace's own merges.

CI rule vs the owner's checkpoint (2026-12-10 06:34): wording matches ("at least one check registered on the target commit and every one succeeded"; backport variants of the --no-wait/ci_wait=never texts; never-registered and timeout tested). The excluded review check-run is already dropped before classification (`_ci_poll_state`, 2324-2333), which settles cost (e). One gap, finding 3.

### Findings

1. **[Issue alignment / must-fix] The closed-issue entry does not reach the backport step.** (a) Step 2 sends only an open issue to the PR probe; "goes on to step 3" on a closed issue skips it, so `next` gets no `--pr` answer for the backport rows (step 4 needs `--pr open|none|draft|merged`). Say the closed-with-`--backport` case runs the PR probe too. (b) Step 1 would create or enter the ordinary `feature/issue-N` worktree; recreated from the default branch after a `--merge`, it carries the merged `issue-N/progress.md`, so step 3 sees an own timeline and never answers `backport`. (c) Both start-task (`worktree_create.sh --backport`, step 1) and `backport.sh` ("Creates the worktree") are said to make the backport worktree. Spell out: with `--backport <base>`, step 1 enters the backport worktree if it exists (the resume; `find_worktree_by_issue` cannot find it, so the resume also needs `--backport`) and otherwise goes straight to the backport step, where `backport.sh` alone creates it; the owner is then asked only which PR (the base is given). The plan's test ("with it, it reaches backport.sh") should exercise that path, not only step 2.
2. **[File targeting / must-fix] Package backport worktree creation is unspecified.** A package worktree's branches come from the adapter's `worktree_repos` (`worktree_create.sh` 946-972: "this script never decides that itself"), which names the owning entry `feature/issue-N` and siblings `feature/<repo>-issue-N`. Step 2 reads `backport=<base>` from the header, but no step says who renames the owning entry to `feature/issue-N-backport-<base>`, starts it from `origin/<base>`, writes `backport=` and `base=<base>` (they must agree: a project pinned to jazzy has `base=jazzy` without being a backport, which is why `backport=` is needed), or what happens to sibling repositories (none, or left on their ordinary branches). Name it in step 1 and the files table, and test it in `test_backport.sh`'s package case.
3. **[Principle alignment / must-fix, small] "Every one succeeded" is not what merge_pr.sh's `success` means today.** `_ci_poll_state` (2339-2362) reports `success` when nothing failed and nothing is pending, so a target whose checks all concluded `skipped` or `neutral` (path filters) passes. The approved words say every check succeeded; for a backport, where CI is the only check, an all-skipped run is no check. State in step 7 that the backport rule needs at least one check with conclusion `success` (or the owner's other reading), and test the all-skipped case. If the implementer wants to keep the existing classifier, that is a question for the owner, since it narrows what he approved.
4. **[Approach / should-fix] A second backport of the same PR to the same base is not caught.** `merge-base --is-ancestor <merge> origin/<base>` only catches a base that merged the source; an earlier backport that already landed (cherry-picks) leaves the merge commit outside the base, so a rerun picks again and ends as a conflict or empty picks. A git-only check is at hand: refuse when `origin/<base>` already has `.agent/work-plans/issue-N/backport-<slug>/` with a `## Backport` entry naming the same Source-PR, or when the backport branch exists on origin. Test it.
5. **[File targeting / should-fix] The worktree glob can still match a backport directory.** `issue-*-<N>` (`_worktree_helpers.sh` 446) matches `issue-workspace-12-backport-v1-12` (base `v1-12`, issue 12), or another issue's backport whose base ends in `-<N>`. Either exclude `*-backport-*` in the loop or refuse such a base, and test it; the plan's "never matches" holds only for bases not ending in `-<digits>`.
6. **[Consequences / note] Other literal `feature/issue-$num` tests.** `dispatch_phase.sh` 886 (only when no `base=` is recorded, which a backport worktree always has) and 932 (adapter lines before creation) need no change if finding 2 records `base=`; say so in step 2 so the "three lookups" count is not read as complete by accident. `worktree_create.sh` 989 is behind `--workflow`, which `--backport` refuses.

### Summary

The owning_branch_of rule, the stale-branch handling (owner's answer plus a git-only refusal, next stays gh-free), review-plan's stop and the CI rule are sound and match the owner's checkpoint in wording. Three must-fix items before implementation: the closed-issue entry as written never reaches the backport step, the package creation path is missing, and "succeeded" needs defining against the current classifier. No goal or scope question for the owner, unless the implementer wants skipped checks to count as success (finding 3).

### Recommended Actions

- [ ] Step 5: closed issue with `--backport` runs the PR probe; step 1 with `--backport` enters an existing backport worktree or goes straight to the backport step; one creator of the backport worktree (finding 1).
- [ ] Step 1/2: package backport creation (owning branch name, start point, `base=` and `backport=`, siblings), with a test (finding 2).
- [ ] Step 7: define "succeeded" (at least one `success`, all-skipped refused) and test it (finding 3).
- [ ] backport.sh: refuse an already-landed backport to the same base (finding 4).
- [ ] Guard the `issue-*-<N>` glob against backport directories (finding 5).

## Checkpoint
**Status**: complete
**When**: 2026-12-10 15:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (plan review: 3 must-fix, 2 should-fix; all mechanism, no scope change)
**After**: plan
**Decision**: revise

Address every Plan Review finding:
1. Closed-issue entry: specify one path that reaches the backport step: who creates the backport worktree (one place only), how step 1 avoids recreating the ordinary feature/issue-N worktree, how step 2's PR probe is supplied for a closed issue, and how a resume finds the backport directory.
2. Package backport creation: name the step that names the owning branch feature/issue-N-backport-<base> from origin/<base>, writes backport= and a matching base= in the header, and what happens to sibling repositories.
3. CI rule (host decision, listed for the owner's veto): "CI ran and passed" means at least one check concluded success, and no check concluded anything but success, skipped or neutral (failure, cancelled, timed out, action required, stale, still pending all refuse). Skipped and neutral neither count toward the one nor block. Tests: all-skipped refused, success+skipped passes, one failure refused.
4. Refuse a second backport of the same source PR to the same base (git-only: origin/<base> already holds the backport records folder or the branch exists).
5. Make the worktree glob unambiguous when the base ends in -<N>.
6. Step 2 states that a backport worktree always records base=, which keeps dispatch_phase.sh's other exact-branch checks (886, 932) correct; add a test that pins it.

## Plan Authored
**Status**: complete
**When**: 2026-12-10 16:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-520/plan.md` at `fbafec75`

Part 2b revised for the fifth plan review's six items. (1) `/run-issue N --backport <base>` is the one way in for a closed issue and for a resume: step 1 enters the backport worktree via `where --backport` or makes none (no ordinary feature/issue-N), step 2 probes `--head feature/issue-N-backport-<base>` for open and closed alike, step 3 goes straight to `backport.sh`, the only creator. (2) A package backport keeps only the owning entry, renamed to the backport branch from origin/<base>, with base= and backport= (must agree); siblings dropped. (3) Host decision, listed for the owner's veto: CI passes on at least one `success` and nothing but success/skipped/neutral; `_ci_poll_state` gains `no-success`, ordinary PRs unchanged. (4) Duplicate backport refused with git only (records folder on origin/<base> naming the same Source-PR, or the branch exists). (5) `find_worktree`/`find_worktree_by_issue` skip backport worktrees by header or branch, not name. (6) dispatch_phase.sh 886/932 named as unreached, pinned by a test.

## Plan Review
**Status**: complete
**When**: 2026-12-10 16:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #520 — The review loop cannot backport a merged fix to a second branch
**Plan**: `.agent/work-plans/issue-520/plan.md` at `fbafec75`
**Branch**: `feature/issue-520`

Sixth plan review: part 2b after the fifth review's six items (Checkpoint 2026-12-10 15:58, revise). Citations checked against main (c9a0dd8d).

### The six checkpoint items

1. Closed-issue entry: resolved in steps 1-3 (one creator, `backport.sh`; `where --backport`; probe on `--head feature/issue-N-backport-<base>` for open and closed). New gap in finding 1 below: `next` and `check-exit` still find the worktree by issue.
2. Package creation: resolved (owning entry only, renamed, from `origin/<base>` via `OWN_STARTED_FROM_BASE` 1218, `base=` and `backport=` must agree, siblings dropped, `--package-repos` for another repository refused).
3. CI rule: resolved. `no-success` is computed after the excluded run is dropped (2324-2333); the listed readers (2518, 2534, 2568, 2607/2654) are the complete set. The bookkeeping walk at 2534-2535 switches only on `success|failed`, so the ordinary-PR mapping must apply to the probe too (it is listed; keep it in the test).
4. Duplicate refusal: resolved and correctly narrowed to the same Source-PR. New conflict with the phase-failed retry, finding 3.
5. Glob: resolved by state (header `backport=` or branch), not name. New consequence, findings 1 and 2: every `--issue` lookup now skips the backport worktree.
6. Resolved: 886 runs only when `hdr_base` is empty, 932 only on adapter lines before creation; both verified.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, steps 1-9. |
| Issue alignment | Good | Serves: "Quality of the work and Trust, control and information (a fix reaches every branch that needs it, with a check and a recorded merge), under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`" (anchors exist). |
| File targeting | Needs work | `next`/`check-exit` and `merge_pr.sh`'s worktree removal miss `--backport` (findings 1, 2). |
| Consequences | Needs work | The glob skip's consumers are listed as `where`, `base`, handoff, enter, remove only. |
| Principle alignment | Good | One owning-branch rule; CI rule defined and tested; design sections named. |
| ADR compliance | Good | 0013, 0017, 0002, 0010. |
| ROS conventions | N/A | Workspace plan. |

Citations accurate on main: `_worktree_helpers.sh` 361 and 446 (the `issue-*-<N>` loops), 539 (`wt_write_manifest`, six fields); `worktree_create.sh` 946-972, 1218; `_resolve_work_plans_dir.sh` 356; `dispatch_phase.sh` 886, 932, 1044-1060; `merge_pr.sh` 1028, 1593, 2297, 2324-2333, 2339-2362, 2518/2534/2568/2607/2654, 2639-2681, 2162; `worktree_list.sh` 287, `register_project.sh` 638.

### Findings

1. **[File targeting / must-fix] `next` and `check-exit` cannot find the backport worktree.** Both resolve through `resolve_issue_dir` → `resolve_worktree` → `find_worktree_by_issue` (`dispatch_phase.sh` 390, 353; `cmd_next` 1022, `cmd_check_exit` 717), and run-issue calls them with `--issue <ref>` (run-issue 421, 516). Once that lookup skips backport worktrees, `next --issue N --pr open` after `backport.sh` finds none (closed-issue route) or the ordinary worktree (the `action=backport` route leaves it open), whose missing timeline answers `backport` again; every `check-exit` on the backport route (publish, review-code, merge) fails or reads the wrong folder. Give `next` and `check-exit` `--backport <base>` (as `where`/`base`/handoff), say run-issue passes it on every call of the route, add it to the Consequences row, and test `next`/`check-exit --backport` with both worktrees open.
2. **[Consequences / must-fix] `merge_pr.sh` removes the worktree by issue, not by branch.** The plan says merge_pr finds the worktree by branch (`find_worktree_for_branch`, 340) and is unchanged, but Step 4 removes with `worktree_remove.sh --issue "$ISSUE_NUM"` (3164-3165) and, for a package, `--issue "$PKG_WT_ISSUE"` (3049, 3055); `ISSUE_NUM` parses N from the backport branch. With the new skip, merging a backport PR removes the ordinary `issue-*-N` worktree when one is open (the `action=backport` route leaves it open; an open issue may have a live part there), and leaves the backport worktree behind. Remove a backport PR's worktree by `--path` from `find_worktree_for_branch` (as the skill-PR path does, 3124-3160) or with `--backport <base>`, for single-repo and package alike; test with both worktrees open that only the backport one goes.
3. **[Approach / must-fix] A failed backport cannot be retried.** On a conflict `backport.sh` writes `## Backport` **Status**: failed in the backport worktree (step 3), so the branch exists locally; `next` answers `checkpoint:phase-failed phase=backport` (step 4); retry re-runs `backport.sh`, which refuses because the branch exists locally (step 3's duplicate check) and tells the owner to resume, which leads back to the same checkpoint. Say what retry does: `backport.sh` resumes in an existing backport worktree whose newest entry is a failed `## Backport` for the same Source-PR (or retry means remove the worktree and rerun, stated in run-issue), and what takeover means for this phase. Test the conflict → retry path.
4. **[Approach / note] Unknown check conclusions.** The current classifier treats any conclusion outside its failure list as success; the plan's rule lists the allowed set (`success`, `skipped`, `neutral`). Implement the backport side as an allow-list so a future conclusion refuses, not passes.

### Summary

Five of the six checkpoint items are resolved cleanly and item 1 is resolved for steps 1-3, but skipping backport worktrees in `find_worktree_by_issue` breaks the other `--issue` consumers: `next`/`check-exit` on the backport route, and `merge_pr.sh`'s Step 4 removal, which would remove the wrong worktree. The retry path conflicts with the duplicate refusal. Three must-fix items, all mechanism; nothing needs the owner beyond the CI-reading veto the plan already lists.

### Recommended Actions

- [ ] `--backport <base>` on `next` and `check-exit`, passed by run-issue on the backport route; Consequences row; tests with both worktrees open (finding 1).
- [ ] `merge_pr.sh` Step 4 removes a backport PR's worktree by path or `--backport`, single-repo and package; test (finding 2).
- [ ] Define retry/takeover for `phase=backport` against the existing-branch refusal; test (finding 3).
- [ ] Backport CI rule as an allow-list of conclusions (finding 4).

## Checkpoint
**Status**: complete
**When**: 2026-12-10 16:04 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: revise
**Owner's words**: "yes, revise" (to "Revise the backport part 2b plan a third time?")

Address the newest Plan Review's findings:
1. Every next and --check-exit call on the backport route carries --backport <base> (run-issue passes it on each call), so the closed-issue route finds the backport worktree and the action=backport route doesn't loop back to backport.
2. merge_pr.sh Step 4 removes the merged PR's own worktree (by path, or --backport), for workspace and package worktrees; test with the ordinary and the backport worktree both open, only the backport one removed.
3. Say what retry and takeover do at checkpoint:phase-failed phase=backport when the branch is left after a conflict (resume the existing backport worktree, or remove it and start over, without the "branch exists" refusal looping).
4. The backport CI rule accepts only success, skipped and neutral; any other or unknown conclusion refuses.
Sweep for any other call that looks a worktree up by issue number and would now skip or mis-find a backport worktree, and list each with its handling.

## Plan Authored
**Status**: complete
**When**: 2026-12-10 16:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-520/plan.md` at `4bc959e9`

Part 2b revised for the sixth plan review (owner's "yes, revise"). (1) `--backport <base>` on all five `dispatch_phase.sh` modes through `resolve_worktree`, passed by run-issue on every `base`/`where`/`next`/`--check-exit`/handoff call of the route. (2) `merge_pr.sh` Step 4 removes a backport PR's own worktree: by branch and `--path` (single repository), `--issue --backport <base>` from the header (package). (3) After a failed backport, rerunning `backport.sh` finishes a hand-resolved pick, starts over in place when the base moved (failed entry kept), or refuses with nothing written; takeover is the host resolving by hand; a `**Hand-Resolved**` entry goes to `review-code` (host decision, listed for veto). (4) The backport CI rule is an allow-list (`success`, `skipped`, `neutral`). Lookup sweep: 24 issue-number lookup sites listed with each one's handling.

## Plan Review
**Status**: complete
**When**: 2026-12-10 16:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #520 — The review loop cannot backport a merged fix to a second branch
**Plan**: `.agent/work-plans/issue-520/plan.md` at `4bc959e9`
**Branch**: `feature/issue-520`

Seventh plan review: part 2b after the owner's "yes, revise" (Checkpoint 2026-12-10 16:04). Citations checked against main (c9a0dd8d): all spot-checked lines hold (`dispatch_phase.sh` 310/353/387/563/719/795/837/1018, 1285-1294; `merge_pr.sh` 340, 1028, 1161-1167, 1593, 2162, 2297, 3049/3055, 3124-3165, 3224; `worktree_enter.sh` 300/304; `worktree_remove.sh` 313-320, 410; `worktree_create.sh` 1048, 1711/1714; `worktree_list.sh` 137, 287; `register_project.sh` 638; `run-issue` 262/290/380/421/458/516/748/1119, 1438-1449; `triage-reviews` 88-103).

### The checkpoint's four items and the sweep

1. `--backport` on `next` and `--check-exit`: resolved. All five modes go through `resolve_worktree`; run-issue passes it on every call of the route; tested with both worktrees open.
2. `merge_pr.sh` Step 4: resolved. Single repository by `find_worktree_for_branch` + `--path` (the skill-PR path), package by `--issue --backport <base>` from the header, rerun text 3049 included; tested both ways in both suites.
3. Retry and takeover: defined (finish / start over / refuse), but the resume test as written does not fire on the route run-issue actually takes (finding 1), and start-over can discard hand work (finding 2).
4. CI allow-list: resolved (`success`, `skipped`, `neutral`; unknown refuses; tested with `foo`).
5. Sweep: checked by grepping main for `find_worktree*`, `resolve_worktree`, `resolve_issue_dir`, `issue_checkout_of`, `issue-*`, `feature/issue-…`, `--head`, and every `worktree_*.sh --issue` / `dispatch_phase.sh` call outside tests. The 24 rows are correct. Not listed, none of them must-fix: `merge_pr.sh` 1497 (the gate's `issue_checkout_of`, covered by row 15 through `owning_branch_of`); `worktree_create.sh` 712 (same, covered); `_resolve_work_plans_dir.sh` 1800-1801 (rule-3 abort hint names `worktree_enter.sh --issue`, which now skips a backport worktree; a text site like row 18); `sitrep/SKILL.md` 796 (work in flight matches PRs by `headRefName == feature/issue-$n`, so an open backport PR is not shown). Records-path sites (`cross_model_review.sh` 735-750, `_bookkeeping.sh` 239, `merge_pr.sh` 1405/1616/1710) already go through `records_dir` or match `issue-N/*`, which contains the backport folder.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, steps 1-9 (large but one kind of work; split already done in 1/2a). |
| Issue alignment | Good | Serves: "Quality of the work and Trust, control and information (a fix reaches every branch that needs it, with a check and a recorded merge), under `docs/design.md#review-loop-and-timeline` and `docs/design.md#merge-gate`". |
| File targeting | Good | Sweep complete for lookups; four text/reporting sites to add (item 5). |
| Consequences | Needs work | Resume rule vs. the Checkpoint run-issue writes first (finding 1). |
| Principle alignment | Good | One owning-branch rule; tests named per step; design sections named. |
| ADR compliance | Good | 0013 addendum, 0017, 0002, 0010. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences / must-fix] The resume test never matches after a phase-failed answer.** Step 3 makes a backport worktree resumable only when "its newest entry is a failed `## Backport`". But `next` reaches retry/takeover only through the owner's `## Checkpoint` (After: phase-failed, Decision: retry|takeover; `dispatch_phase.sh` 1290-1294), which run-issue appends before dispatching. At that point the newest entry is the Checkpoint, so `backport.sh` falls through to the "branch exists" refusal on both retry and takeover: the loop the checkpoint asked to avoid. Make the test "the newest `## Backport` entry is failed for this Source-PR, with only `## Checkpoint` entries (or records-only commits) after it", and test it through the real sequence: failed entry, owner Checkpoint retry, rerun.
2. **[Approach / must-fix] Start-over (b) can discard hand-resolved work.** (b) resets the unpushed branch to the new `origin/<base>` when the base moved. If the host has committed a hand resolution that (a) does not recognise (for example committed with `git commit -m`, which replaces the message and drops the `(cherry picked from commit …)` line; `cherry-pick --continue` keeps it), or the precedence of (a) over (b) is not kept, the reset throws away that commit with nothing but the reflog to recover it. State that (a) is checked before (b), and that (b) refuses (writes nothing) when any non-records commit follows the failed entry that (a) did not account for; the takeover text should say `git cherry-pick --continue`. Test: base moved and a hand commit present, rerun does not reset.
3. **[Approach / suggestion] Which arguments a retry reruns with.** `action=backport` now means two things: the 2a stop (ask the owner which PR and base) and, after a phase-failed answer, rerun `backport.sh`. Say that on the retry/takeover path run-issue takes `--pr` and `--base` from the failed entry's `**Source-PR**` and `**Base**`/branch, without asking again, and that the failed-entry type map (`dispatch_phase.sh` 178) gains `"Backport": "backport"`.
4. **[Approach / suggestion] Takeover that also drops records.** A hand `git cherry-pick -x <sha>` of a mixed source commit brings `.agent/work-plans/issue-N/` onto the backport branch, the add/add the folder rule exists to avoid. The takeover text should say to unstage that folder (as `backport.sh` does), or (a) should drop it when it finishes.
5. **[Approach / suggestion] `**Hand-Resolved**` across several retries.** If (a) hits a later conflict, writes a new failed entry, and is resumed again, the final entry should list every hand-resolved SHA, not only the last; otherwise a hand pick could reach `checkpoint:merge` without `review-code`.
6. **[File targeting / suggestion] Four unlisted sites** (item 5 above): `_resolve_work_plans_dir.sh` 1800-1801 hint and `sitrep/SKILL.md` 796 are worth a line each; 1497 and 712 need only a mention as covered by row 15.
7. **[Approach / note] review-code on a hand-resolved backport.** Its plan-drift sub-review looks for `issue-*/plan.md`; on a backport branch that is the base's plan or none. Say in the review-code handoff that a backport has no plan of its own (as step 6 does for review-plan).

The host decision that a hand-resolved backport goes to `review-code` is sound: CI alone was approved for clean picks, and a hand resolution is unreviewed code. It is correctly listed for the owner's veto. Nothing here needs the owner beyond the two vetoes the plan already lists; both must-fix items are mechanism.

### Summary

The four checkpoint items are resolved in substance and the lookup sweep holds (four minor unlisted sites, none a mis-find). Two must-fix items remain in the retry semantics: the resume test ignores the owner's Checkpoint that always precedes a retry, so retry/takeover loop into the "branch exists" refusal; and start-over can reset away an unrecognised hand resolution.

### Recommended Actions

- [ ] Resume test reads the newest `## Backport` entry, allowing Checkpoints after it; test through failed entry, Checkpoint, rerun (finding 1).
- [ ] (a) before (b); (b) refuses when an unaccounted non-records commit follows the failed entry; takeover text uses `cherry-pick --continue`; test (finding 2).
- [ ] Retry arguments from the failed entry; `"Backport": "backport"` in the failed-type map (finding 3).
- [ ] Takeover drops the records folder; `**Hand-Resolved**` accumulates; list the four extra sites; review-code told there is no plan (findings 4-7).

## Checkpoint
**Status**: complete
**When**: 2026-12-10 16:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review's 2 must-fix items are narrow and fully specified, both in backport.sh's retry; the design is settled; a fourth plan round would only restate them. They are carried as binding implementation directions below.)
**After**: plan
**Decision**: proceed

Owner on the hand-resolved-conflict decision (D27): "review code for hand-resolved conflicts is fine".

Binding directions for implement, from the newest Plan Review:
1. backport.sh's resume reads the newest  entry and allows  entries after it; a test runs the real sequence (failed entry, retry or takeover Checkpoint, rerun).
2. Before starting over (base moved), backport.sh checks for a hand resolution and refuses to reset when the branch holds a code commit it can't account for; the takeover text says .
3. A retry reruns backport.sh with the source PR and base read from the failed entry, without asking again; add "Backport": "backport" to dispatch_phase.sh's failed-entry map.
4. Takeover text: unstage any issue-N/ records folder a hand cherry-pick brought in.
5.  collects every hand-resolved commit across retries.
6. review-code is told a backport branch has no plan of its own.
7. Sweep extras: the hint in _resolve_work_plans_dir.sh (~1800) names the --backport form; sitrep (~796) shows open backport PRs.

## Implementation
**Status**: complete
**When**: 2026-12-10 17:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-520 at `acb891d6`

Part 2b, plan steps 1-9, with the binding directions of the 16:11 Checkpoint (all seven).

- `backport.sh` (new): source checks (merged by --merge, the issue's, not in the base, not backported already: folder on origin/<base> or branch on origin), picks with `cherry-pick -x` dropping `issue-N/` records, `## Backport` entry, push and PR. Resume after a failed entry with Checkpoints after it: hand pick → complete with `**Hand-Resolved**` (every hand pick across retries), base moved → start over keeping the failed entry (refused when the base changed the backport folder, or a hand-resolved commit exists), same base → refused, nothing written. A commit it cannot account for refuses before any reset. Takeover text unstages stray `issue-N/` records and says `git cherry-pick --continue`.
- `worktree_create.sh --backport`, `worktree_enter/remove --backport`, `worktree_list` shows backports; `find_worktree*` skip backports by state; `find_backport_worktree`; `wt_write_manifest` `backport=`; `owning_branch_of` in `issue_checkout_of`, `issue_repo.sh` and `merge_pr.sh`; write-gate folder fallback refuses backport folders; hints name `--backport`.
- `dispatch_phase.sh`: `--backport` on all five modes, `## Backport` rows, `"Backport": "backport"` failed-entry map, retry/takeover rows, review-code handoff says no plan of its own. `progress_read.py`/`_progress_entry.sh`: the type.
- `merge_pr.sh`: roadmap skip, backport CI allow-list with `no-success`, refusals for no-ci/never-registered/timeout/--no-wait/ci_wait=never, Step 4 removes only the backport worktree, package header base check.
- Skills: run-issue backport route and token, review-plan stop on a backport PR, triage-reviews `--backport`, sitrep backport PR rows. Docs: design.md (review loop, merge gate), ADR-0013 addendum, script reference.
- Fixed in passing: test_sitrep_checks had 9 failures on main since 2a (step 3 fixtures were not git checkouts and lacked records_file.sh).

Suites (each run on its own): test_backport.sh PASS: 75 FAIL: 0; test_worktree_create.sh PASS: 142 FAIL: 0; test_worktree_remove 155 passed, 0 failed; test_worktree_enter_stderr 35/0; test_worktree_main_root 250/0; test_dispatch_phase 290/0; test_merge_pr_gate 281/0; test_merge_pr 187/0; test_merge_pr_skill 294/0; test_merge_pr_root_resolution 6/0; test_package_issue_loop 256/0; test_resolve_work_plans_dir 141/0; test_issue_repo 116/0; test_progress_append 24/0; test_progress_read.sh and test_progress_read.py OK (39 tests); test_records_ref_fallback 172/0; test_records_sandbox 147/0; test_records_write_gate 74/0; test_sitrep_checks 312/0; test_sitrep_carried 78/0; test_sitrep_root 94/0; test_skill_paths 321/0; test_generate_script_reference 72/0; test_script_tests_hook_scope 551/0; test_address_findings 29/0; test_checkpoint_269 43/0; test_cross_model_review 891/0; test_gh_create_pr FAIL: 0; test_issue_review_entry 6/0; test_plan_correlation 18/0; test_precommit_hook_path 30/0; test_project_documents 204/0; test_project_file 954/0; test_project_registry 429/0; test_review_code_convergence 54/0; test_review_viewer OK; test_ros2_colcon 1924/0; test_triage_reviews_integration 70/0; test_user_tier_guard 72/0; test_user_tier_install 358/0; test_validate_workspace_stale 126/0.

Not done: no change-log file found to add an entry to. ADR-0013's Consequences ask a superseding ADR for a new entry type; the plan chose an addendum, noted in it for the owner. The reserved `feature/issue-N-backport-<base>` form may want an AGENTS.md line (branch naming); not made.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 17:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-520 at `2591ff04`
**Base**: origin/main
**Depth**: Deep (reason: 31 files, +2781/-186; merge gate, worktree scripts, an ADR and skills changed)
**Must-fix**: 6 | **Suggestions**: 5
**Round**: 1 | **Ship**: continue — round 1: 6 must-fix; first round always re-reviews after fixes

Part 2b only (origin/main...HEAD). Specialists: static analysis (shellcheck: only SC2319 in test_backport.sh, pre-commit's concern; flake8 E203 at progress_read.py 287 is pre-existing), governance, plan drift, Claude adversarial (ran test_backport.sh: 75/0, and a probe of the enforce-mode merge), cross-model: codex complete, gemini failed (agy empty response: a headless tool call was auto-denied).

### Findings
- [x] (must-fix) `## Backport` added to ADR-0013 as an addendum, but ADR-0013's Consequences and ADR-0008 require a superseding ADR for a new entry type: add a new ADR in docs/decisions/ superseding ADR-0013's vocabulary table with `## Backport`, and mark ADR-0013 superseded (host note; confirmed) — `docs/decisions/0013-progress-md-entry-type-vocabulary.md:240`
- [x] (must-fix) In the default enforce mode the gate refuses a clean backport before the CI check: BACKPORT_NEEDS_CI never drops the condition-(a) reasons (probe: rc=1 "review gate refused"); the backport tests all pass --report-only (`test_merge_pr_gate.sh:321`), so this path is untested; `next` routes the clean backport to checkpoint:merge, and that refusal writes no entry and leaves no route to review-code. Drop the (a) reasons when CI stands in, keep the decision-summary reason, test enforce mode, and give a workspace backport (no PR CI) its review-code route in `next`, design.md and run-issue (codex, adversarial) — `.agent/scripts/merge_pr.sh:1637`
- [x] (must-fix) The CI-only exemption trusts the branch name alone: compare the PR's baseRefName with the base in the branch for every backport (single-repo too, not only the package header), and do not accept CI alone when the newest `## Backport` has `**Hand-Resolved**` or is not complete (codex, adversarial) — `.agent/scripts/merge_pr.sh:1080`
- [x] (must-fix) The mixed-commit pick ignores cherry-pick's exit code: a pick git refuses with nothing staged (untracked file in the way, index.lock) is recorded "empty here" and the code silently left out of a complete entry; treat rc != 0 with nothing staged as a failure (codex, adversarial) — `.agent/scripts/backport.sh:368`
- [x] (must-fix) `rev-list --no-merges <merge>^1..<merge>^2` drops a conflict resolution made in a merge commit on the source branch, so a clean-looking backport can be incomplete; refuse a source range holding merge commits (or verify the net change) (codex) — `.agent/scripts/backport.sh:230`
- [x] (must-fix) The resume's unaccounted-commit check uses --no-merges and does not check that the failed entry's commit is an ancestor of HEAD, so a hand merge commit can be reset away by start-over (binding direction 2 of the 16:11 Checkpoint) (codex) — `.agent/scripts/backport.sh:439`
- [x] (suggestion) Lowercased slug as identity: `Release` and `release` share a worktree and records folder; refuse when two bases fold to one slug, and match the recorded base exactly in lookups (codex, adversarial) — `.agent/scripts/_worktree_helpers.sh:460`
- [x] (suggestion) After a takeover resume, `**Base**` and stray_records use today's origin/<base>, not the base the branch was built on (use FAIL_BASE / merge-base) (adversarial) — `.agent/scripts/backport.sh:604`
- [x] (suggestion) Exit 1 after the worktree and picks exist (issue_checkout_of or progress_append failure) leaves work behind under a "nothing written" message, and a rerun then refuses; use a distinct exit or name the cleanup (adversarial) — `.agent/scripts/backport.sh:626`
- [x] (suggestion) Records filtering parses quoted paths from diff-tree/diff --name-only; use -z (or core.quotePath=false) so an odd records filename cannot slip into a pick (codex) — `.agent/scripts/backport.sh:345`
- [x] (suggestion) run-issue forbids --layer/--package-repos with --backport yet the backport step needs them for a package issue; say where the host gets them (codex) — `.claude/skills/run-issue/SKILL.md:185`

## Implementation
**Status**: complete
**When**: 2026-12-10 18:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-520 at `825de25f`
**Addressed**: Local Review (Pre-Push) at `2591ff04` (2026-12-10 17:40 -05:00)
**Commits**: 5dfa9883, 76a747b2, 341cca6e, 382c3916, 825de25f

### Actions
- [x] ADR-0025 supersedes ADR-0013's entry-type tables with `## Backport`; ADR-0013 Status and References point at it; design register row, principles guide, progress_read/_progress_entry comments; test_progress_read checks every reader type has its ADR-0025 row — `docs/decisions/0025-backport-entry-type.md`
- [x] Enforce mode: condition (a)'s reasons dropped only when CI stands in (decision summary kept); tests bp-enf-1..10 run without --report-only; `next` sends a clean backport to review-code where ci_wait is not `wait` (or not known), and a merge/findings/merge-refused checkpoint answered `review` goes to review-code; run-issue and design.md say so — `.agent/scripts/merge_pr.sh`, `.agent/scripts/dispatch_phase.sh`
- [x] CI stands in only when the PR's base equals the branch's base (checked for every backport PR, reviewed too), the newest `## Backport` is complete with no **Hand-Resolved** and no review after it, and only records changed since its Branch commit — `.agent/scripts/merge_pr.sh` (_backport_ci_bar)
- [x] A mixed pick with rc != 0 and no unmerged paths is a failed entry ("Git refused the pick") — `.agent/scripts/backport.sh`
- [x] A source range holding merge commits is refused — `.agent/scripts/backport.sh`
- [x] Resume lists every merge commit after the failed entry as unaccounted and refuses when the failed entry's commit is not an ancestor of HEAD — `.agent/scripts/backport.sh`
- [x] Bases differing only in case: worktree_create refuses a second base folding onto an existing backport branch (naming it) or worktree; find_backport_worktree, worktree_enter and merge_pr's package check match the base exactly — `.agent/scripts/_worktree_helpers.sh`
- [x] Takeover's complete entry names the failed entry's Base (BUILT_ON); stray records and picks are read against it — `.agent/scripts/backport.sh`
- [x] A failure after the run changed the repository undoes it (fresh: worktree and branch removed; resume: reset to START_HEAD), or says plainly what is left — `.agent/scripts/backport.sh` (undo_and_fail)
- [x] NUL-delimited path parsing in rec_only, touches_rec, _drop_records and stray_records — `.agent/scripts/backport.sh`
- [x] run-issue allows --layer/--package-repos with --backport, passed to backport.sh alone, and says the host takes them from the run or asks — `.claude/skills/run-issue/SKILL.md`

Every new test was run against the pre-fix scripts and fails there (test_backport 18 failures, test_merge_pr_gate bp-enf-1..10, test_progress_read 2 errors).

Suites (each run on its own): test_backport PASS: 90 FAIL: 0; test_merge_pr_gate 291 passed, 0 failed; test_progress_read Ran 42 tests OK; test_dispatch_phase 292/0; test_address_findings 29/0; test_checkpoint_269 43/0; test_issue_review_entry 6/0; test_merge_pr_root_resolution 6/0; test_merge_pr 187/0; test_merge_pr_skill 294/0; test_package_issue_loop 256/0; test_plan_correlation 18/0; test_precommit_hook_path 30/0; test_project_documents 204/0; test_project_registry 429/0; test_records_ref_fallback 172/0; test_records_sandbox 147/0; test_records_write_gate 74/0; test_review_code_convergence 54/0; test_review_viewer Ran 106 OK (skipped=1); test_ros2_colcon 1924/0; test_sitrep_carried 78/0; test_sitrep_checks 312/0; test_skill_paths 321/0; test_triage_reviews_integration 70/0; test_user_tier_guard 72/0; test_user_tier_install 358/0; test_validate_workspace_stale 126/0; test_worktree_create PASS: 142 FAIL: 0; test_worktree_enter_stderr 35/0; test_worktree_main_root 250/0; test_worktree_remove 155/0.

Not done: the resume-mode branch of undo_and_fail (reset to START_HEAD) has no test of its own; the fresh-mode branch is tested.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 18:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-520 at `2a6a1efb`
**Base**: origin/main
**Depth**: Deep (reason: 34 files, +3504/-196; merge gate, worktree scripts, an ADR and skills changed)
**Must-fix**: 4 | **Suggestions**: 7
**Round**: 2 | **Ship**: continue — round 2: 4 must-fix is high; another independent read warranted (all four are mechanical)

Part 2b, whole diff origin/main...HEAD, with the round-1 fixes (5dfa9883..825de25f) read closely. All eleven round-1 findings are fixed as stated: CI stands in only after _backport_ci_bar (only condition (a)'s reasons dropped; base, decision summary and package reasons kept; bp-enf-1..10 in enforce mode); `next` routes a clean backport to review-code when ci_wait is not `wait` or unknown, and a `review` answer at merge/findings/merge-refused goes to review-code with no loop; merge commits in the source range, rc != 0 picks, the ancestor check on resume and NUL paths hold. ADR-0013's Status note and References bullet are ADR-0008 addenda. Resume-mode undo_and_fail: the Claude adversarial reviewer ran a throwaway test (progress_append stubbed to fail after a hand pick): exit 1, HEAD back at START_HEAD, timeline unchanged, untracked file kept. It passes, but add it to test_backport.sh: it is the only check of a reset --hard path. Suites rerun here: test_backport 90/0, test_merge_pr_gate 291/0, test_dispatch_phase 292/0. shellcheck: only SC2319 in test_backport.sh (as round 1). Cross-model: codex complete; gemini failed (agy empty response, a headless tool call auto-denied).

### Findings
- [x] (must-fix) Restart (base moved): `git reset -q --hard origin/$BASE` and the `cp -a` around it are unchecked (no set -e), so a failed reset carries on and picks onto the old branch; send failures to undo_and_fail. The clean check uses --untracked-files=no, so the reset overwrites an untracked file origin/<base> tracks and `git add -- $BP_DIR` commits stray untracked files: refuse untracked files first (codex, adversarial) — `.agent/scripts/backport.sh:638`
- [x] (must-fix) The case-fold refusal runs before the qualified-issue filter, and callers pass no repo_slug, so another repository's backport of the same issue number to `Release` refuses `release` here; filter by issue before comparing case (adversarial; confirmed) — `.agent/scripts/_worktree_helpers.sh:484`
- [x] (must-fix) ADR-0025 says its tables are ADR-0013's "with one entry type added", but it rewrites the Checkpoint row (drops "required fields are defined by the checkpoint's own plan section"), the Implementation writer, and the plan-commit-SHA qualifiers; copy the rows verbatim or name each changed row and why (adversarial, governance) — `docs/decisions/0025-backport-entry-type.md:33`
- [x] (must-fix) Missing consequence (principles guide: a phase's entry type → review_loop_lifecycle.md): its "Who writes what" table has no `## Backport` row (backport.sh), and "Every entry lives on issue-<N>/progress.md" is no longer true for a backport timeline (governance) — `.agent/knowledge/review_loop_lifecycle.md:27`
- [x] (suggestion) Add the resume-mode undo_and_fail test (the throwaway one passed) to test_backport.sh — `.agent/scripts/tests/test_backport.sh`
- [x] (suggestion) _backport_ci_bar calls _review_bookkeeping_between without fetching origin/$PR_BRANCH first (the review path does, ~1596); a stale local worktree refuses a clean backport (fails safe) (adversarial) — `.agent/scripts/merge_pr.sh:1688`
- [x] (suggestion) A wrong-base backport on a project PR is only a report-only reason, so it merges into the wrong branch when CI passes; consider a hard refusal for base mismatch in every mode (codex) — `.agent/scripts/merge_pr.sh:1644`
- [x] (suggestion) CI stands in on the entry's word: check that each Backport-Commit carries a `(cherry picked from commit X)` line with X in Source-Commits and a matching patch-id, so a hand-appended "complete" entry cannot cover new code (codex, adversarial) — `.agent/scripts/merge_pr.sh:1656` (deferred: the patch-id check against the source was dropped from this plan as a follow-up tied to issue 265 (host direction); Source-Commits already records each patch-id for it)
- [x] (suggestion) A local merge of the source PR that changed code itself (an evil merge) is replayed without that change; compare `git merge-tree --write-tree M^1 M^2` with M^{tree} and refuse when they differ (codex) — `.agent/scripts/backport.sh:255`
- [x] (suggestion) A qualified --issue is not checked against the checkout's origin, so a fork or mirror could push to one repo and open the PR in another (codex) — `.agent/scripts/backport.sh:204`
- [x] (suggestion) The `review` answer is accepted on non-backport merge/findings/merge-refused checkpoints too; harmless, but say so or limit it (adversarial) — `.agent/scripts/dispatch_phase.sh`

## Implementation
**Status**: complete
**When**: 2026-12-10 18:53 -05:00
**By**: Claude Code Agent (opus)

**Branch**: feature/issue-520 at `00279f4a0`
**Addressed**: Local Review (Pre-Push) at `2a6a1efb` (2026-12-10 18:09 -05:00)
**Commits**: 6a462168a 48874a434 f672a76b2 d47ef11fe 3923e35aa d67ee64d8 da3ab26f6 773e496ad 00279f4a0

### Actions
- [x] (must-fix) Restart: an untracked file now makes the worktree not resumable; the copy-aside, the reset and the carry-back are checked, a failed reset or carry goes to undo_and_fail; tests: an untracked file the moved base tracks, a failing reset (stub git) — `.agent/scripts/backport.sh:638` (48874a434)
- [x] (must-fix) find_backport_worktree matches a qualified issue before the case-fold refusal, and refuses a case clash only when nothing matches exactly; test: owner/pkg_b#12 release beside owner/pkg_a#12's Release (fails on the old code) — `.agent/scripts/_worktree_helpers.sh:484` (6a462168a)
- [x] (must-fix) ADR-0025's three tables carry ADR-0013's rows word for word (links into ADR-0013 pointed at it), and its Status names the one change and the required-field note — `docs/decisions/0025-backport-entry-type.md:33` (da3ab26f6)
- [x] (must-fix) review_loop_lifecycle.md: a `## Backport` row (backport.sh) and the timeline sentence names the backport folder — `.agent/knowledge/review_loop_lifecycle.md:27` (773e496ad)
- [x] (suggestion) The resume-mode undo test is in test_backport.sh: the entry write fails after a restart, the branch is back where the run found it — `.agent/scripts/tests/test_backport.sh` (48874a434)
- [x] (suggestion) _backport_ci_bar fetches origin's backport branch and needs the head present before judging; test bp-enf-9b (a records-only commit made in another clone; fails on the old code) — `.agent/scripts/merge_pr.sh:1688` (3923e35aa)
- [x] (suggestion) A backport PR whose base differs from its branch's, or cannot be read, is refused (exit 1) before anything is pushed, in every mode; tests bp-enf-7/8 updated, bp-enf-8b (--report-only --force-unreviewed); merge_pr header and design.md say so — `.agent/scripts/merge_pr.sh:1644` (d67ee64d8)
- [x] (suggestion) Backport-Commits checked against Source-Commits by cherry-picked-from line and patch-id — `.agent/scripts/merge_pr.sh:1656` (deferred: dropped from this plan as a follow-up tied to issue 265, host direction; Source-Commits already records each patch-id)
- [x] (suggestion) A source whose merge commit changed code itself (tree differs from git merge-tree --write-tree of its parents, outside the records folder) is refused; a merge that changed only the records is not; tests #50/#51 — `.agent/scripts/backport.sh:255` (f672a76b2)
- [x] (suggestion) A qualified --issue must name origin's repository (case aside), refused before GitHub is asked; tests — `.agent/scripts/backport.sh:204` (d47ef11fe)
- [x] (suggestion) The review answer routes to review-code only on a timeline holding a `## Backport`; elsewhere it falls through to row 28; tests — `.agent/scripts/dispatch_phase.sh` (00279f4a0)

### Suites (each on its own, SKIP=validate-script-tests on every commit)
test_backport PASS 97 FAIL 0; test_checkpoint_269 43/0; test_dispatch_phase 295/0; test_merge_pr_gate 293/0; test_merge_pr_root_resolution 6/0; test_merge_pr 187/0; test_merge_pr_skill 294/0; test_package_issue_loop 256/0; test_precommit_hook_path 30/0; test_project_documents 204/0; test_project_registry 429/0; test_records_ref_fallback 172/0; test_records_sandbox 147/0; test_records_write_gate 74/0; test_review_code_convergence 54/0; test_ros2_colcon 1924/0; test_sitrep_carried 78/0; test_sitrep_checks 312/0; test_skill_paths 321/0; test_user_tier_guard 72/0; test_worktree_create PASS 144 FAIL 0; test_worktree_enter_stderr 35/0; test_worktree_main_root 250/0; test_worktree_remove 155/0 (passed/failed).

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-10 18:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-520 at `27697bd1b`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Narrow round 3: round 2's eleven findings and the fix diff 9adcd8ef8..27697bd1b only. Cross-model: skipped (round-3 convergence check, per handoff). All four must-fix and six suggestions are fixed as stated; the patch-id suggestion stays deferred (issue 265). Checked: the restart's copy-aside refuses before any change, a failed reset or carry-back goes to undo_and_fail (the folder is committed, so the undo restores it); resumable() now counts untracked files; find_backport_worktree filters a qualified issue before the case clash and refuses a clash only with no exact match; ADR-0025's rows diffed against ADR-0013's: identical apart from the `## Backport` additions and link targets; review_loop_lifecycle.md has the row and the backport timeline; _backport_ci_bar fetches and requires the head; the wrong-base refusal moved ahead of the gate and exits 1 in every mode; the qualified --issue is compared with origin case-folded. Older git: before 2.38 merge-tree takes exactly three revs, so `--write-tree A B` reads `--write-tree` as a rev and dies with empty stdout; the 40-64 hex check then refuses with the "git 2.38 or later" message (refuses, does not pass). A conflicted merge-tree still prints its tree first (exit 1 ignored, no set -e). The `review` answer routes only when the timeline holds a `## Backport`. Suites rerun here: test_backport 97/0, test_worktree_create 144/0; shellcheck --severity=warning clean on backport.sh, merge_pr.sh, _worktree_helpers.sh.

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-10 18:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved, 0 must-fix, 0 suggestions)
**After**: publish
**Decision**: publish

## Integrated Review
**Status**: complete
**When**: 2026-12-10 18:56 -05:00
**By**: Claude Code Agent (opus)
**Reviews-read**: none

**PR**: #753 at `1c070f9ae`
**Sources**: 2 (Local Review (Pre-Push) @ `27697bd1b` (covers 1c070f9ae via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews, no inline or conversation comments, and no check-runs on the head (no CI on pull requests; no Copilot review was requested). Part 2b's three pre-push rounds are on this timeline: round 1 (`2591ff04`) and round 2 (`2a6a1efb`) have every finding ticked, with the fixes recorded in the Implementation entries at `825de25f` and `00279f4a0`. Round 3 (`27697bd1b`) approved with 0 must-fix and 0 suggestions. Its head differs from the current head only in this progress.md (the review and checkpoint commits). The sources helper found no open local finding and dropped no entry. The patch-id check of Backport-Commits against Source-Commits stays deferred as a follow-up tied to issue 265, by host direction. It is ticked as deferred in round 2 and in the Implementation entry. Part 2a's entries belong to PR 747 and are not re-triaged.

### Findings
None open.

### False positives
None.

## Local Review
**Status**: complete
**When**: 2026-12-10 19:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #753 at `4645101`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 5

### Findings
- [x] (must-fix) Step 7 publish tells a workspace or single-repository issue to pass no `--base`, but `next` answers `publish` for a complete `## Backport` with `--pr none` (backport.sh exit 5 recovery): following the skill opens the backport PR against the default branch, which the merge gate then refuses; name `--base <backport base>` (and the backport record for the Decision summary) for the backport route — `.claude/skills/run-issue/SKILL.md:893`
- [x] (suggestion) The CI stand-in trusts the newest `## Backport` entry and checks only commits after its **Branch** SHA; nothing verifies the commits before it are the source's picks (the deferred patch-id follow-up; the working-copy timeline read is the existing gate's trust model) — `.agent/scripts/merge_pr.sh:1683` (deferred: the patch-id check of the picks before the ## Backport's Branch commit is the deferred follow-up tied to issue 265 (host direction: leave it))
- [x] (suggestion) Backport eligibility is judged at HEAD_REVIEWED, while CI and `--match-head-commit` bind to HEAD_NOW; a code push between the reads merges on CI alone without the records-only check (same race shape reviewed PRs already have) — `.agent/scripts/merge_pr.sh:2317`
- [x] (suggestion) `resumable` treats a failed `git status` as clean (`2>/dev/null` with an emptiness test) before a restart's `reset --hard`; fail closed when status errors — `.agent/scripts/backport.sh:351`
- [x] (suggestion) Resume takes **Conflict** and **Not-Picked** from the failed entry without checking they are the remaining suffix of the verified source commits; a hand-edited entry could drop or add a pick — `.agent/scripts/backport.sh:616`
- [x] (suggestion) `find_backport_worktree` needs a `.worktree-repos` `issue=` match for a qualified ref, so a workspace or single-repository backport created with `owner/repo#N` cannot be found again by that ref (where, retry, remove); refuse the qualified form without `--layer` or match it another way — `.agent/scripts/_worktree_helpers.sh:486`

## Implementation
**Status**: complete
**When**: 2026-12-10 19:39 -05:00
**By**: Claude Code Agent (opus)

**PR**: #753 at `8a1cba97c`
**Addressed**: Local Review at `4645101` (2026-12-10 19:08 -05:00)
**Commits**: e18ccd371 a28a9cd42 551351763 802600cd1 441d5f40f 8a1cba97c

### Actions
- [x] (must-fix) run-issue step 7 on the backport route passes `--base <backport base>` (and `-R` for a package issue), titles and bodies the pull request as backport.sh does, and takes the Decision summary from the newest `## Backport` entry; test_backport.sh pins the step 7 text (fails on the old text) — `.claude/skills/run-issue/SKILL.md:893`
- [x] (suggestion) CI stand-in trusts the commits before the ## Backport's Branch SHA — `.agent/scripts/merge_pr.sh:1683` (deferred: the patch-id follow-up tied to issue 265, per host direction)
- [x] (suggestion) a backport CI stand-in is judged again at HEAD_NOW (the head CI is read on and the merge is bound to with --match-head-commit) when it moved after the gate; a head no longer clean, or unreadable, refuses where the gate is enforced and is reported where it only reports; test (bp-enf-9c) pushes a code commit between the two reads (fails on the old code: merged) — `.agent/scripts/merge_pr.sh:2681`
- [x] (suggestion) a failed `git status` in backport.sh's resume check fails closed (not resumable, no reset); test with a stub git failing on status (fails on the old code: restarted) — `.agent/scripts/backport.sh:351`
- [x] (suggestion) a resume refuses unless **Conflict** and **Not-Picked** are exactly the source commits from the conflicting one on, less those already hand-picked up to the failed entry; tests for a dropped, an added and a reordered pick (all fail on the old code) — `.agent/scripts/backport.sh:616`
- [x] (suggestion) chose matching over refusing: a qualified `owner/repo#N` finds a backport worktree with no issue= header when its origin is that repository (case aside); tests create with `acme/ws#12` and find it with `ACME/ws#12` through where and worktree_enter, and not with `acme/other#12` (fails on the old code) — `.agent/scripts/_worktree_helpers.sh:486`

### Suites run (each on its own, at the fix head)
test_backport.sh PASS: 105 FAIL: 0; test_merge_pr_gate: 294 passed, 0 failed; test_merge_pr.sh Results: 187 passed, 0 failed; test_merge_pr_skill: 294 passed, 0 failed; test_merge_pr_root_resolution Results: 6 passed, 0 failed; test_records_sandbox: 147 passed, 0 failed; test_records_write_gate: 74 passed, 0 failed; test_checkpoint_269: 43 passed, 0 failed; test_user_tier_guard: 72 passed, 0 failed; test_package_issue_loop: 256 passed, 0 failed; test_project_documents: 204 passed, 0 failed; test_dispatch_phase: 295 passed, 0 failed; test_project_registry Results: 429 passed, 0 failed; test_worktree_main_root: 250 passed, 0 failed; test_skill_paths: 321 passed, 0 failed; test_precommit_hook_path: 30 passed, 0 failed; test_worktree_create PASS: 144 FAIL: 0; test_sitrep_checks: 312 passed, 0 failed; test_worktree_remove: 155 passed, 0 failed; test_worktree_enter_stderr Results: 35 passed, 0 failed; test_ros2_colcon Results: 1924 passed, 0 failed, 0 skipped. Old-code checks: test_backport.sh against the old backport.sh 4 FAIL, against the old helper 2 FAIL, against the old step 7 text 1 FAIL; test_merge_pr_gate against the old merge_pr.sh 293 passed, 1 failed (bp-enf-9c).

## Local Review
**Status**: complete
**When**: 2026-12-10 19:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #753 at `d799573`
**Depth**: Deep (reason: narrow later round per handoff: the fix commits after the cold read only; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 2

Scope: e18ccd371, a28a9cd42, 551351763, 802600cd1, 8a1cba97c. Report-only on a moved head is consistent with the gate: on a project PR (or with --report-only) the clean-backport bar is already only a report-only reason at the gate; the refusals reserved for every mode (base mismatch, CI must run and pass, --no-wait/ci_wait=never) still apply at HEAD_NOW, since BACKPORT_NEEDS_CI stays true and CI targets HEAD_NOW. shellcheck clean on the three scripts.

### Findings
- [ ] (suggestion) A moved-head reason under report-only is echoed only; the gate's `## Merge (report-only)` record is written before this check, so the timeline never carries it — `.agent/scripts/merge_pr.sh:2709`
- [ ] (suggestion) Only the enforced moved-head refusal is tested (bp-enf-9c); the report-only path, the unreadable-HEAD_NOW refusal and the moved-but-still-clean pass have no test — `.agent/scripts/tests/test_merge_pr_gate.sh:682`

## Integrated Review
**Status**: complete
**When**: 2026-12-10 19:43 -05:00
**By**: Claude Code Agent (opus)
**Reviews-read**: none

**PR**: #753 at `2c3f5dd1a`
**Sources**: 2 (Local Review @ `d799573` (covers 2c3f5dd1a via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews, no inline or conversation comments, and no check-runs on the head (no CI on pull requests; no Copilot review was requested). The cold read at `4645101` (1 must-fix, 5 suggestions) is fully ticked in the Implementation entry at `8a1cba97c`; the patch-id check of the picks before the ## Backport's Branch commit stays deferred as the follow-up tied to issue 265, by host direction. The narrow PR-mode review at `d799573` approved with 2 suggestions; both were checked against the code at the head and are valid. At `merge_pr.sh:2709-2710` the report-only moved-head reason is only echoed: the gate's `## Merge (report-only)` record is written at line 2259, before this check, so a merge that proceeds under report-only on a head moved to an unclean or unreadable state leaves no trace on the timeline (a silent-failure gap in the audit record, not a nit). `test_merge_pr_gate.sh` exercises only bp-enf-9c (enforced, moved to unclean); the moved-but-still-clean pass, the empty-HEAD_NOW refusal and the report-only path are untested.

### Findings
- [x] (suggestion, Local Review @ `d799573`) Record the moved-head reason under report-only on the timeline: append a `## Merge (report-only)` entry with `_bp_now_why` (through `_gate_already_recorded`/`_gate_record`, as line 2259 does) instead of only echoing it — `.agent/scripts/merge_pr.sh:2709`
- [x] (suggestion, Local Review @ `d799573`) Add tests for the moved-head re-check's untested paths: moved but still clean (passes, prints the "judged again there" line, merges bound to HEAD_NOW), HEAD_NOW unreadable where enforced (refused), and the report-only path (reported, and with the fix above, recorded) — `.agent/scripts/tests/test_merge_pr_gate.sh:682`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-10 19:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two open suggestions: a moved-head reason missing from the timeline, and three untested paths; small, Quality Standard)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-10 20:23 -05:00
**By**: Claude Code Agent (opus)

**PR**: #753 at `480b4936f`
**Addressed**: Integrated Review at `2c3f5dd1a` (2026-12-10 19:43 -05:00)
**Commits**: 9465558f9, 480b4936f

### Actions
- [x] Record the moved-head reason under report-only: `_bp_now_why` goes through `_gate_already_recorded`/`_gate_record` as a `## Merge (report-only)` record. It is posted as a PR comment, not a timeline commit (new `_GATE_REC_COMMENT_ONLY`): HEAD_NOW is already the head CI is read on and the merge is bound to, and a pushed timeline commit would move it and break `--match-head-commit`. The record's **PR** line names HEAD_NOW; the duplicate check reads the PR comments for it — `.agent/scripts/merge_pr.sh:2716`
- [x] Tests for the moved-head re-check: (bp-enf-9d) records-only push after the gate, judged again, still clean, merged with `--match-head-commit <new head>`; (bp-enf-9e) HEAD_NOW unreadable under enforce, refused; (bp-ro-1) report-only, code push after the gate, reported and recorded as a `## Merge (report-only)` PR comment naming the new head and the reason, merge still bound to the pushed head — `.agent/scripts/tests/test_merge_pr_gate.sh`

### Suites
- test_merge_pr_gate.sh: `test_merge_pr_gate: 297 passed, 0 failed` (rerun after the last edit)
- test_merge_pr.sh: `=== Results: 187 passed, 0 failed ===`
- test_merge_pr_skill.sh: `test_merge_pr_skill: 294 passed, 0 failed`
- test_merge_pr_root_resolution.sh: `=== Results: 6 passed, 0 failed ===`
- test_records_write_gate.sh: `test_records_write_gate: 74 passed, 0 failed`
- test_records_sandbox.sh: `test_records_sandbox: 147 passed, 0 failed`
- test_dispatch_phase.sh: `test_dispatch_phase: 295 passed, 0 failed`
- test_user_tier_guard.sh: `test_user_tier_guard: 72 passed, 0 failed`
- test_checkpoint_269.sh: `test_checkpoint_269: 43 passed, 0 failed`
- test_project_registry.sh: `=== Results: 429 passed, 0 failed ===`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_worktree_main_root.sh: `test_worktree_main_root: 250 passed, 0 failed`
- test_package_issue_loop.sh: `test_package_issue_loop: 256 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 321 passed, 0 failed`
(The suites other than test_merge_pr_gate.sh ran before a comment-only edit to merge_pr.sh's header comment for this block.)

## Local Review
**Status**: complete
**When**: 2026-12-10 20:28 -05:00
**By**: Claude Code Agent (opus)
**Verdict**: approved

**PR**: #753 at `91df12c`
**Depth**: Standard (reason: round 3 convergence check per handoff; scope 9465558f9, 480b4936f)
**Must-fix**: 0 | **Suggestions**: 1

The comment-only path is gated on `_GATE_REC_COMMENT_ONLY`, which is set only around the backport moved-head report-only record and cleared after it; every other `_gate_record` / `_gate_already_recorded` call sees it unset and takes the same branches as before. Its duplicate check falls through to the PR-comment store (`_gate_json`, read at the gate with comments). `_gate_head_short` is set to HEAD_NOW only there, after its last other use. Readers: `next` (rows 3a, 23) and sitrep read only timeline `## Merge (...)` entries, so a comment-only record does not route to merge-refused if that merge then fails; it falls to the entry-less path run-issue already documents, and the record itself is kept on the PR (a timeline commit would move the bound head, which is worse). pr_start.py treats Merge records as neither arming nor disarming, and `sources` reads review entries only, so neither needs it. test_merge_pr_gate.sh: 297 passed, 0 failed (bp-enf-9d, bp-enf-9e, bp-ro-1 included). Cross-model skipped (round-3 convergence check, per handoff).

### Findings
- [ ] (suggestion) bp-ro-1 does not exercise a second report-only run on the same moved head (the comment-store duplicate check should skip a second identical comment) — `.agent/scripts/tests/test_merge_pr_gate.sh:748`

## Integrated Review
**Status**: complete
**When**: 2026-12-10 20:29 -05:00
**By**: Claude Code Agent (opus)
**Reviews-read**: none

**PR**: #753 at `95149cc`
**Sources**: 2 (Local Review @ `91df12c` (covers 95149cc via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews, no inline or conversation comments, and no check-runs on the head (no CI on pull requests; no Copilot review was requested). The previous Integrated Review's two findings are closed by 9465558f9 and 480b4936f (Implementation entry). The narrow review at `91df12c` approved with one suggestion, checked against the code and valid. With `_GATE_REC_COMMENT_ONLY` set, `_gate_already_recorded` skips the timeline branch even when a timeline exists (`merge_pr.sh:2163`) and falls to the PR-comment branch (`merge_pr.sh:2219`). That branch is tested elsewhere only with no timeline (the "with no timeline, the duplicate check" block), and bp-ro-1 runs once, so its first run posts whichever store is compared. Dropping the `-z ${_GATE_REC_COMMENT_ONLY}` guard would make every rerun post a duplicate comment, and no test would fail. A rerun after a merge that failed late is a real path. The fix is cheap: the `pkg_comments_to_fixture` pattern (pkg-13) already feeds posted comments back for a second run.

### Findings
- [x] (suggestion, Local Review @ `91df12c`) Extend bp-ro-1 with a second report-only run on the same sandbox after feeding the posted comment back into the comments fixture (as pkg-13 does with `pkg_comments_to_fixture`): assert "already recorded (as a PR comment), same conditions", no second "posted as a comment", and exactly one `## Merge (report-only)` in comments_posted.md — `.agent/scripts/tests/test_merge_pr_gate.sh:748`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-10 20:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one test-only suggestion guarding against duplicate PR comments on a rerun; a few lines)
**After**: findings
**Decision**: address

## Implementation
**Status**: complete
**When**: 2026-12-10 20:57 -05:00
**By**: Claude Code Agent (opus)

**PR**: #753 at `9fa8314`
**Addressed**: Integrated Review at `95149cc` (2026-12-10 20:29 -05:00)
**Commits**: 9fa8314

### Actions
- [x] bp-ro-1b: a report-only backport record run twice, the posted comment fed back into the PR fixture between runs; asserts "already recorded (as a PR comment), same conditions", no second "posted as a comment", exactly one `## Merge (report-only)` in comments_posted.md — `.agent/scripts/tests/test_merge_pr_gate.sh:749`. On a fresh sandbox with GH_MERGE_EXIT=1, since a successful merge removes the worktree the second run needs (a rerun on bp-ro-1's own sandbox took the no-worktree path instead). Mutation: with the `_GATE_REC_COMMENT_ONLY` guard at merge_pr.sh:2163 removed, bp-ro-1b fails (posted=2); guard restored.

### Suites
- test_merge_pr_gate.sh: `test_merge_pr_gate: 298 passed, 0 failed` (one earlier run hit "No space left on device" on /tmp and failed 18 unrelated cases; rerun clean)

## Local Review
**Status**: complete
**When**: 2026-12-10 21:10 -05:00
**By**: Claude Code Agent (opus)
**Verdict**: approved

**PR**: #753 at `005240da0`
**Depth**: Standard (reason: round 3+ narrow check per handoff, scope 9fa8314 only; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0

Scope: commit 9fa8314 (bp-ro-1b in test_merge_pr_gate.sh). Full suite 298 passed, 0 failed. Mutation check: dropping the `-z ${_GATE_REC_COMMENT_ONLY}` guard at merge_pr.sh:2163 makes bp-ro-1b fail (posted=2), so the test can fail; merge_pr.sh restored. Cross-model: skipped (narrow round, per handoff).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-10 21:10 -05:00
**By**: Claude Code Agent (opus)
**Reviews-read**: none

**PR**: #753 at `f1057b9`
**Sources**: 2 (Local Review @ `005240da0` (covers f1057b9 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No GitHub reviews, inline comments or conversation comments on the PR; no check ran on the head (no CI on pull requests). The two stale Local Review entries (d799573, 91df12c) were ruled on by the Integrated Reviews at 2c3f5dd1a and 95149cc and fixed (480b4936f, 9fa8314); bp-ro-1b is present at test_merge_pr_gate.sh:766. The narrow Local Review at 005240da0 approved with 0 findings (suite 298 passed, mutation check on the _GATE_REC_COMMENT_ONLY guard).

### Findings
None open.

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-10 22:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner: "Yes" (merge #753).

## Local Review
**Status**: complete
**When**: 2026-12-11 08:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #757 at `39b1aa767`
**Depth**: Light (reason: one-line docs change; Light per handoff)
**Must-fix**: 0 | **Suggestions**: 1

### Findings
- [ ] (suggestion) Say the backport form is reserved: worktree_create.sh refuses any --branch matching it case-insensitively, so a `feature/ISSUE-<N>-<description>` whose description starts with `backport-` is refused too (what renamed #754's branch) — `AGENTS.md:47`

## Local Review
**Status**: complete
**When**: 2026-12-11 09:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #757 at `21cf807`
**Depth**: Light (reason: round 2 convergence check per handoff; one-line wording change to the round 1 suggestion)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.

Checked: the "reserved" claim matches worktree_create.sh, which refuses a --branch of the form feature/issue-<N>-backport-<base> without --backport (wt_branch_backport_base, case-insensitive) and whose header calls the form reserved; AGENTS.md is 200 lines (at budget). Cross-model skipped per handoff.

## Local Review
**Status**: complete
**When**: 2026-12-11 21:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #759 at `38f72a5`
**Depth**: Light (reason: 3-line addition to one test allowlist, no enforcement or governance file)
**Must-fix**: 0 | **Suggestions**: 0

### Findings
- [ ] No issues found. LGTM.
