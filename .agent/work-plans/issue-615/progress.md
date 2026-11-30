---
issue: 615
---

# Issue #615 — onboard-project sets an empty folder up from a manifest kept in a git repo (the manifest case of #473)

## Issue Review
**Status**: complete
**When**: 2026-11-30 12:00 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #615

### Scope Assessment

**Well-scoped?** Yes, with two trims suggested below. Registration plus one skill section fits one PR (about the size of #503 part 2).
**Right repo?** Yes: `register_project.sh`, `register_session_root.sh`, `registration.conf` and the onboard-project skill are workspace files.
**Serves**: Onboarding (a project is set up and registered from the folder the owner is in), and "Only what's needed" for the trims; `docs/design.md#registry-and-adapters`, `docs/manifest/design.md#the-tool-route`.
**Design picture?** Changes `docs/design.md#registry-and-adapters` and `docs/manifest/design.md#the-tool-route` (registration passes a git location; the skill offers the route). The issue already names both documents in Acceptance, and the owner's order for the manifest work is quoted; ADR-0021's change is put to him by name (see Actions).
**Dependencies**: PR 614 (#503 part 3, ADR-0023) is open. It changes `session_root.sh`, `docs/design.md`, `docs/manifest/design.md`, `docs/manifest/roadmap.md`, `.claude/skills/run-issue` and `start-task`, ADRs 0011/0020/0023/0024; it does not touch `register_project.sh`, `register_session_root.sh`, `registration.conf` or the onboard-project skill. Overlap is in the design documents and `session_root.sh` only. The tool's `init` git form (#498 part 2b-1) is merged.

### Claims checked against main (= this branch)

- `register_session_root.sh` takes `--manifest --distro --role --with --fetch-from`, no more: true (its `MANIFEST_ARGS` case, line 105).
- `register_project.sh` refuses a URL or git location and prints the git-form `init` command: true (`manifest_is_remote`, lines 816-862; the comment calls the hand-through "a later change").
- The tool's `init` has `--manifest-path`, `--manifest-ref`, `--distro-dirs`: true (`tools/repos-manifest/src/.../cli.py`, lines 262-284).
- `/onboard-project` says it "does not offer it yet" for the manifest route: true (SKILL.md line 138).
- `registration.conf` says `manifest=local-file` for ros2_colcon and `none` for single_project: true. Note the value is a single word today, so "which locations a type takes" means a new value or a new key; the plan names it (and `validate_adapter.sh` and the `_project_registry.sh` header, which list the keys).
- The roadmap line on registration passing the manifest's location has the check `file-contains ... manifest=local-file`: true today; if the value changes to take git locations the check must change with it, or "still true by its check" fails.

### Smallest scope for the owner's sentence

The sentence: make `~/project11`, cd in, onboard it for jazzy. What it needs: items 1 and 2 (git form through registration; the skill offers the route from an empty folder). Item 3 costs nothing: it is a constraint on the wording of item 2.
- Can be dropped or reduced: "reads the manifest's distros and roles to ask only what the manifest leaves open". The manifest is in a repo that is not fetched before `init` runs, so reading it means a clone or fetch ahead of the one yes; the owner already names the distro (jazzy), and `init` refuses an unknown distro or role. The skill can ask for the repo, the file path and the distro, and let `init`'s refusal be the check. Reading the manifest first can follow.
- Can be dropped: `--manifest-ref` is optional in the tool; keep it only if it is a few lines (it is: one more pass-through), otherwise leave to a follow-up. Its absence does not block the test unless the manifest is not on the default branch.
- Missing for the test: nothing in the issue's scope ties to a 24.04/jazzy-specific step, but two preconditions are outside it and should be said in the hand-back: the machine needs the workspace's `.venv/bin/repos-manifest` (the script's `TOOL_BIN`) and the user-tier install, and the manifest in project11's repo must carry a jazzy distro (the repo's `project11.manifest.yaml` at the owner's home is not read here).
- Needed by "what the plan has to settle", not droppable: what a re-run does after a partial first `sync` (the tool's `sync` finishes it, as the script's message already says), and the `.claude/` question, which PR 614's ADR-0023 rule decides. Small if 614 has merged, so check order of merge.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Action needed | The change alters registration's inputs and the onboarding flow: update `docs/design.md#registry-and-adapters` and `docs/manifest/design.md#the-tool-route` in the same PR, rebased over PR 614's edits to the same files. |
| Ask about what matters | Action needed | ADR-0021 limits what a project session passes to registration; passing a repo URL, manifest path and branch changes an accepted record. Put the change to the owner by name before it is written, as the issue says. |
| Only what's needed | Watch | Reading the manifest in advance to prune questions (and a branch option) are the largest parts not needed for the test; see the trims. |
| Verify before claiming | Watch | URLs in dry-run output are masked of user name and password; the test should assert it for the git form too, and that a failed `init` leaves nothing registered. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| 0021 project session may register its own folder | Yes | The passed arguments grow; the issue says so. |
| 0023 session in a subdirectory of a root | Yes (if 614 merges) | Decides whether the `.claude/` left in `<root>` or `<root>/<distro>/` matters. |
| 0011 adapter contract | Watch | If `registration.conf` gets a new key or value, the adapter contract text and `validate_adapter.sh` follow. |
| 0013 progress timeline | Yes | Entries as usual. |

### Consequences

- `validate_adapter.sh` and the key list in `_project_registry.sh`'s header, if `registration.conf` changes.
- The roadmap line and its check in `docs/manifest/roadmap.md`.
- `docs/script_reference` (`.agent/knowledge/script_reference.md`) for the new option; `test_skill_paths.sh` for the skill text; tests in `test_register_project.sh` and `test_register_session_root.sh`.

### Recommendations

- Settle first, by name to the owner, the ADR-0021 change (the project session passes a repo URL, a manifest path and an optional branch).
- Cut the pre-`init` manifest reading from this issue (ask repo, file, distro; `init`'s refusal checks them) and move it to #473, unless the owner wants it for the test.
- State in the plan how `registration.conf` expresses "takes a git location" (new value or key), and update the roadmap line's check with it.
- Merge order with PR 614: rebase over it; the design documents and roadmap are the shared files, and ADR-0023 answers the `.claude/` question.
- Say in the hand-back what the owner's machine needs for the test: the tool's `.venv`, the user-tier install, and a jazzy distro in the manifest.

### Actions
- [ ] The change alters registration's inputs and the onboarding flow: update `docs/design.md#registry-and-adapters` and `docs/manifest/design.md#the-tool-route` in the same PR, rebased over PR 614's edits to the same files.
- [ ] ADR-0021 limits what a project session passes to registration; passing a repo URL, manifest path and branch changes an accepted record. Put the change to the owner by name before it is written, as the issue says.
- [ ] Settle first, by name to the owner, the ADR-0021 change (the project session passes a repo URL, a manifest path and an optional branch).
- [ ] Cut the pre-`init` manifest reading from this issue (ask repo, file, distro; `init`'s refusal checks them) and move it to #473, unless the owner wants it for the test.
- [ ] State in the plan how `registration.conf` expresses "takes a git location" (new value or key), and update the roadmap line's check with it.
- [ ] Merge order with PR 614: rebase over it; the design documents and roadmap are the shared files, and ADR-0023 answers the `.claude/` question.
- [ ] Say in the hand-back what the owner's machine needs for the test: the tool's `.venv`, the user-tier install, and a jazzy distro in the manifest.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 10:58 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the review's actions are directions for the plan; none changes what the work is for)
**After**: issue-actions
**Decision**: proceed

The Issue Review at `80e38540` says proceed, with actions. How the host takes each:

- "Put the ADR-0021 change to the owner by name." Not asked again: what the owner already agreed covers it. Issue 473, "Rules agreed with the owner": "The user names a source (a URL, or a repository found with `gh` and confirmed), not a type" and "The source is confirmed before anything is fetched." On 2026-11-30 he asked for "creating a ~/project11 dir and cd'ing into it and onboarding it for working of jazzy" and answered "yes, open the issue for step 3 and run it", step 3 being "registration hands a repo URL through to `init`, and `/onboard-project` offers the manifest route in an empty folder". The plan records the change as a dated note on ADR-0021 (the form ADR-0008 allows) drafted from these words, and it is listed for his veto in the hand-back.
- Cut the skill's reading of the manifest's distros and roles before `init`, and leave it to issue 473: taken. The skill asks for the distro and role in words; the tool's `init` refuses one the manifest does not have, and the dry run shows the command first. `--manifest-ref` is kept as a pass-through.
- The design documents in the same pull request, the form `registration.conf` takes for a git location with the roadmap line's check, and rebasing over pull request 614 (issue 503 part 3) if it merges first: directions for the plan.
- What the owner's machine needs for his test (the tool's `.venv`, the user tier, a jazzy distro in the manifest): for the merge hand-back.

This issue is manifest work (registration and onboarding from a manifest) and runs under the lighter review level of `host_standing_rules.md`.

## Plan Authored
**Status**: complete
**When**: 2026-11-30 13:10 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-615/plan.md` at `0f54896b`

Pass the git form through both registration scripts and the adapter's setup (`--manifest <repo url> --manifest-path <file> [--manifest-ref <ref>]`), with `registration.conf` saying `manifest=local-file git-repo`, the dry run showing the masked `init` command, and the tool checked before anything is written. The skill offers the route in an empty folder and tells the user about a `.claude/` left there. Tests use a local git repo. ADR-0021 gets a dated note from the owner's quoted words; design text is edited last, after a rebase over pull request 614. Single small PR.
