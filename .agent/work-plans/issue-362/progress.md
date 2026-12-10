---
issue: 362
---

# Issue #362 — Clean triage routes to the findings checkpoint: the unticked 'No issues found' placeholder counts as open

## Implementation
**Status**: complete
**When**: 2026-12-10 10:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-362 at `aa7fb16c`

Light-level trial (issue 544): one review, no plan.

**Done:** both fix directions from the issue.
- Dispatcher: `pr_start.is_lgtm_placeholder` now covers an Integrated Review. That entry writes no verdict or summary counts, so the box counts as the placeholder only when its text is exactly `No issues found. LGTM.` (nothing after it), it sits under `### Findings`, and no other box there is open. `dispatch_phase.sh` rows 19-21 filter with it, as `review_progress.sh findings` and `sources` already did through the same predicate (so `findings` now reports no open item for that entry too).
- Triage: `triage-reviews` step 7 says an entry with no findings writes the plain line `None open.` under `### Findings`, never a checkbox. `address-findings` step 2 and `review_progress.sh`'s comments describe the Integrated Review case.

**Tests:** `test_dispatch_phase.sh`: row 20 with only the placeholder routes to checkpoint:merge; the placeholder beside an open finding, and an annotated placeholder, route to checkpoint:findings. `test_address_findings.sh`: the same three cases for `findings`. Both new "clean" cases fail on the old code (run against HEAD's scripts).

**Suites:** `test_dispatch_phase.sh` 247 passed; `test_address_findings.sh` 27 passed (after black's reformat). `run_script_tests.sh --files <the 7 changed files>`: 70 of 71 suites passed; `test_script_tests_hook_scope.sh` failed 2 cases (`test_inspiration_sources.sh` and `test_records_ref_fallback.sh` have no ROOT_READERS entry), and fails the same 2 on `main` unchanged, so not this change's.

**Not checked:** a real `/run-issue` triage writing the new `None open.` line (skill text only); CI.

## Local Review
**Status**: complete
**When**: 2026-12-10 12:00 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Verdict**: approved

**PR**: #749 at `68e23a5`
**Depth**: Standard (reason: enforcement scripts and skill files touched)
**Must-fix**: 0 | **Suggestions**: 3

### Findings
- [ ] (suggestion, codex) a wrapped annotation on the line after the LGTM box is dropped by the parser, so the box looks bare and routes to merge — `.agent/scripts/pr_start.py:220`
- [ ] (suggestion, codex) an older clean triage wrote the sole box "No issues found." without "LGTM." (issue-539 progress.md:352) and still routes to findings — `.agent/scripts/pr_start.py:220`
- [ ] (suggestion, gemini) tests lack the placeholder beside a checked box and two duplicate placeholders — `.agent/scripts/tests/test_dispatch_phase.sh:778`
