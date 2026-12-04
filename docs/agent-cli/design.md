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

In a later test with an isolated Codex 0.173.0 configuration, the existing
Claude marketplace and plugin manifests installed without a Codex-specific
manifest. Codex listed all 17 workspace skills with the `agent-workspace:`
namespace from `gz4d`. A separate test project listed both
`audit-project` and `agent-workspace:audit-project`.

Installing from the workspace root cached the full checkout, about
717 MB, including the machine-local registry. A staged package with just
the manifests and selected skill directories cached about 652 KB and
preserved discovery and namespacing. After editing a skill in the staged
package, a fresh scan still showed the old description. Re-running
`codex plugin add agent-workspace@agent-workspace` refreshed the installed
copy and the next scan showed the edit. These tests covered installation
and discovery. No installed skill was executed end to end.

In a workspace session, Antigravity (`agy`) auto-loads `AGENTS.md` and
already powers the workspace's Gemini review runner (`_agy_review.sh`).
No `agy` `SessionStart` hook is configured.

In a test with `agy` 1.5.23, a staged copy of the Claude plugin (the
manifests and all 24 skill directories, 752 KB) installed with
`agy plugin install <dir>`, which converts a Claude Code plugin. It
registered the 17 skills in the plugin's list, not the 7 workspace-only
skills, and lists them as `/<skill>` with no namespace. In a test project
with its own `.agents/skills/audit-project`, `/audit-project` ran the
project's copy, and `/agent-workspace:audit-project` was not recognised.
After editing a skill in the staged package, a fresh session still saw
the old text. Re-running `agy plugin install <dir>` replaced the installed
copy and the next session saw the edit. `agy plugin validate` rejects the
workspace's `.claude-plugin/marketplace.json` (its `"source": "./"`), so
`agy` installs from the directory, not the marketplace. These tests
covered installation and discovery. No installed skill was executed end
to end.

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
existing Claude plugin namespace. For Codex, stage the marketplace
and plugin manifests and the selected skill directories in a small
installation package. Point Codex at that package and rebuild and refresh
it when skill sources change. Skills resolve the live workspace
separately when they need its scripts or registry. Verify invocation and
handoffs using the namespaced `audit-project` entry first. Antigravity
installs the same staged package with `agy plugin install`, so the
Claude manifests stay the only plugin manifests. Evaluate Antigravity
against the same workflow once the shared locator is usable.

`agy` does not namespace plugin skills, and a project skill of the same
name in `.agents/skills/` or `.agent/skills/` wins. The owner accepted
this on 2026-12-03: a project's own skill may hide a workspace skill on
`agy`, and a check reports each such clash so it is never silent. Which
step runs that check is open.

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

**Review execution.** Preserve the shared findings format. Evaluate explicit
Codex model and reasoning-effort selection for reproducible and independent
reviews. Validate the findings format separately from run completion, and
capture duration and token counts where available. Track runner changes
separately from the guide and integration design.

## Migrating Claude-specific items

Existing Claude Code mechanisms stay intact while shared logic moves behind
host-neutral boundaries:

The owner decided three of these moves on 2026-12-03: the workspace
location file, the skill source and the startup hook. A file any CLI can
read does not belong in a Claude-specific location.

- **Workspace location file (`~/.claude/agent-workspace-root`). Decided:
  it moves to a CLI-neutral location.** The 17 project-scoped skills read it
  in 123 places with
  `cat ~/.claude/agent-workspace-root 2>/dev/null || echo .`, which falls
  back to the current directory when the file is missing. During the move
  that fallback is silent and wrong: a machine that pulled new skills but
  did not rerun the installer, or an installed Codex or `agy` copy still
  reading the old path, would look for workspace scripts in the project.
  The change therefore includes, as the owner agreed:
  - a missing or invalid location fails loudly instead of falling back to
    the current directory. A session in the workspace checkout itself
    keeps working without the file, as the fallback allows today (the
    user tier is optional, ADR-0016): there the lookup resolves the
    checkout from where it runs, and only a session outside it fails;
  - one shared lookup in place of the copied lines, so a later move is
    one change;
  - the installer's check reports a machine that has only the old file.

  While both files exist, test that they cannot point at different
  checkouts. Open: whether the lookup itself or `user_tier_install.sh
  --check` reports two files that disagree, and where the shared lookup
  lives so that a skill in a project session can call it before it knows
  the workspace path (it cannot be a workspace script reached through the
  file it is meant to read). A candidate path is
  `${XDG_CONFIG_HOME:-$HOME/.config}/agent-workspace/root`. Whether to
  depend on `XDG_CONFIG_HOME`, which two CLIs could see set differently,
  or use a fixed path is open.
- **Skill source (`.claude/skills/`). Decided: the skills move to
  `.agents/skills/`.** Codex and `agy` read that folder without setup, and
  `.claude-plugin/plugin.json` is generated to point there. Six workspace
  scripts (25 lines) and 13 test files (72 lines) name
  `.claude/skills` today. Open: whether `.claude/skills` stays as a symlink
  for Claude Code workspace sessions (untested), and how a Codex or `agy`
  session in the workspace checkout avoids listing each skill twice, from
  the folder and from the user-scope plugin. Claude avoids that with the
  checkout's tracked setting that turns the plugin off.
- **Startup hook (`.claude/hooks/session_start_project_layer.sh`).
  Decided: the context logic moves to a shared script.** It holds the
  registry lookup and context rendering (for example
  `.agent/scripts/render_session_context.sh --cwd <dir> --host <claude|codex|agy>`).
  The Claude hook becomes a thin wrapper, with a Codex plain-text wrapper
  and an `agy` wrapper that formats non-empty output as `injectSteps`
  JSON. Codex and `agy` plugins can also carry a `SessionStart` hook.
  Whether the wrappers ride the plugin or the user configuration is open.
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

## Open questions

- **Stale installed copies.** Codex and `agy` both run plugin skills from
  an installed copy, which keeps the old text until the package is rebuilt
  and reinstalled. How a stale copy is caught is open. The owner's idea:
  sit-rep checks the copy's freshness when it runs in that CLI. The same
  check covers Codex and `agy`. Sit-rep can already run
  `user_tier_install.sh --check`, so the comparison could also live there.
- **`agy` and the workspace's `.agent/` folder.** `agy` reads `.agent/`
  and `.agents/` as its own configuration folders. In the workspace,
  `.agent/` is the workspace's infrastructure (scripts, knowledge,
  `workflows/`, `hooks/`), and after the skills move `.agents/` exists
  too. What `agy` picks up from `.agent/` in a workspace session is
  untested.
- **Where the clash check runs.** The `agy` name-clash report (see Skill
  delivery) could run at install, at onboarding, or in sit-rep. It should
  compare against the skills a session actually sees, not only
  `.agents/skills/` and `.agent/skills/`: `skills.json` entries and
  folders found in parent directories can also supply the winning skill.

## Acceptance evidence

A fresh Codex session in an external registered project, with the Claude
marker absent from its test configuration, discovers and invokes the
plugin's `agent-workspace:audit-project`, resolves the registered project,
and completes the local audit. This
checks the local portion of the skill. Record GitHub-dependent checks
separately when running the full workflow.

A separate startup check verifies that a registered root receives project
context and an unrelated checkout receives none. Record the host,
configuration, and results when repeating the checks in Claude Code
and Antigravity.
