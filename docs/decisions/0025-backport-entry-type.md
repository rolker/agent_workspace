# ADR-0025: The `## Backport` Entry Type

## Status

Accepted (2026-12-10, issue 520). Supersedes the entry-type tables of
[ADR-0013](0013-progress-md-entry-type-vocabulary.md) (its Decision
table, its required-field table and its correlation-key table): the
tables below are those three with one entry type added, `## Backport`.
Everything else in ADR-0013 (the schema, the `**When**` rule, consuming
by entry-type filter, predecessor recognition, non-migration) stands.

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
| `## External Review` | *(read-only predecessor; see ADR-0013's Predecessor recognition)* | Historical per-PR findings table from a single source. |
| `## Implementation` | `address-findings` and the dispatched implement pass | Marker that implementation work completed; references the final commit SHA(s). |
| `## Checkpoint` | Human (owner), or `/run-issue` on the owner's behalf (ADR-0014) | Durable, field-checked record of a checkpoint's answer. |
| `## Merge (report-only)` | `.agent/scripts/merge_pr.sh`, via `progress_append.sh` | Durable record of a report-only merge-gate pass where at least one precondition failed. |
| `## Merge (unreviewed)` | `.agent/scripts/merge_pr.sh`, via `progress_append.sh` (`--force-unreviewed` bypass) | Audit record that a merge bypassed the gate's preconditions. |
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
| `## Plan Authored`, `## Plan Review` | `` **Plan**: `<path>` at `<plan-commit-sha>` `` |
| `## Local Review`, `## Local Review (Pre-Push)`, `## Integrated Review`, `## External Review`, `## Implementation`, `## Merge (report-only)`, `## Merge (unreviewed)`, `## Backport` | `` **PR**: #<N> at `<sha>` `` (or `` **Branch**: <name> at `<sha>` `` if no PR exists yet; `backport.sh` writes `**Branch**`) |
| `## Checkpoint` | No single canonical correlation field (ADR-0013). |

Correlation key for consumers:

| Entry type | Correlation key |
|---|---|
| `## Issue Review` | issue number |
| `## Plan Authored`, `## Plan Review` | plan-commit SHA |
| `## Local Review`, `## Local Review (Pre-Push)`, `## Integrated Review`, `## External Review`, `## Implementation`, `## Merge (report-only)`, `## Merge (unreviewed)`, `## Backport` | PR / branch head SHA |
| `## Checkpoint` | none defined generically (ADR-0013) |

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
