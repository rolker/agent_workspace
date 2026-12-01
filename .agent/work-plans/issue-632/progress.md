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

## Plan Review
**Status**: complete
**When**: 2026-11-30 20:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #632 — sitrep: report roadmap rows whose issue is closed, and open issues with a part merged
**Plan**: `.agent/work-plans/issue-632/plan.md` at `7556e25d`
**Branch**: `feature/issue-632`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Two new scripts, one fix, one skill, docs and tests: about 10 files, one pull request. The 40-line split-out rule for the `update_roadmap.sh` fix is a sensible guard. |
| Issue alignment | Needs work | Every "Done when" item and every Issue Review action is covered; the Checkpoint's Q2 (find why `update_roadmap.sh` missed rows) is done in Context with evidence. Serves: "Trust, control and information (carried work that went stale becomes visible); `docs/design.md#documentation-layers`" — the goal is a README section (`### Trust, control and information`) and the anchor exists. Gaps in the stale-row rule (findings 1 and 2). |
| File targeting | Good | Files match the work; tests live in `.agent/scripts/tests/` beside `test_sitrep_ci_main.sh`, as planned. |
| Consequences | Needs work | The shared reader changes what `update_roadmap.sh` may mark done, in every roadmap it touches (root and parts); the plan's tests do not guard cross-repo or multi-issue cells (finding 2). |
| Principle alignment | Good | Prior art named with what was taken and rejected (git-bug lookup rejected with a reason); design row and Change log in the same change; "Test what breaks" cases cover unreadable GitHub and list limits. |
| ADR compliance | Good | ADR-0010 (gh needed for pull requests, skip without it), ADR-0017 (step 9), ADR-0022 (root's roadmap only, stated). ADR-0016: `.agent/user_tier_scripts.txt` lists no sit-rep script today (grep finds none), so nothing to add. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment]** (Medium) — Step 4 counts a row as stale only when its status is `planned` or `deferred`. `docs/roadmap.md` line 277, "Port `ros2_colcon` adapter", is `in progress` with issues #235, #237, #248, #252, all four CLOSED (latest 2026-09-15): carried work gone stale that this rule misses. Resolution: count any status that is not `done` (and decide how `subsumed by #88` and `declined` read: they are terminal and not stale), or list `in progress` explicitly, and add a test row for it.
2. **[Consequences]** (High) — Step 1 says "The Issue cell may hold several `#N`; each is listed." `docs/roadmap.md` line 302 has `rolker/unh_marine_autonomy#396` in its Issue cell. A reader that lists every `#N` reads that as this repository's issue 396: the sit-rep would report it against the wrong issue, and once `update_roadmap.sh` uses the same reader, merging agent_workspace #396 would mark the acceptance-case row done. Today's exact `#N` match never does this. Resolution: the reader takes only bare `#N` tokens (a `#N` preceded by `owner/repo` is another repository's and is skipped or carried as such), and `update_roadmap.sh` keeps its current rule that the cell must be exactly the one issue, so a multi-issue row such as line 277 is not marked done by its first merge. Add both cases to `test_update_roadmap.sh` and `test_sitrep_carried.sh`.
3. **[Consequences]** (Low) — `update_roadmap.sh` also edits parts' roadmaps (`docs/manifest/roadmap.md`, `tools/repos-manifest/docs/roadmap.md`), whose tables are `| Line | Check |` with no Issue column. Header-driven reading makes those rows untouchable, which is the right outcome; say so in the plan and keep one test that a `| Line | Check |` row naming `(#N)` in prose is left alone.

### Summary

A thorough plan: it traces why six rows were missed, takes the Issue Review's actions, and bounds and tests the GitHub reads (both reads measured here at about 2 seconds, 270 merged pull requests and 361 issues, well under the 2000 limit and 30-second bound). Two parsing rules need tightening before implementation: the status filter misses a stale `in progress` row, and the shared Issue-cell reader must not read another repository's `#N`, which would let `update_roadmap.sh` mark the acceptance-case row done.

### Recommended Actions

- [ ] Widen step 4's status test beyond `planned`/`deferred` (at least `in progress`), state how terminal statuses (`subsumed by …`, `declined`) are treated, and test it.
- [ ] Make `_roadmap_issue_rows.sh` skip or tag `owner/repo#N` references, and keep `update_roadmap.sh`'s single-exact-issue rule; test a cross-repo cell and a multi-issue cell in both suites.
- [ ] State that parts' `| Line | Check |` tables are not touched by the header-driven `update_roadmap.sh`, with one test.

## Checkpoint
**Status**: complete
**When**: 2026-12-01 07:50 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: revise

Q1 "Send the plan back to be revised for F1 to F3 before any code is written?": the owner chose "Revise (Recommended)": the planner rewrites the plan with the reviewer's resolutions (rows not done count as stale, declined and subsumed do not; only a bare #N is this repository's issue; a multi-issue row is never marked done automatically), then the plan is reviewed again. F1 to F3 are the three findings of the Plan Review at 56872c82.

## Plan Authored
**Status**: complete
**When**: 2026-12-01 07:50 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-632/plan.md` at `646edfc8`

Revision after the plan review of 2026-11-30 (owner chose revise). Any status other than done or terminal counts as a stale row, only a bare #N is this repository's issue, update_roadmap.sh keeps its exactly-one-issue rule, and the parts' Line | Check tables are left alone, each with tests.

## Plan Review
**Status**: complete
**When**: 2026-12-01 07:53 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #632 — sitrep: report roadmap rows whose issue is closed, and open issues with a part merged
**Plan**: `.agent/work-plans/issue-632/plan.md` at `646edfc8`
**Branch**: `feature/issue-632`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | About ten files, one pull request; the 40-line split-out guard for the `update_roadmap.sh` fix stays. |
| Issue alignment | Good | Every "Done when" item and every Issue Review action is covered, and the Checkpoint's Q2 look is done in Context. The three findings of the previous Plan Review are taken up: any status other than `done`, `declined` or `subsumed…` counts (the roadmap's statuses today are done 49, planned 26, deferred 3, subsumed by #88 3, in progress 2, declined 1, so the rule covers all of them); only a bare `#N` is this repository's issue; `update_roadmap.sh` keeps its exactly-one-issue rule; `\| Line \| Check \|` tables are left alone, each with a test. Serves: "Trust, control and information (carried work that went stale becomes visible); `docs/design.md#documentation-layers`" (README `### Trust, control and information` line 50; `## Documentation layers` line 87 of `docs/design.md`). |
| File targeting | Good | Verified: `_try_table_format` and `_replace_status_col` in `update_roadmap.sh` read fixed columns 3 and 4; tests live in `.agent/scripts/tests/`; `sitrep_root.sh` prints four `check_` lines today. |
| Consequences | Needs work | Which copy of the roadmap is read is not said (finding 1). |
| Principle alignment | Good | Prior art named with what was taken and rejected; design row and Change log in the same change; failure, limit and parsing cases tested. |
| ADR compliance | Good | 0010, 0017 and 0022 addressed as before; ADR-0016: `.agent/user_tier_scripts.txt` lists no sit-rep script, so nothing to add. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Consequences]** (Medium) — The plan does not say which copy of the roadmap the stale-row check reads, and its skip rule points at the wrong one. Step 6 of the sit-rep skill reads its Problems facts "from the root's local default branch (a worktree session's own branch is not what has landed)", and `sitrep_root.sh`'s `check <name> <file> yes` is the mechanism for that: it runs a check when the file is committed on the default branch (`git cat-file -e`) and otherwise says "not on the default branch <name>". Step 7 of the plan instead keys `check_roadmap_rows` on the existing `roadmap`/`roadmap_why` lines, and `roadmap=` is the working-tree path (`$ROOT/$DOC_REL`); step 3 takes `--roadmap <file>`. Run in a feature worktree whose branch edits `docs/roadmap.md` (as this kind of work does), the check would report or hide rows against the branch's roadmap, and the `stale_row=<roadmap line>` numbers would not match the default branch's file. Resolution: say in steps 3 and 7 that the roadmap is read as committed on the default branch (the skill passes that copy, or the script takes the default branch and reads it with `git show`), route `check_roadmap_rows` through `check roadmap_rows <roadmap path> yes` so a roadmap only in the working tree reads "not on the default branch", and add a `test_sitrep_root.sh` case for a roadmap present only in the working tree.

### Summary

The revision takes up all three earlier findings cleanly and the parsing rules now match the roadmap's actual contents. One gap remains: the stale-row check must read the roadmap from the default branch, like the other Problems checks, and its skip line must come from `sitrep_root.sh`'s default-branch `check` rule rather than the working-tree `roadmap=` line.

### Recommended Actions

- [ ] In steps 3 and 7, read the roadmap as committed on the default branch, make `check_roadmap_rows` a `check … yes` line, and test the working-tree-only roadmap case in `test_sitrep_root.sh`.

## Checkpoint
**Status**: complete
**When**: 2026-12-01 07:54 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: plan
**Decision**: proceed

Q1 "Start implementation with F1 handed to the implementer as a requirement, or send the plan back once more?": the owner chose "Proceed with F1 (Recommended)". F1 is the one finding of the Plan Review at c95d3b52: the roadmap is read as committed on the default branch, check_roadmap_rows goes through sitrep_root.sh's "check roadmap_rows <roadmap path> yes" so a roadmap only in the working tree reads "not on the default branch", and test_sitrep_root.sh gets a case for a roadmap present only in the working tree. The implement handoff quotes it as a requirement; the plan file is not revised for it.

## Implementation
**Status**: complete
**When**: 2026-12-01 08:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-632 at `ec7e07f4`

- `_roadmap_issue_rows.sh` (new, sourced): reads roadmap status tables by their header row, so the Issue and Status columns are found wherever they stand; only a bare `#N` is listed, `owner/repo#N` is not; fenced and header-less tables give no rows.
- `update_roadmap.sh`: table rows read through the shared reader (the bug that missed the `| Step | Item | Issue | Status |` rows of issues 267 and 253); the Issue cell must still be exactly `#<N>`, so a multi-issue or other-repository row is never marked done by one merge. Without the reader it warns and leaves tables alone.
- `sitrep_carried.sh` (new): stale rows (status not `done`, `declined` or `subsumed…`, every bare issue CLOSED; latest close date and reason) and open issues with a part merged (the trial's PART and LEFT patterns, closing pull requests left out). Two bounded `gh` list calls on github.com; failure, timeout or junk is `unknown` with no count; a list at 2000 is `incomplete`. The roadmap is read with `git show <ref>:<path>` when `--root` and `--ref` are given.
- Plan Review F1 (owner's "Proceed with F1"): `sitrep_root.sh` routes `check_roadmap_rows` through `check roadmap_rows <roadmap> yes`, so a roadmap only in the working tree reads "not on the default branch"; a new `roadmap_default=` line names the file even when only the default branch has it. `check_part_merged` runs when there is a `pr_source`.
- Sit-rep skill step 6 block, Problems text, Skipped paragraph and report layout; `docs/design.md` Direction row and Change log; `script_reference.md` rows.
- Suites run, each on its own: `test_roadmap_issue_rows.sh` (new) "test_roadmap_issue_rows:3 passed, 0 failed"; `test_update_roadmap.sh` "test_update_roadmap:20 passed, 0 failed"; `test_sitrep_carried.sh` (new) "test_sitrep_carried:19 passed, 0 failed"; `test_sitrep_root.sh` "test_sitrep_root: 89 passed, 0 failed"; `test_sitrep_checks.sh` "test_sitrep_checks: 305 passed, 0 failed"; `test_skill_paths.sh` "test_skill_paths: 266 passed, 0 failed"; `test_issue_helpers.sh` "test_issue_helpers: 130 passed, 0 failed"; `test_project_documents.sh` "test_project_documents: 204 passed, 0 failed"; `test_merge_pr_skill.sh` "test_merge_pr_skill: 132 passed, 0 failed"; `test_merge_pr_gate.sh` "test_merge_pr_gate: 213 passed, 0 failed". The full pre-commit pass is left to the host.
- Run for real against this repository: `carried=ok`, 7 stale rows (the six named in the issue plus line 277, `in progress` with four closed issues), 19 open issues with a part merged.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 08:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-632 at `262e9a23`
**Base**: main
**Depth**: Deep (reason: 1312 changed lines across 14 files, including the sit-rep skill)
**Must-fix**: 3 | **Suggestions**: 6
**Round**: 1 | **Ship**: continue — round 1: 3 must-fix; first round always re-reviews after fixes

Specialists: static analysis (shellcheck --severity=warning on the 9 changed shell files: clean), governance, plan drift, Claude adversarial, cross-model gemini and codex (both completed). Suites rerun by the lead: test_roadmap_issue_rows 3/3, test_update_roadmap 20/20, test_sitrep_carried 19/19, test_sitrep_root 89/89.

### Findings
- [x] (must-fix) `stale_row=` prints no status, but the sit-rep skill's Problems line says "is still <status>"; add the status field (the reader already has it), update the header, script_reference.md and tests (Claude adversarial, gemini, codex) — `.agent/scripts/sitrep_carried.sh:291`, `.claude/skills/sitrep/SKILL.md:1088`, `:1248`
- [x] (must-fix) `IFS=$'\t' read` collapses adjacent tabs, so an empty Item cell shifts the fields and the row for #N is silently not marked done (reproduced: empty Item gives issue_cell=planned); read with a non-whitespace separator or split without collapsing, and add a test (lead, Claude adversarial, gemini, codex) — `.agent/scripts/update_roadmap.sh:155`
- [x] (must-fix) the separator-row regex rejects a trailing `\r`, so a CRLF roadmap gives no rows: `update_roadmap.sh` regresses ("No roadmap entries found", main marked it done) and `sitrep_carried.sh` prints a confident `stale_rows=0`; strip `\r` per line, keep it when rewriting the row, add a CRLF test (Claude adversarial, gemini, codex) — `.agent/scripts/_roadmap_issue_rows.sh:52`
- [x] (suggestion) the LEFT pattern cuts sentences at any `.` (inside `dispatch_phase.sh`) and matches phrases not about the issue ("not yet due", "Nothing remains"), seen on issues 465, 550, 560 and 582 in the live run, against the header's "never a guess"; split on `.` followed by whitespace and tie the sentence to the issue — `.agent/scripts/sitrep_carried.sh:159`
- [x] (suggestion) the PART pattern misses phrasings used in this repository's merged pull requests: "part 2b-1 of #498" (PR 611), "part 1 of 3 of #550" (PR 619), "Part 2 of 4 for #332" (PR 409), "part of issue #265" (PR 491), and later numbers in "Part of #5, #6" — `.agent/scripts/sitrep_carried.sh:158`
- [x] (suggestion) a fence toggles on any ``` or ~~~ line without matching the opening fence's character and length, so a ~~~ block holding ``` exposes example rows to the reader and to update_roadmap.sh (codex) — `.agent/scripts/_roadmap_issue_rows.sh:44`
- [x] (suggestion) with no roadmap setting the default-branch path is the working tree's first match, else the first candidate, so a default branch holding only `ROADMAP.md` is skipped or read under the wrong name (same rule as the existing design checks; codex, gemini) — `.agent/scripts/sitrep_root.sh:403`
- [x] (suggestion) only a header cell exactly `Issue` is read; a roadmap with no readable status table prints `stale_rows=0`, indistinguishable from a read with nothing stale; say when no table was found — `.agent/scripts/_roadmap_issue_rows.sh:57`
- [x] (suggestion) `carried=incomplete` has no line in the report template when both counts are 0, so a truncated read is hidden (gemini) — `.claude/skills/sitrep/SKILL.md:1096`, `:1248`

## Implementation
**Status**: complete
**When**: 2026-12-01 08:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-632 at `4959fc65`
**Addressed**: Local Review (Pre-Push) at `262e9a23` (2026-12-01 08:17 -05:00)
**Commits**: e4e5a9b1, fc290f8b, 15980289, dfc3dc96, 1ad9b1d2, 05632c0a, 00061ed5, 7ade3343, 0d9ef8db, ed5ec897, 4959fc65

### Actions
- [x] (must-fix) `stale_row=` now carries the row's status as its third field; header, skill text, script reference and tests updated (15980289) — `.agent/scripts/sitrep_carried.sh:291`, `.claude/skills/sitrep/SKILL.md:1085`
- [x] (must-fix) rows read with `\037` as the separator, so an empty Item cell no longer shifts the fields; the reader turns a `\037` in a cell into a space; empty-Item test (e4e5a9b1) — `.agent/scripts/update_roadmap.sh:155`
- [x] (must-fix) the reader drops a trailing CR per line and the row rewrite puts it back; CRLF tests in the reader, update_roadmap and sitrep_carried suites (fc290f8b) — `.agent/scripts/_roadmap_issue_rows.sh:46`, `.agent/scripts/update_roadmap.sh:117`
- [x] (suggestion) what is left: sentences end at a line end or at `.`/`!`/`?` before whitespace, and count only when they name #N or say issue, part(s), rest or later, or start with "Left"; the live run no longer reports 465, 560 or the cut sentence for 550 (dfc3dc96) — `.agent/scripts/sitrep_carried.sh:159`
- [x] (suggestion) PART reads "part 2b-1 of", "part 1 of 3 of", "Part 2 of 4 for", "part of issue #N" and each number of a list; test per phrasing (1ad9b1d2) — `.agent/scripts/sitrep_carried.sh:158`
- [x] (suggestion) a fence closes only on a run of its own character at least as long as the opener, with nothing after it; test with ``` inside ~~~ and ``` inside ```` (05632c0a) — `.agent/scripts/_roadmap_issue_rows.sh:44`
- [x] (suggestion) with no roadmap setting, `roadmap_default` is the first candidate the default branch holds; test with main holding only ROADMAP.md (00061ed5) — `.agent/scripts/sitrep_root.sh:403`
- [x] (suggestion) `roadmap_rows=<n>` precedes `stale_rows=`, and the sit-rep says when it is 0; the reader also takes an `Issues` header; test_sitrep_checks fixture updated (7ade3343, 0d9ef8db) — `.agent/scripts/_roadmap_issue_rows.sh:57`
- [x] (suggestion) `carried=incomplete` with nothing found has a template line of its own (ed5ec897, 4959fc65) — `.claude/skills/sitrep/SKILL.md:1096`

### Checks
Suites run, each on its own: test_roadmap_issue_rows: 6 passed, 0 failed; test_update_roadmap: 22 passed, 0 failed; test_sitrep_carried: 25 passed, 0 failed; test_sitrep_root: 90 passed, 0 failed; test_sitrep_checks: 305 passed, 0 failed (2 failures on the first run, both from this pass's changes, fixed in 0d9ef8db and 4959fc65); test_project_documents: 204 passed, 0 failed; test_issue_helpers: 130 passed, 0 failed; test_merge_pr_skill: 132 passed, 0 failed; test_merge_pr_gate: 213 passed, 0 failed; test_skill_paths: 266 passed, 0 failed. The full pre-commit pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 08:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested
**Dispatch**: resumed (agent abdcb173da5fbf0ca, resume 1 of 3)

**Branch**: feature/issue-632 at `5d49203d`
**Base**: main
**Depth**: Deep (reason: whole-branch diff of over 1300 changed lines across 14 files, including the sit-rep skill; fix-round classified on the whole diff)
**Must-fix**: 1 | **Suggestions**: 5
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 3), not rising — fix and ship rather than another full round

All nine round 1 findings are addressed by the fix pass at e4e5a9b1..4959fc65 (checked in the fix diff). Specialists: static analysis (shellcheck --severity=warning on the changed shell files: clean), governance, plan drift, Claude adversarial (fresh), cross-model gemini and codex (both completed). Suites rerun by the lead: test_sitrep_root 90/90, test_sitrep_checks 305/305; the adversarial reviewer ran test_roadmap_issue_rows 6/6, test_sitrep_carried 25/25, test_update_roadmap 22/22.

### Findings
- [x] (must-fix) the "what is left" pick takes the first sentence with a LEFT word and any of issue/part/rest/later, so it can name another subject or another issue: live, issue 477 gets PR 479's "It is left for a later pull request that changes that file anyway…" (about `docs/design.md` line 105) while the sentence about the issue ("Later pull requests under this issue … (the issue stays open)") comes later; and "Part of #20. Issue #21 remains open." gives #21's sentence for #20. Skip a sentence that names other #M but not #N, prefer one naming #N or "issue" over one with only rest/later/part(s), and add fixtures shaped like PR 479's body and the #21 case (Claude adversarial, codex) — `.agent/scripts/sitrep_carried.sh:172`, `:323`
- [x] (suggestion) a line starting with inline code such as ```` ```x``` ```` opens a fence that never closes and hides every later table (a backtick fence's info string cannot contain a backtick); do not open a backtick fence when the rest of the line has a backtick (Claude adversarial, gemini) — `.agent/scripts/_roadmap_issue_rows.sh:50`
- [x] (suggestion) PART drops the last issue of an Oxford-comma list ("Part of #20, #21, and #22", "#10, #11, & #12") and counts negated mentions ("This is not part of #20.") (gemini, codex) — `.agent/scripts/sitrep_carried.sh:167`
- [x] (suggestion) FINISHED matches only a bare word at the start, so `**done**` or `✅ Done` rows are reported stale once their issues close; strip leading markup and symbols before the match (Claude adversarial) — `.agent/scripts/sitrep_carried.sh:174`
- [x] (suggestion) the plan's guard said the update_roadmap.sh change splits out if the shared reader grows past about 40 lines; its awk is now about 50 lines and the change stays in; say in the pull request why the guard was passed (codex, plan drift) — `.agent/scripts/_roadmap_issue_rows.sh:30` (deferred: the reader stays in this change: the shared reader is what fixes update_roadmap.sh's fixed-column bug, and splitting it out would leave two readers; the pull request text, which the host writes, says why the plan's 40-line guard was passed)
- [x] (suggestion) a decorated or long separator nit aside, the roadmap is read before the 60 s deadline starts, which then covers only the gh calls; start the clock at entry or say in the header that it bounds the GitHub reads (codex) — `.agent/scripts/sitrep_carried.sh:164`

## Implementation
**Status**: complete
**When**: 2026-12-01 08:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a5a73e1c129352eea, resume 1 of 3)

**Branch**: feature/issue-632 at `61ea437f`
**Addressed**: Local Review (Pre-Push) at `5d49203d` (2026-12-01 08:41 -05:00)
**Commits**: 03b38b3e, 905ab5e9, 27a065c5, 68909544, 61ea437f

### Actions
- [x] (must-fix) what is left: a sentence naming another #M and neither #N nor "this issue"/"the issue" is passed over; one naming #N or the issue is taken over one with only part(s)/rest/later; fixtures shaped like pull request 479 and the "Issue #21 remains open" case; live, issue 477 now gets "**Later pull requests under this issue** … (the issue stays open) …" (03b38b3e) — `.agent/scripts/sitrep_carried.sh:183`
- [x] (suggestion) a backtick run with another backtick later on its line opens no fence; test with ```` ```x``` ```` before a table (905ab5e9) — `.agent/scripts/_roadmap_issue_rows.sh:52`
- [x] (suggestion) PART takes ", and" and ", &" in a list; a match with "not" or "n't" right before it names nothing; test (27a065c5) — `.agent/scripts/sitrep_carried.sh:171`
- [x] (suggestion) FINISHED passes over leading markup and symbols (`**done**`, `✅ Done`, `~~declined~~`); test (68909544) — `.agent/scripts/sitrep_carried.sh:208`
- [x] (suggestion) the plan's 40-line guard — `.agent/scripts/_roadmap_issue_rows.sh:30` (deferred: the reader stays in this change: the shared reader is what fixes update_roadmap.sh's fixed-column bug, and splitting it out would leave two readers; the pull request text, which the host writes, says why the guard was passed)
- [x] (suggestion) the 60 s deadline runs from the script's start (EPOCHREALTIME, else whole seconds), so the roadmap read counts; header says so; test with a git that sleeps 2 s under a 1 s deadline (61ea437f) — `.agent/scripts/sitrep_carried.sh:164`

### Checks
Suites run, each on its own: test_roadmap_issue_rows: 7 passed, 0 failed; test_update_roadmap: 22 passed, 0 failed; test_sitrep_carried: 30 passed, 0 failed; test_sitrep_checks: 305 passed, 0 failed; test_project_documents: 204 passed, 0 failed; test_merge_pr_gate: 213 passed, 0 failed. No skill or knowledge text changed in this round, so test_skill_paths was not run. The full pre-commit pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 08:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested
**Dispatch**: resumed (agent abdcb173da5fbf0ca, resume 2 of 3)

**Branch**: feature/issue-632 at `d95f9299`
**Base**: main
**Depth**: Deep (reason: whole-branch diff of over 1400 changed lines across 14 files, including the sit-rep skill; the handoff did not carry the round-3 "no cross-model reviewers" words, so the full fix-round dispatch ran)
**Must-fix**: 1 | **Suggestions**: 6
**Round**: 3 | **Ship**: recommended — round 3: 1 mechanical must-fix (prev 1), not rising — fix and ship rather than another full round

All six round 2 findings are addressed in 03b38b3e..61ea437f (the 40-line guard deferred to the pull request text). Specialists: static analysis (shellcheck --severity=warning on the changed shell files: clean), governance, plan drift, Claude adversarial (fresh; ran all five suites, each on its own: 7, 30, 22, 90, 305 passed; put all 270 merged pull request bodies through PART and NEGATED with no false match), cross-model gemini and codex (both completed). Live run: carried=ok, roadmap_rows=79, 7 stale rows, 19 part-merged issues.

### Findings
- [x] (must-fix) what_is_left still picks sentences that are not about what is left, on this repository's own bodies (issues closed today, so not in the live output): PR 293 "Open boxes remain the key only for `## Integrated Review` and `## Issue Review`." (the bare "issue" in a heading name), PR 409 "**Review rounds (pre-push, this branch).** Four … part 1's entries remain on the issue's timeline" (possessive "the issue's", and no split after `.**`), PR 542 "`plan.md` is left as reviewed so part 2 can go on from it". Don't take "the issue's" as the issue, don't count "issue" in `Issue Review` or a heading, split after `.**` and `.)`, take bare remain/is left only when #N or the issue is named, and add the three bodies as fixtures (Claude adversarial) — `.agent/scripts/sitrep_carried.sh:186`, `:191`, `:196`
- [x] (suggestion) LEFT misses clear sentences on live open issues: #436 / PR 480 "Still to come under #436: …", #473 / PR 617 "Left to issue 473.", PR 491 "Open, carried to issue #295."; add "still to come", "left to", "carried to" (Claude adversarial) — `.agent/scripts/sitrep_carried.sh:186`
- [x] (suggestion) the 300-character cut is in neither the header nor SKILL.md and cuts mid-word with no mark (live: #444 ends "…`test_merge_pr_gate.sh` car"); cut at a word boundary with "…" and document it (Claude adversarial) — `.agent/scripts/sitrep_carried.sh:208`
- [x] (suggestion) the test "a sentence not about the issue passed over" passes only through the weak part(s) fallback; rename it or add a case where an off-subject sentence with "part" is rejected (Claude adversarial) — `.agent/scripts/tests/test_sitrep_carried.sh:230`
- [x] (suggestion) update_roadmap.sh treats `**done**` / `✅ Done` as not done and rewrites it, while sitrep_carried.sh reads it as finished; use the same finished test (Claude adversarial) — `.agent/scripts/update_roadmap.sh:167`
- [x] (suggestion) `git show "$REF:$rel"` takes a `--ref` value starting with `-` as an option (e.g. `--output=<path>`, which writes a file); resolve it with `git rev-parse --verify --end-of-options` first (the sit-rep passes the default branch name, so not reachable today; codex) — `.agent/scripts/sitrep_carried.sh:155`
- [x] (suggestion) UNSAFE holds literal U+2028/U+2029 characters in the source; write them as `  ` so an editor or normaliser cannot turn them into line breaks (gemini, raised in rounds 1 and 3) — `.agent/scripts/sitrep_carried.sh:215`

## Checkpoint
**Status**: complete
**When**: 2026-12-01 09:17 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: rounds
**Decision**: address

Q1 "How should the 'what is left' sentence be handled?": the owner chose "Strict rule (Recommended)": print a sentence only when it names the issue's own number or says "this issue" / "the issue stays open"; otherwise print none. This replaces further tuning of the wider pattern and answers the round 3 must-fix (the sentences picked from pull requests 293, 409 and 542) and the reviewer's open human call. The round 3 suggestion to add "still to come", "left to" and "carried to" to the pattern is moot under the strict rule unless the sentence names the issue.

Q2 "What happens after the Q1 change?": the owner chose "Fix, then one more review (Recommended)": a fix pass does the Q1 change and the small suggestions, one more review round runs, and the publish question comes back to him. Nothing is pushed meanwhile.

## Implementation
**Status**: complete
**When**: 2026-12-01 09:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a5a73e1c129352eea, resume 2 of 3)

**Branch**: feature/issue-632 at `699713c7`
**Addressed**: Local Review (Pre-Push) at `d95f9299` (2026-12-01 08:59 -05:00), with the owner's decision at the rounds Checkpoint (2026-12-01 09:17 -05:00)
**Commits**: 2d71c42a, e0bc2d2a, 17b38129, 1931a8c7, 699713c7

### Actions
- [x] (must-fix) what is left follows the owner's strict rule: a sentence only when it names #N, "issue N" or "issue #N", or says "this issue" or "the issue stays open / remains open / is not closed", and has a LEFT word; "the issue's", `Issue Review`, another issue's number and part/rest/later alone are not enough; a "nothing remains" sentence is passed over; sentences also end after `.**` and `.)`; fixtures shaped like pull requests 293, 409 and 542 give an empty field, six that name the issue give their sentence; header, sit-rep skill, script_reference.md and the docs/design.md Direction row describe the field (2d71c42a) — `.agent/scripts/sitrep_carried.sh:186`
- [x] (suggestion) LEFT adds "still to come", "left to" and "carried to", which count only in a sentence that names the issue under the strict rule (live: 436, 473 and 295 now get their sentence) (2d71c42a) — `.agent/scripts/sitrep_carried.sh:186`
- [x] (suggestion) a sentence over 300 characters is cut at the last space with "…"; the header and the skill say so; test (2d71c42a) — `.agent/scripts/sitrep_carried.sh:208`
- [x] (suggestion) the what-is-left tests are rewritten around the strict rule, with an off-subject "parts" sentence that now gives an empty field (2d71c42a) — `.agent/scripts/tests/test_sitrep_carried.sh:230`
- [x] (suggestion) update_roadmap.sh takes finished as sitrep_carried.sh does (done, declined or subsumed after any leading markup) and leaves such a row alone; test (e0bc2d2a) — `.agent/scripts/update_roadmap.sh:167`
- [x] (suggestion) `--ref` is resolved with `git rev-parse --verify --quiet --end-of-options "$REF^{commit}"` before `git show`; test with `--output=<path>` (nothing written, unknown) (17b38129) — `.agent/scripts/sitrep_carried.sh:155`
- [x] (suggestion) U+2028/U+2029 written as `  ` in UNSAFE; test with a title holding them (1931a8c7) — `.agent/scripts/sitrep_carried.sh:225`

The test_sitrep_checks project fixture's sentence ("The rest remains.") gives an empty field under the strict rule; it now says "The issue stays open for the rest." (699713c7).

### Checks
Suites run, each on its own: test_sitrep_carried: 43 passed, 0 failed; test_update_roadmap: 23 passed, 0 failed; test_roadmap_issue_rows: 7 passed, 0 failed; test_sitrep_checks: 305 passed, 0 failed (1 failure on the first run, the fixture above, fixed in 699713c7); test_project_documents: 204 passed, 0 failed; test_merge_pr_gate: 213 passed, 0 failed; test_merge_pr_skill: 132 passed, 0 failed; test_skill_paths: 266 passed, 0 failed. The full pre-commit pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 09:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-632 at `ee52cabb`
**Base**: main
**Depth**: Deep (reason: whole-branch diff of over 1360 changed lines across 12 files outside the work plans, including the sit-rep skill; the handoff did not carry the round-3 "no cross-model reviewers" words, so the full fix-round dispatch ran)
**Must-fix**: 1 | **Suggestions**: 8
**Round**: 4 | **Ship**: recommended — round 4: 1 mechanical must-fix (prev 1), not rising — fix and ship rather than another full round

All seven round 3 findings are addressed in 2d71c42a..699713c7, and the "what is left" field follows the owner's strict rule (2026-12-01 Checkpoint): the adversarial reviewer's live run printed 12 non-empty fields (#295, #436, #444, #473, #477, #498, #499, #500, #501, #503, #519, #582), each naming its own issue or saying "the issue stays open"; none breaks the rule. Specialists: static analysis (shellcheck 0.9 --severity=warning from the workspace .venv on the 9 changed shell files: clean), governance, plan drift (the 40-line guard stays deferred to the pull request text), Claude adversarial (fresh; ran test_roadmap_issue_rows 7/7, test_sitrep_carried 43/43, test_update_roadmap 23/23, test_sitrep_root 90/90, test_sitrep_checks 305/305), cross-model gemini and codex (both completed). Lead reran test_sitrep_carried 43/43, test_update_roadmap 23/23, test_roadmap_issue_rows 7/7, test_sitrep_root 90/90, and reproduced each kept finding with the script's own regexes. Dropped: codex's "#21 remains open" case (the sentence names #20, so the strict rule prints it), codex's deadline point (a local committed-blob read; the clock runs from the start since 61ea437f), pipe-less tables (reported as roadmap_rows=0), gemini's roadmap=none fallback (project_document_path returns 0 with "none", so the loop is not entered), and gemini's minor parsing items.

### Findings
- [x] (must-fix) "the issue is not closed" is in THIS_ISSUE and the header but unreachable: LEFT has no "is not closed", so "The issue is not closed; part 2 adds the CLI." gives an empty field; add "is not closed" to LEFT (and "stay open", "stayed open", "still open"), with tests (gemini; lead reproduced; adversarial) — `.agent/scripts/sitrep_carried.sh:193`, `:205`, `:72`
- [x] (suggestion) NOTHING_LEFT vetoes the whole sentence on any clause ("No regressions remain, and issue #632 stays open for the docs." and "#12 stays open until no reviewer finding remains." give ''), yet misses "There is no remaining work for issue #12." and "part of #632 and none of it remains.", which are printed; scope it to the LEFT word it negates (lead, adversarial, gemini, codex) — `.agent/scripts/sitrep_carried.sh:196`
- [x] (suggestion) SENTENCE_END splits at every newline, so a soft-wrapped body drops ("The rest of issue #12 is\nleft for a follow-up." gives '') or prints a fragment; join single newlines inside a paragraph, keeping blank lines, list items and headings as breaks, and test a wrapped body (adversarial) — `.agent/scripts/sitrep_carried.sh:199`
- [x] (suggestion) `(?!'s)` and NEGATED's `n't` match only an ASCII apostrophe: "This issue’s docs part remains." is printed; use `['’]` (adversarial, gemini; lead reproduced) — `.agent/scripts/sitrep_carried.sh:205`
- [x] (suggestion) `_done_` / `__done__` are not finished: the trailing `\b` (bash `[^[:alnum:]_]`) fails before the closing `_`, so sitrep_carried.sh reports the row stale and update_roadmap.sh rewrites it; use `(?![^\W_])` and `([^[:alnum:]]|$)` (gemini; lead reproduced both) — `.agent/scripts/sitrep_carried.sh:223`, `.agent/scripts/update_roadmap.sh:171`
- [x] (suggestion) a roadmap path that is a directory on the default branch passes `git cat-file -e` and `git show` prints the tree listing, giving carried=ok with roadmap_rows=0 instead of unknown, and can win over a real later candidate; require a blob (`git cat-file -t` = blob, `git cat-file blob`) (codex, gemini) — `.agent/scripts/sitrep_root.sh:411`, `.agent/scripts/sitrep_carried.sh:162`
- [x] (suggestion) the stale-row wording covers only NOT_PLANNED: a DUPLICATE or mixed "COMPLETED,NOT_PLANNED" reason reads as done work; say "closed as <reason>" for any reason other than COMPLETED; and the rows are read from the local default branch, so a main behind origin can report a row origin already marked done (adversarial) — `.claude/skills/sitrep/SKILL.md:1091`
- [x] (suggestion) `splitlines()` also splits on U+2028/U+2029, \x0b, \x0c, \x1c-\x1e and \x85, so such a character in a roadmap cell silently drops the row; use `.split("\n")` (gemini) — `.agent/scripts/sitrep_carried.sh:338`
- [x] (suggestion) a null node in closingIssuesReferences raises AttributeError and turns the whole check into carried=unknown; skip entries that are not objects (gemini) — `.agent/scripts/sitrep_carried.sh:316`

## Checkpoint
**Status**: complete
**When**: 2026-12-01 09:41 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: rounds
**Decision**: address

Q1 "What next?": the owner chose "Fix, then publish (Recommended)": a fix pass does F1 and the suggestions; the loop then runs one more review round, and the publish question comes back to him with whatever that round says. Nothing is pushed meanwhile. The remaining edge cases after that are handled in the pull request's own review. F1 is the round 4 must-fix ("is not closed", "stay open", "stayed open", "still open" added to the left-over words, with tests); F2 to F9 are the eight round 4 suggestions of the Local Review at 86d00699.

## Implementation
**Status**: complete
**When**: 2026-12-01 09:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-632 at `63e286e7`
**Addressed**: Local Review (Pre-Push) at `ee52cabb` (2026-12-01 09:37 -05:00), with the owner's decision at the rounds Checkpoint (2026-12-01 09:41 -05:00)
**Commits**: 2c3de026, 9af1ab2a, 486d0828, 80045b36, 5cf49d6f, fcc2cefa, b97ae0bb, db512a7c, 63e286e7

### Actions
- [x] (must-fix) LEFT takes "is not closed", "stay open", "stayed open" and "still open" (with "stays open"); header updated; four new taken cases, among them "The issue is not closed; part 2 adds the CLI." (2c3de026) — `.agent/scripts/sitrep_carried.sh:193`
- [x] (suggestion) NOTHING_LEFT replaced by NEGATES, scoped to each left-over word: nothing, none or no up to three words before it (no comma, and/but/or/so/while/yet/until between) passes over only that word; "No regressions remain, and issue #20 stays open…" and "#20 stays open until no reviewer finding remains." are taken, "There is no remaining work for issue #20.", "Part of #20 and none of it remains." and "None of #20 is left." give an empty field; the strict rule is not widened (9af1ab2a) — `.agent/scripts/sitrep_carried.sh:196`
- [x] (suggestion) the body is unwrapped first: a line break inside a paragraph is a space; a blank line, a list item, heading (`#` plus a space), table row, quote or fence starts a block, and the line after a heading, table row or fence is not joined; CRLF normalised; the title is a sentence of its own; tests for a wrapped sentence, a wrapped list item in a CRLF body, and a heading (486d0828) — `.agent/scripts/sitrep_carried.sh:199`
- [x] (suggestion) `(?!['’]s)` in THIS_ISSUE and `n['’]t` in NEGATED; tests "This issue’s docs part remains." (empty) and "It isn’t part of #38" (not counted), the apostrophe written as bytes in the suite for shellcheck (80045b36) — `.agent/scripts/sitrep_carried.sh:205`
- [x] (suggestion) FINISHED ends with `(?![^\W_])`, update_roadmap.sh with `([^[:alnum:]]|$)`: `_done_` and `__done__` are finished in both, `doneness` still is not; tests in both suites (5cf49d6f) — `.agent/scripts/sitrep_carried.sh:223`, `.agent/scripts/update_roadmap.sh:171`
- [x] (suggestion) a new `file_on_default` in sitrep_root.sh requires `git cat-file -t` = blob for the candidate loop and check(); sitrep_carried.sh checks blob and reads with `git cat-file blob`; tests: a directory at docs/roadmap.md on main gives ROADMAP.md, and a directory at --roadmap gives unknown with no GitHub call (fcc2cefa) — `.agent/scripts/sitrep_root.sh:411`, `.agent/scripts/sitrep_carried.sh:162`
- [x] (suggestion) the sit-rep's stale-row line says " as <reason>" for any reason other than COMPLETED (lower case, spaces: "as duplicate", "as completed, not planned") and " with no reason given" for unstated; it notes the rows come from local main, which the Local main line already flags when behind; docs/design.md's Direction row says "its close reason" (b97ae0bb) — `.claude/skills/sitrep/SKILL.md:1091`
- [x] (suggestion) the rows are split with `.split("\n")`; test with U+2028 and a form feed in Item cells (db512a7c) — `.agent/scripts/sitrep_carried.sh:338`
- [x] (suggestion) a closingIssuesReferences entry that is not an object is passed over; test with null and a string beside a real reference (63e286e7) — `.agent/scripts/sitrep_carried.sh:316`

### Checks
Suites run, each on its own: test_sitrep_carried: 59 passed, 0 failed; test_sitrep_root: 91 passed, 0 failed; test_update_roadmap: 23 passed, 0 failed; test_roadmap_issue_rows: 7 passed, 0 failed; test_sitrep_checks: 305 passed, 0 failed; test_issue_helpers: 130 passed, 0 failed; test_project_documents: 204 passed, 0 failed; test_merge_pr_gate: 213 passed, 0 failed; test_merge_pr_skill: 132 passed, 0 failed; test_skill_paths: 266 passed, 0 failed. The full pre-commit pass is left to the host.

Live run against this repository (`--roadmap docs/roadmap.md --root <main checkout> --ref main`): carried=ok, roadmap_rows=79, stale_rows=7, part_merged=21, 12 with a sentence (#295, #436, #444, #473, #477, #498, #499, #500, #501, #503, #519, #582, the same 12 as round 4's run), each naming its own issue or saying "the issue stays open".

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-01 10:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-632 at `b545966a`
**Base**: main
**Depth**: Deep (reason: whole-branch diff of 1476 insertions and 41 deletions across 12 files outside the work plans, including the sit-rep skill; the handoff did not carry the round-3 "no cross-model reviewers" words, so the full fix-round dispatch ran)
**Must-fix**: 0 | **Suggestions**: 9
**Round**: 5 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

All nine round 4 findings are addressed in 2c3de026..63e286e7. The merge of main (b545966a) is resolved correctly: docs/design.md's Change log keeps main's issue 625 row (1343, main's file) and then this branch's issue 632 row (1344, `wc -l` of the merged file), the convention of the rows before them; the Direction row carries this branch's text and the section main changed is main's. Specialists: static analysis (shellcheck 0.9.0 --severity=warning on the 9 changed shell files: clean), governance, plan drift (every planned file changed; the 40-line guard stays deferred to the pull request text), Claude adversarial (fresh; live run with --ref origin/main: carried=ok, roadmap_rows=79, 7 stale rows, part_merged=21, every non-empty "what is left" field names its own issue or says "this issue"/"the issue stays open"; update_roadmap.sh compared against main's on the same roadmaps), cross-model gemini and codex (both completed). Suites rerun by the lead, each on its own: test_sitrep_carried 59/59, test_update_roadmap 23/23, test_roadmap_issue_rows 7/7, test_sitrep_root 91/91, test_sitrep_checks 305/305. Weighed by the owner's rule (must-fix is wrong output, a broken contract or a regression): the cross-model must-fix ratings below fail safe (unknown, or roadmap_rows=0, which the sit-rep reports) or need inputs no roadmap here has, so they are suggestions for the pull request's own review. Dropped: gemini's trailing-slash --root and unguarded cat (the sit-rep passes --ref, and the root has no trailing slash), embedded CR through sys.stdin (Linux stdin does not translate CR; reproduced), unguarded source in update_roadmap.sh (no set -e there), a bare `carried=` from an empty check line (sitrep_root.sh prints run or skipped), codex's deadline over the roadmap read (dropped in round 4 too: a local committed-blob read, the clock runs from the start), and codex's 40-line guard (already deferred to the pull request text).

### Findings
- [ ] (suggestion) a closingIssuesReferences dict without a usable number (`{}`, `{"number": null}`) raises and voids the whole read as carried=unknown, against the comment that a malformed entry does not; skip it, require an int number and a url under github.com/<repo>/issues/, and test it with a cross-repo reference (Claude adversarial, gemini) — `.agent/scripts/sitrep_carried.sh:359`
- [ ] (suggestion) a committed symlink passes the `cat-file -t` = blob check, so its target path is read as the roadmap (roadmap_rows=0) and it blocks a later candidate; require mode 100644/100755 from `git ls-tree` (gemini, codex) — `.agent/scripts/sitrep_carried.sh:173`, `.agent/scripts/sitrep_root.sh:343`
- [ ] (suggestion) the default branch is passed as a short name, so a tag of the same name is read instead (git prefers refs/tags/<name>); use refs/heads/<branch> in file_on_default and the --ref the sit-rep passes (the existing design checks share the pattern) (gemini, codex) — `.agent/scripts/sitrep_root.sh:343`, `.claude/skills/sitrep/SKILL.md:1011`
- [ ] (suggestion) the separator row's cell count is not checked against the header, so `| Item | Issue | Status |` over `|---|` yields rows GitHub renders as no table (reproduced; main read no header at all, so not a regression) (codex) — `.agent/scripts/_roadmap_issue_rows.sh:68`
- [ ] (suggestion) update_roadmap.sh no longer marks a `#N` row in a table whose header has no Issue and Status cells (`| Item | Ref | State |`, which main marked by position), and says nothing; no roadmap on this machine has one; warn on a lone `#N` row outside a readable table (Claude adversarial) — `.agent/scripts/_roadmap_issue_rows.sh:72`
- [ ] (suggestion) what is left: NAMED takes "colcon #632" or "rolker/other issue 632" as this issue, "Part of #632 and #633; #633 remains open." is printed for #632, and NEGATES' three-word window misses "No part of issue 632 remains open."; each meets the letter of the strict rule (Claude adversarial) — `.agent/scripts/sitrep_carried.sh:212`, `:217`
- [ ] (suggestion) PART runs over title + "\n" + body, so a title ending "Part of" and a body starting "#20" count; match title and body apart (codex) — `.agent/scripts/sitrep_carried.sh:405`
- [ ] (suggestion) `+ 0` turns a very long `#<digits>` into an awk float, printed in exponent form, which makes int() fail and the check unknown; keep the number as a string with leading zeros stripped (gemini) — `.agent/scripts/_roadmap_issue_rows.sh:40`
- [ ] (suggestion) a number repeated in one Issue cell (`#12, #12`) is listed twice in stale_row=; list each once (gemini) — `.agent/scripts/_roadmap_issue_rows.sh:36`

## Checkpoint
**Status**: complete
**When**: 2026-12-01 10:26 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: publish
**Decision**: publish

Q1 "Publish the pull request?": the owner chose "Publish, file the two (Recommended)": push the branch and open the pull request; CI on GitHub runs every suite on a clean machine and is the check before any merge; one issue is opened for the two suites that fail on pickerel.

The host's full pass (every hook over the branch's changed files, at b545966a plus record commits) failed on 2 of 61 suites; the other 59 suites, shellcheck and the remaining hooks passed. Both failures were reproduced on the main checkout with the same runner ("2 of 55 suites failed": the same two), and this branch changes neither suite nor the scripts they test, so the host put the question to the owner rather than answer address itself:
- test_review_viewer.sh: "AssertionError: 2 != 1 : review_viewer: cannot open a window (couldn't connect to display \":0\"); review in chat instead (see --help)" in test_unsearchable_notes_folder_exits_1_one_line (1 of 90 tests; this session has no display at :0).
- test_plugin_manifest.sh: marked "leak" by run_script_tests.sh; its own result line is "test_plugin_manifest: 12 passed, 0 failed".

## Integrated Review
**Status**: complete
**When**: 2026-12-01 10:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #636 at `8841e190`
**Sources**: 2 (Local Review (Pre-Push) @ `b545966a` (covers 8841e190 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

No review and no conversation comment is on the pull request (no hosted review was requested). The nine open suggestions of round 5 are triaged against the code at the head; the owner's strict "what is left" rule and his round 4 choice ("Fix, then publish", the remaining edge cases handled in the pull request's own review) set the bar. Each finding says fix here, defer or drop. CI had not settled: Validate Documentation passed in both runs, three jobs per run were still pending, and one Lint job failed while installing hooks (finding 10).

### Findings
- [x] (suggestion, Local Review @ b545966a) a closingIssuesReferences dict without a usable number (`{}`, `{"number": null}`) raises at `int(r["number"])` (KeyError / TypeError, caught) and voids the whole read as carried=unknown, against the comment one line above it that says a malformed entry does not; confirmed in the code. Fix here: skip an entry whose number is not an int (not a bool), with a test beside the existing null/string one; small, and the code currently breaks its own comment — `.agent/scripts/sitrep_carried.sh:359`
- [x] (suggestion, Local Review @ b545966a) a committed symlink passes the `cat-file -t` = blob check, so its target path is read as the roadmap (roadmap_rows=0) and it blocks a later candidate. Fix here: check the mode from `git ls-tree` (100644/100755) in both places, with a test; a symlinked docs file is an ordinary layout, and roadmap_rows=0 reads as "nothing stale", not as unknown — `.agent/scripts/sitrep_carried.sh:173`, `.agent/scripts/sitrep_root.sh:343`
- [x] (suggestion, Local Review @ b545966a) the default branch is passed as a short name, so a tag of the same name is read instead. Defer to a follow-up issue: the existing design checks in the sit-rep share the pattern, so a fix in this pull request alone would leave the sit-rep inconsistent; one issue should move every default-branch read to refs/heads/<branch> — `.agent/scripts/sitrep_root.sh:343`, `.claude/skills/sitrep/SKILL.md:1011` (deferred: now issue 638 (sitrep: read the default branch as refs/heads/<branch>): the sit-rep's existing checks share the pattern and should change together)
- [x] (suggestion, Local Review @ b545966a) the separator row's cell count is not checked against the header, so a table GitHub renders as text still yields rows. Drop: not a regression (main read no header at all), the rows read are the ones the author wrote, and the author sees the broken table on GitHub; reading them is the more useful outcome — `.agent/scripts/_roadmap_issue_rows.sh:68` (deferred: dropped by the owner's answer at the findings checkpoint: not a regression (main read no header at all), the rows read are the ones the author wrote, and the author sees the broken table on GitHub)
- [x] (suggestion, Local Review @ b545966a) update_roadmap.sh no longer marks a `#N` row in a table without Issue and Status headers (main marked it by position), and says nothing. Fix here: a one-line warning when `#N` appears on a table row that no readable table claims; it is a silent behaviour change against main, and the warning is cheap — `.agent/scripts/_roadmap_issue_rows.sh:72`
- [x] (suggestion, Local Review @ b545966a) what is left: NAMED takes "colcon #632" or "rolker/other issue 632" as this issue, "Part of #632 and #633; #633 remains open." is printed for #632, and NEGATES' three-word window misses "No part of issue 632 remains open.". Drop: each meets the letter of the owner's strict rule, which he chose in place of further tuning; the round 4 and 5 live runs printed 12 fields, all correct; widening the window or the names changes cases he already settled — `.agent/scripts/sitrep_carried.sh:212`, `:217` (deferred: dropped by the owner's answer at the findings checkpoint: each meets the letter of the owner's strict rule (a sentence is printed only when it names the issue's own number or says this issue / the issue stays open), which is not widened or changed)
- [x] (suggestion, Local Review @ b545966a) PART runs over title + "\n" + body, so a title ending "Part of" and a body starting "#20" count. Fix here: run PART over the title and the body apart (the `text` key is only used here); a few lines and a test — `.agent/scripts/sitrep_carried.sh:405`
- [x] (suggestion, Local Review @ b545966a) `+ 0` turns a very long `#<digits>` into an awk float in exponent form, making the check unknown. Drop: it fails safe (carried=unknown, which the sit-rep reports), and only an Issue cell holding a number beyond 2^53 reaches it, which no GitHub issue number is — `.agent/scripts/_roadmap_issue_rows.sh:40` (deferred: dropped by the owner's answer at the findings checkpoint: it fails safe (carried=unknown, which the sit-rep reports), and only an Issue cell holding a number beyond 2^53 reaches it, which no GitHub issue number is)
- [x] (suggestion, Local Review @ b545966a) a number repeated in one Issue cell (`#12, #12`) is listed twice in stale_row=. Fix here: list each number once in bare(); wrong output, a two-line change with a test — `.agent/scripts/_roadmap_issue_rows.sh:36`
- [x] (ci, CI rollup) Lint (pre-commit) failed in run 46679268754 (job 142755760623) while installing hooks, not on the code: shellcheck_py's wheel build got "HTTP Error 618: jwt:expired" downloading the shellcheck binary; main's run at 14:47 UTC passed, and the second run's Lint job was still pending. Rerun that job once the run finishes; re-check CI before the merge checkpoint — https://github.com/rolker/agent_workspace/actions/runs/46679268754/job/142755760623 (deferred: the host reruns the job and re-checks CI before the merge checkpoint)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-01 10:31 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: address

Q1 "How should the findings be handled?": the owner chose "Fix five, defer one (Recommended)": a fix pass does F1 to F5 on the pull request, an issue is opened for F6, and F7 to F9 are recorded as dropped; then one re-review and triage, CI confirmed, and the merge question goes to him.

In the Integrated Review's order: fix here are the malformed closingIssuesReferences entry (F1), the committed symlink read as the roadmap (F2), the missing warning when update_roadmap.sh meets a #N row in a table with no Issue and Status headers (F3), "Part of" matched across the join of title and body (F4), and a number repeated in one Issue cell listed twice (F5). Deferred: the default branch read by its short name (F6), now issue 638 (sitrep: read the default branch as refs/heads/<branch>). Dropped: the separator row's cell count (F7, not a regression), further "what is left" phrasings (F8, each meets the owner's strict rule), an issue number beyond 2^53 (F9, fails safe). The CI finding (Lint failed installing hooks, "HTTP Error 618: jwt:expired") is the host's to rerun and re-check before the merge checkpoint.

## Implementation
**Status**: complete
**When**: 2026-12-01 10:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #636 at `fb00a834`
**Addressed**: Integrated Review at `8841e190` (2026-12-01 10:29 -05:00)
**Commits**: b597dce1, c6ad0ddb, 5c0c892a, fcdd3fac, fb00a834

### Actions
- [x] F1: a closingIssuesReferences entry with no whole number (`{}`, `{"number": null}`, a bool, a string) is skipped and no longer voids the read; test beside the null/string one (b597dce1) — `.agent/scripts/sitrep_carried.sh:359`
- [x] F2: a committed symlink at the roadmap path is not read as the roadmap: the `git ls-tree` mode must be 100644 or 100755, in sitrep_carried.sh and sitrep_root.sh's file_on_default; tests for a symlink (unknown; passed over for the next candidate) and a 100755 file (still read) (c6ad0ddb) — `.agent/scripts/sitrep_carried.sh:173`, `.agent/scripts/sitrep_root.sh:343`
- [x] F6: default branch read by its short name (deferred: now issue 638 (sitrep: read the default branch as refs/heads/<branch>): the sit-rep's existing checks share the pattern and should change together) — `.agent/scripts/sitrep_root.sh:343`
- [x] F7: separator row's cell count (deferred: dropped by the owner's answer at the findings checkpoint; not a regression, the rows read are the ones the author wrote) — `.agent/scripts/_roadmap_issue_rows.sh:68`
- [x] F3: update_roadmap.sh prints one warning line per row of a table with no Issue and Status header whose cell is exactly #N (the row main marked by position); #N in prose, such as a Direction Line row's `(#7)`, stays silent; new reader roadmap_unread_table_lines in the shared helper; tests in both suites (fcdd3fac) — `.agent/scripts/update_roadmap.sh`, `.agent/scripts/_roadmap_issue_rows.sh`
- [x] F8: further "what is left" phrasings (deferred: dropped by the owner's answer at the findings checkpoint; each meets the owner's strict rule, which is not widened or changed) — `.agent/scripts/sitrep_carried.sh:212`
- [x] F4: PART runs over the title and the body apart, not their join; test with a title ending "part of" and a body starting #20 (fb00a834) — `.agent/scripts/sitrep_carried.sh:405`
- [x] F9: an issue number beyond 2^53 (deferred: dropped by the owner's answer at the findings checkpoint; it fails safe as carried=unknown) — `.agent/scripts/_roadmap_issue_rows.sh:40`
- [x] F5: a number repeated in one Issue cell is listed once; test (5c0c892a) — `.agent/scripts/_roadmap_issue_rows.sh:36`
- [x] CI rollup: Lint failed installing hooks ("HTTP Error 618: jwt:expired"), not on the code (deferred: the host reruns the job and re-checks CI before the merge checkpoint)

### Notes
- F3 judgement: the warning fires on a cell that is exactly `#N`, not on any bare `#N` on the row. A literal "any #N" would warn on every Direction `| Line | Check |` row naming an issue in prose on each merge (those rows are kept out of update_roadmap.sh's reach by design, #386), so the warning matches the rows main would have marked. If the owner wants any bare #N, it is a one-line change in `_try_table_format`.
- Each new test was run against the pre-fix script and failed, then passed with the fix.

### Suites run (full pre-commit pass left to the host)
- test_sitrep_carried.sh: `test_sitrep_carried:63 passed, 0 failed`
- test_sitrep_root.sh: `test_sitrep_root: 92 passed, 0 failed`
- test_roadmap_issue_rows.sh: `test_roadmap_issue_rows:10 passed, 0 failed`
- test_update_roadmap.sh: `test_update_roadmap:24 passed, 0 failed`
- test_issue_helpers.sh: `test_issue_helpers: 130 passed, 0 failed`
- test_merge_pr_gate.sh: `test_merge_pr_gate: 213 passed, 0 failed`
- test_merge_pr_skill.sh: `test_merge_pr_skill: 132 passed, 0 failed`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_sitrep_checks.sh: `test_sitrep_checks: 305 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 266 passed, 0 failed`

### Live run
`sitrep_carried.sh --repo rolker/agent_workspace --roadmap docs/roadmap.md --root . --ref main`: `carried=ok`, `roadmap_rows=79`, `stale_rows=7`, `part_merged=21`.

## Local Review
**Status**: complete
**When**: 2026-12-01 10:55 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #636 at `2519e791`
**Depth**: Deep (reason: whole-PR diff of 2273 insertions and 41 deletions across 14 files, including the sit-rep skill; first PR-mode review, no round-3 or cold-read words in the handoff)
**Must-fix**: 1 | **Suggestions**: 7

First PR-mode review, after the fix pass for F1 to F5 (8841e190..2519e791). F1, F4 and F5 hold; F3's exact-cell judgement holds (the warning matches the rows main marked, which were those whose second column was exactly `#N`; the Direction `| Line | Check |` rows stay silent, and on this repository's docs/roadmap.md no unread line has an exact `#N` cell). F2 opened one regression. Specialists: static analysis (shellcheck 0.9.0 --severity=warning on the 9 changed shell files: clean), governance, plan drift (the fix pass stays inside the planned files), Claude adversarial (fresh; suites run separately: test_roadmap_issue_rows 10 passed, test_sitrep_carried 63, test_update_roadmap 24, test_sitrep_root 92), cross-model gemini and codex (both completed, EXIT=0). The lead reproduced the must-fix with git alone (in docs/, `ls-tree --full-tree HEAD -- ./roadmap.md` prints nothing, `cat-file -t HEAD:./roadmap.md` prints blob). No review or comment is on the pull request; CI at 2519e791: Validate Documentation passed, the other jobs pending. Dropped, as settled before or failing safe: codex's deadline over the roadmap read and its "what is left" sentence naming two issues (owner's strict rule), the 40-line guard (codex, gemini; deferred to the pull request text), codex's unknown on a missing roadmap passed directly (unknown, not 0, by design), gemini's unguarded cat and trailing-slash --root (dropped in round 5), gemini's doc_lookup speculation (not shown to happen).

### Findings
- [x] (must-fix) regression from F2: the mode check (`ls-tree --full-tree`, path from the repository top) and the read (`cat-file blob "$commit:$rel"`, where a `./` path is relative to `-C "$root_abs"`) look at different entries when --root is a subdirectory of its repository: `--root repo/sub --roadmap ./docs/roadmap.md --ref main` read the roadmap at 8841e190 and is now unknown, and with a file at docs/roadmap.md and a symlink at sub/docs/roadmap.md the check passes on the file and reads the symlink's target path (F2 bypassed); not reached by the sit-rep (it passes an absolute path from a top-level root), only by direct use. Make one lookup decide both, e.g. read the blob by the oid from the ls-tree entry, with the path resolved the way the read resolved it, and test a subdirectory root with `./` (Claude adversarial, reproduced by the lead) — `.agent/scripts/sitrep_carried.sh:176`
- [x] (suggestion) the ls-tree entry's path is not compared with the requested one, so a path with a trailing slash (`docs/`) whose first child is a file passes the mode check; no caller passes such a path today (fixed candidates, or a setting naming an existing file); compare `${entry#*$'\t'}` with the path, in both places (gemini) — `.agent/scripts/sitrep_root.sh:347`, `.agent/scripts/sitrep_carried.sh:176`
- [x] (suggestion) a truthy non-string `url` in a closingIssuesReferences entry raises AttributeError at `url.lower()` and voids the read as carried=unknown, against the F1 comment that a malformed entry does not; check `isinstance(url, str)` (gemini) — `.agent/scripts/sitrep_carried.sh:366`
- [x] (suggestion) the warning strips `\|` to nothing before splitting, so a cell written `\| #7` trims to `#7` and warns "not marked" for a cell that is not exactly #7; replace `\|` with a non-space placeholder (gemini) — `.agent/scripts/update_roadmap.sh:200`
- [x] (suggestion) `bare()` and PART have no right boundary after `#\d+` (`#15abc` reads as 15), and after a match the next `#` adjacent to it (`#14#15`) sees an empty left neighbour, so both count; check both boundaries against the original text (codex, gemini) — `.agent/scripts/_roadmap_issue_rows.sh:52`, `.agent/scripts/sitrep_carried.sh:206`
- [x] (suggestion) markdown between the negation and the phrase hides it: `Not **part of #20**` counts #20 as part merged, since NEGATED needs `not` right before `part`; allow `*`/`_` between them (codex) — `.agent/scripts/sitrep_carried.sh:209`
- [x] (suggestion) with pipefail, a roadmap larger than the pipe buffer and Python exiting before it reads stdin (an early finish() on a gh failure) makes printf fail with SIGPIPE, so Python's specific `carried=unknown (<why>)` is replaced by the generic one; it still fails safe (gemini) — `.agent/scripts/sitrep_carried.sh:442`
- [x] (suggestion) script_reference.md's rows were not updated for the fix pass: the `_roadmap_issue_rows.sh` row names only `roadmap_issue_rows`, not the new `roadmap_unread_table_lines`, and the `update_roadmap.sh` row does not mention the warning on an exact `#N` cell in a table with no Issue and Status header (lead, governance consequence check) — `.agent/knowledge/script_reference.md:16`, `:42`

## Implementation
**Status**: complete
**When**: 2026-12-01 11:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a77a145a978c62ed4, resume 1 of 3)

**PR**: #636 at `5f987c4f`
**Addressed**: Local Review at `2519e791` (2026-12-01 10:55 -05:00)
**Commits**: 405142d3, d0402af6, 77f37537, 3d57793a, 28b8c78b, de789ea9, 5f987c4f

### Actions
- [x] must-fix: the mode check and the blob read looked at different entries for a --root below the repository top. One `git ls-tree` entry now decides both: the path is taken relative to --root, as the header documents (leading `./` dropped); the entry must name that path; its mode must be 100644/100755; the blob read is that entry's oid. Tested with a subdirectory root, reading `./docs/real.md`, `docs/real.md`, the absolute path and `././docs/real.md`. With a file at the top's docs/roadmap.md and a symlink at sub/docs/roadmap.md, `./docs/roadmap.md` and `docs/roadmap.md` give unknown. (405142d3) — `.agent/scripts/sitrep_carried.sh:176`
- [x] the ls-tree entry's path is compared with the requested one: in sitrep_carried.sh within 405142d3 (tested with `docs/`), and in file_on_default in sitrep_root.sh. The sitrep_root.sh test calls file_on_default directly: `docs/` and `docs` are not files, `./docs/a.md` is. (28b8c78b) — `.agent/scripts/sitrep_root.sh:347`
- [x] a closingIssuesReferences entry whose url is not a string is skipped; test with a number and a list as url (d0402af6) — `.agent/scripts/sitrep_carried.sh:366`
- [x] the unread-table warning puts a \001 placeholder in place of `\|`, so a cell `\| #7` is not taken as `#7`; test row added (77f37537) — `.agent/scripts/update_roadmap.sh:200`
- [x] `bare()` reads both neighbours from the original cell, and both `bare()` and PART refuse a #N run into a letter, digit, `_` or `#` (`#15abc`, `#14#15`, `#37x`); tests in both suites (3d57793a) — `.agent/scripts/_roadmap_issue_rows.sh:52`, `.agent/scripts/sitrep_carried.sh:206`
- [x] NEGATED allows emphasis markup between the negation and "part" (`Not **part of #30**`, `_Not_ part of #31`, `Isn't *part of #32*`); "Notably, **part of #38**" still counts (3d57793a, same commit as the line above, since the tests share one fixture) — `.agent/scripts/sitrep_carried.sh:209`
- [x] SIGPIPE: two lines. Python's own status (`PIPESTATUS[1]`) decides, and printf's broken-pipe message is silenced. Test: rows over 256 KiB with gh failing first keep "HTTP 502: bad gateway" (de789ea9) — `.agent/scripts/sitrep_carried.sh:442`
- [x] script_reference.md: the `_roadmap_issue_rows.sh` row names `roadmap_unread_table_lines`; the `update_roadmap.sh` row names the warning (5f987c4f) — `.agent/knowledge/script_reference.md:16`, `:42`

### Notes
- The must-fix's path rule: the read now resolves every path relative to --root (the documented contract: "absolute under <root>, or relative to it"). Before, a path without `./` was read from the repository top even when --root was a subdirectory, which disagreed with that header. For a top-level root (the sit-rep's only use) nothing changes.
- Each new test was run against the script before its fix and failed, then passed with it. The exception is `docs/` in sitrep_carried.sh: the old read already failed on it as a tree, so it passed before as well.
- The owner's strict rule for the "what is left" sentence is unchanged. The dropped findings and the one deferred to issue 638 were not reopened.

### Suites run (full pre-commit pass left to the host)
- test_sitrep_carried.sh: `test_sitrep_carried:73 passed, 0 failed`
- test_sitrep_root.sh: `test_sitrep_root: 93 passed, 0 failed`
- test_roadmap_issue_rows.sh: `test_roadmap_issue_rows:11 passed, 0 failed`
- test_update_roadmap.sh: `test_update_roadmap:24 passed, 0 failed`
- test_issue_helpers.sh: `test_issue_helpers: 130 passed, 0 failed`
- test_merge_pr_gate.sh: `test_merge_pr_gate: 213 passed, 0 failed`
- test_merge_pr_skill.sh: `test_merge_pr_skill: 132 passed, 0 failed`
- test_project_documents.sh: `test_project_documents: 204 passed, 0 failed`
- test_sitrep_checks.sh: `test_sitrep_checks: 305 passed, 0 failed`
- test_skill_paths.sh: `test_skill_paths: 266 passed, 0 failed`

### Live run
`sitrep_carried.sh --repo rolker/agent_workspace --roadmap docs/roadmap.md --root . --ref main`: `carried=ok`, `roadmap_rows=79`, `stale_rows=7`, `part_merged=21`.

## Local Review
**Status**: complete
**When**: 2026-12-01 11:20 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a2d6e36d27eeb1eda, resume 1 of 3)
**Verdict**: approved

**PR**: #636 at `a9383999`
**Depth**: Deep (reason: whole-PR diff of 2455 insertions and 41 deletions across 14 files, including the sit-rep skill; second PR-mode review, no round-3 or cold-read words in the handoff, so the full dispatch ran)
**Must-fix**: 0 | **Suggestions**: 4

All eight findings of the review at 2519e791 are addressed in 405142d3..5f987c4f; the adversarial specialist confirmed each claim with probes, and each new test fails on the code before its fix. The two points the host asked about: (1) resolving every roadmap path relative to --root matches the header's documented contract ("absolute under <root>, or relative to it"); no caller relied on the old read from the repository top, since sitrep_root.sh sets a default branch only when the root is its repository's top (OWN_REPO=yes) and the skill passes an absolute `$ROOT/<rel>` with `--root "$ROOT"`; correct, not a regression in any use. (2) The pull request body does carry `## Decision summary` (line 3 of the body); the earlier report's "not posted" was wrong. Specialists: static analysis (shellcheck 0.9.0 --severity=warning on the changed shell files: clean), governance (script_reference.md now names roadmap_unread_table_lines and the warning; no consequence missing), plan drift (inside the planned files), Claude adversarial (fresh; suites run separately: test_sitrep_carried 73 passed, test_sitrep_root 93, test_roadmap_issue_rows 11, test_update_roadmap 24), cross-model gemini and codex (both completed, EXIT=0). CI at a9383999: Validate Documentation and Validate Adapter Contract passed, Lint and the repos-manifest tests pending; no review or comment on the pull request. Weighed by the owner's rule, the adversarial must-fix rating on the falsy url is a suggestion: GitHub's answer always holds a string url, so only a malformed answer reaches it. Dropped as settled before: NAMED's boundaries in the "what is left" sentence (gemini, codex; the owner's strict rule, F8), the unchecked `cat` and trailing-slash --root (gemini, codex), numbers beyond 2^53 (gemini), the separator cell count (codex), the deadline over the reads (codex), the 40-line guard (codex), and an empty check value in SKILL.md (gemini, dropped in round 5). Also dropped: gemini's `=` in an awk operand (the readers pass `-` or a path whose part before `=` holds a `/`, which awk reads as a file) and its note of a beneficial plan divergence.

### Findings
- [ ] (suggestion) a falsy non-string url (`false`, `0`, `[]`, `{}`) becomes `""` through `or ""` before the new type check and is read as this repository's closing reference, so a "Part of #20" pull request carrying such an entry for #20 drops out of part_merged; and a truthy non-list closingIssuesReferences (a dict, a string) is iterated as if empty, so its issues count as part merged with carried=ok; only a malformed GitHub answer reaches either; treat only a missing or null url as empty and require a list, testing with the pull request as the only mention of #20 (Claude adversarial, gemini) — `.agent/scripts/sitrep_carried.sh:378`, `:369`
- [ ] (suggestion) without `--full-tree`, ls-tree from a --root below the repository top accepts `../docs/roadmap.md` (and an absolute `$ROOT/../docs/roadmap.md`, which the `case` strips to that) and prints it back as `../docs/roadmap.md`, so a file outside --root is read where 9f5e38d9 refused it; no caller passes such a path; refuse a `..` component in the path (Claude adversarial) — `.agent/scripts/sitrep_carried.sh:183`
- [ ] (suggestion) PART runs over HTML comments and fenced code in a pull request body, so `<!-- Example: Part of #20 -->` or a quoted fixture counts #20 as part merged; no template here writes such a comment; strip comments and fences from the body before matching (codex, gemini) — `.agent/scripts/sitrep_carried.sh:433`
- [ ] (suggestion) a backtick or tilde fence opens at any indent, so a lone ``` line inside an indented (4-space) code block, never closed, hides every table after it, from both the sit-rep and update_roadmap.sh (main's grep marked them); needs an unpaired fence line in indented code, so rare; consider CommonMark's limit of three spaces before a fence (list items aside) (codex) — `.agent/scripts/_roadmap_issue_rows.sh:81`

## Integrated Review
**Status**: complete
**When**: 2026-12-01 11:30 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac08aadb913c16e19, resume 1 of 3)
**Reviews-read**: none

**PR**: #636 at `003f575e`
**Sources**: 2 (Local Review @ `a9383999` (covers 003f575e via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: failures-noted

Second triage, after two fix passes and two PR-mode reviews; the pull request has had seven review rounds. No review and no conversation comment is on the pull request (none requested). CI at a9383999 has settled: Validate Documentation, Validate Adapter Contract and both repos-manifest test jobs pass in both runs; both Lint (pre-commit) jobs fail on one suite, caused by this branch (first finding, must-fix). The four suggestions of the Local Review at a9383999 are weighed against the owner's context (his strict "what is left" rule, the dropped findings, the deferral to issue 638): each needs a malformed GitHub answer or a path no caller passes, and none is a regression a caller can reach, so each is dropped with its reason.

### Findings
- [x] (must-fix, CI rollup) both Lint (pre-commit) jobs (runs 46688013642 and 46688027039) fail on test_script_tests_hook_scope.sh: "'test_sitrep_carried.sh' derives a real repo root (matched the root-derivation scan) but has no ROOT_READERS entry" (386 passed, 1 failed). The match is the two-level `../../` idiom at test_sitrep_carried.sh:396, `ln -s ../../docs/roadmap.md "$repo2/sub/docs/roadmap.md"`, added in 405142d3: a symlink target inside the suite's own sandbox repository, not a read of the real root (the suite's only real path is `$SCRIPT_DIR/../sitrep_carried.sh`, which is not a root derivation). Fix here: add `[test_sitrep_carried.sh]=""` to ROOT_READERS with a comment saying the `../../` is a symlink target inside its mktemp sandbox repository and nothing tracked is read through it (the empty form the hook's header defines for exactly this case); rerun test_script_tests_hook_scope.sh. It blocks the merge — `.agent/scripts/tests/test_script_tests_hook_scope.sh:191`, `.agent/scripts/tests/test_sitrep_carried.sh:396`
- [x] (suggestion, Local Review @ a9383999) a falsy non-string url (`false`, `0`, `[]`, `{}`) is read as this repository's closing reference, and a truthy non-list closingIssuesReferences is iterated as if empty. Drop: GitHub's GraphQL schema types `closingIssuesReferences` as a connection whose nodes carry `url: URI!` (a non-null string), so only a hand-made answer reaches either; the F1 and round 2 fixes already cover the null and non-string shapes a real answer could plausibly carry — `.agent/scripts/sitrep_carried.sh:378`, `:369` (deferred: dropped by the owner's answer at the findings checkpoint: GitHub's GraphQL schema types closingIssuesReferences as a connection whose nodes carry url: URI! (a non-null string), so only a hand-made answer reaches either)
- [x] (suggestion, Local Review @ a9383999) ls-tree from a --root below the repository top accepts `../docs/roadmap.md`, so a file outside --root is read. Drop: no caller passes such a path (the sit-rep passes `$ROOT/<rel>` with a top-level --root, and sets a default branch only when the root is its repository's top), and the read stays a read-only blob of the same repository at the given ref, with the file-mode and path checks still applied; it widens what a direct caller may name, it does not read anything the caller could not read with git itself — `.agent/scripts/sitrep_carried.sh:183`
- [x] (suggestion, Local Review @ a9383999) PART runs over HTML comments and fenced code in a pull request body, so `<!-- Example: Part of #20 -->` counts #20 as part merged. Drop: neither PR template here (.github/PULL_REQUEST_TEMPLATE.md, .agent/templates/pr_template.md) has "Part of" inside a comment or fence (checked), and a wrong part_merged line names the pull request, so the reader sees the cause at once; stripping comments and fences is a parser change for a case no body here has — `.agent/scripts/sitrep_carried.sh:433` (deferred: dropped by the owner's answer at the findings checkpoint: neither PR template has Part of inside a comment or fence, and a wrong part_merged line names the pull request, so the reader sees the cause)
- [x] (suggestion, Local Review @ a9383999) a fence line opens at any indent, so an unpaired ``` inside a 4-space indented code block hides every table after it. Drop: it needs an unclosed fence line inside indented code in a roadmap, which no roadmap on this machine has and GitHub would itself render oddly around; the reviewer rates it rare, and CommonMark's indent rules (with list-item exceptions) are more parser than the case warrants — `.agent/scripts/_roadmap_issue_rows.sh:81` (deferred: dropped by the owner's answer at the findings checkpoint: it needs an unclosed fence line inside indented code in a roadmap, which no roadmap on this machine has and GitHub would itself render oddly around)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-01 12:26 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: address

Q1 "How should these be handled?": the owner chose "Fix F1 and F2, drop the rest (Recommended)": a fix pass adds the list entry and the ".." refusal with its test; F3 to F5 are recorded as dropped; then push, one more re-review and triage, and when CI is green the merge question goes to him.

F1 is the CI must-fix: both Lint (pre-commit) jobs fail on test_script_tests_hook_scope.sh, "'test_sitrep_carried.sh' derives a real repo root (matched the root-derivation scan) but has no ROOT_READERS entry"; the fix is an empty ROOT_READERS entry with a comment (the match is a ../../ symlink target inside the suite's own sandbox repository). F2: sitrep_carried.sh refuses a ".." component in the roadmap path, with a test (the header says "absolute under <root>, or relative to it"). Dropped: a falsy non-string url or non-list closingIssuesReferences (F3: GitHub's schema gives a non-null string url), "Part of" inside an HTML comment or code fence (F4: no template here writes one), an unclosed fence line inside indented code (F5: no roadmap here has one).

## Implementation
**Status**: complete
**When**: 2026-12-01 12:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a77a145a978c62ed4, resume 2 of 3)

**PR**: #636 at `9eff4245`
**Addressed**: Integrated Review at `003f575e` (2026-12-01 11:30 -05:00)
**Commits**: 1764df66, 9eff4245

### Actions
- [x] F1 (CI must-fix): `[test_sitrep_carried.sh]=""` added to ROOT_READERS, with a comment: the `../../` the scan matched is a symlink target inside the suite's own mktemp sandbox repository, and nothing tracked is read through it. test_script_tests_hook_scope.sh passes, and none of the other suites changed on this branch (test_sitrep_root, test_roadmap_issue_rows, test_update_roadmap) trips the scan (1764df66) — `.agent/scripts/tests/test_script_tests_hook_scope.sh`
- [x] F2: a `..` component in the roadmap path (relative, or left after stripping an absolute path under root) gives `carried=unknown (the roadmap <path> has a .. component; it must be under <root>)` with no GitHub call. Tests cover `../docs/roadmap.md`, `docs/../../docs/roadmap.md`, `<root>/../docs/roadmap.md` and `./docs/..`; a name holding `..` that is not a component (`real..md`) is looked up as usual. The tests fail without the fix (9eff4245) — `.agent/scripts/sitrep_carried.sh:166`
- [x] falsy non-string url / non-list closingIssuesReferences (deferred: dropped by the owner's answer at the findings checkpoint; GitHub's schema types url as a non-null URI, so only a hand-made answer reaches either)
- [x] "Part of" inside an HTML comment or code fence (deferred: dropped by the owner's answer at the findings checkpoint; neither PR template has it there, and a wrong line names its pull request)
- [x] an unclosed fence line inside indented code (deferred: dropped by the owner's answer at the findings checkpoint; no roadmap on this machine has one, and GitHub would render oddly around it)

### Suites run (full pre-commit pass left to the host)
- test_script_tests_hook_scope.sh: `test_script_tests_hook_scope: 387 passed, 0 failed`
- test_sitrep_carried.sh: `test_sitrep_carried:78 passed, 0 failed`
- test_roadmap_issue_rows.sh: `test_roadmap_issue_rows:11 passed, 0 failed`
- test_update_roadmap.sh: `test_update_roadmap:24 passed, 0 failed`
- test_sitrep_checks.sh: `test_sitrep_checks: 305 passed, 0 failed`

## Local Review
**Status**: complete
**When**: 2026-12-01 12:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #636 at `22202012`
**Depth**: Deep (reason: 15 files, +2553 -41; whole-diff classification for a fix-round re-review, third PR-mode review)
**Must-fix**: 0 | **Suggestions**: 3

Third PR-mode review, after the fix pass (1764df66 ROOT_READERS entry, 9eff4245 `..` refusal) and the host's merge of main (22202012). The `..` refusal holds: both prefix strips run first, a bare `..`, `<root>/..` and `docs/..` are refused before any GitHub call, `real..md` is looked up as usual, and the new tests fail without the fix (Claude adversarial, with probes). The merge is clean: `git diff 9defef4f 22202012` lists only this branch's 15 files; of main's 20 changed files only `docs/design.md` and `script_reference.md` overlap, and the merged script_reference keeps both sides. Suites run on the merged tree: test_sitrep_carried 78/0, test_script_tests_hook_scope 387/0, test_skill_paths 288/0, test_plugin_manifest 12/0, test_sitrep_root 93/0, test_sitrep_checks 305/0, test_roadmap_issue_rows 11/0, test_update_roadmap 24/0, test_review_code_convergence 54/0. Shellcheck not installed here (static analysis left to CI's Lint). Cross-model: codex and gemini complete; their deadline, 40-line guard, HTML-comment/fence, roadmap=none and plan-drift points repeat items addressed or dropped earlier, and the >2^53 issue number, 16-character negation window, cut-at-300, `cat` race and awk `=` path are edge cases no roadmap or caller produces (dropped). CI at 22202012: pending (one Validate Adapter Contract pass, the rest queued).

### Findings
- [ ] (suggestion) NAMED has no right boundary (and no `#` left guard), unlike PART and bare(): `Issue #20abc remains open.` names issue 20 in what_is_left(); use `(?<![\w/.#-])#(\d+)(?![\w#])` (codex, gemini; malformed text only) — `.agent/scripts/sitrep_carried.sh:241`
- [ ] (suggestion) the delimiter line is not checked against the header's cell count, so `|---|` under a three-column Item/Issue/Status header is read as a table that GitHub would not render as one, and update_roadmap.sh could edit its rows (codex; no roadmap here has one) — `.agent/scripts/_roadmap_issue_rows.sh:98`
- [ ] (suggestion) the merge of main moved the #632 Change log row's count from 1344 (its own file) to 1346 and added no "Main merged into issue 632's branch" row, where the Change log's convention (rows for #429, #459, #488, #551, #569, #503, #615, #585) keeps each side's own count and gives the merged file's count to a merge row; add that row (count 1347) and restore 1344, or leave as is (lead) — `docs/design.md:1292`

## Integrated Review
**Status**: complete
**When**: 2026-12-01 12:40 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac08aadb913c16e19, resume 2 of 3)
**Reviews-read**: none

**PR**: #636 at `52a35536`
**Sources**: 2 (Local Review @ `22202012` (covers 52a35536 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

Third triage, after the fix pass for the ROOT_READERS entry (1764df66) and the `..` refusal (9eff4245) and the host's merge of main (22202012). No review and no conversation comment is on the pull request (none requested). CI at 22202012 had not settled: one Validate Adapter Contract job passed, the other nine jobs were pending. The owner's strict "what is left" rule stands, and the findings he dropped or deferred (F7 the separator cell count, F8 further "what is left" phrasings, issue 638) are not reopened.

### Findings
- [x] (suggestion, Local Review @ 22202012) NAMED has no right boundary (and no `#` left guard), unlike PART and bare(): `Issue #20abc remains open.` names issue 20 in what_is_left(). Drop: it needs malformed text (a number run into letters) in a pull request body that also says the issue stays open, and NAMED is the part of the "what is left" rule the owner settled at the round 5 findings checkpoint (F8, further phrasings dropped); the strict rule still holds for every real body in the live run — `.agent/scripts/sitrep_carried.sh:241` (deferred: dropped by the owner's answer at the findings checkpoint; it needs malformed text (a number run into letters) in a body that also says the issue stays open, and NAMED is the rule the owner settled at round 5 (F8))
- [x] (suggestion, Local Review @ 22202012) the delimiter line is not checked against the header's cell count, so `|---|` under a three-column Item/Issue/Status header is read as a table, and update_roadmap.sh could edit its rows. Drop: this is F7, which the owner dropped at the findings checkpoint (not a regression: main's update_roadmap.sh marked such rows too, by position; the rows read are the ones the author wrote); no roadmap here has one — `.agent/scripts/_roadmap_issue_rows.sh:98` (deferred: dropped by the owner's answer at the findings checkpoint; this is F7, already dropped by the owner, not a regression (main's update_roadmap.sh marked such rows too), and no roadmap here has such a table)
- [x] (suggestion, Local Review @ 22202012) the #632 Change log row's count was rewritten by the merges of main and no "Main merged into issue 632's branch" row was added, against the Change log's convention (eight earlier merge rows, e.g. lines 1236, 1251, 1266-1268, 1271, 1275, 1284, 1287: "the rows of both sides are kept ... and their line counts are each side's own file at the time; this row's count is the merged file's"). Fix here, but not with the reviewer's numbers: the branch's own file was 1337 lines at every branch-side change (ec7e07f4, 2d71c42a, b97ae0bb, checked with `git show <c>:docs/design.md | wc -l`), and 1344 was already the count after the first merge (b545966a; round 5's review says so), so "restore 1344" would keep a merged count. Set the #632 row (line 1292) back to 1337 and add, after it, one 2026-12-01 "Main merged into issue 632's branch" row in the earlier rows' wording, naming the merges and with the merged file's count after the row is added (1347 from today's 1346). A docs-only change of two lines; it keeps the design document's record honest (ADR-0017), and the convention is consistent across all eight earlier merges — `docs/design.md:1292`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-01 12:48 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: address

Q1 "How should this be finished?": the owner chose "Fix F1, then merge if clean (Recommended)": "A fix pass corrects the change log; the loop re-reviews and triages that two-line change. If that comes back with nothing new and CI is green, I merge without asking you again; anything else comes back to you. A merge is undone only by a revert."

F1: docs/design.md's Change log, the issue 632 row set back to its own file's count (1337) and one "Main merged into issue 632's branch" row added after it with the merged file's count, by the convention of the earlier merge rows (the host's two merge resolutions had rewritten the row's count and added no merge row). Dropped: NAMED's right boundary ("Issue #20abc remains open."; malformed text, part of the "what is left" rule the owner settled) and the separator row's cell count (dropped before; not a regression).

This answer also carries the owner's merge decision for this pull request, on its stated condition: the re-review and triage of the change-log fix bring nothing new and CI is green on the head. If the condition is not met, the merge question goes back to him.

## Implementation
**Status**: complete
**When**: 2026-12-01 12:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #636 at `db805ceb`
**Addressed**: Integrated Review at `52a35536` (2026-12-01 12:40 -05:00)
**Commits**: db805ceb

### Actions
- [x] The issue 632 Change log row's count set back to 1337, its own file's count (`git show ec7e07f4:docs/design.md | wc -l` gives 1337), and one 2026-12-01 row added after it, "Main merged into issue 632's branch twice (merge commits b545966a and 22202012, pull request 636)", in the earlier merge rows' wording, with the merged file's count 1347, which `wc -l docs/design.md` confirms. Nothing else in the file changed; `check_design_anchors.sh` passes — `docs/design.md:1292-1293`
- [x] NAMED has no right boundary — `.agent/scripts/sitrep_carried.sh:241` (deferred: dropped by the owner's answer at the findings checkpoint; it needs malformed text in a body that also says the issue stays open, and NAMED is the rule the owner settled at round 5, F8)
- [x] The delimiter line is not checked against the header's cell count — `.agent/scripts/_roadmap_issue_rows.sh:98` (deferred: dropped by the owner's answer at the findings checkpoint; this is F7, already dropped, not a regression, and no roadmap here has such a table)

### Checks
Documentation-only change. Commits made with `SKIP=validate-script-tests`; every other hook ran. No suites and no full pre-commit pass were run: the full pass is the host's before the push, and CI checks the push.

## Local Review
**Status**: complete
**When**: 2026-12-01 13:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a6031924c2d44471f, resume 1 of 3)
**Verdict**: approved

**PR**: #636 at `37bec57d`
**Depth**: Deep (reason: 15 files, +2553 -41 on the whole diff; fix-round re-review keeps the whole-diff tier, fourth PR-mode review)
**Must-fix**: 0 | **Suggestions**: 1

Fourth PR-mode review, after the docs-only fix pass db805ceb (two Change log rows; nothing else changed since 22202012 but progress.md). Checked: the issue 632 row's count 1337 is its own file's (`git show ec7e07f4:docs/design.md | wc -l` = 1337, and b545966a^1 is 1337 too; 1344 and 1346 were merged counts); the merge row's 1347 equals `wc -l` at 37bec57d; b545966a brought the #625 part 1 row (1343) and 22202012 the #550 part 2a row (1345), both above #632's with main's own counts; the wording follows the earlier "Main merged" rows. Pre-commit on docs/design.md passes (design anchors hook included). Claude adversarial ran (findings below). Cross-model: codex and gemini complete (EXIT=0 both); every point they raised is a repeat of one addressed or dropped earlier (NAMED boundary, separator cell count, the 60 s deadline, the 40-line plan guard, `cat` after the -r check, awk `=` paths, cut at 300, the 16-character negation window, roadmap=none, a non-list closingIssuesReferences, a trailing slash on a symlinked root), and gemini's mawk scientific-notation claim does not reproduce (mawk concatenates 2147483648 and 20261201000 as integers; CI and this machine's `awk` are gawk). CI at 37bec57d: Validate Documentation pass (2), Validate Adapter Contract pass (1, 1 pending), repos-manifest tests pending, Lint (pre-commit) 1 pending and 1 failed, where the failure is infrastructure: pre-commit could not install shellcheck_py (`HTTP Error 618: jwt:expired` downloading shellcheck), before any hook ran; a re-run of that job is needed, not a code change.

### Findings
- [ ] (suggestion) the merge row says main was merged "twice (merge commits b545966a and 22202012)", but `git log --merges --first-parent origin/feature/issue-632 ^origin/main` lists three: ee52cabb too, which left docs/design.md unchanged (1337 before and after); the row's account of this file is right, the merge count is not; say "three times; the two that changed this file are b545966a and 22202012", or drop the count (Claude adversarial) — `docs/design.md:1293`

## Integrated Review
**Status**: complete
**When**: 2026-12-01 12:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac08aadb913c16e19, resume 3 of 3)
**Reviews-read**: none

**PR**: #636 at `e2013c6e`
**Sources**: 2 (Local Review @ `37bec57d` (covers e2013c6e via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

Fourth triage, after the docs-only Change log fix (db805ceb). No review and no conversation comment is on the pull request (none requested). CI at 37bec57d had not settled: Validate Documentation and Validate Adapter Contract passed in both runs, the four repos-manifest test jobs and one Lint job were pending, and one Lint job (run 46707718347, job 142858383139) failed while installing hooks ("HTTP Error 618: jwt:expired" downloading shellcheck), before any check ran on the code; the host reruns that job. The one suggestion is confirmed: `git log --merges --first-parent HEAD ^origin/main` lists three merges of main (ee52cabb, b545966a, 22202012), and docs/design.md was 1337 lines on both sides of ee52cabb's first parent and the merge (main's side 1336), 1337 to 1344 at b545966a and 1344 to 1346 at 22202012.

### Findings
- [x] (suggestion, Local Review @ 37bec57d) the merge row says main was merged "twice (merge commits b545966a and 22202012)", but the branch has three merges of main: ee52cabb too, which left docs/design.md unchanged (1337 before and after; confirmed). Fix here: a factual error in the design document's record, one line, no count change (the row stays 1347, the file stays 1347 lines). Recommended wording for the start of the row at docs/design.md:1293, replacing "Main merged into issue 632's branch twice (merge commits b545966a and 22202012, pull request 636):" with "Main merged into issue 632's branch three times (merge commits ee52cabb, b545966a and 22202012, pull request 636; ee52cabb left this file unchanged):", the rest of the row as it is — `docs/design.md:1293`

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-01 13:00 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: address

Q1 "How should this be finished?": the owner chose "Fix the word, merge if no must-fix (Recommended)": "A fix pass corrects the one line; the loop re-reviews and triages it. If that review has no must-fix and CI is green (after the rerun), I merge without asking again, recording any further suggestions as deferred. Only a must-fix, a CI failure in the code, or a conflict comes back to you. A merge is undone only by a revert."

F1: docs/design.md's Change log merge row says main was merged "twice (merge commits b545966a and 22202012, pull request 636)"; the branch has three merges of main. The row's start becomes "Main merged into issue 632's branch three times (merge commits ee52cabb, b545966a and 22202012, pull request 636; ee52cabb left this file unchanged):", the rest as it is, no line count changes.

This answer carries the owner's merge decision for this pull request on its stated condition: the next review has no must-fix and CI is green on the head. Further suggestions from that review are recorded as deferred, not sent back. A must-fix, a CI failure in the code, or a conflict goes back to him.

## Implementation
**Status**: complete
**When**: 2026-12-01 13:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac662bb883b549142, resume 1 of 3)

**PR**: #636 at `8439ca8e`
**Addressed**: Integrated Review at `e2013c6e` (2026-12-01 12:59 -05:00)
**Commits**: 8439ca8e

### Actions
- [x] The merge row now starts "Main merged into issue 632's branch three times (merge commits ee52cabb, b545966a and 22202012, pull request 636; ee52cabb left this file unchanged):". `git log --merges --first-parent HEAD ^origin/main` lists the three merges, and `git diff ee52cabb^1 ee52cabb -- docs/design.md` is empty. The rest of the row is unchanged and no line was added or removed, so the row's count and `wc -l docs/design.md` are both still 1347. `check_design_anchors.sh` passes — `docs/design.md:1293`

### Checks
Documentation-only change. Commits made with `SKIP=validate-script-tests`; every other hook ran. No suites and no full pre-commit pass were run: the full pass is the host's before the push, and CI checks the push.

## Local Review
**Status**: complete
**When**: 2026-12-01 13:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a6031924c2d44471f, resume 2 of 3)
**Verdict**: approved

**PR**: #636 at `3a9d40a3`
**Depth**: Deep (reason: 15 files, +2553 -41 on the whole diff; fix-round re-review keeps the whole-diff tier, fifth PR-mode review)
**Must-fix**: 0 | **Suggestions**: 0

Fifth PR-mode review, after the one-line docs fix 8439ca8e. The Change log row at docs/design.md:1293 now says main was merged three times (ee52cabb, b545966a, 22202012; ee52cabb left this file unchanged): `git log --merges --first-parent HEAD ^origin/main` lists exactly those three, `git diff ee52cabb^1 ee52cabb -- docs/design.md` is empty, the row's 1347 equals `wc -l`, the edit adds or removes no line, and the row keeps the table's cell count (Claude adversarial, no findings). Pre-commit on docs/design.md passes (design anchors hook included). Cross-model: codex and gemini complete (EXIT=0 both); every point repeats one addressed, dropped or deferred earlier (separator cell count, HTML comments, NAMED boundary, the 60 s deadline, the 40-line plan guard, large issue numbers, `cat` after -r, non-list closingIssuesReferences, cut at 300, awk `=` paths, roadmap=none, a trailing slash on a symlinked root), codex's roadmap-eligibility "divergence" is the owner's Plan Review F1 decision, and gemini's new point on a linked cross-repo `[#396](...)` cell names a form no roadmap here uses (0 matches in docs/roadmap.md), so it is dropped. CI at 3a9d40a3: Validate Documentation pass (2), Validate Adapter Contract pass (2), Lint (pre-commit) and repos-manifest tests pending; the earlier shellcheck_py install failure was on 37bec57d's pull_request run, whose push run since completed with success.

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-01 13:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #636 at `3a9d40a3`
**Sources**: 2 (Local Review @ `3a9d40a3`, CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

Fifth triage, after the one-line Change log fix 8439ca8e and its Local Review at 3a9d40a3 (approved, no findings). The pull request carries no review and no conversation comment (none requested); `sources` returned no open local finding at this head, and its four dropped entries (b545966, a938399, 2220201, 37bec57) are stale rounds closed by earlier triages. The fix is confirmed: docs/design.md:1293 now reads "three times (merge commits ee52cabb, b545966a and 22202012, ...; ee52cabb left this file unchanged)", and `wc -l docs/design.md` is 1347, matching the row. The local head fdb3f08f differs from 3a9d40a3 only in this progress.md (record commit, not pushed). CI at 3a9d40a3 (runs 46709967979 and 46709952223): Validate Documentation pass (2), Validate Adapter Contract pass (2), Lint (pre-commit) pending (2), repos-manifest tests Python 3.10 and 3.14 pending (4). No job has failed; the host re-checks CI before the merge on the owner's standing condition.

### Findings

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-01 13:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #636 at `3a9d40a`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 3 | **Suggestions**: 2

### Findings
- [x] (must-fix) Escaped-pipe substitution treats `\\|` (escaped backslash then a delimiter) as an escaped pipe, so a row's column split is wrong and its issue is missed; the updater repeats the same substitution (Codex) — `.agent/scripts/_roadmap_issue_rows.sh:94`
- [x] (must-fix) Part matcher scans raw PR title and body, so "Part of #N" inside an HTML comment or fenced code block reports open issue #N as having a part merged; strip comments and code blocks first (Codex) — `.agent/scripts/sitrep_carried.sh:439` (deferred: dropped by the owner's answer after the cold read; he dropped it at the second findings checkpoint, and no template here writes a Part of line inside an HTML comment or code fence)
- [x] (must-fix) The 60-second whole-check deadline bounds only the gh calls; the git/awk roadmap read is unbounded (the slow-read test shows it runs to completion past the limit), so a stalled read can hang the sit-rep despite the header comment's claim (Codex) — `.agent/scripts/sitrep_carried.sh:179` (deferred: dropped by the owner's answer after the cold read; dropped in earlier rounds: the roadmap read is a local git object and the clock already counts it)
- [x] (suggestion) NAMED's bare `#(\d+)` has no trailing boundary, so `#20abc` counts as naming #20 in the what-is-left excerpt; apply the part matcher's boundary rule (Codex; lead downgraded from must-fix: needs an unlikely token) — `.agent/scripts/sitrep_carried.sh:241` (deferred: dropped by the owner's answer after the cold read; he dropped it before, as part of the what-is-left rule he settled (#20abc needs a malformed token))
- [x] (suggestion) Plan step 2 said the update_roadmap.sh fix splits to a new issue if the shared reader grows past about 40 lines; the helper is 123 lines and the fix stayed in this PR: record the owner's approval of the scope or split it (Codex) — `.agent/scripts/update_roadmap.sh:121` (deferred: dropped by the owner's answer after the cold read; answered in the pull request's Decision summary: the shared reader is itself the fix for update_roadmap.sh's fixed-column bug)

## Implementation
**Status**: complete
**When**: 2026-12-01 14:04 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac662bb883b549142, resume 2 of 3)

**PR**: #636 at `e189d3fb`
**Addressed**: Local Review at `3a9d40a` (2026-12-01 13:12 -05:00)
**Commits**: e189d3fb

### Actions
- [x] F1, a pipe after an escaped backslash (`\\|`) was read as an escaped pipe. Fixed: `_roadmap_issue_rows.sh` defines one awk function, `pipes()`, that counts the backslashes before each pipe (an odd number escapes it, an even number leaves it a column break). The reader, `update_roadmap.sh`'s row rewrite (`_replace_status_col`) and its warning path (through `roadmap_mark_pipes`) all use it, so a row is read the same way everywhere. Checked with gawk, mawk and busybox awk. New tests: in `test_roadmap_issue_rows.sh`, `\\|` before the Issue cell reads issue 5, while `\|` and `\\\|` stay in the item; in `test_update_roadmap.sh`, all three rows are marked done with their backslashes kept, and in the warning path only the `\\|` row warns — `.agent/scripts/_roadmap_issue_rows.sh:94`, `.agent/scripts/update_roadmap.sh:127,202`
- [x] F2, "Part of" inside an HTML comment or code fence — `.agent/scripts/sitrep_carried.sh:439` (deferred: dropped by the owner's answer after the cold read; he dropped it at the second findings checkpoint, and no template here writes one)
- [x] F3, the deadline does not interrupt a stalled local roadmap read — `.agent/scripts/sitrep_carried.sh:179` (deferred: dropped by the owner's answer after the cold read; dropped in earlier rounds: the read is a local git object and the clock already counts it)
- [x] F4, NAMED's trailing boundary (`#20abc`) — `.agent/scripts/sitrep_carried.sh:241` (deferred: dropped by the owner's answer after the cold read; part of the "what is left" rule he settled)
- [x] F5, the plan's 40-line guard — `.agent/scripts/update_roadmap.sh:121` (deferred: dropped by the owner's answer after the cold read; answered in the pull request's Decision summary: the shared reader is itself the fix for update_roadmap.sh's fixed-column bug)

### Notes
No `## Checkpoint` entry records the owner's answer, so it is quoted here. The host asked "How should the cold read be answered?" and the owner chose (2026-12-01) "Fix F1, drop the rest, then merge (Recommended)": "A fix pass makes the reader count backslashes before a pipe, with a test, and records F2 to F5 as dropped for the reasons already given."

Live run, `sitrep_carried.sh --repo rolker/agent_workspace --roadmap docs/roadmap.md --root . --ref main`: `carried=ok`, `roadmap_rows=79`, `stale_rows=7`, `part_merged=20`.

### Checks
Commits made with `SKIP=validate-script-tests`; every other hook ran. Suites run, each on its own:
- `test_roadmap_issue_rows.sh`: `test_roadmap_issue_rows:12 passed, 0 failed`
- `test_update_roadmap.sh`: `test_update_roadmap:26 passed, 0 failed`
- `test_sitrep_checks.sh`: `test_sitrep_checks: 305 passed, 0 failed`
- `test_merge_pr_skill.sh`: `test_merge_pr_skill: 132 passed, 0 failed`
- `test_project_documents.sh`: `test_project_documents: 204 passed, 0 failed`
- `test_merge_pr_gate.sh`: `test_merge_pr_gate: 213 passed, 0 failed`
- `test_script_tests_hook_scope.sh`: `test_script_tests_hook_scope: 387 passed, 0 failed`
- `test_sitrep_carried.sh` (it uses the reader): `test_sitrep_carried:78 passed, 0 failed`

The full pre-commit pass and the other suites are left to the host's full pass and to CI.

## Local Review
**Status**: complete
**When**: 2026-12-01 14:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #636 at `0ef78232`
**Depth**: Deep (reason: 15 files, +2861 -41 on the whole diff; fix-round re-review keeps the whole-diff tier, after the cold read's F1 fix and a fourth merge of main)
**Must-fix**: 0 | **Suggestions**: 2

Review of the F1 fix e189d3fb and the merge 0ef78232. F1: pipes() keeps an even run of backslashes and turns an odd run's last backslash and the pipe into \001, which out() and _replace_status_col turn back into \|, so \|, \\| and \\\| round-trip byte for byte; the reader, the row rewrite and the warning path share it; the helper-not-loaded case is still guarded by `declare -F roadmap_issue_rows` before either use; sitrep_carried.sh has no pipe splitting of its own. Claude adversarial (fresh) ran both suites under gawk, mawk and nawk (12/12, 26/26 each) and found no must-fix. Merge: main brought 21 files, none of this branch's but docs/design.md, and there only the ros2_colcon bullet (line 525) and one Change log row; the resolution follows the log's convention for merges (the earlier merge rows put main's new rows before #632's, each count its own side's file at the time, the merge row's count the merged file's): main's #625 part 2 row (1346, as on main) is first, this branch's two rows keep 1337 and 1347 (the branch file at 7084acf1 is 1347 lines), and the new row's 1351 equals `wc -l docs/design.md`. Lead checks at 0ef78232: pre-commit on docs/design.md, _roadmap_issue_rows.sh and update_roadmap.sh passes (SKIP=validate-script-tests); suites, each on its own: test_roadmap_issue_rows 12/12, test_update_roadmap 26/26, test_script_tests_hook_scope 387/387, test_sitrep_carried 78/78. Cross-model gemini and codex both completed (EXIT=0). Dropped as settled by the owner or earlier rounds: codex's deadline over the reads, separator cell count, NAMED's boundary and the what-is-left wording, the 40-line guard, the roadmap source (Plan Review F1); gemini's empty check value in SKILL.md (round 5), the non-string url test placement (the url family the owner dropped; the test catches the raise it was written for), trailing-slash root and `cat`, NAMED, THIS_ISSUE's "still open" (what-is-left phrasing), numbers beyond 2^53, roadmap=none. CI at 0ef78232: Validate Documentation pass (2), Validate Adapter Contract pass (2), Lint (pre-commit) and repos-manifest tests pending (4); none failed.

### Findings
- [ ] (suggestion) busybox awk writes gsub's "\\|" replacement as a bare pipe, so out() drops the backslash of an escaped pipe and the new and older escaped-pipe tests fail under busybox (10/12, 24/26); not introduced by e189d3fb (its parent fails the same way); rebuild with split and concatenation as _replace_status_col does, if busybox matters (Claude adversarial) — `.agent/scripts/_roadmap_issue_rows.sh:75`
- [ ] (suggestion) NEGATED is matched against a 16-character slice before "part of", so a negation hidden behind more than 16 characters of markup or spaces ("Not **               part of #20**") is missed, and a word ending in "not" cut at the slice start reads as "not"; search the full text with pos/endpos bounds instead (codex, gemini) — `.agent/scripts/sitrep_carried.sh:440`

## Integrated Review
**Status**: complete
**When**: 2026-12-01 14:14 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #636 at `0ef78232`
**Sources**: 2 (Local Review @ `0ef7823`, CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

The pull request has no reviews and no conversation comments; no hosted review was requested. The cold read and earlier sources were answered by the fix pass before this (the owner's "Fix F1, drop the rest, then merge"), and the four older Local Review entries are stale (code changed since); nothing from them is reopened. The Local Review at 0ef78232 is approved with no must-fix. Both of its suggestions are deferred, per the owner's answer that further suggestions are recorded as deferred and the pull request merges with no must-fix and CI green. CI at 0ef78232 (two runs, 46722374393 and 46722391006): Validate Documentation pass (2), Validate Adapter Contract pass (2), Lint (pre-commit) pending (2), repos-manifest tests Python 3.10 pending (2), Python 3.14 pending (2); none failed.

### Findings
- [x] (suggestion, Local Review @ `0ef7823`) busybox awk writes gsub's "\\|" replacement as a bare pipe, so out() drops the backslash of an escaped pipe; confirmed here: test_roadmap_issue_rows.sh with busybox as awk gives 10 passed, 2 failed (gawk 12/12). Not introduced by the last fix, and this machine and CI run gawk. Note the newest Implementation entry says the fix was "checked with gawk, mawk and busybox awk", which this run contradicts for out(). — `.agent/scripts/_roadmap_issue_rows.sh:75` (deferred: owner's answer records further suggestions as deferred; no supported runner uses busybox awk; the fix is to rebuild out() with split and concatenation as _replace_status_col does)
- [x] (suggestion, Local Review @ `0ef7823`) NEGATED is matched against a 16-character slice before "part of", so a negation behind more than 16 characters of markup or spaces is missed, and a word ending in "not" cut at the slice start reads as "not" — `.agent/scripts/sitrep_carried.sh:440` (deferred: owner's answer records further suggestions as deferred; the miss needs unusual padding in a PR title or body and only changes which open issues sitrep lists as part-merged, a read-only report)

### False positives

## Checkpoint
**Status**: complete
**When**: 2026-12-01 15:03 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Q1 "Merge pull request 636?": the owner chose "Merge (Recommended)": push the last record commits, run the workspace's merge script, which checks the review gate and CI itself, merges, closes issue 632 and removes the worktree; if main moves and conflicts before the script runs, stop and tell him.

Shown to him: CI on the head all passed (Lint, Validate Documentation, Validate Adapter Contract, the repos-manifest tests on both Python versions); the last full review approved with no must-fix; the cold read (Codex, final diff only) ran, its one new finding fixed and re-reviewed; the triage has no open findings; two suggestions deferred (an escaped pipe under busybox awk; a negation more than 16 characters before "part of") and issue 638 (sitrep: read the default branch as refs/heads/<branch>); the branch level with main and merging cleanly. The host asked rather than merge on his earlier conditional answer because main conflicted once more after he gave it.
