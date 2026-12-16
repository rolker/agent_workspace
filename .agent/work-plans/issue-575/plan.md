# Plan: Rename the brand skill to unh-brand-guidelines and keep it as an example for forks

## Issue

https://github.com/rolker/agent_workspace/issues/575

## Context

The skill `brand-guidelines` holds the brand rules of the UNH Center for Coastal and Ocean Mapping / Joint Hydrographic Center (CCOM/JHC). The owner decided on 2026-12-16 that it stays in this repository under a name that says whose brand it is, and that it also serves as an example for anyone who forks the workspace and writes guidelines for their own institution.

Today the skill has no `session_scope` line, so it is not in `.claude-plugin/plugin.json` and sessions started in a project never see it. The owner chose to ship it to project sessions (`session_scope: both`), so the Center's repositories get the guidance. Once shipped, the skill is offered in every project that has the plugin, so its description must keep it out of work that has nothing to do with the Center. The existing brand content (names, colors, typography, logo rules, AP style, tone) is not rewritten.

Asking about a brand guideline during onboarding, and a per-project brand setting, are separate work and are not part of this pull request.

## Approach

1. **Rename the directory** with `git mv .claude/skills/brand-guidelines .claude/skills/unh-brand-guidelines` and change the `name:` line to `unh-brand-guidelines`.
2. **Add `session_scope: both`** to the front matter, after the description, as the other skills do.
3. **Replace the description** (text below), so the limit comes first and the "Use when" trigger follows it.
4. **Change the end of the Overview's last sentence** from "or any project artifacts" to "or other artifacts of the Center's projects."
5. **Add the opening line** after the Overview heading's text (text below).
6. **Add the fork note** as a section after the Overview (text below).
7. **Add the guidance section** "Guidance for the Center's repositories" before "Application Rules", which stays last (text below).
8. **Regenerate the plugin's skill list** with `make generate-user-tier-skills` and commit `.claude-plugin/plugin.json`.
9. **Update references**: `.agent/AGENT_ONBOARDING.md` line 67 and `.agent/knowledge/skill_workflows.md` line 49 (name, and the trigger text says the Center's projects only). In `docs/fork_parity.md` row 28 leave the glob alone, because fork paths are relative to the fork's root and the fork's folder is still `brand-guidelines`; add to the row's Note: "`brand-guidelines` is `unh-brand-guidelines` here (#575)."
10. **Check**, each command on its own:
    - `bash .agent/scripts/tests/test_plugin_manifest.sh` and `bash .agent/scripts/tests/test_skill_paths.sh`, plus any other suite under `.agent/scripts/tests/` that names the changed files (found with grep for the old and new skill name).
    - `git grep -nP '(?<!unh-)brand-guidelines'` finds only old work plans, `docs/decisions/0018-plugin-based-skill-delivery.md` line 43, the `fork_parity.md` row, and the `acme-brand-guidelines` example.
    - `.agent/scripts/user_tier_install.sh --list-skills` prints `unh-brand-guidelines`.
    - Pre-commit on the changed files.

### Proposed description

```
description: Only for projects of the UNH Center for Coastal and Ocean Mapping / Joint Hydrographic Center (CCOM/JHC); do not use it for any other project. Use when writing or updating the Center's project documentation, README files, web content or presentations. Applies the Center's brand colors, typography, naming conventions and editorial style, and gives guidance for the README, logo, license, copyright and contact point of the Center's repositories.
session_scope: both
```

### Proposed opening line

```
Use this skill only for projects of the Center for Coastal and Ocean Mapping / Joint Hydrographic Center (CCOM/JHC) at the University of New Hampshire, called "the Center" below. Do not apply it to any other project. If you cannot tell whether a project is the Center's, ask.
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
- the guidance for repositories (Guidance for the Center's repositories)
- the Overview, the opening line and the Application Rules, which name the Center

Also change the limit in the `description` so it names your institution, and keep the limit first: the description is offered in every project that has the workspace plugin, and it is what keeps the skill out of work it does not apply to. Then run `make generate-user-tier-skills` and commit `.claude-plugin/plugin.json`, so that the renamed skill reaches your projects.
```

### Proposed guidance section

```
## Guidance for the Center's repositories

The owner of the agent_workspace repository chose this guidance for this skill. It is not the Center's policy; do not describe it as the Center's policy. Follow it when you write or update the README of one of the Center's repositories, or set up a new repository for the Center.

- **README opening.** Start with the project's name and a short description of what it does, followed by a screenshot or figure where one helps. The repository's name is not required.
- **Logo.** Include a CCOM or UNH logo in the README, using only the official logo file. Follow the rules under Logo Usage. If you do not have the official file, ask for it.
- **License.** The README has a one-line license statement, and the repository has a `LICENSE` file. If the repository has no license, ask which license to use. Do not choose one yourself: the choice is open, and different repositories use different licenses (new ROS packages, for example, use Apache-2.0).
- **Copyright.** The README has a copyright line, for example "Copyright © 2026 University of New Hampshire and contributors". Whether every source file also carries a header is each project's choice.
- **Contact (a suggestion, not a requirement).** Consider saying who to contact about the project, and how to cite it if it supports published work. Prefer a group or project contact over one person's email where there is one.
```

## Files to Change

| File | Change |
|------|--------|
| `.claude/skills/brand-guidelines/` | Moved to `.claude/skills/unh-brand-guidelines/` |
| `.claude/skills/unh-brand-guidelines/SKILL.md` | New `name:`, description, `session_scope: both`, Overview sentence, opening line, fork note, guidance section |
| `.claude-plugin/plugin.json` | Regenerated skill list |
| `.agent/AGENT_ONBOARDING.md` | Skill name in the list of workflow skills |
| `.agent/knowledge/skill_workflows.md` | Skill name and trigger text (Center's projects only) |
| `docs/fork_parity.md` | Row 28 Note only; the glob stays |

## Prior Art

Nothing new is being built. The guidance wording comes from the issue body, which adapts guidelines proposed by Val Schmidt. Other skills' `session_scope` lines and the existing `generate-user-tier-skills` target are reused for delivery.

## Serves

Light touch on projects (the description keeps a shipped, site-specific skill out of non-Center work) and Easy to use (an example for forks), under `docs/design.md#sessions-and-roots`.

## Design Picture

No change to the design picture. A rename, a delivery flag and a content change inside one skill; ADR-0018's rule that a skill ships when it declares `session_scope: project` or `both` is followed as written.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Only what's needed | Keeping the skill with a narrower trigger is smaller than moving it out. Onboarding and per-project settings are left to separate work. |
| Put each thing at the level it applies to | The site-specific skill is offered in every project, so the limit is in the description and in the first line of the body; the fork note stays in the body. |
| Ask about what matters, and show how much | No license is named as a default; the skill says to ask. The contact point is a suggestion, and the section says it is not the Center's policy. |
| Verify before claiming | The delivery claim is checked with `--list-skills` and the manifest test. |
| Keep one current design | No design section changes. |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0018 plugin skill delivery | Yes | `session_scope: both` ships the skill; the manifest is regenerated. Line 43 of the ADR mentions the old name as history and is not changed. |
| ADR-0013 progress timeline | Yes | The plan is recorded as a Plan Authored entry. |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| The skill name | The two references, the `fork_parity.md` Note, and `plugin.json` | Yes |
| The skill name | Old work plans and ADR-0018 line 43 | No, they are history and keep the old name |
| The fork's folder path in `fork_parity.md` | Nothing; the glob stays because it is the fork's path | Yes |
| Guidance that applies to every project | The writing guide that issue 742 asks for | No, a separate change |
| Asking about a brand guideline in onboarding, a per-project brand setting | The onboarding skill and project settings | No, separate work |

## Open Questions

None.

## Estimated Scope

Single PR.
