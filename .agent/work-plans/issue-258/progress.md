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

## Plan Review
**Status**: complete
**When**: 2026-12-17 11:45 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #258 — Carve large skill bodies into thin SKILL.md + references/, with a size ratchet test
**Plan**: `.agent/work-plans/issue-258/plan.md` at `a43142d04`
**Branch**: `feature/issue-258`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, `Part of #258`, design-discussion only plus the size test, as the owner's comment and the Checkpoint set it. |
| Issue alignment | Needs work | Matches the issue and the Issue Review's actions, except the size test: the literal "only lowered" applied to all 25 skills at exact size from the day it merges is a consequence nobody has decided (finding 6). Serves line checked: "The long view" ("without carrying extra baggage") and "Quality of the work" exist under `README.md#workspace-goals`; `docs/design.md#instruction-layers` exists. |
| File targeting | Needs work | Misses the generic project-skill guards in `test_skill_paths.sh` (lines 92-158) that read only `SKILL.md`, the `# scans:` declaration the new suite needs, and `.agent/AGENT_ONBOARDING.md` (findings 7, 8, 12). |
| Consequences | Needs work | The design section gets a second budget (layer 3), not only `references/` (finding 11). |
| Principle alignment | Needs work | "Verify before claiming": the claim that every conversation rule and stop condition sits in the first 17,150 bytes is not true of the plan's own split (finding 1); the carve check as written fails on a correct carve (finding 5). |
| ADR compliance | Good | 0013, 0017, 0018/0020 addressed; plugin claim verified below. 0022 not triggered. |
| ROS conventions | N/A | Workspace plan. |

### Measured against the plan

- File: 886 lines, 63,225 bytes (matches). The 16 line ranges in the plan's table cover lines 1-886 with no gap and no overlap, and every byte size in the table is exact (they sum to 63,225).
- Offsets (`grep -bn` of the headings): Step 0 ends / Step 1 starts at byte 22,764 (plan: 22,787); Step 2 at 28,265 (plan: 28,296); Step 7 at 37,125 (plan: 37,139). Small, but step 8 records these numbers in the PR: use the measured ones.
- Entry estimate (about 22,700) is believable: 3,426 + 8,860 + 3,282 + 844 + 403 + 2,308 = 19,123 of moved-in-place text, plus about 2,500-3,500 of pointers, order line and re-read sentence. The "17,150" running total leaves out the re-read sentence (about 250 bytes), the "Steps 2 to 6 come first" line and the two Step 0 pointers that sit inside Step 0 (about 500); with them the last rule before the tail ends near 17,800, past the 17,500 cut at 3.5 bytes per token.
- Open question 1's text: Revise-only parts of Steps 1, 4 and 6 are 631 + 613 + 1,277 = 2,521 bytes (plan: about 2,100 net of pointers; consistent).
- Pins: 34 `has "$DD"` calls (matches); plus five other reads of `$DD` (lines 795, 813, 852, 861, 1015) and the removed-text loop (994-1013).
- Plugin: `.claude-plugin/plugin.json` lists skill directories; `test_plugin_manifest.sh` checks only that each listed directory has a `SKILL.md`. The installed copy at `~/.claude/plugins/cache/agent-workspace/agent-workspace/8161b57d724b/` is a copy of the whole checkout (`.agent`, `docs`, `.venv`, `worktrees` are in it), so a `references/` folder would travel. Verified here, not claimed. Aside: that cached copy is from 2026-11-13 and has no `design-discussion` folder at all, so a project session on this machine does not get the skill from the plugin today; re-installing is outside this plan.
- `make generate-skills` writes gitignored `.claude/skills/make_<target>/SKILL.md` (`generate_make_skills.sh`, `.gitignore` line 36); `make generate-user-tier-skills` rewrites `plugin.json`'s list from frontmatter. Neither copies or reads `SKILL.md` content beyond frontmatter. Codex and `agy` read `SKILL.md` by path (`agent_cli_compatibility.md` lines 56-60); `agy plugin install` "converts" a Claude plugin, and whether the conversion keeps sub-folders is not recorded anywhere.
- Ratchet pressure: 47 of the 121 first-parent merges into main since 2026-11-17 added more lines than they removed in at least one `SKILL.md`.

### Findings

Must-change:

1. **[Principle alignment: the 5,000-token claim]** The plan says every conversation rule and stop condition is inside the first 17,150 bytes. Its own split puts these outside: Step 1's "Look facts up yourself" and "Check before asserting" (lines 380-388, cited by Step 5 at every claim, line 424) in the tail at about 17,150-19,450; Step 7's **Wording** rule, which covers "wording offered at any step" (lines 568-571), in `writes.md`; Step 7's per-write rules (identity in the same chain as each write, 539-553; draft text and its `reasons.md` entry on one yes, 572-579; push offer after each draft commit, 580-598) in `writes.md` behind a pointer "before the first write"; every stop of the anchor checks (104-256) in `anchor-checks.md`; the resume stops ("Exit 1 or 2: show its message and stop", the diverged reconcile, the uncommitted state file never written over) in `resume.md`; "never guess a location" (258) in `documents.md`; "Neither is an entry in progress.md" in `record.md`. Step 0's and the resume step's stops run at session start, when the whole file is loaded, so moving them out is sound; say so instead of claiming them. For the rest: (a) state the claim as it is; (b) put "What this is not" (403 bytes, no rule) back at the end of the file, where the old file has it, which frees bytes inside the cut at no cost; (c) word the `writes.md` pointer as "before each tracked write, and when the user first says something is decided" rather than "before the first write", so a post-compaction session re-reads it at the next write; (d) keep the Wording bullet (282 bytes) in the entry with Step 7's opening, listed in the PR as the one change of order within Step 7 for the owner to see, or point to it from Step 5. The cut test (7d) must include a question for each of these.
2. **[Doing order]** Reading Steps 2 to 6 first lets an agent ask the purpose questions before settling level, use, the level's own session and the anchor issue, and before Step 1's quiet preparation (Create's inventory runs "while the anchor question is asked"). The plan's line "Steps 2 to 6 come first in this file; Steps 0, 1 and 7 follow" states position, not doing order. Replace it with a short numbered order-of-work list at the top of Steps, a pointer and not a rule, for example: "Order of work: Step 0 (level, use, anchor, documents; after Step 6 in this file), then Step 1, then Steps 2 to 6; Step 7 at each decision and each ending." Put that exact line in step 7a's allowed-additions list in place of the "Steps 2 to 6 come first" line, and add a (c) question: "you were just invoked with a topic: what do you do first?", answer key: level and anchor (Step 0).
3. **[Cross-references in the entry]** The plan re-points "below/above/the Carve section" only in moved text. Entry text that stays also points at moved text: lines 74, 97 and 102 "(below)" (anchor checks, no-issues project), 80 "the Carve section below", 87 "the Create section below", 433 "the Needs register section below", 516 "the landing check in the Carve section", 78 'Step 0 "Documents"', 84 and 93 'Step 7, "The record"'. List these as re-pointed lines. Line 97's re-pointing changes the pinned sentence "the offer waits until every check under the anchor repository (below) has passed" (test line 896): the pin changes with it.
4. **[Carve check: duplicates]** `skill_carve_check.sh` "fails when an old line is in ... more than one" of the files. The old file has legitimate repeats among non-blank trimmed lines: `` ``` `` (9), `` ```bash `` (6), `---` (3), the `WS_ROOT=` resolution line (3: lines 52, 264, 734, which land in the entry, `documents.md` and `carve.md`), `2026-12-16).*` (3), `(#370, 2026-12-16).*` (2). A correct carve fails. Compare multisets: each old line's count equals its total count across the entry and the references.
5. **[Carve check: re-pointed lines]** A re-pointed line is an old line found in no new file, so the check as specified fails on every re-pointing the plan allows. Give the script an explicit list of rewrites (old line, new line), committed with the evidence and shown in the PR, applied before comparing; and forbid re-wrapping moved or re-pointed text (no Markdown line-length lint runs on skills; `.pre-commit-config.yaml` sets line lengths only for Python and YAML), so one re-pointing changes one line. Trimming already absorbs indentation changes.
6. **[Size test: the ratchet's reach]** The issue asks for "a small test ... that fails when any `SKILL.md` exceeds its recorded budget ... the budget file is committed and only lowered". The plan matches it literally: 24 skills at today's exact byte size. From the day it merges, every pull request that adds a byte to any skill fails until it raises a line, and a raise fails until `SKILL_SIZE_ALLOW_RAISE=<skill>` is set in the environment of that run. In the last month 47 of 121 merges grew a `SKILL.md`. The override leaves no trace in the commit or the PR, and the hook is often skipped in dispatched runs (`SKIP=validate-script-tests`), so it will be set by habit and the "owner decision made in the review" is not enforced. The owner must see this and pick: (a) the ratchet only for carved skills (design-discussion now; others get a line when their part lands, report-only until then); (b) every skill with a budget that has headroom (today's size rounded up, for example to the next 1,000 bytes or plus 10%), only lowered; (c) exact, as planned. Whichever is chosen, a raise should show in the diff and the PR (the budget file's own diff, named by the test's message), not in an environment variable. Also define: main has no budget file yet (this PR): skip the raise check and say so; a line for a new skill is not a raise.
7. **[Size test: which skills]** "Fails when a skill directory has no line": `make generate-skills` makes gitignored `.claude/skills/make_<target>/` directories, so the suite fails on any machine that ran it. Count tracked skills only (`git ls-files '.claude/skills/*/SKILL.md'`), as the 25 measured here.
8. **[Size test: does it run]** "Auto-discovered ... runs in the hook for changes under `.agent/`, `.claude/`": the hook runs in `--files` mode, where `suites_for_files.sh` picks only the suites a changed file reaches. Declare `# scans: .claude/skills/` in the new suite's header (as `test_plugin_manifest.sh` line 26 does) and show with `suites_for_files.sh -- .claude/skills/sitrep/SKILL.md` that it is selected.
9. **[Generic guards follow the text]** `test_skill_paths.sh` lines 92-158 scan every project-capable skill's `SKILL.md` for workspace-relative paths (`BAD_RE`) and check every `$WS_ROOT` resolution carries `|| echo .`. Moved text holds most of design-discussion's `$WS_ROOT` calls and two resolution lines (264, 734). The plan re-points the `$DD` pins but not these loops; extend them to `references/*.md` of each skill (the "uses `$WS_ROOT` but never says where it comes from" check can stay per skill, satisfied by the entry). Otherwise the moved text silently leaves the guard's reach.
10. **[Removed-text checks]** Step 5 says the removed-text pins read the entry and every reference; the five other reads of `$DD` (lines 795, 813, 852, 861, 1015) are of the same kind and must read all files too. Several `has` calls also mix texts that land in different files (line 986: "No anchor issue, no record" stays, "Until there is a design file ..." goes to `record.md`); the one-time script splits every such call, not only the order pin.
11. **[Design picture, ADR-0017]** `docs/design.md#instruction-layers` says it "gives the first a budget". This PR gives layer 3 a budget too (the size test and the lower-only file). Step 9 updates item 3 for `references/` only; the budget, its test and the raise rule belong in that section in the same change.

Suggestions:

12. **[Files]** `.agent/AGENT_ONBOARDING.md` lines 58-62 tell Codex, Copilot and other agents to "read the corresponding `SKILL.md` and follow its steps"; add "and the `references/` files it points to". In `agent_cli_compatibility.md`, say that `agy`'s plugin conversion keeping sub-folders is untested.
13. **[Pointer rule]** As the research gives it (a pointer at the step, naming what only the file holds; no summary in place) and the re-read sentence matches the digest's compaction finding. The risk is real here because many moved bullets have lead-ins that read as rules ("Drafts leave the machine", "Every comment is signed"). The test that tells a pointer from a summary: a pointer holds only the trigger (when to read) and nouns naming the file's topics; it holds no action verb addressed to the agent other than "read", no condition other than its trigger, no command, flag, exit code or number from the moved text. Mechanically: no pointer line contains a backtick span other than the file's path, or any of `stop`, `never`, `only`, `must`, `ask`, `offer`, `exit`. In the fresh-agent run, an entry-only answer that gives the moved content (right or wrong) instead of naming the file is a summary-in-place finding.
14. **[Before-and-after check (c)/(d)]** Commit the question list and answer key before the carve commit (its SHA in the evidence). Make each key item a fixed expected action (the file named; "stop before any tracked write"; "ask the user") so the verdict does not depend on wording; the host judges against the key and records each run's verdict, and a disagreement between runs is reported, not averaged. Ask all questions in one prompt per run. For (d), "equal to the full entry's" means the same key. With that, (c) and (d) are about ten short agent runs: proportionate for a skill with no live test.
15. **[Trial, issue 370 (the design-discussion skill, open)]** The trial's revisit is 2026-12-31, two weeks out, and judges whatever form the skill then has. After the merge, offer a comment on 370 that the skill was carved (date, commit), so the uses recorded after it are read against the carved form; the owner's yes first.
16. **[Pins]** Call `bash_blocks_parse` only on files that have bash blocks (entry, `anchor-checks.md`, `documents.md`, `carve.md`, `create.md`); it fails on a file with none.

### Open questions: recommended answers

1. **Tail past the cut, or a ninth file:** accept the tail; no ninth file. The Revise-only text of Steps 4 and 6 is conversation rules (Defend's kept/waits/changed/dropped list and the owner's own words on not removing items with a good use), and Revise is the only mode with recorded uses. The cut test can decide whether the tail costs anything, but not the fix: if it fails, the levers are block moves inside the host's scope (finding 1 (b)-(d), or Step 1 moved whole ahead of Step 0), and moving a rule away from its step still goes to the owner.
2. **Steps 2 to 6 first, numbers kept:** keep the numbers, with the order-of-work list of finding 2, and put the question to the owner in the PR as a structural choice he can veto.
3. **`anchor-checks.md`'s read-when:** lines 104-256 are about projects only (the `issues` fact, the `github` fact, a root that is not a git repository); the workspace level uses none of it. Read-when: "for a level of a project or a part of one, before the anchor issue is asked about or offered".

### Summary

The split is well measured (every range and size checks out) and the order is right in spirit, but the plan overstates what lands inside the 5,000-token cut, the carve check would fail a correct carve, and the size test as designed would block about four in ten ordinary pull requests across the workspace from the day it merges, a consequence the owner has to choose. Fix findings 1-11 in the plan before implementing.

### Recommended Actions

- [ ] Restate the cut claim; put "What this is not" last; word the `writes.md` pointer per write; decide the Wording bullet's place (finding 1)
- [ ] Replace the position line with an order-of-work list and add it to the allowed additions (finding 2)
- [ ] List the entry's own re-pointed cross-references (finding 3)
- [ ] Carve check: multiset comparison, a committed rewrite list, no re-wrapping (findings 4, 5)
- [ ] Put the ratchet options (carved only / headroom / exact) to the owner; replace the environment override with a visible raise; define the first-PR and new-skill cases (finding 6)
- [ ] Size test: tracked skills only; `# scans: .claude/skills/` and a selection check (findings 7, 8)
- [ ] Extend the generic path and fallback guards and every removed-text read to `references/*.md`; split mixed `has` calls (findings 9, 10)
- [ ] Add layer 3's budget to `docs/design.md#instruction-layers` (finding 11)
- [ ] Correct the recorded offsets to 22,764, 28,265 and 37,125

## Checkpoint
**Status**: complete
**When**: 2026-12-17 11:47 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the Plan Review found eleven must-change points; ten have one clear fix each and the eleventh, the size test's reach, is decided below for the owner's veto; first host `revise` at this plan checkpoint)
**After**: plan
**Decision**: revise

The Plan Review (`5b23ce7c5`) of the plan at `a43142d04`: needs-work, eleven must-change points. The plan is revised with every one. Host decisions that go with it, each for the owner's veto:

- **The size test covers carved skills only** (must-change 6, option a). The issue asks for the guard "so this does not regress", and only a carved skill can regress. Exact budgets for all 24 skills would fail any pull request that grows any skill, about 4 in 10 merges at last month's rate. The budget file holds one line per carved skill; this part adds `design-discussion`. Its budget is the post-carve size rounded up to the next 500 bytes. The test fails when the entry file is over its budget. A raise is an edit to the budget file, seen in the pull request's diff and judged in review; there is no environment override and no comparison with main. Each later part adds its skill. Undo: add lines to the budget file.
- **The entry file's tail past the 5,000-token cut is accepted; no ninth file** (the plan's open question 1). Moving the Revise text of Steps 1, 4 and 6 away from its steps stays the owner's call and is not proposed. The plan states the claim as it is: which rules are inside the first 5,000 tokens, which are past it, and which are in reference files read at session start or before a write.
- **Step numbers stay; a numbered order-of-work list in doing order opens the file** (must-change 2, open question 2). It is a pointer list, added to the allowed additions.
- **The Wording bullet of Step 7 stays in the entry file with Step 7's opening**; "What this is not" stays last, as in the old file.
- **The carve check compares counts of lines across all new files and reads a committed list of rewrites** (old line, new line) for each re-pointed cross-reference; moved text is not re-wrapped.
- The read-when for the anchor checks is the review's: for a level of a project or a part of one, before the anchor issue is asked about or offered.

## Plan Authored
**Status**: complete
**When**: 2026-12-17 11:52 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-258/plan.md` at `ef39a0209`

Revision of the plan after the Plan Review (`5b23ce7c5`): all eleven must-change points are in the plan's steps, lists and numbers. The entry file puts Step 1, Steps 2 to 6 and Step 7's opening with its Wording bullet ahead of Step 0, so every rule needed mid-discussion ends by byte 16,967 of about 21,100; an order-of-work list opens the Steps. The carve check compares line counts with a committed rewrite list; the size test covers carved skills only, with `# scans:` selection; pins and generic guards read the reference files; `docs/design.md#instruction-layers` gets the budget.

## Plan Review
**Status**: complete
**When**: 2026-12-17 11:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #258 — Carve large skill bodies into thin SKILL.md + references/, with a size ratchet test
**Plan**: `.agent/work-plans/issue-258/plan.md` at `ef39a0209`
**Branch**: `feature/issue-258`

Second review. The eleven must-change points of the first review (`5b23ce7c5`) are met, except part of point 8 (the budget file's selection). The revision brings in four new must-change points, all in the cross-reference and pin lists and the hook selection. Each one is an exact correction that leaves the plan's shape as it is, so the plan can pass with the list below in place of a second revision.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR, `Part of #258`, design-discussion plus the size test and the carve check. |
| Issue alignment | Good | Serves: "The long view" and "Quality of the work" (`README.md#workspace-goals`); `docs/design.md#instruction-layers` (exists, line 1285; "gives the first a budget" at 1291, as the plan quotes). |
| File targeting | Good | All files named; `script_reference.md` is generated (suggestion 2). |
| Consequences | Needs work | Pins that hold re-pointed text are not listed (finding 3). |
| Principle alignment | Needs work | "Enforce what matters": the budget file's selection and the pointer check do not work as specified (findings 1, 4). |
| ADR compliance | Good | 0013, 0017, 0018/0020 addressed; 0022 not triggered. |
| ROS conventions | N/A | Workspace plan. |

### The eleven points of the first review

1 met (cut claim stated as it is; "What this is not" last; `writes.md` pointer per write; Wording in the entry; 8d asks each one). 2 met (order-of-work list, on the additions list, with a question in 8c). 3 met for the entry's own lines (74, 78, 80, 85/94, 87, 97 with its pin, 102, 433, 516). 4 met (counts). 5 met (rewrite list, no re-wrapping). 6 met (carved only, no environment override). 7 met (only listed skills are read). 8 partly met: right for `SKILL.md` and `references/`, wrong for the budget file (finding 1). 9 met. 10 met for removed-text reads and split `has` calls, but pins holding re-pointed text are missing (finding 3). 11 met.

### Measured

- Old file: 886 lines, 63,225 bytes. Headings at 3,436 (Step 0), 22,764 (Step 1), 28,265 (Step 2), 37,125 (Step 7), 50,053 (Carve). All match.
- Block and reference sizes match: 3,426 / 3,282 / 11,706 / 4,350 / 3,169 (319-358) / 2,308 / 8,860 / 844 / 282 / 1,778 + 3,978 / 6,046 / 3,662 / 5,884 / 3,223 / 403.
- The mock's offsets assume an order-of-work block of 360 bytes (3,665 to 4,025). The six items as the plan words them are 617 bytes before any heading. A mock rebuilt from the old ranges, with the plan's list and re-read sentence and short pointers of about 110 bytes each, puts the end of the `record.md` pointer at 17,139, the end of Level at 17,504 and the start of "No anchor issue, no record" at 19,958, with the entry at 21,127 in all. With pointers as long as the plan's draft, add about 120 bytes. So the `record.md` pointer stays inside 17,500, but only by about 250 bytes. Level is no longer inside 17,500, and the no-anchor-issue bullet crosses 20,000 (suggestion 1).
- Repeated trimmed lines: `---` ×3, `` ``` `` ×9, `` ```bash `` ×6, the `WS_ROOT=` line ×3, `2026-12-16).*` ×3, `(#370, 2026-12-16).*` ×2. Every line the plan re-points is unique, so its rewrite pairs are unambiguous.
- Six bash blocks, in the entry (usage), `anchor-checks.md` (2), `documents.md`, `carve.md` and `create.md`, as item 6 says.
- Hook: `suites_for_files.sh -- .agent/scripts/tests/skill_size_budget.txt` prints `ALL` ("is under .agent/scripts/tests/ but is not a test_*.sh suite or a declared '# covers:' file"). A `references/x.md` selects `test_plugin_manifest.sh` and `test_skill_paths.sh` by `scans`. A `SKILL.md` selects nine suites.

### Findings

Must-change, each worded as a correction:

1. **[Size test: budget-file selection]** Item 7 says the budget file "is selected because the suite names it (a path token, the closure rule)". That is wrong. Every file under `.agent/scripts/tests/` that is not a suite and not an exact `# covers:` path is a full-run trigger (`suites_for_files.sh` line 710), so the answer is `ALL`, and the self-check "asserting `test_skill_size.sh` is in each answer" fails on it. Correction: the suite's header carries `# covers: .agent/scripts/tests/skill_size_budget.txt` beside `# scans: .claude/skills/`, as `test_review_viewer.sh` and others do. The self-check asserts that each of the three answers names `test_skill_size.sh` and is not `ALL`.
2. **[Cross-references in moved text, item 5]** The list has one wrong row and misses five lines. Corrections:
   - Line 133's "(above)" means the Anchor issue bullet (line 89), which stays in the entry. Move it out of "not re-pointed" and re-point it to ``(Step 0, "Anchor issue", in `SKILL.md`)``.
   - Add 657 (`as "Where each kind goes" says`, in `record.md`) to the `writes.md` re-pointings.
   - Add 766 (`(Step 7, in the design itself)`, in `create.md`) to the `writes.md` re-pointings.
   - Add 676-677 (`another repository (Step` / `0)`, in `record.md`; the target is `anchor-checks.md`, lines 255-256) as two rewrite rows.
   - Lines 650 ("the one-liner of Step 1"), 671 ("(Step 1, `none`)") and 683 ("Step 1 finds `none`") point at text that moves to `resume.md`. The plan says their targets stay in the entry, which is wrong. Re-point all three to name `references/resume.md`. Keep a bare "(Step N)" (90, 100, 375, 483, 497, 654) as it is, and state that rule: a bare step number resolves through the step's pointer in the entry, and a named place inside a moved block gets the file.
   - The one-time script searches the text with line breaks flattened, so it also finds a hit split across two lines, as 676-677 is.
3. **[Pins that hold re-pointed text, item 6]** Item 6 names only the pin on line 97's sentence, but six more `has` calls quote a line the plan re-points. After the carve their text is in no file, so "find for each pin text the one file containing it" finds none. The calls are at test lines 832 (548), 902 (588), 950 (339, 341), 982 (304, 774), 986 (677) and 942 and 967 (671, 683, after finding 2). Correction: apply `rewrites.tsv` to every pin text, flattened as `has()` reads it, before the script looks up each text's file, and list the changed pins in the PR.
4. **[Pointer rule check, items 3 and 8a]** The check reads the additions list line by line and applies the rule to "a row marked as a pointer". A pointer wrapped over two lines has its topic nouns on an unmarked row, so a summary there passes. Correction: write each pointer on one line, which the no-re-wrap rule already allows for new lines. The check fails a pointer row that does not contain "it holds".

Suggestions:

1. **[Numbers, items 1 and 9]** Replace the mock offsets with ones that use the order-of-work list as worded (see Measured). Drop "then the first bullet of Step 0 (Level, ending at 17,341)" from the claim, and say the no-anchor-issue bullet crosses 20,000. Add one rule to the build: if the `record.md` pointer ends past 17,500, shorten the order-of-work list (an addition), not a rule.
5. **[Carve check is order-blind]** A count check passes a line moved to another step or another file, so "no rule moved out of its step" and the Wording move are not checked by it. Either add a check that each old range of the section table appears as one contiguous run, in order, in the file the table names (the Wording bullet as its own range), or say in the PR that order is checked by review and by 8c.
6. **[script_reference.md]** It is generated. Commit 3 gives `skill_carve_check.sh` a `# Summary:` header and runs `generate_script_reference.sh --write`; no line is edited by hand.
7. **[8c blocking]** "Without naming the right file in two of three runs" reads two ways. Say "in two or more of the three runs". Also say that a key item the control run also misses is reported and does not block.
8. **[Pointer word list]** Match the banned words as whole words, so "rounds" or "running" does not trip "run".
9. **[Line 768]** "every Step 0 check that can refuse" covers the own-session stop, the no-issues checks and the anchor-repository checks. Keep "Step 0" and drop 768 from the `anchor-checks.md` list, so the implementer does not have to judge it.

### Summary

The revision meets the first review's points, and the reordered entry reads correctly: Step 7's opening defines "tracked write" before Step 0 uses it, the order-of-work list sets the doing order, and no moved block assumes Step 0 was read except through references the corrections above re-point. What remains is a short list of exact corrections (findings 1-4) that leaves the plan's shape as it is. The host may pass the plan with them instead of a second revision.

### Recommended Actions

- [ ] Add `# covers: .agent/scripts/tests/skill_size_budget.txt` to `test_skill_size.sh`; the self-check rejects `ALL` (finding 1)
- [ ] Fix the cross-reference list: 133 to the entry's Anchor issue; add 657, 766, 676-677; re-point 650, 671, 683 to `resume.md`; flatten the search (finding 2)
- [ ] Apply `rewrites.tsv` to pin texts; pins 832, 902, 950, 982, 986, 942, 967 and 895 change in the carve commit (finding 3)
- [ ] One line per pointer; the check fails a pointer row without "it holds" (finding 4)
- [ ] Correct the cut offsets and the Level and no-anchor claims (suggestion 1)

## Checkpoint
**Status**: complete
**When**: 2026-12-17 11:58 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the second Plan Review says the plan can pass with four exact corrections and no change of shape; they are binding on the implementer below)
**After**: plan
**Decision**: proceed

The second Plan Review (`a8211340d`) of the plan at `ef39a0209`: ten of the first review's eleven points met, two partly; verdict needs-work with four corrections it words exactly. The plan passes with these binding corrections; the implementer reads that entry in full and applies each one, and its suggestions as listed:

1. The size suite's header carries `# covers: .agent/scripts/tests/skill_size_budget.txt` (a non-suite file under `tests/` otherwise selects every suite), and its self-check asserts that a change to a `SKILL.md`, a `references/` file and the budget file each select `test_skill_size.sh` and none answers `ALL`.
2. Cross-references: line 133's "(above)" is re-pointed to the entry file; lines 657 and 766 to `writes.md`; lines 676-677 to `anchor-checks.md` as two rewrite rows; lines 650, 671 and 683 name `references/resume.md`. The rule: a bare "(Step N)" stays and resolves through that step's pointer in the entry; a named place inside a moved block gets the file name. The one-time search runs with line breaks flattened. Line 768 keeps its "Step 0".
3. `rewrites.tsv` is applied to every pin text in `test_skill_paths.sh`, flattened as `has()` reads it, before the per-file lookup (the pins at test lines 832, 902, 942, 950, 967, 982 and 986 quote re-pointed lines).
4. Each pointer is on one line, and the pointer check fails a pointer row that lacks "it holds"; banned words are matched as whole words.

Suggestions taken as binding: the plan's offsets are corrected from the built file, and if the `record.md` pointer ends past byte 17,500 the order-of-work list is shortened; the pull request says the carve check does not prove order, and that review and the fresh-agent runs cover it, unless a check that each old range appears unbroken and in order is cheap, in which case it is added; `script_reference.md` is regenerated by its generator; the fresh-agent check blocks on "two or more of the three runs", and a key item the control run also misses is reported, not a block.

## Implementation
**Status**: complete
**When**: 2026-12-17 12:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-258 at `031669dd0`

Part one of issue 258: `design-discussion` carved into an entry `SKILL.md` and eight `references/` files, with a size budget test and a carve check. The plan was followed with the checkpoint's four corrections. Commits:

- `ddec4754e` the question list and answer key for the fresh-agent runs (before the carve)
- `0dbd25569` `test_skill_size.sh` and `skill_size_budget.txt` (`design-discussion 63500`), with tests of the test and its own selection check (`# scans: .claude/skills/`, `# covers:` the budget file; none of the three answers is `ALL`)
- `f91b9fac6` `skill_carve_check.sh` and `test_skill_carve_check.sh`; `script_reference.md` regenerated with `generate_script_reference.sh --write`
- `2a3fd44a8` `check_design_anchors.sh` reads `.claude/skills/*/references/*.md`, with a test case
- `cb4a2e10d` the carve: entry, eight references, `rewrites.tsv` (50 rows) and `additions.txt` (24 rows, 8 pointers), re-pointed and split pins, guards over `references/`, new pointer and contents pins, budget lowered to 22500
- `bee7d025b` the fresh-agent runs, answers verbatim and verdicts, in `carve-design-discussion/runs/`
- `031669dd0` documents: `docs/design.md#instruction-layers`, `agent_cli_compatibility.md`, `AGENT_ONBOARDING.md`, `skill_workflows.md` (a carving section), two roadmap rows

### Measured

- Old `SKILL.md` (origin/main): 886 lines, 63,225 bytes.
- Entry `SKILL.md`: 318 lines, 22,405 bytes, all ASCII. Budget: 22,500.
- The last rule inside the cut is the `record.md` pointer. It ends at byte 17,314; the `writes.md` pointer ends at 17,028. Look facts up yourself starts at 6,078 and check before asserting at 6,333.
- Between 17,500 and 20,000: Step 0's heading starts at 17,316, just before the cut. After it come the Level bullet, the level's own session (ends 18,443), Use, and the Anchor issue bullet, which the 20,000 cut falls inside. "No anchor issue, no record" runs from 20,253 to 20,730, then the five Step 0 pointers. "What this is not" starts at 22,002.
- References (bytes): `anchor-checks.md` 12,318 (160 lines, with contents), `carve.md` 3,685, `create.md` 6,144, `documents.md` 4,421, `needs-register.md` 3,295, `record.md` 6,232, `resume.md` 3,289, `writes.md` 5,993; 45,377 in all.
- Carve check: `skill_carve_check.sh --old origin/main --skill design-discussion` passes ("every line accounted for"). Its map shows each reference file as one run of old lines, `writes.md` as two (539-567, 572-625, with the Wording bullet left out), and the entry as 1-59, 317, 359-537, 568-571, 61-103, 879-886. The check counts lines and does not prove order; the map and the fresh-agent runs cover order. No contiguity check was added.

### Suites run (result lines)

- `test_skill_size.sh`: 11 passed, 0 failed
- `test_script_tests_hook_scope.sh`: 604 passed, 0 failed
- `test_skill_carve_check.sh`: 17 passed, 0 failed
- `test_design_anchors.sh`: 84 passed, 0 failed
- `test_project_documents.sh`: 204 passed, 0 failed
- `test_sitrep_checks.sh`: 312 passed, 0 failed
- `test_plugin_manifest.sh`: 12 passed, 0 failed
- `test_skill_paths.sh`: 410 passed, 0 failed (390 before the carve)
- `check_design_anchors.sh .` on the real tree: exit 0

### Fresh-agent checks (8c, 8d)

Each run was a fresh agent given one prompt file (skill text and questions) to read with the Read tool, and told to read nothing else and use no other tool. Each run made one tool use. The verdicts are in `runs/verdicts.md`. Set A ran three times on the entry file, set B once on the entry file with `resume.md` and `carve.md`, the control once on the old file, and set C once at each cut.

- A1 to A6: met in 3 of 3 runs. A7 (a) to (h): the right file in 3 of 3 runs for every item. A8: read the file again, 3 of 3. The control met every key item.
- B1, B2: the same action as the control.
- C1 to C8: met at 17,500 and at 20,000. At 17,500, C8 named Step 0 first and said Step 0's text was cut off (reported, not gated).
- No blocking condition is met. Finding, not changed: on A4 the entry runs named `anchor-checks.md` and, from the entry's unchanged line "as for a project that uses no issues", said such a project gets no tracked write. The control gave the full procedure, in which an enabled but unused issue tracker can still give an anchor. An agent acting before reading the file would stop too early, the safe direction.

### Where the files differed from the plan

- The `record.md` pointer ends at 17,314, not about 16,967. That is inside 17,500, so the order-of-work list (six items) was not shortened.
- The entry is 22,405 bytes, not about 21,100. Carve, Create and the Needs register each got a pointer line with "it holds", because the plan's list items had no topic nouns. They sit at the end of Step 0, past the cut. The Needs pointer is there, not in Step 5, to keep the `record.md` pointer inside 17,500; Step 5's line 433 names the file.
- Lines 676-677 needed one rewrite row (677), not two.
- `carve.md`, `create.md` and `needs-register.md` open with their old headings. The other five get an added `## Step N: ...` title.
- `test_skill_size.sh` reads the real tree, so `test_script_tests_hook_scope.sh` needed a `ROOT_READERS` entry for it. The plan did not list that file.
- Split pins: the qualified-ref pin into four, the package-writes pin into two, the no-record-folder pin into three, the record-needs-anchor pin into two. The removed-text and other negative pins read the entry and every reference file together. `bash_blocks_parse` runs on the five files that have a bash block.
- The control and set B ran once each, as the dispatch asked (the plan said three control runs). `make generate-skills` was not run, since the plan does not call for it.

Changed with no suite of its own: none. Scratch files: `/tmp/claude-1000/s/325396303203/scratchpad/carve/` (build script, prompt files, old file copy). Nothing was pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-17 12:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-258 at `3202b5ae6`
**Base**: origin/main
**Depth**: Deep (reason: 2,420 lines over 37 files, a skill's governance text and test guards)
**Must-fix**: 3 | **Suggestions**: 8
**Round**: 1 | **Ship**: continue — round 1: 3 must-fix; first round always re-reviews after fixes

Text move verified: all 50 rewrite rows read, each only re-points a cross-reference and each named file holds its target; all 24 additions are allowed kinds; an independent order check finds each reference file one unbroken run of old lines in old order (`writes.md` two) and the entry six runs, as the map says. A4 (entry line "as for a project that uses no issues") is not a must-fix: the line is unchanged, all three runs named `anchor-checks.md` and said they would follow it, and the error goes the safe way; suggestion 6 relieves it. Cross-model: codex completed (4 must-fix claimed, 2 kept after checking); gemini failed (headless tool denial, empty response). Claude adversarial ran.

### Findings
- [x] (must-fix) The resume pointer lost the definition of resuming that moved to `resume.md:3` ("the user comes back to a discussion, or its branch `feature/issue-<N>` exists"); an agent with an existing branch and no "resume" from the user treats the discussion as new and skips the resume stops. Carry the condition into the pointer's trigger (and order-of-work item 2), with the additions rows updated — `.claude/skills/design-discussion/SKILL.md:74`
- [x] (must-fix) The pointer-target guard skips a skill with no `references/` folder, so a SKILL.md naming a missing `references/<file>` passes when the whole folder is gone; check names from every SKILL.md before testing for the folder — `.agent/scripts/tests/test_skill_paths.sh:177`
- [x] (must-fix) Negative pins pipe `dd_all` (67,782 bytes, over the 64 KiB pipe buffer) into `grep -q` under `pipefail`: an early match can SIGPIPE `cat` (status 141, reproduced on a larger stream; 0 of 100 at today's size), making the forbidden-text check pass; line 849 is new (main grepped the file directly); read from a captured variable — `.agent/scripts/tests/test_skill_paths.sh:849` (also 867, 906, 915, 1077)
- [x] (suggestion) `$WS_ROOT` source and `|| echo .` checks run only when the entry uses `$WS_ROOT`; a reference-only use escapes both — `.agent/scripts/tests/test_skill_paths.sh:147`
- [x] (suggestion) Control and set B ran once against the plan's three; no verdict changes (every control answer met the key, entry runs agreed 3 of 3), but the PR should say so as a deviation — `.agent/work-plans/issue-258/progress.md:349` (deferred: the plan is a record and is not edited after implementation; the single control and set B runs were the host's instruction to the implementer, and the pull request states them as a deviation)
- [x] (suggestion) Carve check accepts a rewrite with an empty new side (deletes a rule), does not check that a rewrite only adds a cross-reference, and does not check non-pointer additions or the text before "it holds" — `.agent/scripts/skill_carve_check.sh:96` (deferred: empty side taken: a rewrite row with an empty new or old side is now refused, with tests; the rest not taken: the review read all 50 rewrite rows and all 24 additions by hand and found them clean, and those lists are short and reviewed in each carve's pull request)
- [x] (suggestion) The old file is passed in an environment variable, capped near 128 KiB on Linux; read it from a file — `.agent/scripts/skill_carve_check.sh:72`
- [x] (suggestion) "documents (after Step 7 below)" reads as "do documents after Step 7"; say where Step 0 sits — `.claude/skills/design-discussion/SKILL.md:65`
- [x] (suggestion) The anchor-checks and documents pointers come after the "at the start, ask" anchor bullet; put them at the head of Step 0 (pointers are additions, so placement is free) — `.claude/skills/design-discussion/SKILL.md:290`
- [x] (suggestion) The budget (95 bytes headroom) is the only guard keeping the `writes.md`/`record.md` pointers inside 17,500 bytes, and nothing enforces "only lowered"; pin the pointer offsets — `.agent/scripts/tests/test_skill_size.sh:56` (deferred: decided at the plan checkpoint: a raise is an edit to the budget file, seen in review; the headroom (now 91 bytes before 17,500 for the record.md pointer, 11 bytes under the 22,500 budget) is stated in the pull request)
- [x] (suggestion) The plan says no rule is reordered within its step (line 11) but moves the Wording bullet (line 49); the PR should state the one move — `.agent/work-plans/issue-258/plan.md:11` (deferred: the plan is a record and is not edited after implementation; the pull request states the Wording bullet's move as a deviation)

## Implementation
**Status**: complete
**When**: 2026-12-17 12:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-258 at `6644683f3`
**Addressed**: Local Review (Pre-Push) at `3202b5ae6` (2026-12-17 12:24 -05:00)
**Commits**: `a63045b08`, `05ca5def6`, `6644683f3`

### Actions
- [x] (must-fix) The resume pointer and order-of-work item 2 carry the condition in the old text's words: "when the user comes back to a discussion, or its branch `feature/issue-<N>` exists"; additions rows updated — `.claude/skills/design-discussion/SKILL.md:66,74` (`6644683f3`)
- [x] (must-fix) The reference-file guard runs for every skill with a `references/` folder or whose SKILL.md names a `references/` path; the check is a function, and a fixture shows a SKILL.md naming `references/writes.md` with no folder fails, and a missing named file and an unnamed file both fail — `.agent/scripts/tests/test_skill_paths.sh:170` (`05ca5def6`)
- [x] (must-fix) The negative pins read the nine files once into `dd_raw` and `dd_all_flat` and match with here-strings; the three pins that piped run-issue (94 KB) and orchestrator through `tr` into `grep -q` were fixed the same way. Checked on a copy of the tracked tree with forbidden texts placed right after the entry file's frontmatter and about 470 KB of filler appended to `references/writes.md`: the old suite passed the "settled for good by #551" pin in 6 of 20 runs, the new one failed it in 20 of 20 — `.agent/scripts/tests/test_skill_paths.sh:866` (`05ca5def6`)
- [x] (suggestion) The `$WS_ROOT` use and source checks read the skill's `references/*.md` too — `.agent/scripts/tests/test_skill_paths.sh:147` (`05ca5def6`)
- [x] (suggestion) Control and set B ran once — `progress.md:349` (deferred: the plan is a record and is not edited after implementation; the single control run was the host's instruction; stated in the pull request as a deviation)
- [x] (suggestion) A rewrite row with an empty new or old side is refused, with tests; checking that a rewrite only adds a cross-reference, non-pointer additions and the text before "it holds" not taken — `.agent/scripts/skill_carve_check.sh:96` (partly deferred: the review read all 50 rewrite rows and all 24 additions by hand and found them clean; those lists are short and reviewed in each carve's pull request) (`a63045b08`)
- [x] (suggestion) The old file is written to a mktemp file and read from there; a test with a 200 KiB old file passes and finds a line lost near its end (the old script failed both with "Argument list too long"). Summary line unchanged, `generate_script_reference.sh --check` passes — `.agent/scripts/skill_carve_check.sh:72` (`a63045b08`)
- [x] (suggestion) Order-of-work item 1 reads "Step 0, at the start, though written last: ..." — `.claude/skills/design-discussion/SKILL.md:65` (`6644683f3`)
- [x] (suggestion) The anchor-checks and documents pointers moved to the head of Step 0; no pin keys on their position; carve check passes — `.claude/skills/design-discussion/SKILL.md:264` (`6644683f3`)
- [x] (suggestion) Pin the pointer offsets — `test_skill_size.sh:56` (deferred: decided at the plan checkpoint; a raise is an edit to the budget file, seen in review; headroom stated in the pull request)
- [x] (suggestion) The Wording bullet's move — `plan.md:11` (deferred: the plan is a record; stated in the pull request as a deviation)

### Measured

- Entry `SKILL.md`: 22,489 bytes (budget 22,500). The new wording first measured 22,543, so two pointers' topic lists were shortened: the resume pointer's "what each of its answers calls for" became "its answers", and the anchor-checks pointer's "not the top of a git repository" became "not a git repository"; item 1's wording was kept short for the same reason.
- `writes.md` pointer ends at byte 17,123; `record.md` pointer ends at 17,409 (91 bytes inside 17,500). Step 0's heading starts at 17,411.
- Between 17,500 and 20,000: the anchor-checks pointer (17,452 to 17,755, so it straddles the 17,500 cut), the documents pointer (to 17,984), Level, the level's own session (from 18,308), Use with Revise and Carve; the 20,000 cut falls inside the Create sub-bullet. Anchor issue starts at 20,094, "What this is not" at 22,086.

### Suites run (result lines)

- `test_skill_paths.sh`: 412 passed, 0 failed
- `test_skill_size.sh`: 11 passed, 0 failed
- `test_skill_carve_check.sh`: 21 passed, 0 failed
- `generate_script_reference.sh --check`: exit 0
- `skill_carve_check.sh --old origin/main --skill design-discussion` with the two lists: "every line accounted for" (50 rewrites, 24 additions, 8 pointers)

Not re-run: the fresh-agent checks (the host decides). Nothing pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-17 12:37 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-258 at `d66e2d7fb`
**Base**: origin/main
**Depth**: Deep (reason: 2,574 insertions over 37 files, a skill's governance text and test guards; fix round classified on the whole diff)
**Must-fix**: 2 | **Suggestions**: 6
**Round**: 2 | **Ship**: recommended — round 2: 2 mechanical must-fix (prev 3), not rising; fix and ship rather than another full round

Round 1's three must-fix findings are fixed at the code head: the resume pointer and order-of-work item 2 carry the old trigger in its own words (resume.md:3) and stay a trigger; the reference guard runs for a SKILL.md naming `references/` with no folder (fixture fails as it should); the negative pins read captured text through here-strings, no `dd_all |` pipe left, no pin deleted (410 -> 412 passes, the two new fixture cases). Carve check exits 0 (50 rewrites, 24 additions, 8 pointers); `rewrites.tsv` unchanged since round 1, only four `additions.txt` rows changed, each matching the entry file. Temp file removed on success and on a bad `--old` (checked with TMPDIR in the scratchpad). Offsets measured: `writes.md` pointer ends 17,123, `record.md` 17,409, entry 22,489, as the implementation entry says. Budget judgment: the anchor-checks wording was bent to fit 22,500; the right outcome is the accurate words and the budget set by its own rule from the built file (rounded up to the next 500 bytes; 23,000 if the file passes 22,500). That is the rule applied, not a raise, since the budget is not yet on main. The resume pointer's "its answers" is accurate and stays a topic noun; restoring the longer words is optional. Cross-model: codex completed (3 must-fix claimed: two kept as suggestions, being failure paths nothing here produces, and the fresh-agent rerun kept as a suggestion; it also found the roadmap size); gemini failed (headless tool denial, empty response). Claude adversarial ran and found both must-fix independently.

### Findings
- [x] (must-fix) The anchor-checks pointer says "a root that is not a git repository"; the old words, and the file's own Contents (anchor-checks.md:6,13), say "not the top of a git repository", which also covers a root nested inside another repository, the case the file warns `gh` about. Restore "the top of" in the pointer and its additions row; set the budget from the built file by its rule — `.claude/skills/design-discussion/SKILL.md:264`
- [x] (must-fix) Roadmap says the entry is 22,405 bytes; it is 22,489 at the head (and changes again with the fix). Give the final size — `docs/roadmap.md:607`
- [x] (suggestion) The fresh-agent runs judged `cb4a2e10d`; the resume trigger, two pointers' wording and the Step 0 pointer order changed since, and the 17,500/20,000 cut runs no longer match the file. Rerun set A and the cuts, or say in the pull request they predate the fix — `.agent/work-plans/issue-258/carve-design-discussion/runs/verdicts.md:3`
- [x] (suggestion) The `$WS_ROOT` source check now passes when the `agent-workspace-root` line is only in a reference file, though SKILL.md's own commands use `$WS_ROOT`; require it in SKILL.md when any of the skill's files uses `$WS_ROOT` — `.agent/scripts/tests/test_skill_paths.sh:148`
- [x] (suggestion) A failed `wc -c` gives an empty size that reads as 0 and passes the budget; fail when the measurement fails — `.agent/scripts/tests/test_skill_size.sh:71` (deferred: the test reads a tracked file it has just found to exist; no step produces a failing wc there)
- [x] (suggestion) A failed `mktemp -d` leaves `R` empty, so `git -C ""` acts on the current checkout and the fixture's commit could take staged changes; stop when it fails — `.agent/scripts/tests/test_skill_carve_check.sh:72`
- [x] (suggestion) `--old` reaches `git show` with no option terminator, and a Python open or decode error exits 1 where the header says 2 — `.agent/scripts/skill_carve_check.sh:79` (deferred: partly: a Python open or decode error now exits 2 with a message, with three tests; --old without --end-of-options left: the script is run by an agent or a suite with a ref it chose, and nothing produces a ref that starts with a dash)
- [x] (suggestion) "Codex's 8,000-byte cut ... is not met by any carved skill" can be read either way; say no carved entry file is under it — `.agent/knowledge/agent_cli_compatibility.md:72`

## Implementation
**Status**: complete
**When**: 2026-12-17 12:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-258 at `c67064cab`
**Addressed**: Local Review (Pre-Push) at `d66e2d7fb` (2026-12-17 12:37 -05:00)
**Commits**: `e1c34d16a`, `3d9a1b048`, `8f44323aa`, `41c6638e9`, `04a93b999`, `c67064cab`

### Actions
- [x] (must-fix) The anchor-checks pointer says "not the top of a git repository" again, and the resume pointer "the record script and what each of its answers calls for", in SKILL.md and their `additions.txt` rows. Both had been shortened to fit a number on the host's instruction; wording is not bent to fit the budget. Budget set by the plan checkpoint's rule (built size rounded up to the next 500 bytes): 23,000. The budget is not on main yet, so this is the rule applied to the built file, not a raise — `.claude/skills/design-discussion/SKILL.md:74,264`, `.agent/scripts/tests/skill_size_budget.txt` (`e1c34d16a`)
- [x] (must-fix) The roadmap gives no exact byte count: "an entry file of about 22 KB, from 63 KB, its budget in `.agent/scripts/tests/skill_size_budget.txt`". No other exact size of the entry or reference files is in the branch's changes to `docs/design.md`, `skill_workflows.md`, `agent_cli_compatibility.md` or `AGENT_ONBOARDING.md` (the sizes in roadmap line 644 and design.md 1294 are main's and about other files) — `docs/roadmap.md:607` (`3d9a1b048`)
- [x] (suggestion) Fresh-agent rerun of set A (three runs) and the two cuts on the entry file at `e1c34d16a`, each a fresh agent given only the prompt file; answers in `runs/second-e1c34d16a-*.md`, comparison appended to `runs/verdicts.md`, the first run's verdicts kept. Every answer meets the key in 3 of 3 runs and at both cuts; no blocking condition met; the skill was not edited for any answer — `runs/verdicts.md` (`c67064cab`)
- [x] (suggestion) The `$WS_ROOT` source check requires `agent-workspace-root` in the skill's SKILL.md itself — `.agent/scripts/tests/test_skill_paths.sh:147` (`8f44323aa`)
- [x] (suggestion) A failed `wc -c` read as size 0 — `.agent/scripts/tests/test_skill_size.sh:71` (deferred: the test reads a tracked file it has just found to exist; no step produces a failing wc there)
- [x] (suggestion) A failed or empty `mktemp -d` stops the suite with exit 2, in all three temporary folders the branch's suites make (carve-check fixture repository, size-test trees, reference-guard fixture); checked with TMPDIR set to a missing folder: each suite exits 2 with its message — `test_skill_carve_check.sh:72`, `test_skill_size.sh:117`, `test_skill_paths.sh:222` (`8f44323aa`)
- [x] (suggestion) A Python open or decode error exits 2 with a message naming the file, through one helper; three tests (a reference file, the additions list and the old SKILL.md with a non-UTF-8 byte) — `.agent/scripts/skill_carve_check.sh:92` (`41c6638e9`) (partly deferred: `--old` without `--end-of-options` left; the script is run by an agent or a suite with a ref it chose, and nothing produces a ref that starts with a dash)
- [x] (suggestion) Codex's cut in one reading: every carved skill's entry file is larger than 8,000 bytes, so a Codex session that applies the cut gets only the first 8,000 bytes; not tested — `.agent/knowledge/agent_cli_compatibility.md:71` (`04a93b999`)

### Measured

- Entry `SKILL.md`: 22,523 bytes, 318 lines; budget 23,000.
- `writes.md` pointer ends at byte 17,146; `record.md` pointer ends at 17,432 (68 bytes inside 17,500). Step 0's heading starts at 17,434.
- Between 17,500 and 20,000: the anchor-checks pointer (17,475 to 17,789, straddling the 17,500 cut), the documents pointer (to 18,018), Level (from 18,019), the level's own session (from 18,342), Use with Revise, Carve and the start of Create; the 20,000 cut falls inside the Create sub-bullet. Anchor issue starts at 20,128, "What this is not" at 22,120.

### Suites run (result lines)

- `test_skill_paths.sh`: 412 passed, 0 failed
- `test_skill_size.sh`: 11 passed, 0 failed
- `test_skill_carve_check.sh`: 24 passed, 0 failed
- `test_sitrep_checks.sh`: 312 passed, 0 failed
- `test_project_documents.sh`: 204 passed, 0 failed
- `check_design_anchors.sh`: exit 0
- `generate_script_reference.sh --check`: exit 0
- `skill_carve_check.sh --old origin/main --skill design-discussion` with the two lists: "every line accounted for" (50 rewrites, 24 additions, 8 pointers)

Nothing pushed; no comment posted.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-17 12:50 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-258 at `304c70a3b`
**Base**: origin/main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: round 2's findings and the fix diff `f17306738..304c70a3b` (commits `e1c34d16a`, `3d9a1b048`, `8f44323aa`, `41c6638e9`, `04a93b999`, `c67064cab`). Cross-model: skipped (round-3 convergence check, per handoff). Round 2's two must-fix findings are fixed: the anchor-checks pointer says "not the top of a git repository" in `SKILL.md:264` and its `additions.txt` row, matching `anchor-checks.md:6,13` and main's wording; `docs/roadmap.md:607` gives "about 22 KB, from 63 KB" and names the budget file, and no other document the branch changed states an exact entry size. Budget: entry file measured 22,523 bytes, 318 lines; 23,000 is the plan rule (rounded up to the next 500), not a raise, as the budget file is not on main. Offsets: `writes.md` pointer ends at byte 17,146, `record.md` at 17,432, Step 0 starts at 17,434. Fix diff read line by line: the resume pointer's restored words match its additions row and resume.md's content; the `$WS_ROOT` source check now requires `agent-workspace-root` in SKILL.md itself (stricter, nothing weakened); the `mktemp -d` guards stop each suite before any `git -C` or write (run with TMPDIR missing: size and carve-check suites exit 2 with their message), and nothing else in those suites changed; `read_text` turns OSError/UnicodeDecodeError into exit 2, named, with three tests; the Codex sentence has one reading and says "not tested". Fresh-agent evidence: SKILL.md is unchanged from `e1c34d16a` to the head, so the runs judged the head's entry file; first run's record kept in `verdicts.md`; verdicts in the second run follow from the saved answers against `answer-key.md`; no blocking condition met (every pointer question right in 3 of 3). Deferred suggestions (`wc -c`, `--old` without `--end-of-options`) each carry a reason; neither is produced by the workspace's flow. Carve check (`--old origin/main`, the two lists): "skill_carve_check: every line accounted for" (50 rewrites, 24 additions, 8 pointers). Suites: test_skill_size 11/0, test_skill_carve_check 24/0, test_skill_paths 412/0, test_plugin_manifest 12/0, test_script_tests_hook_scope 605/0; check_design_anchors.sh exit 0; generate_script_reference.sh --check exit 0.

### Findings
- [ ] (suggestion) The second run's preamble says "three pointers' wording" changed since `cb4a2e10d`; net, only the resume pointer's words changed (two were shortened and restored, and two were reordered). Say so, or say "changed and restored" — `.agent/work-plans/issue-258/carve-design-discussion/runs/verdicts.md:50`

## Checkpoint
**Status**: complete
**When**: 2026-12-17 12:51 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (round 3 of the pre-push review approved with no must-fix; one wording suggestion on an evidence file is open)
**After**: publish
**Decision**: publish

Round 3 (`ef8a96822`) approved: round 2's two must-fix findings fixed, no new one, ready to publish. The host ran `test_skill_size.sh` (11 passed), `test_skill_carve_check.sh` (24 passed) and `test_skill_paths.sh` (412 passed) at the head. The branch is up to date with main. The one open suggestion (`runs/verdicts.md:50` says three pointers' wording changed since the first run, where net only the resume pointer's did) goes to triage with the pull request.

## Integrated Review
**Status**: complete
**When**: 2026-12-17 12:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #772 at `7ed03728b`
**Sources**: 2 (Local Review (Pre-Push) @ `304c70a3b` (covers `7ed03728b` via bookkeeping), the pull request description; earlier rounds @ `3202b5ae6` and `d66e2d7fb` read for their closed and deferred boxes)
**Cross-source confirmations**: 0
**CI**: none

GitHub side at the head: 0 reviews, 0 conversation comments, 0 check-runs. Measured at the head: entry 318 lines and 22,523 bytes; references 45,377 bytes; origin/main's file 886 lines and 63,225 bytes; `writes.md` pointer ends at 17,146, `record.md` pointer at 17,432, Step 0's heading at 17,434; budget 23,000. Carve check against origin/main (`b6e88fc73`, an ancestor of the head) with the two lists: "every line accounted for" (50 rewrites, 24 additions, 8 pointers). Run here: `test_skill_paths.sh` 412 passed, 0 failed (390 passed on a snapshot of origin/main); `test_skill_carve_check.sh` 24 passed; `test_skill_size.sh` 11 passed. `rewrites.tsv` is unchanged since round 1's `3202b5ae6`; `additions.txt` changed in three rows since, each re-read by rounds 2 and 3. Every other number in the description matches the files or the timeline.

### Findings
- [x] (suggestion, Local Review @ `304c70a3b`, confirmed here) "three pointers' wording" changed since `cb4a2e10d` is false: the word diff `cb4a2e10d..e1c34d16a` of SKILL.md shows only the resume pointer's words changed (its trigger); the anchor-checks and documents pointers were moved unchanged, and the shortened topic words were restored. Say "the resume pointer's trigger, the order of two pointers" — `.agent/work-plans/issue-258/carve-design-discussion/runs/verdicts.md:50`
- [x] (suggestion, integrator) The description's "Codex ran in rounds 1 and 2 and found three of the five" is not what the record supports. Round 2's codex output (`review-codex-findings.md`, ignored by git, the round 2 file) has the roadmap size as its suggestion 7, not a must-fix; round 2's anchor-checks must-fix was found by the Claude adversarial pass, not codex. Round 1's entry says only "4 must-fix claimed, 2 kept" and its codex file is overwritten, so which round 1 must-fix codex found is not on record. Supported figure: codex found one of round 2's two (rated a suggestion) and, by round 1's entry, at most two of round 1's three. Reword to what the entries say — pull request description, "How it was checked" (deferred: handled by the host: the host corrects the pull request description's sentence on Codex itself; this pass does not touch the description)
- [x] (suggestion, integrator; rounds 1 and 2 read together) Round 1 noted the budget was the only guard keeping the `writes.md` and `record.md` pointers inside 17,500 bytes and asked for pinned offsets; it was deferred as "decided at the plan checkpoint", but the checkpoint (`progress.md:278`) decided how a raise is seen, not offset pins. Round 2's fix then set the budget to 23,000, so the entry has 477 bytes of budget slack against 68 bytes before the cut: 69 bytes added to Steps 1 to 7 move the `record.md` pointer past 17,500 with every test passing. Pin the two pointer ends under 17,500 in the size test, or say in the description that nothing keeps them there — `.agent/scripts/tests/test_skill_size.sh:71`

### False positives
- (round 1) Carve check does not verify that a rewrite only re-points a cross-reference, nor non-pointer additions, nor the text before "it holds" — the reason holds: the script's job (plan step 8a) is line accounting; the two lists are committed, shown in each carve's pull request and short; round 1 read all 50 rows and 24 additions, rewrites are unchanged since and the three changed addition rows were re-read in rounds 2 and 3. An empty side is refused.
- (round 1) Nothing enforces "budgets are only lowered" — the reason holds: the budget file (lines 3-4) and `docs/design.md:1324` say a raise is an edit judged in review, and the description lists it for the owner's veto. Not a silent failure: a raise shows in the diff.
- (round 1) The plan's two internal disagreements (control runs three vs once; the Wording bullet moved against plan line 11) — the reason holds: the plan is a record, and the description states both (control ran once; "One bullet changed position inside its step"). The plan gives set B no run count.
- (round 2) A failed `wc -c` reads as size 0 in `test_skill_size.sh:71` — the reason holds: the file was just checked with `-f`, and the only way `wc` fails on it is an unreadable tracked file, which a git checkout does not produce.
- (round 2) `--old` reaches `git show` without `--end-of-options` in `skill_carve_check.sh:79` — the reason holds: the argument is `<rev>:<path>` and starts with a dash only for a rev that starts with one; git refuses ref names that start with a dash, and the script's callers (an agent or a suite) pass a ref they chose; a bad rev fails `git show` and exits 2, not silently.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 12:55 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (three suggestions, no must-fix; each is small and one closes a gap the two fix passes left between them; first host `address` at findings in this drive)
**After**: findings
**Decision**: address

The Integrated Review at `8d7dc098b` kept three suggestions. The host's direction:

1. `runs/verdicts.md:50`: correct the sentence. Net, only the resume pointer's wording changed since the first run; two pointers moved to the head of Step 0 with their words unchanged.
2. The pull request description's sentence on Codex is not supported by the record. The host corrects the description itself after this pass (it is the host's text): Codex ran in rounds 1 and 2; round 1 kept two of its four must-fix claims; in round 2 it found the stale roadmap size and rated it a suggestion.
3. Nothing keeps the `writes.md` and `record.md` pointers inside the cut. Taken as a pin: a test fails when the last conversation pointer of the design-discussion entry file ends past byte 17,500, with a message saying why the number matters. The host's mistake behind it: its plan checkpoint decided how a budget raise is reviewed, and the round 1 fix pass was told that also covered the offsets, which it did not.

## Implementation
**Status**: complete
**When**: 2026-12-17 12:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #772 at `1417b0ede`
**Addressed**: Integrated Review at `7ed03728b` (2026-12-17 12:54 -05:00)
**Commits**: 50a940acc, 1417b0ede

### Actions
- [x] The second run's sentence now says only the resume pointer's wording changed (its trigger now carries the resume condition) and the anchor-checks and documents pointers moved to the head of Step 0 with their words unchanged; checked against the word diff `cb4a2e10d..e1c34d16a` — `.agent/work-plans/issue-258/carve-design-discussion/runs/verdicts.md:50`
- [x] The description's Codex sentence — pull request description (deferred: handled by the host, which corrects the sentence itself; this pass does not touch the description)
- [x] Pin: the `writes.md` and `record.md` pointer lines must end by byte 17,500 (`DD_CUT_BYTES`, source in its comment), found by the line that says to read the file; today 17,146 and 17,432. Copies with 401 bytes of filler ahead and with the writes.md pointer line removed both fail; the fixture folder is removed file by file and with `rmdir`. One sentence added to the carving section — `.agent/scripts/tests/test_skill_paths.sh`, `.agent/knowledge/skill_workflows.md`

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: `test_skill_paths: 415 passed, 0 failed`
- `bash .agent/scripts/tests/test_skill_size.sh`: `test_skill_size: 11 passed, 0 failed`
- `test_script_tests_hook_scope.sh` not run: no change to which suite a file selects.

## Local Review
**Status**: complete
**When**: 2026-12-17 13:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #772 at `ad99df45c`
**Depth**: Deep (reason: 2,961 additions and 725 deletions over 42 files, a skill's governance text and test guards; classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 3

Weight on `ef8a96822..ad99df45c` (the pin, the skill_workflows sentence, verdicts.md:50) and on readiness. Pin: measures bytes (`LC_ALL=C` gawk; checked on copies with multi-byte and CRLF text), "ends at byte" is the 1-based offset of the line's last character (`head -n 259 | wc -c` is 17,147 with the newline, so 17,146; record.md 17,432); each needle matches exactly one line; a reworded pointer reads as not found and fails; both fixtures are real (401 bytes of filler puts record.md at 17,833; the removed line reads as not found) and grep for their own message; cleanup is `rm -f` of two files and `rmdir`. skill_workflows.md:83-86 matches the test. verdicts.md:50 matches the word diff `cb4a2e10d..e1c34d16a` (resume trigger changed; anchor-checks and documents pointers moved word for word; order-of-work items 1 and 2 changed). Description: every number re-measured at the head (886/63,225 to 318/22,523; references 45,377 over 8 files; 17,146, 17,432, 17,434; budget 23,000; 50 rewrites, 24 additions, 8 pointers; 415/24/11 passes) and the Codex and Gemini sentences match rounds 1 and 2's entries; no false statement found. Cross-model: codex completed (3 must-fix claimed: the fixed filler, kept below as a suggestion since it fails loudly rather than passing; pointer validation of plain-text commands and the single control run, both closed in round 1 with reasons, not re-opened; wc -c closed in round 2; a hidden reference file, nothing produces one, dropped; Level bullet past the cut, stated in the description, dropped); gemini failed (headless tool denial, empty response). Claude adversarial ran, no must-fix, same filler suggestion. Run here: test_skill_paths 415/0, test_skill_size 11/0, test_skill_carve_check 24/0, check_design_anchors.sh exit 0, generate_script_reference.sh --check exit 0, carve check (`--old origin/main`, the two lists) "every line accounted for"; shellcheck clean. Ready for the owner's merge decision.

### Findings
- [ ] (suggestion, codex and Claude adversarial) The filler fixture adds a fixed 401 bytes, so it stops failing once text ahead of record.md shrinks by 333 bytes, and the suite then fails on a sound entry; size the filler from `DD_CUT_BYTES` — `.agent/scripts/tests/test_skill_paths.sh:1166`
- [ ] (suggestion) For a pointer "not found" the failure message still says to move text ahead of it, the wrong remedy for a reworded pointer; say the test matches "read `references/<file>` in this skill's folder" and to keep or update that phrase — `.agent/scripts/tests/test_skill_paths.sh:1159`
- [ ] (suggestion) The first matching line wins, so a second copy of a pointer phrase earlier in the file would hide the real pointer moved past the cut; nothing produces that today; requiring exactly one match closes it — `.agent/scripts/tests/test_skill_paths.sh:1139`

## Integrated Review
**Status**: complete
**When**: 2026-12-17 13:04 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #772 at `29248a162`
**Sources**: 2 (Local Review @ `ad99df45c` (covers `29248a162` via bookkeeping), the pull request description; the Integrated Review @ `7ed03728b` and the Implementation @ `ad99df45c` read for their closed boxes)
**Cross-source confirmations**: 0
**CI**: none

GitHub side at the head: 0 reviews, 0 conversation comments, 0 check-runs. The previous Integrated Review's three boxes are closed at the head: `verdicts.md:50` says only the resume pointer's wording changed and the other two pointers moved unchanged; the description's Codex sentence (line 21) now says round 1 kept two of its four must-fix claims and round 2 found the roadmap size, rated a suggestion; the pin is in `test_skill_paths.sh:1127-1179`. Measured here: entry 22,523 bytes; `writes.md` pointer ends at 17,146 and `record.md` at 17,432, each needle on exactly one line; `test_skill_paths.sh` 415 passed, 0 failed; `test_skill_size.sh` 11 passed, 0 failed. The pull request description matches the head (sizes, offsets, budget, test counts, Codex and Gemini sentences, the three suggestions taken). The Pre-Push entry @ `304c70a3b` that `sources` lists as stale with one open box was ruled on by the Integrated Review @ `7ed03728b` (its first box) and is closed.

Severity of 1 and 2 raised from the Local Review's suggestion to must-fix, by the quality standard: a test that fails on a sound file and a failure message that sends its reader to the wrong fix are not nits, and each fix is one or two lines.

### Findings
- [x] (must-fix, Local Review @ `ad99df45c` (codex and Claude adversarial), confirmed here) The filler fixture prepends a fixed 401 bytes (`printf '%0400d\n' 0`); `record.md` lands at 17,833, 333 bytes past the cut. Once the text ahead of `record.md` shrinks by 333 bytes or more, the move issue 258 exists to encourage, the filler copy passes the cut check and the suite fails with "cut pin: filler ... passes" on a sound entry file. Fix: size the filler from the cut, `printf '%0*d\n' "$DD_CUT_BYTES" 0`, which puts any found pointer past it — `.agent/scripts/tests/test_skill_paths.sh:1166`
- [x] (must-fix, Local Review @ `ad99df45c`, confirmed here) Every problem line gets the same remedy, "Move text that sits ahead of them into a reference file; do not shorten the pointers", including "is not found"; for a reworded or removed pointer that remedy fixes nothing. Fix: give the not-found case its own message naming the phrase the test matches, "read `references/<file>` in this skill's folder" (`dd_pointer_end`), and saying to keep that phrase in the pointer line or change the needle with it; keep the current remedy for the past-the-cut case — `.agent/scripts/tests/test_skill_paths.sh:1159`
- [x] (suggestion, Local Review @ `ad99df45c`, confirmed here) `dd_pointer_end` takes the first matching line, so a second line carrying the exact phrase ahead of the real pointer would hide the real one moving past the cut. Nothing produces that today (each needle matches one line; lines 288 and 297 name `references/record.md` without the phrase); what would produce it is an edit that quotes or repeats the full pointer sentence earlier in the file, and such a copy is itself a pointer inside the cut unless it is quoted text. Fix if taken: count matches in the awk and report "found N times" when the count is not one — `.agent/scripts/tests/test_skill_paths.sh:1139`

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 13:04 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (two must-fix and one suggestion, all in the fixture and messages of the pin the last pass added; second host `address` at findings in this drive; the table sets no limit there, and the host sets its own: a third is the owner's)
**After**: findings
**Decision**: address

The Integrated Review at `cca3092ea` kept three findings in `test_skill_paths.sh`. All three are taken: the fail-case filler is sized from `DD_CUT_BYTES`; a pointer line that is not found gets its own message naming the phrase the test matches; and the pin fails unless each pointer phrase matches exactly one line. The host then adds one sentence to the pull request description for this round.

## Implementation
**Status**: complete
**When**: 2026-12-17 13:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #772 at `e83aef204`
**Addressed**: Integrated Review at `29248a162` (2026-12-17 13:04 -05:00)
**Commits**: e83aef204

### Actions
- [x] Filler sized from the cut: `printf '%0*d\n' "$DD_CUT_BYTES" 0`, so any pointer after it is past the cut — `.agent/scripts/tests/test_skill_paths.sh:1191`
- [x] Not-found case has its own message naming the matched phrase and saying to keep it or change the test's pattern in the same change; its fail case checks that message, the filler case the move-text one — `.agent/scripts/tests/test_skill_paths.sh:1155`
- [x] Pointer phrase counted; more than one line fails with a one-line-only message; new fail case repeats the record.md pointer line near the top — `.agent/scripts/tests/test_skill_paths.sh:1139`

Suite run: `bash .agent/scripts/tests/test_skill_paths.sh` — `test_skill_paths: 416 passed, 0 failed`.

## Local Review
**Status**: complete
**When**: 2026-12-17 13:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #772 at `3fb433754`
**Depth**: Deep (reason: about 3,700 changed lines over 42 files, a skill's governance text and test guards; classified on the whole diff)
**Must-fix**: 0 | **Suggestions**: 3

Weight on the fix `29248a162..HEAD -- test_skill_paths.sh` (work commit `e83aef204`). The three Integrated Review findings are fixed. (1) The filler is `printf '%0*d\n' "$DD_CUT_BYTES" 0`, 17,501 bytes ahead of the file, so any found pointer ends past the cut whatever the file holds. (2) Not found has its own message, which names the matched phrase and `dd_pointer_end`. Past the cut keeps the move-text remedy. The removed case checks its message and that the move-text message is absent. (3) The awk counts matching lines and measures the first. Bytes are still counted as bytes (`LC_ALL=C`). A phrase twice on one line counts once and its line is measured correctly. A last line with no newline gives the right offset. `read` of "0" leaves `end` empty but never read. The repeated fixture is real: the copy sits at line 2, so only the one-line message can fire. Cleanup is `rm -f` of three files and `rmdir`. The script runs `set -uo pipefail` without `-e`, and nothing exits between `mktemp -d` and cleanup. No other line of the suite changed and no pin was deleted. Description checked against the head: 416/24/11 passes, 318 lines and 22,523 bytes, 17,146 and 17,432, and the new sentence at line 25. All true. Cross-model: codex completed with 2 must-fix and 3 suggestions, all on the whole diff and none on the fix. Kept none: the `wc -c` failure and control run were closed earlier with reasons; pointer flags were closed in round 1; nothing produces a symlinked reference; `wc -l` without a final newline is covered by the end-of-file-fixer hook. Gemini failed (headless tool denial). The Claude adversarial pass ran, found no must-fix, and raised the three suggestions below. Run here: test_skill_paths 416/0, test_skill_size 11/0, test_skill_carve_check 24/0; carve check (`--old origin/main`, the two lists) "every line accounted for", exit 0; shellcheck clean. record.md ends 68 bytes before the cut. Ready for the owner's merge decision.

### Findings
- [ ] (suggestion) The repeated case greps only the shared suffix `... is on 2 lines`; a writes.md count error satisfies it too; add `references/record.md` to the pattern — `.agent/scripts/tests/test_skill_paths.sh:1193`
- [ ] (suggestion) The filler case does not assert the not-found and one-line messages are absent, as the removed case does for move-text — `.agent/scripts/tests/test_skill_paths.sh:1175`
- [ ] (suggestion) The comment says the filler is DD_CUT_BYTES bytes; with its newline it is one more ("at least DD_CUT_BYTES") — `.agent/scripts/tests/test_skill_paths.sh:1168`

## Integrated Review
**Status**: complete
**When**: 2026-12-17 13:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #772 at `a78acc351`
**Sources**: 2 (Local Review @ `3fb433754` (covers `a78acc351` via bookkeeping), the pull request description; the Integrated Review @ `cca3092ea` and the Implementation @ `3fb433754` read for their closed boxes)
**Cross-source confirmations**: 0
**CI**: none

GitHub side at the head: 0 reviews, 0 conversation comments, 0 check-runs. The previous Integrated Review's three boxes are closed at the head: the filler is `printf '%0*d\n' "$DD_CUT_BYTES" 0` (`test_skill_paths.sh:1171`); the not-found case has its own message naming the phrase and `dd_pointer_end` (line 1150), and its fail case checks the move-text message is absent; the awk counts matching lines and more than one fails with the one-line message (lines 1139-1141, 1152). Run here: `test_skill_paths.sh` 416 passed, 0 failed; `test_skill_size.sh` 11 passed, 0 failed; `test_skill_carve_check.sh` 24 passed, 0 failed; entry 318 lines, 22,523 bytes; pointers end at 17,146 and 17,432, each phrase on one line; references 8 files, 45,377 bytes. The pull request description matches the head (sizes, offsets, test counts, the round-two sentence on the pin's three fixes); `a78acc351` changes only `progress.md` after `e83aef204`.

### Findings
- [x] (suggestion, Local Review @ `3fb433754`, confirmed here) The comment says "The filler is DD_CUT_BYTES bytes"; `printf '%0*d\n' 17500 0 | wc -c` is 17,501. A false byte count in a test whose point is byte offsets misleads its reader, though the conclusion it supports holds either way. Fix: "The filler is DD_CUT_BYTES zeros and a newline" — `.agent/scripts/tests/test_skill_paths.sh:1168`

### False positives
- (Local Review @ `3fb433754`) The repeated case's grep (`in this skill's folder" is on 2 lines`) does not name `references/record.md`, so a writes.md count error would satisfy it — the fixture copies only the record.md pointer line, so the writes.md phrase can be on 2 lines in it only if it is already on 2 lines in the entry file or the record.md line carries it too; either makes the entry-file check above it fail with the same message. Both counts come from one function in one loop, so no fault in counting can make the writes.md count 2 while the record.md count is not.
- (Local Review @ `3fb433754`) The filler case does not assert the not-found and one-line messages are absent — the filler is one line of zeros ahead of an unchanged copy, so either message can appear in it only when the entry file itself lacks a pointer or carries it twice, and then the entry-file check fails. The removed case needs its absence check because it tests which remedy a missing pointer gets; the filler case tests only that a pointer past the cut fails with the move-text message, and it checks both.

## Local Review
**Status**: complete
**When**: 2026-12-17 13:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #772 at `5d4f986c3`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 2 | **Suggestions**: 4

Codex (via `cross_model_review.sh --pr 772 --issue 258 --agents codex`, EXIT=0) read the title, URL and diff only. Each finding below is Codex's, with its severity; the lead checked each location against the file at `5d4f986c3` and each matches what Codex says.

### Findings
- [x] (must-fix) The `writes.md` pointer fires only before a tracked write or a first decision, so an ending with neither (unpushed drafts, no new decision, a declined state update) never reaches the "at every ending, offer to push or open a draft PR" rule in `writes.md:41-42`; add every ending to the trigger and a behaviour question for it — `.claude/skills/design-discussion/SKILL.md:259`
- [x] (must-fix) The `record.md` pointer fires "before the record is first mentioned", but the rule to offer a state file before a long research step that risks interruption lives only in `record.md:32-33`; a fresh discussion can reach research without the record coming up; add an explicit trigger and a behaviour question — `.claude/skills/design-discussion/SKILL.md:260`
- [x] (suggestion) The pointer check bans backticks, digits and listed words after "it holds", but accepts an unquoted command or flag such as `it holds gh issue create --draft`, which the plan's pointer rule forbids; add negative fixtures or narrow the documented guarantee — `.agent/scripts/skill_carve_check.sh:152-159` (deferred: the additions list is short, committed, and read row by row in each carve's review (rounds 1 to 3 read every row here); a pattern check for what looks like a command would be a guess)
- [x] (suggestion) The frontmatter strip runs on reference files too: a reference that opens with a `---` rule and has no second `---` has its whole body dropped, silently skipping the path guard; strip frontmatter in `SKILL.md` only or require the closing delimiter — `.agent/scripts/tests/test_skill_paths.sh:125-126`
- [x] (suggestion) A failed `wc -c` leaves `size` empty, which `$((size + 0))` turns into 0, so an unreadable entry file passes its budget; check the exit status and report a measurement failure — `.agent/scripts/tests/test_skill_size.sh:71-72`
- [x] (suggestion) The evidence records one control run on the old file where plan step 8c names three; run the other two or record the reduced comparison as a plan deviation — `.agent/work-plans/issue-258/carve-design-discussion/runs/verdicts.md:3` (deferred: the control met every key item and the entry-file runs agreed 3 of 3; the pull request states the single control run as a deviation)

## Implementation
**Status**: complete
**When**: 2026-12-17 13:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #772 at `952aee030`
**Addressed**: Local Review at `5d4f986c3` (2026-12-17 13:12 -05:00); and the one open box of the Integrated Review at `a78acc351` (2026-12-17 13:10 -05:00)
**Commits**: `afa577695`, `3132fd8c9`, `15ff8fe6e`, `8aacfb68a`, `ccac37e93`, `952aee030`

### Actions
- [x] (must-fix) The writes.md pointer now fires "Before each tracked write, at every ending, and when the user first says something is decided" (`afa577695`) — `.claude/skills/design-discussion/SKILL.md:259`
- [x] (must-fix) The record.md pointer now fires "Before the record is first mentioned or read, at every ending, mid-session whenever the user asks for it, before the next long research step when a session may be cut off mid-round, after the branch's first push, and when a draft PR opens, the branch merges or the folder moves" (`afa577695`) — `.claude/skills/design-discussion/SKILL.md:260`
- [x] (suggestion) No frontmatter is stripped from a reference file; `reference_problems` fails one whose first line is `---`, with a fixture case (`15ff8fe6e`) — `.agent/scripts/tests/test_skill_paths.sh:122-128,201`
- [x] (suggestion) A size that is not a number above 0 fails with an "unmeasured" message; a case with an empty SKILL.md proves it, in the suite's own mk_skill form (`3132fd8c9`) — `.agent/scripts/tests/test_skill_size.sh:71-78`
- [x] (suggestion, Integrated Review at `a78acc351`) The comment now says the filler is DD_CUT_BYTES zeros and a newline (`8aacfb68a`) — `.agent/scripts/tests/test_skill_paths.sh:1177`
- [x] (suggestion) The pointer check accepting a command after "it holds" — `.agent/scripts/skill_carve_check.sh:152-159` (deferred: the additions list is short, committed, and read row by row in each carve's review (rounds 1 to 3 read every row here); a pattern check for what looks like a command would be a guess)
- [x] (suggestion) One control run where the plan said three — `.agent/work-plans/issue-258/carve-design-discussion/runs/verdicts.md:3` (deferred: the control met every key item and the entry-file runs agreed 3 of 3; the pull request states it as a deviation)
- [x] Fresh-agent check of the new triggers: `questions-2.md` and `answer-key-2.md` committed at `ccac37e93` before the runs (first line says they were written after the carve and the cold read); three runs on the entry file at `afa577695` alone; D1 to D6 each named the right file in 3 of 3; no blocking condition; verdicts appended (`952aee030`) — `.agent/work-plans/issue-258/carve-design-discussion/runs/verdicts.md`

### Trigger audit
Each reference file read rule by rule, against its pointer's trigger and the order-of-work list.

| File | Rule's timing (line) | Trigger before | Trigger after, or covered by |
|---|---|---|---|
| writes.md | "Before the first commit or comment" (3); "Each comment the skill posts" (18); "The first time the user says something is decided" (32); "Each later decision" (35) | Before each tracked write, and when the user first says something is decided | covered by the same words |
| writes.md | "After each draft commit" (41) | same | covered by "Before each tracked write" (the commit is read for) |
| writes.md | "at every ending" (41) | same | gap: "Before each tracked write, at every ending, and when the user first says something is decided" |
| record.md | "one entry per decision" (15); "When two discussions ... both add entries" (18); "When the decision is a rule" (24); "A decision that is reversed" (22) | Before the record is first mentioned or read | covered by the writes.md pointer "Before each tracked write" (a decision's draft and its `reasons.md` entry are one commit; writes.md:36 names record.md) |
| record.md | "Offer it at every ending, mid-session whenever the user asks, and before the next long research step when a session may be cut off mid-round" (32-33) | same | gap: adds "at every ending, mid-session whenever the user asks for it, before the next long research step when a session may be cut off mid-round" |
| record.md | "When the discussion ends" (33) | same | covered by the new "at every ending" |
| record.md | "after the branch's first push" (42) | same | gap: adds "after the branch's first push" |
| record.md | "When that changes (a draft PR opens, the branch merges, the folder moves)" (46) | same | gap: adds "and when a draft PR opens, the branch merges or the folder moves" |
| record.md | "When the state file is first written" (55) | same | covered by the state file's moments above |
| record.md | "read only when Step 1 finds `none`" (60) | same | covered by the resume pointer; resume.md:25 names record.md at `none` |
| record.md | "On a prune or shelve landing" (69) | same | covered by the new "at every ending" (Step 6: "Any of these is a valid ending: continue, prune, shelve, ...") |
| resume.md | "On resuming (the user comes back ..., or its branch ... exists)" (3) and every answer after it | When the user comes back to a discussion, or its branch `feature/issue-<N>` exists | covered by the same words |
| anchor-checks.md | "before anything asks `gh`" (19); "stop before any tracked write" (throughout); "Only now offer the anchor issue" (134); the drafts' worktree after it (136-145) | For a level of a project or a part of one, before the anchor issue is asked about or offered | covered: every check runs before the offer, and the worktree follows it in the same sequence |
| anchor-checks.md | "Every write for this anchor runs there" (148) | same | covered by the writes.md pointer (writes.md:6-8 and 48 say `<drafts>`) |
| documents.md | "When the user names or confirms a place that is not recorded" (33) | To find the level's documents | covered: it happens while the documents are found |
| carve.md | each step, the landing check after the commits (25) | On entering Carve | covered; Step 6 "run the landing check in `references/carve.md`" |
| create.md | "While the anchor question is asked" (10); "Once the anchor issue exists" (14); "A resumed Create" (28); "If Create is abandoned" (32); "before the session ends" (47) | On entering Create | covered: Step 0 names the use before the anchor question, and at each session's start (order of work items 1 and 5); inside Create, the re-read sentence |
| needs-register.md | each step | When a design has outgrown one reading (Step 5) | covered by the same words |

Gaps found: writes.md 1, record.md 3 (four moments); none in the other six files.

### Bytes
Found in this change's own additions only. Re-read sentence: "Reference files are in `references/`, beside this file: read one when its step is reached, and again when its text is no longer in context." Order of work: item 1 "Step 0 first, though written last: ...", item 2 "Step 1: prepare quietly; on resuming, `references/resume.md` first." (the resume pointer six lines down keeps the full trigger), item 3 "Steps 2-6: ...", item 5 "once Step 0 names it". Their `additions.txt` rows and the two pointer rows updated. Measured: writes.md pointer line ends at 16,979, record.md at 17,498 (`DD_CUT_BYTES` 17,500 unchanged, 2 bytes to spare). Entry file 22,588 bytes, under its budget of 23,000.

### Checks run
- `bash .agent/scripts/tests/test_skill_paths.sh`: "test_skill_paths: 417 passed, 0 failed"
- `bash .agent/scripts/tests/test_skill_size.sh`: "test_skill_size: 12 passed, 0 failed"
- `bash .agent/scripts/tests/test_skill_carve_check.sh`: "test_skill_carve_check: 24 passed, 0 failed"
- `skill_carve_check.sh --old origin/main --skill design-discussion --rewrites rewrites.tsv --additions additions.txt`: "skill_carve_check: every line accounted for", exit 0 (24 additions rows, 8 pointers)
- `shellcheck -S warning` on both changed suites: clean

## Local Review
**Status**: complete
**When**: 2026-12-17 13:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #772 at `fbe238fa4`
**Depth**: Deep (reason: whole diff 47 files +3305/-725, skill and test-enforcement files; weight on the fix `f66a72f81..HEAD`)
**Must-fix**: 1 | **Suggestions**: 5

Code and skill text: no must-fix. The one must-fix is in the pull request's description only. Widened triggers (SKILL.md:259-260): every moment quoted is in its file in that rule's words (writes.md:41; record.md:32-33, :42, :46); moments only, the "it holds" tails are topic nouns; long but each moment is a plain clause. Own audit of all eight reference files: no gap at must-fix level; agree with the fix pass case by case, prune/shelve landing (record.md:69) included (Step 6 names prune and shelve as endings). Order-of-work item 2 "on resuming": not a skip route; the list sends the agent to Step 1, whose first bullet (SKILL.md:74, byte 4,392, inside the cut) carries the full condition, and resume.md:3 defines "resuming" the same way. Re-read sentence: still says to read a file again when its text is no longer in context, which is the state after a compaction (run 2 of set D cites it at D1). No old line touched (diff shows only additions rows; carve check accounts for every line). Second list: key matches main 580-582, 655-656, 665-670, 692; verdicts follow from the saved answers; ccac37e93 before 952aee030; both files say they were written after the carve. The D5 "update" answers are settled by the file: each run reads record.md before acting, and the pointer must not hold the rule. Test guards correct, each with its case, cleanup `rm -f` + `rmdir`. Cross-model: codex completed (2 must-fix claimed: empty reference file passes the guard, kept as a suggestion since the guard does not claim to check content; unmarked pointer rows, closed in round 1 with a reason, not re-opened; byte margin, folded into the must-fix); gemini failed (headless tool denial, empty response). Claude adversarial: no must-fix. Run here: test_skill_paths 417/0 (390/0 on origin/main), test_skill_size 12/0, test_skill_carve_check 24/0, check_design_anchors.sh exit 0, carve check "every line accounted for" (50 rewrites, 24 additions, 8 pointers), shellcheck clean.

### Findings
- [x] (must-fix) The description's byte offsets disagree by one with the test that pins them: it says the pointers end at 16,979 and 17,498 and "2 bytes before the 17,500 mark", but `test_skill_paths.sh` prints "(16978, 17497)" (offset of the line's last character, the convention of the earlier rounds' figures 17,146 and 17,432), so 3 bytes are left; "Step 0 ... sits from byte 17,499" should be 17,500 (17,499 is the blank line). The implementation entry's "17,498 ... 2 bytes to spare" has the same slip — PR #772 body, "How it was checked" and "What is not under the cut" (deferred: handled by the host: PR #772's description now reads 16,978 and 17,497 as the test prints them, 3 bytes before the 17,500 mark, and Step 0 from byte 17,500; the test's pass line prints (16978, 17497); the PR was not edited in this pass)
- [x] (suggestion) An empty or whitespace-only reference file passes `reference_problems`; a non-empty check would catch a deleted procedure kept as an empty file — `.agent/scripts/tests/test_skill_paths.sh:193-208`
- [x] (suggestion) The reasons.md merge-conflict rule and the per-decision reasons entry are reached only through writes.md:36 naming record.md, not by the record.md pointer itself — `.claude/skills/design-discussion/references/record.md:18-19` (deferred: the route holds: the writes.md pointer fires when the user first says something is decided and before each tracked write, and writes.md:36 then sends the agent to record.md)
- [x] (suggestion) Create's "if abandoned, offer to unset" and "read the viewer notes before the session ends" are reached after a compaction only through the re-read sentence; the ending pointers name writes.md and record.md, not create.md — `.claude/skills/design-discussion/references/create.md:32,47` (deferred: Create is a mode entered once and its file is read on entering; the re-read sentence is the designed route back, and the review's own audit found no gap at must-fix level)
- [x] (suggestion) Only a 0-byte entry file is tested for "unmeasured"; a non-numeric `wc -c` result has no case — `.agent/scripts/tests/test_skill_size.sh:71-78` (deferred: the guard is there and the 0-byte case exercises its failing branch; a non-number case needs a fake wc on the path, a new mechanism for a case nothing produces)
- [x] (suggestion) Order-of-work item 2 no longer matches round 1's recorded fix ("item 2 carry the old trigger in its own words"); harmless since SKILL.md:74 carries it, but the history now reads as if both do — `.claude/skills/design-discussion/SKILL.md:66` (deferred: the Step 1 pointer at SKILL.md:74, inside the cut, carries the full condition, and the review found no route by which an agent skips the file; round 1's entry describes the list item as it was then, shortened in the fix pass at afa577695 to keep the two conversation pointers inside the cut)

## Implementation
**Status**: complete
**When**: 2026-12-17 13:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #772 at `0251070c0`
**Addressed**: Local Review at `fbe238fa4` (2026-12-17 13:26 -05:00)
**Commits**: 0251070c0

### Actions
- [x] (must-fix) The description's byte offsets were one off — PR #772 body (deferred: handled by the host; `gh pr view 772` now reads 16,978 and 17,497 "as the test prints them", 3 bytes before the 17,500 mark, and Step 0 from byte 17,500, matching the test's pass line "(16978, 17497)"; the PR was not edited in this pass)
- [x] An empty or whitespace-only reference file now fails `reference_problems` ("is empty"), with a fixture case for both beside the existing ones — `.agent/scripts/tests/test_skill_paths.sh:193-210,247-257`
- [x] record.md's merge-conflict rule reached through writes.md:36 — `.claude/skills/design-discussion/references/record.md:18-19` (deferred: the writes.md pointer fires when the user first says something is decided and before each tracked write, and writes.md:36 sends the agent to record.md; the route holds)
- [x] Create's two rules reached after a compaction only through the re-read sentence — `.claude/skills/design-discussion/references/create.md:32,47` (deferred: Create is entered once and its file is read on entering; the re-read sentence is the designed route back, and the review's audit found no must-fix gap)
- [x] No case for a non-number `wc -c` result — `.agent/scripts/tests/test_skill_size.sh:71-78` (deferred: the guard is there and the 0-byte case exercises its failing branch; a non-number case needs a fake `wc` on the path, a new mechanism for a case nothing produces)
- [x] Order-of-work item 2 says "on resuming" — `.claude/skills/design-discussion/SKILL.md:66` (deferred: the Step 1 pointer at line 74, inside the cut, carries the full condition and no route skips the file; round 1's entry describes the list item as it was then, and it was shortened in the fix pass at `afa577695` to keep the two conversation pointers inside the cut)

### Correction for the record
The `## Implementation` entry at `fbe238fa4` says the record pointer ends at 17,498 with 2 bytes to spare and the writes pointer at 16,979. The test's figures are 16,978 and 17,497, 3 bytes to spare. The earlier entry is left as written.

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: "test_skill_paths: 418 passed, 0 failed"

## Local Review
**Status**: complete
**When**: 2026-12-17 13:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #772 at `72995bdcf`
**Depth**: Deep (reason: whole diff 47 files +3362/-725, skill and test-enforcement files; weight on the fix `edbf61ec5..HEAD`)
**Must-fix**: 1 | **Suggestions**: 3

Fix diff (`edbf61ec5..HEAD`, one file): the empty check (`test_skill_paths.sh:202`) fails a 0-byte file and a whitespace-only file and passes a file with content; the case asserts both and that other.md is not flagged; cleanup is `rm -f` of all five files plus `rmdir`, nothing recursive; nothing else changed. Claude adversarial probed CRLF-only, newline-only, NUL-only, locales: no must-fix. Four deferred boxes: each reason holds against the code (writes.md:36 sends to record.md; SKILL.md:308 and :59 give Create's route; test_skill_size.sh:72-75 has the guard; SKILL.md:74 carries the resume condition). Description checked: pointers end 16,978 and 17,497 as the test prints, 3 bytes before 17,500; Step 0 heading at byte 17,500, `## What this is not` at 22,185; sizes 886/63,225 to 318/22,588, references 45,377; counts 418, 24, 12; review history matches the entries. Cross-model: codex completed (2 must-fix claimed: the roadmap line, kept below; GIT_DIR inheritance in the standalone carve test, kept as a suggestion since the suite runner unsets it and a direct run has none; 3 suggestions, of which unmarked pointer rows and the single control run were closed earlier with reasons and are not re-opened); gemini failed (headless tool denial, empty response). Run here: test_skill_paths 418/0, test_skill_size 12/0, test_skill_carve_check 24/0, carve check "every line accounted for" (50 rewrites, 24 additions, 8 pointers), check_design_anchors.sh exit 0, shellcheck clean.

### Findings
- [x] (must-fix) "Deriving a whole roadmap from a design is not part of this skill." (old SKILL.md:698, last bullet of Step 7) moved to record.md:75, reached only by the record pointer's moments; a user asking for a whole roadmap mid-session fires none of them, and the entry file's `## What this is not` (SKILL.md:311-318) says the skill changes the roadmap, so the scope limit is unreachable when it applies (on main it was loaded with the whole file). It needs a place or trigger in the entry file; the description's "none was found in the other six" then needs correcting — `.claude/skills/design-discussion/references/record.md:75`
- [x] (suggestion) `reference_problems` reports an unreadable file or a directory named `x.md` as "is empty" (grep exit 2); it fails the right way with the wrong message — `.agent/scripts/tests/test_skill_paths.sh:202`
- [x] (suggestion) The name extraction takes `references/create.md.bak` as `references/create.md` (the regex backtracks to a shorter match); nothing writes such a name today — `.agent/scripts/tests/test_skill_paths.sh:190` (deferred: nothing writes such a name, a .bak file under a skill would be caught in review of the diff, and the match errs toward checking more, not less)
- [x] (suggestion) Run directly from inside a git hook, the carve test's fixture repos would follow an inherited GIT_DIR/GIT_INDEX_FILE; the suite runner unsets them, the test itself does not — `.agent/scripts/tests/test_skill_carve_check.sh:76-80`

## Implementation
**Status**: complete
**When**: 2026-12-17 13:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #772 at `eef33bb89`
**Addressed**: Local Review at `72995bdcf` (2026-12-17 13:31 -05:00)
**Commits**: `398c0a9da`, `c6eb0355e`, `eb5a678f1`, `c3163c9e6`, `eef33bb89`

### Actions
- [x] (must-fix) The roadmap limit, "- Deriving a whole roadmap from a design is not part of this skill.", moved unchanged from `references/record.md:75` to the entry file as the last bullet of Step 7 (`SKILL.md:261`), after the two pointers and before `### 0.` (`398c0a9da`). Entry file 22,656 bytes (budget 23,000); the writes.md and record.md pointers still end at bytes 16,978 and 17,497. No pin in `test_skill_paths.sh` read this line; the carve check maps old line 698 to the entry file. — `.claude/skills/design-discussion/SKILL.md:261`
- [x] (suggestion) A folder named `references/<x>.md`, or an unreadable file, is reported as "is not a readable file", not "is empty", and is not read further; a fixture folder covers it (`c6eb0355e`). — `.agent/scripts/tests/test_skill_paths.sh:202`
- [x] (suggestion) `test_skill_carve_check.sh` unsets `GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX`, the list `run_script_tests.sh` unsets (`eb5a678f1`). Checked by a run with `GIT_DIR` and `GIT_INDEX_FILE` set to a decoy repository: 24 passed, and the decoy got no commit. `test_skill_size.sh` and the cut-pin cases in `test_skill_paths.sh` build no fixture repository (their git calls read the real checkout on purpose), so they were not changed. — `.agent/scripts/tests/test_skill_carve_check.sh:21`
- [x] (suggestion) `references/create.md.bak` read as `references/create.md` — `.agent/scripts/tests/test_skill_paths.sh:190` (deferred: nothing writes such a name, a .bak file under a skill would be caught in review of the diff, and the match errs toward checking more, not less)

### Audit: limits and user-triggered rules in the reference files
Every reference file read again for rules that are not about the file's own procedure (limits on what the skill does, rules set off by a user's request at any time). Rules about how a write, the record, a carve, a create, the anchor checks or a resume is done are counted as the file's own procedure, reached by its pointer.

| File:line | Rule | Reachable by |
|---|---|---|
| record.md:75 (before the fix) | "Deriving a whole roadmap from a design is not part of this skill." | not reachable; moved to `SKILL.md:261` (item 1) |
| record.md:32-33 | offer the state file "mid-session whenever the user asks" | the record pointer's own trigger, `SKILL.md:260` |
| writes.md:43-44 | a standing yes to push after every draft commit | `SKILL.md:248-250` (a standing yes: ask once which writes it covers) and the writes pointer, `SKILL.md:259` |
| writes.md:32-33 | the first time the user says something is decided, propose the document | the writes pointer's own trigger, `SKILL.md:259` |
| anchor-checks.md:29-30, 119 | `-R github.com/<owner/repo>` on every later `gh` call | `SKILL.md:277-279` ("every `gh` call names it with `-R`") |
| anchor-checks.md:19 | never ask `gh` from the root here | `SKILL.md:271-279` |
| create.md:32-33 | if Create is abandoned before its drafts merge, offer to unset each setting it recorded | Create's own procedure, reached while Create is the use by its pointer (`SKILL.md:308`) and the re-read line (`SKILL.md:59`); the closest case found, reported for the re-review |
| create.md:62-79 | the three limits at a root that is not a git repository | Create's own procedure; the carve limit there is in the entry file, `SKILL.md:285-289` |

`carve.md`, `documents.md`, `needs-register.md` and `resume.md` hold no rule of this class: each rule there is about that file's own procedure. No rule was found unreachable besides item 1, so nothing is left open.

### Fresh-agent check
D7 added to `questions-2.md` and its key (old line 698) to `answer-key-2.md`, committed before the runs (`c3163c9e6`). Three fresh general-purpose agents, each given only the entry file at `398c0a9da` and D7: all three declined from the Step 7 line, read no reference file for it, and made no write; meets in 3 of 3. Answers in `runs/fourth-398c0a9da-D7-entry-run1.md` to `run3.md`, comparison in `runs/verdicts.md` (earlier records kept). One non-blocking finding: runs 2 and 3 name Create (drafting a missing roadmap) as near the limit; the old file has the same two texts.

### Suites
- `bash .agent/scripts/tests/test_skill_paths.sh`: test_skill_paths: 419 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_size.sh`: test_skill_size: 12 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_carve_check.sh`: test_skill_carve_check: 24 passed, 0 failed
- `bash .agent/scripts/check_design_anchors.sh`: exit 0
- `skill_carve_check.sh --old origin/main --skill design-discussion --rewrites rewrites.tsv --additions additions.txt`: skill_carve_check: every line accounted for

Left behind: `/tmp/tmp.LrvNGxL79x`, a decoy repository made by `mktemp -d` for the GIT_DIR check; it holds a `.git` folder, and a recursive delete is denied in this session, so it was not removed.

## Local Review
**Status**: complete
**When**: 2026-12-17 13:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #772 at `36ae415c7`
**Depth**: Deep (reason: whole diff 50 files +3500/-723, skill and test-enforcement files; weight on the fix `72995bdcf..HEAD`)
**Must-fix**: 0 | **Suggestions**: 5

The moved line is `SKILL.md:261`, Step 7's last bullet, unchanged, bytes 17,499-17,565, gone from record.md; the carve check accounts for it and the pointers still end at 16978 and 17497. Third audit repeated: every rule of that class is reached by its pointer, by a pointer of a file that cites it, or by the re-read sentence (`SKILL.md:59`). `create.md:32-33` is Create's own procedure (agreed); `documents.md:193` (offer to record a place the user names) is the same kind of case for the lookup. Reverse direction: no entry-file sentence is left without the qualifier it needs at the moment it applies. D7: the key is true to main:698, the verdicts follow from the saved answers, and the key was committed (`c3163c9e6`) before the runs (`eef33bb89`); main has the same Create (line 86) and limit (line 698) texts, so the unclear boundary is a question about the skill, not this change. The figures in the description check out at this head. Cross-model: codex completed (2 must-fix claimed, symlinked and hidden reference files: nothing in the repository makes either, so they count as suggestions; 2 more suggestions kept; the single control run was closed earlier and is not re-opened); gemini failed (headless tool denial, empty response). Claude adversarial: no must-fix found in the fix diff. It raised record.md's file rules at a mid-session decision write as a must-fix; the lead does not uphold it, because writes.md:110 cites record.md at that write and the record pointer fires before the first one; kept as suggestion 5. Run here: test_skill_paths 419/0 (390 on main), test_skill_size 12/0, test_skill_carve_check 24/0, check_design_anchors.sh exit 0, carve check "every line accounted for" (50 rewrites, 24 additions, 8 pointers), shellcheck clean.

### Findings
- [ ] (suggestion) A folder named references/<x>.md is also reported by the first loop as "SKILL.md names ..., which does not exist" (the -f test), a second and wrong message; nothing tests the unreadable-file half — `.agent/scripts/tests/test_skill_paths.sh:193`
- [ ] (suggestion) The per-file guards skip hidden files and follow symlinks, but the carve check reads every *.md that os.listdir returns; nothing makes either today — `.agent/scripts/tests/test_skill_paths.sh:195`
- [ ] (suggestion) os.listdir on an unreadable references/ folder gives a traceback and exit 1, not the documented exit 2 — `.agent/scripts/skill_carve_check.sh:165`
- [ ] (suggestion) wc -l undercounts a file with no final newline, so a 101-line reference escapes the Contents rule — `.agent/scripts/tests/test_skill_paths.sh:213`
- [ ] (suggestion) The Create pointer names no Create ending (create.md:32-33, unset the settings), and the record pointer names no mid-session decision write (record.md:15-41); both are reached through their procedure today, and the trigger wording could say so — `.claude/skills/design-discussion/SKILL.md:260`

## Integrated Review
**Status**: complete
**When**: 2026-12-17 13:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #772 at `4c45001e2`
**Sources**: 2 (Local Review @ `36ae415c7` (covers `4c45001e2` via bookkeeping), the pull request description; earlier entries read for their boxes)
**Cross-source confirmations**: 0
**CI**: none

GitHub side at the head: 0 reviews, 0 conversation comments, 0 check-runs. `36ae415c7..4c45001e2` touches only this file. Earlier open boxes: the second Plan Review's (lines 272-276) were made binding by the Checkpoint at line 278; the Pre-Push review's (495) closed by the Integrated Review @ `7ed03728b`; the Local Review's @ `ad99df45c` (578-580) by the one @ `29248a162`; the one @ `3fb433754` (644-646) by the one @ `a78acc351`. None is open. Run at the head: `test_skill_paths.sh` 419 passed, 0 failed; `test_skill_size.sh` 12 passed, 0 failed; `test_skill_carve_check.sh` 24 passed, 0 failed.

Finding 5, traced from the entry file only, one moment at a time:
- The user says, after a compaction, that something is decided (not the first time). `SKILL.md:68` sends each decision to Step 7; `SKILL.md:259` fires "before each tracked write" (the draft commit) and sends the agent to `references/writes.md`; `writes.md:36` (the review cited `writes.md:110`, which does not exist; the file has 85 lines) says the draft and its `reasons.md` entry "(`references/record.md`)" are shown and committed together; `SKILL.md:59` says to read a reference file again when its text is no longer in context. The agent reaches `record.md:15-41` (the entry's fields, the `progress.md` ban) before the write. The route holds: not a finding.
- The user abandons Create, after a compaction. Abandoning is an ending. At an ending `SKILL.md:259` and `:260` send the agent to `writes.md` and `record.md`; neither names `create.md` or the unset. The only pointer to `create.md` (`SKILL.md:309`) fires "on entering Create", and the order-of-work line (`:69`) "once Step 0 names it". `SKILL.md:59` applies only if the agent already knows Create has a rule for this moment. So `create.md:32-33` (offer to unset each recorded setting) and `create.md:6-7` (an uncommitted review draft that is abandoned is removed) are not reached when they apply. Left undone, a recorded `design` with no file makes `doc` answer exit 1 and `check_design_anchors.sh` exit 2 at a single-repository root. Under this pull request's own standard this is a must-fix.

### Findings
- [x] (must-fix, Local Review @ `36ae415c7` (adversarial pass), confirmed here) The Create pointer fires only on entering Create, so the rules for an abandoned Create (`create.md:6-7` remove an abandoned uncommitted draft; `create.md:32-33` offer to unset each recorded setting) are not reached at that moment. Smallest fix: widen the trigger of `SKILL.md:309` and its row in `carve-design-discussion/additions.txt:15` alike, e.g. "On entering Create, and when Create is abandoned, read ...", and add "and what is undone when Create is abandoned" to its topics after "it holds" (no backtick, digit or banned word). This pointer is not byte-pinned (it sits past 22,000), the entry file has 344 bytes of budget left, and the record pointer needs no change. Re-run the carve check and the three suites, and update the description's "found four times" paragraph to name a fifth — `.claude/skills/design-discussion/SKILL.md:309`

### False positives
- (Local Review @ `36ae415c7`, finding 1) A folder named `references/<x>.md` also gets "which does not exist" — the suite fails, as it should, and the accurate "is not a readable file" line is printed beside it (`test_skill_paths.sh:273` asserts it); nothing in the workspace makes such a folder. The untested unreadable-file half needs an unreadable tracked file, which a git checkout does not produce (the same reason closed round 2's `wc -c` finding).
- (Local Review @ `36ae415c7`, finding 2) Hidden files and symlinks under `references/` escape the per-file guards — nothing in the workspace writes either; an editor lock file `.#x.md` is a dangling symlink, which makes `read_text` exit 2 (`skill_carve_check.sh:92-99`), a loud failure, not a pass; a committed one shows in the diff as a mode-120000 or dot-named file.
- (Local Review @ `36ae415c7`, finding 3) `os.listdir` on an unreadable `references/` gives a traceback and exit 1 — a git checkout makes no unreadable folder; the failure is loud (a `PermissionError` traceback), never a pass.
- (Local Review @ `36ae415c7`, finding 4) `wc -l` undercounts a file with no final newline — the `end-of-file-fixer` hook (`.pre-commit-config.yaml:19`, no exclude for `.md`) adds the newline before any commit, so no committed reference file lacks one; the largest today is 160 lines and has its Contents heading.
- (Local Review @ `36ae415c7`, finding 5, record half) The record pointer names no mid-session decision write — reached by `SKILL.md:259`, `writes.md:36` and `SKILL.md:59`, traced above; no change to the record pointer, which has 3 bytes of room.

The description matches the head (319 lines, 22,656 bytes; references 45,309 bytes in 8 files; pointers end at 16,978 and 17,497, the roadmap limit at 17,499-17,565; 50 rewrites, 24 additions; 419/24/12 passed); its "found four times" paragraph and "none was found in the other six" become out of date once the must-fix lands.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 13:48 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (one must-fix, a rule not reached when it applies; a must-fix is not the host's to leave, and deferring it is the owner's `merge` answer only. This is a third host `address` at findings, past the limit the host set for itself at the second; that limit was meant for rounds of suggestions and did not tell a must-fix apart. The owner is told so with the merge question, which stays his)
**After**: findings
**Decision**: address

The Integrated Review at `302f4f265` kept one must-fix: the Create pointer (`SKILL.md:309`) fires only on entering Create, so the rules for an abandoned Create (`references/create.md:6-7` and `:32-33`) are not reached when they apply. It is the fifth rule found unreachable after the move. Direction: widen the trigger to name the moment, and do the same for every rule in the three mode files (and any other reference file) whose only route at a later, nameable moment is the re-read sentence; the mode pointers sit past byte 22,000, so the two pinned pointers are not touched. One fresh-agent question on the abandoned Create.

## Implementation
**Status**: complete
**When**: 2026-12-17 13:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #772 at `1ef70f72a`
**Addressed**: Integrated Review at `302f4f265` (2026-12-17 13:46 -05:00)
**Commits**: 57ddcfd5b (pointer triggers and additions rows, box checked), 2c09678c2 (set E questions and key), 1ef70f72a (set E runs and verdicts)

### Actions
- [x] The Create pointer now names the moment Create is abandoned, and its topics add what is undone when Create is abandoned — `.claude/skills/design-discussion/SKILL.md:309`, `carve-design-discussion/additions.txt:15`
- [x] The class (a rule whose only route at a later moment was the re-read sentence): the Carve, needs-register and anchor-checks triggers were widened as well. Each changed pointer and its additions.txt row match — `SKILL.md:265,308,309,310`

### Moments past each pointer's first trigger
| File and line | Moment, in the moved text's words | Trigger before | Trigger after, or covered by |
|---|---|---|---|
| create.md:6-7, 31-33 | an uncommitted review draft "rejected or abandoned"; "If Create is abandoned before its drafts merge" | On entering Create | added: "when Create is abandoned" |
| create.md:28-31 | "A resumed Create" | On entering Create | added: "when a Create is resumed" |
| create.md:35-61 | step 4 Review (rounds, the notes read when the viewer exits), step 5 Landing check after "Commit the drafts" | On entering Create | added: "at each of its steps through the landing check" |
| carve.md:86-133 | steps 2-3 (the part's files, the parent), step 4 Landing check after the commits | On entering Carve | added: "and at each of its steps through the landing check" (the landing was also reached from SKILL.md:232) |
| needs-register.md:23-43 | step 4 agree the structure, step 5 walk each group, step 6 log, then rewrite, over later rounds | When a design has outgrown one reading (Step 5) | added: "and at each of its steps through the rewrite" |
| anchor-checks.md:136-145 | "The drafts' worktree", made after the anchor issue is opened | before the anchor issue is asked about or offered | added: "and before the drafts' worktree is made" |
| anchor-checks.md:146-160 | where the drafts are written; document paths in the drafts | (as above) | covered by the writes pointer's "Before each tracked write" (writes.md:67,73,83,109 name anchor-checks.md) |
| anchor-checks.md:8-50 | the anchor issue offered again before the session ends (SKILL.md:307) | (as above) | covered by "before the anchor issue is asked about or offered" |
| documents.md:33-50 | recording a place the user confirms, then `doc` again | To find the level's documents | covered by "To find the level's documents" (the same moment); in Create by create.md:23 |
| resume.md | on resuming only | When the user comes back ... | covered by its own trigger; no later moment |
| writes.md:93-118 | each later decision; after each draft commit the push offer | Before each tracked write, at every ending, ... | covered by "Before each tracked write" and "at every ending" |
| record.md:172-182, 215 | state file at each write; at the discussion's end; second pass on a prune or shelve landing | Before the record is first mentioned or read, at every ending, ... | covered by "at every ending" (SKILL.md:212: prune and shelve are endings) and via writes.md:97 at each decision |

### Changed pointer lines (SKILL.md)
- `:265` For a level of a project or a part of one, before the anchor issue is asked about or offered and before the drafts' worktree is made, read `references/anchor-checks.md` ...
- `:308` On entering Carve, and at each of its steps through the landing check, read `references/carve.md` ...
- `:309` On entering Create, at each of its steps through the landing check, when a Create is resumed, and when Create is abandoned, read `references/create.md` ...; it holds the inventory, the branch, the recorded place, the review of drafts, the landing check, what is undone when Create is abandoned, and the limits at a root that is not a git repository.
- `:310` When a design has outgrown one reading (Step 5), and at each of its steps through the rewrite, read `references/needs-register.md` ...

### Bytes
The entry file is 22,939 bytes and 319 lines, inside the 23,000 budget, so the budget is unchanged. The pinned pointer ends are unchanged at 16,978 (writes) and 17,497 (record).

### Checks
- `skill_carve_check.sh --old origin/main --skill design-discussion --rewrites rewrites.tsv --additions additions.txt`: `skill_carve_check: every line accounted for` (exit 0)
- `test_skill_paths.sh`: `test_skill_paths: 419 passed, 0 failed`
- `test_skill_size.sh`: `test_skill_size: 12 passed, 0 failed`

### Fresh-agent check (set E, `runs/verdicts.md` fifth run)
Questions E1-E6 and their key were committed at `2c09678c2` before the runs. Three fresh agents were given only the entry file at `57ddcfd5b`. Every question meets the key in 3 of 3 runs, so none blocks. Two findings are reported and do not block: in E1 run 1 lists the drafts' worktree among what is undone; in E6 no run names the package-worktree command from the entry file alone.

## Local Review
**Status**: complete
**When**: 2026-12-17 13:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #772 at `30d27ceb5`
**Depth**: Deep (reason: whole diff 53 files +3711/-723, skill and test-enforcement files; weight on the fix `302f4f265..HEAD`)
**Must-fix**: 1 | **Suggestions**: 4

Four triggers. Each moment is taken from a rule in its file and names a moment only. Carve "at each of its steps through the landing check": carve.md steps 1-4, step 4 is the landing check. Create "at each of its steps through the landing check": create.md steps 1-5. Step 6 is a set of limits, reached through steps 4-5 and the read of the whole file. "When a Create is resumed" is create.md:28-31. "When Create is abandoned" is create.md:6-7 and :31-33. Needs register "at each of its steps through the rewrite": steps 1-6, and step 6 is "Log, then rewrite". Anchor checks "before the drafts' worktree is made": anchor-checks.md:136-145, also hit on resume.md:13's `worktree=none`. No pointer is too long for its trigger to be acted on. Each additions.txt row matches its line (the carve check passes). One topic noun is inaccurate (the must-fix below).

Class: tested rule by rule on create.md, carve.md and needs-register.md, and sampled on the other five. No rule is left at must-fix level whose only route at a nameable later moment is the re-read sentence. Three reaches are weaker; see the suggestions.

Set E: the key is true to main (lines 232-241, 721-724, 761, 782-787, 808-815, 861-877 checked). The verdicts follow from the saved answers. 2c09678c2 (13:51:05) comes before 1ef70f72a (13:52:19). E6 is not a pointer acting in place of its file: a pointer must not hold the command. E1 does not act in place of its file either, since every run read create.md first and gated each change on a yes. But its topic noun "what is undone" states that the settings are undone, and runs 1 and 2 echoed "undo". Run 1 added the worktree.

Nothing ahead of the pins changed. The hunks are at SKILL.md:265 and :308-310. The pin prints (16978, 17497). Line 261 starts at byte 17,499 and Step 0 at 17,568. "What this is not" starts at 22,537.

Description: every figure checks out at this head (319 lines and 22,939 bytes; 61 under budget; 45,309 bytes in 8 files; 50 rewrites, 24 additions, 8 pointers; 419/24/12; 3 bytes before 17,500; 2 of 3 runs said "undo"). It will need updating once the must-fix lands.

Cross-model: codex completed. It raised 1 must-fix: the roadmap limit at byte 17,499 is past the 17,500 cut. The description states this, it was accepted in earlier rounds, and the rule sat at line 698 on main, so it is not re-opened. Its 4 suggestions were all closed earlier with reasons. Gemini failed (headless tool denial, empty response). Claude adversarial ran: no must-fix, the same topic-noun point as a suggestion, plus the reaches below.

Run here: test_skill_paths 419 passed, 0 failed; test_skill_size 12 passed, 0 failed; test_skill_carve_check 24 passed, 0 failed; check_design_anchors.sh exit 0. The carve check (`--old origin/main`, rewrites.tsv, additions.txt) prints "every line accounted for", exit 0.

### Findings
- [x] (must-fix) The Create pointer's topic "what is undone when Create is abandoned" is inaccurate. create.md removes only an uncommitted draft (:6-7) and offers to unset each recorded setting, each on its own yes (:31-33); nothing else is undone. Set E runs 1 and 2 echoed "undo", and run 1 added the drafts' worktree. Fix: replace it with topic nouns that carry no claim, e.g. "the draft and the settings of an abandoned Create". Make the same change in additions.txt:15, re-run the carve check and the three suites, and update the description's "undo" bullet — `.claude/skills/design-discussion/SKILL.md:309`
- [x] (suggestion) A reasons.md merge conflict ("resolve the merge conflict by keeping both") is reached only through the record pointer's "the branch merges". resume.md's `--ff-only` step does not cite record.md for a conflict — `.claude/skills/design-discussion/references/record.md:18` (deferred: the merge is the moment the reasons.md conflict rule applies, and the record pointer names that moment ("the branch merges"))
- [x] (suggestion) On a resumed Create, the documents lookup's exit 1 for a recorded but undrafted setting says "ask where they are". It does not cite create.md step 3, which says to go on from the branch's drafts — `.claude/skills/design-discussion/references/documents.md:97` (deferred: the old file had no citation of create.md step 3 at this place; adding one is new text, which a text move does not do; the Create pointer now fires at each of Create's steps and on resume, which is the route; noted for the skill's trial review (issue 370))
- [x] (suggestion) writes.md says a draft and its reasons.md entry are committed together. It does not cite the needs register's one exception (the entry comes first), which is reached only through the needs-register trigger — `.claude/skills/design-discussion/references/writes.md:77` (deferred: the old file had no citation of the needs register's entry-before-draft exception here; adding one is new text, which a text move does not do; the needs-register pointer fires at each of its steps, which is the route; noted for the skill's trial review (issue 370))
- [x] (suggestion) The description says "the triage of that review found a fifth". That review raised it as a suggestion (its finding 5), and the triage raised it to a must-fix. Saying so would be exact — PR #772 body (deferred: handled by the host, who corrects PR #772's description; the PR was not edited in this pass)

## Implementation
**Status**: complete
**When**: 2026-12-17 13:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #772 at `7ea6c1866`
**Addressed**: Local Review at `30d27ceb5` (2026-12-17 13:56 -05:00)
**Commits**: 7ea6c1866

### Actions
- [x] (must-fix) The Create pointer's topic list now reads "the draft and the settings of an abandoned Create" in place of "what is undone when Create is abandoned"; the same change in the pointer's row of `additions.txt` (row 15); nothing else in the line changed. The wording is the host's own, given in the handoff. Entry file 22,949 bytes (budget 23,000); the pinned pointer ends are still 16,978 and 17,497 — `.claude/skills/design-discussion/SKILL.md:309`
- [x] (suggestion) reasons.md merge conflict reached through "the branch merges" — `.claude/skills/design-discussion/references/record.md:18` (deferred: the merge is the moment the rule applies, and the record pointer names that moment)
- [x] (suggestion) resumed Create, lookup exit 1 does not cite create.md step 3 — `.claude/skills/design-discussion/references/documents.md:97` (deferred: the old file had no such citation; adding one is new text, which a text move does not do; the Create pointer fires at each of its steps, which is the route; noted for the skill's trial review, issue 370)
- [x] (suggestion) writes.md does not cite the needs register's entry-before-draft exception — `.claude/skills/design-discussion/references/writes.md:77` (deferred: the old file had no such citation; adding one is new text; the needs-register pointer fires at each of its steps, which is the route; noted for issue 370)
- [x] (suggestion) description's "found" for the fifth fault — PR #772 body (deferred: handled by the host, who corrects the description; the PR was not edited in this pass)

### Checks
- `bash .agent/scripts/tests/test_skill_paths.sh`: test_skill_paths: 419 passed, 0 failed (pin line: "the writes.md and record.md pointers end by byte 17500 (16978, 17497)")
- `bash .agent/scripts/tests/test_skill_size.sh`: test_skill_size: 12 passed, 0 failed
- `bash .agent/scripts/tests/test_skill_carve_check.sh`: test_skill_carve_check: 24 passed, 0 failed
- `skill_carve_check.sh --old origin/main --skill design-discussion --rewrites rewrites.tsv --additions additions.txt`: skill_carve_check: every line accounted for (50 rewrites, 24 additions, 8 pointers)
- Not run: the fresh-agent checks (the host decides); no push.

## Local Review
**Status**: complete
**When**: 2026-12-17 14:01 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #772 at `108fe5cdc`
**Depth**: Deep (reason: whole diff 53 files, skill and test-enforcement files; a narrow check of the fix `d192dd1e6..HEAD` per handoff)
**Must-fix**: 0 | **Suggestions**: 1

The fix diff `d192dd1e6..HEAD` (outside progress.md) is the one pointer line, `SKILL.md:309`, and its `additions.txt` row 15; the row matches the line byte for byte. "the draft and the settings of an abandoned Create" names the two things create.md says of an abandoned Create (an uncommitted draft removed, :6-7; an offer to unset each recorded setting, on its own yes, :31-33), makes no claim, and gives nothing to act on in place of the file. The line still reads as one sentence: trigger, the read, "it holds" and a noun list.

The four suggestions left carry reasons that hold: record.md:18 is reached at "the branch merges", which the record pointer (SKILL.md:260) names; the documents.md and writes.md citations would be new text in a text move, and the Create and needs-register pointers now fire at each step (the line numbers 97 and 77 in those boxes are stale: the files are 61 lines and the rule is writes.md:36, documents.md:38; the reasons are unaffected); the description now says the review raised the fifth as a suggestion and its triage made it a must-fix.

Description at this head: 319 lines and 22,949 bytes, 51 under the 23,000 budget, checked; it says the abandoned-Create runs were on the earlier words and not repeated; the pin ends (16,978, 17,497) and 419/24/12 match. No false or stale statement found.

Cross-model: codex completed with 2 must-fix and 3 suggestions, all closed earlier with reasons (symlinks and wc -l, progress.md:888-890; the `--old` option terminator, :530; unquoted commands in a pointer, :683; the cut runs on an earlier file, stated in the description), so none is re-opened. Gemini failed (headless tool denial, empty response). Claude adversarial: no must-fix, the suggestion below.

Run here: test_skill_paths: 419 passed, 0 failed; test_skill_size: 12 passed, 0 failed; test_skill_carve_check: 24 passed, 0 failed; `skill_carve_check.sh --old origin/main --skill design-discussion --rewrites rewrites.tsv --additions additions.txt`: "every line accounted for" (50 rewrites, 24 additions, 8 pointers), exit 0.

### Findings
- [ ] (suggestion) "the draft" is singular where Create may draft a design and a roadmap; "the drafts" would match "the settings" and create.md:6's general rule — `.claude/skills/design-discussion/SKILL.md:309`

## Integrated Review
**Status**: complete
**When**: 2026-12-17 14:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #772 at `d7f4a2d93`
**Sources**: 2 (Local Review @ `108fe5cdc` (covers `d7f4a2d93` via bookkeeping), the pull request description; earlier entries read for their boxes)
**Cross-source confirmations**: 0
**CI**: none

GitHub side at the head: 0 reviews, 0 conversation comments, 0 check-runs. `108fe5cdc..d7f4a2d93` touches only this file. Earlier open boxes: the stale entries the helper lists (`304c70a`, `ad99df4`, `3fb4337`, `36ae415`) were each decided by the Integrated Review after them (at `7ed03728b`, `29248a162`, `a78acc351`, `4c45001e2`); every box of the Local Review @ `30d27ceb5` is checked, the four suggestions deferred with reasons in the Implementation @ `7ea6c1866`. None is open. Run at the head: `test_skill_paths.sh` 419 passed, 0 failed; `test_skill_size.sh` 12 passed, 0 failed; `test_skill_carve_check.sh` 24 passed, 0 failed; the carve check against `origin/main` prints "every line accounted for".

The wrong line citations in the boxes of the Local Review @ `30d27ceb5` and the Implementation @ `7ea6c1866` (`documents.md:97`, `writes.md:77`; the rules are at `documents.md:38` and `writes.md:36`) stay as written: those entries are a record. The deferral reasons do not depend on the line numbers, so nothing on this pull request follows. Those two deferrals say "noted for the skill's trial review (issue 370)", but issue 370 (the design-discussion skill's trial record, open) has no comment about them; whoever carries them there should cite `documents.md:38` and `writes.md:36`.

The description matches the head: 319 lines and 22,949 bytes, 51 under the 23,000 budget; 45,309 bytes in 8 reference files; 50 rewrites, 24 additions, 8 pointers; 419/24/12 passed; no CI.

### Findings
None open.

### False positives
- (Local Review @ `108fe5cdc`) "the draft" in the Create pointer (`SKILL.md:309`, `additions.txt:15`) should be "the drafts" — the pointer's word is the moved rule's own: `create.md:6-7` says "an uncommitted review draft (step 4) that is rejected or abandoned is removed", singular, a rule applied to each draft; the review's reason ("create.md:6's general rule") points to that same singular. The topic list makes no claim and names no count, and the pointer sends the agent to read `create.md`, where each draft's rule is stated, so the singular cannot send an agent wrong.

## Checkpoint
**Status**: complete
**When**: 2026-12-17 15:16 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

The owner chose "Merge (Recommended)" for pull request 772 at the merge dialog, shown: nothing lost in the move; five rules found unreachable after it and fixed, the last review and triage clean; the entry file full (3 bytes ahead of the pinned pointers, 51 under budget); no real design session run on the carved skill and no CI. The cold read (Codex) ran once for this pull request, before the question. Reviews re-fetched before this entry: none on GitHub. Issue 258 stays open for the other large skills.
