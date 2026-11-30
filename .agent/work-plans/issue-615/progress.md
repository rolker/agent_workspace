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

## Plan Review
**Status**: complete
**When**: 2026-11-30 11:03 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #615 — onboard-project sets an empty folder up from a manifest kept in a git repo (the manifest case of #473)
**Plan**: `.agent/work-plans/issue-615/plan.md` at `0f54896b`
**Branch**: `feature/issue-615`
**Repository**: rolker/agent_workspace

Ready for implementation with the directions below; none needs the plan rewritten and none is an owner question (all are mechanism). Findings 1 to 3 are required in the implementation, the rest are smaller.

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR: two scripts, the adapter's `setup`, one conf value, the skill's step 1, tests, a few design sentences. The smallest change that makes "creating a ~/project11 dir and cd'ing into it and onboarding it for working of jazzy" true, given the host's cut of pre-`init` manifest reading. |
| Issue alignment | Needs work | Serves line names a goal "Onboarding" that `README.md#workspace-goals` does not have (finding 7). The `.claude/` note and the new-session message depend on ADR-0023, which is only in PR 614 (finding 2). Otherwise covers the issue and every Issue Review action the host's checkpoint kept. Serves as written: "Onboarding: a project is set up and registered from the folder the owner is in (`README.md#workspace-goals`, Onboarding); `docs/design.md#registry-and-adapters`, and the part's own `docs/manifest/design.md#the-tool-route`" (both design anchors exist). |
| File targeting | Needs work | Code claims checked and true: `_rc_setup_from_manifest` (adapter.sh 1304-1381: option loop, `[ -f ]` anchoring, `shown[1]` masked, `--fetch-from` at `${#shown[@]}-2`); `manifest_is_remote` and the git-form refusal (register_project.sh 823-862); `CONF_MANIFEST` readers at 708, 827, 889; `INIT_LINE` built with `printf %q` (1046); `MANIFEST_ARGS` case (register_session_root.sh 105); `_registration_value_error` `manifest)` case (_project_registry.sh 2364); `validate_adapter.sh` only calls `registration_conf_problems` (line 82); `init`'s `--manifest-path`/`--manifest-ref` (cli.py 260-284, `_Once`). Wrong: the git-location test does not match the tool's (finding 3). |
| Consequences | Needs work | PR 614 overlap is wider than the plan says (finding 1). Roadmap check is sound: `sitrep_checks.sh` `file-contains` takes the rest of the line as one fixed string (`grep -qF`, line 733-738), so `manifest=local-file git-repo` works if the conf keeps exactly one space. |
| Principle alignment | Good | Tests planned for each refusal and the masking; design sentences in the same PR; prior art named. Smaller notes in findings 6 and 9. |
| ADR compliance | Good | ADR-0021 note: acceptable (finding 8). ADR-0016 decision 6 kept (no promotion). ADR-0023 dependency is finding 2. |
| ROS conventions | N/A | Workspace plan. |

### Safety checks (asked by the host)

- Nothing fetched before the yes: true. The dry run never calls the tool (register_project.sh 1100-1130 prints `INIT_LINE` only); the tool reads a git-form manifest into a `tempfile.mkdtemp` outside the root (`fetch.py` 106) and makes the system directory only after its checks (`init.py` `make_system_dir`). Add one assert: the stub tool's MLOG is empty after the git-form dry run.
- Failed or interrupted `init`: existing rollback holds for the git form (line removed, empty dirs made by setup removed by `rollback_manifest_root`, a root holding `.repos-manifest/` kept with `manifest_next`); the stub's `early`, `made-fail` and `kill` modes cover it once per form. No new code needed.
- Credential masking: dry run (`SETUP_SHOWN`, `INIT_LINE`), the adapter's `Running:` line and `_m_shown` refusals are covered by the plan; nothing about the manifest goes to the registry or settings file (true today, stays true). Not covered: the URL as given is kept in `<root>/.repos-manifest/config.yaml` by the tool, and shown in full in the permission prompt (finding 5).
- Option injection: finding 4.

### Findings

1. **[Consequences]** (required) The plan says PR 614 "touches none of this plan's code files". False: 614 changes `.agent/project_types/ros2_colcon/adapter.sh` (hunks at 65, 84, 764-842, 1891; not `_rc_setup_from_manifest`), `.agent/scripts/tests/test_adapter.sh` (hunks at 337, 351, 903, 1018, 1269, 3608, 3996, 4010, 4484; not line 458) and `.agent/knowledge/script_reference.md` (the `worktree_*`, `adapter` and `session_root.sh` rows; not the `register_*` rows). Textual conflicts are unlikely, but rebase the whole branch over `origin/main` if 614 has merged before the code commits, and find the test by its text, not by line 458.
2. **[Issue alignment]** (required) ADR-0023 does not exist on this branch (`docs/decisions/` stops at 0022); it is in open PR 614. The skill's `.claude/` paragraph (plan step 6) must not cite it unless 614 has merged: write that paragraph in the last, post-rebase commit, or, if 614 is still open, word it against main's `session_root.sh` (a session in `<root>/<distro>/` is refused today) and name no ADR number. The likeliest source of `<root>/.claude` is this very flow: answering "don't ask again" on `register_session_root.sh`'s permission prompt writes `<root>/.claude/settings.local.json`; say so in the skill. The closing message (plan step 6, "a new session at the folder is needed") should name where the owner works on Jazzy: `<root>/jazzy/` when 614's rule is in and the root has no `.claude`, else `<root>`; the script's own `NEXT=` (`ONBOARD_NEXT`, register_project.sh) says "start a Claude Code session at $PROJECT_ROOT", so the skill adds the distro directory, the script does not change.
3. **[File targeting]** (required) `manifest_is_remote` (register_project.sh 823) treats `user@host:path` and `scheme://` as remote, but the tool takes any text with a ':' before its first '/' as a URL, `[user@]host:path` included (`_colon_before_slash`, manifest.py 61; `is_path`, location.py 49). So `github.com:org/repo.git` or an ssh host alias like `gh:org/repo.git` (this owner uses ssh aliases) would be refused by plan step 3 though `init` reads it. With `--manifest-path`, test the tool's rule instead (`[[ "$MANIFEST" == *:* && "${MANIFEST%%:*}" != */* ]]`), keep `manifest_is_remote` for the no-`--manifest-path` refusal, and add a test case with a `host:path` location (stub tool).
4. **[Safety]** (minor) `need_value` (register_project.sh) and the adapter's option loop accept a value starting with '-'. `--manifest-ref --yes` or `--manifest-path -x` reach argparse, which refuses them only after the registry line is written (rolled back, but noisy and the refusal is the tool's). Refuse a `--manifest`, `--manifest-path` or `--manifest-ref` value starting with '-' in `register_project.sh`'s checks before anything is written (dry run too) and in `_rc_setup_from_manifest`; one test each in `test_register_project.sh` and `test_adapter.sh`. The tool's own checks (`not_an_option`, manifest.py 250; `_check_path`, location.py 87) stay the second line.
5. **[Safety]** (minor) A URL with a password (`https://user:secret@host/...`) is masked in everything registration prints, but the tool records it as given in `<root>/.repos-manifest/config.yaml` and the permission prompt shows it. Refuse, before anything is written, a `--manifest` URL whose user information holds a password (the case where `mask_url_userinfo` changes it and the user information has a ':'), naming ssh or a credential helper; the plan's dry-run masking test then asserts the refusal and that `secret` appears nowhere in the output. A user name alone (`git@`, `ssh://git@`) stays allowed. If the implementer judges this out of scope, the skill text must at least say the URL is kept in `.repos-manifest/config.yaml`.
6. **[Principle alignment]** (minor) `_project_registry.sh` `_registration_value_error`: reuse the existing word-list loop (`allowed=" local-file git-repo "` for `manifest`, `none` alone, no repeats) instead of a new case; the message then follows the loop's wording, and `test_adapter.sh`'s assert ("manifest must be 'none' or 'local-file'") follows it. In `register_project.sh`, split `CONF_MANIFEST` into words (`read -ra`) before testing a form, since the parser trims only the ends of a value; and `manifest_type` picks the type that lists the form asked for (`git-repo` with `--manifest-path`, else `local-file`), so its "none has manifest=local-file" message names the form.
7. **[Issue alignment]** (minor) `## Serves` names a goal "Onboarding", which `README.md#workspace-goals` does not have; the goal is "Easy to use" ("start an agent in the project's own directory and the workspace is there"; "Setting up the workspace is something an agent can do for the user"). Use that name in the PR description and any doc that cites the plan.
8. **[ADR compliance]** (minor) The ADR-0021 Status-line note: ADR-0008's permitted list is cross-reference pointers, but dated Status-line notes recording a later change are established practice here (ADR-0002, ADR-0011, ADR-0018, notes of 2026-11-17), and decision 1 already says "The script's header holds the current rules", so the note informs rather than reverses. The draft is built from the owner's words as the host's checkpoint quotes them; keep it, and check "pull request 610" is #503 part 2 (`git log` shows "Merge pull request #610 from rolker/feature/issue-503"). Drop the planned "References line" unless it links an ADR (ADR-0008 lists related ADRs there; ADR-0023 qualifies, once 614 has merged). Not an owner question.
9. **[Principle alignment]** (minor) Tests: the real-tool setup the plan cites as "the 1336-1450 block" starts at the `MR_SRC`/`MR_PY` block near line 973 of `test_register_project.sh`; reuse it for the one real-tool git-form run (a local repo with the manifest committed, `file://` URL, `--manifest-ref` to a non-default branch so the ref is proven passed). Add the dry-run "stub tool not called" assert (Safety checks, above) and a case that `register_session_root.sh` passes `--manifest-path`/`--manifest-ref` through and refuses them without `--manifest` (its error at line 129 names the options).

### Summary

The plan is the right size and its claims about the existing code hold, except the git-location test (finding 3) and the overlap with PR 614, which reaches `adapter.sh`, `test_adapter.sh` and `script_reference.md` and holds the ADR-0023 the skill text leans on (findings 1, 2). With those three taken into the implementation, it is ready. No finding is an owner question.

### Recommended Actions

- [ ] Rebase the whole branch (code commits too) over `origin/main` if PR 614 has merged; locate `test_adapter.sh`'s manifest-value assert by text (finding 1)
- [ ] Cite ADR-0023 in the skill only after 614 merges; otherwise word the `.claude/` paragraph against main's `session_root.sh`; name `settings.local.json` from "don't ask again" as the likely source; closing message names `<root>/jazzy/` or `<root>` (finding 2)
- [ ] With `--manifest-path`, accept a location by the tool's colon-before-slash rule, with a `host:path` test (finding 3)
- [ ] Refuse `-`-leading values for `--manifest`, `--manifest-path`, `--manifest-ref` in `register_project.sh` and the adapter, with tests (finding 4)
- [ ] Refuse a `--manifest` URL carrying a password, or at least say in the skill that `.repos-manifest/config.yaml` keeps the URL (finding 5)
- [ ] Reuse the word-list loop for `manifest=`; split `CONF_MANIFEST` into words; `manifest_type` by requested form (finding 6)
- [ ] Serves goal "Easy to use", not "Onboarding" (finding 7)
- [ ] Keep the ADR-0021 Status note; drop the References line unless it links ADR-0023 (finding 8)
- [ ] Real-tool git-form run from the ~973 block with a non-default `--manifest-ref`; dry run asserts the stub tool was not called; `register_session_root.sh` pass-through tests (finding 9)

## Checkpoint
**Status**: complete
**When**: 2026-11-30 11:05 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the plan review's verdict is ready; its nine findings are directions for the implementer, none an owner question)
**After**: plan
**Decision**: proceed

The Plan Review at `c2f4405b` found the plan ready, with findings 1 to 3 required and 4 to 9 minor; all nine go into the implement handoff as directions. Host's choices where a finding leaves one: finding 5 (a URL carrying a password is stored as given by the tool in `.repos-manifest/config.yaml`): not refused; the dry run and the skill say that the tool's file keeps the URL as given, since a private server may need one. Finding 2: pull request 614 (issue 503 part 3) is not merged, so the skill's `.claude/` paragraph is worded against `session_root.sh` as it is on main and does not cite ADR-0023; it is revisited if 614 merges first. Finding 8: the dated Status-line note on ADR-0021 is kept, with no References line.

## Implementation
**Status**: complete
**When**: 2026-11-30 11:29 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-615 at `c2ca772a`

- `b0923512` ros2_colcon `setup`: `--manifest-path <file> [--manifest-ref <ref>]` go to `init` straight after the repo (git form); ref needs path; a path or ref value starting with '-' is refused, and so is a `--manifest` that starts with '-' and is no existing file; repo masked in `Running:`. Tests in `test_ros2_colcon.sh` (the plan named `test_adapter.sh`; the source keeps the adapter's setup tests in `test_ros2_colcon.sh`, so they went there).
- `f5614ca2` `register_project.sh` and `register_session_root.sh` take `--manifest-path`/`--manifest-ref` (finding 1: small local edits, asserts found by text). With `--manifest-path`, `--manifest` is accepted by the tool's rule, a ':' before the first '/' (finding 3; `host:path`, `gh:` alias and `file://` tested). Refused before anything is written, dry run too: either option without `--manifest`, ref without path, a path or ref value starting with '-' and a '-' `--manifest` with them (finding 4), a local file or no location with `--manifest-path`, the tool not installed. A URL with a password is not refused (finding 5, host's choice): masked wherever registration prints it, and the dry run says the tool keeps it as given in `.repos-manifest/config.yaml`; the tests assert the password never appears and no registry or settings write. A location without `--manifest-path` stays refused, naming `--manifest-path`. `registration.conf` is `manifest=local-file git-repo`; `_registration_value_error` reuses the word-list loop; `CONF_MANIFEST` is split into words; `manifest_type` picks the type by form (finding 6). `script_reference.md` rows updated.
- `8506f628` onboard-project step 1: the git-form route for an empty folder (or one holding only `.claude/`). Its questions name no project type, and nothing is read or fetched before the one yes in text. The skill says the tool keeps the URL as given, and that a new session starts at the root (the folder that was set up). The `.claude/` paragraph is worded against main's `session_root.sh` with no ADR-0023 citation, says "don't ask again" writes `<root>/.claude/settings.local.json`, and removes nothing (finding 2). `test_skill_paths.sh` checks added.
- `c2ca772a` `docs/design.md` (Registry and adapters, plus a change-log row), `docs/manifest/design.md` (the tool route and the "local file only" sentences), and the roadmap line, whose check is now `manifest=local-file git-repo` (finding 6). ADR-0021 gets one dated Status-line note quoting the owner's words, with no References line (finding 8). The plan's Serves line now names "Easy to use" (finding 7).
- Tests (finding 9): one real-tool git-form run from a local repo (`file://`), with the manifest only on the non-default branch `field` (`--manifest-ref field`): registered in one call, then removed and registered again without the options; without the ref, the tool refuses and nothing is left. Also covered: the git-form dry run asserts the stub tool's log is empty; `register_session_root.sh` passes both options through and refuses them without `--manifest`; a partial first sync keeps the root and names the tool's `sync`.

Departure from finding 4: `--manifest` itself is refused for a leading '-' only with `--manifest-path`, or in the adapter when it is no existing file. A local file named `-m.yaml` is passed made absolute, and the existing suites assert that it works.

Suites run, each on its own, on the committed tree. The pre-commit stash during commits overlapped an earlier run, so every suite was run again after the last commit:
- test_register_project: 361 passed, 0 failed
- test_register_session_root: 95 passed, 0 failed
- test_adapter: 265 passed, 0 failed
- test_ros2_colcon: 1273 passed, 0 failed, 0 skipped
- test_skill_paths: 263 passed, 0 failed
- test_project_registry: 423 passed, 0 failed
- test_project_integration_audit: 286 passed, 0 failed
- test_script_tests_hook_scope: 374 passed, 0 failed
- test_validate_workspace_stale: 126 passed, 0 failed
- test_fresh_clone_no_project: 26 passed, 0 failed
- test_project_file: 701 passed, 0 failed
- test_worktree_create: exit 0 (prints no totals line)
- test_capture: 41 passed, 0 failed
- test_discover_governance: 32 passed, 0 failed
- test_gh_create_pr: exit 0 (prints no totals line)
- test_dispatch_phase: 244 passed, 0 failed
- test_project_documents: 204 passed, 0 failed
- test_precommit_hook_path: 19 passed, 0 failed
- test_merge_pr: 175 passed, 0 failed
- test_merge_pr_skill: 132 passed, 0 failed
- test_sitrep_root: 82 passed, 0 failed
- test_pr_status: 3 passed, 0 failed
- test_design_anchors: 82 passed, 0 failed
- test_session_start_layer: 52 passed, 0 failed
- test_merge_pr_gate: 213 passed, 0 failed
- test_gh_create_issue: exit 0 (prints no totals line)
- test_sitrep_checks: 301 passed, 0 failed
- test_worktree_remove: 136 passed, 0 failed
- test_worktree_enter_stderr: 35 passed, 0 failed
- test_user_tier_guard: 64 passed, 0 failed

shellcheck `--severity=warning` is clean on the changed scripts. The full pre-commit pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-11-30 11:36 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-615 at `03efea0a`
**Base**: origin/main
**Depth**: Standard (reason: governance files touched (skill, ADR-0021, design docs), ~850 lines across 18 files; manifest work under the lighter review level)
**Must-fix**: 1 | **Suggestions**: 7
**Round**: 1 | **Ship**: continue — round 1: 1 must-fix; first round always re-reviews after fixes (the script's rule; under the lighter review level the host gives the one mechanical fix a single pass without re-review)

Specialists: static (shellcheck --severity=warning clean on the 9 changed scripts), governance, plan drift, Claude adversarial, Gemini and Codex (both completed). Verified by reading: the URL rule matches the tool's `_colon_before_slash`; `-` values are refused in both scripts; the URL is masked in the dry run, refusals, the adapter's `Running:` line, and is in no registry line, settings file, `M_RERUN` or rollback line; every new refusal comes before any write and the dry run calls no tool; `none` still validates and `conf_lists_form`/`_registration_value_error` are the only readers of `manifest=`; the roadmap check is true (`sitrep_checks.sh`); the skill's `session_root.sh` claim holds (`session_root.sh:166-172`); the ADR-0021 quotes match issue 473's "Rules agreed with the owner".

Dismissed: Gemini's skill/plan step 6 divergence (the checkpoint's host choice on plan finding 2: worded against main's `session_root.sh`, no ADR-0023 while pull request 614 is open; the text is true of this branch). Codex's "ask for a credential-free URL" as must-fix (the checkpoint's host choice on plan finding 5: not refused; the dry run and the skill say the tool keeps the URL and point at ssh or a credential helper).

### Findings
- [x] (must-fix) With `--manifest-path`, the adapter still treats `--manifest` as a local file: a repo location that is also a file name in the cwd (`host:repo.git`, or `gh:org/repo.git` under a dir `gh:org`) is made absolute and init refuses it as a path, while the dry run showed the URL; gate the anchoring (and the leading-`-` file exemption at line 1353) on `[ -z "$mpath" ]` and add a test (Gemini, Codex, Claude adversarial) — `.agent/project_types/ros2_colcon/adapter.sh:1383`
- [x] (suggestion) Without `--manifest-path`, `host:path` and an ssh alias fall to "does not exist" instead of the `--manifest-path` guidance: test `manifest_is_url` after the `-f` check in place of `manifest_is_remote` (Gemini, Codex) — `.agent/scripts/register_project.sh:879` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) `manifest_is_url` accepts an empty host or path (`:`, `:x`, `gh:`): require text on both sides of the ':' — `.agent/scripts/register_project.sh:885` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The `--manifest` presence check reads the flattened option list, so a value holding ` --manifest ` passes it; set a flag when `--manifest` is parsed — `.agent/scripts/register_session_root.sh:134` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The tool-installed check sits between setting `_bu` and testing it; move it after the bootstrap_url block. It also now refuses the local-file route's dry run on a machine without the tool, a change to that route worth one line in the PR description — `.agent/scripts/register_project.sh:946` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) The partial-sync test deletes the kept root without registering it again with no manifest options (covered only in the real-tool block, skipped without the tool) (Gemini, Codex) — `.agent/scripts/tests/test_register_project.sh:954` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) No test of the skill's actual case: the git form into an existing folder holding only `.claude/` with init failing (the folder as it was, nothing registered); the stub tests use a missing root — `.agent/scripts/tests/test_register_project.sh:922` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) ADR-0008 lists cross-reference Status notes; this note records new options and owner words rather than a related ADR. It misleads no reader about the original decision and ADR-0021 already carries a dated note, so it is a watch, not a violation; a References line to issue 615 or a later ADR would fit the form better — `docs/decisions/0021-a-project-session-may-register-its-own-folder.md:10` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

## Implementation
**Status**: complete
**When**: 2026-11-30 12:15 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-615 at `11e78fdb`
**Addressed**: Local Review (Pre-Push) at `03efea0a` (2026-11-30 11:36 -05:00)
**Commits**: 11e78fdb

### Actions
- [x] (must-fix) With `--manifest-path`, the repo location is given to init as given: the anchoring to an absolute path and the leading-`-` existing-file exemption now apply only when `--manifest-path` is empty; tests added in `test_setup_from_manifest` (a location that is also a file here, `host:sys.git` and `gh:org/sys.git`, reaches init unchanged; a `-` location that is also a file is a usage error). The new tests failed on the old code (5 FAIL, plus the knock-on "usage errors: nothing made") — `.agent/project_types/ros2_colcon/adapter.sh:1383`, `:1353`
- [x] (suggestion) `host:path` without `--manifest-path` gets "does not exist" — `.agent/scripts/register_project.sh:879` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) `manifest_is_url` accepts an empty host or path — `.agent/scripts/register_project.sh:885` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) the `--manifest` presence check reads the flattened option list — `.agent/scripts/register_session_root.sh:134` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) the tool-installed check's placement, and its refusal of the local-file route's dry run without the tool — `.agent/scripts/register_project.sh:946` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) the partial-sync test does not register again — `.agent/scripts/tests/test_register_project.sh:954` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) no test of the git form into a folder holding only `.claude/` with init failing — `.agent/scripts/tests/test_register_project.sh:922` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)
- [x] (suggestion) the ADR-0021 note's form — `docs/decisions/0021-a-project-session-may-register-its-own-folder.md:10` (deferred: manifest-work rule: suggestions go to one follow-up issue for this pull request)

### Checks
- `bash .agent/scripts/tests/test_ros2_colcon.sh`: `=== Results: 1278 passed, 0 failed, 0 skipped ===`
- `bash .agent/scripts/tests/test_adapter.sh`: `=== Results: 265 passed, 0 failed ===`
- The full pre-commit pass, and the other suites that name `adapter.sh` (test_register_project, test_project_registry, test_project_file, test_worktree_create), are left to the host's full pass.

## Checkpoint
**Status**: complete
**When**: 2026-11-30 12:36 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: publish
**Decision**: publish

"Publish, and for this session (Recommended)"

Written where `next` would start a second pre-push review round (`action=review-code` after the one fix pass's `## Implementation` at `966894f4`), under the manifest-work rule in `.agent/knowledge/host_standing_rules.md` (fix pass, no second round). The answer is the owner's, not the host's, because the host's full pre-commit pass failed: every hook passed except `validate-script-tests`, where 56 of 57 suites passed and `test_review_viewer.sh` failed: "FAIL: test_unsearchable_notes_folder_exits_1_one_line (test_review_viewer.CliTest.test_unsearchable_notes_folder_exits_1_one_line) ... AssertionError: 2 != 1 : review_viewer: cannot open a window (couldn't connect to display \":0\"); review in chat instead (see --help)". The branch changes no review-viewer file; it is open issue 598 (no local display in a remote-control session), and the same suite passed in CI on pull request 614. The option he chose read: "Push now, and for the rest of this session treat a full pass whose only failure is this review-viewer test as passed, saying so each time. CI still runs every suite before any merge."

Since the review at `96aa1339`: the fix pass (commit `11e78fdb`, the must-fix at `.agent/project_types/ros2_colcon/adapter.sh:1383`; its new tests failed on the old code); a merge of origin/main after pull request 614 merged (`8d706031`; one conflict, the change log rows of `docs/design.md`, both sides kept); and the onboard-project skill's `.claude/` paragraph reworded to ADR-0023 as merged, with its `test_skill_paths.sh` check (`0985db0f`). The last two were not reviewed before the push; the cold read and CI are their check. The full pass above ran on `0985db0f`.

The review's seven suggestions, deferred by the fix pass, for the findings question and the one follow-up issue:

- `host:path` or an ssh alias given without `--manifest-path` gets "does not exist" instead of the `--manifest-path` guidance; test `manifest_is_url` after the `-f` check — `.agent/scripts/register_project.sh:879`
- `manifest_is_url` accepts an empty host or path (`:`, `:x`, `gh:`) — `.agent/scripts/register_project.sh:885`
- The `--manifest` presence check reads the flattened option list, so a value containing ` --manifest ` gets past it; use a flag set at parse time — `.agent/scripts/register_session_root.sh:134`
- The tool-installed check splits the `_bu` set and test; it also refuses the local-file route's dry run when the tool is missing, which changes the existing route — `.agent/scripts/register_project.sh:946`
- The partial-sync test deletes the kept root without registering it again with no manifest options; that recovery is covered only in the real-tool block — `.agent/scripts/tests/test_register_project.sh:954`
- No test covers the git form into an existing folder holding only `.claude/` with `init` failing — `.agent/scripts/tests/test_register_project.sh:922`
- The ADR-0021 Status note records new options and the owner's words, outside the forms ADR-0008 lists (a watch, not a violation) — `docs/decisions/0021-a-project-session-may-register-its-own-folder.md:10`

Outside reviewers so far: Gemini and Codex both ran in the one review round, with substance (the must-fix). Copilot: not requested (owner, 2026-11-30: "Stop asking and waiting for copilot").

## Local Review
**Status**: complete
**When**: 2026-11-30 12:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #617 at `cbd5e682`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 0 | **Suggestions**: 4

Codex ran once (57 s, EXIT=0) on the PR title, URL and final diff only; no earlier review entries or findings were read or passed. Copilot: not requested (owner, 2026-11-30). Codex raised two must-fix items; the lead judged both suggestions (reasons below). The lead also checked the two parts no reviewer read before the push. The `docs/design.md` change-log merge keeps #503's three rows before #615's two, and the merged file's 1328 lines match its row. The `.claude/` paragraph of the manifest route (`.claude/skills/onboard-project/SKILL.md:309-326`) is true of `.agent/scripts/session_root.sh:196-247`: the root is always accepted, and a subdirectory is refused when the root or a directory between holds `.claude` or `.mcp.json`.

### Findings
- [ ] (suggestion) The skill accepts a repo URL with a user name and password after a warning, though plan step 6 asked for a credential-free URL. The real call's permission prompt shows the URL unmasked, and `init` keeps it in `.repos-manifest/config.yaml`. Codex rated this must-fix. The lead downgraded it because the PR body records this as a host decision the owner may veto, and the skill tells the user. It stays an open human call. — `.claude/skills/onboard-project/SKILL.md:271`
- [ ] (suggestion) The dry run reports success for git-form inputs that `init` refuses later: an absolute or `..` `--manifest-path`, or an unsupported scheme. A masked URL is printed without `%q`, so a control character in it reaches the preview raw. Codex rated this must-fix. The lead downgraded it: the dry run calls no tool by design, and `init`'s refusal rolls registration back. The other parts of `INIT_LINE` are `%q`-quoted (line 1205). — `.agent/scripts/register_project.sh:1123`
- [ ] (suggestion) The two location checks disagree. `manifest_is_url` accepts `gh:org/sys.git` (an ssh alias) with `--manifest-path`. Without `--manifest-path`, `manifest_is_remote` does not match it, so the user is told "no such file" instead of being pointed to `--manifest-path`. — `.agent/scripts/register_project.sh:936`
- [ ] (suggestion) The partial-sync test stops at `NEXT=` and the refused repeat. It does not go on through the tool's sync and a registration without the manifest options, the recovery the plan describes. — `.agent/scripts/tests/test_register_project.sh:947`

## Integrated Review
**Status**: complete
**When**: 2026-11-30 12:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #617 at `cbd5e682`
**Sources**: 3 (Local Review (Pre-Push) @ `03efea0a` (its 7 deferred suggestions, from the publish Checkpoint; its must-fix fixed at `11e78fdb`), Local Review @ `cbd5e682` (Codex cold read), CI rollup); Copilot not requested (owner, 2026-11-30: "Stop asking and waiting for copilot"); no human reviews
**Cross-source confirmations**: 2
**CI**: all-pass

Every check passed on `cbd5e682`, in both workflow runs (46475282967, 46475300587): Lint (pre-commit), Validate Adapter Contract, Validate Documentation, repos-manifest tests (Python 3.10), repos-manifest tests (Python 3.14). The intermittent test of issue 616 did not fail. No must-fix is open; the nine suggestions below are for the owner's merge question and the one follow-up issue under the manifest-work rule.

### Findings
- [x] (cross-confirmed) Without `--manifest-path`, `host:path` or an ssh alias (`gh:org/sys.git`) gets "no such file" instead of the `--manifest-path` guidance, because `manifest_is_remote` and `manifest_is_url` disagree; test `manifest_is_url` after the `-f` check in place of `manifest_is_remote` (suggestion; Local Review (Pre-Push) @ `03efea0a`, deferred, and Local Review @ `cbd5e682`) — `.agent/scripts/register_project.sh:927` (helper at `:879`) (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (cross-confirmed) The partial-sync test stops at `NEXT=` and the refused repeat; it does not run the tool's sync and a registration without the manifest options, a recovery covered only in the real-tool block, skipped without the tool (suggestion; Local Review (Pre-Push) @ `03efea0a`, deferred, and Local Review @ `cbd5e682`) — `.agent/scripts/tests/test_register_project.sh:947` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (suggestion, Local Review @ `cbd5e682`, downgraded from Codex must-fix; downgrade holds) A repo URL with a user name and password is accepted after a warning, though plan step 6 asked for a credential-free URL; the real call's permission prompt shows it unmasked and `init` keeps it in `<root>/.repos-manifest/config.yaml`. The user types the URL and is told both facts before the dry run, and the dry run repeats the second; refusing it is the owner's call recorded as a host decision in the PR body — `.claude/skills/onboard-project/SKILL.md:271` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (suggestion, Local Review @ `cbd5e682`, downgraded from Codex must-fix; downgrade holds) The dry run reports success for git-form inputs `init` refuses later (an absolute or `..` `--manifest-path`, an unsupported scheme); `init`'s refusal rolls the registration back. A masked URL is printed without `%q` in `INIT_LINE` and in the refusal lines (`$_m_shown`, `:919`, `:928`, `:932`, `:935`; these print every argument raw, masked or not), so a control character in it reaches the output raw: it can garble or visually overwrite the preview in a terminal, but it cannot change what runs (the real call passes `SETUP_ARGS` as one array element, and the command the user approves is the agent's own Bash call, shown by the permission prompt, not this output), and the URL comes from the user's own answer — `.agent/scripts/register_project.sh:1125` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (suggestion, Local Review (Pre-Push) @ `03efea0a`, deferred) `manifest_is_url` accepts an empty host or path (`:`, `:x`, `gh:`); require text on both sides of the ':' — `.agent/scripts/register_project.sh:885` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (suggestion, Local Review (Pre-Push) @ `03efea0a`, deferred) The `--manifest` presence check reads the flattened option list, so a value holding ` --manifest ` gets past it; set a flag at parse time — `.agent/scripts/register_session_root.sh:134` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (suggestion, Local Review (Pre-Push) @ `03efea0a`, deferred) The tool-installed check sits between setting `_bu` and testing it; it also now refuses the local-file route's dry run on a machine without the tool, a change to that route worth one line in the PR description — `.agent/scripts/register_project.sh:946` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (suggestion, Local Review (Pre-Push) @ `03efea0a`, deferred) No test covers the skill's actual case: the git form into an existing folder holding only `.claude/` with `init` failing (the folder left as it was, nothing registered); the stub tests use a missing root — `.agent/scripts/tests/test_register_project.sh:922` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)
- [x] (suggestion, Local Review (Pre-Push) @ `03efea0a`, deferred) The ADR-0021 Status note records new options and the owner's words, outside the forms ADR-0008 lists (a watch, not a violation); a References line would fit better — `docs/decisions/0021-a-project-session-may-register-its-own-folder.md:10` (deferred: owner, 2026-11-30: Merge; follow-up issue 618)

### False positives
- None. Codex's two must-fix ratings are kept as findings at suggestion severity, not dismissed (reasons on each).

## Checkpoint
**Status**: complete
**When**: 2026-11-30 13:03 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: findings
**Decision**: merge

"Merge (Recommended)"

Asked at the findings checkpoint for pull request 617, together with the merge question as the manifest-work rule says, after the Integrated Review at `8a2dd0de` (CI all-pass on `cbd5e682`, no must-fix, nine suggestions: seven from the pre-push review, four from the Codex cold read, two of them shared). The dialog listed all nine with their `file:line`, the two Codex must-fix ratings that two reviewers downgraded, and what the pull request does. The option he chose read: "I open one follow-up issue holding F1 to F9, tick them as deferred, and merge through the merge script. Issue 615 closes; your Jazzy test on the 24.04 machine can start."

In the same dialog, asked "Should onboarding refuse a repo URL that carries a password?", he answered "Keep warn-only (Recommended)": the URL is accepted as built, masked in registration's output, with the skill's and the dry run's warning.

The follow-up issue for this pull request's deferred suggestions is #618 (one issue, its body naming pull request 617), opened on this answer under the standing authorization of the manifest-work rule; the warn-only decision is recorded in it as decided, not as work.

Outside reviewers for this pull request: Gemini and Codex ran in the one pre-push round, with substance; the cold read's agent was Codex, with substance; Copilot was not requested (owner, 2026-11-30: "Stop asking and waiting for copilot"). The cold read ran straight after the push, before triage, so the merge question was asked once.
