# Cross-CLI integration roadmap

The order of work for the [cross-CLI integration design](design.md).
This is a part of the [workspace roadmap](../roadmap.md). Check paths
are relative to the workspace root.

## Direction

| Line | Check |
|---|---|
| The compatibility guide and integration design are available to workspace agents (#661) | `file-exists .agent/knowledge/agent_cli_compatibility.md` ; `file-exists docs/agent-cli/design.md` |
| The workspace location is read from a CLI-neutral file through one shared lookup, and a missing location fails loudly (#681) | |
| The skills live in `.agents/skills/`, and the plugin manifest points there (#682) | `file-exists .agents/skills/audit-project/SKILL.md` ; `file-contains .claude-plugin/plugin.json ./.agents/skills/` |
| Startup context comes from one shared script, with a thin wrapper per CLI (#683) | |
| A fresh Codex session in an external project discovers and runs the local audit without the Claude marker | |
| Codex receives the right project context at startup in a registered root and no project context in an unrelated checkout (#683) | |
| The external-project audit and startup behavior are verified in Claude Code and Antigravity | |
| One real external-project issue completes the manual Codex workflow with worktree, identity, records, build, test, and independent review | |

| Deferral | Revisit check |
|---|---|
| Automating Codex phase dispatch and checkpoints after the manual issue workflow is proven | |
