# Plan: design-discussion stops for a multi-repository project: the root has no repository, its package repositories do

## Issue

https://github.com/rolker/agent_workspace/issues/596

This plan is Part A of three. The pull request says `Part of #596`, not `Closes #596`.

## Context

`design-discussion` Step 0 ("A project that uses no issues is not supported yet") reads the `github` and `issues` facts of `project_integration_audit.sh --facts` at the session's root. For a multi-repository project the root is a plain folder holding clones, so the facts say `github: no` and the skill stops before any tracked write. The anchor-issue bullet also assumes the issue is the root's: drafts go in "a worktree made by the root's own route for issues", and the later steps run `gh` against one `<owner/repo>`.

Already in place and reused as they are:

- `run-issue` and `worktree_create.sh` take a qualified issue `owner/repo#N` with `--layer` and `--package-repos` (ADR-0012) and make a package worktree; the owning repository's checkout inside it holds the issue's records.
- `records_home_root` (`_resolve_work_plans_dir.sh`, issue 726) names the home repository from the `home_repo` setting; `project_setting.sh list <name>` prints its result as the `# home_repo:` line, or the refusal with the `project_setting.sh set <name> home_repo=<repo>` hint.

The owner decided where records go (issue 727, 2026-12-09, kept when that discussion was shelved: "Issues live with the repository"; "Each repository keeps its own records branch, close to its code; the home repository keeps project-wide records only"; issue 393, 2026-12-08: a default repository, with targeted work landing in the appropriate one). So this plan does not ask him again.

## Approach

All changes are in `.claude/skills/design-discussion/SKILL.md`, Step 0, plus the skill's test. Wording follows `writing_guide.md`, and examples use made-up names (`acme_stack`, `acme_core`, `acme_nav`), never a real project.

1. **Anchor repository rule** (Step 0, "Anchor issue"). Rewrite the bullet so the anchor names its repository. A part that lives inside one package repository anchors on an issue of that repository, given as `owner/repo#N` with its layer and that repository (`--layer`, `--package-repos`), as `run-issue` takes them. A level that spans the project (the project's own goals, design or roadmap) anchors on an issue of the home repository. Drafts go on that issue's branch in a package worktree made by `/start-task --issue <owner/repo#N> --type project --layer <l> --package-repos <repo>`, so they land on that repository's records branch, not the root's. The home repository is one of the repositories `adapter repos` lists, so it goes through the same route; Step 7's `gh` calls and the draft PR use the anchor's repository (`-R github.com/<owner/repo>`, `gh_create_pr.sh` already refuses a repository that is not the workspace's or a registered project's).
2. **Home repository, found with the existing lookup.** For a project-wide level on a root with no repository, read the `# home_repo:` line of `project_setting.sh list <project>`. When it prints a path, the home repository's name is that checkout's folder name and its `owner/repo` comes from that checkout's `origin`. When it prints `not resolved`, say so plainly, show the refusal, name `project_setting.sh set <project> home_repo=<repo>` (a write on its own yes, from a workspace session since the setting file lives there), and stop before any tracked write. Never fall back to the root and never guess a repository. When the level is one package repository's, the owner names that repository and `home_repo` is not needed.
3. **Step 0's stop rule becomes two cases.** Keep the rule for a root that has its own repository, unchanged. When the root is not the top of a git repository (the audit's `github: no` for that reason), the skill does not stop on the root's `github` and `issues` facts: it runs the existing `gh repo view github.com/<owner/repo> --json hasIssuesEnabled` test on the anchor's repository from item 1 or 2, with the same three outcomes (disabled or unreadable: stop; enabled with no issue yet: offer the first issue as the anchor; enabled: proceed). The root's facts stay as the audit prints them: nothing here makes the audit say the root has a remote. A root whose `github` fact is `no` or `unknown` for another reason (`gh` could not read it, or the folder is a repository `gh` cannot resolve) still stops. Telling the two apart uses a check the skill can run in the text (`git -C <root> rev-parse --show-toplevel` against the root); the implementer confirms against `project_integration_audit.sh` whether its evidence line already separates them, and uses that if it does (no new lookup).
4. **Resume.** Step 1 and Step 7 already read "the anchor issue"; add one sentence in Step 1 that a resumed discussion's anchor may be in a package repository, so the state comment and drafts are read from that repository's issue and branch.
5. **Test** (`.agent/scripts/tests/test_skill_paths.sh`, next to the existing design-discussion block): `has` checks for the new phrases (the qualified anchor with `--layer` and `--package-repos`, the home repository for a project-wide level, the `home_repo=<repo>` hint, the two-case stop rule) and a check that the unconditional "`github` is `no` or `unknown` ... stop" text is gone for a root with no repository. `bash_blocks_parse` already covers new code blocks.
6. **Verify the route, not only the text.** Before finishing, run `worktree_create.sh --issue owner/repo#N --type project --layer <l> --package-repos <home repo>` against the fixture in `test_worktree_create.sh` (a root that is not a git repository with a manifest and `home_repo` set) to confirm the home repository goes through the package route. If it does not, record what refuses, state it in the skill as a limit, and add a test case to `test_worktree_create.sh` only if a script change is needed; the plan makes no script change otherwise.

Later parts of #596, not planned here: Part B, the document lookup (goals, design, roadmap) for a root with no repository, following a setting's path to the repository that owns it; Part C, `sitrep` and `audit-project` reading such a root, with pull requests and CI across its package repositories. Part A's text says only that the document lookup below it is the root's.

## Files to Change

| File | Change |
|------|--------|
| `.claude/skills/design-discussion/SKILL.md` | Step 0 anchor-repository rule, home-repository lookup and unset message, two-case stop rule; one sentence in Step 1 on resuming |
| `.agent/scripts/tests/test_skill_paths.sh` | `has` checks for the new text; check the old unconditional stop is gone |
| `.agent/work-plans/issue-596/plan.md`, `progress.md` | Plan and its entry |

## Prior Art

`run-issue` and `worktree_create.sh` already take qualified package issues, and `records_home_root` and the `home_repo` hint already do the home lookup (`research` uses it for its worktree); both are reused whole. Considered and rejected: a new `design_anchor.sh` lookup script (the review says add no new lookup), and per-package-repository `github` and `issues` facts in the audit (only Part C might need them).

## Serves

README goal "Light touch on projects" (a project keeps its own repositories; the workspace works across them without a footprint on the root) and "Modular" (project-agnostic skills); both read in `README.md` under `## Workspace goals`, checked today. Design: `docs/design.md#worktrees` (the home repository paragraph under its Target: project-wide records go to the home repository, a record about one repository may go to that one) and `docs/design.md#sessions-and-roots`.

## Design Picture

No change to the design picture. `docs/design.md#worktrees` already says project-wide records go to the home repository and a record about one repository may go to that one (issue 726); Part A makes `design-discussion` follow it, which is skill text. The design's only mention of the skill is the Decisions row in `docs/design.md#documentation-layers`, which stays true. Part C changes how sit-rep and audit-project read a root with no repository and will need the design section named then (ADR-0017); Part B may.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Put each thing at the level it applies to | The root's facts stay root-level and honest; the anchor and its records belong to the repository that owns the level. |
| Only what's needed | Reuses the package route, `records_home_root` through `project_setting.sh list`, and the existing `gh repo view` test; adds no script. |
| Enforcement over documentation | The change is skill text, so `test_skill_paths.sh` pins it; step 6 checks the route in a script fixture rather than trusting the text. |
| Keep one current design | No design section changes (see Design Picture). |
| Ask about what matters | No owner question: records placement is decided (727, 393). |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0012 (package worktrees) | Yes | Anchor in a package repository uses its worktree route and qualified issue. |
| ADR-0013 (progress timeline) | Watch | Records land in the anchor repository's work-plans via the records lookup; the skill still writes no `progress.md` entry for a design discussion. |
| ADR-0011 (adapter contract) | Yes | The home repository comes from `adapter repos` through `records_home_root`, not a shell lookup. |
| ADR-0022 (parts with their own design) | Yes | A part in a package repository keeps its design in that repository; the root's design changes only at the boundary. |
| ADR-0017 | Checked | No design change in Part A. |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| design-discussion SKILL.md Step 0 | `test_skill_paths.sh` design-discussion block | Yes |
| The skill's anchor rule | Trial comment on #370 (separate work, the stores lessons) | No, out of scope by the owner's direction |
| Root-with-no-repository reading | `sitrep`, `audit-project`, document lookup | No, Parts B and C |

## Open Questions

None for the owner. Mechanism item for the implementer: whether the audit's `github` evidence separates "not a repository" from "`gh` could not read" (Approach 3), and whether the home repository passes the package route (Approach 6).

## Estimated Scope

Single PR for Part A (one skill file, one test file). Parts B and C are later pull requests under #596.
