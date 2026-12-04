---
issue: 691
---

# Issue #691 — Decide from exit codes and structured output, not a tool's message text

## Issue Review
**Status**: complete
**When**: 2026-12-04 13:45 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #691

### Scope Assessment

**Well-scoped?** Mostly. Three behaviour-deciding fixes, two firm-ups, one rule and tests fit one PR, but the PR is wide (Python check, three shell scripts, an adapter protocol, a doc). Land the CI fix (`evidence.py`) as the first commit so main goes green early; the rest can follow in the same PR as separate atomic commits.
**Right repo?** Yes. Everything named is workspace infrastructure (`.agent/`).
**Serves**: Trust, control and information; Easy to use; "A safeguard has to earn its cost" (a check that silently misfires on a reworded message does not earn it) — `docs/design.md#rules` (checks and safeguards; the implementer should pick the exact anchor from the section list)
**Design picture?** No change. This is a coding rule plus fixes, not a change to how the parts fit.
**Dependencies**: none identified. Main's red CI is the trigger, not a blocker.

Verified against source in this worktree: each cited site exists at roughly the stated line: `evidence.py:180` (`"unable to read" in res.err`), `worktree_remove.sh:602` (`grep -q 'Permission denied'`, together with `_status_rc`), `merge_pr.sh:2499` (`grep -qi "not mergeable"`), `_pr_base.sh:102` (`grep -q '(unverified)'`), `sitrep_background.sh:205` (`*"No such file or directory"*`).

Findings that sharpen scope:
- `worktree_remove.sh:602` is not message-only: it is `rc != 0 OR grep`. The text match is what catches the case where the status command exits 0 but stderr says denied. A readability test must cover that case (a git status that exits 0 with some paths unreadable), or the fix drops a protection. Name that case in the plan and test it with an unreadable directory.
- `merge_pr.sh:2499`: the issue says to read `mergeable` with `--json` after any merge failure. `mergeable` is `UNKNOWN` while GitHub computes it, so the retry must keep its existing re-poll; only the trigger changes (failure plus `CONFLICTING` or `UNKNOWN`, not a phrase). Retrying on any failure risks retrying a non-transient failure, so decide which states retry.
- `_pr_base.sh` and its adapter are two of our own scripts (rule 4). The header comment at lines 34 and 41 also documents the "(unverified)" passthrough, so the contract change must update that header and any tests that fake the adapter, and the adapter's human-readable message may keep the word.
- The "sweep again" instruction matters: my pattern search of `grep -q` on a message variable found only the `merge_pr.sh` case outside tests, so the issue's list looks complete for that pattern, but `case`/`[[ == *text* ]]` and Python `in err` forms need their own sweep (as `sitrep_background.sh` and `evidence.py` show). Tests that grep script output (many in `tests/`) are fine: they check our own messages.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Enforce what matters, as simply as possible | OK | Exit codes and direct state checks are the simplest checks that fail when the rule is broken. The fixes replace text interpretation with yes/no tests. |
| Test what breaks | Watch | The issue asks for a failing-first test for each fix and a different-wording test where wording was the trigger. Keep that for the three behaviour sites; for the `worktree_remove.sh` case a test with a real unreadable path is the right one, not a faked message. |
| A change includes its consequences | Watch | Updating `_pr_base.sh`'s contract changes its header and the adapter tests; the rule's new text in the guide changes what reviews apply (see the home recommendation). Count these as in scope, not follow-ups. |
| Only what's needed | OK | Message-only cases are explicitly left alone unless a fact is as cheap. Keep that boundary; record in the plan which were left and why. |
| Keep one current design | OK | No design change. |
| Put each thing at the level it applies to | OK | All workspace code; the rule is general across projects and belongs in workspace knowledge. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0004 / ADR-0005 (where to enforce) | Watch | Only relevant if the rule is also given an automated check; the issue proposes review-time enforcement only, which is the simplest and enough for now. |
| ADR-0013 (progress timeline) | Yes | This review entry follows it. |
| Others | No | No ADR is changed. |

### Consequences

- `_pr_base.sh` header comment (lines ~34, ~41) and its adapter tests change with the contract.
- `.agent/knowledge/principles_review_guide.md` changes (see the home recommendation); `docs/principles.md` does not.
- `script_reference.md` only if a script's interface changes (the adapter exit code or `key=value` line may).
- A plan should say, per site, which fact replaces the text, so review-plan can check it.

### Recommendations

- Home for the rule: no single "CLI best-practices" file exists (`.agent/knowledge/` holds `agent_cli_compatibility.md`, `github_cli_patterns.md`, `script_reference.md`). Put the rule in `.agent/knowledge/principles_review_guide.md` as added text in the existing "Enforce what matters, as simply as possible" row (Adherence: a check decides from exit status, structured output or a direct state check; Watch for: a script that branches on the wording of another tool's message). That guide is what review-issue, review-plan and review-code (and its static-analysis sub-review) read, so it reaches reviewers; the table is "one row per principle", so extend that row rather than adding one. Add a two-line pointer in `github_cli_patterns.md` for `gh` (prefer `--json`, read state after a failure), since script authors read that file when writing `gh` calls. No new principle and no AGENTS.md change (AGENTS.md is Ask-First and at its line budget).
- Split the fixes into atomic commits, with the `evidence.py` fix first so main's CI turns green before the rest is reviewed.
- For `worktree_remove.sh`, keep the "exit 0 but unreadable" case covered; test it with a real chmod-000 path, and run the test where root does not bypass permissions (skip with a stated reason if running as root).
- For `merge_pr.sh`, keep the existing mergeability re-poll; decide in the plan which `mergeable` values (`UNKNOWN`, `CONFLICTING`) trigger the retry.
- In the plan, list the message-only cases (`main.py` "dubious ownership", `sync.py` "Already up to date.", `update.py`) with a keep or fix decision each, and say what the final sweep covered (shell `grep`/`case`/`==` patterns and Python `in`/`re` on stderr), so the sweep is checkable.

### Actions
- [ ] Home for the rule: no single "CLI best-practices" file exists (`.agent/knowledge/` holds `agent_cli_compatibility.md`, `github_cli_patterns.md`, `script_reference.md`). Put the rule in `.agent/knowledge/principles_review_guide.md` as added text in the existing "Enforce what matters, as simply as possible" row (Adherence: a check decides from exit status, structured output or a direct state check; Watch for: a script that branches on the wording of another tool's message). That guide is what review-issue, review-plan and review-code (and its static-analysis sub-review) read, so it reaches reviewers; the table is "one row per principle", so extend that row rather than adding one. Add a two-line pointer in `github_cli_patterns.md` for `gh` (prefer `--json`, read state after a failure), since script authors read that file when writing `gh` calls. No new principle and no AGENTS.md change (AGENTS.md is Ask-First and at its line budget).
- [ ] Split the fixes into atomic commits, with the `evidence.py` fix first so main's CI turns green before the rest is reviewed.
- [ ] For `worktree_remove.sh`, keep the "exit 0 but unreadable" case covered; test it with a real chmod-000 path, and run the test where root does not bypass permissions (skip with a stated reason if running as root).
- [ ] For `merge_pr.sh`, keep the existing mergeability re-poll; decide in the plan which `mergeable` values (`UNKNOWN`, `CONFLICTING`) trigger the retry.
- [ ] In the plan, list the message-only cases (`main.py` "dubious ownership", `sync.py` "Already up to date.", `update.py`) with a keep or fix decision each, and say what the final sweep covered (shell `grep`/`case`/`==` patterns and Python `in`/`re` on stderr), so the sweep is checkable.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 13:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review's actions change no scope; they are directions for the plan)
**After**: issue-actions
**Decision**: proceed

The plan takes the review's four points: worktree_remove keeps the exit-0-but-unreadable case (tested with a chmod-000 path, skipped as root); merge_pr keeps its re-poll and names the mergeable states that trigger the retry; _pr_base's header and adapter tests are in scope; the sweep also covers case/== patterns and Python in/re checks on stderr. The evidence.py fix is the first commit. The rule goes in principles_review_guide.md, in the "Enforce what matters, as simply as possible" row, with a short pointer in github_cli_patterns.md; AGENTS.md is not touched. The owner said "sounds good" to the rule's home (2026-12-04).

## Plan Authored
**Status**: complete
**When**: 2026-12-04 14:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-691/plan.md` at `1334674a`

Six atomic commits, evidence.py (CI fix) first: partial-clone and rc-based decision, direct readability check in worktree_remove (chmod-000 test, skipped as root), merge_pr retries once after any failure via the mergeable poll, repo_pin gets a third `unverified` field, sitrep_background uses a state check; then the rule in the review guide row with a github_cli_patterns pointer. Sweep and keep decisions for message-only cases are in the plan.
