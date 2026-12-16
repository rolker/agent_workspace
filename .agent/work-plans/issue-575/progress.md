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
