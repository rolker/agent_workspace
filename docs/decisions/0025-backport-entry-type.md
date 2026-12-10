# ADR-0025: The `## Backport` Entry Type

## Status

Accepted (2026-12-10, issue 520). Supersedes the entry-type tables of
[ADR-0013](0013-progress-md-entry-type-vocabulary.md) (its Decision
table, its required-field table and its correlation-key table): the
tables below are those three with one entry type added, `## Backport`:
a `## Backport` row in the Decision table, and `## Backport` named in the
PR / branch row of the other two (the required-field row also notes that
`backport.sh` writes `**Branch**`). Every other row is ADR-0013's, word for
word; only its links into ADR-0013's own sections now point at that ADR.
The rows stay as ADR-0013 wrote them even where a later ADR narrowed one
(ADR-0014's scoped exception lets `/run-issue` write `## Checkpoint` on
the owner's behalf, and still applies). Everything else in ADR-0013 (the
schema, the `**When**` rule, consuming by entry-type filter, predecessor
recognition, non-migration) stands.

## Context

Issue 520 adds a kind of work: carrying an issue's merged fix to a second
branch `<base>` of the same repository. `.agent/scripts/backport.sh` makes
the backport branch `feature/issue-<N>-backport-<base>`, picks the source
pull request's commits onto it and opens its pull request. The loop
(`dispatch_phase.sh next`), the merge gate (`merge_pr.sh`) and the retry
after a conflict all need a record of what was picked, onto which base
commit, whether a pick was resolved by hand, and, after a conflict, which
commit conflicted and which were not picked. No existing entry type says
this: an `## Implementation` records work done against a plan, and a
backport has none.

ADR-0013's Consequences say a new entry type is introduced by a
superseding ADR, since it changes ADR-0013's Decision table, which
[ADR-0008](0008-permit-cross-reference-addendums-in-adrs.md) does not
allow as an addendum.

## Decision

Add `## Backport`. Workflow skills and scripts writing to `progress.md`
use one of these entry types:

| Entry type | Writer | Purpose |
|---|---|---|
| `## Issue Review` | `review-issue` | Result of evaluating an issue against principles + ADRs before work begins. |
| `## Plan Authored` | `plan-task` | Marker that a plan was committed and a draft PR opened. References the plan-commit SHA. |
| `## Plan Review` | `review-plan` | Independent evaluation of a committed plan; verdict + findings checklist. |
| `## Local Review` | `review-code` post-PR | Local pre-merge review of an existing PR. |
| `## Local Review (Pre-Push)` | `review-code` pre-push | Local review of unpushed commits before opening / updating a PR. |
| `## Integrated Review` | `triage-reviews` | Unified findings table integrating local-review entries + GitHub-side reviews; flags cross-source confirmations. |
| `## External Review` | *(read-only predecessor; see [ADR-0013's Predecessor recognition](0013-progress-md-entry-type-vocabulary.md#predecessor-recognition))* | Historical per-PR findings table from a single source, as written by this workspace's `triage-reviews` before its issue-#269 PR-C rename. |
| `## Implementation` | `address-findings` (and any future `implement` skill) | Marker that implementation work completed; references the final commit SHA(s). |
| `## Checkpoint` | Human (owner), attesting a sequencing pause was exercised | Durable, field-checked record that a plan's named checkpoint (e.g. issue #269's "checkpoint after PR B") was observed before dependent work resumed. Required fields are defined by the checkpoint's own plan section, not fixed here — issue #269's checkpoint requires `**PR**`, `**Review entry SHA**`, `**Resolver-hit**`, and `**Decision summary URL**`. |
| `## Merge (report-only)` | `.agent/scripts/merge_pr.sh`, via `progress_append.sh` | Durable record of a report-only merge-gate pass where at least one precondition failed — see issue #269 PR F. |
| `## Merge (unreviewed)` | `.agent/scripts/merge_pr.sh`, via `progress_append.sh` (`--force-unreviewed` bypass) | Audit record that a merge bypassed the gate's preconditions entirely — see issue #269 PR F. |
| `## Backport` | `.agent/scripts/backport.sh`, via `progress_append.sh` | Record of an issue's merged fix carried to a second branch `<base>`: what was picked, onto which base commit, which picks were resolved by hand, and after a conflict which commit conflicted. |

A `## Backport` is written only on the backport branch
`feature/issue-<N>-backport-<base>`, in that branch's own timeline
`issue-<N>/backport-<slug>/progress.md`, never in `issue-<N>/progress.md`,
so the two never collide when one branch is merged into the other. Its
fields: `**Source-PR**` (`#<M>`), `**Source-Commits**` (each source
commit picked, with its `git patch-id --stable`), `**Backport-Commits**`,
`**Base**` (`origin/<base> at <sha>`, the commit picked onto),
`**Read-from**` (the source timeline's ref and commit),
`**Hand-Resolved**` (every pick resolved by hand, when any), and on a
**Status**: failed entry `**Conflict**` (the commit whose pick
conflicted) and `**Not-Picked**`.

Required correlation field:

| Entry type | Required field |
|---|---|
| `## Issue Review` | `**Issue**: #<N>` |
| `## Plan Authored`, `## Plan Review` | `` **Plan**: `<path>` at `<plan-commit-sha>` `` (commit SHA, not blob SHA — see [Consume by entry-type filter](0013-progress-md-entry-type-vocabulary.md#consume-by-entry-type-filter)) |
| `## Local Review`, `## Local Review (Pre-Push)`, `## Integrated Review`, `## External Review`, `## Implementation`, `## Merge (report-only)`, `## Merge (unreviewed)`, `## Backport` | `` **PR**: #<N> at `<sha>` `` (or `` **Branch**: <name> at `<sha>` `` if no PR exists yet; `backport.sh` writes `**Branch**`) |
| `## Checkpoint` | No single canonical correlation field — see the Decision table's `## Checkpoint` row; required fields are the plan section that defines the checkpoint. |

Correlation key for consumers:

| Entry type | Correlation key |
|---|---|
| `## Issue Review` | issue number (no SHA — issue body is the reference) |
| `## Plan Authored`, `## Plan Review` | plan-commit SHA — the SHA of the commit that last updated `plan.md` (not the PR head, not the file's blob SHA) |
| `## Local Review`, `## Local Review (Pre-Push)`, `## Integrated Review`, `## External Review`, `## Implementation`, `## Merge (report-only)`, `## Merge (unreviewed)`, `## Backport` | PR / branch head SHA |
| `## Checkpoint` | none defined generically — this entry type correlates to the plan section that named the checkpoint, not to a PR/branch/plan SHA; consumers that need to verify it (e.g. `test_checkpoint_269.sh`) check its required fields directly. |

## Consequences

**Positive:**
- `dispatch_phase.sh next`, `merge_pr.sh` and `backport.sh`'s own retry
  read one record of a backport, by type, as ADR-0013 asks of every
  consumer.
- The merge gate can tell a clean backport (no `**Hand-Resolved**`, a
  complete entry) from one with code no one reviewed.

**Negative:**
- One more entry type for `progress_read.py`, `_progress_entry.sh` and
  the loop to know; a later type again needs a superseding ADR.

## References

- [ADR-0013](0013-progress-md-entry-type-vocabulary.md) — the vocabulary
  this ADR's tables supersede; its other rules stand.
- [ADR-0008](0008-permit-cross-reference-addendums-in-adrs.md) — why a new
  entry type is a new ADR rather than an addendum.
- Issue [#520](https://github.com/rolker/agent_workspace/issues/520) — the
  backport kind of work.
