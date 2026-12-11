# Plan: merge_pr.sh refuses feature/ISSUE-<N>-<desc> branches that AGENTS.md allows

## Issue

https://github.com/rolker/agent_workspace/issues/755

## Context

`merge_pr.sh` (branch classifier, around lines 877-893) matches `[Ii]ssue-` in the owning form, so `feature/Issue-N` passes but `feature/ISSUE-N-desc`, which AGENTS.md allows, is not read as an issue branch and is refused. The sibling form `feature/<repo>-issue-<N>` is case-sensitive too, and the sed has the same gap. The other branch parsers (`capture.sh`, `backport.sh`, `_resolve_work_plans_dir.sh`, `_worktree_helpers.sh`) already ignore case (issue review).

## Approach

1. **Classifier** — in `.agent/scripts/merge_pr.sh`, match `issue` case-insensitively in both forms: the owning form `^feature/issue-([0-9]+)` and the sibling sed `^feature/([A-Za-z0-9_.-]+-)?issue-([0-9]+).*`. Use `[Ii][Ss][Ss][Uu][Ee]` in the bash regex and the `I` flag of GNU sed is avoided (portable): spell the class out in both. Keep the owning form tested first, so `feature/issue-520-backport-jazzy-issue-42` (and `feature/ISSUE-520-backport-jazzy-ISSUE-42`) still resolves to the first number.
2. **Comments** — update the header (lines 19-20) to name `feature/ISSUE-<N>-<description>` (case ignored) and the classifier comment (877-889) to say case is ignored in both forms and that ordering still protects the backport form.
3. **Tests** — in `.agent/scripts/tests/test_merge_pr_gate.sh`, beside the backport cases (bp-1..bp-5, which already rename the sandbox branch), add cases that the gate reads the issue from `feature/ISSUE-7-fix-thing`, from the sibling form `feature/<repo>-ISSUE-7`, and that `feature/ISSUE-7-backport-jazzy-ISSUE-42` resolves to issue 7 (still the backport folder). Run them first against the unchanged script to see them fail, then with the fix. If the existing sandbox helper cannot carry the sibling form (package worktree), cover that form by extracting nothing new: a small case that sources/greps is not accepted; use the same sandbox with the branch renamed and check the refusal message no longer says "not an issue branch" (read the exact text from the script).

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/merge_pr.sh` | Case-insensitive `issue` in both classifier forms; header and comment |
| `.agent/scripts/tests/test_merge_pr_gate.sh` | New cases for ISSUE forms and the uppercase backport form |

## Prior Art

The other branch parsers already accept any case (`_resolve_work_plans_dir.sh` `records_backport_sub`, tested in `test_resolve_work_plans_dir.sh`; `test_capture.sh` for `ISSUE-91`). Taken as the model; nothing new is built.

## Serves

A safeguard has to earn its cost (a gate that refuses a documented branch form costs trust without protecting anything); `docs/design.md#the-design` (review-loop merge gate).

## Design Picture

No change to the design picture.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Verify before claiming / test with fix | Tests fail on current code, pass after |
| Fix it completely | Both forms and the backport ordering covered; sweep found no other case-sensitive parser |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0012 | Yes | Sibling form keeps the owning-form-first ordering that the comment documents |
| ADR-0013 | No | Timeline keyed by issue number |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Classifier forms | Header lines 19-20, classifier comment | Yes |

## Open Questions

- None.

## Estimated Scope

Single PR.
