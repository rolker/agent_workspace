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
that private material is read only on request and reaches public text only on the owner's yes.

Waits for: #393 (records lookup; its first pull request edits `_project_registry.sh` and
`project_setting.sh`, so this adds its key on top after it merges) and #725 (the design section this
moves from Target to Now). The host holds implementation until both merge.

## Approach

1. **One key, `private_folder`, in both places.** Workspace: `.agent/settings.local`, read with
   `settings_get` (`_settings.sh:78`). Project: `.agent/projects.d/<name>`: add to
   `_PROJECT_FILE_KEYS` (`_project_registry.sh:901`), a case in `_project_file_value_error` (951) that
   takes an absolute or `~/` path and refuses a relative one (relative to `.agent/` would land inside
   the workspace repository). Every type reads it (the skills, not the adapter), so neither
   `unused_settings` file changes; the header says so, as for `background_checks` (167-172). A parent
   root reads its own file (each root has its own folder).
2. **One helper, `.agent/scripts/private_folder.sh`** (the only place the path logic lives):
   - `path [--dir <d>]`: the root from `session_root.sh`; the key's value, else the default
     `~/.local/share/agent_workspace/private/<root name>/` (`workspace` for the workspace, the
     registered name for a project; a project named `workspace` with the key unset is refused, asked
     to set the key). Refuses a folder that is, or whose nearest existing ancestor is, inside a git
     work tree, the workspace checkout or a registered root. Creates it with umask 077. Prints the path.
   - `is-private <name>`: exit 0 when the name is on the list, 1 when not; prints nothing.
   - `add source|topic <name>`: appends to the list once (idempotent). No subcommand prints the list.
   - Calls `registry_require_root` (`_project_registry.sh:785`) before creating anything, as
     `test_user_tier_guard.sh` requires of a non-inert entry, and gets a row in
     `.agent/user_tier_scripts.txt` so project sessions reach it through `$WS_ROOT`.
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
   folder is read only when the owner's request asks for it (brainstorm's Load context, 59-111, does
   not list it). A public write that draws on a private item (digest, roadmap line, issue, comment,
   commit message, branch name, PR body) is shown to him first, naming the private item, and made only
   on his yes for that text; a private source is never named. Stated once in a new knowledge note,
   `.agent/knowledge/private_research.md`, which the three skills cite.
7. **A mechanical backstop for sources** (ADR-0004): a workspace pre-commit hook
   (`check-private-sources`, pre-commit and commit-msg stages) that reads the workspace's private
   list through the helper and refuses a staged added line or a commit message containing a `source`
   entry; it names the file and line, never the entry. `gh_create_pr.sh` runs the same check on the
   body. No list (CI, a fresh machine): passes. Topics are not matched (prose rule only).
8. **Sit-rep**: no change. `sitrep_root.sh:476` reads only the tracked
   `.agent/knowledge/research_digest.md`; private entries never reach it. The knowledge note says so.
9. **Leak test**, recorded in the PR: fixture `private_list` with `source example-source` and a
   private digest entry carrying a marker string; a brainstorm on a related topic writes nothing with
   the marker; a public write that uses the entry stops and names it; `git status` in the workspace and
   a registered project is unchanged after a private write.
10. **Design**: move the private-folder bullets to Now, drop "Proposed:", rewrite the Now bullet
    "Everything both skills write is public", add a change-log row.

## Files to Change

| File | Change |
|------|--------|
| `.agent/scripts/private_folder.sh` (new, `chmod +x`) | resolver, list check, add |
| `.agent/scripts/tests/test_private_folder.sh` (new, `chmod +x`) | unset gives default; `~/`; relative refused; inside a git work tree refused; worktree session reads the main checkout's settings; missing folder created 700; unreadable folder; project key; `workspace` name clash; list add idempotent; is-private exit codes |
| `.agent/scripts/_project_registry.sh` | key in list, header, value check |
| `.agent/scripts/tests/test_project_registry.sh` | key accepted on both types, relative refused |
| `.agent/scripts/_settings.sh`, `.agent/settings.local.example`, `.agent/projects.local.example`, `project_setting.sh` header | document the key |
| `.agent/user_tier_scripts.txt` | the helper's row |
| `.agent/scripts/check_private_sources.sh` (new, `chmod +x`) + test, `.pre-commit-config.yaml`, `gh_create_pr.sh` | step 7 |
| `.claude/skills/research/SKILL.md`, `inspiration-tracker/SKILL.md`, `brainstorm/SKILL.md` | steps 4-6 |
| `.agent/knowledge/private_research.md` (new) | the rule, layout, unattended case |
| `.agent/knowledge/script_reference.md` | regenerate (`generate_script_reference.sh --write`) |
| `docs/design.md` | step 10 |

## Prior Art

`_settings.sh` and `project_file_get` already read both setting places; taken as is. `capture.sh`'s
inbox shows a per-machine file outside the repository. XDG's `~/.local/share` is the conventional
place for per-user data (the approved default). A secrets-scanning hook (as in gitleaks-style tools)
is the pattern for step 7, reduced to a list match; no new tool is adopted.

## Serves

Trust, control and information (`README.md#trust-control-and-information`) — `docs/design.md#research-and-inspiration`

## Design Picture

Yes: `docs/design.md#research-and-inspiration` (private-folder bullets Target to Now, the Now bullet
on public-only output, change log), in this PR.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| Enforce what matters, as simply as possible | Path logic in one tested helper; sources backed by a hook; topics stay prose |
| Put each thing at the level it applies to | One key, per root, in the root's own settings place |
| A change includes its consequences | Examples, headers, user-tier list, script reference, design, tests listed |
| Test what breaks | Refusals and the inside-a-repository case tested; leak test recorded |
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
| Worktree rule for a private-only run | `AGENTS.md` Skill Worktree Exception | No — #728 (owner approval) |
| Diplomatic public text | tracker digests | No — #378 |

## Open Questions

- Mechanism, for the owner's veto: the key is named `private_folder`; the workspace's root name in
  the default path is `workspace` (a project named `workspace` must set the key); step 7 adds a
  pre-commit hook that matches `source` entries only. Should the hook also cover topics, or be dropped?
- A private-only run makes no worktree (nothing in a repository changes). If the owner wants that
  said in `AGENTS.md`, it goes with #728's change to the same rule.

## Estimated Scope

Single PR, after #393's first pull request and #725 merge.
