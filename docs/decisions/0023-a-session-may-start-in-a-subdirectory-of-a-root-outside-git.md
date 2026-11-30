# ADR-0023: A Session May Start in a Subdirectory of a Root Outside Git

## Status

**Accepted** (2026-11-30, #503 part 3). Owner decision of 2026-11-30.
Supersedes one sentence of
[ADR-0020](0020-plugin-enabled-once-at-user-scope.md) decision 6:
`session_root.sh` no longer refuses every subdirectory of a root in no
git repository. The rest of ADR-0020, its refusal of a package
repository nested in a root included, stands.

## Context

ADR-0020 decision 6 kept two refusals in `session_root.sh`: a package
repository nested in a root, and a subdirectory of a root in no git
repository. The second has its reason in the settings Claude Code reads:
a session started outside git reads the `.claude/` and `.mcp.json` of
its own directory, so a root's hooks, permission rules and MCP servers
never reach a session in a subdirectory of the root.

A root the manifest tool sets up (`repos-manifest init --distro-dirs`) is
in no git repository and holds one directory per ROS distro,
`<root>/<distro>/`. The owner asked on 2026-11-18 that "the directory the
session is started in decides" the distro, and the `ros2_colcon` adapter
chooses its distro from the directory a call comes from (issue 503
part 1). With the second refusal, a session could not be started in
`<root>/<distro>/`; on a root with several distros, `/run-issue` started
at the root cannot start a package issue at all, since the adapter's
`worktree_repos` there is in none of the distros and is refused.

The question was put to the owner after the plan review of part 3:
"Should part 3 accept a session started inside a distro's directory?"
He answered "Yes, widened (Recommended)", the option reading: "Accept it
when the root has no .claude directory and no .mcp.json at all (F1's
wider condition), and say in the ADR that memory, history and approvals
are per distro directory. Undo: revert one condition and mark ADR-0023
superseded."

## Decision

1. `session_root.sh` accepts a session started in `<root>/<x>/` (or
   below it) of a root in no git repository when the root has no
   `.claude` (any, even an empty directory) and no `.mcp.json` (a file or
   a link). With nothing there, there is nothing of the root's that a
   session in `<x>` would miss. The same reason holds for every directory
   between the root and the session's own (`<root>/<x>/` for a session in
   `<root>/<x>/sub/`): a session started outside git reads the settings
   of its own directory only, so a `.claude` or `.mcp.json` in any of
   them would be missed just as the root's would. As a consequence of
   the owner's condition, those directories are checked too; the
   session's own directory is not, since a session reads what it holds.
2. When the root, or a directory between it and the session's, holds
   either, the refusal stays, and its message names each path found and
   what to do: move or remove it, or put a rule wanted
   in every session in `~/.claude/settings.json`, or start the session at
   the root. Only one root was checked before this decision (the owner's
   `project11`, on 2026-11-30: neither file); a root registered before
   ADR-0020 may still hold the per-root plugin enable in
   `.claude/settings.local.json`, and learns from this message.
3. Memory, history and approvals are per distro directory. Claude Code
   keys a session's memory directory, its session history (resume) and
   its permission approvals by the directory it was started in, so a
   session started in `<root>/<x>/` has its own, separate from a session
   at the root and from one in another `<root>/<y>/`.
4. Still refused under such a root: a directory that is a git repository
   of its own (a package repository, or one of a package worktree's
   repositories), with the nested-repository message; the root's
   registered worktrees directory and everything in it, a repository
   there included, with the worktrees-directory message (a worktree is
   entered from a session at the root); and a dot-directory of the root
   (`<root>/.repos-manifest/`, `<root>/.<name>/` and below), which holds
   the root's own records or tooling, not work.
5. An accepted session's output gains one line, `subdir=<x>`, the first
   path component under the root, printed only then. It names a
   directory, never a distro: `session_root.sh` names no project type,
   and only the type adapter's `session_distro` names a distro (on a
   `ros2_colcon` root it answers from the directory the call comes from).

Undo: revert the one condition in `session_root.sh` (and the `subdir=`
line and the two skill lines that print it), and mark this ADR
superseded.

## Consequences

- On a root the manifest tool set up, a person starts a session in
  `<root>/<distro>/`, and the distro follows into the package worktrees
  that session makes (`.worktree-repos`'s `distro=`), with no flag.
- A session in `<root>/<x>/` reads no `.claude/` or `.mcp.json` of the
  root; the condition guarantees the root holds none. The plugin, enabled
  at user scope (ADR-0020), reaches it.
- What a session at the root remembers, resumes or was allowed is not
  shared with a session in `<root>/<x>/`, and the reverse.
- Adding a `.claude/` or a `.mcp.json` to such a root, or to a directory
  between it and a session's directory, later makes those sessions
  refused again, with the message of decision 2.

## Alternatives Considered

- **Keep the refusal** ("not now"). Rejected by the owner: `/run-issue`
  could not start a package issue on a root with several distros.
- **Accept only when the root has no settings files** (the narrower
  condition first proposed: no `.claude/settings.json` and no
  `.claude/settings.local.json`). Not chosen: a root's other `.claude/`
  content (skills, agents, commands) and `.mcp.json` would silently not
  reach the session.

## References

- [ADR-0020](0020-plugin-enabled-once-at-user-scope.md) — decision 6's
  second refusal, superseded here
- [`docs/design.md`](../design.md), "Sessions and roots"
- [`docs/manifest/design.md`](../manifest/design.md), the distro in a
  session and in a worktree
- `.agent/scripts/session_root.sh`
