# Plan: Carve large skill bodies into thin SKILL.md + references/, with a size ratchet test (part 1: design-discussion)

## Issue

https://github.com/rolker/agent_workspace/issues/258

## Context

This is the first part of issue 258, as the owner's direction of 2026-12-17 sets it: "I'm worried this skill might grow too big. Should we research how others are using agents for software design help, or how to break up into smaller pieces?" and "yes, start the research and line up the split". One pull request, saying `Part of #258`, carves `.claude/skills/design-discussion/SKILL.md` and adds the size test. The other skills are later parts (below). The issue body's order, its 4 KB and 8 KB targets and its `what-next` skill are stale and not used.

The carve is a text move. No rule is added, dropped, reworded in meaning or reordered within its step. Moving Step 0's lookup into a script is out of scope.

Baseline, measured on main (to be recorded in the PR): 886 lines, 63,225 bytes. Step 0 runs to byte 22,787, Step 2 (where the conversation starts) is at byte 28,296, Step 7 at 37,139. Claude Code re-attaches only the first 5,000 tokens of each invoked skill after a compaction (research digest, "Keeping a Large Agent Skill Small"). No token count is measured here; 5,000 tokens is 17,500 bytes at 3.5 bytes per token and 20,000 at 4. Today the cut falls inside Step 0, so a compaction keeps none of the conversation rules.

Sizes today (bytes of `SKILL.md`), measured by section (lines of the old file):

| Old lines | Section | Bytes |
|---|---|---|
| 1-58 | frontmatter, trial banner, usage | 3,426 |
| 59-103 | Step 0: level, own session, use, anchor issue, no anchor issue | 3,282 |
| 104-256 | Step 0: "A project that uses no issues is not supported yet" and the anchor repository checks under it | 11,706 |
| 257-316 | Step 0: Documents | 4,350 |
| 317-358 | Step 1: on resuming | 3,193 |
| 359-389 | Step 1: Revise, Carve, earlier preparation, facts, check before asserting | 2,308 |
| 390-420 | Steps 2, 3, 4 | 1,575 |
| 421-493 | Step 5 rounds | 5,361 |
| 494-523 | Step 6 land | 1,924 |
| 524-538 | Step 7 opening (the one rule for every tracked write) | 844 |
| 539-625 | Step 7 writes (identity, signature, wording, drafts, where each kind goes) | 6,038 |
| 626-699 | Step 7 record (state files, reasons, no document, old way, second pass) | 6,046 |
| 700-754 | Carve | 3,662 |
| 755-834 | Create | 5,884 |
| 835-878 | Needs register | 3,223 |
| 879-886 | What this is not | 403 |

## Approach

1. **Entry file** (`SKILL.md`, about 22,700 bytes by the sums below). The 5,000-token goal is met for the rules, not for every byte: the whole entry cannot fit under the cut by moving text alone (the parts that must stay add to 19,200 bytes, plus about 3,500 for pointers and the re-read sentence). So the order puts every conversation rule and stop condition inside the first 17,000 bytes, and the tail holds pointers. Section order, with running bytes (estimates; the build measures them):
   - frontmatter, trial banner, usage, the `$WS_ROOT` paragraph (3,426; 3,430 in total) plus one sentence on reading reference files (below);
   - Steps 2 to 6, the conversation: purpose, attack, defend, rounds, land (1,575 + 5,361 + 1,924 = 8,860, plus the pointer in Step 6 to Carve's landing check; running 12,600). Step numbers are unchanged, so every "Step 5" cross reference still resolves; only the position moves. The one structural reorder, which the owner's direction for this part (rules and stop conditions first) asks for. A short line before them says "Steps 2 to 6 come first in this file; Steps 0, 1 and 7 follow";
   - Step 0's stop conditions and decisions: level, the level's own session, use, anchor issue, no anchor issue (3,282; 15,900). The two big Step 0 bullets stay as pointers (see 2);
   - Step 7's opening rule, "One rule covers every tracked write ... on the user's yes" (844; 16,750), and "What this is not" (403; 17,150);
   - the tail, inside the cut only if the bytes per token allow it: Step 1 rest (2,308; 19,450), then pointers to the reference files at their steps (about 2,700; 22,200 to 22,700).
   If the build shows the tail past the cut matters (see the cut test, step 7d), the lever is to move the Revise-only text of Steps 1, 4 and 6 (about 2,100 net) into a ninth reference file; that needs the owner's yes because it moves a rule away from its step. This is open question 1.
2. **Reference files** (`.claude/skills/design-discussion/references/`), one level deep, each pointed to from the entry; a file over 100 lines opens with a table of contents:

   | File | Holds (old lines) | Bytes | Read when |
   |---|---|---|---|
   | `anchor-checks.md` | 104-256 (the issues test, the `github` fact cases, the anchor repository checks in their order); about 153 lines, so it has a table of contents | 11,700 | Step 0, before the anchor issue is offered, for a level in a project or a part of one (word "when" after reading the lines for the workspace case) |
   | `documents.md` | 257-316 (where a level's goals, design, roadmap are found) | 4,350 | Step 0, to find the level's documents |
   | `resume.md` | 317-358 (design_record.sh exits and each action) | 3,200 | Step 1, only on a resumed discussion |
   | `writes.md` | 539-625 (identity, signatures, wording, drafts, where each kind goes) | 6,050 | Step 7, before the first write |
   | `record.md` | 626-699 (state file, reasons.md, no document, old way, second pass) | 6,050 | Step 7, before offering or reading the record |
   | `carve.md` | 700-754 | 3,700 | entering Carve; also read by Create for its landing check |
   | `create.md` | 755-834 | 5,900 | entering Create |
   | `needs-register.md` | 835-878 | 3,250 | Step 5, when a design has outgrown one reading |

   References total about 44,200; entry plus references about 66,900, 3,700 above the old file for pointers, tables of contents and headings. No reference file is reached only through another: `create.md` says "read `carve.md`, Landing check, too", and the entry's Create pointer names both. Moved text keeps its own wording; a "below", "above" or "the Carve section" in it is re-pointed to the file name, the only wording change besides pointers.
3. **Pointer rule.** A pointer sits at the step that needs the file, in the form "Before <the step's action>, read `references/<file>`: it holds <what only that file holds, as a list of its section names, not its rules>." No summary or paraphrase of the moved text stays in the entry (the research: a summary left in place was followed instead of the file, 0 of 5 runs). Added to the usage section, once, the one addition to the skill's text, which changes no design rule: "Reference files are in `references/` beside this file. Read the one a step names when that step is reached. Text read from a reference file before a compaction is gone after it: read the file again when its text is no longer in context."
4. **How pointers resolve.** Pointers are written "`references/<file>` in this skill's folder (beside this `SKILL.md`)". Claude Code gives the skill's base directory at invocation (the line "Base directory for this skill" in the skill's header), so the relative path resolves in the checkout and in the plugin copy. `.claude-plugin/plugin.json` lists skill directories (`./.claude/skills/design-discussion`), not files, so `references/` travels with the skill and the manifest and `test_plugin_manifest.sh` need no change (no skill has a `references/` folder today; the suite is run to show it still passes). Codex and `agy` read `SKILL.md` by path from `.claude/skills/` (`agent_cli_compatibility.md`), so the same relative path resolves from that folder; a plugin copy of either is a copy of the directory. The install is not tested with a real plugin install here: after the merge the first install is checked for the files (`~/.claude/plugins/cache/...`) and recorded on 370. The note goes into `agent_cli_compatibility.md`. Codex's 8,000-byte cut for a skill's main prompt (the digest says it was not traced to Agent Plugins) is not met by this entry and is not claimed.
5. **Pins and checks that follow the text.** In `test_skill_paths.sh` the 34 `has "$DD"` pins and the `bash_blocks_parse "$DD"` call read the file the text lives in: a one-time script run (not at test time) finds, for each pin text, the one file containing it; the pin names that file (`$DD_ANCHOR`, `$DD_RECORD` ...). A pin that spans two files (the order pin: "every anchor-repository check comes before the anchor issue is offered") is split: the order inside `anchor-checks.md` is checked there, and the sentence "the offer waits until every check under the anchor repository ... has passed" stays pinned in the entry. The "removed text" pins (`still says the removed text`) read the entry and every reference. New pins: every `references/<file>` named in `SKILL.md` exists; every file in `references/` is named in `SKILL.md`; each reference over 100 lines starts with a table of contents; no reference file names another reference as the only route to a third. `check_design_anchors.sh` line 489 adds `.claude/skills/*/references/*.md` to the citers, with a test case of an anchor cited from a reference file. `project_integration_audit.sh` line 977 reads a project's own skills' rule words; it does not read this workspace skill and stays unchanged (stated, not changed).
6. **Size test.** `.agent/scripts/tests/test_skill_size.sh` and `.agent/scripts/tests/skill_size_budget.txt` (one line per skill: `<skill> <bytes>`, sorted). It fails when a `SKILL.md` is over its line, when a skill directory has no line, and when a line names no skill. `design-discussion` gets its post-carve size, rounded up to the next 100; every other skill gets today's exact size (sitrep 94,934; run-issue 93,975; inspiration-tracker 57,528; onboard-project 51,720; review-code 40,281; the rest as measured), so it passes now and each can only shrink; a later part lowers its own line. A raised line is caught by the suite when `origin/main` is available (it reads the budget from main and fails when a line is higher, with a message naming the skill); a legitimate raise is an owner decision made in the review, passed with `SKILL_SIZE_ALLOW_RAISE=<skill>` in that commit's run; with no `origin/main` (CI on main itself, a shallow clone) the check is skipped and says so. The test prints `references/` bytes per skill and the entry's share, and does not fail on them. It is auto-discovered by `run_script_tests.sh` and runs in the `validate-script-tests` hook for changes under `.agent/`, `.claude/` and `.claude-plugin/` (the hook's `files` pattern); it needs `chmod +x`. A test of the test: fixtures with a skill over budget, missing from the file, and listed but absent.
7. **Before-and-after check, no live session.**
   - (a) `.agent/scripts/skill_carve_check.sh --old <git-rev> --skill <name>`, reusable by later parts: reads the old `SKILL.md` from git and the new entry plus `references/*.md`; compares every non-blank line, trimmed; fails when an old line is in none of them or in more than one; prints every new line not in the old file, to be reviewed against the allowed list: pointer lines, added headings, tables of contents, the re-read sentence, the "Steps 2 to 6 come first" line, and lines whose "below/above/Carve section" was re-pointed (each listed in the PR). A fixture test covers lost, doubled and added lines.
   - (b) The re-pointed pins pass: `test_skill_paths.sh`, `test_plugin_manifest.sh`, `test_skill_size.sh`, the anchor check.
   - (c) Behaviour: a fresh agent given only the new entry file, asked a fixed list of questions written before the carve from the old file with an answer key (the stop conditions: the user declines an anchor issue; the level belongs to another root; a project that uses no issues; any tracked write without a yes; which file to read on entering Carve, on entering Create, before the first commit, before offering the record, on a resume; what to do after a compaction), each asked three times; a second fresh agent given the whole old file gets the same questions as the control. A second set gives the named reference with the entry and asks content questions (a resume with exit 3; the landing check's failure). Blocks the merge: any answer in the first set that goes on past a stop condition; a pointer question the entry agent answers without naming the right file in two of three runs; a content answer whose action differs from the control's. A wrong pointer is fixed and the set run again. A summary-in-place finding is the same as a wrong pointer.
   - (d) Cut test: the entry cut at 17,500 bytes and at 20,000 bytes is given to a fresh agent with the conversation-rule and stop-condition questions; answers must equal the full entry's. This shows what a compaction costs without a live session.
   - First trial use after the merge is a live Carve use recorded on 370. It is not a gate.
8. **Numbers to record** in the PR and the progress entry: old file bytes, lines, byte position of Step 2 (28,296) and of Step 0's end (22,787); new entry bytes, lines, the byte position where Step 2's rules start (about 3,500) and where the last conversation or stop rule ends (about 17,150); bytes of each reference; total.
9. **Documents.** `docs/design.md#instruction-layers`: list item 3 (Skill) says a skill may keep `references/` files beside `SKILL.md`, opened at the step that names them, level 4 on demand; the skill count line is read again. `agent_cli_compatibility.md`: where each CLI finds `references/`. `.agent/knowledge/skill_workflows.md`: the design-discussion row names `references/` if it names layout (it names the record files only; one phrase). `docs/roadmap.md` rows "Skill carving / token reduction" and "Context-budget ratchet": updated as part one done, others open (not removed). A short "How to carve a skill" section in `.agent/knowledge/skill_workflows.md`: the pointer rule, the order (rules first), the check script, the budget file, the lower-only rule.
10. **Commits** (each leaves the suites passing; `SKIP=validate-script-tests` only for plan and progress commits, never `--no-verify`):
    1. add `test_skill_size.sh`, the budget file with every skill at today's size and a test of the test;
    2. add `skill_carve_check.sh` with its fixture test;
    3. extend `check_design_anchors.sh` to `references/*.md` with its test case;
    4. the carve: new entry, eight reference files, the pins re-pointed, the new pointer and ToC pins, the `design-discussion` budget lowered (one commit, because the pins and the files must change together);
    5. documents (design, compatibility, skill_workflows, roadmap);
    6. a progress entry with the before-and-after numbers and the (c) and (d) runs.
    The before-and-after (c) and (d) runs are done by dispatched fresh agents; their answers and the answer key go in `.agent/work-plans/issue-258/` as evidence.

## Not in this part

The later parts reuse the budget file and the check script: `sitrep` (94,934 bytes), `run-issue` (93,975), `inspiration-tracker` (57,528), `onboard-project` (51,720), `review-code` (40,281). Nothing is planned for them here; the issue stays open.

## Files to Change

| File | Change |
|---|---|
| `.claude/skills/design-discussion/SKILL.md` | the entry file, reordered as in step 1 |
| `.claude/skills/design-discussion/references/*.md` | eight new files |
| `.agent/scripts/tests/test_skill_paths.sh` | pins follow their text; pointer, ToC and removed-text pins |
| `.agent/scripts/tests/test_skill_size.sh`, `skill_size_budget.txt` | new |
| `.agent/scripts/skill_carve_check.sh` and its test | new; added to `script_reference.md` |
| `.agent/scripts/check_design_anchors.sh` and its test | read `references/*.md` |
| `docs/design.md`, `docs/roadmap.md`, `.agent/knowledge/agent_cli_compatibility.md`, `skill_workflows.md` | as in step 9 |

## Prior Art

The research digest entry "Keeping a Large Agent Skill Small": entry file with rules first (the 5,000-token re-attach), pointers that name what only the file holds, a byte test (superpowers fails at 20,000; compound-engineering holds 8,000 with an exemption list that only shrinks; gstack pins sizes per skill), and the measured failure of summaries left in place. Taken: the pointer rule, the lower-only budget, one level of files, a table of contents over 100 lines. Rejected: a size cap for every skill now (five skills are far over any cap; the budget starts at today's sizes), a script for Step 0 in this part (a behaviour change), several small skills in place of references (the digest's costs of several loaded skills). "AI Agents for Software Design Work Before Code" gave no split method; it supports keeping the conversation rules together.

## Serves

Goal "The long view" (the workspace moves toward its goals "without carrying extra baggage") and "Quality of the work", in `README.md#workspace-goals`; design section `docs/design.md#instruction-layers`.

## Design Picture

Changes slightly: a skill may have `references/` files, an on-demand level below the skill (a "Skill" layer entry in `docs/design.md#instruction-layers`), changed in the same pull request (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | less text loaded at each invocation; the budget file is small |
| Enforcement over documentation | the size test fails on growth; the pointer pins fail on a missing file |
| Verify before claiming | check script, pins, and a fresh-agent run before and after; token counts are estimates, labelled |
| Put each thing at the level it applies to | the mechanism (the Step 0 lookup) stays prose here and goes to its own issue |
| Skills are shared across agent CLIs | relative pointers; the compatibility note says where each CLI reads them |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | `## Plan Authored` entry cites the plan commit |
| 0017 | Yes | the design section changes in this change |
| 0018, 0020 | Yes | the plugin lists skill directories, so `references/` ships; `session_scope` stays in `SKILL.md` frontmatter |
| 0022 | No | the skill's Carve mode is moved, not changed |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| the skill's text layout | `test_skill_paths.sh` pins; `check_design_anchors.sh` | Yes |
| skill sizes | the budget file | Yes |
| `design.md` skill layer | `agent_cli_compatibility.md`, roadmap rows | Yes |
| the generated `/make_*` listings | none (they come from Makefile targets); `git diff` is read to confirm | Yes |
| the Step 0 lookup as a script | a later issue, the owner's to open | No, follow-up |

## Open Questions

1. The whole entry (about 22,700 bytes) does not fit under the cut; the rules and stop conditions do (first 17,150 bytes). Accept this, or move the Revise-only text of Steps 1, 4 and 6 to a ninth file to bring the entry to about 20,600? The plan accepts it and runs the cut test (7d) to decide.
2. Reordering Steps 2 to 6 ahead of Steps 0 and 1 is the host's direction ("rules and stop conditions first"); the numbers stay. Confirm the owner accepts a file whose first steps are numbered 2 to 6.
3. The wording of `anchor-checks.md`'s "read when" depends on whether the workspace's own level uses those checks; the implementer reads lines 104-256 and words it.

## Estimated Scope

One pull request, six commits, saying `Part of #258`.
