# Plan: Rename the brand skill to unh-brand-guidelines and keep it as an example for forks

## Issue

https://github.com/rolker/agent_workspace/issues/575

## Context

The skill `brand-guidelines` holds the brand rules of the UNH Center for Coastal and Ocean Mapping / Joint Hydrographic Center (CCOM/JHC). The owner decided on 2026-12-16 that it stays in this repository under a name that says whose brand it is, and that it also serves as an example for anyone who forks the workspace and writes guidelines for their own institution. The skill reaches every project through the plugin, so its description must keep it out of work that has nothing to do with the Center. The existing brand content (names, colors, typography, logo rules, AP style, tone) is not rewritten.

## Approach

1. **Rename the directory** with `git mv .claude/skills/brand-guidelines .claude/skills/unh-brand-guidelines` and change the `name:` line to `unh-brand-guidelines`.
2. **Replace the description** (text below), so the limit comes first.
3. **Add a short opening line to the body** saying the skill applies to the Center's projects only.
4. **Add the fork note** as a section after the Overview (text below).
5. **Add the guidance section** "Guidance for the Center's repositories" before "Application Rules" (text below).
6. **Update references**: `.agent/AGENT_ONBOARDING.md` line 67, `.agent/knowledge/skill_workflows.md` line 49 (name, and the trigger text now says the Center's projects only), and `docs/fork_parity.md` row 28 (the glob `.claude/skills/brand-guidelines/**`).
7. **Check**: `grep -rn "brand-guidelines"` finds only old work plans and `docs/decisions/0018-plugin-based-skill-delivery.md` line 43 (history, unchanged). Run `make generate-skills` and check that nothing in `.claude-plugin/` or the generated commands lists the old name (grep of those folders found none). Run pre-commit on the changed files.

### Proposed description

```
description: Only for projects of the UNH Center for Coastal and Ocean Mapping / Joint Hydrographic Center (CCOM/JHC); do not use it for any other project. Applies the Center's brand colors, typography, naming conventions and editorial style to documentation and artifacts, and gives guidance for the README, logo, license, copyright and contact point of the Center's repositories.
```

### Proposed opening line (after the "# UNH CCOM/JHC Brand Styling" heading)

```
Use this skill only for projects of the Center. For any other project, do not apply it.
```

### Proposed fork note

```
## Making a version for your own institution

This skill is specific to one site, but it is also a worked example. To make a version for another institution, copy this folder, give it a name that says whose brand it is (for example `acme-brand-guidelines`), and replace these parts with your own:

- the names and the first-reference rule (Naming Conventions)
- the colors (Colors)
- the typography (Typography)
- the logo rules (Logo Usage)
- the style guide, tone and writing patterns (Editorial Standards)
- the mission statement and institutional details
- the guidance for repositories (the last section)

Also change the limit in the `description` so it names your institution, and keep the limit first: the skill is loaded for every project, and the description is what keeps it out of work it does not apply to.
```

### Proposed guidance section

```
## Guidance for the Center's repositories

This guidance is the repository owner's choice for this skill. It is not the Center's policy, and it must not be described as that. When it applies to a README or a repository you are writing or updating, follow it:

- **README opening.** Start with the project's name and a short description of what it does, followed by a screenshot or figure where one helps. The repository's name is not required.
- **Logo.** Include a CCOM or UNH logo in the README. Use only the official logo file, never a redrawn or recreated one.
- **License.** The README has a one-line license statement, and the repository has a `LICENSE` file. If the repository has no license, ask which license to use. Do not choose one yourself; no license is approved for the Center's repositories, and different repositories use different ones (new ROS packages use Apache-2.0, for example).
- **Copyright.** The README has a copyright line, for example "Copyright © 2026 University of New Hampshire and contributors". Whether every source file also carries a header is each project's choice.
- **Contact (a suggestion, not a requirement).** Consider saying who to contact about the project, and how to cite it if it supports published work. Prefer a group or project contact over one person's email where there is one.
```

## Files to Change

| File | Change |
|------|--------|
| `.claude/skills/brand-guidelines/` | Moved to `.claude/skills/unh-brand-guidelines/` |
| `.claude/skills/unh-brand-guidelines/SKILL.md` | New `name:`, new description, opening line, fork note, guidance section |
| `.agent/AGENT_ONBOARDING.md` | Skill name in the list of workflow skills |
| `.agent/knowledge/skill_workflows.md` | Skill name and trigger text (Center's projects only) |
| `docs/fork_parity.md` | Path glob in row 28 |

## Prior Art

Nothing new is being built. The guidance wording comes from the issue body, which adapts guidelines proposed by Val Schmidt. The other skills' descriptions in this repository were read for the length and style of a `description`.

## Serves

Light touch on projects (the skill reaches every project, so its description keeps it out of non-Center work) and Easy to use (an example for forks), under `docs/design.md#sessions-and-roots`.

## Design Picture

No change to the design picture. A rename and a content change inside one skill.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | Keeping the skill with a narrower trigger is smaller than moving it out. |
| Put each thing at the level it applies to | The site-specific skill ships everywhere, so the limit is in the description and in the first line of the body; the fork note stays in the body so it does not widen when the skill is loaded. |
| Ask about what matters, and show how much | No license is named as a default; the skill says to ask. The contact point is marked a suggestion, and the whole section is marked the owner's choice, not Center policy. |
| Keep one current design | No design section changes. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0018 plugin skill delivery | Yes | The skill's invocation name changes with the rename. The ADR's line 43 mentions the old name as history and is not changed. |
| ADR-0013 progress timeline | Yes | The plan is recorded as a Plan Authored entry. |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| The skill name | The three references above and the generated skill listing | Yes |
| The skill name | Old work plans and ADR-0018 line 43 | No, they are history and keep the old name |
| Guidance that applies to every project | The writing guide that issue 742 asks for | No, a separate change; the skill text does not point to it |

## Open Questions

None.

## Estimated Scope

Single PR.
