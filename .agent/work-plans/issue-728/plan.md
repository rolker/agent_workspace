# Plan: Research and inspiration-tracker run for projects as well as the workspace

## Issue

https://github.com/rolker/agent_workspace/issues/728

## Context

Issue 726 (home repository, `records_home_root`) and 729 (private folder per root) are merged. `research` already runs in a project session but sends a project whose root is not a git repository to the inbox. `inspiration-tracker` is workspace-only. `skill_worktree_type` in `_worktree_helpers.sh` returns `workspace` for both, and `worktree_create.sh` refuses `--type project` for them. Neither skill ends a run with a summary for the owner. The owner approved the `AGENTS.md` skill-worktree line change on 2026-12-09. Scope is the six Actions of the Issue Review entry; issue 730's pieces (forge accounts, websites, suggested sources) are out.

## Approach

1. **Worktree type per root** — in `_worktree_helpers.sh`, drop the one-type-per-skill rule for `research` and `inspiration-tracker`: `skill_worktree_type` becomes `skill_worktree_types` (or `skill_worktree_type_ok <skill> <type>`) accepting `workspace` or `project` for them, `project` only for `onboard-project`. Update both callers (`worktree_create.sh` line ~466 check and its error text, `merge_pr.sh` line ~634 skill-PR classification, which must keep accepting a skill branch for either type).
2. **Home repository for a project skill worktree** — in `worktree_create.sh` skill+project mode, for `research` and `inspiration-tracker` resolve the checkout to branch from with `records_home_root <project root>` (refusal passes through, naming `home_repo`); `onboard-project` keeps the root's own repository. This is what lets a project whose root is not a git repository get a worktree. `worktree_enter.sh` / `worktree_remove.sh` and `start-task` accept the same pairs.
3. **research skill** — replace the Project digest inbox fallback (SKILL.md ~208-222) with: resolve the home checkout with `records_home_root`, create the skill worktree there, write `.agents/workspace-context/research_digest.md`. The inbox stays only when `records_home_root` fails, and the skill says so (as it does for a failed inbox write).
4. **inspiration-tracker skill** — add the `$WS_ROOT` idiom (with `|| echo .`) and `session_root.sh` as `research` does; step 3 and the add flow (step 11) pick `--type workspace` or `--type project --project <name>` by root. The root's tracked list and per-source digests live in its records place: `.agent/knowledge/inspiration_*` for the workspace, `.agents/workspace-context/inspiration_registry.yml` and `inspiration_<name>.md` in the home repository for a project (the project path follows `research`'s `.agents/workspace-context/` convention). Private list and digests stay in the root's private folder as today, never in the registry or a commit.
5. **End-of-run summary** — new final step in both skills: what is new and what it means for the root's work, written for the owner, no source list. A summary that draws on a private item stays in the conversation or the private folder and is never committed or put in a PR body.
6. **Dependent text** — `AGENTS.md` Skill Worktree Exception: replace the last sentence by one saying `research` and `inspiration-tracker` use `--type workspace` for the workspace and `--type project --project <name>` for a project root, `onboard-project` project only (owner approval 2026-12-09 in the commit message; check the 200-line budget). Also `worktree_create.sh` header and `--help` text, `_worktree_helpers.sh` comments, `start-task/SKILL.md` allowlist line (~265), `docs/design.md` (below).
7. **Check `sitrep_root.sh`** — reads the workspace digest only; confirm no change is needed for a project session, or note a follow-up issue.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_worktree_helpers.sh` | Types accepted per skill; comment |
| `.agent/scripts/worktree_create.sh` | Type check and error text; home-repo resolution for skill+project; header and `--help` |
| `.agent/scripts/merge_pr.sh` | Skill-branch classification uses the new helper |
| `.claude/skills/research/SKILL.md` | Project digest through `records_home_root`; end-of-run summary |
| `.claude/skills/inspiration-tracker/SKILL.md` | Project-session support, per-root records place, worktree by root, end-of-run summary |
| `.claude/skills/start-task/SKILL.md` | Allowlist line |
| `AGENTS.md` | Skill Worktree Exception sentence (owner-approved 2026-12-09) |
| `docs/design.md` | Research and inspiration: move Target bullets (one set of skills, summaries at end of run) to Now, drop "Until the research skill writes there (#728)", revise Status; Worktrees skill text; Decision register row |
| `.agent/scripts/tests/test_worktree_create.sh`, `test_merge_pr_skill.sh` | Tests below |

## Prior Art

The `onboard-project` skill route already makes a skill worktree of a project root's repository (`worktree_create.sh` ~910) and `records_home_root` (issue 726) already resolves the home checkout; both are reused. `research` already has the project-session pieces. Nothing new is built beyond the type rule and the two skill rewrites.

## Serves

The workspace goal that agents learn from outside work and keep what they find: `docs/design.md#research-and-inspiration` (and `docs/design.md#worktrees` for the skill-worktree text).

## Design Picture

Yes. `docs/design.md#research-and-inspiration`: the "one set of skills for every root" and end-of-run summary bullets move from Target to Now (the rest of Target, 730 and 378, stays; Status adjusted). `docs/design.md#worktrees`: skill worktrees may be of a project's home repository. Decision register row in the same PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design update in the same PR, incl. register row |
| Enforcement over documentation | The type rule is in code and tested; `AGENTS.md` sentence changed with it |
| Private stays private | Private list and digests stay in the private folder; summaries drawn on private items are not committed; tests assert no private name reaches the public registry |
| Put each thing at the level it applies to | Public entries to the root's own repository |
| Only what's needed | 730 pieces left out |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0017 | Yes | Design section and register row |
| ADR-0013 | Yes | Plan and later entries on the timeline |
| ADR-0016 | Yes | `$WS_ROOT` idiom with fallback in the tracker |
| ADR-0010/0012 | No | |

## Consequences

| If we change... | Also update... | Included? |
|---|---|---|
| Skill worktree types | `worktree_create.sh` check, `merge_pr.sh` classifier, `test_merge_pr_skill.sh` (~344), `test_worktree_create.sh` | Yes |
| `AGENTS.md` line 140 | start-task text, design Worktrees | Yes |
| Project digest location | `sitrep_root.sh` | Checked in step 7; follow-up if needed |

## Tests

- `test_worktree_create.sh`: `--skill research --type project --project <p>` and `--skill inspiration-tracker --type project --project <p>` create a worktree in the project's home repository (git-root project, and a non-git root with `home_repo` set); the workspace repository gains no branch or worktree. `--skill onboard-project --type workspace` is still refused; an unset `home_repo` on a non-git root is refused naming `home_repo`.
- `test_merge_pr_skill.sh`: a `skill/research-...` and `skill/inspiration-tracker-...` branch is classified as a skill PR for both types; a hand-named branch is not.
- Acceptance: in a fixture project session, create the worktree, commit a digest through it, and assert the project repository has the commit and the workspace repository has none. Each skill's SKILL.md is checked by `test_skill_paths.sh` (existing).
- Any new `test_*.sh` gets `chmod +x`.

## Open Questions

- Home repo for the tracker's project registry: `.agents/workspace-context/` in the home repository (assumed, matching `research`) or the root's `.agent/`? Assumed the former.

## Estimated Scope

Single PR. If the tracker rewrite grows large, split the tracker from `research` plus the script change.
