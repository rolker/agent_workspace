---
issue: 575
---

# Issue #575 — Rename the brand skill to unh-brand-guidelines and keep it as an example for forks

## Issue Review
**Status**: complete
**When**: 2026-12-16 09:05 -05:00
**By**: claude-code (claude-sonnet-5-5)

**Issue**: #575

### Scope Assessment

**Well-scoped?** Yes. A rename, a narrower description, a fork note and a short Center-repository guidance section fit one small PR. The guidance (README opening, logo, license, copyright, contact) is worded in the issue body, so no design question is left open.
**Right repo?** Yes. The skill stays here, as the owner decided on 2026-12-16.
**Serves**: Light touch on projects (the skill reaches every project through the plugin, so its description must keep it out of non-UNH work) and Easy to use (an example for forks) — `docs/design.md#sessions-and-roots` (ADR-0018, skill delivery through the plugin).
**Design picture?** No change. A rename and content change inside one skill; no part of how the pieces fit changes.
**Dependencies**: none blocking. Related: #742 holds the parts of the guidelines that apply to every project (the cross-reference should point there, not copy them).

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Only what's needed | OK | Keeping the skill and limiting its trigger is smaller than moving the content out. |
| Put each thing at the level it applies to | Watch | The skill is site specific and ships to every project. The only defence is the description wording and the body's opening line; make both say "Center's projects only", and keep the fork note out of the description so it does not widen triggering. |
| Ask about what matters, and show how much | Watch | The license wording must not read as decided, per the owner: suggestions are Val's, MIT/BSD are not approved, Apache-2.0 is used for new ROS packages. The skill text needs the same framing for the contact point ("suggestion, not requirement") and for the whole section ("owner's choice for this skill, not Center policy"). |
| Keep one current design | OK | No design section changes. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0018 plugin skill delivery | Yes | Skill names are the plugin's public names. Renaming changes the invocation (`agent-workspace:unh-brand-guidelines`) for any project that referenced the old one; ADR-0018 line 43 mentions the old name as history and stays unchanged. |
| ADR-0013 progress timeline | Yes | Issue Review entry recorded. |

### Consequences

- References to update: `.agent/AGENT_ONBOARDING.md:67`, `.agent/knowledge/skill_workflows.md:49` (also its trigger text should say Center's projects only), `docs/fork_parity.md` row 28 (the path glob `.claude/skills/brand-guidelines/**`), and the skill's own `name:` line (`.claude/skills/brand-guidelines/SKILL.md:2`) plus its directory.
- Not to change: old work plans and progress files (issues 269, 345, 402, 455), and `docs/decisions/0018-plugin-based-skill-delivery.md:43` (historical).
- The slash command for the skill, if one is generated, changes name; check `make generate-skills` output and the plugin manifest (`.claude-plugin/`) for an explicit skill list. Grep found no other references.
- The skill's name `unh-brand-guidelines` should be checked against the skill-name rules (lowercase, hyphens) by whatever validates skills; run the repo checks.

### Recommendations

- Make the description start with the limit, for example "Only for projects of the UNH Center for Coastal and Ocean Mapping / JHC; do not use elsewhere", ahead of the colour and typography summary.
- Put the fork note in the body, not the description: say the skill is a worked example, and list what to replace (names, colours, typography, logo, editorial style, guidance section).
- Frame the new guidance section as the owner's choice for this skill, not Center policy; license: "ask which license when a repository has none", name no default.
- In the guidance section, keep the contact point as a suggestion and the repository name as not required in the README opening, as worded in the issue.
- Add a one-line pointer to #742 for the guidelines that apply to every project, rather than duplicating them.
- Verify the rename with a final grep for `brand-guidelines` outside old plans and ADR-0018, and run the skill-listing checks (`make generate-skills`, pre-commit).

### Actions
- [ ] Make the description start with the limit, for example "Only for projects of the UNH Center for Coastal and Ocean Mapping / JHC; do not use elsewhere", ahead of the colour and typography summary.
- [ ] Put the fork note in the body, not the description: say the skill is a worked example, and list what to replace (names, colours, typography, logo, editorial style, guidance section).
- [ ] Frame the new guidance section as the owner's choice for this skill, not Center policy; license: "ask which license when a repository has none", name no default.
- [ ] In the guidance section, keep the contact point as a suggestion and the repository name as not required in the README opening, as worded in the issue.
- [ ] Add a one-line pointer to #742 for the guidelines that apply to every project, rather than duplicating them.
- [ ] Verify the rename with a final grep for `brand-guidelines` outside old plans and ADR-0018, and run the skill-listing checks (`make generate-skills`, pre-commit).

## Checkpoint
**Status**: complete
**When**: 2026-12-16 08:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (every action is wording or verification inside the scope the owner set; none changes scope)
**After**: issue-actions
**Decision**: proceed

Read the Issue Review of 2026-12-16 09:05. All six actions go into the plan, with one change to the fifth: the skill text does not point to issue 742. The skill ships to every project, and the writing guide that issue 742 asks for says documentation does not cite the issues it came from. A pointer to the guide itself can be added by the pull request that creates the guide. Undoing this: one line in the skill.

## Plan Authored
**Status**: complete
**When**: 2026-12-16 09:30 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-575/plan.md` at `3391fed0`

Rename the skill directory and name to unh-brand-guidelines, put a Center-only limit first in the description, add a fork note and a guidance section for the Center's repositories, and update the three references. Single PR; no open questions.

## Plan Review
**Status**: complete
**When**: 2026-12-16 09:02 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #575 — Rename the brand skill to unh-brand-guidelines and keep it as an example for forks
**Plan**: `.agent/work-plans/issue-575/plan.md` at `3391fed0`
**Branch**: `feature/issue-575`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One skill and its references; one small PR. |
| Issue alignment | Needs work | Every item of the issue is covered, but the issue and the plan both say the skill ships to every project, and it does not (finding 1). **Serves**: Light touch on projects and Easy to use, under `docs/design.md#sessions-and-roots`; both goals and the anchor exist. |
| File targeting | Needs work | The `docs/fork_parity.md` path names a file in the fork, not here (finding 2). |
| Consequences | Needs work | The planned checks do not cover skill delivery, and the planned grep cannot pass (finding 7). |
| Principle alignment | Needs work | "Verify before claiming": the delivery claim, and "the last section" (finding 3). |
| ADR compliance | Needs work | ADR-0018 decision 2 ships only skills that declare `session_scope: project` or `both`. This one declares neither. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Issue alignment, must fix]** The skill does not reach project sessions. It has no `session_scope` line, it is not in `.claude-plugin/plugin.json`, and `user_tier_install.sh --list-skills` does not print it. So "the skill is loaded for every project" in the fork note is false, and a session started in one of the Center's repositories would not get the new guidance. This needs a decision on what the skill should reach:
   - **A, ship it**: add `session_scope: both`, run `make generate-user-tier-skills`, and commit `plugin.json`. The guidance reaches the Center's repositories, and the description is what keeps it out of other projects. Recommended, because the guidance is for those repositories; the skill calls no workspace scripts, so nothing in it breaks there.
   - **B, leave it workspace-only**: no delivery change, and the plan and the fork note stop saying it is loaded for every project. The guidance then does not reach sessions started in the Center's own repositories.
2. **[File targeting, must fix]** `docs/fork_parity.md` row 28 lists the glob under "Fork paths", which the document defines as relative to the fork's root. The fork's folder is still `brand-guidelines`, so changing the glob makes the record wrong. Leave the glob and add to the row's Note: "`brand-guidelines` is `unh-brand-guidelines` here (#575)."
3. **[Skill text, must fix]** The fork note calls the repository guidance "the last section", but step 5 puts it before "Application Rules", which stays last. The list also leaves out the Overview and Application Rules, which name the Center, its colors and its mission. Replace the last list item with two: "the guidance for repositories (Guidance for the Center's repositories)" and "the Overview, the opening line and the Application Rules, which name the Center".
4. **[Skill text, must fix]** "The repository owner's choice" is ambiguous. In a section about the Center's repositories, an agent will read it as the owner of the repository it is working in. "When it applies to a README or a repository ..., follow it" is also circular. Suggested: "The owner of the agent_workspace repository chose this guidance for this skill. It is not the Center's policy; do not describe it as the Center's policy. Follow it when you write or update the README of one of the Center's repositories, or set up a new repository for the Center."
5. **[Skill text, must fix]** "No license is approved for the Center's repositories" can be read as a Center ruling, or as no license being allowed. Suggested: "If the repository has no license, ask which license to use. Do not choose one yourself: the choice is open, and different repositories use different licenses (new ROS packages, for example, use Apache-2.0)."
6. **[Skill text, should fix]** The limit and the rest of the file do not fully agree:
   - The existing Overview still says to apply the guidelines to "any project artifacts". Change the end of that sentence to "or other artifacts of the Center's projects."
   - The opening line says "the Center" before the body defines it, and gives no help when the project's owner is unclear. Suggested: "Use this skill only for projects of the Center for Coastal and Ocean Mapping / Joint Hydrographic Center (CCOM/JHC) at the University of New Hampshire, called "the Center" below. Do not apply it to any other project. If you cannot tell whether a project is the Center's, ask."
   - The new description drops the "Use when" trigger. After the limit, add: "Use when writing or updating the Center's project documentation, README files, web content or presentations."
   - The logo bullet does not say what to do without the file, or point to the existing rules. Add: "Follow the rules under Logo Usage. If you do not have the official file, ask for it."
7. **[Consequences, should fix]** Two checks in step 7 do not check the rename. `make generate-skills` writes only the `/make_*` commands; run `test_plugin_manifest.sh` and `test_skill_paths.sh` instead. `grep "brand-guidelines"` also matches the new name; use `git grep -nP '(?<!unh-)brand-guidelines'`, which should find only old work plans, ADR-0018 line 43, the `fork_parity.md` row, and the `acme-brand-guidelines` example.
8. **[Skill text, depends on finding 1]** The fork note's last paragraph must match the choice. For A: "Also change the limit in the `description` so it names your institution, and keep the limit first: the description is offered in every project that has the workspace plugin, and it is what keeps the skill out of work it does not apply to. Then run `make generate-user-tier-skills` and commit `.claude-plugin/plugin.json`, so that the renamed skill reaches your projects." For B: "Also change the limit in the `description` so it names your institution, and keep the limit first."

### Summary

The scope is right and the owner's decisions are followed, but the plan rests on a false statement about where the skill is delivered, and one planned edit would make a record wrong. Finding 1 needs a decision; the rest are wording and check corrections that can go into the plan directly.

### Recommended Actions

- [ ] Decide whether the skill ships to project sessions (A) or stays workspace-only (B), and correct the plan's Context, files list and self-check to match (finding 1)
- [ ] Leave the fork path in `docs/fork_parity.md` row 28 and add the new name to its Note (finding 2)
- [ ] Correct the fork note's section reference and add the missing parts to its list (finding 3)
- [ ] Reword the guidance section's opening paragraph (finding 4)
- [ ] Reword the license bullet (finding 5)
- [ ] Align the Overview, opening line, description and logo bullet (finding 6)
- [ ] Replace the two checks in step 7 (finding 7)
- [ ] Reword the fork note's last paragraph for the choice made (finding 8)

## Checkpoint
**Status**: complete
**When**: 2026-12-16 09:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: plan
**Decision**: revise

The owner was asked finding 1 of the Plan Review (ship the skill to project sessions, or keep it in the workspace). His answer: "Q2 A, but consider how to make its use in projects more explicit. Maybe onboarding ask if a brand guideline should be used, and if so, where it is, or help make one. In the case of UNH projects, we would point to this one in the workspace."

A is: ship it (`session_scope: both`, `make generate-user-tier-skills`, commit `plugin.json`).

Host decisions, open to his veto:
- The onboarding question and a per-project brand setting are a separate piece of work, proposed to him as its own issue, not part of this pull request. They change the onboarding skill and the project settings. Undoing this: widen this plan.
- Findings 2 to 8 are accepted as the review words them, with the A text for finding 8. Undoing this: wording edits.

## Plan Authored
**Status**: complete
**When**: 2026-12-16 09:09 -05:00
**By**: claude-code (claude-sonnet-5-5)
**Dispatch**: resumed (agent a998e1384de017127, resume 1 of 3)
**Plan**: `.agent/work-plans/issue-575/plan.md` at `bc3a891e`

Revised for the owner's answer: the skill ships to project sessions (`session_scope: both`, regenerated `plugin.json`), and findings 2 to 8 of the Plan Review are applied (fork_parity Note only, section references, guidance and license wording, Overview, opening line, description trigger, logo bullet, replacement checks, fork note ending). Onboarding questions and a per-project brand setting are separate work.

## Plan Review
**Status**: complete
**When**: 2026-12-16 09:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #575 — Rename the brand skill to unh-brand-guidelines and keep it as an example for forks
**Plan**: `.agent/work-plans/issue-575/plan.md` at `bc3a891e`
**Branch**: `feature/issue-575`
**Serves**: Light touch on projects and Easy to use, under `docs/design.md#sessions-and-roots`

Second review, limited to the eight findings of the first (plan at `3391fed0`) and to problems the revision could have introduced. All eight are resolved, and nothing new was found.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One skill, its references and the regenerated skill list; one small PR. |
| Issue alignment | Good | Covers every item of the issue as it now reads, and the owner's answers of 2026-12-16. Onboarding is left to separate work. |
| File targeting | Good | The fork's path in `docs/fork_parity.md` stays; `plugin.json` is listed. |
| Consequences | Good | The planned checks now cover delivery and the rename. |
| Principle alignment | Good | The delivery statement is now true and is checked. |
| ADR compliance | Good | ADR-0018 decision 2: ships by `session_scope`, with a regenerated manifest. |
| ROS conventions | N/A | Workspace plan. |

### Earlier findings

| Finding | Result |
|---|---|
| 1. Delivery to project sessions | Resolved: `session_scope: both`, regenerated `plugin.json`, Context corrected |
| 2. `fork_parity.md` row 28 | Resolved: the glob stays, the Note gives the new name |
| 3. Fork note's section reference and list | Resolved |
| 4. Who chose the guidance | Resolved: names the owner of the agent_workspace repository, and says it is not the Center's policy |
| 5. License wording | Resolved: says the choice is open and to ask |
| 6. Overview, opening line, description, logo bullet | Resolved |
| 7. Checks | Resolved |
| 8. Fork note's last paragraph | Resolved, with the text for option A |

### Verification

The skill edits, the rename and the regenerated skill list were applied to a scratch copy of the branch, using the plan's own text:

- The front matter parses as YAML, and `user_tier_install.sh --list-skills` prints `unh-brand-guidelines`.
- `test_plugin_manifest.sh`: 12 passed, 0 failed. `test_skill_paths.sh`: 322 passed, 0 failed. `test_user_tier_install.sh`: 358 passed, 0 failed.
- With the two references renamed as well, a search for the old name outside work plans finds only ADR-0018 line 43, the `fork_parity.md` row and the `acme-brand-guidelines` example, as the plan expects.
- Pre-commit was not run on the scratch copy; the plan has it as a step.

### Summary

Ready for implementation. No actions.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 09:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the second Plan Review is ready with no findings, and the owner has answered the one scope question)
**After**: plan
**Decision**: proceed

Read the second Plan Review (ec5499ea): all eight earlier findings resolved, nothing new. The plan follows the owner's answer A (ship the skill to project sessions) and leaves the onboarding question to separate work.

## Implementation
**Status**: complete
**When**: 2026-12-16 09:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-575 at `642c88ac`

- Renamed `.claude/skills/brand-guidelines/` to `.claude/skills/unh-brand-guidelines/`. `SKILL.md` has the plan's text: new name, description, `session_scope: both`, opening line, Overview sentence, "Making a version for your own institution", and "Guidance for the Center's repositories" before "Application Rules". The existing brand content is unchanged.
- Regenerated `.claude-plugin/plugin.json` with `make generate-user-tier-skills` (19 skills, one more than before).
- Updated the skill's name in `.agent/AGENT_ONBOARDING.md`, its row in `.agent/knowledge/skill_workflows.md` (the Center's projects only), and the Note of row 28 in `docs/fork_parity.md`.

**Suites**, each run on its own, before the commit, on the same content:

- `test_plugin_manifest.sh`: 12 passed, 0 failed
- `test_skill_paths.sh`: 322 passed, 0 failed
- `test_user_tier_install.sh`: 358 passed, 0 failed
- `test_design_anchors.sh`: 82 passed, 0 failed
- `test_register_session_root.sh`: 100 passed, 0 failed
- `test_project_file.sh`: 953 passed, 1 failed, in four runs out of four. The failing check is "interrupt: temporary file removed". It fails the same way in the main checkout at `782f67f0`, without this change, and this branch changes no script. The suite names `plugin.json` only for files it makes in its own sandbox. Not fixed here. Likely cause, shown only in a small reproduction and not in the suite itself: the test looks for the file as soon as the outer shell has ended, while the subshell that removes it is still running its cleanup.

**Other checks**

- `user_tier_install.sh --list-skills` prints `unh-brand-guidelines`.
- `git grep -nP '(?<!unh-)brand-guidelines'` finds only work plans, ADR-0018 line 43, the `docs/fork_parity.md` row, and the `acme-brand-guidelines` example.
- Pre-commit hooks passed on the commit, with `validate-script-tests` skipped as the hook rule says. No full pre-commit pass was run.

**Placement**: the plan says the opening line goes "after the Overview heading's text" and also calls it the first line of the body. It is the first paragraph under the Overview heading.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 09:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-575 at `133e0299`
**Base**: main
**Depth**: Deep (reason: 423 changed lines, 379 of them the plan and progress records; a skill definition and a knowledge document are changed)
**Must-fix**: 0 | **Suggestions**: 2
**Round**: 1 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

### Findings
- [x] (suggestion) The fork note does not say to change the `name:` line in the copied `SKILL.md`, and it says to commit only `plugin.json`. Followed literally in a scratch clone, it gives two skills both named `unh-brand-guidelines`, and the manifest and skill-path suites still pass; a commit of `plugin.json` alone would list a folder that is not in the repository. Say "give the folder and the `name:` line in its `SKILL.md` a name that says whose brand it is", and "commit the new folder together with `.claude-plugin/plugin.json`" (found by Gemini and Codex) — `.claude/skills/unh-brand-guidelines/SKILL.md:24`
- [x] (suggestion) The fork note says to copy the folder but not what to do with the original, so the fork's projects are offered both skills. Add, before "Then run `make generate-user-tier-skills`": "If you do not need the UNH version, delete its folder." (found by the Claude reviewer) — `.claude/skills/unh-brand-guidelines/SKILL.md:35`

### Reviewers
- Gemini: ran; one finding of substance (the `name:` line). Its question about a stale manifest entry was checked: there is none. Its note that the Overview gives the full name twice was dropped as minor.
- Codex: ran; one finding of substance (the `name:` line and the commit).
- Claude, fresh context: ran; one finding kept. Two parts dropped: running `make user-tier-install` again (the plugin loads skills from the checkout in place, ADR-0018), and crediting the guidelines' source in the skill (the issue does that, and the plan review settled this wording).

### Checks
- Governance: ADR-0018 is followed (19 skills in `plugin.json`, the same 19 from `--list-skills`). The skill references the consequences map names are updated; the count of 25 skills in `docs/design.md` is still right. No principle concerns.
- Plan: every planned file and text is in the diff, and nothing else is.
- `test_plugin_manifest.sh` 12 passed, `test_skill_paths.sh` 322 passed, `test_design_anchors.sh` 82 passed. The script-test hook ran 80 suites: 79 passed, and `test_project_file.sh` failed, which the Implementation entry reports as failing on main too. The other pre-commit hooks passed on the changed files.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 09:38 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (both suggestions are small fixes to instructions a reader would follow literally)
**After**: publish
**Decision**: address

Read the Local Review (Pre-Push) at 3950a82c: approved, no must-fix, two suggestions, S1 found by both outside reviewers. Following the fork note as written leaves two skills with the same name and a skill list naming a folder that was not committed, so it is fixed before the pull request is opened. Undoing this: revert one wording commit.

## Implementation
**Status**: complete
**When**: 2026-12-16 09:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-575 at `c1fcebb3`
**Addressed**: Local Review (Pre-Push) at `133e0299` (2026-12-16 09:38 -05:00)
**Commits**: c1fcebb3

### Actions
- [x] The note says to rename the copy and the `name:` line in its `SKILL.md`, and to commit the new folder together with `.claude-plugin/plugin.json` — `.claude/skills/unh-brand-guidelines/SKILL.md:24`
- [x] The note says to delete the UNH folder if it is not needed, before `make generate-user-tier-skills` — `.claude/skills/unh-brand-guidelines/SKILL.md:35`

Both fixes are in one commit, since they complete one set of steps. Added beyond the suggestions: "(and the deletion, if you made one)" in the commit step, because otherwise a fork that deletes the folder is not told to commit that.

### Checks
- Followed the note in a scratch clone, with `acme-brand-guidelines` as the copy. Keeping the UNH folder: 20 skills listed, both names present, each with its own `name:`. Deleting it: 19 skills listed, `acme-brand-guidelines` only, and the tree clean after the one commit. The replacement of the brand content itself was not tried.
- `test_skill_paths.sh`: 322 passed, 0 failed
- `test_plugin_manifest.sh`: 12 passed, 0 failed
- Pre-commit hooks passed on the commit, with `validate-script-tests` skipped as the hook rule says. No full pre-commit pass and no other suite was run.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 09:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent abda6c48746e6e537, resume 1 of 3)
**Verdict**: approved

**Branch**: feature/issue-575 at `81bd1827`
**Base**: main
**Depth**: Deep (reason: 480 changed lines in the whole diff, 436 of them the plan and progress records; the fix since round 1 is two sentences in one file)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 2 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Both round 1 suggestions are fixed in `c1fcebb3`: the note now says to rename the copy and its `name:` line, to delete the UNH folder if it is not needed, and to commit the folder changes with `plugin.json`. The fix broke nothing.

### Findings
- [x] (suggestion) The fork note now offers to delete the UNH folder, but not to update the two lists that name the skill, so a fork that deletes it has lists pointing agents at a missing skill, and its own skill is in neither. Add after the sentence about `make generate-user-tier-skills`: "Also update the skill's name in `.agent/AGENT_ONBOARDING.md` and `.agent/knowledge/skill_workflows.md`, and commit those files too." (found by Gemini, Codex and the Claude reviewer) — `.claude/skills/unh-brand-guidelines/SKILL.md:35`

### Judged, not raised
- The note says to change only the limit in the `description`, and "the Center's" stays in the rest of that line (also raised by Codex). The limit decides when the skill is used, and the leftover words are on the line being edited.
- The page title is not in the list of parts to replace. It is the first line of the copied page and names the Center plainly; nothing depends on it.
- The copy keeps the fork note itself. Harmless.
- How the plugin is installed, or moved from another checkout: the installer's own subject, and the note already speaks of projects that have the plugin.
- When the repository guidance applies, and its copyright example: wording the owner accepted or the plan review settled.

### Reviewers
- Gemini: ran; one finding of substance (the two lists).
- Codex: ran; one finding of substance (the two lists).
- Claude, fresh context: ran; the same finding.

### Checks
- `test_plugin_manifest.sh` 12 passed, `test_skill_paths.sh` 322 passed. Pre-commit on the changed files passed with `validate-script-tests` skipped. The full suite was not run.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 09:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (one sentence to add, found by all three reviewers; the cold read after publishing would raise it again)
**After**: publish
**Decision**: address

Read the second Local Review (Pre-Push) at 7ce16d4b: approved, no must-fix, one suggestion (S3). It is fixed before the pull request is opened, together with the reviewer's optional wording "rewrite the `description`". Undoing this: revert one wording commit.

## Implementation
**Status**: complete
**When**: 2026-12-16 09:42 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent adc758b61971dac03, resume 1 of 3)

**Branch**: feature/issue-575 at `cd2138d8`
**Addressed**: Local Review (Pre-Push) at `81bd1827` (2026-12-16 09:41 -05:00)
**Commits**: cd2138d8

### Actions
- [x] The note says to add the new skill's name to `AGENT_ONBOARDING.md` and `knowledge/skill_workflows.md` in the workspace's `.agent` folder, and to take the UNH name out of both if that version was deleted — `.claude/skills/unh-brand-guidelines/SKILL.md:35`

With it, as the handoff asked: "change the limit in the `description`" is now "rewrite the `description`", and the closing paragraph is five numbered steps that say once, at the end, to commit everything together.

The two files are named by their place in the workspace's `.agent` folder, not as `.agent/knowledge/...`: `test_skill_paths.sh` failed on that form (321 passed, 1 failed), because this skill is also used in project sessions.

### Checks
- `test_skill_paths.sh`: 322 passed, 0 failed
- `test_plugin_manifest.sh`: 12 passed, 0 failed
- Pre-commit hooks passed on the commit, with `validate-script-tests` skipped as the hook rule says. No full pre-commit pass and no other suite was run. The steps were not followed in a scratch copy this time.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-16 09:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent abda6c48746e6e537, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-575 at `94e1b947`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

The round 2 suggestion is fixed in `cd2138d8`: step 4 of the fork note names both lists that carry the skill's name. The five steps are correct in order: the copy is named and the UNH folder is deleted before the skill list is regenerated, and the commit comes last and covers every file the steps change.

### Findings
- [ ] No issues found. LGTM.

### Reviewers
- Gemini and Codex: skipped (round-3 convergence check, per handoff).
- Claude, fresh context: ran on the steps only; no findings.

### Checks
- The make target, the manifest generation and both list files were read and match the steps. The steps were not followed in a scratch copy this round.
- `test_plugin_manifest.sh` 12 passed, `test_skill_paths.sh` 322 passed. Pre-commit on the changed files passed with `validate-script-tests` skipped. The full suite was not run.

## Checkpoint
**Status**: complete
**When**: 2026-12-16 09:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (the third review is approved with no findings)
**After**: publish
**Decision**: publish

Read the third Local Review (Pre-Push) at 14ad65b4: approved, nothing open.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 09:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #763 at `445d0839`
**Sources**: 1 (Local Review (Pre-Push) round 3 @ `94e1b947`, covers `445d0839` via bookkeeping)
**Cross-source confirmations**: 0
**CI**: none

The pull request has no reviews, inline comments, conversation comments or checks. Rounds 1 and 2 gave three suggestions; each was read against the skill's text at this head and is fixed. The only changes since round 3 are its own progress records. The old skill name remains only in ADR-0018's history and in the fork's path in `docs/fork_parity.md`, both intended. No test suite was run in this triage.

### Findings
None open.

## Local Review
**Status**: complete
**When**: 2026-12-16 09:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #763 at `445d0839`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 3

### Findings
- [ ] (suggestion) The title "UNH CCOM/JHC Brand Styling" is not clearly in the list of parts to replace ("the opening line" is ambiguous), so a copy can keep the UNH title; name the title there (Codex) — `.claude/skills/unh-brand-guidelines/SKILL.md:33`
- [ ] (suggestion) The steps do not say where to run `make generate-user-tier-skills`; the skill is also read in project sessions, whose folder has no such target; say it is run in your own copy of the workspace repository (Codex) — `.claude/skills/unh-brand-guidelines/SKILL.md:39`
- [ ] (suggestion) The deliberate list of `session_scope: both` skills in the test omits this skill, so a lost scope line plus a regenerated manifest would pass unnoticed; add a check, made only when the folder exists so that deleting the UNH version still passes (Codex) — `.agent/scripts/tests/test_skill_paths.sh:169`

## Integrated Review
**Status**: complete
**When**: 2026-12-16 09:47 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ad7b60e0b8d0244aa, resume 1 of 3)
**Reviews-read**: none

**PR**: #763 at `445d0839`
**Sources**: 1 (Local Review @ `445d0839`, a cold read by Codex only)
**Cross-source confirmations**: 0
**CI**: none

The pull request still has no reviews, comments or checks. All three suggestions were checked against the files and are real, all low severity. None affects the skill as the Center's projects use it: the first two concern someone making a version for another institution, the third a missing safeguard in a test. No test suite was run in this triage, and nothing was fixed.

### Findings
- [x] (suggestion, Local Review @ `445d0839`, Codex) The list of parts to replace does not name the page title, "UNH CCOM/JHC Brand Styling" (line 7). "The opening line" follows "the Overview" there and reads as the Overview's first line, so a copy can keep the UNH title above another institution's rules. Name the title in that item. Round 2 of the pre-push review had judged this not worth raising — `.claude/skills/unh-brand-guidelines/SKILL.md:33`
- [x] (suggestion, Local Review @ `445d0839`, Codex) The steps do not say that the copy is made, and `make generate-user-tier-skills` run, in your own copy of the workspace repository. The skill is also read in project sessions, where that make target does not normally exist. Someone who tries it there gets an error from make, not a wrong result. Say where before the steps — `.claude/skills/unh-brand-guidelines/SKILL.md:39`
- [x] (suggestion, Local Review @ `445d0839`, Codex) The test's fixed list of skills that must declare `session_scope: both` omits this one. `test_plugin_manifest.sh` compares the manifest with the scope lines, so it catches either one changing alone, but not a lost scope line followed by a regenerated manifest: the skill would leave project sessions with both suites passing. Add a check made only when the folder exists, so that deleting the UNH version still passes. `design-discussion` is missing from the same list, from before this change — `.agent/scripts/tests/test_skill_paths.sh:169`

## Checkpoint
**Status**: complete
**When**: 2026-12-16 09:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (three small real fixes; a fix, its check and a triage have taken about five minutes together on this issue)
**After**: findings
**Decision**: address

Read the Integrated Review at 47413641: three open suggestions from the cold read, all judged real and low. All three are fixed before the merge question, and the test's list also gains `design-discussion`, which was missing from it before this pull request. Undoing this: revert the fix commits.

## Implementation
**Status**: complete
**When**: 2026-12-16 09:49 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent adc758b61971dac03, resume 2 of 3)

**PR**: #763 at `f5369c86`
**Addressed**: Integrated Review at `445d0839` (2026-12-16 09:47 -05:00)
**Commits**: d674d6cb, f5369c86

### Actions
- [x] The list of parts to replace names the page title — `.claude/skills/unh-brand-guidelines/SKILL.md:33`
- [x] The note says, before the first step, to work in your own copy (fork) of the workspace repository — `.claude/skills/unh-brand-guidelines/SKILL.md:24`
- [x] The suite checks that `unh-brand-guidelines` declares `session_scope: both` when its folder exists, and `design-discussion`, which does declare it, is in the fixed list — `.agent/scripts/tests/test_skill_paths.sh:169`

### Checks
- The new check, tried on the skill file and then restored (same checksum): with the `session_scope: both` line removed, the suite gives 322 passed, 1 failed, "unh-brand-guidelines should declare session_scope: both (got 'workspace')". With the folder moved away, 322 passed, 0 failed.
- `test_skill_paths.sh`: 324 passed, 0 failed
- `test_plugin_manifest.sh`: 12 passed, 0 failed
- Pre-commit hooks passed on both commits, with `validate-script-tests` skipped as the hook rule says. No full pre-commit pass and no other suite was run.

## Local Review
**Status**: complete
**When**: 2026-12-16 09:51 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent abda6c48746e6e537, resume 3 of 3)
**Verdict**: approved

**PR**: #763 at `2ce8500f`
**Depth**: Deep (reason: 680 changed lines in the whole diff, most of them the plan and progress records; the lead's read was kept to the two fix commits)
**Must-fix**: 0 | **Suggestions**: 1

The three cold-read fixes are right and broke nothing: the list names the page title, the note says to work in your own fork and not in a project, and the suite checks this skill's scope when its folder exists, and `design-discussion`'s always.

### Findings
- [ ] (suggestion) Step 3 says regenerating `plugin.json` makes the new skill reach your projects. That is so only where the plugin was installed from this checkout. Someone who installed it from the original repository and then made a separate clone of a fork gets a regenerated list and no new skill in their projects, with no error. Add to step 3: "If your projects use the plugin from another checkout, run `make user-tier-install` in the main checkout of your copy." Codex rated this must-fix. It is a suggestion here because it affects only someone making their own version, and one command corrects it. Round 2 dropped the same point as the installer's subject; the step's own claim is what is incomplete. Read in `.agent/scripts/user_tier_install.sh` (plugin source and take-over), not run — `.claude/skills/unh-brand-guidelines/SKILL.md:39`

### Judged, not raised
- The check uses the folder, not `SKILL.md` (Gemini): a folder left without its `SKILL.md` fails with a message that names the skill, which is a fair result.
- `design-discussion` in the fixed list (Gemini, Codex): outside the plan, added on purpose and recorded at the checkpoint. It declares `session_scope: both`.
- The Keywords line (Gemini): it is part of the Overview, which the list names.
- The copyright example (Codex) and the Overview's "official" wording next to the repository guidance (Gemini): wording the owner accepted, and the guidance section says itself that it is not the Center's policy.

### Reviewers
- Gemini: ran on the whole diff; nothing of substance.
- Codex: ran on the whole diff; one finding of substance (step 3).
- Claude, fresh context: ran on the two fix commits; no findings.

### Checks
- `test_skill_paths.sh` 324 passed, `test_plugin_manifest.sh` 12 passed. Pre-commit on the changed files passed, shellcheck included, with `validate-script-tests` skipped. The full suite was not run.
- No review comments and no CI checks on the pull request.
- The pull request body says "No script changes", which `f5369c86` made untrue: a test script changed.

## Integrated Review
**Status**: complete
**When**: 2026-12-16 09:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ad7b60e0b8d0244aa, resume 2 of 3)
**Reviews-read**: none

**PR**: #763 at `2ce8500f`
**Sources**: 1 (Local Review @ `2ce8500f`)
**Cross-source confirmations**: 0
**CI**: none

The pull request still has no reviews, comments or checks. The three findings of the previous Integrated Review are fixed in `d674d6cb` and `f5369c86`, read in the diff. The one new suggestion (S4) is real, and the command it proposes is not enough by itself. No test suite was run in this triage, and nothing was fixed.

Outside the files: the pull request body still says "No script changes", and `f5369c86` changed a test script. The body needs correcting before the merge question.

### Findings
- [x] (suggestion, Local Review @ `2ce8500f`, Codex) Step 3 says that regenerating `plugin.json` makes the new skill reach your projects. The plugin reads the skills of the one checkout it was installed from (ADR-0018), so this is true only if that is your copy. With the plugin installed from another checkout, the new skill does not reach the projects and nothing says so. Not a must-fix: it touches only someone making their own version whose plugin comes from another checkout, nothing is lost or damaged, and the Center's projects are not affected. The proposed remedy, `make user-tier-install`, refuses in exactly this case: the installer it runs, tried in a throwaway home folder that named another checkout, stopped with exit 1 and asked for `--force`. Suggested sentence for step 3: "If your projects use the plugin from another checkout, also run `make user-tier-install` in the main checkout of your copy; it stops and tells you how to take over from the other one." — `.claude/skills/unh-brand-guidelines/SKILL.md:39` (deferred: owner's merge answer of 2026-12-16: fixed as part of issue 762)

## Checkpoint
**Status**: complete
**When**: 2026-12-16 10:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: findings
**Decision**: merge

The owner was asked: "Should I merge pull request 763 now, and add the open gap to issue 762 as a comment?" His answer: "yes, use that wording in the guide and merge 763" (the wording is for the writing guide, issue 742). The open gap, S4, is deferred to issue 762, asking at onboarding whether a project follows a brand guideline.
