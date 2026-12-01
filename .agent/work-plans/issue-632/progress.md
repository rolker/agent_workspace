---
issue: 632
---

# Issue #632 — sitrep: report roadmap rows whose issue is closed, and open issues with a part merged

## Issue Review
**Status**: complete
**When**: 2026-11-30 12:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #632

### Scope Assessment

**Well-scoped?** Yes — one read-only script, one skill step, one test file, one reference row. The "Done when" list is checkable. One gap: it says tests go "in the sit-rep's suite", but the suite is one file per script (`test_sitrep_checks.sh`, `test_sitrep_ci_main.sh`, `test_sitrep_root.sh`); a new script gets its own `test_sitrep_<name>.sh` in `.agent/scripts/`.
**Right repo?** Yes — workspace tooling (`.agent/scripts/`, the sit-rep skill). The trial script lives on a machine's git-ignored scratchpad and names no project.
**Serves**: Trust, control and information (stale carried work becomes visible); also "A safeguard has to earn its cost" (a model-free check replacing manual review) — `docs/design.md#documentation-layers` (the Direction row, which lists the Problems checks)
**Design picture?** Changes `docs/design.md#documentation-layers`: the Direction row enumerates the sit-rep's Problems checks, and this adds two more plus a second GitHub read (the row says "GitHub's last verdict on the default branch" only). The issue records the owner's decision to keep both checks (2026-11-30), so no design question is open; the design row and a Change log line must be updated in the same PR.
**Dependencies**: none blocking. Issue 408 (sit-rep says how far in-flight work is from making the next step true) may share the "Part of" reading; the issue already scopes it out. Issue 621 (local LLM trial) is the origin.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Action needed | The Direction row of `docs/design.md#documentation-layers` lists what Problems reads; the PR must add the two checks and the second GitHub read there, with a Change log row. The issue's "Done when" lists `script_reference.md` and the skill text but not `design.md`. |
| A change includes its consequences | Action needed | `sitrep_root.sh` prints one `check_<name>=run\|skipped (<why>)` line per Problems check and `test_sitrep_root.sh` covers them; the new checks' skip rules (no GitHub repository, no roadmap, no rows naming an issue) belong in that same mechanism, not re-decided in the new script. Not in the issue's "Done when". |
| Look for prior art before building | Action needed | Name what is reused: `update_roadmap.sh` already finds the roadmap row for an issue (so the stale check can share its row grammar and say why it missed these six), `sitrep_checks.sh` already parses roadmap rows, `sitrep_ci_main.sh` already sets the pattern for bounded read-only `gh` calls on github.com, and `_issue_helpers.sh` is the git-bug-first issue lookup (ADR-0010). The issue only names the trial's regexes. |
| Test what breaks | OK | The listed cases are the right ones. Add: an issue that cannot be read (network or `gh` failure) reports "could not read", never "no findings"; a closed issue reopened; a roadmap row naming several issues. |
| Only what's needed | OK | Two checks, each with a stated, measured problem (6 stale rows, 18 part-merged issues). No model, no new store. |
| Know whether it works | Watch | The "Not in this issue" item (why `update_roadmap.sh` missed the rows) is deferred "once the report shows whether new ones keep appearing". Say where that look is recorded (an issue or a roadmap deferral with a revisit date) so it is not forgotten. |
| Give the user what they need now | Watch | One Problems line with a count and the list lower down is the right shape; make each finding print the issue number with its title, not a bare number. |
| Put each thing at the level it applies to | OK | Reads the session's root (`sitrep_root.sh`), works for a project root with a GitHub repository; no project names in committed tests. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0010 — git-bug is optional | Yes | Issue state (closed date) and issue lookup: use `_issue_helpers.sh` or `gh`, degrade gracefully. Pull requests are not in git-bug, so `gh` is required for check 2; print a skip line without it. |
| 0016 — Session roots and the user tier | Yes | The script resolves the root through `sitrep_root.sh` and is not promoted to the user tier unless it carries the inert guard; follow `test_user_tier_guard.sh` if listed. |
| 0017 — Design document is the current picture | Yes | See the Keep one current design row. No new ADR needed. |
| 0022 — A part owns its inside | Watch | `sitrep_checks.sh` follows sub-roadmaps; say whether stale-row detection reads only the root's roadmap or also each part's. Reading the root's only is simplest; state it. |
| 0004/0005 — Enforcement | No | Reporting only, not a rule. |

### Consequences

- `.agent/knowledge/script_reference.md`: new row (already in the issue).
- `.claude/skills/sitrep/SKILL.md` step 6 (and the closing report layout): describe both findings (already in the issue).
- `docs/design.md#documentation-layers` Direction row and Change log.
- `sitrep_root.sh` header and `check_<name>` lines, with `test_sitrep_root.sh`.
- If the script is `make`-visible or listed in a script manifest (`.agent/user_tier_scripts.txt`), update that too.

### Recommendations

- Add `docs/design.md#documentation-layers` (Direction row plus Change log) to "Done when".
- Route the new checks' skip decisions through `sitrep_root.sh`'s `check_<name>` lines, with a case in `test_sitrep_root.sh`.
- Put the tests in a new `test_sitrep_<name>.sh` beside the other sit-rep tests, fed by fake `gh` output, and add the unreadable-GitHub case (reports "could not read", not "none found").
- In the plan, name the prior art taken (`update_roadmap.sh` row grammar, `sitrep_ci_main.sh` bounded `gh` pattern, `_issue_helpers.sh`) and what is left behind from the trial script.
- Bound the `gh` reads (timeout, list limit) as `sitrep_ci_main.sh` does, and report a list that hit its limit as incomplete rather than complete.
- State that only the session root's own roadmap is checked for stale rows (parts' sub-roadmaps are not followed), or follow them; decide in the plan.
- Record where the deferred "why did `update_roadmap.sh` miss these rows" look is tracked (open issue or roadmap deferral with a revisit date).

### Actions
- [ ] The Direction row of `docs/design.md#documentation-layers` lists what Problems reads; the PR must add the two checks and the second GitHub read there, with a Change log row. The issue's "Done when" lists `script_reference.md` and the skill text but not `design.md`.
- [ ] `sitrep_root.sh` prints one `check_<name>=run|skipped (<why>)` line per Problems check and `test_sitrep_root.sh` covers them; the new checks' skip rules (no GitHub repository, no roadmap, no rows naming an issue) belong in that same mechanism, not re-decided in the new script. Not in the issue's "Done when".
- [ ] Name what is reused: `update_roadmap.sh` already finds the roadmap row for an issue (so the stale check can share its row grammar and say why it missed these six), `sitrep_checks.sh` already parses roadmap rows, `sitrep_ci_main.sh` already sets the pattern for bounded read-only `gh` calls on github.com, and `_issue_helpers.sh` is the git-bug-first issue lookup (ADR-0010). The issue only names the trial's regexes.
- [ ] Add `docs/design.md#documentation-layers` (Direction row plus Change log) to "Done when".
- [ ] Route the new checks' skip decisions through `sitrep_root.sh`'s `check_<name>` lines, with a case in `test_sitrep_root.sh`.
- [ ] Put the tests in a new `test_sitrep_<name>.sh` beside the other sit-rep tests, fed by fake `gh` output, and add the unreadable-GitHub case (reports "could not read", not "none found").
- [ ] In the plan, name the prior art taken (`update_roadmap.sh` row grammar, `sitrep_ci_main.sh` bounded `gh` pattern, `_issue_helpers.sh`) and what is left behind from the trial script.
- [ ] Bound the `gh` reads (timeout, list limit) as `sitrep_ci_main.sh` does, and report a list that hit its limit as incomplete rather than complete.
- [ ] State that only the session root's own roadmap is checked for stale rows (parts' sub-roadmaps are not followed), or follow them; decide in the plan.
- [ ] Record where the deferred "why did `update_roadmap.sh` miss these rows" look is tracked (open issue or roadmap deferral with a revisit date).

## Checkpoint
**Status**: complete
**When**: 2026-11-30 20:41 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: issue-actions
**Decision**: proceed

Q1 "Go on to the plan with F1 to F7 handed to it as requirements?": the owner chose "Proceed (Recommended)". F1 to F7 are the seven distinct actions of the Issue Review (design document row and change log; skip rules through sitrep_root.sh's check lines; reuse of update_roadmap.sh, sitrep_ci_main.sh and the git-bug-first lookup; a new sit-rep test file with the GitHub-unreadable case; bounded gh reads with a limit reported as incomplete; root's own roadmap only, or follow sub-roadmaps, decided in the plan; where the look at why update_roadmap.sh missed six rows is tracked).

Q2 "Where should the put-off look at why update_roadmap.sh missed six rows be kept?": the owner chose "In this issue's plan (Recommended)": the plan includes finding out why; a fix to update_roadmap.sh goes in the same pull request if it is small, else a new issue.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 21:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-632/plan.md` at `7556e25d`

One read-only script, sitrep_carried.sh, reads issues and merged pull requests from GitHub (bounded gh, a full list reported as incomplete) and prints stale roadmap rows and part-merged issues; skip rules go through two new check lines in sitrep_root.sh. Missed rows traced to update_roadmap.sh reading fixed columns (two rows) plus issues closed before the script or as not planned (three rows); the plan fixes the first through a shared header-driven row reader.
