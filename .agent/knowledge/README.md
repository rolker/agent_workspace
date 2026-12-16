# Workspace Knowledge

Workspace-level guidance for AI agents. All files in this directory are
version-controlled and apply whichever projects are registered
(`.agent/projects.local`).

## IDE Setup
- **[VS Code Setup Guide](vscode_setup.md)**: Makefile tasks, C++/Python IntelliSense, worktree workflow, and Claude Code extension integration.

## Agent Workflows
- **[Agent CLI Compatibility](agent_cli_compatibility.md)**: Shared workflow patterns, host-specific setup, and external-project verification.
- **[Skill Workflows](skill_workflows.md)**: Per-issue lifecycle sequence, governance skill index, and utility skill catalog.
- **[Host Standing Rules](host_standing_rules.md)**: The owner's standing rules for a session that drives issues and talks to him, each with its reason; read by `/orchestrator` and, by hand, by Codex or `agy` hosts.
- **[Principles Review Guide](principles_review_guide.md)**: Evaluation criteria for workspace principles and ADRs. Used by lifecycle skills (triage, planning, review) and as a manual checklist.
- **[Writing Guide](writing_guide.md)**: How to write documents, code comments, issues, pull requests, commit messages and replies: plain prose, and what goes in user and developer documentation.
- **[Documentation Verification](documentation_verification.md)**: Mandatory verification workflow for writing accurate package documentation. Includes command cookbook and hallucination anti-patterns.
- **[Build & Test](build_and_test.md)**: a project's settings file (`project_setting.sh`), the `make` targets and the project-type adapter they dispatch through (ADR-0011); moved from `AGENTS.md`.
- **[GitHub CLI Patterns](github_cli_patterns.md)**: The PR wrapper, `--body-file`, looking up URLs, `-R` in scratchpad clones, merging from worktrees; moved from `AGENTS.md`.
- **[git-bug-first Pattern](git_bug_usage.md)**: The issue-read and issue-write helpers, sync behaviour and git-bug CLI notes; moved from `AGENTS.md`. ADR-0010 is the decision record.
- **[Background Checks](background_checks.md)**: How to write a check for the nightly background-check runner (`background_checks.sh`): switching checks on per root, the contract, the skip reasons, the read-only rule and the result file.
- **[Script Reference](script_reference.md)**: Every script in `.agent/scripts/` with its one-line summary, generated from the script headers by `generate_script_reference.sh` (issue 711); do not edit it.
- **[Script Header Convention](script_header_convention.md)**: The header every script in `.agent/scripts/` carries (`# Summary:`, `# Sourced: yes`, a Python docstring's first line), which the script reference is generated from and the `script-header-check` hook enforces.
- **[Inspiration Registry](inspiration_registry.yml)**: Tracked external projects for the `/inspiration-tracker` skill. Per-project digests are created alongside this file on first run.

## Project-Specific Knowledge

Project-specific conventions and architecture docs are available via
`.agent/project_knowledge/` (a symlink to the project repo's
`.agents/workspace-context/` directory, created manually or during project
onboarding — no script creates it automatically). This symlink may not exist
if the project repo has not set up `.agents/workspace-context/`.

## Project-Level Agent Guides

Project repositories may contain a `.agents/README.md` at their root with repo-specific
guidance for agents. To create one, use the template at
[`../templates/project_agents_guide.md`](../templates/project_agents_guide.md).

---
*Note: This index is manually maintained. Update it when adding new knowledge files.*
