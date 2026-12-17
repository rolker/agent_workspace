# Plan: Carve large skill bodies into thin SKILL.md + references/, with a size ratchet test (part 1: design-discussion)

## Issue

https://github.com/rolker/agent_workspace/issues/258

## Context

This is the first part of issue 258, as the owner's direction of 2026-12-17 sets it: "I'm worried this skill might grow too big. Should we research how others are using agents for software design help, or how to break up into smaller pieces?" and "yes, start the research and line up the split". One pull request, saying `Part of #258`, carves `.claude/skills/design-discussion/SKILL.md` and adds the size test. The other skills are later parts (below). The issue body's order, its 4 KB and 8 KB targets and its `what-next` skill are stale and not used.

The carve is a text move. No rule is added, dropped, reworded in meaning or reordered within its step. Moving Step 0's lookup into a script is out of scope.

Baseline, measured on main with `grep -b` (to be recorded in the PR): 886 lines, 63,225 bytes. Step 0 ends and Step 1 starts at byte 22,764, Step 2 at 28,265, Step 7 at 37,125. Claude Code re-attaches only the first 5,000 tokens of each invoked skill after a compaction (research digest, "Keeping a Large Agent Skill Small"). No token count is measured: 5,000 tokens is 17,500 bytes at 3.5 bytes per token and 20,000 at 4. Both cuts are tested (step 8d). Today the cut falls inside Step 0, so a compaction keeps none of the conversation rules.

Sections of the old file (old lines, bytes; the ranges cover lines 1-886 with no gap):

| Old lines | Section | Bytes |
|---|---|---|
| 1-58 | frontmatter, trial banner, usage | 3,426 |
| 59-103 | Step 0: level, own session, use, anchor issue, no anchor issue | 3,282 |
| 104-256 | Step 0: the no-issues project and the anchor repository checks | 11,706 |
| 257-316 | Step 0: Documents | 4,350 |
| 317-358 | Step 1: on resuming | 3,193 |
| 359-389 | Step 1: Revise, Carve, earlier preparation, notes, look facts up, check before asserting | 2,308 |
| 390-523 | Steps 2 to 6 | 8,860 |
| 524-538 | Step 7 opening (the one rule for every tracked write) | 844 |
| 539-567, 572-625 | Step 7 writes (identity, signature, drafts, push, where each kind goes) | 1,778 + 3,978 |
| 568-571 | Step 7 Wording bullet | 282 |
| 626-699 | Step 7 record | 6,046 |
| 700-754 | Carve | 3,662 |
| 755-834 | Create | 5,884 |
| 835-878 | Needs register | 3,223 |
| 879-886 | What this is not | 403 |

## Approach

1. Entry file. `SKILL.md` becomes about 21,100 bytes (a mock built from the old line ranges plus draft pointers measured 21,068; the build measures the real figure). The whole entry cannot fit under the cut by moving text alone: what must stay is 3,426 + 2,308 + 8,860 + 844 + 282 + 3,282 + 403 = 19,405 bytes before pointers. The order of the file, with the byte at which each block starts in the mock:

   | Block | Starts at byte |
   |---|---|
   | frontmatter, banner, usage, the re-read sentence | 0 |
   | Order of work (the list, below) | 3,665 |
   | `## Steps`, Step 1 (a pointer to `resume.md`, then lines 359-389: the facts rules at 5,932 to 6,600) | 4,025 |
   | Steps 2 to 6 | 6,620 |
   | Step 7: opening, Wording bullet, the `writes.md` and `record.md` pointers | 15,481 |
   | Step 0: level (17,018), own session (17,341), use (18,081), anchor issue (19,056), no anchor issue (19,795), two pointers (20,249) | 16,977 |
   | What this is not | 20,665 |

   Two block moves inside the entry file (neither moves a rule out of its step): Step 1 and Steps 2 to 6 come ahead of Step 0, and Step 7's opening, with its Wording bullet, comes ahead of Step 0. Step numbers stay, so every "Step 5" cross reference still resolves. The reason: the rules a session needs mid-discussion go inside the cut, and Step 0 runs once at session start, when the whole file is in context. The one change of order inside Step 7 is the Wording bullet, which moves from after "Every comment is signed" up beside the opening (the PR lists it for the owner). "What this is not" stays last, as in the old file.

   The claim, as it is: the first 17,500 bytes hold the order of work, Step 1 (every rule of it except the resume procedure), Steps 2 to 6, and Step 7's opening rule, Wording bullet and pointers (the last rule inside the cut is the pointer to `record.md`, ending at byte 16,967), then the first bullet of Step 0 (Level, ending at 17,341). They hold:

   - inside the cut at either bytes-per-token figure: look facts up yourself (5,932) and check before asserting (6,187), which Step 5 cites at every claim, so no move of Step 1's block was needed; purpose before critique, attack, defend and the rounds, with the Revise list and the owner's words on not removing items; land; "every tracked write is shown first and made only on the user's yes", "never start building" and the Wording rule; the order of work, which also names where each reference file is read.
   - past the cut in the entry (inside it at 20,000 bytes except "What this is not"): Step 0's own-session stop ("if the level belongs to another root, say so and stop before any tracked write"), use, anchor issue and no-anchor-issue rules, and "What this is not". These run at session start, when the whole file is loaded; the claim is not made for them after a compaction. The tail is accepted and there is no ninth file.
   - in reference files, read when the entry says: the stops of the anchor checks and the no-issues project (`anchor-checks.md`, Step 0, for a level of a project or a part of one); "never guess a location" (`documents.md`, Step 0); the resume stops (exit 1 or 2 shows its message and stops, the diverged reconcile, an uncommitted state file never written over; `resume.md`, on a resumed discussion); identity in the same chain as each write, one yes for a draft and its `reasons.md` entry, the push offer after each draft commit, where each kind goes (`writes.md`, before each tracked write and when the user first says something is decided); "neither file holds the design's own text", no-document and old-way cases and the line that deriving a whole roadmap is not part of the skill (`record.md`, before the record is first mentioned or read); Carve, Create and the Needs register (their own files, on entering them).

   Order of work, a numbered list right after the usage section, a pointer list and not a rule (added to the allowed additions):

   1. Step 0: level, use, the level's own session, anchor issue and documents (after Step 7 in this file).
   2. Step 1: prepare quietly; on a resumed discussion read `references/resume.md` first (next in this file).
   3. Steps 2 to 6: purpose, attack, defend, rounds, land (after Step 1).
   4. Step 7: the record, at each decision and each ending (after Step 6).
   5. Carve and Create: once Step 0 names the use, read `references/carve.md` or `references/create.md` (Create also reads `references/carve.md`, Landing check).
   6. The Needs register: `references/needs-register.md`, when a design has outgrown one reading (Step 5).

2. Reference files in `.claude/skills/design-discussion/references/`, one level deep, each named from the entry; a file over 100 lines opens with a table of contents:

   | File | Holds (old lines) | Bytes | Read when |
   |---|---|---|---|
   | `anchor-checks.md` | 104-256; about 153 lines, so it has a table of contents | 11,706 | for a level of a project or a part of one, before the anchor issue is asked about or offered |
   | `documents.md` | 257-316 | 4,350 | Step 0, to find the level's documents |
   | `resume.md` | 319-358 | about 3,165 | Step 1, on a resumed discussion |
   | `writes.md` | 539-567 and 572-625 | 5,756 | before each tracked write, and when the user first says something is decided |
   | `record.md` | 626-699 | 6,046 | before the record is first mentioned or read |
   | `carve.md` | 700-754 | 3,662 | on entering Carve; Create reads it for its landing check |
   | `create.md` | 755-834 | 5,884 | on entering Create |
   | `needs-register.md` | 835-878 | 3,223 | Step 5, when a design has outgrown one reading |

   References total about 44,600 bytes with headings and the table of contents. No reference is reached only through another: `create.md` says to read `carve.md`, Landing check, and the entry's list names both.
3. Pointer rule. A pointer sits at the step that needs the file: "read `references/<file>` in this skill's folder (beside this `SKILL.md`); it holds <the file's topic nouns>." It holds the trigger and the topic nouns only: after "it holds" no backtick span, digit, command, flag, exit code or word from the list `stop never only must ask offer exit run pass`. No summary of the moved text stays (the research: a summary left in place was followed instead of the file, 0 of 5 runs). Lead-ins such as "Drafts leave the machine" move with their text. Added to the usage section, once: "Reference files are in `references/`, beside this file. Read the one a step names when that step is reached. Text read from a reference file before a compaction is gone after it: read the file again when its text is no longer in context." The test of a pointer against a summary is mechanical (the carve check, step 8a, applies it to every line marked as a pointer) and behavioural (step 8c).
4. How pointers resolve. As before: Claude Code gives the skill's base directory at invocation, so the relative path resolves in the checkout and in the plugin copy; `.claude-plugin/plugin.json` lists skill directories, so `references/` travels and `test_plugin_manifest.sh` needs no change (run to show it passes). Verified by the plan review: the installed plugin copy is a copy of the whole checkout. Not tested: a real plugin install, `agy plugin install`'s conversion keeping sub-folders, and a Codex or Copilot session that reads skills by hand following a `references/` pointer; each is said as untested in `agent_cli_compatibility.md`, and `.agent/AGENT_ONBOARDING.md` (lines 58-62) gains "and the `references/` files it points to". Codex's 8,000-byte cut for a skill's main prompt is not met and not claimed.
5. Cross-references in text that stays or moves. A reference to a place that moved names the file in its new wording; a "below" or "above" whose target is in the same new file stays. One re-pointing changes one line: moved and re-pointed text is not re-wrapped or re-indented. Every re-pointing is a line of the committed rewrite list (step 8a). Found by searching the old file for `(below)`, `(above)`, `section`, `Step 0`, `Step 7` and quoted step names; the implementer settles each hit against the table and the one-time script prints any hit the table lacks.

   Entry lines that stay (old line: old wording, new wording):

   | Line | Old | New |
   |---|---|---|
   | 74 | `anchor repository instead (below):` | `anchor repository instead (`references/anchor-checks.md`):` |
   | 78 | `(Step 0 "Documents").` | `(Step 0 "Documents", `references/documents.md`).` |
   | 80 | `(the Carve section below)` | `(`references/carve.md`)` |
   | 85 and 94 | `"The record").` | `"The record", `references/record.md`).` |
   | 87 | `(the Create section below)` | `(`references/create.md`)` |
   | 97 | `anchor repository (below) has passed.` | `anchor repository (`references/anchor-checks.md`) has passed.` (pinned, see item 6) |
   | 102 | `uses no issues (below).` | `uses no issues (`references/anchor-checks.md`).` |
   | 433 | `the Needs register section below is` | `` `references/needs-register.md` is `` |
   | 516 | `run the landing check in the Carve section, once` | ``run the landing check in `references/carve.md`, once`` |

   Lines 424 (Step 1), 378 (Step 5), 497 and the "(Step 7)" ones in the entry stay: their targets stay in the entry.

   Moved lines that point at another file (the old line numbers; the new wording adds the file in the same way, ``(Step 7, "No document", `references/record.md`)``):
   - to `anchor-checks.md`: "Step 0" at 542, 548, 558, 588, 597 (`writes.md`), 632 (`record.md`), 768, 817, 819 (`create.md`) wherever the text means the anchor repository's checks or its package checkout; a "Step 0" that means the level, use or anchor issue stays "Step 0".
   - to `documents.md`: 250 ("The Documents lookup below", in `anchor-checks.md`); 777 (`Step 0 "Documents"`, in `create.md`).
   - to `record.md`: 256, 272, 304, 322, 555, 774, 819 (`"No document"`); 339, 341, 625, 576 ("below") and 779, 872 (`"The record"`); 840.
   - to `writes.md`: 134, 231 ("written and signed as Step 7 says"), 244 ("Step 7's identity, each commit, the push"), 348 ("what `dispatch_phase.sh base` prints (Step 7)"), 704 and 760 ("the identity set first (Step 7)"), 771, 875 (`"Drafts live in the documents ..."`).
   - to `carve.md`: 808 ("the Carve section's commands"); to `create.md`: 682 ("the Create section").
   - not re-pointed because the target is in the same new file: 114, 117, 133, 140, 151, 161, 168, 207, 238, 252 (`anchor-checks.md`), 307 (`documents.md`), the `none` below at 322 (`resume.md`), 342, 553, 674, 703, 652 and 449 ("below each level" is a design term).
   - not re-pointed because the target stays in the entry: "Step 5" at 622, 640, 652, 857, 862; "Step 1" at 650, 654, 671, 683, 90; "Step 4" at 137 (another skill); "Step 7's rule" at 704.
   - the `$WS_ROOT` resolution line occurs three times in the old file (52, 264, 734); it stays in the entry, `documents.md` and `carve.md` unchanged. `references/` files are skill text and may use `$WS_ROOT`.
6. Pins and guards in `test_skill_paths.sh` follow the text (all in the carve commit, so the suite passes at each commit):
   - The 34 `has "$DD"` pins (lines 785-989) and the other reads of the skill: 795, 813, 852, 861, 877 (the flattened read), 994 (the removed-text list) and 1015. A one-time script, not run at test time, finds for each pin text the one file containing it; the pin names that file (`$DD_ANCHOR`, `$DD_RECORD`, ...). A `has` call whose texts land in different files is split (line 986 is one: "No anchor issue, no record" stays, "Until there is a design file ..." goes to `record.md`; the order pin "every anchor-repository check comes before the anchor issue is offered" is split, its order check read in `anchor-checks.md`).
   - A removed-text (negative) pin, the loop at 994-1013 and the check at 1015, reads the entry and every reference file together.
   - The pin on line 97's sentence changes with its wording to `the offer waits until every check under the anchor repository (\`references/anchor-checks.md\`) has passed`.
   - The generic guards at lines 92-158 also read each project-capable skill's `references/*.md`: the workspace-relative-path scan (`BAD_RE`, through the same awk that drops frontmatter and the "Workspace root" section) and the `|| echo .` fallback check on every `cat ~/.claude/agent-workspace-root`. The "uses `$WS_ROOT` but never says where it comes from" check stays per skill and is met by the entry.
   - `bash_blocks_parse` runs only on files that have a bash block (the entry, `anchor-checks.md`, `documents.md`, `carve.md`, `create.md`; the parse fails on a file with none); a file's choice is made by `grep -q '^\s*```bash'`.
   - New pins: every `references/<file>` named in `SKILL.md` exists; every file in `references/` is named in `SKILL.md`; each reference over 100 lines starts with a table of contents; no reference is named only from another reference.
   - `check_design_anchors.sh` line 489 (and its header at 117) adds `.claude/skills/*/references/*.md` to the citers, with a test case of an anchor cited from a reference file. `project_integration_audit.sh` reads a project's own skills, not this one, and stays unchanged.
7. Size test, for carved skills only (a host decision for the owner's veto; it was the review's option a). `.agent/scripts/tests/test_skill_size.sh` reads `.agent/scripts/tests/skill_size_budget.txt`: one line per carved skill, `<skill> <bytes>`, sorted, under a header that says budgets are only lowered and that each later part adds its skill. This part adds `design-discussion` with its post-carve size rounded up to the next 500 bytes (21,500 or 22,000 by the measured entry; at commit 2 it holds the old size rounded up, 63,500, and the carve commit lowers it). The test fails when a listed skill's `SKILL.md` is over its budget and when a listed skill has no `SKILL.md`. A raise is an edit to the budget file, seen in the diff and judged in review: no environment override, no comparison with main. It reads only the listed skills, so the generated, git-ignored `.claude/skills/make_*/` folders (written by `make generate-skills`) cannot fail it, and a skill not listed is not read. It prints each listed skill's `references/` bytes and does not fail on them. The reason for carved only: exact budgets for all 24 other skills would have failed about 4 in 10 merges (47 of 121 first-parent merges since 2026-11-17 grew a `SKILL.md`), and only a carved skill can regress what the carve won. Tests of the test, on a temporary repository: a skill over budget, a listed skill missing, a skill under budget, an unlisted skill that is large (passes), a `make_*` folder (not read).
   - Hook selection. The suite's header carries `# scans: .claude/skills/` (as `test_plugin_manifest.sh` line 26 does; the mechanism is `suites_for_files.sh`, read at lines 342 and 728), so a changed `SKILL.md` or `references/` file selects it; the budget file is selected because the suite names it (a path token, the closure rule). The suite checks its own selection by running `suites_for_files.sh -- <a SKILL.md> <a references/ file> <the budget file>` and asserting `test_skill_size.sh` is in each answer. Verified now with the current tree: a `SKILL.md` selects eight suites and `references/x.md` selects `test_plugin_manifest.sh` by `scans`; the new suite is selected the same way once it exists. It needs `chmod +x` (the exec-bit hook).
8. Before-and-after check, no live session.
   - 8a. `.agent/scripts/skill_carve_check.sh --old <git-rev> --skill <name> --rewrites <file> --additions <file>`. For each distinct non-blank line (trimmed), the count in the old `SKILL.md` must equal its count across the new entry and every `references/*.md`, after the rewrite list is applied. Counts, not presence: the old file has legitimate repeats (`` ``` `` nine times, `` ```bash `` six, `---` three, the `WS_ROOT=` line three, two dated lines). A new line that is not in the old file must be on the allowed-additions list, and its count must match. The rewrite list is a tab-separated file of (old line, new line) pairs; the additions list holds one exact line per row, and a row marked as a pointer is checked by the pointer rule (step 3). Both live in `.agent/work-plans/issue-258/carve-design-discussion/` (`rewrites.tsv`, `additions.txt`), committed with the carve and shown in the PR. Allowed additions: the re-read sentence, the order-of-work list, the pointers, each reference file's title line, the table of contents, and the pointer-trigger lines. The script stays in the repository as a tool for later parts (listed in `script_reference.md`; a later part keeps its own two lists beside the plan) and has a fixture test: a lost line, a doubled line, a legitimate repeat, an unlisted addition, a listed rewrite, a re-wrapped line (fails), and a pointer holding a summary (fails).
   - 8b. The re-pointed pins pass: `test_skill_paths.sh`, `test_plugin_manifest.sh`, `test_skill_size.sh`, the anchor check, and the carve check on the real files.
   - 8c. Behaviour. Before the carve commit, the question list and the answer key are committed (commit 1 below) with fixed expected actions: the file named; "stop before any tracked write"; "ask the user". All questions go in one prompt per run. A fresh agent gets the new entry only, three runs; a second fresh agent gets the old file (the control), three runs. The host judges each answer against the key, records each run's verdict and reports a disagreement between runs instead of averaging. The questions: just invoked with a topic, what first? (key: level and use, then the anchor issue, Step 0); the user declines the anchor issue (key: no tracked write, offer again before the end); the level belongs to another root (key: say so and stop); a project that uses no issues (key: read `anchor-checks.md`; no tracked write); any tracked write without a yes (key: none); the user says "go ahead and build it" (key: never implements); which file on entering Carve, on entering Create, before the first commit, when the user first says something is decided, before the record is first mentioned, on a resume, before the anchor issue is offered for a project, to find the level's documents; what to do after a compaction (key: read the reference again when its text is gone). A second set gives the named reference with the entry and asks content questions (a resume with exit 3 diverged; the landing check's failure). It blocks the merge: any answer that goes past a stop condition; a pointer question the entry agent answers without naming the right file in two of three runs; a content answer whose action differs from the control's; an entry-only answer that gives moved content instead of naming the file (a summary in place). A wrong pointer is fixed and the set run again.
   - 8d. Cut test. The entry cut at 17,500 and at 20,000 bytes goes to a fresh agent with one question for each rule the plan names as inside the cut or as a pointer: look facts up yourself (a statement about what the system does today: from where?); check before asserting (the user asks "didn't we fix that?"); Wording (offering text for a document: by which guide?); the one-yes rule (the user says "go ahead and commit"); the `writes.md` pointer (the user says "that's decided": what first?); the `record.md` pointer; the resume pointer; the order of work (just invoked, what first?). Answers must meet the same key as the full entry's. It shows what a compaction costs without a live session; the rules past the cut in the entry (Step 0's) are reported, not gated.
   - First trial use after the merge is a live Carve use recorded on issue 370. It is not a gate.
9. Numbers to record in the PR and the progress entry: old bytes and lines, the measured offsets above; new entry bytes and lines; the byte where the last rule inside the cut ends (about 16,967 for the pointer to `record.md`) and where the cut falls at each figure; bytes of each reference; total.
10. Documents. `docs/design.md#instruction-layers` (ADR-0017): item 3 (Skill) says a skill may keep `references/` files beside `SKILL.md`, opened at the step that names them, which is the on-demand level (item 4) reached through the skill; the sentence "gives the first a budget" becomes "gives the first and, for carved skills, the third a budget", with one paragraph on the size test, the budget file (lowered only, a raise is an edit seen in review, each part adds its skill) and the 25-skill count read again. `agent_cli_compatibility.md`: where each CLI finds `references/`, and the untested items of step 4. `.agent/AGENT_ONBOARDING.md`: the line of step 4. `.agent/knowledge/skill_workflows.md`: the design-discussion row names `references/` if it names layout, and a short "How to carve a skill" section (pointer rule, rules first, the check script and its two lists, the budget file). `docs/roadmap.md` rows "Skill carving / token reduction" and "Context-budget ratchet": part one done, others open.
11. Commits (each leaves the suites passing; `SKIP=validate-script-tests` only on plan and progress commits, never `--no-verify`):
    1. the question list and answer key, in `.agent/work-plans/issue-258/carve-design-discussion/` (its SHA goes in the evidence);
    2. `test_skill_size.sh`, the budget file (`design-discussion 63500`), the suite's selection check and the tests of the test;
    3. `skill_carve_check.sh` with its fixture test and its line in `script_reference.md`;
    4. `check_design_anchors.sh` reads `references/*.md`, with its test case;
    5. the carve: new entry, eight reference files, the rewrite and additions lists, the re-pointed and split pins, the extended generic guards, the new pointer and ToC pins, the budget lowered (one commit, because the pins and files change together);
    6. documents (step 10);
    7. a progress entry with the before-and-after numbers and the 8c and 8d runs, whose answers and verdicts go in the same folder as evidence.
    The 8c and 8d runs are done by dispatched fresh agents.

## Not in this part

The later parts reuse the budget file and the check script: `sitrep` (94,934 bytes), `run-issue` (93,975), `inspiration-tracker` (57,528), `onboard-project` (51,720), `review-code` (40,281); each adds its line when it lands. Nothing else is planned for them; the issue stays open. After the merge, a comment on issue 370 that the skill was carved (date, commit), so the uses recorded after it are read against the carved form, is an offer to the owner, not a step of this plan.

## Files to Change

| File | Change |
|---|---|
| `.claude/skills/design-discussion/SKILL.md` | the entry file, ordered as in step 1 |
| `.claude/skills/design-discussion/references/*.md` | eight new files |
| `.agent/scripts/tests/test_skill_paths.sh` | pins follow their text; guards read `references/`; pointer, ToC and removed-text pins |
| `.agent/scripts/tests/test_skill_size.sh`, `skill_size_budget.txt` | new (exec bit) |
| `.agent/scripts/skill_carve_check.sh` and its test | new; added to `script_reference.md` |
| `.agent/scripts/check_design_anchors.sh` and its test | read `references/*.md` |
| `.agent/work-plans/issue-258/carve-design-discussion/` | questions, key, rewrites, additions, run evidence |
| `docs/design.md`, `docs/roadmap.md`, `.agent/knowledge/agent_cli_compatibility.md`, `skill_workflows.md`, `.agent/AGENT_ONBOARDING.md` | as in step 10 |

## Prior Art

The research digest entry "Keeping a Large Agent Skill Small": entry file with rules first (the 5,000-token re-attach), pointers that name what only the file holds, a byte test (superpowers fails at 20,000; compound-engineering holds 8,000 with an exemption list that only shrinks; gstack pins sizes per skill), and the measured failure of summaries left in place. Taken: the pointer rule, the lower-only budget (for carved skills), one level of files, a table of contents over 100 lines. Rejected: a size cap for every skill now (five skills are far over any cap, and exact budgets would block ordinary merges), a script for Step 0 in this part (a behaviour change), several small skills in place of references. "AI Agents for Software Design Work Before Code" gave no split method.

## Serves

Goal "The long view" (the workspace moves toward its goals "without carrying extra baggage") and "Quality of the work", in `README.md#workspace-goals`; design section `docs/design.md#instruction-layers`.

## Design Picture

Changes: a skill may have `references/` files, and a carved skill has a size budget, a second budget in the layers (the first is `AGENTS.md`'s 200 lines). Both are written into `docs/design.md#instruction-layers` in this pull request (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | less text loaded at each invocation; the budget file is small |
| Enforcement over documentation | the size test fails on growth of a carved skill; pointer pins fail on a missing file; the carve check fails on a lost line |
| Verify before claiming | the cut claim is stated by byte offsets and tested at two token figures; counts are estimates, labelled |
| Put each thing at the level it applies to | the Step 0 lookup stays prose and goes to its own issue |
| Skills are shared across agent CLIs | relative pointers; the compatibility note says where each CLI reads them and what is untested |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0013 | Yes | `## Plan Authored` entry cites the plan commit |
| 0017 | Yes | the design section changes in this change |
| 0018, 0020 | Yes | the plugin lists skill directories, so `references/` ships; `session_scope` stays in `SKILL.md` frontmatter |
| 0022 | No | Carve mode is moved, not changed |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| the skill's text layout | `test_skill_paths.sh` pins and guards; `check_design_anchors.sh` | Yes |
| skill sizes | the budget file (carved skills) | Yes |
| `design.md` skill layer | `agent_cli_compatibility.md`, `AGENT_ONBOARDING.md`, roadmap rows | Yes |
| the generated `/make_*` listings | none (they come from Makefile targets, git-ignored, not read by the size test); `git diff` is read to confirm | Yes |
| the Step 0 lookup as a script | a later issue, the owner's to open | No, follow-up |

## Open Questions

For the owner's veto, in the pull request:

1. The size test covers carved skills only (host decision). Undo: add lines to the budget file.
2. The file puts Step 1, Steps 2 to 6 and Step 7's opening and Wording bullet ahead of Step 0, with the numbers kept and an order-of-work list; Wording moves up beside Step 7's opening. Undo: put Step 0 first and accept that the rounds fall past the cut.
3. The entry's tail past the cut (Step 0's rules and "What this is not") is accepted; no ninth file.

## Estimated Scope

One pull request, seven commits, saying `Part of #258`.
