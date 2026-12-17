# Agent Onboarding (Containerized / Unknown Agents)

For agents without a framework-specific instruction file.

**If your framework has a dedicated file, use that instead:**
- Claude Code: [`CLAUDE.md`](../CLAUDE.md) (auto-loaded)
- Codex CLI and Antigravity (`agy`): [`AGENTS.md`](../AGENTS.md) (read directly); CLI differences in [`knowledge/agent_cli_compatibility.md`](knowledge/agent_cli_compatibility.md)
- GitHub Copilot: [`.github/copilot-instructions.md`](../.github/copilot-instructions.md)

## Setup

```bash
# 1. Configure git identity (the email derives from this checkout's git
#    user.email as <local>+<framework>@<domain>; source it in the checkout
#    you commit in)
# Host-based (shared workspace):
source .agent/scripts/set_git_identity_env.sh --agent <framework> "<model-id>"
# Container/isolated:
.agent/scripts/configure_git_identity.sh --agent <framework>

# 2. Check workspace status
.agent/scripts/dashboard.sh --quick
```

See [`AI_IDENTITY_STRATEGY.md`](AI_IDENTITY_STRATEGY.md) for the full identity decision tree.

## Core Rules

See [`AGENTS.md`](../AGENTS.md) for the shared workspace rules all agents must follow.

Key points:
- Never commit to `main` — use worktrees for isolation
- Never `git checkout <branch>` without understanding the worktree context
- AI signature required on all GitHub Issues/PRs/Comments
- Use `--body-file` for `gh` CLI, not inline `--body`

## Starting Work

```bash
# Create isolated worktree for your issue
# Workspace infrastructure work:
.agent/scripts/worktree_create.sh --issue <N> --type workspace
source .agent/scripts/worktree_enter.sh --issue <N> --type workspace
# For tools with per-command shells:
WT_PATH=$(.agent/scripts/worktree_enter.sh --issue <N> --type workspace --print-path)
eval "$(.agent/scripts/worktree_enter.sh --issue <N> --type workspace --shell-snippet)"

# Project repo work:
.agent/scripts/worktree_create.sh --issue <N> --type project
source .agent/scripts/worktree_enter.sh --issue <N> --type project
# For tools with per-command shells:
WT_PATH=$(.agent/scripts/worktree_enter.sh --issue <N> --type project --print-path)
eval "$(.agent/scripts/worktree_enter.sh --issue <N> --type project --shell-snippet)"
```

## Workflow Skills

Reusable workflow procedures are documented at the repo root in `.claude/skills/*/SKILL.md`.
Despite the directory name, these are plain markdown and can be read by Codex,
Copilot, Gemini, or any other agent. When asked to review an issue, plan a
task, review a PR, brainstorm, or run research, read the corresponding
`SKILL.md`, and the `references/` files it points to, and follow its steps.

Available workflow skills: `review-issue`, `plan-task`, `review-plan`,
`review-code`, `brainstorm`, `design-discussion`, `research`,
`audit-workspace`, `audit-project`, `gather-project-knowledge`,
`onboard-project`, `unh-brand-guidelines`,
`triage-reviews`, `address-findings`, `run-issue`, `run-issue-light`
(a trial, run only on an issue the owner names for it), `orchestrator`
(its dispatching needs Claude Code; a Codex or Gemini host follows it
by hand),
`skill-importer`, `document-project`, `issue-triage`, `test-engineering`,
`inspiration-tracker`, `sitrep`, `analyze-permissions`, and `start-task`
(Claude Code only: other agents use `worktree_create.sh` and
`worktree_enter.sh`, above).

`run-issue` (Claude Code only) drives an issue through the whole loop
above end to end, dispatching each phase via the Agent tool and pausing at
`AskUserQuestion` checkpoints — see
`.agent/knowledge/review_loop_lifecycle.md` and
`.claude/skills/run-issue/SKILL.md`. Codex and `agy` agents keep driving the
loop by hand, one skill at a time.

`address-findings` closes the loop between a review and its re-review: it
works the open checkboxes of the latest `## Integrated Review` or
`## Local Review (Pre-Push)` entry, one atomic commit per fix, and writes
`## Implementation`.

`review-code` has two modes: pass a PR number/URL for post-push review
of an open PR, or pass `--branch [<base-ref>]` for local pre-push
self-review against a base ref.

## References

- [`AGENTS.md`](../AGENTS.md) — Shared workspace rules (all agents)
- [`AI_IDENTITY_STRATEGY.md`](AI_IDENTITY_STRATEGY.md) — Identity configuration
- [`WORKFORCE_PROTOCOL.md`](WORKFORCE_PROTOCOL.md) — Multi-agent coordination
- [`WORKTREE_GUIDE.md`](WORKTREE_GUIDE.md) — Worktree patterns
- [`../docs/design.md`](../docs/design.md) — System design
- Project repo `.agents/README.md` — Per-repo agent guide (if present)
