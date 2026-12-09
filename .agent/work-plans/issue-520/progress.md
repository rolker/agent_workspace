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
