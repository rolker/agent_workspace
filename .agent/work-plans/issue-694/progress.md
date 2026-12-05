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

### Facts from the project11 session

Given by the project11 session (project11-b2, driving rolker/unh_marine_autonomy#457) through the host, 2026-12-04, after this review was posted; recorded as it gave them, not checked here:

- Entry point: `nightly/run.sh` in rolker/unh_marine_autonomy. It builds in rootless podman, one image per distro, keeping ccache and apt caches between runs; inside the container it resolves the manifest itself (`repos-manifest resolve`, then `vcs import`), builds and tests, and writes junit and a versioned summary.json. The copy needs only the unh_marine_autonomy checkout; no manifest init or build in the copy.
- It asks #694 for a project setting naming the command (for example `test_suite_command`), since `ros2_colcon` refuses `build`/`test` settings.
- Command: `nightly/run.sh all all --out <dir> --deadline <epoch> --jobs 4`, from the copy's root. Distros Rolling (24.04, Nav2 from source) and Jazzy, both with the simulator role. Exit 0 pass, 1 tests failed, 3 flaky only (the owner counts it failed), 2 setup or build error, 124 its own deadline. Under `env -i` it reads only its arguments.
- Cleanup: TERM it and give it the kill grace. The mark reaper cannot reach its containers (conmon reparents to PID 1); the script removes its own containers by label.
- Time: not measured. Estimates: Rolling cold with Nav2 60 to 90 min; warm ccache 30 to 50 min per distro, 1 to 1.5 h for both. 720 s does not fit; 7200 s shared with the workspace's checks is tight.
- Public: all 18 repos of the Rolling simulator closure clone over https with no login (checked with `env -i` and `GIT_TERMINAL_PROMPT=0`); Jazzy not checked yet (same repos, other pins).
- Manifest: rolker/unh_marine_autonomy, branch `rolling`, `project11.manifest.yaml`. The branch may not be GitHub's default.
- repos-manifest: the script uses a copy pinned to an agent_workspace SHA, and asks whether we would rather it used the host's copy.
- Status: #457's plan is being revised after its plan review; its PR 1 is Rolling only, Jazzy is PR 2; it will say when PR 1's script runs by hand.

What this changes in scope: the route is the setting (the project has chosen its side; the owner still confirms the workspace side). The question of which repository to clone is answered (unh_marine_autonomy), but the check needs two things it lacks: that repository named per root, since the root is not one, and a named branch in place of the remote's HEAD. Cleanup in containers moves to the script, by label, which leaves the stop window and a KILLed run's leftovers for the plan. The time limit is confirmed as a real change (per-root timeout and a higher run limit). The isolation question (podman under `env -i`) is still open. The sit-rep gains a summary.json to read.

### Recommendations

- Rewrite the first box (or add a comment from the owner) recording the route chosen (project command setting vs adapter verbs) before `plan-task` runs.
- Strike or tick the third box: `ci_wait=never` was set at the owner's request on 2026-12-04.
- In the plan, keep the workspace side generic: one setting for the command, one for the repository it runs from (or a rule that finds it), one per-root timeout, and a stated contract for the command (`BG_JOBS` or a job-count argument it must honour, a result directory for the summary and junit, exit-code meaning). Nothing in the workspace names project11.
- Still open with the project11 session (rolker/unh_marine_autonomy#457): the measured run time (cold and warm ccache, Rolling alone and both distros); whether Jazzy's pins also clone anonymously; where podman's image store and the ccache and apt caches live, and whether rootless podman works under the check's `env -i` (no `XDG_RUNTIME_DIR`, HOME in a sandbox removed every run), which "reads only its arguments" does not settle; how long its label cleanup takes after TERM, and whether a run killed outright has its containers removed at the start of the next.
- The check takes the branch from the project, not the remote's HEAD: a per-root setting for the branch (project11: `rolling`), since `test_suite` tests `refs/remotes/origin/HEAD` today. The repository is named by a per-root setting too (owner/repo, giving the https address as `extract_gh_slug` does), since the root is not a repository.
- Map the script's exit codes in the check: 0 pass; 1 and 3 (flaky only, counted as failed by the owner) a `tests failed` finding; 2 (setup or build error) and 124 (its own deadline) `failed` with the reason, no finding, as a failed clone is today. Pass `--out` (inside `BG_OUT`), `--deadline` (`BG_DEADLINE` less the check's KEEP) and `--jobs 4`, and read the versioned summary.json for the sit-rep's per-distro or per-tier line.
- The stop: the check waits STOP_WAIT (10 s) after TERM, then KILLs; the runner's grace is 30 s. The script's label cleanup must finish in that window, or the wait becomes per-root; a KILLed run's containers are removed at the start of the next run (by the script, or by the check by label).
- Time: 1 to 1.5 h for both distros on a warm ccache, 60 to 90 min for Rolling alone cold (estimates). That needs a per-root timeout, and `background_run_limit` raised above 7200 s (the workspace's checks share it), with the timer unit reinstalled; set both from the measured run, not the estimate.
- Keep repos-manifest pinned to an agent_workspace SHA inside the project's script (its question): the host's copy would tie the nightly result to the main checkout's state, which #700 removed from the check, and a pin keeps the run reproducible. Moving the pin is the project's change.
- Switch project11 on with its PR 1 (Rolling only); Jazzy follows with its PR 2, with nothing more in the workspace.

### Actions
- [ ] The first box (the `ros2_colcon` adapter's `build`/`test` verbs run on the machine) and the project's proposal (a `test_suite_command` setting naming a script in the project, run in rootless podman) are different designs. The owner should choose one before planning, and `docs/design.md#background-checks` should be updated to match. Recommendation: the setting. It works for any project type, keeps podman and ROS out of the workspace (ADR-0003), and the design.md rule "nothing committed to the workspace names a particular project" rules out a `project11` case in `test_command`.
- [ ] Which repository the check clones for a project has no answer today: `root_repo()` needs a repo in `BG_REPOS` at the root's own directory, the `ros2_colcon` `repos` verb lists package repos only, and a repos-manifest root is not a repository, so project11 would be skipped. The plan needs a source that names the repo holding the nightly script (the manifest repo?), never a URL built from a name.
- [ ] Cleanup in containers, to verify, not assume: container processes do not carry `TEST_SUITE_RUN_MARK` and live under a detached `conmon`, so the mark reap does not stop them. Test TERM and KILL mid-run, then check that `podman ps` is empty; likely the script runs `--rm` with a run label and stops them on TERM, and the check removes labelled leftovers at the start and end of every run.
- [ ] The clean environment vs rootless podman: `env -i` drops `XDG_RUNTIME_DIR`, and HOME is the sandbox removed every run, so podman either fails or rebuilds the ROS images every night. The plan has to name a kept image store and the variables the project command gets, and say how that fits the promised isolation.
- [ ] Rewrite the first box (or add a comment from the owner) recording the route chosen (project command setting vs adapter verbs) before `plan-task` runs.
- [ ] Strike or tick the third box: `ci_wait=never` was set at the owner's request on 2026-12-04.
- [ ] In the plan, keep the workspace side generic: one setting for the command, one for the repository it runs from (or a rule that finds it), one per-root timeout, and a stated contract for the command (`BG_JOBS` or a job-count argument it must honour, a result directory for the summary and junit, exit-code meaning). Nothing in the workspace names project11.
- [ ] Still open with the project11 session (rolker/unh_marine_autonomy#457): the measured run time (cold and warm ccache, Rolling alone and both distros); whether Jazzy's pins also clone anonymously; where podman's image store and the ccache and apt caches live, and whether rootless podman works under the check's `env -i` (no `XDG_RUNTIME_DIR`, HOME in a sandbox removed every run), which "reads only its arguments" does not settle; how long its label cleanup takes after TERM, and whether a run killed outright has its containers removed at the start of the next.
- [ ] The check takes the branch from the project, not the remote's HEAD: a per-root setting for the branch (project11: `rolling`), since `test_suite` tests `refs/remotes/origin/HEAD` today. The repository is named by a per-root setting too (owner/repo, giving the https address as `extract_gh_slug` does), since the root is not a repository.
- [ ] Map the script's exit codes in the check: 0 pass; 1 and 3 (flaky only, counted as failed by the owner) a `tests failed` finding; 2 (setup or build error) and 124 (its own deadline) `failed` with the reason, no finding, as a failed clone is today. Pass `--out` (inside `BG_OUT`), `--deadline` (`BG_DEADLINE` less the check's KEEP) and `--jobs 4`, and read the versioned summary.json for the sit-rep's per-distro or per-tier line.
- [ ] The stop: the check waits STOP_WAIT (10 s) after TERM, then KILLs; the runner's grace is 30 s. The script's label cleanup must finish in that window, or the wait becomes per-root; a KILLed run's containers are removed at the start of the next run (by the script, or by the check by label).
- [ ] Time: 1 to 1.5 h for both distros on a warm ccache, 60 to 90 min for Rolling alone cold (estimates). That needs a per-root timeout, and `background_run_limit` raised above 7200 s (the workspace's checks share it), with the timer unit reinstalled; set both from the measured run, not the estimate.
- [ ] Keep repos-manifest pinned to an agent_workspace SHA inside the project's script (its question): the host's copy would tie the nightly result to the main checkout's state, which #700 removed from the check, and a pin keeps the run reproducible. Moving the pin is the project's change.
- [ ] Switch project11 on with its PR 1 (Rolling only); Jazzy follows with its PR 2, with nothing more in the workspace.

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

## Plan Authored
**Status**: complete
**When**: 2026-12-04 17:22 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-694/plan.md` at `22515483`

test_suite runs a project's own command from five per-project settings (test_suite_command, test_suite_repo, test_suite_branch, test_suite_timeout default 3600, test_suite_grace default 10, max 70), passing `--out <dir> --deadline <epoch> --jobs 4` in the clean environment plus XDG_RUNTIME_DIR and DBUS_SESSION_BUS_ADDRESS; exit 0 pass, 1/3 a tests-failed finding, 2/124 failed with a reason, 143 stopped; summary.json (schema 1) feeds the finding summary, counts and a key that includes member-repo commits. The runner gives describe the root and honours an optional `grace:` up to 90 s, which keeps TimeoutStopSec 240. Switch-on and the run-limit raise are the owner's, after #457's script is measured by hand. Draft PR not made: the host owns every push.

## Plan Review
**Status**: complete
**When**: 2026-12-04 17:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #694 — Nightly test-suite check for projects, project11 first, so their merges need not wait for GitHub CI
**Plan**: `.agent/work-plans/issue-694/plan.md` at `22515483`
**Branch**: `feature/issue-694`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One workspace PR: one check, the runner's describe, five keys, tests, docs. The switch-on is left to the owner. |
| Issue alignment | Needs work | It covers the review's actions (route, repo and branch settings, per-root timeout, cleanup, environment, exit map, member-repo key). The host's two answers change it: exit 2 now makes a finding, and a passing night gets one line. The second needs a contract channel the plan lacks (finding 1). Serves: "Trust, control and information (merges without waiting on GitHub CI, with the same care); `docs/design.md#background-checks`". Checked: the README goal heading exists (line 50) and `## Background checks` is in design.md (line 1144). |
| File targeting | Needs work | `background_checks_timer.sh` (header) and `tests/test_background_checks_timer.sh` (`test_stop_timeout_derivation`) are missing (finding 3). `sitrep_background.sh` and its test are needed for the passing line (finding 1). |
| Consequences | Needs work | Same as File targeting. The summary.json and exit-code contract has to go back to #457 with the exit-2 change. |
| Principle alignment | Needs work | Keep one current design and Verify before claiming: the isolation text (finding 4). The no-project-names rule (design.md rules row, line 212): the knowledge note (finding 5). |
| ADR compliance | Good | ADR-0003: no project name or podman in the code. ADR-0011: not triggered; checked that the five keys are in neither `unused_settings` nor `registration_refused`. ADR-0013 and ADR-0017: addressed. |
| ROS conventions | N/A | Workspace plan; ROS stays in the project's script. |

### Findings

1. **[Issue alignment]** Answer (2), one line on a passing night, has no way through today's contract. The runner clears `reason` for a check that ran (`background_checks.sh` ~844: `status=ran; reason=""`). `counts.json` holds numbers only, so it cannot carry a sha or a distro result. The plan needs a named channel, for example `$BG_OUT/note` read only for `ran`. That means changes in the runner (results.json field), `sitrep_background.sh` (the `background_check=` line or a new key), the knowledge note's contract, and tests in `test_background_checks.sh` and `test_sitrep_background.sh`. The answer itself is sound: one line, taken from summary.json when it is there and left out otherwise.
2. **[Issue alignment]** Answer (1) is sound: exit 2 is a check that ran with a finding labelled "setup or build failed", keyed like a test failure (first_seen kept), and a failure of the check itself stays `failed` with no finding. It holds only if exit 2 means the branch. The project's script also has a run lock it shares with hand runs, plus podman, cache and network setup. A night that overlaps a hand run, or a host with podman broken, would then raise a finding against the branch. The plan should (a) rewrite the exit-map bullet and the tests for this answer, and (b) put in the contract sent to #457 that the script's own environment problems (lock held, podman or cache unusable) use another exit code, which the check maps to `failed` with no finding.
3. **[File targeting / arithmetic]** The plan's 90 + 30 + 60 + 30 = 210 s holds only if the per-check grace replaces just the group's kill-after. The runner's stop path also waits a grace for leftovers (header lines 47-49). If that wait also takes the check's grace, the stop is 90 + 90 + 60 + 30 = 270 s, over `TimeoutStopSec=240`. The plan should say the leftovers' wait stays `GRACE`. It should also add a `MAX_CHECK_GRACE=90` constant that `test_stop_timeout_derivation` in `test_background_checks_timer.sh` reads (today it reads only `GRACE`, so the 3 x grace + cap bound would miss a 90 s grace), and update `background_checks_timer.sh`'s Time limits header. On the check's side, give KEEP's formula: it has to cover the KILL after the command's grace, the 5 s reap and the copy's removal (for example KEEP = grace + 50). Then `--deadline` = BG_DEADLINE − KEEP − grace, and the check's KILL lands before the runner's cut. The rest fits: grace max 70, describe `grace:` 70 + 20 = 90, which is inside the 1-90 clamp. `TimeoutStartSec` = run limit + 600 follows the owner's raise.
4. **[Principle alignment]** The allow-list holds no credential as a value. Still, `XDG_RUNTIME_DIR` and the session bus lead to the user's agent sockets (ssh or gpg agent, keyring) and to the Secret Service, where `gh` may keep its token. design.md lines 1221-1227 say the command runs "with no token or ssh agent… through its environment", which would no longer hold as written. Two changes. Drop `DBUS_SESSION_BUS_ADDRESS`: the script derives it from `XDG_RUNTIME_DIR/bus` (scratchpad facts), so only what's needed. And have the design bullet and the note say plainly that the runtime directory reaches the user's session sockets, the same uid could reach them by path, and the environment is not a security boundary.
5. **[Principle alignment]** The knowledge note and design text have to use synthetic names (design.md rules row: "Nothing committed to the workspace names a particular project"). The contract section of the plan has project11 asides (`~/.cache/project11-nightly`) and "measured cost to be filled from the hand run". Keep the project's figures in the progress log and on #457, not in the note. The workspace code passes this rule: nothing in it names the project.
6. **[Consequences]** Should-fix: the podman kill proof the checkpoint asked for is the owner's step 6, after merge. `Closes #694` would close the issue before it is done. Use `Part of #694` and leave a box for the owner's run, or keep the issue open until the run is recorded. Step 6's `"background_checks=... test_suite"` should name the full value to set.

Checked and fine: the switch-on steps (setting, run-limit raise, timer reinstall, TERM-and-`podman ps` run) belong to the owner and no agent runs them. The default timeout of 3600 and run limit of 7200 are safe before the measurement: the project is skipped while `test_suite_command` is unset, and a command set without a timeout is cut as `failed: stopped at its deadline`, with no finding.

### Summary

The design is sound and keeps workspace code free of any project type. Four items must change before implementation: a channel for the passing-night line, the exit-2 finding with a separate code for the script's own environment problems, which grace the stop arithmetic uses (with the timer test that holds it), and an honest isolation text without the bus variable.

### Recommended Actions

- [ ] Add a "ran" note channel (runner, results.json, sitrep_background.sh, note, tests) for the passing-night line.
- [ ] Rewrite the exit map for exit 2 as a "setup or build failed" finding; ask #457 for a separate exit code for its own environment problems.
- [ ] State that the leftovers' wait keeps `GRACE`; add `MAX_CHECK_GRACE` to the runner and to `test_stop_timeout_derivation`; update the timer header; give KEEP's formula.
- [ ] Drop `DBUS_SESSION_BUS_ADDRESS`; correct design.md's "no token or ssh agent" text for the runtime directory.
- [ ] Synthetic names in the knowledge note; `Part of #694` (or an owner box) until the kill proof is recorded.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 17:25 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (4 must-fix need a revised plan; decisions listed for the owner's veto)
**After**: plan
**Decision**: revise

Decisions for the revision:
1. Passing night: drop the per-distro line; a pass shows "ran" as today. No new channel (simpler; nothing in the owner's words asks for it).
2. Exit codes: 2 = the branch's build or setup is broken, a finding; a new code (4 proposed, asked of the project11 session 2026-12-04) = the script's own problem (lock held, podman, cache, network), a failed check with its reason and no finding. Other codes as before.
3. Stop arithmetic: the per-check grace replaces only the group's kill wait; give the formula for the time kept back before the deadline, and add the timer script's header and test_stop_timeout_derivation to the files.
4. Environment: only XDG_RUNTIME_DIR is added (DBUS_SESSION_BUS_ADDRESS dropped; the script derives it). Correct design.md's isolation text: the project's command can reach the user's runtime directory (agent sockets), the same trust as running the project's own script by hand.
5. The knowledge note uses synthetic names; project11's paths and times stay in the issue and the PR.
6. "Part of #694", not "Closes": the issue stays open until the owner's switch-on run is recorded.

## Plan Authored
**Status**: complete
**When**: 2026-12-04 17:27 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Plan**: `.agent/work-plans/issue-694/plan.md` at `d5259fc2`

Revision 1, per the plan-revise Checkpoint and the project11 session's answers. Exit 2 (the branch at fault) is a `setup or build failed` finding. Exit 4 (agreed 2026-12-04: the lock, podman, runtime dir, cache, network or mirror failures) is a failed check with summary.json's `reason`, and no finding. The script returns codes in the order 124, 4, 2, 1, 3, 0. A pass shows "ran" and nothing more. Only XDG_RUNTIME_DIR is added, and design.md's isolation text says what it reaches. The per-check `grace:` replaces only the group's kill wait (MAX_CHECK_GRACE 90; 90+30+60+30 = 210 s under TimeoutStopSec 240), with the timer header and test_stop_timeout_derivation in scope. KEEP = g + 50 and --deadline = the cut less g. The knowledge note uses synthetic names, and the PR is `Part of #694`, the issue closing on the owner's switch-on run.

## Plan Review
**Status**: complete
**When**: 2026-12-04 17:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: ready

**Issue**: #694 — Nightly test-suite check for projects, project11 first, so their merges need not wait for GitHub CI
**Plan**: `.agent/work-plans/issue-694/plan.md` at `d5259fc2`
**Branch**: `feature/issue-694`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Still one workspace PR, `Part of #694`; the switch-on stays with the owner. |
| Issue alignment | Good | Follows the six decisions of the plan-revise Checkpoint and the exit 4 agreed with the project11 session. Serves: "Trust, control and information (merges without waiting on GitHub CI, with the same care); `docs/design.md#background-checks`" (checked: README line 50 heading, design.md `## Background checks`). |
| File targeting | Good | The timer header and `test_background_checks_timer.sh` are now listed. No sitrep_background.sh change is needed now that a pass shows only "ran". |
| Consequences | Good | Exit 2 and 4, the order 124>4>2>1>3>0 and the top-level `reason` are recorded as agreed with #457. |
| Principle alignment | Good | Synthetic names in the note; isolation text corrected; one variable added. |
| ADR compliance | Good | ADR-0003 (no project in code), ADR-0011 not triggered (re-checked: no test_suite key in any `unused_settings` or `registration_refused`), ADR-0013, ADR-0017. |
| ROS conventions | N/A | Workspace plan. |

### Earlier findings (review at 22515483)

1. Passing-night channel: resolved by the Checkpoint's decision to drop the line; a pass shows "ran" as today, so no new channel and no sit-rep change.
2. Exit 2 vs the script's own problems: resolved. 2 is a `setup or build failed` finding keyed like a test failure, and 4 (lock, container tool, runtime dir, cache, network, mirrors) is a failed check with summary.json's `reason` and no finding, `failing` left as it was. Tests cover both, the second night's first_seen included.
3. Stop arithmetic: resolved. `grace:` replaces `GRACE` only for the check's own group (kill-after, wait after TERM, the grace kept back); leftovers, the retake and probes keep 30. Worst stop 90 + 30 + 60 + 30 = 210 s, under the timer's 240; the derivation test reads `MAX_CHECK_GRACE` (during_check = max_check_grace + 2 x grace + cap). On the check side, KEEP = g + 50: the command's KILL lands at `BG_DEADLINE - 50`, which leaves 50 s for the 5 s reap and the copy's removal, and `--deadline` = `BG_DEADLINE - 2g - 50`. On a stop the check waits g, then KILLs, reaps 5 s and removes the copy inside the runner's g + 20, so the removal gets about 15 s. A small clone fits. The runner keeps back the check's own grace (at most 90) in the budget, so its KILL still ends by the run's deadline.
4. Environment: resolved. Only `XDG_RUNTIME_DIR` is added, the tests assert no `DBUS_SESSION_BUS_ADDRESS`, and design.md's "no token or ssh agent" sentence (still at ~line 1225, to be changed) is corrected to say what the runtime directory reaches and that the environment is not a security boundary.
5. Synthetic names: resolved for the knowledge note and design.md; project11 appears only in the plan, which is history.
6. Closing: resolved. `Part of #694`, and the issue closes on the owner's recorded switch-on run (`gh_create_pr.sh` and `merge_pr.sh` do not require `Closes`, grep checked). Step 6 now reads the current `background_checks` value before replacing it.

### Findings (new, should-fix)

1. **[Consequences]** The exit order lets one distro's 124 or 4 hide another distro's real failure. If Rolling's tests fail while the Jazzy image build hits a mirror error, the script returns 4 and the night is a failed check with no finding, so the Rolling failure is not recorded. That is loud, not silent: the failed line shows in the sit-rep. Still, the failed reason should list each distro's result from summary.json when it is present (for example "jazzy error: mirror; rolling fail"), so the owner sees what was hidden. The alternative, a finding made from a distro's `fail` on a 124 or 4 night, is the owner's call.
2. **[File targeting]** Keep today's elapsed-time test (`secs >= t`, test_suite ~501) to tell `timeout`'s 124 or 137 from the script's own 124. Both give the same exit code, and only the first is "did not finish in the time left". Make the summary.json `reason` one line and clipped before it becomes the check's reason. The runner keeps only the first line, which could otherwise be a stray first line.

### Summary

All four must-fix items and both should-fix items from the first review are resolved, and the stop and deadline arithmetic holds at the limits (g ≤ 70, describe grace ≤ 90, 210 s ≤ 240 s). Two new should-fix points can be handled during implementation. The plan is ready.

### Recommended Actions

- [ ] On a 124 or 4 night, put each distro's summary.json result in the failed reason.
- [ ] Keep the elapsed-time test that tells `timeout`'s 124 from the script's own; make the summary.json `reason` one line.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 17:28 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (second plan review: 0 must-fix; its two should-fix go to implement as directions)
**After**: plan
**Decision**: proceed

Directions for implement: (1) a failed check's reason lists each distro's result from summary.json, so a deadline or environment failure on one distro never hides another's test failure; (2) keep the elapsed-time test to tell the script's own 124 from timeout's 124, and cut summary.json's reason to one line before use.

## Implementation
**Status**: complete
**When**: 2026-12-04 17:56 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Plan**: `.agent/work-plans/issue-694/plan.md` at `d5259fc2`
**Commits**: `8f17350b` (settings), `e28c057c` (runner), `d07c400d` (check), `ececce96` (docs)

Steps 1 to 5 of the plan are done; step 6 (switch-on) is the owner's, after merge, and nothing of it was run. The PR should say `Part of #694`.

- Settings: `test_suite_command`, `test_suite_repo`, `test_suite_branch`, `test_suite_timeout` (1-86400, absent 3600) and `test_suite_grace` (1-70, absent 10) in `_project_registry.sh` (validation, header), `project_setting.sh`, `.agent/projects.local.example`, `script_reference.md`. The command takes build/test's refusals plus a first word that is a relative path inside the copy. Every type reads them.
- Runner: describe gets `BG_ROOT_NAME`, `BG_ROOT_PATH`, `BG_WORKSPACE` (run, dry-run, mark-wrong). An optional `grace:` (clamped to `MAX_CHECK_GRACE` 90 with a warning; a non-number is ignored with a warning) replaces `GRACE` only for the check's own group: its kill-after (so a stop's wait too) and its budget. Leftovers, snapshots and probes keep 30. The worst stop is 210 s, under `TimeoutStopSec=240`. The timer header was updated, and `test_stop_timeout_derivation` reads `MAX_CHECK_GRACE`.
- Check: as in the plan's contract (args, `XDG_RUNTIME_DIR` alone, exit map 0/1/3/2/4/124/143/other, summary.json read set, key `<sha>-<12 hex>`, `last_summary.json` and `failing.summary.json` kept). The workspace's path is unchanged. The checkpoint's directions are done: (1) every failed reason lists each distro's result (`distros: rolling fail, jazzy error`); (2) the elapsed-time test still tells timeout's 124/137 from the script's own 124, and summary.json's `reason` is cut to its first line (150 characters) before use.

Contract with the project11 session (rolker/unh_marine_autonomy#457): the plan's contract section as agreed, unchanged in substance. Details the script should know, none of which changes what it does:
- The check also refuses a first word that is missing or not an executable file inside the copy (a link out of it included), as a failed check.
- summary.json over 1 MiB, or not a regular file, is not used (the finding is then made from the exit code).
- The failed-reason wording is `the test command could not run (exit 4): <reason>`, `the test command stopped at its deadline (<n>s)` and `the test command exited <n>`, each followed by `; distros: ...` when summary.json is usable.
- Exit 2's title reads `Nightly tests on <branch>: setup or build failed at <short sha>`.

Deviation: the key-validation tests went into `test_project_file.sh` (where every per-project key's tests live, and whose known-keys assertion needed the new list), not `test_project_registry.sh`.

Tests, all with `run_script_tests.sh -j 4`:
- `--files` over the five changed test suites selected 9 suites, and all passed in 159 s. Three of them have new tests: test_test_suite_check.sh (318 assertions, with 7 new project tests) and test_background_checks.sh (295, with 2 new: describe sees the root, and the check grace). The other two changed suites were test_project_file.sh (895, with 1 new key test) and test_sitrep_background.sh (121, with 1 new project-root case). test_background_checks_timer.sh also ran, with its derivation test updated.
- `--files` over the changed scripts (`_project_registry.sh` reaches every suite) selected all 71 suites, and all passed in 397 s.

No test signals a process it did not start. No podman, systemd unit, real nightly run, fetch, real `~/.claude` or real state directory was touched.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-694 at `10bac90a`
**Base**: main
**Depth**: Deep (reason: ~1100 lines of runner, check and registry code across 9 non-plan files; process-signal and stop-time paths)
**Must-fix**: 2 | **Suggestions**: 9
**Round**: 1 | **Ship**: continue — round 1: 2 must-fix; first round always re-reviews after fixes

Contract checks (host's list): stop arithmetic matches (check asks g+20 <= 90 = MAX_CHECK_GRACE; worst stop 90+30+60+30 = 210 s < TimeoutStopSec 240; KEEP = g+50; --deadline = cut - g); only XDG_RUNTIME_DIR is added to the env -i set, project roots only (test_suite:672); exit map 0/1/3 tests failed, 2 setup or build failed finding, 4 failed check with no finding, 124 own deadline, 143 stop matches the plan; no project11 name in workspace code or docs (grep of the diff). Suites run, all pass: test_test_suite_check.sh 318, test_background_checks.sh 295, test_background_checks_timer.sh 222, test_project_file.sh 895, test_project_registry.sh 423, test_sitrep_background.sh 121. shellcheck --severity=warning clean. Cross-model: gemini and codex completed.

### Findings
- [x] (must-fix) counts.json passes the whole normalized summary as one jq argument (`--argjson s "$SUMMARY"`); over 128 KiB (MAX_ARG_STRLEN, SUMMARY_MAX allows 1 MiB) jq fails with E2BIG (rc 126, reproduced), set -e kills the check: no finding, failing not updated or cleared. Feed it on stdin; add a >128 KiB summary test (Claude, codex) — `.agent/background_checks/test_suite:738`
- [x] (must-fix) exit 4's reason: `jq -r '.reason // empty' | head -n 1` under pipefail + set -e aborts the check (SIGPIPE/EPIPE, reproduced by codex) when reason has a long later line; take the first line inside jq; add a test (Claude, gemini, codex) — `.agent/background_checks/test_suite:727`
- [x] (suggestion) exit 4 with no summary reason and a silent command: the log fallback's last line is the check's own `command: ...` header, given as the reason; skip the two header lines (gemini) — `.agent/background_checks/test_suite:728`
- [x] (suggestion) a schema-1 summary with an empty (or all-malformed) distros list gives exit 1 a finding with an empty summary; fall back to the exit-code/log text (gemini) — `.agent/background_checks/test_suite:778`
- [x] (suggestion) a failed reason puts the free-form why and passing distros before failing ones, and fail_with cuts the end, so the failing distro the header promises can be cut off; put non-passing distros first or budget for them (codex, gemini) — `.agent/background_checks/test_suite:729`
- [x] (suggestion) summary.json is checked, parsed and copied through separate opens while unreaped helpers may still run; read one bounded snapshot and use it for parse and retention (codex) — `.agent/background_checks/test_suite:516`
- [x] (suggestion) budget subtracts only D_GRACE, but the leftover sweep after the check waits the runner's GRACE (30); a grace below 30 (test_suite_grace < 10) lets the sweep run past DEADLINE; subtract max(D_GRACE, GRACE) (Claude) — `.agent/scripts/background_checks.sh:837`
- [x] (suggestion) KEEP = g+50 (up to 120) exceeds the runner's FLOOR 60, so a short effective limit makes "failed: no time left" instead of a skip; exit 75 there, and validate or document that test_suite_timeout must exceed KEEP + g (Claude, codex) — `.agent/background_checks/test_suite:675`
- [x] (suggestion) the stop path leaves ~15 s (RUNNER_EXTRA 20 - 5 s reap) to remove the copy before the runner's KILL, against ~45 s on the deadline path; raise RUNNER_EXTRA or say the command builds outside the copy (Claude) — `.agent/background_checks/test_suite:140`
- [x] (suggestion) small hardening: read_summary iterates an object given for failed/repos/tiers as values (guard type == "array"); describe_check's invalid second `grace:` line warns without resetting D_GRACE (gemini) — `.agent/background_checks/test_suite:536`, `.agent/scripts/background_checks.sh:417`
- [x] (suggestion, issue 706, pre-existing on main, fix under 706 not here) cause of the real runner's TERM: the stub curl and signal_runner_lines send TERM to the farthest ancestor whose cmdline is `bash */.agent/scripts/background_checks.sh run`; the installed unit's ExecStart is /home/roland/agent_workspace/.agent/scripts/background_checks.sh run (checked with systemctl --user cat), which runs through the shebang as exactly that cmdline, so under the nightly test_suite check the farthest match is the real runner. Match argv[1] against the sandbox's own $d/ws path (Claude) — `.agent/scripts/tests/test_background_checks.sh:1640`, `:1660` (deferred: issue 706's cause, pre-existing on main; the coordinator leaves it to the fix under 706)

## Implementation
**Status**: complete
**When**: 2026-12-04 18:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-694 at `859534e8`
**Addressed**: Local Review (Pre-Push) at `10bac90a` (2026-12-04 18:08 -05:00)
**Commits**: d1d892e6, d084d733, d2e02037, 865a01ad, cef6731f, 6a60c0ac, 80eced62, 93eb319c, 00a1d601, f8e101a4, 930c32cd, 859534e8

### Actions
- [x] (must-fix) counts.json takes the summary on stdin, not as one jq argument (E2BIG over 128 KiB); test_project_large_summary (190 KB summary) failed on the old code — `.agent/background_checks/test_suite` (d1d892e6)
- [x] (must-fix) exit 4's first reason line is split inside jq, no `| head` under pipefail; test_project_exit4_long_reason (300 KB second line) failed on the old code — `.agent/background_checks/test_suite` (d084d733)
- [x] exit 4's log fallback and the finding's last lines skip the check's two header lines; grep with no match no longer aborts; test_project_exit4_silent — (d2e02037)
- [x] a schema-1 summary with no usable distro falls back to the exit code and log ("lists no usable distro"); test_project_summary_no_distro — (6a60c0ac)
- [x] failed reasons list non-passing distros first and put them before exit 4's cause; test_project_failed_reason_keeps_the_failing_distro — (80eced62)
- [x] summary.json read once, bounded (10 s, SUMMARY_MAX+1 bytes) into a snapshot used for every check and both kept copies; no deterministic race test, the summary tests cover the path — (865a01ad)
- [x] leftover sweep counted in a check's budget (coordinator decision); test_budget_counts_the_sweep (~152 s of 200), test_run_limit limits raised 130→160 and 0128→0168 — `.agent/scripts/background_checks.sh` (00a1d601, 859534e8)
- [x] a project with no more than KEEP+g (2g+50) left is skipped "run time limit reached (...)" before the clone, and after a clone that took the time (coordinator decision); test_project_too_little_time_skips — (93eb319c)
- [x] RUNNER_EXTRA documented, not raised (g ≤ 70 and MAX_CHECK_GRACE 90 leave no room): the copy is the clone alone, removal gets about 15 s, a KILLed copy is removed next run — knowledge note and check header (f8e101a4)
- [x] failed/repos/tiers read only when lists; a bad later `grace:` resets to the runner's; tests in both suites — (cef6731f)
- [x] curl stub and signal_runner_lines in test_background_checks.sh — `.agent/scripts/tests/test_background_checks.sh` (deferred: issue 706's cause, pre-existing on main; the coordinator leaves it to the fix under 706)

### Contract changes (rolker/unh_marine_autonomy#457)
- Exit 4's failed reason now reads `the test command could not run (exit 4); distros: <non-pass first>, ...; <cause>` (was `...(exit 4): <cause>; distros: ...`). The distros list in every failed reason puts non-pass distros first.
- A project run with no more than 2g + 50 seconds left is skipped, not failed; test_suite_timeout should be well above 2g + 50.
- The copy holds only the clone: the command builds and caches outside it.

### Suites run (each on its own, worktree copy)
- test_test_suite_check.sh: 348 passed, 0 failed
- test_background_checks.sh: 297 passed, 0 failed (failed once in a scoped run on test_run_limit_leading_zero; fixed in 859534e8, rerun)
- test_background_checks_timer.sh: 222 passed, 0 failed, 0 skipped
- test_sitrep_background.sh: 121 passed, 0 failed
- test_project_file.sh: 895 passed, 0 failed
- test_skill_paths.sh: 304 passed, 0 failed
- Also a scoped run_script_tests.sh -j 4 of 63 suites for the changed files: 62 passed, test_background_checks.sh failed as above before its fix.
- shellcheck (warning) on the changed scripts: clean.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:31 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-694 at `b9f57f0e`
**Base**: main
**Depth**: Deep (reason: fix-round re-review classified on the whole branch diff, ~1300 lines of runner, check and registry code)
**Must-fix**: 1 | **Suggestions**: 6
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 2), not rising — fix and ship rather than another full round

Round 1 confirmed fixed: both must-fix (counts.json summary on stdin, tested with a 190 KB summary; exit 4's first line inside jq, tested with a 300 KB second line) and the suggestions, with the 706 stub deferred to feature/issue-706 as the host decided. Host decisions checked: a project with no more than KEEP + g (2g + 50) seconds left is skipped (exit 75, "run time limit reached (...)") before the clone, and again after a clone that used the time (t <= g), never failed; the runner's budget now subtracts the check's grace, the sweep's GRACE and the reserve (which holds the second snapshot's share and its own grace), tested by test_budget_counts_the_sweep. The 0128 -> 0168 limit only follows the new budget: 128 - 30 - 30 - 33 = 35 would fall under the 60 s floor and skip the check; 168 leaves 75, and 0168 still has a non-octal 8, so the test still exercises the leading-zero parse; it hides nothing. Suites run, all pass: test_test_suite_check.sh 348, test_background_checks.sh 297, test_background_checks_timer.sh 222, test_project_file.sh 895, test_sitrep_background.sh 121. Cross-model: gemini and codex completed; plus a Claude adversarial pass on the fix diff.

### Findings
- [x] (must-fix) exit 4 with a valid summary.json that has no string reason: `jq -r '(.reason // "") | split("\n")[0]'` prints `null` ("" splits to [], [0] is null; reproduced on jq 1.8.1), so the reason reads "...; null" and the log fallback never runs; a regression of the round-1 fix. Use `(split("\n")[0] // "")`; add a test with a schema-1 summary, no reason, and assert the log's last line (lead, Claude) — `.agent/background_checks/test_suite:763`
- [x] (suggestion) the log fallback's grep has no `-a`: a NUL byte in a container or build log makes GNU grep treat it as binary and drop the line; use `grep -a` (gemini) — `.agent/background_checks/test_suite:766`
- [x] (suggestion) the skip after the clone (t <= g) has no test: exit 75 with its reason, and the EXIT trap still removing work and run.mark; a boundary case at exactly 2g+50 and 2g+51 left would pin the documented threshold (Claude) — `.agent/background_checks/test_suite:705`
- [x] (suggestion) on a stop, read_summary (up to 11 s plus three jq passes over 1 MiB) and the last_summary.json replace run before the STOPPED check, inside the ~15 s the stop leaves for removal; check STOPPED first (gemini) — `.agent/background_checks/test_suite:730`
- [x] (suggestion) a project whose adapter `repos` verb fails or returns nothing is skipped "no repo list" by the runner even when test_suite_repo names the repo; say so in the contract, or let a check that needs no repo list run (codex) — `.agent/scripts/background_checks.sh:955`
- [x] (suggestion) distro_results cuts at 160 characters, so with several non-pass distros or long names a failing one can still be cut; fit whole entries and say "(+n more)" (codex) — `.agent/background_checks/test_suite:569`
- [x] (suggestion) tiers[].result goes through tostring, so an object or array result is printed into the finding; keep strings only, as for every other field (gemini) — `.agent/background_checks/test_suite:555`

## Implementation
**Status**: complete
**When**: 2026-12-04 18:44 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-694 at `2e943665`
**Addressed**: Local Review (Pre-Push) at `b9f57f0e` (2026-12-04 18:31 -05:00)
**Commits**: 0d6de062, 9777bfba, c0bafcc0, 86163dc4, 714d2f1e, 4c270507, 2e943665

### Actions
- [x] (must-fix) exit 4 with no string reason no longer prints `null`: `(split("\n")[0] // "")`; the exit-codes test adds a schema-1 summary with no reason and expects the log's last line (failed on the old code) — `.agent/background_checks/test_suite` (0d6de062)
- [x] the log fallback greps with `-a`; test_project_exit4_binary_log (a NUL in the last line; old code gave "binary file matches") — (9777bfba)
- [x] the skip after the clone and the exact 2g+50 boundary tested with a frozen clock (stub date, a git wrapper that adds clone time): 70 s skips, 71 s runs; 80 s with a 15 s clone skips after the copy and leaves no copy or run.mark; each fails with its skip removed — `.agent/scripts/tests/test_test_suite_check.sh` (c0bafcc0)
- [x] a stop is checked before summary.json is read; a stopped run's summary no longer replaces last_summary.json; asserted in the TERM test (failed on the old code) — (86163dc4)
- [x] a check whose describe says `repo_list: optional` runs with an empty BG_REPOS when the adapter's `repos` fails (the backstop then watches the root's folder); others are still skipped "no repo list (...)"; test_suite says it when test_suite_repo is set; tests in both suites, the runner's failed on the old code — `.agent/scripts/background_checks.sh` (714d2f1e)
- [x] the distros list in a reason holds whole entries, failing first, the rest counted "(+n more)"; test_project_many_distros_whole (old code cut mid-entry) — (4c270507)
- [x] a tier result that is not a string reads as none and is not printed; test_project_tier_result_not_a_string — (2e943665)

### Contract changes (rolker/unh_marine_autonomy#457)
- With test_suite_repo set, the check runs even when the adapter's `repos` fails (new describe key `repo_list: optional`, documented in the knowledge note).
- A tier `result` must be a string to be shown; the distros list in a failed reason may end "(+n more)".
- A stopped run's summary.json is not read or kept.

### Suites run (each on its own, worktree copy)
- test_test_suite_check.sh: 373 passed, 0 failed
- test_background_checks.sh: 299 passed, 0 failed
- test_background_checks_timer.sh: 222 passed, 0 failed, 0 skipped
- test_sitrep_background.sh: 121 passed, 0 failed
- test_project_file.sh: 895 passed, 0 failed
- test_skill_paths.sh: 304 passed, 0 failed
- Also a scoped run_script_tests.sh -j 4 for the 5 changed files: all 9 suites passed in 146 s.
- shellcheck (warning) on the changed scripts: clean.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-694 at `cc81f96d`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 1 | **Suggestions**: 1
**Round**: 3 | **Ship**: continue — round 3: 1 must-fix include a design/correctness concern (not mechanical)

Scope: the round-2 findings and the fix diff 0d6de062..2e943665 with 714d2f1e. Cross-model: skipped (round-3 convergence check, per handoff). Round 2 confirmed fixed: no reason now gives "" and the log fallback (`split("\n")[0] // ""`), grep -a, tests for the 2g+50 boundary and the skip after the clone, the stop handled before summary.json is read, distros as whole entries with "(+n more)", tier results kept only as strings. Suites run, all pass: test_test_suite_check.sh 373, test_background_checks.sh 299, test_background_checks_timer.sh 222, test_sitrep_background.sh 121.

On 714d2f1e (`repo_list: optional`), the host's three questions. Needed: test_suite alone cannot fix it (the runner skips the root's checks before running any), so a runner change or a documented limit are the only routes; the round-2 suggestion offered the documented limit as the simpler one. Backstop: with the adapter's list unavailable the snapshot watches only the root's own folder. A member repo is a nested repository (its own .git), which the outer repo's status, diff and ls-files do not look inside, and a root that is not a repo gives the same failure markers before and after. So a check that changed a member repo is recorded `ran`. This is reasoned from git's behaviour, not reproduced: the throwaway repo test was denied here. Other checks: only a check that declares the key runs. The others still get "no repo list", but each now first spends a describe (bounded at 30 s) and two snapshots, and one whose describe fails is recorded `failed: <describe error>` rather than `skipped: no repo list`.

### Findings
- [x] (must-fix) `repo_list: optional` runs test_suite with a backstop that cannot see member repos (nested repos are invisible to the root folder's snapshot), so a run that changed one is recorded `ran`. That swaps a visible skip for a silent gap, to cover a case (the adapter's repos failing) where every other check of the root is skipped anyway. Simplest: revert 714d2f1e and document in the contract that a project whose adapter repos fails has test_suite skipped "no repo list" too. If it is kept: make the record say the backstop saw only the root folder, and keep the old immediate skip for checks without the key — `.agent/scripts/background_checks.sh:968`, `:805`
- [x] (suggestion) with a known failure appended, fail_with's cut (REASON_FIT 290 less the note) can still take the end of a 160-character distros list for long branch names; the "(+n more)" count is what goes first — `.agent/background_checks/test_suite:569`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (first host answer at rounds; the must-fix is a revert, mechanism, listed for the owner's veto)
**After**: rounds
**Decision**: address

Revert 714d2f1e (`repo_list: optional`): a backstop that watches only the root folder can pass a run that changed a member repo, and the runner change widens other checks. Document instead that a project whose adapter `repos` verb fails has test_suite skipped too ("no repo list"). Also the suggestion: keep "(+n more)" when a known-failure note is appended. Then one narrow check and publish.

## Implementation
**Status**: complete
**When**: 2026-12-04 18:54 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-694 at `33da35d1`
**Addressed**: Local Review (Pre-Push) at `cc81f96d` (2026-12-04 18:48 -05:00)
**Commits**: 6a838bd4, 8b1cc63a, 33da35d1

### Actions
- [x] (must-fix) reverted 714d2f1e (`repo_list: optional`) with `git revert` (6a838bd4; the revert keeps the current progress.md); the knowledge note and the test_suite header now say a project whose adapter `repos` fails or lists nothing has test_suite skipped "no repo list (<message>)" too, even with test_suite_repo set (8b1cc63a) — `.agent/scripts/background_checks.sh`, `.agent/knowledge/background_checks.md`, `.agent/background_checks/test_suite`
- [x] the distros list in a failed reason fits the room the known-failure note leaves, so its "(+n more)" count stays with a long branch name; test_project_many_distros_long_branch (120-character branch, eight failing distros) failed on the old code — `.agent/background_checks/test_suite` (33da35d1)

### Contract changes (rolker/unh_marine_autonomy#457)
- Withdrawn: the describe key `repo_list: optional` and "with test_suite_repo set the check runs even when the adapter's repos fails", listed in the previous entry. A failed `repos` skips test_suite "no repo list (...)".
- The distros list in a failed reason may be shorter than 160 characters when a known failure is appended; it still ends "(+n more)" when entries are left out.

### Suites run (each on its own, worktree copy)
- test_test_suite_check.sh: 374 passed, 0 failed
- test_background_checks.sh: 297 passed, 0 failed
- test_background_checks_timer.sh: 222 passed, 0 failed, 0 skipped
- test_sitrep_background.sh: 121 passed, 0 failed
- test_skill_paths.sh: 304 passed, 0 failed
- shellcheck (warning) on the changed scripts: clean.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-04 18:57 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**Branch**: feature/issue-694 at `0f7dd604`
**Base**: main
**Depth**: Deep (reason: round 4 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 1
**Round**: 4 | **Ship**: recommended — no must-fix findings; remaining suggestions can be applied or tracked

Scope: the round-3 findings and the fix diff 6a838bd4, 8b1cc63a, 33da35d1, 0f7dd604. Cross-model: skipped (round-4 convergence check, per handoff). Checked as asked. The revert leaves no trace of `repo_list`: `git diff 714d2f1e^ HEAD` on background_checks.sh and test_background_checks.sh is empty, `git grep repo_list` outside the work plans finds nothing, and the knowledge note's describe table and skip text have it removed, with the new paragraph saying a failed `repos` skips test_suite too. progress.md lost no entry: every heading and **When** at e75486c6 is still there, and the only removed lines are the two round-3 boxes, now checked; the Checkpoint and Implementation entries are appended after them. The new test_project_many_distros_long_branch fails on the old cut: run from a `git archive` of 33da35d1^ with the new test file, it gives 2 passed, 2 failed (the list cut mid-entry, "fai;", with no count). Suites at HEAD, all pass: test_test_suite_check.sh 374, test_background_checks.sh 297, test_sitrep_background.sh 121.

### Findings
- [ ] (suggestion, follow-up) the round-3 Implementation entry still lists `repo_list: optional` under "Contract changes (rolker/unh_marine_autonomy#457)"; the latest entry withdraws it. When the PR body or the message to #457 is written, take the contract changes from the latest entry — `.agent/work-plans/issue-694/progress.md:379`

## Checkpoint
**Status**: complete
**When**: 2026-12-04 18:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: host (pre-push review approved, 0 must-fix; its one suggestion is met in the PR body, which takes the contract changes from the latest entry)
**After**: publish
**Decision**: publish

## Integrated Review
**Status**: complete
**When**: 2026-12-04 18:58 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #708 at `709ae52`
**Sources**: 2 (Local Review (Pre-Push) @ `0f7dd60` (covers 709ae52 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No PR reviews or conversation comments; no Copilot review was requested. No check-runs on the head: `validate.yml` runs on push to main, schedule and dispatch, not on pull requests.

### Findings
- [x] (suggestion, Local Review (Pre-Push) @ `0f7dd60`) take the #457 contract changes from the latest entry, not round 3's (which lists the withdrawn `repo_list: optional`) — met: the PR body's "Contract with the project side" lists the five current changes and omits `repo_list: optional` — `.agent/work-plans/issue-694/progress.md`

### False positives

## Local Review
**Status**: complete
**When**: 2026-12-04 19:00 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #708 at `d4034519`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff)
**Must-fix**: 1 | **Suggestions**: 3

### Findings
- [x] (must-fix) distro_results stops at the first entry that does not fit, so a long non-pass entry hides a later failing distro that would fit (verified: width 60 gives "distros: (+3 more)" with "jazzy fail" hidden); keep scanning and count only the omitted — `.agent/background_checks/test_suite:581`
- [x] (suggestion) A TERM that arrives after the tests ended (during read_summary and the state writes) is not rechecked, so failing/last_summary.json are updated while the runner records the run interrupted; recheck STOPPED before writing persistent state, as the header promises — `.agent/background_checks/test_suite:758`
- [x] (suggestion) finding_key hashes space-joined "distro repo commit" lines, which are ambiguous when names hold spaces or newlines; hash JSON-encoded tuples instead — `.agent/background_checks/test_suite:609`
- [x] (suggestion) The finding names failing.summary.json even when its cp failed (the previous copy is already removed); add the path to the note only when the copy succeeded — `.agent/background_checks/test_suite:849`

## Implementation
**Status**: complete
**When**: 2026-12-04 19:08 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**PR**: #708 at `36eac267`
**Addressed**: Local Review at `d4034519` (2026-12-04 19:00 -05:00)
**Commits**: 5029f264, 3aa6ddd0, d28f3f0d, 36eac267

### Actions
- [x] (must-fix) distro_results keeps scanning past an entry that does not fit, counting only those left out; the " (+n more)" room is reserved unless the entry is the last and none was skipped. Test test_project_long_entry_hides_no_failure (fails on the old code: "jazzy fail" hidden) — `.agent/background_checks/test_suite:581`
- [x] (suggestion) stop_if_stopped rechecks for a stop after read_summary, before the pass/fail state branch and before `failing` is written; a stop there ends the check by the signal with last_summary.json and failing unchanged. Test test_project_stop_after_the_tests_ended (a jq stub pauses on read_summary's and finding_key's calls while the test TERMs the check it started; 11 assertions fail on the old code) — `.agent/background_checks/test_suite:758`
- [x] (suggestion) finding_key hashes one JSON array [distro, repo, commit] per line (jq -c), sorted; header and .agent/knowledge/background_checks.md updated. Every existing project key changes once (first_seen resets on its next failing run); no real run has happened yet. Test test_project_key_unambiguous (space and newline collisions; both fail on the old code) — `.agent/background_checks/test_suite:609`
- [x] (suggestion) the evidence note names failing.summary.json only when its copy succeeded; the same applied to failing.log (removed first; a failed copy says "log: not kept"). Test test_project_note_names_only_kept_copies (a cp stub fails on that target; 3 assertions fail on the old code) — `.agent/background_checks/test_suite:849`

### Suites run
- test_test_suite_check.sh: 405 passed, 0 failed
- test_background_checks.sh: 297 passed, 0 failed
- test_script_tests_hook_scope.sh: 470 passed, 0 failed
- test_sitrep_background.sh: 121 passed, 0 failed
- test_skill_paths.sh: 304 passed, 0 failed (knowledge text changed)

## Local Review
**Status**: complete
**When**: 2026-12-04 19:11 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #708 at `d7ccc914`
**Depth**: Deep (reason: re-review of the cold read's findings and their fix diff per handoff; no cross-model reviewers, no Copilot)
**Must-fix**: 0 | **Suggestions**: 1

### Findings
- [ ] (suggestion) Follow-up, outside the fix diff: a TERM during the post-tests fail_with paths (exit 4, 124, deadline cut, other exit) is not rechecked, so the check exits 1 with a reason instead of ending by the signal; calling stop_if_stopped before those fail_with calls would make the runner record the run as stopped — `.agent/background_checks/test_suite:780`

### Verified
- All four cold-read findings fixed at the lines named (distro_results scan, stop_if_stopped before state writes, JSON-array key, note names only kept copies).
- Each new test fails on the old test_suite (f855f487, scratch worktree, since removed): long_entry 1 fail, key_unambiguous 2, note_names_only_kept_copies 3, stop_after_the_tests_ended 11; all pass at HEAD.
- test_test_suite_check.sh at HEAD: 405 passed, 0 failed. shellcheck --severity=warning clean on both changed scripts.
- Stubs stay in the sandbox: the jq and cp stubs live in the fixture's <d>/bin, reach only the check's PATH (XPATH / env PATH), exec the real tool otherwise, and write only <d>/paused. The stop test's kill targets $! of a subshell that execs the check, so only that check gets TERM; its jq stub child is released by <d>/go.

## Integrated Review
**Status**: complete
**When**: 2026-12-04 19:12 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #708 at `329d4a4`
**Sources**: 2 (Local Review @ `d7ccc91` (covers 329d4a4 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: none

No PR reviews or conversation comments, and no Copilot review. There are no check-runs on the head because `validate.yml` does not run on pull requests. The cold read's four findings (Local Review @ `d4034519`: one must-fix and three suggestions) are closed by 5029f264, 3aa6ddd0, d28f3f0d and 36eac267. Their boxes are ticked in that entry and in the Implementation entry at `36eac267`, and the re-review at `d7ccc91` confirms them. The pre-push suggestion at `0f7dd60` was closed in the previous Integrated Review.

### Findings
- [x] (must-fix, Local Review @ `d4034519`) distro_results stopped at the first entry that did not fit — fixed in 5029f264 (test_project_long_entry_hides_no_failure) — `.agent/background_checks/test_suite`
- [x] (suggestion, Local Review @ `d4034519`) recheck for a stop after the tests end, before state is written — fixed in 3aa6ddd0 (test_project_stop_after_the_tests_ended) — `.agent/background_checks/test_suite`
- [x] (suggestion, Local Review @ `d4034519`) finding_key's space-joined lines were ambiguous — fixed in d28f3f0d (test_project_key_unambiguous) — `.agent/background_checks/test_suite`
- [x] (suggestion, Local Review @ `d4034519`) the note named copies that were not made — fixed in 36eac267 (test_project_note_names_only_kept_copies) — `.agent/background_checks/test_suite`

### False positives
- (Local Review @ `d7ccc91`, suggestion) a late TERM on the post-test `fail_with` paths (exit 4, 124, deadline cut, other exit) makes the runner record a failed run instead of a stopped one (`.agent/background_checks/test_suite` ~780). Not fixed and not deferred, because the outcome cannot occur. `fail_with` writes no state: it prints a line and exits 1. `last_tests.log` is every run's, and `last_summary.json` and `failing` are already guarded by `stop_if_stopped` at 774, 832 and 845. That guard is what the 3aa6ddd0 fix was for. The runner's record does not depend on the check's exit code on either path a stop takes. (1) When the runner is signalled, `run_bounded` sets CHILD_CUT, and RB_CUT makes the outcome `interrupted` whatever the check's rc was (`.agent/scripts/background_checks.sh` ~877–879, 899–901). (2) When the run's time limit is reached, the check runs under `timeout` without `--preserve-status`, so the rc is 124 or 137 whatever the check exits with, and the outcome is `cut`. Only a TERM sent to the check's own pid by something outside the runner would change the label, and nothing in the system sends one.

## Checkpoint
**Status**: complete
**When**: 2026-12-04 19:13 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Decided-by**: owner
**After**: merge
**Decision**: merge

Owner's answer to the merge dialog for PR 708: "Merge (Recommended)".
