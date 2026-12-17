---
issue: 258
---

# Issue #258 — Carve large skill bodies into thin SKILL.md + references/, with a size ratchet test

## Issue Review
**Status**: complete
**When**: 2026-12-17 11:34 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #258

Comment: https://github.com/rolker/agent_workspace/issues/258#issuecomment-7812956108

### Scope Assessment

**Well-scoped?** Yes for the first part, as the owner's comment cuts it: `design-discussion` alone, one pull request saying `Part of #258`, plus the size test. No for the issue body as written, which lists ten skills and targets (4 KB, 8 KB) set against 2026-09-15 sizes; `design-discussion` is 63,225 bytes today (886 lines, checked), so a 4 KB or 8 KB target is not reachable for it by moving rationale alone. The plan must set its own target for this skill (the research digest's evidence points to an entry file that holds the conversation rules and stop conditions first, under 20,000 bytes and ideally near 8,000-10,000, so the first 5,000 tokens after a compaction hold the rules).
**Right repo?** Yes: workspace skills, tests, `.agent/knowledge`.
**Serves**: "A safeguard has to earn its cost" and the goal section on keeping context small for agents — `docs/design.md#skills` (the plan names the exact section names after reading `README.md#workspace-goals` and `docs/design.md#the-design`).
**Design picture?** No change to how the parts fit, if `references/` stays beside `SKILL.md`. Two open points that touch it: how Codex and `agy` sessions find `references/` (see below), and where the size budget lives; neither changes a design section if kept to existing mechanisms.
**Dependencies**: none blocking. Issue 370 (the design-discussion skill, open) holds the trial banner and the Carve/Create uses to record; the carve must not change a rule there. Issue 551 and 596 pins live in the same test file. Later parts (`sitrep`, `run-issue`, others) reuse the size test, so the test's shape set here is shared.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Only what's needed | OK | Carving removes standing context cost; the size test is one small file. |
| Enforcement over documentation | Action needed | The issue's size guard must be a real test (fails on growth), not a note. It needs a committed budget file that is only lowered, with `design-discussion` entered at its post-carve size and every other skill entered at today's size so the test passes now and no skill can grow unnoticed. Design-discussion's own entry file has no limit set in the body for this skill. |
| Keep one current design / docs follow code | Action needed | Moved text must stay reachable by the 34 `has "$DD"` pins in `.agent/scripts/tests/test_skill_paths.sh` (they read `SKILL.md` only, flattened). Each pin must follow its text to the reference file, not be dropped or loosened, and the pins must also check the entry file's pointers to each reference file exist (the digest records a pointer to a missing file that was never read). |
| Verify before claiming | Action needed | "No behaviour change" needs a before-and-after check that can run without a live design session. The plan must define it (see Recommendations); no source tested a design conversation, and a pin suite only proves the words exist, not that the agent follows a pointer. |
| Put each thing at the level it applies to | Watch | Mechanism in scripts: Step 0 (level, use, anchor and documents, about 22 KB) is the obvious script candidate, but a script is a behaviour change if it is done in the same pull request. Keep it a pure text move now and open a follow-up, or script it only where the output is identical and tested. |
| Skills are shared across agent CLIs | Watch | `.agent/knowledge/agent_cli_compatibility.md` says Codex and `agy` read a skill's `SKILL.md` by path from `.claude/skills/`. The plan must write each pointer as a path that works from the checkout and from the installed plugin copy, and check that the plugin packaging (`.claude-plugin/plugin.json` lists skill directories; `test_plugin_manifest.sh`) carries a `references/` folder. No skill has a `references/` folder today, so this is the first. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0013 (progress timeline) | Yes | This entry and the later phases. |
| ADR-0018 / ADR-0020 (plugin, skill scope) | Yes | The plugin ships skill directories; confirm a `references/` folder is included and that `session_scope` frontmatter stays in `SKILL.md`. |
| ADR-0022 (parts with their own design) | Maybe | The skill's Carve mode is about this; the carve of the skill itself does not trigger it. |
| ADR-0017 | No | No design picture change expected. |

### Consequences

- `.agent/scripts/tests/test_skill_paths.sh`: re-point pins (lines near 172 and 780-845 and others, 54 mentions of the skill) to the file that holds each text.
- Generated listings: `make generate-skills` makes `make_*` skills from Makefile targets, not from `SKILL.md`; the skill's frontmatter `description` stays in `SKILL.md`, so no listing should change. Check `git diff` of generated files after the carve rather than assume it.
- `.agent/scripts/check_design_anchors.sh` reads `.claude/skills/*/SKILL.md`; it must also read `references/*.md` so a design anchor cited from a moved text is still checked.
- `.agent/knowledge/agent_cli_compatibility.md` (where a CLI finds `references/`) and the script reference if a script is added.
- The issue 370 trial banner and its two-use rule stay in the entry file.
- Roadmap rows "Skill carving / token reduction" and "Context-budget ratchet" (`docs/roadmap.md`) are updated as part, not done.

### Recommendations

- Set the scope in the plan as: carve `design-discussion` only; the other skills in the body follow as later parts. Correct the stale body with one comment (not an edit): sizes as of 2026-12-17, the order, `what-next` replaced by `sitrep`, and the 4 KB / 8 KB targets replaced by a per-skill budget.
- Entry file order: the trial banner (short), usage and when not to use, the conversation rules (Steps 2 to 5, the rules about attack, defend, rounds), the stop conditions, and Step 0's decision outline; then pointers. Reference files read on entering a mode: `references/revise-record.md` (Steps 6-7, the record), `references/carve.md`, `references/create.md`, `references/needs-register.md`, `references/step0-documents.md`. Each pointer sits at the step that needs it and says what only that file holds (not a summary of it).
- The plan must say which text stays in `SKILL.md` by byte position: the conversation rules and stop conditions inside the first 20,000 bytes (the digest's cut at 20,000 characters; Claude Code's own cut is 5,000 tokens).
- Size test: `.agent/scripts/tests/test_skill_size.sh`, a committed budget file (one line per skill, bytes), fails when any `SKILL.md` exceeds its line or is missing from the file, and fails when a budget is raised in the diff against main only if cheap to do; otherwise state that raising is caught in review. Measure bytes of `SKILL.md`; also report (not fail on) bytes of `references/`. Wire it into the pre-commit script-test set so it runs.
- Before-and-after check without a live session: (a) the pins move with their text and all pass; (b) a script compares the multiset of rule lines (every line with must/never/always/stop/ask, with a Why or untested mark) from the old `SKILL.md` and the new entry plus references, and reports any line lost or changed; (c) a cold read by a fresh agent given only the new entry file, asked the stop-condition questions the old file answers, with the answers compared. A live Carve use, recorded on issue 370, is the real test and should be named as the first trial use after the merge, not a merge gate.
- Record the baseline before editing: `design-discussion` bytes and line count, and the byte position of the first conversation rule (past 25,000 today), then the same numbers after.
- Pointer rule from the digest to write into the plan: no summaries left where text moved; a pointer that names what only the file holds; every pointed-to file exists (tested).
- Keep the carve a text move; any mechanism-to-script work (Step 0) goes to its own follow-up issue, opened by the host after the owner agrees.


### Actions
- [ ] 
- [ ] 
- [ ] 
- [ ] Set the scope in the plan as: carve `design-discussion` only; the other skills in the body follow as later parts. Correct the stale body with one comment (not an edit): sizes as of 2026-12-17, the order, `what-next` replaced by `sitrep`, and the 4 KB / 8 KB targets replaced by a per-skill budget.
- [ ] Entry file order: the trial banner (short), usage and when not to use, the conversation rules (Steps 2 to 5, the rules about attack, defend, rounds), the stop conditions, and Step 0's decision outline; then pointers. Reference files read on entering a mode: `references/revise-record.md` (Steps 6-7, the record), `references/carve.md`, `references/create.md`, `references/needs-register.md`, `references/step0-documents.md`. Each pointer sits at the step that needs it and says what only that file holds (not a summary of it).
- [ ] The plan must say which text stays in `SKILL.md` by byte position: the conversation rules and stop conditions inside the first 20,000 bytes (the digest's cut at 20,000 characters; Claude Code's own cut is 5,000 tokens).
- [ ] Size test: `.agent/scripts/tests/test_skill_size.sh`, a committed budget file (one line per skill, bytes), fails when any `SKILL.md` exceeds its line or is missing from the file, and fails when a budget is raised in the diff against main only if cheap to do; otherwise state that raising is caught in review. Measure bytes of `SKILL.md`; also report (not fail on) bytes of `references/`. Wire it into the pre-commit script-test set so it runs.
- [ ] Before-and-after check without a live session: (a) the pins move with their text and all pass; (b) a script compares the multiset of rule lines (every line with must/never/always/stop/ask, with a Why or untested mark) from the old `SKILL.md` and the new entry plus references, and reports any line lost or changed; (c) a cold read by a fresh agent given only the new entry file, asked the stop-condition questions the old file answers, with the answers compared. A live Carve use, recorded on issue 370, is the real test and should be named as the first trial use after the merge, not a merge gate.
- [ ] Record the baseline before editing: `design-discussion` bytes and line count, and the byte position of the first conversation rule (past 25,000 today), then the same numbers after.
- [ ] Pointer rule from the digest to write into the plan: no summaries left where text moved; a pointer that names what only the file holds; every pointed-to file exists (tested).
- [ ] Keep the carve a text move; any mechanism-to-script work (Step 0) goes to its own follow-up issue, opened by the host after the owner agrees.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 11:35 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review keeps the scope the owner's comment on the issue set; its actions are inputs to the plan and change no behaviour he asked for)
**After**: issue-actions
**Decision**: proceed

The owner's direction of 2026-12-17 is on the issue as a comment he approved word for word ("I'm worried this skill might grow too big. Should we research how others are using agents for software design help, or how to break up into smaller pieces?" and "yes, start the research and line up the split"); asked in a dialog whether to post it and start the split of design-discussion under this issue, he chose "Post and start (Recommended)". The Issue Review (`0bbfca0a8`) finds this first part well scoped: carve `design-discussion` only, as one pull request that says `Part of #258`, with the size test. Host decisions on its actions, for the owner's veto:

- No second correcting comment on the issue: the owner's comment already gives today's sizes, the order and the replaced `what-next`; the plan states the per-skill budget.
- The carve is a text move with no rule changed. Moving Step 0's lookup into a script is not part of it; that needs its own issue, which is the owner's to open.
- The plan settles: the entry file's order and byte positions, the reference files, the pointer rule, how the pins follow moved text, the size test and its budget file, and a before-and-after check that runs without a live design session.
- The three empty boxes in the review's Actions list are a formatting slip in that entry, not actions.

## Plan Authored
**Status**: complete
**When**: 2026-12-17 11:39 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-258/plan.md` at `a43142d04`

Part 1 only: carve design-discussion (63,225 bytes) into an entry file of about 22,700 bytes plus eight reference files (about 44,200 bytes), with Steps 2 to 6 and Step 0's stop conditions in the first 17,150 bytes, a lower-only size budget test, a line-presence carve check script, and a fresh-agent before-and-after run. Open: accept the entry's tail past the 5,000-token cut, or move Revise-only text to a ninth file; confirm the reordered step positions.
