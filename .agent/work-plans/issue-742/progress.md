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
