# Plan: Docs drift found by the 2026-10-27 audit

## Issue

https://github.com/rolker/agent_workspace/issues/402

## Context

The scope comment "Scope for the 2026-12-07 drive" replaces the body's "Done when". The script table moved to #711 (this issue must not touch `.agent/knowledge/script_reference.md`); the thin adapters were done in #661. What is left is a list of small docs edits, plus the Decision register's Re-examined cells, which the register's own rule puts in a separate PR. Two PRs: Part 1 `Part of #402`, Part 2 `Closes #402`.

## Approach

Part 1: one PR, `Part of #402`, docs edits only. One atomic commit per item.

1. **Onboarding guide** (`.agent/AGENT_ONBOARDING.md`, `document-package` at line 69) — list the committed skills (`ls .claude/skills`): drop `document-package`; add `document-project`, `inspiration-tracker`, `orchestrator`, `sitrep`, `analyze-permissions`; mark `start-task` Claude Code only.
2. **`.agent/knowledge/skill_workflows.md`** — index gains `address-findings`, `triage-reviews`, `sitrep`, `start-task`, `analyze-permissions`, `brand-guidelines`; lifecycle line includes triage-reviews and address-findings.
3. **Missing templates cited by skills** — `document-project/SKILL.md` (lines 128-129, 173): drop `package_documentation.md`; `component_documentation.md` does not exist either, so reword to "a README laid out from the source read" with no file promise. Then fix `docs/fork_parity.md` row 4 (line 86), whose note "`document-project` names `package_documentation.md` if available; it is absent here" goes stale. `test-engineering/SKILL.md` (lines 60-63, 138, 159, 243+): only `gtest_template.cpp`, `pytest_template.py`, `launch_test_template.py` exist; the Jest, Rust, Go and integration rows say "no template; write from the framework's own idiom" and the "using `jest_template.ts`" steps are reworded. Re-grep every cited path after.
4. **Orphan templates** — `grep` found no user of `ISSUE_PLAN.md`, `adr_template.md`, `ai-review.yml`, `improvement_issue.md` outside `docs/fork_parity.md` row 56. `pr_template.md` cannot be delivered: `gh_create_pr.sh` refuses `--template`/`-T` (lines 57, 125) and `.github/PULL_REQUEST_TEMPLATE.md` already exists, so delete it too. `git rm` all five (`ai-review.yml` also conflicts with the no-Copilot stance); keep `knowledge_update_issue.md`, `project_*.md` and `testing/` (re-check each for users before deciding). Update `docs/fork_parity.md` row 56's file list to match, and re-check `docs/design.md` for template mentions.
5. **Consequences map** (`principles_review_guide.md`) — add rows for the sit-rep (`sitrep_checks.sh`, roadmap `## Direction`) and the Decision register, unless already present; name the watched files in the map's "If you change" list.
6. **ADR-0001** — Status line gets "narrowed by ADR-0008" (Status-line note only).
7. **`docs/design.md`**, every citation re-derived at edit time from the scripts (`grep -n`, `wc -l`), none copied from the comment:
   - Registry/adapters passage (~555-561): state that `register_project.sh` (~825-829) sets `ros2_colcon` or `single_project` by detection, recorded as a known gap against ADR-0011 (moving it out of scope); fix `_WORKSPACE_ONLY_SYNC_TYPE` `adapter` line (also lines 398, 675 if they cite it).
   - ~492-493: list `register_session_root.sh`'s manifest options from its `--help`/arg parser.
   - AGENTS.md/CLAUDE.md line counts (line ~1144; now 200 and 46 per `wc -l`). A history row, if dated, stays; only current-state claims change.
   - Inventory row's script line citations (`worktree_create.sh` and every other script in that row).
   - Add a change-log row per the design's own convention.
8. **`docs/roadmap.md`** — from live `sitrep_carried.sh --repo rolker/agent_workspace --roadmap docs/roadmap.md` (7 stale rows: 309, 311, 332, 333, 354, 423, 424): COMPLETED rows become done, NOT_PLANNED rows (#74, #30) declined. Path 3 Direction line "A project's tests run the same way; project11 is the first": Check cell becomes `gh-issue 694 closed`, words unchanged. Re-run `sitrep_carried.sh` expecting `stale_rows=0`.
9. **Verify Part 1** — `check_design_anchors.sh`, `sitrep_checks.sh` on the roadmap, `make lint`/pre-commit on changed files. Skip the ~10 min full suite (drive rule; CI runs it). Run `make generate-skills` only if the `.PHONY` set changes (it should not).

Part 2: separate branch/PR, opened only after Part 1 has merged. Its body says `Closes #402` so the issue closes once both parts have landed; the PR body labels this as a deviation from the host's scope comment, which says `Part of #402` for the register PR (the owner's wording is not departed from). It carries the closing note.

10. **Decision register** (`docs/design.md`, table at ~1314) — all 24 Re-examined cells to `yes 2026-12-07`, plus the wording fixes: ADR-0001 "superseded, not edited beyond ADR-0008's addenda"; ADR-0006 Gemini adapter retired in #661, Codex and agy read AGENTS.md directly, Section becomes Instruction layers; ADR-0009 repos-manifest pinned by `.agent/repos-manifest.version`; ADR-0011 Standing "`--from <dir>`, else the cwd"; ADR-0017 "scoped by ADR-0022"; ADR-0021 also takes the manifest setup options (#503). No other Standing changes. Verify each against the ADR files before writing. Add the register PR's own change-log row (the register's rule, `docs/design.md` ~1310, and the Change log convention ~1375, with the file's line count), and run `check_design_anchors.sh` (the ADR-0006 Section cell becomes `#instruction-layers`).
11. **Closing note** on #402: script table moved to #711, thin adapters done in #661, out-of-scope items kept for the owner (AGENTS.md `--type` wording, ADR-0004/0005 edits, closing nightly-reported issues, and the "Issue and PR templates" wording at `AGENTS.md:197` and `CLAUDE.md:46`, which is stale once `pr_template.md` is gone; both are Ask First files and are not edited here).

## Files to Change

| File | Change |
|------|--------|
| `.agent/AGENT_ONBOARDING.md` | skill list |
| `.agent/knowledge/skill_workflows.md` | index and lifecycle line |
| `.claude/skills/document-project/SKILL.md`, `.claude/skills/test-engineering/SKILL.md` | reword missing-template references |
| `.agent/templates/{ISSUE_PLAN.md,adr_template.md,ai-review.yml,improvement_issue.md,pr_template.md}` | delete |
| `docs/fork_parity.md` | row 56 file list; row 4 note (line 86) |
| `.agent/knowledge/principles_review_guide.md` | consequences-map rows |
| `docs/decisions/0001-*.md` | Status-line note |
| `docs/design.md` | Part 1: passages above; Part 2: register cells and a change-log row |
| `docs/roadmap.md` | 7 status rows, one check cell |

Not touched: `.agent/knowledge/script_reference.md` (#711), `AGENTS.md` (Ask First).

## Prior Art

Nothing new is built. `sitrep_carried.sh` supplies the roadmap rows; `gh_create_pr.sh`'s own template handling decides pr_template; `/audit-workspace`'s register rule decides the PR split.

## Serves

Goal "Quality of the work" (README#workspace-goals; its bullet "A safeguard has to earn its cost"); `docs/design.md#the-design` (docs match what exists).

## Design Picture

No change to how the parts fit. The `docs/design.md` edits correct text to match code and record a known gap against ADR-0011; each gets a change-log row if the file's convention asks for one.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Verify before claiming | every line citation, count and skill list re-derived from the source at edit time |
| Only what's needed | unused templates deleted rather than wired |
| Enforcement over documentation | a check for skill-list/template-reference drift is noted as a possible follow-up, not built here |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0001/0008 | Yes | Status-line note only |
| ADR-0011 | Yes | gap recorded in design.md; no code move |
| ADR-0013 | Yes | progress entries |
| ADR-0017 | Yes | design corrections in the same PR; register cells in their own PR |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| templates deleted | `docs/fork_parity.md` rows 4 and 56, skill references | Yes |
| templates deleted | `AGENTS.md:197`, `CLAUDE.md:46` "Issue and PR templates" | No, Ask First; on the closing note for the owner |
| roadmap rows | `sitrep_carried.sh` count back to 0 | Yes |
| design.md | `check_design_anchors.sh` (both parts), change-log row (Part 2) | Yes |
| skills text | `make generate-skills` only if `.PHONY` changes | Checked |

## Open Questions

- The `knowledge_update_issue.md` and `project_*.md` templates were not in the scope's orphan list; keep unless grep shows no user (then mention to the owner rather than delete).

## Estimated Scope

Two PRs: the docs edits (Part of #402), then the register cells (Closes #402, opened after Part 1 merges).
