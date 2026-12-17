# Agent CLI compatibility guide

Use this guide to choose how a workspace feature should run under more
than one agent CLI. For workspace architecture and implementation
decisions, see the [cross-CLI integration design](../../docs/agent-cli/design.md).

## What was checked

Some rows below were observed in this workspace. The rest come from each
CLI's own documentation and have not been tried here. Check those before
building on them.

| Section | Observed in this workspace | From the CLI's documentation only |
| --- | --- | --- |
| Instruction discovery | Claude Code's `@AGENTS.md` import (`CLAUDE.md`) | Codex and `agy` load order and override files |
| Skill discovery | The Claude plugin (ADR-0018, ADR-0020). Codex 0.173.0 and `agy` 1.5.23 installing it, with namespacing on Codex only and a project skill in `.agents/skills/` winning on `agy` (2026-12-03, see the [integration design](../../docs/agent-cli/design.md#current-state)) | Repository and user skill folders for Codex, `agy`'s user skill folder and `skills.json` |
| Session startup and working directory | Claude's `SessionStart` hook; Codex shell calls not sharing state | Codex and `agy` startup hooks, `agy` shell and sandbox behavior |
| Delegation and messaging | Claude Code sub-agents and user-initiated messages between sessions | Codex and `agy` sub-agents, sessions and remote control |
| Headless execution and results | All three, through the review runners `_cli_review.sh` and `_agy_review.sh` | Codex `--json` and `--output-schema` |

## Compare CLI mechanisms

### Instruction discovery

| CLI | How project instructions load |
| --- | --- |
| Claude Code | Loads `CLAUDE.md`. An `@path/to/file` line in that file can import shared instructions, with relative paths resolved from the importing file. |
| Codex CLI | Loads `AGENTS.md` from the repository root down to the working directory. At each level, `AGENTS.override.md` takes precedence over `AGENTS.md` in the same directory. |
| Antigravity CLI (`agy`) | Loads `AGENTS.md`, `GEMINI.md`, and customization roots (`.agents/`, `.agent/`, `_agents/`, `_agent/`) from the launch directory up through the repository root, then global `~/.gemini/config/`. |

Keep shared instructions in one source. Where a host uses a different
entry file, use its documented import or a short instruction to read
the shared file. Check the instructions loaded from both the repository
root and any subdirectory the workflow supports. See
[Claude Code instruction imports](https://code.claude.com/docs/en/memory#import-additional-files),
[Codex instruction discovery](https://learn.chatgpt.com/docs/agent-configuration/agents-md),
and [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/).

### Skill discovery

| CLI | Repository skills | User-scoped skills | Invocation |
| --- | --- | --- | --- |
| Claude Code | `.claude/skills/` | `~/.claude/skills/` or a user-installed plugin. The workspace plugin gives its skills a namespace. | `/<skill>` or `/<plugin>:<skill>` |
| Codex CLI | `.agents/skills/` | `~/.agents/skills/` or an installed plugin. Codex follows symlinked skill directories. | Select from `/skills` or mention `$<skill>`. Plugin skills are listed as `<plugin>:<skill>`. |
| Antigravity CLI (`agy`) | `.agents/skills/` or `.agent/skills/`, plus `skills.json` (`entries` / `inherits`, with `include_only` / `exclude`) | `~/.gemini/config/skills/`, `~/.gemini/config/skills.json`, or an installed plugin. `agy plugin install <dir>` converts a Claude Code plugin. Workspace skills override global skills on name collisions, and a project skill wins over a plugin skill of the same name. | `/<skill>` in the interactive CLI (progressive disclosure). Plugin skills are not namespaced. |

See [Claude Code skills](https://code.claude.com/docs/en/skills),
[Codex skills](https://learn.chatgpt.com/docs/build-skills#where-codex-loads-local-skills),
and [Antigravity skills](https://antigravity.google/docs/skills). The
[Copilot adapter](../../.github/copilot-instructions.md) covers workspace
setup for Copilot.

Keep shared skill content in `SKILL.md` and use each client's discovery
mechanism. Check how the client handles a user skill with the same name
as a project skill before choosing names or writing skill-to-skill
handoffs. Until the skills move to `.agents/skills/` (see the
[integration design](../../docs/agent-cli/design.md#migrating-claude-specific-items)),
a Codex or `agy` session in the workspace checkout reads a skill's
`SKILL.md` by path from `.claude/skills/`. Despite the folder name, they
are plain Markdown instructions.

A carved skill (issue 258; `design-discussion` is the first) also keeps
reference files in a `references/` folder beside its `SKILL.md`, and its
`SKILL.md` names each one by a path relative to its own folder, at the
step that needs it. Claude Code gives the skill's base directory when the
skill is invoked, so the path resolves in the checkout and in the
plugin's copy. `.claude-plugin/plugin.json` lists whole skill
directories, so `references/` ships with the plugin. Not tested: a real
plugin install following a `references/` pointer, whether `agy plugin
install`'s conversion keeps the sub-folder, and a Codex or Copilot
session that reads a skill by path and follows the pointer. Codex's
source cuts a skill's main prompt at 8,000 bytes. Every carved skill's
entry file is larger than that, so a Codex session that applies the cut
gets only the entry file's first 8,000 bytes; not tested.

An installed Codex plugin is a cached copy of its package. For a local
marketplace, register the package with `codex plugin marketplace add`
and install it with `codex plugin add <plugin>@<marketplace>`. Rebuild a
staged package when its sources change, then rerun the install command
to refresh the cached copy. A fresh skill scan reads the installed copy.
An installed `agy` plugin is also a copy, under
`~/.gemini/config/plugins/<plugin>/`. Rerun `agy plugin install <dir>` to
replace it after the sources change.
See [Codex plugin packaging](https://developers.openai.com/plugins/build/plugins),
[Antigravity plugins](https://antigravity.google/docs/build-plugins),
and the [integration design](../../docs/agent-cli/design.md#current-state)
for the tested workspace setup.

### Session startup and working directory

| Capability | Claude Code | Codex CLI | Antigravity CLI (`agy`) |
| --- | --- | --- | --- |
| Load context at startup | `SessionStart` runs from Claude settings. The workspace uses it to render context for the registered project. | `SessionStart` can be configured in user or trusted project settings. It accepts plain text or structured context output. | `SessionStart` in `.agents/hooks.json`, `.agent/hooks.json`, or `~/.gemini/config/hooks.json` receives camelCase JSON on stdin (`cwd`, `workspacePaths`, `conversationId`, `modelName`) and returns `injectSteps` (such as a `systemMessage`) on stdout. Also supports `PreToolUse`, `PostToolUse`, `PreInvocation`, `PostInvocation`, and `Stop` as synchronous `command` hooks. |
| Select where a command runs | Workspace recipes can enter a worktree in the session shell. | Use an explicit working directory for each tool call. A directory change in one shell call does not carry into the next. | Each `run_command` call starts a fresh shell at the workspace root; directory changes and `export`/`source` do not persist across calls. Its documentation describes a terminal sandbox (no network or writes outside the workspace unless approved) whose use depends on the mode and the host; not tried here. |

See the [workspace startup hook](../../.claude/hooks/session_start_project_layer.sh),
[Codex hooks](https://learn.chatgpt.com/docs/hooks#sessionstart),
[Antigravity hooks](https://antigravity.google/docs/hooks),
[Antigravity sandbox](https://antigravity.google/docs/sandbox), and
[worktree guide](../WORKTREE_GUIDE.md). For Antigravity's repository and
user configuration layers, see
[Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/).

For shared scripts, pass the working directory or resolve it explicitly.
Where shell state does not carry between calls (Codex, `agy`), a sourced
`worktree_enter.sh` does not persist. Use `--print-path` when a caller
needs the path for later commands, or `--shell-snippet` for one command
that needs the `cd` and the worktree variables:

```bash
# Replace 107 with the issue number. The command after && runs only
# when the lookup succeeded.
WT_PATH=$(.agent/scripts/worktree_enter.sh --issue 107 --type workspace --print-path) && git -C "$WT_PATH" status
SNIPPET=$(.agent/scripts/worktree_enter.sh --issue 107 --type workspace --shell-snippet) && eval "$SNIPPET" && git status
```

A bare `eval "$(...)"` succeeds even when the lookup fails, and the next
command then runs in the original checkout.

Set the actual runtime identity in the shell that performs the signed
operation, and pass the model you are actually running:
`source .agent/scripts/set_git_identity_env.sh --agent <codex|antigravity|...> "<your-model-id>"`.
Without the model, `--agent` and `--detect` fall back to a default
model from `framework_config.sh`, which may not be the one running. Keep project and repository checks in the
scripts, since the CLI controls sandboxing and approvals. See the
[identity strategy](../AI_IDENTITY_STRATEGY.md).

### Delegation and messaging

| Scope | Claude Code | Codex | Antigravity CLI (`agy`) |
| --- | --- | --- | --- |
| Within a group of agents | Agent-team members can message teammates by name. | The parent can send follow-up instructions to its subagents and collect their results. | Native subagents (`invoke_subagent`, `define_subagent`, `send_message` with `inherit`, `share`, or `branch` workspaces), Python orchestration (`run_workflow`), and user-invoked `/swarm` on a shared message board. |
| Between independent sessions | Claude documents messages from other Claude Code sessions. | Some clients expose follow-up prompts by thread ID. Check what the current client exposes before relying on this mechanism. | Local conversations can be resumed (`agy -r <id>` / `agy -c`) or managed programmatically via the local HTTP+JSON `conversations` API. |
| Across machines | The workspace owner uses Remote Control-enabled sessions for user-initiated messages across machines. | Availability depends on the client and must be verified for the intended setup. | `--remote-control` exposes a locally running session for remote interaction. `--remote-agent` runs the conversation in a remote environment. Agent-to-agent delivery across machines remains unverified. |

See [Claude agent teams](https://code.claude.com/docs/en/agent-teams#context-and-communication),
[Claude Remote Control](https://code.claude.com/docs/en/remote-control),
[Codex subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents#orchestration-and-thread-controls),
[Antigravity Remote Control](https://antigravity.google/docs/remote-control/),
and [Antigravity Remote Agents](https://antigravity.google/docs/remote-agents).
The workspace uses direct messages for user-initiated coordination.
Automated workflow handoffs use issue records. See the
[workspace wait patterns](agent_wait_patterns.md) for running and
monitoring background work.

### Headless execution and results

| CLI | Prompt and final result | What the workspace review runner checks |
| --- | --- | --- |
| Claude Code | The runner sends the prompt on stdin to `claude -p --output-format json` and reads `.result` from the result object. | The exit code, result subtype, structured error fields, and a nonempty result. |
| Codex CLI | The runner sends the prompt on stdin to `codex exec` and reads the file named by `--output-last-message`. | The exit code and a nonempty final-message file. An aborted turn can exit zero with no final message. |
| Antigravity CLI (`agy`) | The runner sends a `stream-json` prompt on stdin in print mode and reads the final `result` event from the output stream. | The exit code, timeout signal, result status, and response. The runner also records tool denials that affect a usable result. |

Give the caller a common result contract and let each runner interpret
its CLI's output. Test an interrupted or denied run alongside a successful
one to verify that partial output cannot pass as a completed result. See
the [Codex and Claude runner](../scripts/_cli_review.sh) and the
[Antigravity runner](../scripts/_agy_review.sh).

For repeatable reviews, record the actual model and reasoning effort
when the host reports them, along with duration and token usage where
available. Keep event logs separate from findings. For Codex, the
current runner checks that the final file is nonempty. A workflow that
parses findings also needs to validate their shape. Codex can emit
JSONL events with `--json` and constrain the final answer with
`--output-schema`; an adapter can validate that result and render the
shared review format. See [Codex execution options](https://learn.chatgpt.com/docs/developer-commands?surface=cli#codex-exec).

## Validate a portable feature

1. **Define the behavior the user needs.** Name the CLI, client surface,
   and session scope the feature should support. Identify which parts can
   use shared scripts and which depend on host discovery or tool APIs.
2. **Test from a fresh session.** Set up the feature through the intended
   entry point and check both discovery and execution. For project
   features, use an external registered project when supported and check
   an unrelated directory if the feature should be scoped to registered
   projects. Avoid relying on another host's existing configuration
   unless that dependency is part of the design.
3. **Exercise the relevant boundaries independently.** For example,
   check project resolution separately from startup context, command
   working directory separately from permission prompts, and local
   subagent messaging separately from cross-session or cross-machine
   delivery.
4. **Repeat on each target host.** Record the CLI version, client,
   configuration, and result in the issue or design that owns the change.
   Use failures to identify the smallest host-specific change, and update
   this guide when the results establish a reusable pattern.
