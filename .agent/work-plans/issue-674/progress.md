---
issue: 674
---

# Issue #674 — Spin repos-manifest out to rolker/repos-manifest, with its history

## Issue Review
**Status**: complete
**When**: 2026-12-05 12:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #674

### Scope Assessment

**Well-scoped?** Mostly. One extraction, but it bundles four outward steps (create repo, protect branch, register project, transfer issues) and the acceptance includes #675, which is its own issue. Treat #675 as a dependency that follows this one, not as part of its PR, and say so in the plan. `git log --oneline -- tools/repos-manifest tools/ros-manifest` shows 462 commits, near the issue's "about 440".
**Right repo?** Yes. The workspace issue tracks the move; the work after it happens in `rolker/repos-manifest`, which does not exist yet (`gh repo view` fails).
**Serves**: the manifest path of the roadmap (Path 6) -- `docs/design.md#registry-and-adapters`; none of the README goal sections names it more closely
**Design picture?** Changes `docs/design.md#registry-and-adapters` and ADR-0022 (a part owns its inside; the part becomes a separate repo). Also `docs/manifest/design.md` and `docs/manifest/roadmap.md`, which sit in the workspace beside the tool's own docs: the issue does not say which copy stays. Bring this to the owner as its own question.
**Dependencies**: #673 closed (done). #675 follows. #676 follows (out of scope). Open tool issues to transfer: #498, #510, #519, #532, #578, #653, #663, #676, all open and all about the tool. #447, #481, #473, #517 stay (verified open).

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Put each thing at the level it applies to | OK | The tool does not refer to the workspace; its own repo is the right level. |
| Keep one current design | Action needed | The move changes how the parts fit. Update `docs/design.md`, ADR-0022's example, and settle which copy of the manifest design and roadmap (`docs/manifest/` vs `tools/repos-manifest/docs/`) is kept, in the same change (ADR-0017). |
| Verify before claiming | Watch | "About 1,750 tests pass with real git, vcs2l and colcon" is not shown here; the new repo's CI must run them before acceptance is claimed. |
| Only what's needed | OK | PyPI and ROS path correctly left out. |
| A safeguard has to earn its cost | Watch | Pre-commit and CI on the new repo should be the tool's own needs, not a copy of the workspace's hooks. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0022 (part owns its inside) | Yes | The part leaves the repo; the ADR names `tools/repos-manifest`. Needs updating. |
| ADR-0017 (design doc updated with change) | Yes | See the design row. |
| ADR-0009 (no bare pip install) | Yes | `git-filter-repo` is not installed here (`which` finds nothing); install it in `.venv` or run it from a scratch clone's own venv. |
| ADR-0013 (progress timeline) | Yes | Normal. |

### Consequences

- About 30 files in the workspace name `tools/repos-manifest`: `Makefile`, `.gitignore`, `.github/workflows/validate.yml`, `.agent/scripts/` (`sitrep_checks.sh`, `check_design_anchors.sh`, `dispatch_phase.sh`, `_project_registry.sh`) with their tests, `.agent/knowledge/host_standing_rules.md`, `docs/roadmap.md`, `docs/design.md`, `docs/fork_parity.md`, ADR-0022, and six skills. That is #675's scope; the plan should say the workspace keeps working in between (copy stays until #675 merges, or the two land together).
- Transferred issues get new numbers; every `#498`-style mention in the workspace, in the tool's docs and in commit messages then points at the wrong repo. Plan a rewrite list, and note that history commit messages cite workspace numbers: leave them (they are records) or rewrite with `--message-callback`, decided before extraction, since it cannot be redone without changing every commit hash.
- Work plans of the tool's past issues stay in the workspace, as the issue says.
- Open PRs or branches touching the tool must land or rebase first; check for them before extracting.

### Recommendations

- Put an owner checkpoint before each outward step, none to be done by an agent unasked: (1) creating `rolker/repos-manifest` on GitHub; (2) branch protection on `main` (AGENTS.md "Ask First"); (3) pushing the extracted history; (4) `gh issue transfer` of the eight issues (not undoable, and it changes numbers); (5) registering the project with the workspace.
- Do the extraction in a scratch clone outside the workspace tree, check `git log --follow` reaches pre-#505 commits and that `git filter-repo` kept both paths, and show the owner the result before anything is pushed.
- Decide and record up front whether history commit messages are rewritten, and where `docs/manifest/` goes.
- Order: extract and verify locally, owner approves repo creation and push, CI green on `main`, then protection, then registration, then transfers, then #675. Transfer last so issue links are updated once.
- Split the acceptance: this issue's PR closes when the repo, CI, protection, registration and transfers are done; "#675 merged" is tracked by #675 and not a condition of this PR.
- Give the new repo a README with install instructions that work before PyPI (install from the git URL at a tag), since #675 pins a version and #676 is later; add a first tag.

### Actions
- [ ] The move changes how the parts fit. Update `docs/design.md`, ADR-0022's example, and settle which copy of the manifest design and roadmap (`docs/manifest/` vs `tools/repos-manifest/docs/`) is kept, in the same change (ADR-0017).
- [ ] Put an owner checkpoint before each outward step, none to be done by an agent unasked: (1) creating `rolker/repos-manifest` on GitHub; (2) branch protection on `main` (AGENTS.md "Ask First"); (3) pushing the extracted history; (4) `gh issue transfer` of the eight issues; (5) registering the project with the workspace.
- [ ] Do the extraction in a scratch clone outside the workspace tree, check `git log --follow` reaches pre-#505 commits, and show the owner the result before anything is pushed.
- [ ] Decide and record up front whether history commit messages are rewritten, and where `docs/manifest/` goes.
- [ ] Order: extract and verify locally, owner approves repo creation and push, CI green on `main`, then protection, then registration, then transfers, then #675.
- [ ] Split the acceptance: this issue's PR closes when the repo, CI, protection, registration and transfers are done; "#675 merged" is tracked by #675.
- [ ] Give the new repo a README with install instructions that work before PyPI (install from the git URL at a tag), and add a first tag.

## Checkpoint
**When**: 2026-12-05 12:10 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**After**: issue-actions
**Decision**: proceed
**Decided-by**: host (the actions are mechanism or are already owner-gated; none changes scope)

Host decisions for the plan (owner may veto):
- Docs: the two sets are not copies. `tools/repos-manifest/docs/` (spec, design, roadmap of the tool, which never mention the workspace) moves with the tool. `docs/manifest/` (how the workspace uses the tool) stays in the workspace. Its links to the tool's docs are updated in #675, together with the other workspace references. `docs/design.md` and ADR-0022's example are updated in this issue's PR.
- History commit messages are kept as written (no `--message-callback`): they are records, and their `#NNN` refer to workspace issues, which stay in the workspace.
- Acceptance stays as the issue writes it (no split): the PR delivers this issue's part, and the issue closes once #675 is merged, as an issue delivered in parts.
- Each outward step waits for the owner's yes at the time: creating the repo, pushing the history, branch protection, registering the project, transferring the issues. The extraction is done and checked in a scratch clone first.
- `git-filter-repo` goes into a venv (ADR-0009), not a bare pip install.

## Plan Authored
**Status**: complete
**When**: 2026-12-05 12:30 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-674/plan.md` at `e3b90eac`

Three parts: (A) agent extracts in a scratch clone with filter-repo from a venv, verifies history and tests, and commits the new repo's CI, pre-commit and README in the extract; (B) six owner checkpoints with exact commands (create repo, push and v0.1.0 tag, CI green, protection, register, transfer the eight issues); (C) this PR edits docs/design.md and ADR-0022 only, the tools/repos-manifest copy stays until #675. Open questions: public or private, where the registered checkout lives, labels on transfer, hold the PR until the push.
