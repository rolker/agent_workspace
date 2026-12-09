# Plan: Research and inspiration-tracker run for projects as well as the workspace

## Issue

https://github.com/rolker/agent_workspace/issues/728

## Context

Issue 726 (home repository, `records_home_root`) and 729 (private folder per root) are merged. `research` already runs in a project session but sends a project whose root is not a git repository to the inbox. `inspiration-tracker` is workspace-only. `skill_worktree_type` in `_worktree_helpers.sh` returns `workspace` for both, and `worktree_create.sh` refuses `--type project` for them. Neither skill ends a run with a summary for the owner. The owner approved the `AGENTS.md` skill-worktree line change on 2026-12-09. Scope is the six Actions of the Issue Review entry; issue 730's pieces (forge accounts, websites, suggested sources) are out.

## Approach

1. **Worktree type per root** — in `_worktree_helpers.sh`, drop the one-type-per-skill rule for `research` and `inspiration-tracker`: `skill_worktree_type` becomes `skill_worktree_types` (or `skill_worktree_type_ok <skill> <type>`) accepting `workspace` or `project` for them, `project` only for `onboard-project`. Update both callers (`worktree_create.sh` line ~466 check and its error text, `merge_pr.sh` ~632-648 skill-PR classification, which must keep accepting a skill branch for either type).
   `worktree_enter.sh` and `worktree_remove.sh` check no skill type today: no change (verify by grep, state it in the commit).
2. **Home repository for a project skill worktree (`worktree_create.sh`)** — for `research` and `inspiration-tracker` with `--type project`, set `SKILL_HOME="$(records_home_root "$PROJECT_DIR")"` once (refusal passes through, naming `home_repo`); `onboard-project` keeps `$PROJECT_DIR`. Every place below reads `$SKILL_HOME` instead of `$PROJECT_DIR` for these two skills:
   - the `ROOT_NOT_GIT` / `resolve_worktree_repos` test (~728-731): a skill never calls `resolve_worktree_repos`, and `ROOT_NOT_GIT` must not be true for the skill case;
   - the origin read for `GH_REPO_SLUG` (~744-750): `git -C "$SKILL_HOME" remote get-url origin` (so `GH_REPO_SLUG` is the home repository's slug, not empty for a non-git root; `REPO_SLUG` stays `$PROJECT_NAME`, which is the worktree-directory key);
   - the skill+project block (~909-916): the "top of a git repository" check runs on `$SKILL_HOME`, and `REPO_LINES` first field is `$SKILL_HOME`;
   - the base-branch / fetch / `git worktree add` and the push or draft-PR origin that follow, plus `wt_ensure_exclusion`, take the same repository (read them while implementing; each one that names `$PROJECT_DIR` is changed or listed as unchanged in the commit message);
   - the `.worktree-repos` header records the home checkout, so `worktree_enter.sh`, `worktree_remove.sh` and `find_worktree_by_skill` (keyed on `REPO_SLUG`) find it without change.
3. **`merge_pr.sh` for a non-git root's home repository** — today `PJ_REPO_ROOT` comes from `wt_resolve_project_repo_root` (the registered root, ~414) and `PJ_REMOTE` from its origin (~435), empty for a non-git root; a PR in the home repository is then reachable only through `--repo`, which classes it `package` and refuses skill PRs (~768). Fix: after `wt_resolve_project_repo_root`, when `PJ_REPO_ROOT` is not a git repository and the project has a `home_repo`, set `PJ_REPO_ROOT` to `records_home_root "$PJ_REPO_ROOT"` (refusal passes through, naming `home_repo`) so `PJ_REMOTE`, the PR lookup and the project-PR classification run on the home repository. Skill-PR cleanup (~2811, `_SK_REPO="$PJ_REPO_ROOT"`) then looks in the home repository without further change. The roadmap-worktree and review-gate lookups that read `PJ_REPO_ROOT` (~379 comment) are checked for the same substitution; a non-skill PR of a non-git root keeps its present behaviour unless one of them needs the home checkout, in which case it is listed in the commit.
4. **research skill** — replace the Project digest inbox fallback (SKILL.md ~208-222) with: create the skill worktree (step 2 resolves the home checkout), write `.agents/workspace-context/research_digest.md`, run `check_private_sources.sh` on the written files before the commit (step 5 gives the rule). The inbox stays only when `records_home_root` fails, and the skill says so (as it does for a failed inbox write).
5. **inspiration-tracker skill** — add the `$WS_ROOT` idiom (with `|| echo .`) and `session_root.sh` as `research` does; step 3 and the add flow (step 11) pick `--type workspace` or `--type project --project <name>` by root. Decided by the host (open to the owner's veto): a project's tracker list and digests live in `.agents/workspace-context/` in the project's home repository, beside research's project digest. The root's tracked list and per-source digests live in its records place: `.agent/knowledge/inspiration_*` for the workspace, `.agents/workspace-context/inspiration_registry.yml` and `inspiration_<name>_digest.md` in the home repository for a project (the same digest name as the workspace's) (the project path follows `research`'s `.agents/workspace-context/` convention). Private list and digests stay in the root's private folder as today, never in the registry or a commit. Commits in a project's repository are not covered by the `check-private-sources` hook (design.md ~1385, "rely on the rule alone"), so both skills run `.agent/scripts/check_private_sources.sh <files>` on the list and digests they wrote, before committing in a project repository, and stop on a finding (the script reads a staged diff, so the skill stages first and runs it, as the hook does). The claim is therefore mechanical for these two skills' own writes and rule-only for any other commit; design.md says so.
6. **End-of-run summary** — new final step in both skills: what is new and what it means for the root's work, written for the owner, no source list. A summary that draws on a private item stays in the conversation or the private folder and is never committed or put in a PR body.
7. **Dependent text** — `AGENTS.md` Skill Worktree Exception: replace the last sentence by one saying `research` and `inspiration-tracker` use `--type workspace` for the workspace and `--type project --project <name>` for a project root, `onboard-project` project only (owner approval 2026-12-09 in the commit message). AGENTS.md is at exactly 200 lines: the replacement stays within that one line, so the change adds no line (check with the `agents-md-line-budget` hook). Also `worktree_create.sh` header and `--help` text, `_worktree_helpers.sh` comments, `start-task/SKILL.md` allowlist line (~265), `docs/design.md` (below).
8. **Check `sitrep_root.sh`** — reads the workspace digest only; confirm no change is needed for a project session, or note a follow-up issue.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/_worktree_helpers.sh` | Types accepted per skill; comment |
| `.agent/scripts/worktree_create.sh` | Type check and error text; `SKILL_HOME` for the `ROOT_NOT_GIT` test, origin/`GH_REPO_SLUG`, skill+project block and `REPO_LINES`, worktree add and exclusion; header and `--help` |
| `.agent/scripts/merge_pr.sh` | Skill-branch classification uses the new helper; `PJ_REPO_ROOT` becomes the home checkout for a non-git root |
| `.agent/scripts/worktree_enter.sh`, `worktree_remove.sh` | Unchanged (no skill-type check; found through the `.worktree-repos` header); confirmed by grep |
| `.claude/skills/research/SKILL.md` | Project digest through `records_home_root`; end-of-run summary |
| `.claude/skills/inspiration-tracker/SKILL.md` | Project-session support, per-root records place, worktree by root, end-of-run summary |
| `.claude/skills/start-task/SKILL.md` | Allowlist line |
| `AGENTS.md` | Skill Worktree Exception sentence (owner-approved 2026-12-09) |
| `docs/design.md` | Research and inspiration: rewrite the Now `research` bullet (~1351-1356, no longer "no digest ... inbox"; inbox only when `records_home_root` fails) and the `inspiration-tracker` bullet (runs for every root); move "one set of skills" and end-of-run summary from Target to Now but keep "or to another of the project's repositories when the item is about that one" in Target (not built here); drop "Until the research skill writes there (#728)"; the ~1385 private-sources sentence names the skills' own check; Status; Worktrees skill text; Decision register row |
| `.agent/scripts/tests/test_worktree_create.sh`, `test_merge_pr_skill.sh` | Tests below |

## Prior Art

The `onboard-project` skill route already makes a skill worktree of a project root's repository (`worktree_create.sh` ~910) and `records_home_root` (issue 726) already resolves the home checkout; both are reused. `research` already has the project-session pieces. Nothing new is built beyond the type rule and the two skill rewrites.

## Serves

`README.md#quality-of-the-work` (agents learn from what is already there); design sections `docs/design.md#research-and-inspiration` and `docs/design.md#worktrees` (skill-worktree text).

## Design Picture

Yes. `docs/design.md#research-and-inspiration`: the "one set of skills for every root" and end-of-run summary bullets move from Target to Now, except the "another of the project's repositories" clause, which is not built and stays in Target with 730 and 378; the Now `research` bullet that says a non-git root's entry goes to the inbox is rewritten. `docs/design.md#worktrees`: skill worktrees may be of a project's home repository. Decision register row in the same PR (ADR-0017).

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Keep one current design | Design update in the same PR, incl. register row |
| Enforcement over documentation | The type rule is in code and tested; `AGENTS.md` sentence changed with it |
| Private stays private | Private list and digests stay in the private folder; summaries drawn on private items are not committed; the skills run `check_private_sources.sh` before a project-repo commit and a test exercises it; other project commits remain rule-only (design.md says so) |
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
| Skill worktree types | `worktree_create.sh` check, `merge_pr.sh` classifier and non-git-root project resolution, `test_merge_pr_skill.sh` (~344), `test_worktree_create.sh` | Yes |
| `AGENTS.md` line 140 | start-task text, design Worktrees | Yes |
| Project digest location | `sitrep_root.sh` | Checked in step 8; follow-up if needed |

## Tests

- `test_worktree_create.sh`: `--skill research --type project --project <p>` and `--skill inspiration-tracker --type project --project <p>` create a worktree in the project's home repository (git-root project, and a non-git root with `home_repo` set); the workspace repository gains no branch or worktree. For the non-git root, the worktree's repository is the home checkout, `GH_REPO_SLUG` is the home repository's origin slug (a fixture origin), and `.worktree-repos` names the home checkout. `--skill onboard-project --type workspace` is still refused; an unset `home_repo` on a non-git root is refused naming `home_repo`.
- `test_merge_pr_skill.sh`: a `skill/research-...` and `skill/inspiration-tracker-...` branch is classified as a skill PR for both types; a hand-named branch is not. New case: a non-git root with `home_repo` set, a skill PR in the home repository (stubbed `gh`, as the file's existing cases): merge_pr finds it without `--repo`, classifies it a skill PR, and the cleanup removes the skill worktree from the home repository; with `home_repo` unset the run refuses naming `home_repo`.
- A test for the private check: a project-repo fixture with a private list entry; staging a digest that names it makes the skills' `check_private_sources.sh` step fail, a clean digest passes (`test_check_private_sources.sh` extended or the acceptance case).
- Acceptance: in a fixture project session, create the worktree, commit a digest through it, and assert the project repository has the commit and the workspace repository has none. Each skill's SKILL.md is checked by `test_skill_paths.sh` (existing).
- Any new `test_*.sh` gets `chmod +x`.

## Open Questions

None open. Decided by the host, open to the owner's veto: a project's tracker list and digests live in `.agents/workspace-context/` in the project's home repository, beside research's project digest.

## Estimated Scope

Single PR. If the tracker rewrite grows large, split the tracker from `research` plus the script change.
