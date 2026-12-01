# Plan: sitrep: report roadmap rows whose issue is closed, and open issues with a part merged

## Issue

https://github.com/rolker/agent_workspace/issues/632

## Context

Two kinds of carried work go stale unseen. A roadmap row marked planned or deferred whose issue is closed (six on 2026-11-30), and an open issue that merged pull requests call "Part of #N" (18 on 2026-11-30). Both came out of the local-model trial of issue 621 (local LLM for janitor tasks) and need no model. The owner's decision of 2026-11-30 keeps both as a tracked read-only script whose findings the sit-rep shows under Problems. The Issue Review actions and the owner's checkpoint answer (the look at why `update_roadmap.sh` missed the rows is part of this plan; a small fix goes in the same pull request, otherwise a new issue) are taken up below.

Why `update_roadmap.sh` missed the six rows, found by running it with `--dry-run` for each issue and reading the issues' close data:
- Manifest support (issue 267, twice in the table) and Parity audit of the fork (issue 253): the rows are in a `| Step | Item | Issue | Status |` table. `_try_table_format` reads the issue from the second cell and the status from the third, which fits `| Item | Issue | Status |` tables only. For these it prints "No roadmap entries found". This is a bug in the script, and a small one.
- JSONL review tracking (issue 51): closed 2026-03-23, before the script was added (2026-04-05). The script would match it now.
- Design skill (issue 74) and Visual companion UI (issue 30): closed as not planned on 2026-09-28 with no pull request, so `merge_pr.sh` never ran the script. Run by hand it would mark them done, which is wrong for work that was dropped.

## Approach

1. **A shared row reader, `.agent/scripts/_roadmap_issue_rows.sh` (sourced)** — `roadmap_issue_rows <file>` prints one TAB row per table row of a roadmap: line number, item, the issues in the Issue column, the status. The columns come from the table's own header row (the nearest header above with an `Issue` cell and a `Status` cell), not a fixed position, so the `Step | Item | Issue | Status` and `Item | Issue | Status | Source` shapes both read. A table with no Issue column gives no rows: the `Item | Source | Status` ones, and the `| Line | Check |` tables in the parts' roadmaps (`docs/manifest/roadmap.md`, `tools/repos-manifest/docs/roadmap.md`), which are left alone on purpose. The Issue cell may hold several issues; each bare `#N` is listed. Only a bare `#N` is this repository's issue: an `owner/repo#N` (`docs/roadmap.md` line 302, `rolker/unh_marine_autonomy#396`) is another repository's and is skipped, so it is never read as this repository's issue 396.
2. **Fix `update_roadmap.sh`** — `_try_table_format` finds the Issue and Status columns through the same header reading and `_replace_status_col` takes the column number instead of 4. `update_roadmap.sh` keeps its current rule that the Issue cell must be exactly the one issue, so a row naming several issues (`docs/roadmap.md` line 277: #235, #237, #248, #252) or another repository's issue is never marked done by one merge. The existing cases in `test_update_roadmap.sh` stay; add a step-numbered table (issue in the fourth cell) that is marked done, a multi-issue cell and an `owner/repo#N` cell that are left alone when that number merges, and a `| Line | Check |` row that names `(#N)` in prose, left untouched. If the helper turns out larger than about 40 lines or needs the checklist format changed too, this step drops out of the pull request and becomes a new issue, and step 1's reader stays for the sit-rep only. Rows for issues closed before the script existed or closed as not planned are not a script fault: the sit-rep finding is how they surface, and it prints the close reason so a not-planned row is not read as done.
3. **The script, `.agent/scripts/sitrep_carried.sh`** — `--repo <owner/repo|none>` (the sit-rep passes `pr_source`, as for `sitrep_ci_main.sh`) and `--roadmap <file>`; read-only. It makes two bounded `gh` reads, both on github.com with `-R github.com/<repo>`: one `gh issue list --state all --limit 2000 --json number,title,state,stateReason,closedAt,url` and one `gh pr list --state merged --limit 2000 --json number,title,body,closingIssuesReferences,mergedAt,url`. Each call is bounded at 30 seconds and the whole script at 60, in the way `sitrep_ci_main.sh` does it. A list that returns as many as its limit is reported as incomplete ("read 2000, there may be more"), and a named issue missing from a full list is "not told", never "not closed".
4. **Stale rows** — from step 1's rows, a row whose status is not `done` and whose bare issues are CLOSED in the issue list. So `planned`, `deferred` and `in progress` rows count (line 277 is `in progress` with four closed issues). Terminal statuses are not stale: `declined` and `subsumed by #N` (a status starting with `subsumed`) are finished decisions, and `done` is done. Printed as `stale_row=<roadmap line>\t<row item>\t#<N> <title>\t<closed date>\t<COMPLETED|NOT_PLANNED>`. A row naming several issues is stale only when all of them are closed (a row with one still open is carried work); a row whose cell holds only other repositories' issues has none of its own and is not checked. An issue that was reopened is OPEN in the list, so it is not stale. Only the session root's own roadmap is checked; the sub-roadmaps of parts (ADR-0022, a part owns its inside) are not followed. The parts' own sessions get the check for their roots, and following the pointer table is a later step if the owner wants it.
5. **Part merged** — the trial's `PART` pattern (`part( X)? of #N`) over each merged pull request's title and body (the signature block cut off), leaving out an issue the same pull request closes (`closingIssuesReferences`) and keeping issues that are OPEN in the list. Printed as `part_merged=<count>` and one `part_merged_issue=#<N> <title>\t<pull requests, oldest first>\t<what is left or empty>` per issue. The "what is left" sentence is the trial's `LEFT` pattern over the latest such pull request, and is empty when it finds none, never a guess. "Part of #N" in an issue body is not read, only merged pull requests.
6. **Output states** — `carried=ok|incomplete (<why>)|unknown (<why>)|skipped (<why>)`. A `gh` failure, a timeout or output that does not parse gives `unknown` with the reason and no findings; it never prints a count of 0. Values from GitHub have newlines and control characters replaced, as `sitrep_ci_main.sh` does.
7. **Skip rules in `sitrep_root.sh`** — two new lines beside the four existing ones: `check_roadmap_rows` (run when the root has a roadmap, shown by the existing `roadmap`/`roadmap_why`, and `pr_source` is not `none`; otherwise `skipped (<why>)`) and `check_part_merged` (run when `pr_source` is not `none`). A roadmap with no rows that name an issue is not a skip: the script reports `stale rows: 0` for it. Update the header comment of `sitrep_root.sh`. The sit-rep calls the script only when these lines say `run`.
8. **Sit-rep skill** — `.claude/skills/sitrep/SKILL.md` step 6 gets a block beside the CI call, and the Problems text and closing layout get: one Problems line per stale row (row, issue number and title, close date and reason), and one line "<n> open issues have a part merged" with the list lower down beside the Deferrals counts, so the top stays short. An `unknown` or `incomplete` result is said as such. The skill's Skipped paragraph gains the two checks.
9. **Documents** — `docs/design.md#documentation-layers`: the Direction row lists the two new Problems checks and the second GitHub read (issues and merged pull requests, beside `sitrep_ci_main.sh`'s CI read), and the Change log gets a row. `script_reference.md`: rows for `sitrep_carried.sh` and `_roadmap_issue_rows.sh`, and the `sitrep_root.sh` row's check list. The `update_roadmap.sh` header says the columns are read from the table header.
10. **Tests** — new `.agent/scripts/tests/test_sitrep_carried.sh` (`chmod +x`), hermetic like `test_sitrep_ci_main.sh`: a `gh` stub on PATH answers from files and logs calls; no network. Cases: a row whose issue is open; a row that names no issue; a row naming two issues, one open; a row naming several issues all closed with status `in progress` (stale); `declined` and `subsumed by #N` rows with closed issues (not stale); a cell `rolker/unh_marine_autonomy#396` whose number is closed here (skipped); a `| Line | Check |` row naming `(#N)` in prose (no row); a closed-as-not-planned row and a completed one (reason printed); a reopened issue; a `Step | Item | Issue | Status` table and an `Item | Issue` table; a pull request that says "Part of #N" and closes it (not counted); a pull request with no sentence about what is left; "Part of" in an issue body only (not counted); two pull requests on one issue (latest gives the sentence); GitHub unreadable (stub fails, times out, prints junk) gives `unknown`, not 0; an issue list or pull request list at its limit gives `incomplete`; `--repo none` and a missing roadmap give a skip. Add the two check lines to `test_sitrep_root.sh` (the counts of four become six; roadmap present or absent, `pr_source` none or set). Add `test_roadmap_issue_rows.sh` cases if the helper is separate enough, else cover it in `test_update_roadmap.sh`. Run the three sit-rep suites and `test_update_roadmap.sh`, then `make lint`.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_roadmap_issue_rows.sh` | New: header-driven roadmap row reader |
| `.agent/scripts/update_roadmap.sh` | Read Issue and Status columns by header (the bug behind two missed rows) |
| `.agent/scripts/sitrep_carried.sh` | New: stale rows and part-merged issues |
| `.agent/scripts/sitrep_root.sh` | Two `check_<name>` lines and header comment |
| `.agent/scripts/tests/test_sitrep_carried.sh` | New, executable |
| `.agent/scripts/tests/test_sitrep_root.sh`, `test_update_roadmap.sh` | New cases; check counts |
| `.claude/skills/sitrep/SKILL.md` | Step 6 block, Problems text, closing layout, Skipped paragraph |
| `.agent/knowledge/script_reference.md` | Rows for the new scripts; `sitrep_root.sh` row |
| `docs/design.md` | Direction row and Change log |

## Prior Art

Taken: `update_roadmap.sh`'s table reading (its fixed-column grammar is what missed two rows, so the reader is made header-driven and shared); `sitrep_ci_main.sh`'s bounded read-only `gh` calls on github.com, 30 and 60 second limits, a full list read as incomplete, control characters stripped; `sitrep_root.sh`'s `check_<name>` mechanism for skips; `extract_gh_slug` through `pr_source`. The trial script (`real_run2.py`, issue 621): the `PART` and `LEFT` expressions and the planned/deferred row test. Left behind: the models, retrieval, git blame dates, parked notes. `_issue_helpers.sh`'s git-bug-first lookup was considered and not used: `issue_list_open` returns git-bug ids, not GitHub numbers, and merged pull requests are not in git-bug (ADR-0010), so `gh` is required for the pull request half either way; one source for both halves keeps the findings consistent. The roadmap parsing in `sitrep_checks.sh` reads Direction lines, not the status tables, so it is not reused.

## Serves

Trust, control and information (carried work that went stale becomes visible); `docs/design.md#documentation-layers`.

## Design Picture

Changes `docs/design.md#documentation-layers`: the Direction row names the sit-rep's Problems checks and its GitHub reads, so the two checks and the second read are added there, with a Change log row, in this pull request.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design row and Change log in the same change (step 9) |
| A change includes its consequences | Skip rules through `sitrep_root.sh`, the skill, script reference and tests all in the plan |
| Look for prior art | Section above |
| Test what breaks | Unreadable GitHub, a limit hit, reopened issue, several issues per row, other repositories' issues, terminal statuses, closing pull request |
| Only what's needed | One script, no model, no new store; the shared reader exists because the existing bug and the new check read the same grammar |
| Know whether it works | The cause of the missed rows is found here and fixed or filed, not deferred |
| Give the user what they need now | One line with a count, the list lower down; each finding carries the issue title |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0010 git-bug optional | Yes | `gh` needed for pull requests; skip line without it; reason above for not using git-bug for issues |
| 0016 user tier | Check | Confirm `.agent/user_tier_scripts.txt` lists no sit-rep scripts today; the new script follows `sitrep_ci_main.sh` in whatever it does |
| 0017 design is current | Yes | Step 9 |
| 0022 part owns its inside | Yes | Root's own roadmap only; parts' sub-roadmaps are not followed |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `sitrep_root.sh` check lines | `test_sitrep_root.sh` counts of four, skill step 6 | Yes |
| `update_roadmap.sh` column reading | `test_update_roadmap.sh`, header comment | Yes |
| New scripts | `script_reference.md` | Yes |
| The six stale rows themselves | `docs/roadmap.md` | No, the owner's to make; the script only reports |

## Open Questions

- Issues 74 and 30 were closed as not planned. The roadmap has no status for dropped work (only `done`, `planned`, `deferred`); which word should those rows get? The finding prints the reason, but marking is the owner's.
- Follow parts' sub-roadmaps later? This plan says no.

## Estimated Scope

One pull request. The `update_roadmap.sh` fix splits out to a new issue if the shared reader grows past about 40 lines.
