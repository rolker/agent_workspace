# Cross-CLI integration design

This part of the [workspace design](../design.md#sessions-and-roots) owns
how agent CLIs find and use the workspace from a registered project. The
[compatibility guide](../../.agent/knowledge/agent_cli_compatibility.md)
helps agents choose portable practices. The [sub-roadmap](roadmap.md)
tracks implementation and acceptance.

## Goals

- Open a supported CLI at an external project and use the same project
  registration, scripts, and workflow records.
- Maintain one source for portable skills. Keep host-specific code at
  skill discovery, session setup, and other boundaries that require it.
- Prove one small workflow in a clean project session before automating
  full issue execution.

## Current state

Claude Code gets workspace skills from a user-scoped plugin and project
context from a startup hook. The code that runs from a project reads
`~/.claude/agent-workspace-root` to locate the workspace checkout. The
registry then resolves the project's own root and settings.

In the `gz4d` baseline, Codex had no workspace skills in its advertised
catalog. It resolved the registered project and ran the local integration
audit by absolute path with the existing marker present. The session also
looked up the project's build and test commands. Worktree creation, build,
tests, the GitHub review loop, and startup context remained untested.

In a workspace session, Antigravity (`agy`) auto-loads `AGENTS.md` and
already powers the workspace's Gemini review runner (`_agy_review.sh`).
However, none of the workspace skills in `.claude/skills/` appear in
`agy`'s catalog (no `.agent/skills.json` or `~/.gemini/config/skills.json`
entry is configured), no `agy` `SessionStart` hook is configured, and
external-project discovery and audit remain untested in `agy`.

## Proposed design

**Workspace location.** A shared resolver should accept an explicit
workspace path, then check a workspace-owned user config file, then fall
back to the existing Claude marker during migration. A candidate path is
`${XDG_CONFIG_HOME:-$HOME/.config}/agent-workspace/root`. Validate the
selected checkout before using its scripts and report a missing or invalid
location explicitly. Keep registry resolution separate so the workspace
checkout and the project root retain distinct meanings.

**Skill delivery.** A user-level setup command can expose the same skill
sources through each installed host's discovery mechanism. Keep the
existing Claude plugin namespace. Evaluate a small set of Codex entry
points beginning with `audit-project`. Check name collisions and how skill
handoffs refer to the installed names. For Antigravity, `skills.json`
(`entries` with `include_only`/`exclude`) in `~/.gemini/config/` (for
external projects) or `.agent/` (for the workspace checkout) can point
directly at the shared skill directory without copying files. Evaluate
Antigravity against the same workflow once the shared locator is usable.

**Startup context.** Reuse the registry lookup and common context text
from the Claude startup hook. Render host-specific skill invocation
instructions where needed. For Antigravity, a thin `SessionStart` wrapper
in `~/.gemini/config/hooks.json` (reading `cwd`/`workspacePaths` from
camelCase stdin JSON and returning `injectSteps`) can supply the same
context. A session outside registered roots receives no project context.
Each skill can resolve the workspace independently when invoked.

**Issue workflow and messaging.** Use the shared scripts and records for
worktree setup, identity, planning, build and test, review, and durable
handoffs. Validate these phases in a real Codex issue before adapting
automated dispatch or checkpoints. Today the owner sometimes asks agents
to message each other about a specific task. Automated workflows use
shared records for handoffs. Keep issue state in those records so another
host can resume.

## Migrating Claude-specific items

Existing Claude Code mechanisms stay intact while shared logic moves behind
host-neutral boundaries:

- **Workspace root marker (`~/.claude/agent-workspace-root`):** Write the
  canonical checkout path to `${XDG_CONFIG_HOME:-$HOME/.config}/agent-workspace/root`
  and keep `~/.claude/agent-workspace-root` in sync during migration. Update
  skill snippets to read the XDG path first and fall back to the Claude marker.
- **Canonical skill source (`.claude/skills/` and `.claude-plugin/plugin.json`):**
  Short term, keep `.claude/skills/` as the single source, commit
  `.agent/skills.json` for `agy` in the workspace, generate
  `~/.gemini/config/skills.json` (`include_only` from `session_scope: project|both`)
  for `agy` in external projects, and symlink into `.agents/skills/` and
  `~/.agents/skills/` for Codex. Longer term, canonical skills can move to
  `.agents/skills/` (discovered natively by both Codex and `agy`), with
  `plugin.json` pointing there and `.claude/skills` kept as a symlink for
  Claude Code workspace sessions.
- **Startup hook (`.claude/hooks/session_start_project_layer.sh`):** Extract
  registry lookup and context rendering into a shared script (e.g.,
  `.agent/scripts/render_session_context.sh --cwd <dir> --host <claude|codex|agy>`).
  Keep `.claude/hooks/session_start_project_layer.sh` as a thin Claude wrapper,
  add a Codex plain-text wrapper, and add an `agy` wrapper that formats non-empty
  output as `injectSteps` JSON for `~/.gemini/config/hooks.json`.
- **User-tier installer (`user_tier_install.sh`):** Add host selection
  (`--host claude|codex|agy|all`) so one command writes the shared root marker
  and configures whichever CLIs are installed without disturbing existing Claude
  installations.
- **Skill tool-name coupling (`SKILL.md`):** After manual workflows are proven
  on Codex and `agy`, replace Claude-specific tool names (`Agent`,
  `AskUserQuestion`) and hardcoded `.claude/skills/` paths in `SKILL.md` files
  with capability-level phrasing and a compact host-tool mapping (Claude:
  `Agent`/`AskUserQuestion`; `agy`: `invoke_subagent`/`ask_question`; Codex:
  subagents/user prompts).
- **Permissions and safety checks (`.claude/settings.json`):** Keep safety
  invariants (worktree, repo targeting, identity) inside `.agent/scripts/` so
  they hold across all CLIs regardless of each host's sandbox or approval model.
  Where `agy` needs equivalent `PreToolUse` auditing or guards, configure them
  in `.agent/hooks.json` against the same underlying checks.

## Acceptance evidence

A fresh Codex session in an external registered project, with the Claude
marker absent from its test configuration, discovers `audit-project`,
resolves the registered project, and completes the local audit. This
checks the local portion of the skill. Record GitHub-dependent checks
separately when running the full workflow.

A separate startup check verifies that a registered root receives project
context and an unrelated checkout receives none. Record the host,
configuration, and results when repeating the checks in Claude Code
and Antigravity.
