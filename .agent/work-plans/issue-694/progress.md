---
issue: 694
---

# Issue #694 — Nightly test-suite check for projects, project11 first, so their merges need not wait for GitHub CI

## Issue Review
**Status**: complete
**When**: 2026-12-04 17:17 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Issue**: #694

### Scope Assessment

**Well-scoped?** Partly. The issue body is out of date since #700 (PR 703) and the project side's proposal of 2026-12-04 (comment above). Read against the code at `e49bba43`, the work is now: a per-root test command source, a per-root repository and time limit for `test_suite`, and a results contract for the sit-rep. That fits one pull request if the project's script owns everything ROS-specific. It does not fit one if the adapter route in the first box is kept.
**Right repo?** Yes. The check, the setting and the sit-rep live in the workspace. The container recipe, the distros and the smoke tier belong to rolker/unh_marine_autonomy#457 (project11's work on its own nightly script).
**Serves**: Trust, control and information (merges without waiting on GitHub CI, with the same care); `docs/design.md#background-checks`.
**Design picture?** Changes `docs/design.md#background-checks`. The design says the check runs "a root's own tests" from "the root repo's origin". A project command run in containers changes what the check runs and what it can stop. The owner decides that (see the Action rows below).
**Dependencies**: rolker/unh_marine_autonomy#457 (the project's nightly script, its measured run time and whether all its repos are public). #693 and #700 are merged. The third box (`ci_wait`) is done already: project11's setting is `never` (`.agent/projects.d/project11`).

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| Keep one current design | Action needed | The first box (the `ros2_colcon` adapter's `build`/`test` verbs run on the machine) and the project's proposal (a `test_suite_command` setting naming a script in the project, run in rootless podman) are different designs. The owner should choose one before planning, and `docs/design.md#background-checks` should be updated to match. Recommendation: the setting. It works for any project type, keeps podman and ROS out of the workspace (ADR-0003), and the design.md rule "nothing committed to the workspace names a particular project" rules out a `project11` case in `test_command`. |
| Put each thing at the level it applies to | Action needed | Which repository the check clones for a project has no answer today. `root_repo()` in `test_suite` needs a repo in `BG_REPOS` whose path is the root's own directory. The `ros2_colcon` `repos` verb lists package repos only (the knowledge note says so), and a repos-manifest root is a system directory, not a repository. With nothing else to read, project11 is `skipped: no public https address known`. The plan needs a source that names the repo holding the nightly script (the manifest repo?). It could be a setting that names the repo, or the setting's command paired with a repo. Never a URL built from a name. |
| Know whether it works | Action needed | Cleanup in containers, to verify, not assume. `test_suite` reaps by `TEST_SUITE_RUN_MARK` in each process's environment. A container's processes get the container's environment, not the mark, and under rootless podman they live under `conmon`, which detaches. If `conmon` is killed, the container is not stopped. So the comment's claim that "the check's time limit and process cleanup reach the containers" needs a test: TERM and KILL the check mid-run, then check that `podman ps` is empty. Likely fix: the script runs containers `--rm` with a run-specific label or name and stops them on TERM. The check also removes containers carrying its mark's label at the start and end of every run, as it does for `run.mark`. |
| Know whether it works | Action needed | The clean environment vs rootless podman. The check runs the command under `env -i` with HOME, `XDG_*` and TMPDIR inside `$BG_STATE/work-home`, which is removed every run. Rootless podman reads `XDG_RUNTIME_DIR` (dropped) and keeps its image store under `$HOME/.local/share/containers` (the sandbox). Either podman fails, or it pulls and builds the ROS images from scratch every night. The plan has to name a kept image store and the variables the project command is given, and say how that fits the isolation the design promises. |
| Only what's needed | Watch | The time limit has to change. `TIMEOUT=720` is one constant in the script, `describe` has no root, and `background_run_limit` (7200 s) is one deadline for every root, run in turn. A project11 run (two distros, every package's tests) may take most of it, and the root that runs later loses its time. Prefer the smallest change that covers this: a per-root `test_suite` timeout in the project's settings, read by the check (it already cuts at `BG_DEADLINE`), plus the run limit raised to the measured total. A per-root budget in the runner is more than this needs. |
| Test what breaks | Watch | A tier that is known to fail: the ben sim smoke test (rolker/ben_project11#35). If tier 2 makes the exit code non-zero, every night is `tests failed` and the finding means nothing. The contract should say that exit 0/non-zero covers the tiers that gate merges only, and that a known-failing tier is reported in the summary file. |
| Verify before claiming | Watch | One sha is the finding's key, and it fits one repository. For a manifest of many repos, an unchanged manifest-repo sha can still mean new code (branches move in member repos). A new failure would keep the old `first_seen` and be reported against the wrong commit. The key could be the sha plus a hash of the resolved pins the script reports. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0003 (workspace is project-agnostic) | Yes | It is the reason to prefer a project-owned command over a containerized adapter verb or a project name in the check. |
| ADR-0011 (adapter contract) | Yes, if the adapter route is kept | A new verb, or a change to `test`, must be implemented by every type (`validate_adapter.sh`). The setting route adds a project setting instead: `project_setting.sh` and `.agent/settings.local.example` / the project settings docs. Check that `ros2_colcon`'s `registration_refused` and `unused_settings` do not refuse the new key ("colcon owns" `build`/`test`). |
| ADR-0013 (progress entries) | Yes | Standard. |
| ADR-0017 (design is the current picture) | Yes | `docs/design.md#background-checks` and the knowledge note's test-suite section change in the same PR. |

### Consequences

- `.agent/knowledge/background_checks.md` (the test-suite section: the command source, the address, the time, the measured cost for a project).
- `docs/design.md#background-checks` ("Projects are #694", the isolation paragraph).
- `.agent/scripts/background_checks_timer.sh`: `TimeoutStartSec` is `background_run_limit` + 600, so raising the limit means reinstalling the unit. `status` already compares them.
- `.agent/scripts/sitrep_background.sh`, if per-tier results from a summary file are shown. The fourth box is mostly there already: the sit-rep reads `<root>/results.json` for a project session.
- Tests: `test_test_suite_check.sh` for the new command source, the per-root repo and timeout, and a container-like leftover (a process that loses the mark).

### Recommendations

- Rewrite the first box (or add a comment from the owner) recording the route chosen (project command setting vs adapter verbs) before `plan-task` runs.
- Strike or tick the third box: `ci_wait=never` was set at the owner's request on 2026-12-04.
- In the plan, keep the workspace side generic: one setting for the command, one for the repository it runs from (or a rule that finds it), one per-root timeout, and a stated contract for the command (`BG_JOBS` or a job-count argument it must honour, a result directory for the summary and junit, exit-code meaning). Nothing in the workspace names project11.
- Get these from the project11 session (rolker/unh_marine_autonomy#457) before planning: the measured clean run time for both distros at `-j 4`, and with a warm image store; whether every repo the manifest names clones anonymously over https; which repository holds the manifest and the nightly script, and its origin URL; where the podman image store lives and which environment variables the script needs; how the script stops its containers on TERM; whether the job count is honoured inside the containers (`colcon --parallel-workers` and `MAKEFLAGS`).

### Actions
- [ ] The first box (the `ros2_colcon` adapter's `build`/`test` verbs run on the machine) and the project's proposal (a `test_suite_command` setting naming a script in the project, run in rootless podman) are different designs. The owner should choose one before planning, and `docs/design.md#background-checks` should be updated to match. Recommendation: the setting. It works for any project type, keeps podman and ROS out of the workspace (ADR-0003), and the design.md rule "nothing committed to the workspace names a particular project" rules out a `project11` case in `test_command`.
- [ ] Which repository the check clones for a project has no answer today: `root_repo()` needs a repo in `BG_REPOS` at the root's own directory, the `ros2_colcon` `repos` verb lists package repos only, and a repos-manifest root is not a repository, so project11 would be skipped. The plan needs a source that names the repo holding the nightly script (the manifest repo?), never a URL built from a name.
- [ ] Cleanup in containers, to verify, not assume: container processes do not carry `TEST_SUITE_RUN_MARK` and live under a detached `conmon`, so the mark reap does not stop them. Test TERM and KILL mid-run, then check that `podman ps` is empty; likely the script runs `--rm` with a run label and stops them on TERM, and the check removes labelled leftovers at the start and end of every run.
- [ ] The clean environment vs rootless podman: `env -i` drops `XDG_RUNTIME_DIR`, and HOME is the sandbox removed every run, so podman either fails or rebuilds the ROS images every night. The plan has to name a kept image store and the variables the project command gets, and say how that fits the promised isolation.
- [ ] Rewrite the first box (or add a comment from the owner) recording the route chosen (project command setting vs adapter verbs) before `plan-task` runs.
- [ ] Strike or tick the third box: `ci_wait=never` was set at the owner's request on 2026-12-04.
- [ ] In the plan, keep the workspace side generic: one setting for the command, one for the repository it runs from (or a rule that finds it), one per-root timeout, and a stated contract for the command (`BG_JOBS` or a job-count argument it must honour, a result directory for the summary and junit, exit-code meaning). Nothing in the workspace names project11.
- [ ] Get these from the project11 session (rolker/unh_marine_autonomy#457) before planning: the measured clean run time for both distros at `-j 4`, and with a warm image store; whether every repo the manifest names clones anonymously over https; which repository holds the manifest and the nightly script, and its origin URL; where the podman image store lives and which environment variables the script needs; how the script stops its containers on TERM; whether the job count is honoured inside the containers (`colcon --parallel-workers` and `MAKEFLAGS`).

## Checkpoint
**Status**: complete
**When**: 2026-12-04 17:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (how the owner's goal is met: mechanism; listed for his veto)
**After**: issue-actions
**Decision**: proceed

The route is the project's proposal: a per-project setting naming the test command (project11: nightly/run.sh from rolker/unh_marine_autonomy, rootless podman), not the ros2_colcon adapter's build/test verbs. The owner said "The project11 agent is already working on it and you can message them to coordinate", and that session (unh_marine_autonomy#457) is building the script; the setting is project-type neutral and keeps ROS and podman out of workspace code. Directions for the plan:
- Start from main after #700's merge (merge origin/main into this branch first).
- A setting for the repository to clone (and its branch) when the root is not itself a repository; the check still clones it anonymously over https.
- Per-root timeout and run-limit handling, with the timer reinstalled when the limit changes (the owner runs that).
- Container cleanup proven by a kill test; the check cannot rely on its process mark for podman's containers.
- A short environment allow-list and a kept cache directory instead of the real HOME; the exact needs come from the project11 session (questions sent 2026-12-04).
- Exit codes mapped per the project's contract (0 pass, 1 and 3 fail, 2 setup or build error, 124 its own deadline).
- The ci_wait box is already done (never); the project sit-rep box is checked against sitrep_background.sh, not rebuilt.
