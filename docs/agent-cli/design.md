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
