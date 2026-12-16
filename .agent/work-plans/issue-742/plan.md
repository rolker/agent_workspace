# Plan: A user's writing-style preference that applies in every project and agent framework

## Issue

https://github.com/rolker/agent_workspace/issues/742

## Context

The owner's decision comment (2026-12-16) wins over the issue body: the workspace ships one short writing guide; his personal preferences stay in his own instruction files, outside this repository; cleaning up existing text is later, separate work. The user and developer documentation wording is approved verbatim. Nothing is written yet. The Issue Review (751755a0) lists where skills already carry wording rules; this plan applies its actions.

## Approach

One pull request.

1. **Create `.agent/knowledge/writing_guide.md`** with the text in the next section, verbatim.
2. **`AGENTS.md`** (Ask-First; the owner approved one replaced line). Replace line 72 of "Communication Standards":
   - Before: `- Lead with the answer or action, not the reasoning`
   - After: ``- Lead with the answer or action, not the reasoning; write documents, comments, issues, PRs, commits and replies by `.agent/knowledge/writing_guide.md` `` (one line, so the file stays at 200 lines).
   - No rule is lost: the line keeps the instruction it had and adds the pointer. The other three bullets stay. "Communication Standards" is one of the sections `.claude/hooks/session_start_project_layer.sh` renders into a project session, so project sessions see the pointer; Codex and `agy` read `AGENTS.md` directly. In a project session the path resolves against the workspace root (`$WS_ROOT`), as the skills' pointers do.
3. **`.agent/knowledge/script_header_convention.md`**: after the "Everything else in the header is free prose" paragraph (before the bash example), add one paragraph: "Some scripts print part of their header as help text. That part follows the user rule in [`writing_guide.md`](writing_guide.md), and the rest of the header follows the developer rule."
4. **Skill pointers**, each one line, using the `$WS_ROOT/.agent/knowledge/writing_guide.md` idiom already used for `principles_review_guide.md`:
   - Writers: `plan-task` (step 2 list: "`$WS_ROOT/.agent/knowledge/writing_guide.md` — wording of the plan and of commit messages"), `address-findings` (Guidelines: one bullet), `document-project` (References: one line, "user documentation and developer documentation rules"), `design-discussion` (step 7, "Record", where the skill writes design text: "Text written into a document, an issue or a comment follows `$WS_ROOT/.agent/knowledge/writing_guide.md`."). Its sentence "Never use an issue or PR number as a name" stays: it is stricter than the guide's number rule and has its own reason.
   - Reviewer: `review-code` only, in its governance-context list: "`$WS_ROOT/.agent/knowledge/writing_guide.md` — for text the change adds or edits. Report a break only when it would mislead a reader or leaves out the reason for something; put all of them in one suggestion, not a must-fix." `review-plan`, `review-issue` and `triage-reviews` get no pointer: it would have them judge the wording of plans, of the owner's own issues and of review comments, and add review rounds over wording.
   - `unh-brand-guidelines`: one line at the top of its Tone of Voice section: "In projects where this skill applies, its style wins over the workspace writing guide."
   - `.agent/knowledge/host_standing_rules.md` row "Every issue or pull request number carries a plain-words label": append "The general rule is in `writing_guide.md`." in the Source cell. The row stays because it holds the host's rule and its reason.
5. **`.agent/knowledge/principles_review_guide.md`**: add a Consequences Map row: "Documents, code comments, issues, PR text or commit messages written or edited | Follow `.agent/knowledge/writing_guide.md`. A reviewer reports a break only when it would mislead a reader or leaves out the reason for something, and puts all of them in one suggestion, not a must-fix". Reviewers reach the guide through this row and through the `review-code` list above. There is no hook or test for wording (README goal "Quality of the work": "A safeguard has to earn its cost"); the guide says so.
6. **`.agent/knowledge/README.md`**: one line under "Agent Workflows" for the guide.

Left out on purpose: `brainstorm`, `research`, `inspiration-tracker` (text goes to the user or into digests; their wording rules are about shell safety or size); `sitrep`, `orchestrator`, `run-issue`, `run-issue-light`, `audit-project`, `onboard-project`, `audit-workspace` (their layout rules are about their own output to the user, where the user's preferences come first; the guide does not restate them); `docs/design.md`, `docs/fork_parity.md` and `skill_workflows.md` need no line (the design's "Instruction layers" section already covers `AGENTS.md` pointers and knowledge files; no fork row concerns it; no skill is added). `.github/copilot-instructions.md` mentions none of the replaced bullets, so no adapter change.

## The guide: full text of `.agent/knowledge/writing_guide.md`

````markdown
# Writing Guide

How to write documents, code comments, issues, pull requests, commit messages and replies, in the workspace and in the projects worked on from it. The guidelines are adapted from documentation and commenting guidelines proposed by Val Schmidt (https://github.com/valschmidt).

## Which rules apply

For text written to the user (replies, questions, reports), the user's own preferences come first. They cover how agents write to that user, and anything the user wants stricter than this guide. They live in the user's own instruction files for each tool, outside this repository. In a project that has its own style, that style comes first. Otherwise this guide applies.

This guide applies to new and existing text. Updating existing text is separate work: a change does not have to rewrite text it does not otherwise touch. No hook checks it. In a Standard or Deep review, the `review-code` skill reads the new or edited text against it (see the consequences map in `principles_review_guide.md`).

## Plain prose

A slogan is easy to approve and hard to check, and text approved in that style has turned out not to say what its owner meant. The points below keep a statement checkable.

- Use a heading that names the topic, such as "Losing data". A slogan such as "Don't lose what can't be rebuilt" does not say what the section covers.
- Write complete sentences. Strings of fragments joined by commas, colons and semicolons are hard to read, and one dense sentence is usually clearer as two plain sentences and an example.
- Say which program or person does what, and when. Do not write that a program or a file "says" or "knows" something when that hides which program does the work.
- Use "must" and "must not", and state the exceptions. Use "always" and "never" only for a rule that has no exception.
- State what is true instead of a balanced contrast such as "an inconvenience, not a loss".
- Keep bold for words that need it. A bold lead phrase on every bullet makes a list harder to scan.
- Be concise. Divide a long document into sections or pages.
- Start a reply with the answer or the action, and give the reasoning after it.

Before and after, from a design document:

> Before: **Don't lose what can't be rebuilt.** The records about sources are never lost. A tile is never thrown away or written over unless it can be rebuilt from recordings that can be reached.

> After: **Losing data.** Most of the store is built from recordings, so a lost or damaged tile can usually be rebuilt. A few things can't be rebuilt and need protecting: corrections, exclusions, tags and footprints, which are written by people or tools and aren't kept anywhere else; tiles on a machine that can't reach the recordings they came from; and data a builder holds in memory that hasn't been written to disk yet. The store's tools must not delete or overwrite any of these.

## User and developer documentation

**User documentation** is for people who use the software. Describe what it does now and how to use it. Leave out how it was developed: bugs that were fixed, earlier versions, and issue and pull request numbers.

**Developer documentation** is for people who change the software. It includes code comments and design documents. Explain why something is done the way it is. Cite an issue, a pull request or a decision record where it helps, but give the reason in the text too, so the reader doesn't have to look it up.

If a file serves both, put each in its own section, with the user section first.

A script header serves both. The part a script prints as help text follows the user rule, and the rest follows the developer rule (see `script_header_convention.md`).

## Code and comments

- A comment explains why the code does what it does, and the parts a newcomer would find hard. The aim is not more comments overall.
- A variable name describes what the variable holds, or a comment defines it.
- Cite a paper or an algorithm where it is implemented and in the documentation, with equation numbers where possible. Open the source before citing it (see "Verify Before Claiming" in `AGENTS.md`). Say when a cited source is a preprint.
- When general code was first built around one case, the documentation presents that case as an example, not as the purpose.
- A bug fixed in another project's library is not documented as part of this project. A workaround that remains in this project's code gets a short comment saying why it is there, so that nobody removes it by mistake.
- A routine configuration change gets no comment, or one line. The reason goes in the commit message.

## Issues, pull requests and reports

- An issue, a pull request or a report starts with what the work is, for a reader who has no context.
- Each issue or pull request number comes with a few words saying what it is.
- Pull request titles and summaries say what kind of change it is: new code, reuse of something existing, or configuration only.
- A problem report gives the symptom, the cause and the evidence. Proposed fixes go in a separate part.
- Describe how another project works without judging it. Report bugs plainly, with evidence.
- An image's aspect ratio is never changed.
````

## Files to Change

| File | Change |
|------|--------|
| `.agent/knowledge/writing_guide.md` | New; the text above |
| `AGENTS.md` | Line 72 replaced (above) |
| `.agent/knowledge/script_header_convention.md` | One paragraph |
| `.agent/knowledge/principles_review_guide.md` | One Consequences Map row |
| `.agent/knowledge/README.md` | One index line |
| `.agent/knowledge/host_standing_rules.md` | Source cell of the number-label row |
| `.claude/skills/{plan-task,address-findings,document-project,design-discussion,review-code,unh-brand-guidelines}/SKILL.md` | One line each (above) |

## Prior Art

The owner's decision comment and Val Schmidt's proposed guidelines are the source. The skills' existing wording rules (sitrep, host standing rules, review-code "What changed", UNH tone of voice) were read and are kept: they govern their own output. Nothing new is built.

## Serves

Goal "Quality of the work" under `README.md#workspace-goals` ("Documentation, code and designs are concise and distilled, so a newcomer can grasp them without much effort"); `docs/design.md#instruction-layers`, which covers `AGENTS.md` pointers and knowledge files.

## Design Picture

No change to the design picture. The guide is reference material read by skills and reviewers, like `principles_review_guide.md`.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | The guide is about 60 lines and fits a two-minute read; pointers go only where they change what an agent writes or reviews |
| Put each thing at the level it applies to | Workspace-wide default; user preferences stay in his files; a project's style wins in that project |
| Enforce what matters, as simply as possible | Advice with no hook; reviewers apply it through the consequences map. No test for wording and no test that pointers exist (README goal "Quality of the work": a safeguard has to earn its cost) |
| A change includes its consequences | Index line, consequences row, number-label row and design-discussion pointer updated in the same pull request |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0013 | No | Usual progress entries only |
| New or edited ADR | No | The owner's decision comment is the record |
| Instruction-file rule (`AGENTS.md`, Ask First) | Yes | One line replaced; the owner approved it on 2026-12-16 and is shown the exact line before the merge |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `AGENTS.md` | Adapters if affected: `.github/copilot-instructions.md` does not repeat the bullet | Yes (none needed) |
| `AGENTS.md` "Communication Standards" | `test_session_start_layer.sh` checks the section exists and has a body; the project layer renders it | Yes (run) |
| A skill | The workspace plugin is read from the checkout at `/home/roland/agent_workspace` (`claude plugin list` shows "Read from" that path, not a cached copy), so a merged edit is live in other Claude Code sessions when that checkout is updated; no user-tier refresh is needed for Claude Code. Codex and `agy` read `SKILL.md` by path from `.claude/skills/`; an installed Codex or `agy` plugin copy is refreshed by the commands in `agent_cli_compatibility.md` | Yes (stated) |
| Knowledge file added | `.agent/knowledge/README.md` | Yes |
| `script_header_convention.md` | `test_generate_script_reference.sh` mentions the file; the generated reference must not change | Yes (run) |

Suites to run (from grepping the tests for the text edited): `test_agents_md_budget.sh`, `test_session_start_layer.sh`, `test_skill_paths.sh`, `test_checkpoint_269.sh`, `test_generate_script_reference.sh`, `test_project_integration_audit.sh`, `test_review_code_convergence.sh`, `test_issue_repo.sh`; then `pre-commit` on the changed files. Per the standing rule, touched suites only; the host runs the full pass.

## Open Questions

- None for the owner beyond showing him the `AGENTS.md` line before the merge. One loose end: `claude plugin list` shows the workspace plugin as "disabled" in this listing although ADR-0020 says it is enabled at user scope; not checked further here, and it does not change the plan.

## Estimated Scope

Single PR; 12 files (6 plus 6 skills), mostly one line each.
