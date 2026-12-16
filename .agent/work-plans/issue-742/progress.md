---
issue: 742
---

# Issue #742 — A user's writing-style preference that applies in every project and agent

## Issue Review
**Status**: complete
**When**: 2026-12-16 11:04 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #742

### Scope Assessment

**Well-scoped?** Yes — one guide file, one pointer in `AGENTS.md`, one line in `script_header_convention.md`, and the skills that point to the guide fit one pull request. Cleaning up existing text is already excluded.
**Right repo?** Yes — workspace (`.agent/knowledge/`, skills, `AGENTS.md`).
**Serves**: Easy to use; Trust, control and information (the "Give the user what they need now" principle serves these) — `docs/design.md#the-design` (a new knowledge file and skill pointers; no section is specifically about writing)
**Design picture?** No change — the guide is reference material that skills read, like `principles_review_guide.md`. The owner's decision comment already settles the placement.
**Dependencies**: none identified. Related: the unmerged cleanup of existing text (later, separate), and the owner's personal instruction files (outside the repository).

**Where skills and knowledge files carry their own wording rules today**

Duplicates the guide (should point to it, or be reduced to one line plus the pointer):
- `.agent/knowledge/host_standing_rules.md:35` — "every issue or pull request number carries a plain-words label". This is the guide's number-label point. Keep the row (it is the host session's rule with its reason), but name the guide as the general rule.
- `.claude/skills/design-discussion/SKILL.md:282-283` — "Use the user's words ... Never use an issue or PR number as a name". Overlaps the numbers point and plain names; the "user's words" half is specific to discussions and stays.
- `AGENTS.md` "Communication Standards" (no filler, lead with the answer) and `docs/principles.md:94` ("Give the user what they need now"): same ground as the guide's "Opening" point. Leave as they are; the guide should not contradict them.

Specific to their output, stay as they are (the guide must not conflict):
- `.claude/skills/sitrep/SKILL.md:1300-1325` — lead words, one item per line, blank lines, no mechanism names, no bare counts.
- `.agent/knowledge/host_standing_rules.md:37-38` — dialog layout and bold stable IDs in bullets; `.claude/skills/orchestrator/SKILL.md:265` and `.claude/skills/run-issue-light/SKILL.md:115` (two orientation lines, with issue labels).
- `.claude/skills/audit-project/SKILL.md:448,481` and `.claude/skills/onboard-project/SKILL.md:757` (current state versus to do; findings in plain words).
- `.claude/skills/review-code/SKILL.md:595` ("What changed", 1-3 plain sentences) and the Decision summary shape.
- `.claude/skills/research/SKILL.md:372,387` and `.claude/skills/inspiration-tracker/SKILL.md:934` (commit and PR wording constraints: no `$`, backtick or quote; a shell-safety rule, not style).
- `.claude/skills/unh-brand-guidelines/SKILL.md:119-125,171` — the UNH Center's tone of voice, third person, formal. This is the "a project's own style wins" case: the guide gives way to it in those projects.
- `.claude/skills/research/SKILL.md:449` (a few plain sentences) is a size rule only.

The only skills that write text to people but carry no wording rule at all: `plan-task`, `review-plan`, `review-issue`, `triage-reviews`, `address-findings`, `document-project` (its rules are about verification, not style), `brainstorm`. These are where a pointer adds something new.

**Reaching the guide**
- Claude Code, workspace session: relative path. Project session: skills use `$WS_ROOT/.agent/knowledge/<file>` (resolved from `~/.claude/agent-workspace-root`), the same idiom `review-issue` and `plan-task` already use for `principles_review_guide.md`. The guide should be written with that idiom in each skill.
- Codex and `agy`: both read `AGENTS.md` directly, so the `AGENTS.md` pointer is their way in; skills are read by path from `.claude/skills/` (`.agent/knowledge/agent_cli_compatibility.md:53-59`). So the pointer has to be in `AGENTS.md`, not only in skills.
- A project that has no workspace instructions: the guide is not seen. That is within the decision (a project's own style wins); the plan should state it.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | OK | The guide is workspace-wide; personal preferences stay in the owner's own files; project style overrides. |
| Only what's needed | Watch | The guide must stay short ("one short writing guide"). About 20 points are listed. Group them under a few headings and cut any point the guide's own examples do not need. |
| Give the user what they need now | OK | The guide extends the existing opening and label rules; it must not restate the sitrep or dialog layouts. |
| Keep one current design | OK | No design section changes. |
| Enforce what matters, as simply as possible | Watch | The guide is a convention with no check. That is acceptable for a style guide; say in the plan that it is advice with no hook, and what a reviewer does with it (principles_review_guide row). |
| A safeguard has to earn its cost | Watch | `AGENTS.md` pointer replaces an existing line; do not add a hook or test for wording. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0013 (progress records) | No | Only the usual entry. |
| New or substantively edited ADR | No | None needed; the owner's decision comment is the record. |
| Instruction file change | Yes (approved) | `AGENTS.md` is Ask-First. The owner approved one pointer on 2026-12-16 ("orchestrate 742"). Anything beyond one line replaced needs a new yes. |

### Consequences

- `.agent/knowledge/README.md` lists every knowledge file; the new guide needs a line there.
- `.agent/knowledge/principles_review_guide.md` is where reviewers look things up; add the guide to its consequences map ("If you change/write documents, comments, issues, PRs: read the guide") so `review-code` and `review-plan` apply it.
- `AGENTS.md`: the pointer must keep the file at 200 lines (hook `agents-md-line-budget`). The file is at 200 now, so one line is replaced; the "Communication Standards" section (no filler phrases, lead with the answer) is the natural neighbour, but the owner should not be surprised by which line goes. The plan names the line.
- `.agent/knowledge/script_header_convention.md`: one line, as decided. Its `# Summary:` line becomes help text for some scripts, so the line should say the summary follows the user rule and the rest of the header the developer rule. The script-header-check hook reads this file only as a rule, but the generated script reference must not change.
- Skills that point to the guide are edited in `.claude/skills/<name>/SKILL.md`; the workspace plugin installs a cached copy, so a user-tier refresh is needed to see them in other sessions (`agent_cli_compatibility.md:66`). The `host_standing_rules.md:35` row and design-discussion `:282` should refer to the guide.
- `docs/fork_parity.md` and tests that pin SKILL.md wording: grep before editing, since tests assert some skill text.

### Recommendations

- Put the guide at `.agent/knowledge/writing_guide.md`, shaped like `principles_review_guide.md` (short, headed sections), and give it a short example pair (before and after) for the slogan style, using the issue's example.
- Plan the skills that get a pointer as a short list: the ones that write documents or posts (`plan-task`, `review-plan`, `review-issue`, `review-code`, `triage-reviews`, `address-findings`, `document-project`, `design-discussion`, `brainstorm`), each with one line and the `$WS_ROOT` path. Leave `sitrep`, `orchestrator`, `run-issue-light`, `audit-project` and `onboard-project` with their own layout rules but add the same pointer for the prose parts. `unh-brand-guidelines` gets a line saying its style wins in those projects.
- Reconcile the comment's own wording with the guide while writing it: the comment bans "never" and bold lead phrases on every bullet, but the guide's own points use "never" (images) and the host standing rules use bold IDs (`host_standing_rules.md:39`). State the guide's exceptions: bold IDs for lists someone answers item by item; "never" only where no exception exists.
- Say in the guide how a project's own style and the user's personal preferences rank: the user's preferences win for text written to the user, a project's own style wins in that project, and the guide is the default (as the comment says).
- The comment says an agent "opens the source before citing it" and that numbers carry "a few words saying what it is": check these against `AGENTS.md` "Verify Before Claiming" and `host_standing_rules.md:35` so the three do not drift; the guide should link rather than restate.
- Unclear in the comment: the "Images" point (aspect ratio) is about slides and figures; say "in slides, figures and documents". And "Other people's projects" exempts nothing: keep the exact sentence the owner approved.
- Add a test only if one is cheap: a check that each skill named in the plan contains the pointer string would fail if a pointer is dropped, but the guide says nothing enforceable, so the plan may decline it.

### Actions
- [ ] The guide must stay short: group the points under a few headings and cut any point its examples do not need.
- [ ] The guide is a convention with no check: say so in the plan and say what a reviewer does with it.
- [ ] Put the guide at `.agent/knowledge/writing_guide.md`, shaped like `principles_review_guide.md` (short, headed sections), and give it a short example pair (before and after) for the slogan style, using the issue's example.
- [ ] Plan the skills that get a pointer as a short list: the ones that write documents or posts (`plan-task`, `review-plan`, `review-issue`, `review-code`, `triage-reviews`, `address-findings`, `document-project`, `design-discussion`, `brainstorm`), each with one line and the `$WS_ROOT` path. Leave `sitrep`, `orchestrator`, `run-issue-light`, `audit-project` and `onboard-project` with their own layout rules but add the same pointer for the prose parts. `unh-brand-guidelines` gets a line saying its style wins in those projects.
- [ ] Reconcile the comment's own wording with the guide while writing it: the comment bans "never" and bold lead phrases on every bullet, but the guide's own points use "never" (images) and the host standing rules use bold IDs (`host_standing_rules.md:39`). State the guide's exceptions: bold IDs for lists someone answers item by item; "never" only where no exception exists.
- [ ] Say in the guide how a project's own style and the user's personal preferences rank: the user's preferences win for text written to the user, a project's own style wins in that project, and the guide is the default (as the comment says).
- [ ] The comment says an agent "opens the source before citing it" and that numbers carry "a few words saying what it is": check these against `AGENTS.md` "Verify Before Claiming" and `host_standing_rules.md:35` so the three do not drift; the guide should link rather than restate.
- [ ] Unclear in the comment: the "Images" point (aspect ratio) is about slides and figures; say "in slides, figures and documents". And "Other people's projects" exempts nothing: keep the exact sentence the owner approved.
- [ ] Add a test only if one is cheap: a check that each skill named in the plan contains the pointer string would fail if a pointer is dropped, but the guide says nothing enforceable, so the plan may decline it.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (every action is placement, wording or a consequence inside the scope the owner set)
**After**: issue-actions
**Decision**: proceed

Read the Issue Review at 751755a0. All its actions go into the plan. Host decisions, open to the owner's veto: the guide is `.agent/knowledge/writing_guide.md`; reviewers apply it through the consequences map in `principles_review_guide.md`, with no automatic check; the plan names the `AGENTS.md` line the pointer replaces, and the owner is shown it before the merge. Skills whose wording rules are about their own output keep them.

## Plan Authored
**Status**: complete
**When**: 2026-12-16 11:08 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-742/plan.md` at `4b494a5b`

One pull request: the guide `.agent/knowledge/writing_guide.md` (full text in the plan), AGENTS.md line 72 replaced by a pointer, one paragraph in `script_header_convention.md`, one-line pointers in nine skills, a consequences-map row, an index line. No wording check is added; reviewers apply the guide.

## Plan Review
**Status**: complete
**When**: 2026-12-16 11:09 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #742 — A user's writing-style preference that applies in every project and agent
**Plan**: `.agent/work-plans/issue-742/plan.md` at `4b494a5b`
**Branch**: `feature/issue-742`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One pull request, short text edits. The count is 15 files, not 14 (6 plus 9 skills). |
| Issue alignment | Needs work | The user and developer documentation wording and the before/after example match the owner's text exactly (compared by script). Every decided point is present, but three changed in meaning and a few things were added (findings 1, 3, 4). **Serves**: the plan names "Trust, control and information" and "Easy to use", `docs/design.md#the-design`; see finding 9. |
| File targeting | Needs work | The named files exist. Three of the four reviewer pointers are not needed (finding 6). |
| Consequences | Good | Index line, consequences row and number-label row are covered. No test pins the replaced `AGENTS.md` line or the design-discussion sentence. |
| Principle alignment | Good | No hook or test for wording, and the plan says so. |
| ADR compliance | Good | None triggered. The one-line `AGENTS.md` change is approved, and the owner sees the line before the merge. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment] The decided "Opening" point changed meaning.** The owner decided that an issue, pull request or report starts with what the work is. The guide lets it start with "the answer or the action, or with what the work is". The plan also cites an opening point in the guide's "Issues, pull requests and reports" section, which has none. Split it. Last "Plain prose" bullet: "Start a reply with the answer or the action, and give the reasoning after it." New first bullet in "Issues, pull requests and reports": "An issue, a pull request or a report starts with what the work is, for a reader who has no context."
2. **[Consequences] The `AGENTS.md` line stops giving the instruction it replaces.** An agent that reads only `AGENTS.md` sees a remark in parentheses about what another file includes. One line can hold both: "- Lead with the answer or action, not the reasoning; write documents, comments, issues, PRs, commits and replies by `.agent/knowledge/writing_guide.md`".
3. **[Issue alignment] Two more points drifted from the decision.**
   - General code built around one case: "not as the purpose" was dropped. Restore it: "the documentation presents that case as an example, not as the purpose."
   - Numbers: "each time it is mentioned" is stricter than the decision and comes from the host's rule for talking to the owner. Use "Each issue or pull request number comes with a few words saying what it is."
4. **[Issue alignment] Text the owner did not decide.** Remove it, or show it to him:
   - "Plain prose": the sentence on bold IDs (**Q1**, **Q2**) and scrolling output. It is his personal preference for terminal lists, and it already lives in `host_standing_rules.md`.
   - "User and developer documentation": the paragraph on review records, progress entries, plans and decision records. The approved developer wording already allows citations.
   - "Code and comments": "The aim is clearer code with useful comments, not more comments." The decision says "The aim is not more comments overall."
   - Images: "Crop it, then place it at its true aspect" reads as an instruction to crop every image. Keep only the decided sentence.
   - "Which rules apply": "A project session that has no workspace instructions does not see this guide." Nobody who can read the sentence needs it.
5. **[Issue alignment] Three sentences would misdirect an agent in an ordinary case.**
   - "How to write ... in this workspace": `AGENTS.md` defines "workspace" as this repository, so an agent in a project would think the guide does not apply. Use "in the workspace and in the projects worked on from it".
   - "This guide applies to new and existing text" omits that updating existing text is separate work, so an agent may rewrite a whole file it touches. Add: "Updating existing text is separate work: a change does not have to rewrite text it does not otherwise touch."
   - "A program or a file does not say or know anything" forbids ordinary phrases such as "the plan says", and the guide itself has a slogan that "does not say what the section covers". The issue's complaint is that the phrasing hides which program does the work. Use: "Do not write that a program or a file 'says' or 'knows' something when that hides which program does the work."
6. **[File targeting] The reviewer pointers would add review rounds over wording.** `review-code` returns `changes-requested` for any surviving finding, suggestions included, and that sends the work through another fix and review round (`host_standing_rules.md`, review-depth row). "The same weight as other doc issues" sets no limit. `review-plan`, `review-issue` and `triage-reviews` already load `principles_review_guide.md`, which gets the new row, and their pointer would have them judge the wording of plans, of the owner's own issues and of review comments. Keep the pointer in `review-code` only: "`$WS_ROOT/.agent/knowledge/writing_guide.md` — for text the change adds or edits. Report a break only when it would mislead a reader or leaves out the reason for something; put all of them in one suggestion, not a must-fix." Use the same limit in the consequences-map row.
7. **[Issue alignment] The script-header paragraph goes past the decision.** The owner's rule covers the part of the header printed as help text. The plan adds the `# Summary:` line, which goes to the script reference; the help printers checked mostly start at `# Usage:` or skip it. As written it would make 10 of the 84 shell summaries wrong, and the convention's own example ("... (issue 123)"). Use: "Some scripts print part of their header as help text. That part follows the user rule in [`writing_guide.md`](writing_guide.md), and the rest of the header follows the developer rule."
8. **[File targeting] The design-discussion edit weakens a rule and misses the skill's main use of the guide.** "Never use an issue or PR number as a name" is stricter than the guide's number rule and has its own reason, and the replacement ("applies to everything else") is unclear. Leave that sentence. Put the pointer in step 7, "Record", where the skill writes design text, which is where this issue's problem arose: "Text written into a document, an issue or a comment follows `$WS_ROOT/.agent/knowledge/writing_guide.md`."
9. **[Principle alignment] Small corrections to the plan's own references.** "A safeguard has to earn its cost" is a line of the README goals, not a principle. The goal closest to this work is "Quality of the work" ("Documentation, code and designs are concise and distilled, so a newcomer can grasp them"). `docs/design.md#the-design` is the section list; the matching section is `docs/design.md#instruction-layers`, which covers `AGENTS.md` pointers and knowledge files.

### Summary

The approach, placement and size are right. The guide's text needs the edits in findings 1 and 3 to 5 before it is written, because it is the product and some of it no longer says what the owner decided. All the edits are exact replacements, so they can be applied without a second plan review.

### Recommended Actions

- [ ] Split the "Opening" point as decided, and add it to "Issues, pull requests and reports" (finding 1).
- [ ] Keep "Lead with the answer or action, not the reasoning" in the replaced `AGENTS.md` line (finding 2).
- [ ] Restore the decided wording for the one-case point and the numbers point (finding 3).
- [ ] Remove the five additions the owner did not decide, or show them to him (finding 4).
- [ ] Reword the scope, existing-text and "says or knows" sentences (finding 5).
- [ ] Keep the reviewer pointer in `review-code` only, with a limit on what is reported, and use that limit in the consequences-map row (finding 6).
- [ ] Limit the script-header paragraph to help text (finding 7).
- [ ] Leave the design-discussion sentence on numbers and put the pointer in step 7 (finding 8).
- [ ] Correct the goal, design section, principle label and file count (finding 9).

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the review gives an exact replacement for every finding and says a second plan review is not needed)
**After**: plan
**Decision**: proceed

Read the Plan Review at 685f0c47 (needs-work, F1 to F9). All nine are accepted as the review words them. The implement pass puts them into plan.md first, in its own commit, then builds from the corrected plan.

Host decisions, open to the owner's veto:
- F4: the five additions he did not decide are removed from the guide. Undoing this: add the sentence back.
- F6: only review-code gets a pointer among the review skills, and wording breaks go into one suggestion, reported only when they would mislead a reader or leave out a reason. Undoing this: one line in each skill.
- F2: one line in AGENTS.md keeps "Lead with the answer or action, not the reasoning" and names the guide. He is shown that line before the merge.

## Implementation
**Status**: complete
**When**: 2026-12-16 11:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-742 at `4c8b9b7d`

The writing guide is in place, with one pointer line in `AGENTS.md`. This is text only; no script changed.

- `bc00613c`: `plan.md` corrected with the plan review's findings F1 to F9.
- `4f7018ea`: `.agent/knowledge/writing_guide.md` (new, 56 lines), its index line, the paragraph in `script_header_convention.md`, and the source cell of the number-label row in `host_standing_rules.md`.
- `dfdc65f7`: one line of `AGENTS.md` replaced; the file stays at 200 lines.
- `4c8b9b7d`: pointers in `plan-task`, `address-findings`, `document-project`, `design-discussion` (step 7), `review-code` (with the F6 limit) and `unh-brand-guidelines`; the consequences-map row has the same limit.

Deviation: one sentence was added to the guide and to the plan's copy of it: "They cover how agents write to that user, and anything the user wants stricter than this guide." The owner's decision comment says this, and neither the plan nor the plan review had it. Without it, the guide would seem to override a stricter preference of his for documents. All nine replacements fitted the files.

Check against the owner's decision comment, point by point:
- A script compared the user and developer documentation wording and the before and after example with the issue. Both match exactly.
- Every decided point is in the guide with its meaning unchanged. The five additions named in F4 are gone.
- The guide also has a few sentences that are not in the decision comment: no hook checks it, a reviewer reads new text against it, and a pointer to "Verify Before Claiming" in `AGENTS.md`. They come from the reviewed plan.
- The guide was read against its own rules, and no break was found. Its bold lead phrases are in the owner's verbatim wording and the quoted example.

Suites run, each on its own with `bash`, before the commits and on the same text:
- `test_agents_md_budget.sh`: 7 passed, 0 failed
- `test_session_start_layer.sh`: 74 passed, 0 failed
- `test_skill_paths.sh`: 324 passed, 0 failed
- `test_checkpoint_269.sh`: 43 passed, 0 failed
- `test_generate_script_reference.sh`: 72 passed, 0 failed
- `test_project_integration_audit.sh`: 286 passed, 0 failed
- `test_review_code_convergence.sh`: 54 passed, 0 failed
- `test_issue_repo.sh`: 116 passed, 0 failed

The `validate-script-tests` hook was skipped on every commit, as the handoff says; the other hooks ran. Nothing was pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 11:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-742 at `e68385f0`
**Base**: main
**Depth**: Standard (reason: governance files changed: AGENTS.md and skill definitions)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 1 | **Ship**: recommended — no must-fix findings

Outside reviewers: Gemini ran (3 suggestions: the two below, and one dropped); Codex ran (the two below, the first as a must-fix); the fresh Claude reader ran (no findings). The scope of this review and the owner's decision were passed to Gemini and Codex through a scratchpad copy of the plan context (`--work-plans-dir`).

Dropped: Gemini asked whether the six edited skills need regenerated files. They do not: `make generate-skills` writes only the `/make_*` commands, and the plugin manifest depends on `session_scope`, which did not change.

### Findings
- [x] (suggestion) The consequences-map row says "A reviewer", and `review-plan` and `review-issue` also check against this map, so they can ask every plan and issue for a writing-guide line although only `review-code` is meant to check wording. Name `review-code` in the row, and in the guide's matching sentence (Gemini, Codex) — `.agent/knowledge/principles_review_guide.md:74`, `.agent/knowledge/writing_guide.md:9`
- [x] (suggestion) In a project session the pointer is shown as written, but the session hook says only `.agent/scripts/...` and `.claude/hooks/...` paths are relative to the workspace root, so an agent can look for the guide in the project. Widen the hook's sentence to `.agent/...` (Gemini, Codex) — `AGENTS.md:72`, `.claude/hooks/session_start_project_layer.sh:224`

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (both suggestions change what an agent does: one keeps plan and issue reviews from checking wording, the other lets a project session find the guide)
**After**: publish
**Decision**: address

Read the Local Review (Pre-Push) at 1dbb02d1: approved, no must-fix, two suggestions raised by both outside reviewers. S2 is fixed in the hook's sentence, so the AGENTS.md line stays as planned. Undoing this: revert the fix commits.

## Implementation
**Status**: complete
**When**: 2026-12-16 11:21 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-742 at `c4978a4b`
**Addressed**: Local Review (Pre-Push) at `e68385f0` (2026-12-16 11:17 -05:00)
**Commits**: e7cc73bb, c4978a4b

### Actions
- [x] The consequences-map row and the guide name `review-code` as the only reviewer of wording, and the row says that a plan or an issue does not need to list the guide — `.agent/knowledge/principles_review_guide.md:74`, `.agent/knowledge/writing_guide.md:9` (and the plan's copy of the guide text)
- [x] The session hook says that every `.agent/...` path in the workspace rules is relative to the workspace root, even if the project has its own `.agent/` folder — `.claude/hooks/session_start_project_layer.sh:227`. The sentence is limited to the workspace rules because the hook prints the project's own guide after them, and that guide can name the project's own `.agent/` paths. A new check in `test_session_start_layer.sh` failed before the hook change (74 passed, 1 failed) and passes after it.

Not changed, outside the finding: the rendered rules also name `docs/principles.md`, a workspace file outside `.agent/`, and the hook's sentence does not cover it.

Suites run, each on its own with `bash`:
- `test_session_start_layer.sh`: 75 passed, 0 failed
- `test_skill_paths.sh`: 324 passed, 0 failed
- `test_user_tier_guard.sh`: 72 passed, 0 failed
- `test_user_tier_install.sh`: 358 passed, 0 failed

The `validate-script-tests` hook was skipped on every commit, as the handoff says; the other hooks ran. Nothing was pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 11:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent aef357393e52eca20, resume 1 of 3)
**Verdict**: approved

**Branch**: feature/issue-742 at `e749972f`
**Base**: main
**Depth**: Standard (reason: governance and enforcement files changed: AGENTS.md, skill definitions, a session hook)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 2 | **Ship**: recommended — no must-fix findings

Both round 1 suggestions are fixed. The hook was rendered for a project with and without its own `.agent/` folder. Every `.agent/...` path in the rendered rules belongs to the workspace, and the limit to "the workspace rules below" leaves out no workspace path that the old sentence covered: later lines use `$WS_ROOT`. The project's own guide is now correctly excluded. The new check fails on the old hook text and on three small breakages of the new text.

Outside reviewers: Gemini ran (no findings); Codex ran (3 findings: the two below, the first as a must-fix, and one dropped); the fresh Claude reader ran (no findings).

Dropped: Codex noted that the new check would still pass if the hook lost the `.claude/hooks/...` half of its sentence or the Communication Standards section. No text is wrong today, so it is below the bar for this review.

### Findings
- [x] (suggestion) The new check fails when `TMPDIR` goes through a symlink, because the hook prints the resolved path. Reproduced: 4 failures there, 3 of them already in this suite on main. Resolving the sandbox path once, `SANDBOX="$(cd "$(mktemp -d)" && pwd -P)"`, makes all 75 pass (Codex) — `.agent/scripts/tests/test_session_start_layer.sh:44`
- [x] (suggestion) The guide says `review-code` reads new or edited text against it, but a Light review (under 50 lines, at most 3 files, no governance file) runs static analysis only and never loads the guide. Write "In a Standard or Deep review, the `review-code` skill reads the new or edited text against it" (Codex) — `.agent/knowledge/writing_guide.md:9`

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:24 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (two one-line fixes; one corrects a sentence in the guide that is not true of a Light review)
**After**: publish
**Decision**: address

Read the Local Review (Pre-Push) at 71fc761a: approved, no must-fix, two suggestions (T1 the test's temp directory behind a symlink, T2 the guide's sentence about which reviews check wording). Both are fixed with the review's text before publishing. Undoing this: revert the fix commit.

## Implementation
**Status**: complete
**When**: 2026-12-16 11:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a464105c968f8ec9b, resume 2 of 3)

**Branch**: feature/issue-742 at `6a79486b`
**Addressed**: Local Review (Pre-Push) at `e749972f` (2026-12-16 11:24 -05:00)
**Commits**: 918906fa, 6a79486b

### Actions
- [x] The test resolves its sandbox path, so it passes when `TMPDIR` goes through a symlink — `.agent/scripts/tests/test_session_start_layer.sh:44`
- [x] The guide says that the wording is read in a Standard or Deep review — `.agent/knowledge/writing_guide.md:9` (and the plan's copy of the guide text)

Deviation: the review's one-line replacement for the sandbox path was not used as written. When `mktemp` fails, `cd ""` succeeds and stays in the current directory, so `SANDBOX` becomes the current directory and the suite's exit trap runs `rm -rf` on it. A run of that line alone with a missing `TMPDIR` printed the current directory with exit status 0. The fix uses two lines: the first stops the suite if `mktemp` fails, and the second resolves the path.

Suites run, each on its own with `bash`:
- `test_session_start_layer.sh`: 75 passed, 0 failed
- `test_session_start_layer.sh` with `TMPDIR` set to a symlinked directory: 75 passed, 0 failed (71 passed, 4 failed before the fix)
- `test_skill_paths.sh`: 324 passed, 0 failed

With `TMPDIR` set to a missing directory, the suite stops with "FATAL: mktemp failed" and exit status 1, and the directory it was run from is untouched.

The `validate-script-tests` hook was skipped on every commit, as the handoff says; the other hooks ran. Nothing was pushed.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 11:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent aef357393e52eca20, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-742 at `a4c4f320`
**Base**: main
**Depth**: Standard (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings

Reviewed only the two fixes since the round 2 review. Both are correct and broke nothing else in their files.

- 918906fa: `test_session_start_layer.sh` passes with the normal temp directory and with `TMPDIR` behind a symlink (75 passed, 0 failed each). Both early exits come before the exit trap is set, so a failed `mktemp` deletes nothing. The one-line form suggested in round 2 would have let the trap delete the current directory; the fix was right not to use it.
- 6a79486b: the guide's sentence now matches `review-code` step 5 and the depth classification.

Outside reviewers: Gemini and Codex skipped (round-3 convergence check, per handoff; Codex does a cold read of the whole diff after publishing). The fresh Claude reader ran on the two fixes (no findings).

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 11:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (round 3 approved with no findings)
**After**: publish
**Decision**: publish

Read the Local Review (Pre-Push) at c38a5d87: approved, nothing open. Gemini and Codex did not read the last two fixes; Codex reads the whole diff after publishing.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 11:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #766 at `3029ecfe`
**Sources**: 3 (Local Review (Pre-Push) @ `e68385f0`, Local Review (Pre-Push) @ `e749972f`, Local Review (Pre-Push) @ `a4c4f320` (covers `3029ecfe` via bookkeeping))
**Cross-source confirmations**: 0
**CI**: none

The three local reviews approved the change. The four suggestions were checked by reading the files at the head, and all are fixed:

- S1: the consequences-map row names `review-code` as the only reviewer of wording, and so does the guide — `.agent/knowledge/principles_review_guide.md:74`, `.agent/knowledge/writing_guide.md:9`
- S2: the session hook says that every `.agent/...` path in the workspace rules is relative to the workspace root — `.claude/hooks/session_start_project_layer.sh`
- T1: the test stops if `mktemp` fails, then resolves its sandbox path — `.agent/scripts/tests/test_session_start_layer.sh`
- T2: the guide says that wording is read in a Standard or Deep review — `.agent/knowledge/writing_guide.md:9`

Only this `progress.md` changed since the last reviewed commit, `a4c4f320`. The pull request has no GitHub reviews or comments. No test suite was run in this triage. The Codex read of the whole diff that the last checkpoint plans for after publishing is not on the timeline yet.

### Findings
None open.

## Local Review
**Status**: complete
**When**: 2026-12-16 11:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #766 at `3029ecfe`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 0

Codex ran and completed. It gave two suggestions and no must-fix; both were checked against the code and neither is kept:

- The test's temp directory path doubles when `CDPATH` is exported and `TMPDIR` is relative (`test_session_start_layer.sh:49`). Reproduced, but it needs both unusual settings, the delete on exit then matches nothing it should not, and `SCRIPT_DIR` in the same file already has the same limit.
- `review-code` does not collect commit messages, although the consequences map names them in the wording check (`review-code/SKILL.md:345`). True of its steps, but the effect is only that an advisory wording note can be missed; no one is led to do the wrong thing. It can be follow-up work.

`test_session_start_layer.sh` passes (75 checks).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 11:32 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent aa5e9b06033e1fd1c, resume 1 of 3)
**Reviews-read**: none

**PR**: #766 at `f8ffea19`
**Sources**: 2 (Local Review @ `3029ecfe`, the Codex cold read; Local Review (Pre-Push) @ `a4c4f320`; both cover `f8ffea19` via bookkeeping)
**Cross-source confirmations**: 0
**CI**: none

Codex has now read the whole diff, including the last two fixes, and the review approved the change. Only this `progress.md` changed since `a4c4f320`. The pull request still has no GitHub reviews or comments. Its head on GitHub is `3029ecfe`; the later commits are local and hold only review records. No test suite was run in this triage.

Both dropped suggestions are true observations, and neither has to be fixed before the merge:

- `review-code` does not collect commit messages, so no review checks their wording. Confirmed: `review-code/SKILL.md` has no step that reads them. The missed check is advisory, and the guide still applies to the person or agent who writes the message. The owner's inbox has it as a follow-up (2026-12-16 11:31).
- The test's sandbox path doubles when `CDPATH` is exported and `TMPDIR` is relative. Reproduced with the same `cd` and `pwd -P` line. The result is one quoted path that does not exist, so the delete on exit cannot reach another folder; the worst effect is leftover files in the temp directory of a developer who uses both settings.

### Findings
None open.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 12:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"yes to Q12 and Q13" (Q13: merge pull request 766, which adds the writing guide and the AGENTS.md line, after he was shown that line and the guide's text)
