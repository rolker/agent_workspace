# Plan: A private folder per root for research and inspiration

## Issue

https://github.com/rolker/agent_workspace/issues/729

## Context

`research` and `inspiration-tracker` write only public, committed digests: the workspace's under
`.agent/knowledge/`, a project's under `.agents/workspace-context/`, and tracker clones in the main
tree's `.agent/scratchpad/inspiration/<name>/` (`.claude/skills/inspiration-tracker/SKILL.md:87-104`).
Nothing has a private place. The approved design (`docs/design.md`, "Research and inspiration",
Target, on branch `feature/issue-723`, PR #725 still open) adds a private folder per root, named by a
per-machine setting with a default outside every repository, a private list inside it, and the rule
that private material is read only on request and reaches public text only on the owner's yes. It
also says: "The private folder may be a git repository of its own, a private one for example; the
folder lookup refuses only a folder inside the workspace's or a registered project's repository, and
the setting then has to name another place."

Order: this waits for #725 (the design section it moves from Target to Now). It does not wait for
#393 (host decision, for the owner's veto): #393's first pull request (branch `feature/issue-393`)
touches neither `_project_registry.sh` nor `project_setting.sh`; its second (plan step 7) edits both.
Whichever of this and that second pull request lands later rebases onto the other.

## Approach

1. **One key, `private_folder`, in both places.** Workspace: `.agent/settings.local`, read with
   `settings_get` (`_settings.sh:78`; it expands `~/` and returns a relative value as is). Project:
   `.agent/projects.d/<name>`: add to `_PROJECT_FILE_KEYS` (`_project_registry.sh:901`), a case in
   `_project_file_value_error` (951) that takes an absolute or `~/` path and refuses a relative one.
   The helper (step 2) also refuses a relative value from either place, so the workspace's
   `settings.local` is covered too. Every type reads it (the skills, not the adapter), so neither
   `unused_settings` file changes; the header says so, as for `background_checks` (167-172). A parent
   root has no `.agent/projects.d` file: its setting is the `private_folder=` field of its line in
   `.agent/projects.local` (each root has its own folder).
2. **One helper, `.agent/scripts/private_folder.sh`** (the only place the path and list logic lives):
   - `path [--dir <d>]`: the root from `session_root.sh`; the key's value, else the default
     `~/.local/share/agent_workspace/private/<root name>/` (`workspace` for the workspace, the
     registered name for a project; a project named `workspace` with the key unset is refused, asked
     to set the key). Refuses only a folder inside the workspace's repository or a registered
     project's repository, worktrees included: take the folder's nearest existing ancestor, ask
     `git -C <it> rev-parse --path-format=absolute --git-common-dir`, and compare with the same for the
     workspace and for each registered root (from a worktree this prints the main checkout's `.git`,
     as the Makefile's `WS_ROOT` and `validate_workspace.py:288` rely on). A registered root that is
     no repository (a `ros2_colcon` parent folder) is compared by path prefix. A folder that is its
     own repository, or inside an unrelated one, is accepted. Calls `registry_require_root`
     (`_project_registry.sh:785`), creates the folder with umask 077, prints the path.
   - `is-private <name>`: exit 0 when the name is on the list, 1 when not; prints nothing.
   - `add source|topic <name>`: appends to the list once (idempotent).
   - `scan`: read-only. Resolves the folder without creating it or calling `registry_require_root`;
     no setting, no folder or no list exits 0. Reads text on stdin and exits 1 when a line contains a
     `source` entry, printing the line number only, never the entry. No subcommand prints the list.
   - Gets a row in `.agent/user_tier_scripts.txt` (with `registry_require_root` before any write, as
     `test_user_tier_guard.sh` requires) so project sessions reach it through `$WS_ROOT`.
3. **Folder layout** (only what is needed): `private_list` (one `source <name>` or `topic <text>`
   per line, `#` comments), `research_digest.md` (the public digest's format),
   `inspiration_registry.yml` (the public registry's schema, private sources only),
   `inspiration_<name>_digest.md`, and `clones/<name>/` for a private source's clone.
4. **`research` skill**: before drafting, ask the helper whether the topic is private; an unlisted
   topic is asked about once (private or public) and the answer recorded with `add`. A private entry
   goes to `<folder>/research_digest.md`: no worktree, issue, branch or PR (nothing in a repository
   changes). With no one to ask (a dispatched phase, an unattended run), the item is private and
   nothing public is written.
5. **`inspiration-tracker` skill**: a private source lives in the private registry, is cloned under
   `<folder>/clones/`, and its digest is written in the folder; same ask-once and unattended rule.
6. **The public-write rule** in `research`, `inspiration-tracker` and `brainstorm`: the private
   folder is read only when the owner's request asks for it (brainstorm's Load context, from line 59,
   does not list it). A public write that draws on a private item (digest, roadmap line, issue,
   comment, commit message, branch name, PR body) is shown to him first, naming the private item, and
   made only on his yes for that text; a private source is never named. Stated once in a new
   knowledge note, `.agent/knowledge/private_research.md`, which the three skills cite. The note also
   says: the hook (step 7) checks workspace commits only, not a project repository's; and a private
   folder that is a git repository should ignore `clones/` (each clone is a repository of its own).
7. **A mechanical backstop for sources** (ADR-0004): `.agent/scripts/check_private_sources.sh`, a
   workspace hook `check-private-sources` on the `pre-commit` stage (staged added lines, from
   `git diff --cached -U0`) and the `commit-msg` stage (the message file), feeding each to
   `private_folder.sh scan`; it names the file and line, never the entry. `gh_create_pr.sh` runs the
   same scan on the PR body. Read-only throughout; no list (CI, a fresh machine) passes. Topics are
   not matched (prose rule only). Making the commit-msg stage run, in `.pre-commit-config.yaml`:
   - `default_install_hook_types: [pre-commit, commit-msg]`, so the existing `$(PRE_COMMIT) install`
     in the `repair` recipe (`Makefile:146`) and `setup-dev.done` (`Makefile:200`) installs both hooks;
     the recipes themselves need no change. Today the config has neither key and the main checkout's
     `.git/hooks` holds only `pre-commit`.
   - `default_stages: [pre-commit]`. Checked: today `pre-commit run --hook-stage commit-msg` runs
     check-yaml, check-merge-conflict, mixed-line-ending, no-commit-to-branch and every local hook
     without `stages:` (19 of 22 hooks have none); with `default_stages: [pre-commit]` it runs none.
     The new hook names both stages itself.
   - A machine already set up keeps its stamp, so `make setup` does not reinstall:
     `validate_workspace.py` (hook check at 280-328) reports a missing `commit-msg` hook next to an
     installed `pre-commit` hook and says "Run: make repair".
8. **Sit-rep**: no change. `sitrep_root.sh:476` reads only the tracked
   `.agent/knowledge/research_digest.md`; private entries never reach it. The knowledge note says so.
9. **Leak test**, recorded in the PR: fixture `private_list` with `source example-source` and a
   private digest entry carrying a marker string; a brainstorm on a related topic writes nothing with
   the marker; a public write that uses the entry stops and names it; `git status` in the workspace and
   a registered project is unchanged after a private write.
10. **Design**: move the private-folder bullets to Now, drop "Proposed:", rewrite the Now bullet
    "Everything both skills commit is public", add a change-log row.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/private_folder.sh` (new, `chmod +x`) | path, is-private, add, scan |
| `.agent/scripts/tests/test_private_folder.sh` (new, `chmod +x`) | unset gives default; `~/`; relative refused from `settings.local` and from `projects.d`; refused inside the workspace checkout, a workspace worktree, a registered project root, a project worktree and a registered non-repository root; accepted when the folder is its own git repository and when inside an unrelated repository; worktree session reads the main checkout's settings; missing folder created 700; project key; `workspace` name clash; add idempotent; is-private exit codes; scan creates nothing, passes with no list, fails naming the line only |
| `.agent/scripts/_project_registry.sh` | key in list, header, value check |
| `.agent/scripts/tests/test_project_registry.sh` | key accepted on both types, relative refused |
| `.agent/scripts/_settings.sh`, `.agent/settings.local.example`, `.agent/projects.local.example`, `project_setting.sh` header | document the key |
| `.agent/user_tier_scripts.txt` | the helper's row |
| `.agent/scripts/check_private_sources.sh` (new, `chmod +x`), `gh_create_pr.sh` | step 7 |
| `.agent/scripts/tests/test_check_private_sources.sh` (new, `chmod +x`) | staged line and message refused, file and line named, entry not printed; no list passes; PR body scanned |
| `.pre-commit-config.yaml` | the hook; `default_install_hook_types`; `default_stages` |
| `.agent/scripts/validate_workspace.py` | missing `commit-msg` hook reported |
| `.agent/scripts/tests/test_precommit_hook_path.sh` | in its sandbox, `pre-commit install` with the workspace config writes `hooks/commit-msg` (skipped, and said so, when no `pre-commit` is installed); `--hook-stage commit-msg` runs only `check-private-sources`; validate reports a missing `commit-msg` hook |
| `.claude/skills/research/SKILL.md`, `inspiration-tracker/SKILL.md`, `brainstorm/SKILL.md` | steps 4-6 |
| `.agent/knowledge/private_research.md` (new) | the rule, layout, unattended case, hook limit, `clones/` |
| `.agent/knowledge/script_reference.md` | regenerate (`generate_script_reference.sh --write`) |
| `docs/design.md` | step 10 |

## Prior Art

`_settings.sh` and `project_file_get` already read both setting places; taken as is. `capture.sh`'s
inbox shows a per-machine file outside the repository. XDG's `~/.local/share` is the conventional
place for per-user data (the approved default). A secrets-scanning hook (as in gitleaks-style tools)
is the pattern for step 7, reduced to a list match; no new tool is adopted. pre-commit's own
`default_install_hook_types` and `default_stages` install and confine the commit-msg stage; no
hand-written `.git/hooks` script. The `--git-common-dir` comparison is the one the Makefile,
`validate_workspace.py` and `worktree_create.sh` already use to find a worktree's main checkout.

## Serves

Trust, control and information (`README.md#trust-control-and-information`) — `docs/design.md#research-and-inspiration`

## Design Picture

Yes: `docs/design.md#research-and-inspiration` (private-folder bullets Target to Now, the Now bullet
on public-only output, change log), in this PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Enforce what matters, as simply as possible | Path and list logic in one tested helper; sources backed by a hook that installs with the existing recipes; topics stay prose |
| Put each thing at the level it applies to | One key, per root, in the root's own settings place |
| A change includes its consequences | Examples, headers, user-tier list, script reference, design, tests listed |
| Test what breaks | Each refusal and each accepted repository case tested; commit-msg install tested; leak test recorded |
| Ask about what matters | Ask once per unlisted item; unattended means private |
| Only what's needed | Five-item layout; no index or schema beyond the existing registry's |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| ADR-0003 | Yes | Helper takes the root from `session_root.sh`; no project name in the repo; tests use `example-source` |
| ADR-0004 | Yes | Helper + hook + tests before prose |
| ADR-0016 | Yes | Skills call `$WS_ROOT/.agent/scripts/private_folder.sh`; user-tier marker and manifest row |
| ADR-0017 | Yes | Design section updated in the same PR |
| ADR-0013 | No | No new entry type |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| Project settings keys | `test_project_registry.sh`, examples, `project_setting.sh` header | Yes |
| New scripts | `script_reference.md`, user-tier manifest and guard test | Yes |
| Skill flows | knowledge note; `make generate-skills` only if a description changes | Yes |
| Hook install types and default stages | `validate_workspace.py` check, hook-path test; machines already set up run `make repair` once | Yes |
| `_project_registry.sh`, `project_setting.sh` | #393's second pull request edits both; the later one rebases | Yes (stated in Context) |
| Worktree rule for a private-only run | `AGENTS.md` Skill Worktree Exception | No — #728 (owner approval) |
| Diplomatic public text | tracker digests | No — #378 |

## Open Questions

- Mechanism, for the owner's veto: the key is named `private_folder`; the workspace's root name in
  the default path is `workspace` (a project named `workspace` must set the key); the hook matches
  `source` entries only and runs at the pre-commit and commit-msg stages; this does not wait for
  #393 (the later pull request rebases).
- `default_stages: [pre-commit]` stops existing hooks without `stages:` from also running at the new
  commit-msg stage; each machine already set up needs `make repair` once (validate says so).
- A private-only run makes no worktree (nothing in a repository changes). If the owner wants that
  said in `AGENTS.md`, it goes with #728's change to the same rule.

## Estimated Scope

Single PR, after #725 merges.
