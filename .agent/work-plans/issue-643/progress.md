---
issue: 643
---

# Issue #643 — adapter test can hang forever: no time limit on a Python test or on a layer's colcon test run

## Issue Review
**Status**: complete
**When**: 2026-12-02 10:36 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)

**Issue**: #643

### Scope Assessment

**Well-scoped?** Yes — one PR: a layer bound and a per-test bound in the `ros2_colcon` adapter's `adapter_test`, the settings keys, a dependency note, and tests. The failure is real (8 h 43 min) and the two bounds are justified as complementary. The "other project types" question is the only part that can widen it; keep it to a decision recorded in the plan, not code, unless the plan finds a cheap shared helper.
**Right repo?** Yes — the adapter, settings registry and tests are workspace mechanism. The hang itself is already tracked in rolker/ros2launch_session#6 and the issue excludes it.
**Serves**: "A safeguard has to earn its cost" and the project-adapter goal — `docs/design.md#registry-and-adapters`
**Design picture?** Changes `docs/design.md#registry-and-adapters` only if new project settings keys (limits) are added: the section lists the settings and what `ros2_colcon` leaves unused (design.md line ~490). Adding keys is a design edit in the same change (ADR-0017), but not a change to how parts fit. A new ADR-0011 contract verb or a change to the exit-code contract would change the picture; the issue does not need either.
**Dependencies**: none blocking. `python3-pytest-timeout` is a package on the ROS machine, so the "dependency" is a documented requirement plus a `validate` check, not something the workspace installs (ADR-0009 forbids bare pip).

Factual correction: the issue says the adapter "already bounds its git calls with `timeout -k`". In `.agent/project_types/ros2_colcon/adapter.sh` there is no `timeout -k` (grep finds only a comment near line 1996). The `timeout -k` precedent is in `.agent/scripts/check_branch_updates.sh` (`fetch_limit`) and the review helpers (`_agy_review.sh`, `_cli_review.sh`, `cross_model_review.sh`). The plan should reuse that pattern, not assume one in the adapter. The `colcon test` call is at adapter.sh `adapter_test`, line ~2145, inside a `(cd "$layer_dir" && ...) || rc=$?` subshell, and a failing layer already does not stop later layers.

Open questions sorted:

- Mechanism (the plan decides): how the per-test limit reaches pytest (`--pytest-args` versus `PYTEST_ADDOPTS`; pytest's own precedence is that a `timeout` in `setup.cfg`/`pytest.ini` is overridden by the CLI, while `PYTEST_ADDOPTS` is also CLI-level, so keeping a package's own limit needs a different route, for example `-o timeout=` only when unset, to be tested); what happens when `pytest-timeout` is missing (pytest rejects an unknown `--timeout`, so the adapter has to detect it first: `validate` reporting plus warn-and-run is the conservative shape, and the plan must pick and test it); what is left behind (use `timeout -k` plus a process-group kill, and pytest-timeout's method; test with a child that outlives its parent); how a timeout is reported (exit 124 mapped to "timed out after N s in layer X", other layers still run, final list distinguishes timed-out from failed); whether the layer bound applies to other types (decision recorded, see below).
- Default values and whether they are project settings: mostly mechanism, but see below.
- Needs the owner, or at least his veto: (1) whether the limits become user-visible project settings keys (new surface in the settings file, listed in design.md and in `unused_settings` of `single_project`), versus fixed adapter defaults with an environment override; and what the default numbers are, since a too-short default kills honest long runs on projects the owner knows and the agent does not. (2) Whether `single_project` (whose test command is the project's own string) gets a bound at all: that changes what an owner-written `test=` means (it would be killed at a limit he did not choose). Recommend not bounding it by default and recording that as a decision.

### Principle Alignment

| Principle | Status | Notes |
|---|---|---|
| A safeguard has to earn its cost | OK | Evidence is concrete (8 h 43 min, events.log). Two bounds are justified, but the plan should say what each catches that the other does not, as the issue does, and keep the settings surface minimal. |
| Only what's needed | Watch | Per-test and layer limits both as settings keys plus a missing-plugin check plus other-type bounds is a large surface. Start with the smallest set of keys that lets a project set a limit. |
| Keep one current design | Action needed | If limits become settings keys, `docs/design.md#registry-and-adapters` (settings list and the `ros2_colcon` unused-settings sentence) is updated in the same change, and the key list in `_project_registry.sh` and `project_setting.sh` docs follow. The owner decides whether keys are added (see Scope Assessment). |
| Ask about what matters, and show how much | Action needed | Put the two owner questions (settings keys and defaults; leaving `single_project` unbounded) to him before the plan is fixed; the rest the plan decides and lists for veto. |
| Verify before claiming | Watch | The issue's `timeout -k` claim about the adapter does not hold (see above); the plan must cite the real precedent and verify pytest-timeout option precedence against its installed version rather than from memory. |
| Test what you build (quality standard) | Watch | Tests must cover: a hanging fake `colcon`, timeout reporting and remaining layers still running, leftover child processes, missing plugin, package-set limit preserved. The pure-bash adapter tests under `.agent/scripts/tests/` are the place; a fake `colcon` on PATH needs no ROS install. |

### ADR Applicability

| ADR | Triggered | Notes |
|---|---|---|
| ADR-0011 project-type adapter contract | Yes | `adapter_test` behavior and exit codes are contract. A timeout must stay a non-zero exit with a stable message; `validate_adapter.sh` checks the contract and its unused-settings rules. |
| ADR-0003 workspace infrastructure is project-agnostic | Yes | Mechanism text names no project (host rule); the evidence's project name stays out of scripts, tests and docs. |
| ADR-0009 python package management | Yes | The plugin comes from `python3-pytest-timeout`, never bare pip; any dev-side use goes in `.venv`. |
| ADR-0017 design document is the current picture | Conditional | Applies if settings keys are added. |
| ADR-0004/0005 enforcement hierarchy | Watch | A `validate` check for the missing plugin is the enforcement; a doc line alone would not be. |

### Consequences

- `docs/design.md#registry-and-adapters` settings description, if keys are added.
- Settings key list and validation in `.agent/scripts/_project_registry.sh`, `project_setting.sh` help, and `unused_settings` for `single_project` if the keys do not apply there.
- `.agent/knowledge/build_and_test.md` (ros2_colcon test behavior and the requirement) and `.agent/knowledge/script_reference.md` if a script changes.
- Tests under `.agent/scripts/tests/` for the adapter and the registry keys.

### Recommendations

- Add the layer bound first (`timeout -k` around the per-layer `colcon test`, the pattern in `check_branch_updates.sh`), with a distinct "timed out after N s in layer X" message, exit 124 not counted as an ordinary failure, and remaining layers still run; it covers every hang and needs no new dependency.
- Add the per-test bound second, passed so a package's own `timeout` setting is kept, and make a missing `pytest-timeout` a `validate` finding plus a visible warning at test time, not a silent skip and not a hard failure.
- Decide with the owner before planning: whether the limits are project settings keys and their default values, and that `single_project` is left unbounded (its `test=` command is the owner's own).
- Run the layer bound's kill on the process group, and test that a child launched by a hung test does not survive.
- Correct the issue's `timeout -k` claim in the plan (the adapter has none today) and cite `check_branch_updates.sh` as the precedent.

### Actions
- [ ] If limits become settings keys, `docs/design.md#registry-and-adapters` (settings list and the `ros2_colcon` unused-settings sentence) is updated in the same change, and the key list in `_project_registry.sh` and `project_setting.sh` docs follow. The owner decides whether keys are added (see Scope Assessment).
- [ ] Put the two owner questions (settings keys and defaults; leaving `single_project` unbounded) to him before the plan is fixed; the rest the plan decides and lists for veto.
- [ ] Add the layer bound first (`timeout -k` around the per-layer `colcon test`, the pattern in `check_branch_updates.sh`), with a distinct "timed out after N s in layer X" message, exit 124 not counted as an ordinary failure, and remaining layers still run; it covers every hang and needs no new dependency.
- [ ] Add the per-test bound second, passed so a package's own `timeout` setting is kept, and make a missing `pytest-timeout` a `validate` finding plus a visible warning at test time, not a silent skip and not a hard failure.
- [ ] Decide with the owner before planning: whether the limits are project settings keys and their default values, and that `single_project` is left unbounded (its `test=` command is the owner's own).
- [ ] Run the layer bound's kill on the process group, and test that a child launched by a hung test does not survive.
- [ ] Correct the issue's `timeout -k` claim in the plan (the adapter has none today) and cite `check_branch_updates.sh` as the precedent.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 10:37 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: no action changes the issue's scope; the two questions the review sends to the owner are how the limits he asked for work, which the decision-rights table gives the host, listed for his veto)
**After**: issue-actions
**Decision**: proceed

The owner started this drive on 2026-12-02 ("yes" to "start issue 643 through the orchestrator"). The review's seven actions go to plan-task as directions.

### Decisions made (owner may veto)
- Both limits (per test, per layer) are settings a project can change, each with a default, as the issue's own text proposes ("a limit the project can set"). The plan names the default numbers and what each is based on, and errs long: a default that kills an honest run is worse than a slow failure. Undoing it: remove the keys and their lines in `docs/design.md`; fixed defaults stay.
- `single_project` is left unbounded: its `test=` command is the owner's own, and a limit he did not choose would kill it. The plan records this as a decision, with no code. Undoing it: a later issue adds a bound there.
- The plan cites `check_branch_updates.sh` as the precedent for `timeout -k`; the issue's sentence that the adapter already bounds its git calls is wrong (review, verified by the reviewer).

## Plan Authored
**Status**: complete
**When**: 2026-12-02 10:40 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-643/plan.md` at `bc38a8a6`

Layer bound first: `timeout -k` around each layer's `colcon test` (group kill, tested with a surviving child), a distinct "timed out after N s in layer X" report kept apart from failures, remaining layers still run. Then a per-test bound through a small pytest plugin that sets a default only when no limit is set, so a package's own limit is kept; a missing `pytest-timeout` is a warning at test time and a `validate` finding. Two settings keys, `test_timeout` (default 1200 s) and `test_layer_timeout` (default 14400 s), each a positive integer or `none`; `docs/design.md#registry-and-adapters` updated in the same change.

### Decisions made (owner may veto)
- Key names `test_timeout` and `test_layer_timeout`, value a positive integer or `none`. Undo: rename in `_project_registry.sh`, the adapter, design.md and tests (small, mechanical).
- Defaults 1200 s per test and 14400 s per layer, chosen long (ament_cmake's default CTest limit is 60 s, launch tests run 1 to 3 minutes; the observed layer's other packages took 13 s). Undo: change two constants and one design.md line.
- `single_project` left unbounded; both keys are in its `unused_settings`, so setting them there is refused. No code beyond that list. Undo: a later issue adds a bound and removes the entries.
- Per-test limit delivered by a ~15-line plugin file (`pytest_default_timeout.py`) enabled with `PYTEST_PLUGINS` and `PYTHONPATH` for the colcon call only, because pytest-timeout 2.3.1's precedence (read from the downloaded wheel: marker, then `--timeout`, then `PYTEST_TIMEOUT`, then ini) means every simple route overrides a package's own ini limit. Undo: delete the file and use `PYTEST_TIMEOUT=<N>`; a package's ini limit is then replaced by the default (markers still win).
- Missing `timeout` command: run unbounded with a visible warning (the `check_branch_updates.sh` precedent is silent). Undo: drop one line.
- Grace before SIGKILL 30 s, overridable by an environment variable (needed so tests are fast). Undo: constant.
- A timeout makes `adapter test` return 1 like a failure; only the message and the separate summary line differ. Undo: not applicable unless the exit-code contract changes (ADR-0011).
- An exit of 124 or 137 counts as a timeout only when elapsed time reached the limit. Undo: drop the elapsed check.
- Missing plugin makes `adapter validate` non-zero (a finding), unless `test_timeout=none`. Undo: change it to a warning line.
- pytest-timeout's own method left at its default (signal); the layer bound's group kill is the backstop for children.

### Could not verify
- The default numbers against a real honest run: no ROS install or registered project's test timings on this machine.
- That colcon passes `PYTEST_PLUGINS`/`PYTHONPATH` through to the `ament_python` pytest subprocess and to ament_cmake pytest runs: no colcon here; the test checks only what the adapter puts in the fake colcon's environment. The implementer should confirm on the ROS machine.
- That `timeout`'s group kill reaches a child under a real colcon event loop: tested only with a fake; children that call `setsid` escape the group.
- `config._env_timeout` is private to pytest-timeout 2.3.1; newer versions were not read (only 2.3.1 was fetched). If it changes, the per-test bound stops applying silently to `validate`; the layer bound still holds.
- The issue text's claim that the adapter uses `timeout -k` is wrong (corrected in the plan; precedent is `check_branch_updates.sh`).

---
**Authored-By**: `Claude Code Agent`
**Model**: `claude-sonnet-5-5`

## Plan Review
**Status**: complete
**When**: 2026-12-02 10:43 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #643 — adapter test can hang forever: no time limit on a Python test or on a layer's colcon test run
**Plan**: `.agent/work-plans/issue-643/plan.md` at `bc38a8a6`
**Branch**: `feature/issue-643`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | One PR; nine files, one component (ros2_colcon `adapter_test`/`adapter_validate`) plus the settings registry. |
| Issue alignment | Good | Every open question of the issue and every action of the Issue Review is answered (layer bound first, group kill tested, distinct report, package limit kept, missing plugin = warning + `validate` finding, `single_project` decision recorded, `timeout -k` claim corrected). Serves, as checked: "Workspace goal 'A safeguard has to earn its cost' and the project-adapter goal; design section `docs/design.md#registry-and-adapters`". The anchor exists (design.md line 426); "A safeguard has to earn its cost" is a bullet of README `### Quality of the work` (line 37), not a goal section, and there is no "project-adapter goal" section (finding 5). |
| File targeting | Good | `adapter_test` (adapter.sh 2065-2160), `_PROJECT_FILE_KEYS` (registry line 855, `ci_wait` check at 1053), dispatcher block (adapter 290-340), `single_project/unused_settings`, both test files exist as named. |
| Consequences | Good | Known-keys text, `validate_adapter.sh`, the one test asserting `Tests failed in layers: l1` (test_ros2_colcon.sh 1543), design.md settings paragraph (line ~490) and change log. |
| Principle alignment | Needs work | Test what breaks: the planned layer-bound test does not exercise an interrupt, and the bound as planned breaks Ctrl-C (finding 1). |
| ADR compliance | Good | 0011 (exit code unchanged), 0003 (no project named in mechanism text: checked, none in the plan's code/doc steps), 0009, 0017, 0004/0005 addressed. |
| ROS conventions | N/A | Workspace plan. |

### Findings

1. **[Principle alignment / correctness]** `timeout` puts itself and colcon in a new process group (shown here: `timeout` pgid != the caller's, colcon's children in timeout's group). A terminal Ctrl-C, or any caller that signals the adapter's process group, then no longer reaches colcon or the tests. Reproduced on this machine (uutils coreutils 0.10.0 `timeout`, Ubuntu 26.04): a driver script run under `setsid`, `kill -INT -<its pgid>` -> driver, hung "colcon" and its child all still alive; the run would go on until the layer limit (4 h by default) after the user's prompt came back. The adapter's own build comment (adapter.sh ~1996) relies on the opposite ("Ctrl-C and `timeout` signal the whole process group, the tool included"). Resolution: the plan must keep interrupt working, for example run the bounded colcon in the background and `wait` on it, with INT/TERM/HUP traps that send TERM to the `timeout` pid (verified: `timeout` forwards a TERM it receives to its whole group, child gone, exit 124; forwarding INT instead left a bash background child alive) and then stop the whole run (no further layers, reported as interrupted, not as "tests failed" or "timed out"), the existing build trap code at ~1985-2010 being the pattern. Add a test: signal the adapter's group during a hung fake colcon; the run ends promptly, the fake's child pid is gone, later layers do not run, exit non-zero.
2. **[Approach]** Step 3 says to put `timeout -k ...` "in front of" `_rc_colcon`; `_rc_colcon` and `_rc_nofd` are shell functions and `timeout` can only exec a program. Name the actual shape: `_rc_nofd timeout -k <grace> <limit> colcon test ...` (keeps the git-variable scrub and the fake `colcon` on PATH).
3. **[Tests]** The layer-bound test should cover both exits it maps: a fake whose parent obeys TERM (exit 124) and one whose parent ignores TERM (`trap '' TERM`, so the grace SIGKILL fires, exit 137). Verified here that in both cases a background child of the fake is gone afterwards, so the test can pin it; check the child with its pid file and `kill -0`, never `pgrep -f` (a pattern also matches the test's own command line). Say "`timeout` (GNU coreutils or uutils, which Ubuntu 26.04 ships)" rather than "GNU timeout".
4. **[Approach, per-test bound]** The private `config._env_timeout` is present and set the same way in pytest-timeout 2.2.0 and 2.4.0 too (read from the wheels; Ubuntu 26.04's package is 2.4.0, and the version the plan read, 2.3.1, is neither of the two distro versions in play). A route on public interfaces only: a `tryfirst` `pytest_configure` that, when `config.getoption("timeout")` is None, `PYTEST_TIMEOUT` is unset and `config.getini("timeout")` is empty, sets `os.environ["PYTEST_TIMEOUT"]`; pytest-timeout's own configure then reads it (documented precedence: option, then env, then ini). Same file, no private attribute; the stated cost is that the variable leaks into the tests' own subprocesses. Either is defensible; if the private attribute is kept, the test against a stub config should also run against the real module when present.
5. **[Issue alignment]** Serves line: name the goal section (`Quality of the work`, whose bullet is "A safeguard has to earn its cost") instead of a bullet and an unnamed "project-adapter goal".
6. **[Approach, visibility]** Delivery of the plugin: colcon-core's pytest step builds its env from the caller's (shell extension) and prepends to `PYTHONPATH` (`task/python/build.py` keeps `env.get('PYTHONPATH')`); it does not touch `PYTEST_PLUGINS`, and it overwrites `PYTEST_ADDOPTS` whenever it has args of its own (`task/python/test/pytest.py` ~139), which supports rejecting the `PYTEST_ADDOPTS` route. ament_cmake pytest tests inherit through CTest and `run_test.py`. The one way it does not arrive is a test whose `PYTHONPATH` is replaced (an `ament_add_pytest_test(... ENV PYTHONPATH=...)`): pytest then stops with an ImportError naming `pytest_default_timeout` and the package's tests fail as errors. The plan should say so in the docs (build_and_test.md) as the visible failure and its remedy (`test_timeout=none`), since "confirm on the ROS machine" cannot be done from a workspace session.
7. **[Consistency]** `test_timeout` reaches pytest only (ament_python and ament_cmake_pytest); gtest and other CTest tests keep CTest's own limit. The key's description in the registry header, design.md and build_and_test.md should say "one pytest test", or the name will be read as covering every test.

### Summary

The plan is thorough and its precedence and process-group claims hold on this machine's `timeout`, but the layer bound as written takes colcon out of the caller's process group, so Ctrl-C (and a caller's group kill) would no longer stop a test run: that needs a planned fix and a test before implementation. The rest are clarifications.

### Recommended Actions

- [ ] Plan how an interrupt (INT/TERM/HUP to the adapter or its group) still stops the bounded colcon and the whole run, with a test (finding 1).
- [ ] Write the bound as `_rc_nofd timeout -k ... colcon test ...` (finding 2).
- [ ] Cover the 124 and 137 paths in the layer-bound test, child checked by pid (finding 3).
- [ ] Choose the private attribute or the public `PYTEST_TIMEOUT`-in-configure route and record why (finding 4).
- [ ] Fix the Serves line (finding 5).
- [ ] Document the plugin's visible failure when `PYTHONPATH` is replaced (finding 6) and that `test_timeout` is a pytest limit (finding 7).

## Checkpoint
**Status**: complete
**When**: 2026-12-02 10:45 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: the plan review at 242b1f09 is needs-work with one must-change that alters the approach, so the plan is revised before any implementation)
**After**: plan
**Decision**: revise

The must-change: `timeout` puts colcon in a new process group, so Ctrl-C on `adapter test` would no longer stop the run (reproduced by the reviewer with this machine's `timeout`). The revised plan runs the bounded colcon in the background and waits on it, with traps on INT, TERM and HUP that send TERM to the `timeout` pid, stop the whole run and report it as interrupted, with a test. All the review's suggestions are taken as directions.

### Decisions made (owner may veto)
- The per-test default is set through pytest-timeout's public interface (a `tryfirst` `pytest_configure` that sets `PYTEST_TIMEOUT` only when the option, the variable and the ini `timeout` are all unset), not the private `_env_timeout` attribute. Its cost: the variable also reaches subprocesses the tests start. Undoing it: switch the one file back to the private attribute.
- The per-test key is named `pytest_timeout`, not `test_timeout`: it reaches pytest only, and gtest and other CTest tests keep CTest's own limit. `test_layer_timeout` keeps its name. Undoing it: a rename in one pull request.
- Defaults stay 1200 s per pytest test and 14400 s per layer; a missing `pytest-timeout` stays a `validate` finding (non-zero) and a warning at test time. Undoing it: two numbers, or one line in validate.

## Plan Authored
**Status**: complete
**When**: 2026-12-02 10:58 -05:00
**By**: Claude Code Agent (claude-sonnet-5-5)
**Plan**: `.agent/work-plans/issue-643/plan.md` at `f2b0bbc2` (revision of `bc38a8a6`, answering the plan review at `242b1f09`)

Revised in place. Interrupt: the bounded colcon runs in the background (`_rc_nofd bash -c 'echo $$ >pidfile; exec "$@"' _ pidfile timeout -k ... colcon test ...`, so the pid is `timeout`'s own) and the adapter waits on it, with INT/TERM/HUP traps that send TERM, wait for the grace kill, stop the whole run and report "interrupted" (a flag decides, since `timeout` also exits 124 after a TERM). The build trap's comment about process groups is true for the build and is left as is; the plan says the test verb differs because `timeout` leaves the group. New tests: 124 and 137 paths, and INT/TERM/HUP to the adapter's group during a hang, checked by pid file and `kill -0`. Also: the real call shape, "GNU coreutils or uutils", the per-test default through a `tryfirst` `pytest_configure` setting `PYTEST_TIMEOUT` (public interface), key `pytest_timeout` ("one pytest test"), the documented `PYTHONPATH`-replaced failure and remedy, the corrected Serves line, and no ROS-machine step.

### Decisions made (owner may veto)
- Per-test default through pytest-timeout's public interface (`tryfirst` `pytest_configure` setting `PYTEST_TIMEOUT` only when option, variable and ini are all unset). Cost: the variable reaches subprocesses the tests start. Undo: switch the one file to the private attribute.
- Keys `pytest_timeout` (pytest tests only) and `test_layer_timeout`; each a positive integer or `none`. Undo: a rename in one pull request.
- Defaults 1200 s per pytest test and 14400 s per layer; missing `pytest-timeout` is a `validate` finding (non-zero) and a test-time warning. Undo: two numbers, or one line.
- An interrupt sends TERM (not INT) to `timeout`, stops all remaining layers, exits 128 plus the signal number, and is reported as interrupted. The pid of `timeout` is passed through a pid file written by an `exec` wrapper. Undo: implementation detail.
- The build's trap code and its process-group comment are left unchanged. Undo: not needed.
- Unchanged from the first plan: `single_project` unbounded; missing `timeout` runs unbounded with a warning; 30 s grace overridable by environment variable; a timeout exits 1 like a failure; 124/137 counts as a timeout only when elapsed time reached the limit; pytest-timeout's method left at default.

### Could not verify
- The default numbers against a real honest run: no ROS install or project test timings here.
- A real colcon run: that colcon passes the plugin env through to every pytest subprocess is established only by reading colcon-core's source (plan review: `task/python/build.py` keeps `PYTHONPATH`, `PYTEST_PLUGINS` untouched, `PYTEST_ADDOPTS` overwritten when colcon has its own args; ament_cmake via CTest and `run_test.py`). Tests check what the adapter puts in the fake colcon's environment.
- That `timeout`'s group kill and the TERM handling reach children under a real colcon event loop: tested with fakes only; children that call `setsid` escape the group.
- pytest-timeout versions other than 2.2.0, 2.3.1 and 2.4.0 (a later change to `PYTEST_TIMEOUT` handling would be caught only by the optional real-pytest test case).
- Whether the pid-file wrapper is the neatest way to get `timeout`'s pid: the implementer may pick another way if the interrupt test passes.

---
**Authored-By**: `Claude Code Agent`
**Model**: `claude-sonnet-5-5`

## Plan Review
**Status**: complete
**When**: 2026-12-02 10:52 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: needs-work

**Issue**: #643 — adapter test can hang forever: no time limit on a Python test or on a layer's colcon test run
**Plan**: `.agent/work-plans/issue-643/plan.md` at `f2b0bbc2`
**Branch**: `feature/issue-643`

### Evaluation

| Dimension | Verdict | Notes |
|---|---|---|
| Scope | Good | Still one PR, same nine files. |
| Issue alignment | Good | All seven items of the review at `242b1f09` taken (3a + interrupt test; real call shape; 124/137 tests by pid and `kill -0`, "GNU coreutils or uutils"; public `PYTEST_TIMEOUT` route; Serves line; `PYTHONPATH`-replaced failure documented; "one pytest test"). Nothing changed that was not asked for. Serves, as checked: "README goal section "Quality of the work" (its bullet "A safeguard has to earn its cost"); design section `docs/design.md#registry-and-adapters`" — README line 33 and design.md line 426 exist. |
| File targeting | Good | Unchanged and correct. |
| Consequences | Good | Unchanged. |
| Principle alignment | Needs work | Test what breaks / verify before claiming: the grace SIGKILL and the trap's "wait for timeout" do not do on this machine what step 3/3a say (findings 1, 2); the plugin crashes pytest when pytest-timeout is not loaded (finding 3). |
| ADR compliance | Good | 0011, 0003, 0009, 0017, 0004/0005 as before; the host's decisions (key names, defaults, validate finding, public route) applied consistently. |
| ROS conventions | N/A | Workspace plan. |

### Findings

Tried in a scratch model of the planned test verb (bash 5.3.9, uutils `timeout` 0.10.0 at /usr/bin/timeout, GNU `gnutimeout` 9.7 for comparison; adapter under `setsid`, the plan's `_rc_nofd bash -c 'echo $$ >"$1"; shift; exec "$@"' _ pidfile timeout -k ...` wrapper, fake colcon with a background child, signal sent to the adapter's group):

1. **[Step 3, 3a, 8 — must change]** uutils `timeout` sends the grace SIGKILL to its child only, not to the group; GNU sends it to the group. `timeout -k 1 1 bash -c 'trap "" TERM; sleep 1000 & ...; hang'`: uutils exit 137, the `sleep` child still alive; `gnutimeout` exit 137, child gone. A child spawned after the `trap '' TERM` dies at the first TERM either way, so the planned 137 test passes only if its fake spawns the child before ignoring TERM, and then pins nothing. Step 3's "then SIGKILLs it after the grace" is false for Ubuntu 26.04's default `timeout`. Resolution: after the bounded run ends with 124/137, or after an interrupt, the adapter itself sends `kill -KILL -- -<timeout pid>` (timeout is its group's leader, so the pid is the pgid; ignore failure); the 137 test's fake sets `trap '' TERM` before spawning its child so the child inherits it.
2. **[Step 3a — must change]** "It then `wait`s for `timeout`" does not hold when TERM or HUP reaches the adapter's group: the backgrounded subshell (`$!`, not `timeout`; `timeout` is a grandchild) is in the adapter's group, dies of the signal at once, and `wait` returns 143/129 while `timeout` runs on. Observed with a TERM-ignoring fake: the adapter exited at once with `timeout`, colcon and the child all alive; even with an obedient fake, on HUP `timeout` was still alive when the trap's `wait` returned. INT works as planned (the background subshell has INT ignored): wait returned 124 after the 3 s grace. Resolution: the trap waits on `timeout`'s pid itself (poll `kill -0` bounded by grace plus a margin), then the group kill of finding 1; the TERM/HUP tests use a TERM-ignoring fake so they would catch this.
3. **[Step 5 — must change]** The plugin's `config.getini("timeout")` raises `ValueError: unknown configuration value: 'timeout'` (pytest INTERNALERROR, every test of the package errors) whenever pytest-timeout is not loaded in that pytest — another python than the one step 6 probes, or a package with `-p no:timeout`. Observed with pytest 9.0.2, both cases. Resolution: the plugin does nothing unless `config.pluginmanager.hasplugin("timeout")`, and use `config.getoption("timeout", None)`; add that case to the stub-config tests.
4. **[Step 8 — suggestion]** A test that starts the adapter with `&` from a non-interactive bash starts it with INT ignored, and bash cannot trap a signal ignored on entry: my first INT run ran on to the full limit (`wait` 124 after 98 s). Start it with `env --default-signal=INT setsid ...` (both uutils and GNU `env` have it here) or from Python, and say so in the test.
5. **[Step 3a — suggestion]** Pid-file race: with INT sent immediately after the background start, 2 of 5 runs had the background subshell die before writing the pid file and the trap waited its full bound (5 s here) for a file that never came. Stop the wait also when `$!` is gone; read with `[ -s ]` (the file can exist empty); remove the file before each layer starts, not only in the trap, so a stale pid from an earlier layer is never signalled.
6. **[Step 3a — suggestion]** A background command of a non-interactive bash gets stdin from /dev/null; colcon's stdin changes from the caller's. Likely harmless for tests; state it, or keep stdin with an explicit `0<&0`.
7. **[Step 5 — confirmed]** The public route works: pytest-timeout 2.4.0 (wheel read in the scratchpad, not installed) reads `PYTEST_TIMEOUT` only in its plain `pytest_configure` via `get_env_settings` (option, then the variable, then ini), so a `tryfirst` configure that sets it runs first. Real run, pytest 9.0.2 with the extracted 2.4.0 on `PYTHONPATH` and the plan's plugin via `PYTEST_PLUGINS`: no limit, failed at the default (2 s); ini `timeout = 4`, failed at 4 s.

### Summary

The revision answers every item of the first review, and the `PYTEST_TIMEOUT` route works with pytest-timeout 2.4.0. The interrupt mechanism ends the run for INT, but on Ubuntu 26.04's uutils `timeout` the grace SIGKILL misses grandchildren, and on TERM/HUP to the group the adapter returns before `timeout` is done. Three small changes before implementation.

### Recommended Actions

- [ ] Kill `timeout`'s process group from the adapter after a timeout or interrupt; make the 137 fake's child inherit `trap '' TERM` (finding 1).
- [ ] In the trap, wait on `timeout`'s pid, not only `$!`; use a TERM-ignoring fake in the TERM/HUP tests (finding 2).
- [ ] Guard the plugin with `hasplugin("timeout")` and test it (finding 3).
- [ ] Optional: launch the interrupt test with INT at its default; harden the pid-file wait; note stdin (findings 4-6).

## Checkpoint
**Status**: complete
**When**: 2026-12-02 10:53 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (orchestrator for the workspace: the second plan review at 95473c63 is needs-work, every must-change with a fix the reviewer ran; both reviews show the signal handling is settled only by running it, which the implementation's tests do, so a third plan round would add reading and no evidence)
**After**: plan
**Decision**: proceed

The review's three must-change items and three suggestions go into the implement handoff as binding directions. The implementer brings `plan.md` in line with them in its first commit, so the plan the code review compares against is the plan that was built.

### Decisions made (owner may veto)
- The layer bound is one small Python helper, not `timeout` plus shell traps and a pid file. It starts the command in a session of its own, ends the whole process group with TERM and then KILL after the grace period when the limit passes, does the same when it receives INT, TERM or HUP, keeps the caller's stdin, and exits 124 for a timeout and 128 plus the signal number for an interrupt. Reason: the reviewer found this machine's `timeout` (uutils) kills only its direct child after the grace period where GNU's kills the group, that the subshell between the adapter and `timeout` makes `wait` return early, and a race on the pid file; a helper that owns the process group has none of the three and behaves the same on every machine. No reviewer has read this form: the code review is its first outside read. Undoing it: replace the helper with the shell form and the reviewer's three fixes.
- The pytest plugin checks that pytest-timeout is loaded in that pytest before it reads its settings, and does nothing when it is not (review must-change 3). Undoing it: none needed.
- Proceeding on a needs-work verdict with directions, instead of a third plan round. Undoing it: stop the implement pass and answer revise.

## Implementation
**Status**: complete
**When**: 2026-12-02 11:18 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Branch**: feature/issue-643 at `a3c97a5f`

- Plan brought in line with the host's directions (`538d97b4`): the layer bound is a Python helper, not `timeout(1)`.
- `.agent/project_types/ros2_colcon/run_bounded.py` (new): starts the command in its own session; past the limit, or on INT/TERM/HUP, TERM to the group, the grace, KILL; exit 124, or 128 plus the signal; a second signal KILLs at once; a normal exit also ends what the command left in its group (decision, pinned by a test); `none` = no limit. Standard library, run as `python3 -I`; no `timeout(1)`.
- `adapter_test`: each layer's colcon runs under the helper from a subshell that `exec`s it (the helper's parent and process group are the adapter's, pinned by a test); INT/TERM/HUP trapped while it runs; an interrupt stops the run (`ERROR: interrupted (SIG<X>) in layer <L>; remaining layers not run`, signal re-sent as the build does); exit 124 alone = timeout (`ERROR: timed out after N s in layer X`, separate `Tests timed out in layers:` list, next layers run, exit 1).
- `pytest_plugin/pytest_default_timeout.py` (new): `tryfirst` configure sets `PYTEST_TIMEOUT` only when pytest-timeout is loaded (`hasplugin`) and no option, variable or ini value is set.
- Keys `pytest_timeout` (1200) and `test_layer_timeout` (14400), positive integer or `none`: registry, dispatcher, `project_setting.sh`, `projects.local.example`, `single_project/unused_settings`; missing pytest-timeout is a `validate` finding (both routes) and a test-time warning, neither under `none`.
- Docs: `docs/design.md#registry-and-adapters` and change-log row, `build_and_test.md` (incl. the `PYTHONPATH`-replaced failure, whose ImportError text I reproduced with pytest 9.0.2), `script_reference.md` row of `project_setting.sh`.
- Consequence: four suites (`test_ros2_colcon.sh`, `test_project_registry.sh`, `test_register_project.sh`, `test_register_session_root.sh`) failed on this machine (no pytest-timeout) through the new finding; each now puts a stub `pytest_timeout` module on `PYTHONPATH`. Registering a `ros2_colcon` project on a machine without `python3-pytest-timeout` now fails its gate unless `--set pytest_timeout=none` (settings are written before the gate: read in `register_project.sh`, not tested).

Suites run singly: test_ros2_colcon_test_limits.sh `122 passed, 0 failed, 1 skipped` (the real pytest-timeout case; with pytest-timeout 2.4.0 extracted, not installed, on `PYTHONPATH`: `125 passed, 0 failed, 0 skipped`); test_project_file.sh `773 passed, 0 failed`; test_ros2_colcon.sh `1689 passed, 0 failed, 0 skipped`; test_project_registry.sh `423 passed, 0 failed`; test_register_project.sh `426 passed, 0 failed`; test_register_session_root.sh `100 passed, 0 failed`; test_skill_paths.sh `289 passed, 0 failed`; and, all exit 0, the other suites that name a changed script: test_adapter, test_capture, test_ci_wait_setting, test_design_anchors, test_discover_governance, test_dispatch_phase, test_fresh_clone_no_project, test_gh_create_issue, test_gh_create_pr, test_merge_pr, test_merge_pr_gate, test_merge_pr_skill, test_package_issue_loop, test_pr_status, test_precommit_hook_path, test_project_documents, test_project_integration_audit, test_session_start_layer, test_sitrep_checks, test_sitrep_root, test_user_tier_guard, test_validate_workspace_stale, test_worktree_create, test_worktree_enter_stderr, test_worktree_main_root, test_worktree_remove. The full pre-commit pass is left to the host.

Not verified: a real colcon run (no ROS here); whether colcon itself can exit 124 (it would be reported as a timeout); the default numbers against real test timings.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 11:26 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**Branch**: feature/issue-643 at `b4f680d2`
**Base**: main
**Depth**: Deep (reason: new process-control mechanism with signal handling, enforcement-adjacent registry/validate change, 19 files +1678)
**Must-fix**: 4 | **Suggestions**: 6
**Round**: 1 | **Ship**: continue — round 1: 4 must-fix; first round always re-reviews after fixes

### Findings
- [x] (must-fix) Host decision: a missing pytest-timeout must not fail `validate` or registration. Today `_rc_pytest_timeout_finding` prints ❌ and returns 1, counted as an issue at both call sites, and `registration_verify.sh:159` runs that validate, so registering a ros2_colcon project fails and rolls back. Make it a WARNING (not counted) naming python3-pytest-timeout and that the layer limit still applies; check it with the same python3 test uses (validate does not source the underlay; Gemini 5, Codex 6); update `test_validate_finding` (exit 0, warning text, no "Validation failed"); remove the stubs from the four suites; rewrite the docs that say it is a finding and that registration fails — `adapter.sh:1585`, `adapter.sh:1705-1711`, `adapter.sh:2337-2339`, `adapter.sh:2380`, `test_ros2_colcon_test_limits.sh:446-462`, `test_project_registry.sh:70-75`, `test_register_project.sh:40-45`, `test_register_session_root.sh:45-50`, `test_ros2_colcon.sh:77-82`, `build_and_test.md:66-71`, `docs/design.md:487-488` (and its change-log row), plan's Files-to-Change last row
- [x] (must-fix) TERM or HUP sent to the adapter's pid alone (not its group) is deferred until the layer ends: bash holds the trap while the foreground helper runs, and the helper never gets the signal. Reproduced: TERM to the adapter with test_layer_timeout=20 took 20 s; with the default it is 4 h, with `none` forever (Gemini 6, Codex 4). Run the helper as a background child (`trap - INT` inside the subshell re-enables INT, verified) and `wait` in a loop; forward from the trap with a signal the helper does not count as a "second signal" (e.g. USR1 = end the group as interrupted), since a Ctrl-C reaches both and a plain re-send would skip the grace; add a test — `adapter.sh:2232-2252`
- [x] (must-fix) The adapter reads the helper's status as if the helper alone produced it: a colcon that exits 130 by itself (no signal sent anywhere) makes the adapter report SIGINT, skip later layers and `kill -s INT $$` itself (reproduced: rc 130, l2 not run); a colcon that exits 124 is reported "timed out after 14400 s" at once (reproduced). Only a signal the adapter recorded (or the helper reports it received) is an interrupt; only the helper's own deadline is a timeout — give the helper an unambiguous channel (e.g. a status line on a dedicated fd, or check elapsed time >= limit) and test both cases (Codex 5) — `adapter.sh:2256-2266`, `run_bounded.py:165-181`
- [x] (must-fix) `test_script_tests_hook_scope.sh` fails: the new suite derives the real repo root but has no `ROOT_READERS` entry (verified by running it; Codex 1) — `test_ros2_colcon_test_limits.sh:22`, `test_script_tests_hook_scope.sh` ROOT_READERS
- [x] (suggestion) colcon's stdin is the `< <(_rc_layers)` pipe of the layer loop, so a test that reads stdin eats the remaining layer names (pre-existing, kept by the helper); give the helper `</dev/null` (Gemini 1) — `adapter.sh:2249`
- [x] (suggestion) Any exception after `Popen` (e.g. OverflowError from a huge limit or grace in `time.monotonic() + limit`) exits the helper with colcon's detached group still running; compute the deadline before Popen and wrap the loop in try/finally that ends the group (Codex 3) — `run_bounded.py:157-160`
- [x] (suggestion) A signal that arrives during `end_group` on the timeout or normal-exit path KILLs at once but the helper returns 124 or the command's status, not 128+n (Gemini 3) — `run_bounded.py:170,180`
- [x] (suggestion) The injected `PYTEST_TIMEOUT` reaches nested pytest runs, where pytest-timeout ranks it above that suite's own ini `timeout`; setting `config.option.timeout` in the tryfirst hook instead keeps it out of the environment (the nested run loads the plugin itself) (Codex 2) — `pytest_default_timeout.py:41`
- [x] (suggestion) With pytest-timeout missing and test_layer_timeout=none the warning says "each layer is still bounded by test_layer_timeout=none" (Gemini 7) — `adapter.sh:2206`
- [x] (suggestion) Ctrl-Z now stops only the helper: colcon is in another session and keeps running and printing; forward TSTP/CONT to the group or document it — `run_bounded.py:104-107`

## Implementation
**Status**: complete
**When**: 2026-12-02 11:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)

**Branch**: feature/issue-643 at `04b5b517`
**Addressed**: Local Review (Pre-Push) at `b4f680d2` (2026-12-02 11:26 -05:00)
**Commits**: b9cf91af, 2e88dda0, 04b5b517

### Actions
- [x] (must-fix) Missing pytest-timeout is a warning in `validate` (both routes, checked with the underlay sourced in a subshell, else python3 on PATH) and at test time, never counted; names python3-pytest-timeout and whether the layer limit still applies; the four suites' stubs removed; `test_validate_warning` rewritten; build_and_test.md, design.md (and change-log row), plan.md updated — `adapter.sh` `_rc_pytest_timeout_check`/`_rc_pytest_timeout_warning`. Removing the stubs made one exact-output assertion in `test_ros2_colcon.sh` (`test_tool_validate`) machine-dependent; it now drops the warning line before comparing
- [x] (must-fix) Signal to the adapter's pid alone: the helper runs as a background child (`trap - INT` in the subshell) and the adapter loops on `wait`; `_rc_test_on_signal` records the first signal and sends USR1 (graceful, never shortens the grace) the first time, USR2 (KILL now) after; a second INT/TERM/HUP to the helper also KILLs at once. Tests: TERM and HUP to the adapter's pid with limit 60 and `none` (under 5 s), one INT to the group keeps the 3 s grace, two INTs to the group and two TERMs to the adapter KILL at once — `adapter.sh` layer loop, `run_bounded.py`
- [x] (must-fix) Helper verdict channel: `--status-file` (`exit <n>`, `timeout`, `signal <NAME>`, `stopped`, `notrun`); the adapter decides from it and its own recorded signal only. Tests: a fake colcon exiting 124, 129, 130, 143 by itself is an ordinary failure, l2 runs, exit 1 (no self-signal); helper status-file cases — `adapter.sh`, `run_bounded.py`
- [x] (must-fix) `ROOT_READERS` entry for the new suite; `test_script_tests_hook_scope.sh` passes — `test_script_tests_hook_scope.sh`
- [x] (suggestion) The layer's colcon gets `</dev/null`; test with a fake that reads stdin to the end and two layers — `adapter.sh`
- [x] (suggestion) Deadline computed before `Popen`; a limit or grace too large for a float deadline is refused (125) before anything runs; `try/finally` KILLs and reaps the group on any exit path — `run_bounded.py`
- [x] (suggestion) A stop signal during the grace after a timeout or a normal exit makes the result the interrupt (128+n, `signal <NAME>`); tests for both paths — `run_bounded.py` `verdict`
- [x] (suggestion) Plugin sets `config.option.timeout` instead of `PYTEST_TIMEOUT` (pytest-timeout 2.2.0, 2.3.1, 2.4.0 all read `config.getvalue("timeout")` first, read in the wheels' source); real-plugin cases run with 2.2.0 and 2.4.0 in scratch venvs, including a new nested-pytest case (fails with the old plugin, passes with the new); docs' statement about the variable's reach replaced — `pytest_default_timeout.py`
- [x] (suggestion) Warning text with `test_layer_timeout=none` says each layer has no time limit either; tested — `adapter.sh`
- [x] (suggestion) Ctrl-Z: chose to forward. The helper on TSTP sends STOP to colcon's group (TSTP would be discarded: the group is orphaned in its own session) and stops itself; on continue it sends CONT; the stopped time is added to the deadline. Tests at helper and verb level — `run_bounded.py`

### Suites run (each singly)
- `test_ros2_colcon_test_limits.sh`: `=== Results: 227 passed, 0 failed, 1 skipped ===` (plain, twice; the skip is the real-pytest-timeout case), `231 passed, 0 failed, 0 skipped` with pytest-timeout 2.2.0 and with 2.4.0 on PATH, and `227 passed, 0 failed, 1 skipped` under load (20 busy loops on 20 CPUs). A first run under load failed one case (a test reused a directory whose pid file already existed, so the signal could precede the helper's handlers); fixed in the test, then passed. No process left behind (checked with ps after each run).
- `test_script_tests_hook_scope.sh`: `406 passed, 0 failed`
- `test_skill_paths.sh`: `289 passed, 0 failed`
- `test_project_registry.sh`: `=== Results: 423 passed, 0 failed ===`
- `test_register_project.sh`: `426 passed, 0 failed`
- `test_register_session_root.sh`: `100 passed, 0 failed`
- `test_ros2_colcon.sh`: `=== Results: 1689 passed, 0 failed, 0 skipped ===` (after the fix above; its first run failed that one assertion)
- `adapter.sh`, `run_bounded.py` and the plugin are outside `.agent/scripts/`; no other suite names them. The full pre-commit pass is left to the host.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 12:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac4c3c9d29ac54ba9, resume 1 of 3)
**Verdict**: changes-requested

**Branch**: feature/issue-643 at `25cde3b6`
**Base**: main
**Depth**: Deep (reason: whole-branch diff, round 2 fix pass; new signal/status-file/TSTP mechanism)
**Must-fix**: 1 | **Suggestions**: 6
**Round**: 2 | **Ship**: recommended — round 2: 1 mechanical must-fix (prev 4), not rising — fix and ship rather than another full round

Round 1's ten boxes: all fixed as claimed and tested (validate warning, stubs gone from the four suites, adapter-pid signals, status-file verdict, ROOT_READERS, stdin /dev/null, try/finally plus huge-limit refusal, interrupt wins during the grace, nested pytest through config.option, the none warning, Ctrl-Z). Docs (build_and_test.md, design.md, plan) match the code.

### Findings
- [x] (must-fix) A stopped helper cannot be stopped: the adapter's handler sends USR1/USR2 but no CONT, so with the helper stopped by TSTP while the adapter runs (adapter group orphaned, or TSTP ignored), an INT/TERM leaves the adapter waiting on it forever — reproduced (TSTP then INT to the group, no CONT: hung). Send `kill -s CONT` to the helper after each USR1/USR2 and add the no-CONT case to `test_verb_ctrl_z` — `adapter.sh:1746`, `adapter.sh:1748`, `adapter.sh:2303`
- [x] (suggestion) The status file's staging sibling `<file>.tmp` is predictable (the path is in the helper's argv) in shared /tmp, and an unwritable path ends in a traceback (rc 1, reproduced); the adapter reads only after the helper exits, so write the mktemp file in place (or use a private `mktemp -d`) and catch OSError with a one-line message (Gemini 2, Codex 1; the FIFO hang needs fs.protected_fifos=0, which is 1 here) — `run_bounded.py:281-287`, `adapter.sh:2272`
- [x] (suggestion) Settings accept limits the runtime cannot use: a 400-digit value passes `set`, then the helper refuses it (125, every layer "failed") and the plugin turns it into inf; a >4300-digit value raises ValueError (int_max_str_digits) past the OverflowError guard. Cap the value in the validator and catch ValueError, ASCII digits only, in `seconds()` (Gemini 3/6, Codex 3) — `_project_registry.sh:1074-1078`, `run_bounded.py:84-110`
- [x] (suggestion) `proc.poll()` reaps the leader before the last group signal, so the pgid is no longer reserved; detecting the exit with `os.waitid(P_PID, pid, WEXITED|WNOWAIT)` and reaping only after the last killpg keeps it reserved (Codex 2, Gemini 7) — `run_bounded.py:212,253,274`
- [x] (suggestion) `select.select` raises ValueError for a wakeup fd >= 1024 (many inherited fds); use `selectors`/`poll` (Codex 4) — `run_bounded.py:184`
- [x] (suggestion) The suite's EXIT `kill_strays` sends KILL to every recorded pid, including leaders of runs reaped long before (pid reuse); skip `leader.pid` as `check_no_strays` does (Codex 5) — `test_ros2_colcon_test_limits.sh:74-80`
- [x] (suggestion) The tool-route warning (`_rc_tool_validate`, once per distro) has no test, and `test_ros2_colcon.sh` filters the warning line rather than pinning it; set `pytest_timeout=none` for that exact-output case or assert the line count, and add a tool-route case (Gemini 8) — `test_ros2_colcon.sh:3903`, `adapter.sh:1587`

## Implementation
**Status**: complete
**When**: 2026-12-02 12:23 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a75eb437db53fdb55, resume 1 of 3)

**Branch**: feature/issue-643 at `4e2fabae`
**Addressed**: Local Review (Pre-Push) at `25cde3b6` (2026-12-02 12:05 -05:00)
**Commits**: f6265c8d, ce2bba6e, 4e2fabae

### Actions
- [x] (must-fix) A stopped helper can now be stopped: `_rc_test_on_signal` and the start-up catch-up send `kill -s CONT` to the helper after each USR1/USR2. `test_verb_ctrl_z` gains the no-CONT case (TSTP, then INT to the group, no CONT; bounded_wait 10): exit 130, colcon and child gone. That case fails (hangs until the bound) with the previous adapter — `adapter.sh` `_rc_test_on_signal`, layer loop
- [x] (suggestion) Status file written in place (the adapter's mktemp file, read only after the helper exits), no `.tmp` sibling; an OSError gives one line, `run_bounded.py: cannot write the status file <path>: <reason>`, and the exit status is unchanged. The adapter's comment says it then reports the layer by status alone (0 passed, otherwise failed) unless it recorded a signal itself. Test `test_helper_status_file_unwritable` — `run_bounded.py` `write_status`, `adapter.sh` verdict comment
- [x] (suggestion) Cap: the validator refuses values above 31536000 (365 days), with a message naming the cap. Why: far beyond any test run; without a cap a value of hundreds of digits passed `set`, then the helper refused it and the plugin read it as `inf` (checked: `float("1"+"0"*400)` is inf). Helper: ASCII digits only (`str.isdigit` accepts U+0663, checked) and `ValueError` caught (a 5000-digit int raises it, checked). Tests in `test_project_file.sh` (the cap accepted, 31536001, 99999999999 and 400 digits refused) and `test_helper_digits`. Docs: build_and_test.md, design.md, script_reference.md, `_project_registry.sh` header, `project_setting.sh` comment, plan — `_project_registry.sh`, `run_bounded.py` `seconds`/`ascii_digits`
- [x] (suggestion) Group-id reuse: the command's exit is detected with `os.waitid(P_PID, pid, WEXITED|WNOHANG|WNOWAIT)`, and the command is reaped only after the last signal to its group, on every path: the stop path, the normal-exit path and the timeout path all go through `end_group`, which reaps after the KILL or once the group is empty; the clean-exit path with nothing left reaps directly; and the `finally` sends KILL only while the command is unreaped. Members other than the unreaped leader are read from `/proc/<pid>/stat` (pgrp field), since the zombie leader alone keeps `killpg(pgid, 0)` succeeding. Where /proc cannot be read, the old route is used (reap, then killpg), and a comment states its window. Test `test_helper_leader_kept_until_last_signal`: during the grace the command is a zombie (state Z), and a clean exit with a 30 s grace returns in under 3 s — `run_bounded.py` `leader_exited`, `others_in_group`, `only_leader_left`, `end_group`
- [x] (suggestion) `select.poll` instead of `select.select` (checked: select raises "filedescriptor out of range" for fd 1500, poll does not). Test `test_helper_high_descriptor`: fds 3 to 1030 inherited, the helper still times out normally — `run_bounded.py` `sleep`
- [x] (suggestion) `kill_strays` skips `leader.pid`, as `check_no_strays` does — `test_ros2_colcon_test_limits.sh`
- [x] (suggestion) `test_tool_validate` sets `pytest_timeout=none`, so its exact-output check compares the output unfiltered again; new `test_tool_validate_pytest_timeout`: on the tool route the warning appears once for the one distro with exit 0 and the success line; no warning when present or with `none` — `test_ros2_colcon.sh`

### Suites run (each singly unless noted)
- `test_ros2_colcon_test_limits.sh`: `=== Results: 252 passed, 0 failed, 1 skipped ===` four times (once before the commits, twice after, once under load with 20 busy loops on 20 CPUs). The skip is the real-pytest-timeout case, which is not installed here. With the previous commit's helper and adapter: 18 failed (every new case). No leftover processes (ps after each run).
- Every suite naming `_project_registry.sh` (27, run one at a time). Each reported 0 failed. Among them: `test_project_file.sh` `=== Results: 793 passed, 0 failed ===`, `test_ros2_colcon.sh` `=== Results: 1698 passed, 0 failed, 0 skipped ===`, `test_project_registry.sh` `=== Results: 423 passed, 0 failed ===`, `test_adapter.sh` `=== Results: 267 passed, 0 failed ===`, `test_merge_pr_gate.sh` 250 passed, 0 failed. This batch ran before black reformatted `run_bounded.py` (layout only); the four limits runs listed above include the final file.
- Suites naming `project_setting.sh` not covered above: `test_skill_paths.sh` 289 passed, 0 failed; `test_project_integration_audit.sh` 286 passed, 0 failed; `test_register_project.sh` 426 passed, 0 failed.
- Deviation: I ran `pre-commit run --files` without `SKIP=validate-script-tests` once, which ran the full suite pass (63 suites, 5 jobs) alongside my own runs. 62 passed. `test_review_viewer.sh` failed in `test_unsearchable_notes_folder_exits_1_one_line`: it exits 2 because it cannot connect to display `:0`. That suite and script are untouched by this branch. The host's full pass still stands.

## Local Review (Pre-Push)
**Status**: complete
**When**: 2026-12-02 12:34 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac4c3c9d29ac54ba9, resume 2 of 3)
**Verdict**: approved

**Branch**: feature/issue-643 at `1b8e10ec`
**Base**: main
**Depth**: Deep (reason: round 3 convergence check per handoff)
**Must-fix**: 0 | **Suggestions**: 0
**Round**: 3 | **Ship**: recommended — no must-fix findings
**Cross-model**: skipped (round-3 convergence check, per handoff)

Round 2's must-fix and six suggestions are fixed as claimed: CONT follows every USR1/USR2 (adapter.sh:1752, 2306-2309) and the no-CONT Ctrl-Z case passes; status file written in place, unwritable path one line; settings capped at 31536000 with tests; leader kept unreaped via waitid(WNOWAIT) until the last group signal, /proc membership with the killpg fallback; select.poll; kill_strays skips leader.pid; tool-route warning tested and the validate output exact again. Every exit path of the new helper logic reaps the leader after its last group signal and is bounded by the grace (read line by line; probed with /proc and with the no-/proc fallback: normal exit with a TERM-ignoring leftover, timeout, clean exit — correct status, nothing left, no zombie, no busy loop).

### Findings
- [ ] No issues found. LGTM.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 12:45 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: publish
**Decision**: publish

"Publish (Recommended)"

Asked at the publish checkpoint after the round 3 pre-push review approved the branch at 954f5408 with no findings. The host's full pre-commit pass over the branch failed in one suite that the branch does not touch, so the host asked instead of sending it to a fix pass (the rule would have put a review-viewer fix into this pull request):

Full pass: failed on 954f5408014f2a5ffe8db888c7e48eb93101d468, contains main 43054fe3e0b2867b9e04b8f169cfa633f02a20c9

```text
Run .agent/scripts/tests/ suite ... Failed
FAIL: test_unsearchable_notes_folder_exits_1_one_line (test_review_viewer.CliTest.test_unsearchable_notes_folder_exits_1_one_line)
run_script_tests: 1 of 63 suites failed in 227s: test_review_viewer.sh
```

The other 62 suites and every other hook (shellcheck, black, flake8, pylint) passed. The failure is the no-display failure on this machine filed as issue 637 (two suites fail on pickerel on main). The option he chose read: "Push the branch and open the pull request with F1 named in its body. Issue 637 stays the place F1 is fixed." The other choices offered were the same with a standing waiver until issue 637 is closed, fixing it in this branch, and stop.

Outside reviewers before the push: Gemini and Codex ran in rounds 1 and 2 and found things of substance in both; round 3 had none, by the convergence rule.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 12:46 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #650 at `9947943`
**Sources**: 2 (Local Review (Pre-Push) @ `1b8e10ec` (covers 9947943 via bookkeeping), CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

The pull request has no reviews and no conversation comments; no Copilot review was requested. The local timeline holds three pre-push rounds: rounds 1 and 2 (with Gemini and Codex) have every finding ticked as fixed in the following Implementation entries, and round 3 at `1b8e10ec` approved with no findings. Between `1b8e10ec` and the head only `.agent/work-plans/issue-643/progress.md` changed, so that review covers the head; `review_progress.sh sources` returned no open local findings and no dropped entries. CI when read: Validate Documentation passed; Lint (pre-commit), Validate Adapter Contract and the two repos-manifest test jobs still running (this root's ci_wait is never). The host's full pre-commit failure in `test_review_viewer.sh` (no display, issue 637) is in a suite this branch does not touch and is recorded at the publish Checkpoint; not a finding of this pull request.

### Findings
None.

### False positives
None.

## Local Review
**Status**: complete
**When**: 2026-12-02 12:48 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: changes-requested

**PR**: #650 at `9947943f`
**Depth**: Deep (reason: cold read, cross-model only: codex, per handoff; 2521+/15- across 17 files)
**Must-fix**: 1 | **Suggestions**: 3

Codex ran (43 s, 2594-byte findings: 4 must-fix, 1 suggestion). Lead's judgement: one must-fix confirmed; two of Codex's must-fix kept as suggestions; one dropped (Ctrl-Z then TERM to a stopped adapter stays pending until `fg`/CONT, which is ordinary job-control behaviour and what build_and_test.md describes, not a hang the PR adds).

### Findings
- [x] (must-fix) A relative TMPDIR makes `mktemp` return a relative status path (confirmed: `TMPDIR=reltmp mktemp` gives `reltmp/tmp.*`); the subshell cds into the layer before the helper writes it, so the verdict is lost (a timeout reported as an ordinary failure) or a file is written in the layer tree. Make the path absolute before the cd — `.agent/project_types/ros2_colcon/adapter.sh:2275`
- [x] (suggestion) After the group KILL, `proc.wait()` has no bound; a leader stuck in uninterruptible I/O keeps the helper and the adapter waiting past the limit. Bound the final reap and report a process that could not be reaped — `.agent/project_types/ros2_colcon/run_bounded.py:284`
- [x] (suggestion) The EXIT trap's `kill_strays` sends KILL to every recorded self/child pid, including ones `assert_gone` already confirmed gone, whose pids may since be reused; the file already skips leader.pid for this reason. Drop a pid file once its process is confirmed gone, or kill only unconfirmed ones — `.agent/scripts/tests/test_ros2_colcon_test_limits.sh:81`
- [x] (suggestion) The layer bound ends colcon's process group only; a test process that starts its own session or group escapes it. Say so in the layer-limit description — `.agent/knowledge/build_and_test.md:60`

## Implementation
**Status**: complete
**When**: 2026-12-02 12:59 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a75eb437db53fdb55, resume 2 of 3)

**PR**: #650 at `e283bb95`
**Addressed**: Local Review at `9947943f` (2026-12-02 12:48 -05:00)
**Commits**: 083b8c08, e283bb95

### Actions
- [x] (must-fix) The status file's path is made absolute (`$PWD/` prefix) right after `mktemp`, before the subshell's `cd`. The other paths the subshell uses after its `cd` are `$helper` and `$ADAPTER_TYPE_DIR/pytest_plugin`, both under `ADAPTER_TYPE_DIR`, which the dispatcher builds from `cd ... && pwd` (absolute; `.agent/scripts/adapter:80-81,413`). The layer dir is used only by the `cd` itself. Test `test_verb_relative_tmpdir` (TMPDIR=reltmp, a hanging layer): the run reports `timed out after 2 s in layer l1`, no status-file error, nothing named `reltmp` or `tmp.*` under the layer, and reltmp is left empty. Against the previous adapter it fails (the timeout is not named, and the status-file error appears) — `adapter.sh` layer loop
- [x] (suggestion) The wait after the group KILL is bounded: `REAP_WAIT = 10` s. Past it, one line on stderr (`the command (pid N) had not ended 10 s after KILL; no longer waiting for it`), status `unreaped`, exit 126. The `finally` does not wait again. The adapter reports `unreaped` as `ERROR: tests failed for layer: <L> (colcon did not end after KILL; it may still be running)` and lists the layer as failed. Tests:
  - `test_helper_unreaped` patches `Popen.wait(timeout=...)` to time out, since no process here truly survives KILL. The group KILL itself is real: the child is gone.
  - `test_verb_unreaped` uses a stand-in helper in the sandbox that writes `unreaped`: exit 1, and never "All layer tests passed".
  - A real process stuck in uninterruptible sleep was not tested.
  - Pylint's instance-attribute limit made me drop the separate USR2 flag; USR2 is now read from the request list. Behaviour is unchanged and the USR2 tests pass — `run_bounded.py` `reap_after_kill`, `verdict`
- [x] (suggestion) `gone()` removes a pid file once its process is confirmed gone, so the EXIT `kill_strays` never signals that pid again; `leader.pid` stays skipped — `test_ros2_colcon_test_limits.sh`
- [x] (suggestion) One sentence in the layer-limit bullet: only colcon's own process group is ended; a process a test starts in its own session or process group (`setsid`, `os.setpgid`) escapes and keeps running. What I ran: `run_bounded.py 1 1 -- bash -c '...'`, whose command started `setsid sleep 300 &`, a python that called `os.setpgid(0,0)` and slept, and a plain `sleep 300 &`. After the timeout (exit 124), the setsid and setpgid processes were alive and the plain one was gone. I then killed both survivors — `build_and_test.md`

### Suites run (each singly)
- `test_ros2_colcon_test_limits.sh`: `=== Results: 268 passed, 0 failed, 1 skipped ===` five times (once before commit, three times after, once under load with 20 busy loops on 20 CPUs). The skip is the real-pytest-timeout case. Against the previous helper and adapter, 6 failed (the new cases). No leftover processes (ps).
- `test_skill_paths.sh`: `289 passed, 0 failed` (knowledge text changed).
- The full pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-02 13:05 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent ac4c3c9d29ac54ba9, resume 3 of 3)
**Verdict**: approved

**PR**: #650 at `f5b869a5`
**Depth**: Deep (reason: fix re-review of the four findings of the review at `9947943f` and commits 083b8c08, e283bb95)
**Must-fix**: 0 | **Suggestions**: 0

All four are fixed as claimed. Status path made absolute before the subshell's cd (adapter.sh:2276), with a relative-TMPDIR test that reports the timeout and writes nothing in the layer. The wait after the group KILL is bounded (REAP_WAIT 10 s, `unreaped`, 126) on the end_group and finally paths; the other reaps happen only after waitid saw the leader exit, so they return at once; the adapter reports `unreaped` as a failure. USR2 read from the request list is equivalent to the removed flag, checked directly on the timeout grace: USR2 KILLs at once (0.3 s), INT twice at once (0.6 s), USR1 twice keeps the full grace (5.0 s); the suite's USR1x3, USR2 and two-signal cases pass. gone() drops a confirmed pid file; the build_and_test.md sentence matches the helper (only colcon's group is ended).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 13:06 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a2c3fe8cfc4cbc976, resume 1 of 3)
**Reviews-read**: none

**PR**: #650 at `f5b869a`
**Sources**: 3 (Local Review (Codex cold read) @ `9947943f`, Local Review (PR-mode re-review) @ `f5b869a5`, CI rollup)
**Cross-source confirmations**: 0
**CI**: pending

The pull request still has no reviews and no conversation comments. The Codex cold read at `9947943f` raised 1 must-fix (relative TMPDIR loses the status file) and 3 suggestions (unbounded reap after KILL, `kill_strays` pid reuse, the layer bound ends colcon's own group only); the Implementation at `e283bb95` (commits 083b8c08, e283bb95) fixed all four, and the PR-mode re-review at `f5b869a5` confirmed each and approved with no findings. Spot-checked here: `adapter.sh:2275-2278` makes the status path absolute before the subshell's cd; `run_bounded.py` `REAP_WAIT = 10` bounds the post-KILL wait. `review_progress.sh sources` at head `f5b869a` returned no open local findings and no dropped entries. The Implementation states plainly that a real process in uninterruptible sleep was not tested (the bounded reap is tested with a patched wait); that is a stated test limit, not an open finding. CI on `f5b869a5` when read: Validate Documentation and Validate Adapter Contract passed; Lint (pre-commit) and the two repos-manifest test jobs still running (ci_wait is never).

### Findings
None.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:10 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: host (the full pass failed before the merge question; the owner's 2026-11-13 rule sends a failure back as findings)
**After**: merge
**Decision**: address

Main moved while the re-review ran: pull request 647 (issue 644, nightly background checks) merged, and the branch no longer merges with it. The trial merge of the branch head c9245d270213b44b572d36df137aa2c8ea030b0b with main conflicted, so no pass ran on the merged tree:

Full pass: failed on c9245d270213b44b572d36df137aa2c8ea030b0b, trial-merged with main 382994aac2ce9ef684c245003161b49160128e12

```text
CONFLICT (content): Merge conflict in .agent/scripts/project_setting.sh
CONFLICT (content): Merge conflict in .agent/scripts/tests/test_project_file.sh
CONFLICT (content): Merge conflict in docs/design.md
Automatic merge failed; fix conflicts and then commit the result.
unmerged: .agent/projects.local.example, .agent/scripts/_project_registry.sh, .agent/scripts/project_setting.sh, .agent/scripts/tests/test_project_file.sh, docs/design.md
```

The fix pass merges that main SHA into the branch and resolves the five files, keeping both sides' settings and tests. The merge makes the review stale, so the loop reviews it.

For the record: a full pass on the branch alone at 79afe3f5 (before main moved) had the one failure the owner already published past, `test_review_viewer.sh` (`test_unsearchable_notes_folder_exits_1_one_line`, the no-display failure tracked in issue 637); 62 of 63 suites and every other hook passed.

Outside reviewers: the cold read's agent, Codex, ran and found one must-fix, fixed and re-reviewed (approved).

## Implementation
**Status**: complete
**When**: 2026-12-02 13:33 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Dispatch**: resumed (agent a75eb437db53fdb55, resume 3 of 3)

**PR**: #650 at `32da8acc`
**Addressed**: host full pass at c9245d27 (Checkpoint 2026-12-02 13:10 -05:00)
**Commits**: 32da8acc

### Actions
- [x] Merge conflict with main `382994aa` (pull request 647, #644 part 1, background checks), resolved in merge commit `32da8acc`. Its parents are `7ee6dbd6` and `382994aa`; I fetched `origin/main` first and merged that exact sha. Both sides are kept in full, main's text first (it landed first). File by file:
  - `.agent/projects.local.example`: main's `background_checks` entry, then the branch's `pytest_timeout` and `test_layer_timeout` entries.
  - `.agent/scripts/_project_registry.sh`, three hunks:
    - Header: main's `background_checks` lines, then the branch's two keys.
    - `_PROJECT_FILE_KEYS`: `... ci_wait background_checks pytest_timeout test_layer_timeout`.
    - Validator: main's `background_checks)` arm unchanged, then the branch's `pytest_timeout|test_layer_timeout)` arm with its own `;;`. The arms were adjacent, so each needs its own terminator.
  - `.agent/scripts/project_setting.sh`: main's usage paragraph, a `#` separator line, then the branch's paragraph.
  - `.agent/scripts/tests/test_project_file.sh`: main's known-keys assertion, with the list extended to match `_PROJECT_FILE_KEYS` in the order above.
  - `docs/design.md`, two hunks:
    - Settings sentence: main's `background_checks` clause (#644, its Background checks link) kept word for word, except its leading "and", which became a comma because the branch's test-limits clause now follows it; then the branch's clause unchanged.
    - Change log: main's two 2026-12-02 rows, then the branch's row, then a new merge row in this file's convention ("Main merged into issue 643's branch ...", count 1456, the merged file's line count).
- [x] Files both sides changed that merged cleanly, checked:
  - `test_script_tests_hook_scope.sh`: `ROOT_READERS` has main's `test_background_checks.sh` and the branch's `test_ros2_colcon_test_limits.sh`, each once.
  - `script_reference.md`: main's new `background_checks.sh` row is in; the `project_setting.sh` row carries the branch's text. Main did not add `background_checks` to that row; that is main's own text, left as is.
  - `build_and_test.md` and `settings.local.example`: changed by one side only.
  - `background_checks` is read by every type, so no type's `unused_settings` needed it.
- Nothing of main's was dropped; the one rewording is the "and" to comma above.

### Suites run (each singly, after the merge)
- Before the merge commit: `test_project_file.sh` `=== Results: 815 passed, 0 failed ===`; `test_project_registry.sh` `=== Results: 423 passed, 0 failed ===`; `test_script_tests_hook_scope.sh` 414 passed, 0 failed; `test_background_checks.sh` `=== Results: 221 passed, 0 failed ===`; `test_skill_paths.sh` 289 passed, 0 failed.
- After it: `test_ros2_colcon_test_limits.sh` twice, `=== Results: 268 passed, 0 failed, 1 skipped ===` each (the skip is the real-pytest-timeout case); `test_ros2_colcon.sh` `=== Results: 1698 passed, 0 failed, 0 skipped ===`.
- Every other suite naming a hand-resolved file (`_project_registry.sh`, `project_setting.sh`, `projects.local.example`, `design.md`, `test_project_file.sh`), 29 suites, all exit 0 with 0 failed. Among them:
  - `test_adapter.sh` 267 passed
  - `test_register_project.sh` 426 passed
  - `test_merge_pr_gate.sh` 250 passed
  - `test_merge_pr.sh` 187 passed
  - `test_design_anchors.sh` 82 passed
  - `test_project_documents.sh` 204 passed
  - `test_sitrep_checks.sh` 305 passed
  - `test_dispatch_phase.sh` 244 passed
- No leftover processes (ps).
- Hooks: the merge commit ran with `SKIP=validate-script-tests`, and every other hook passed. Later I ran `pre-commit run --files docs/design.md AGENTS.md` by hand without that SKIP: the design anchors check and the AGENTS.md line budget passed, and no hook failed.
- The full pass is left to the host.

## Local Review
**Status**: complete
**When**: 2026-12-02 13:39 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Verdict**: approved

**PR**: #650 at `1ed1bc1c`
**Depth**: Standard (reason: late fix re-review of merge commit 32da8acc only, per handoff; no cross-model reviewers)
**Must-fix**: 0 | **Suggestions**: 0

Scope: the merge of main 382994aa (pull request 647, issue 644) into the branch at 32da8acc; the branch itself was approved at f5b869a5. For each of the seven files both sides touched, each side's own change (merge-base 43054fe3 to its parent) was compared line for line with the merge's change from the other parent: the only differences are the two resolved key lists (`_PROJECT_FILE_KEYS` and the known-keys assertion, now `... ci_wait background_checks pytest_timeout test_layer_timeout`), main's "and `background_checks`" turned to ", `background_checks`" in the docs/design.md settings sentence, and the one new change-log row. projects.local.example, project_setting.sh, test_script_tests_hook_scope.sh and script_reference.md carry both sides unchanged; the validator keeps both case arms, each closed by `;;`. Change-log counts hold: 1377 and 1447 are each parent's design.md, 1456 the merged file's. Interaction: background_checks.sh reads only its own key through project_file_get; no other known-keys list exists for the project file (_ci_wait_setting.sh's is the workspace file's); single_project/unused_settings lists the two test limits and not background_checks, which every type reads; validate_adapter.sh passes for both types.

Ran, each on its own: test_project_file.sh 815 passed 0 failed; test_project_registry.sh 423/0; test_background_checks.sh 221/0; test_script_tests_hook_scope.sh 414/0; test_ros2_colcon_test_limits.sh 268/0 with 1 skipped (pytest-timeout not installed on this machine, the case names it).

### Findings
- [ ] No issues found. LGTM.

## Integrated Review
**Status**: complete
**When**: 2026-12-02 13:41 -05:00
**By**: Claude Code Agent (claude-opus-5-5)
**Reviews-read**: none

**PR**: #650 at `1ed1bc1`
**Sources**: 2 (Local Review @ `1ed1bc1c` (PR-mode re-review of merge 32da8acc, approved, no findings), CI rollup); the pull request has 0 reviews and 0 conversation comments
**Cross-source confirmations**: 0
**CI**: pending

CI at `1ed1bc1c` as read at 13:41: Validate Adapter Contract success; Validate Documentation success; Lint (pre-commit), repos-manifest tests (Python 3.10) and repos-manifest tests (Python 3.14) in progress. This root's `ci_wait` is `never`; `merge_pr.sh` gates on CI.

`review_progress.sh sources --head 1ed1bc1c` returned no local findings, no dropped entries, no GitHub comments and no candidates: the prior Integrated Review at `f5b869a` closed the branch's findings, and the merge re-review at `1ed1bc1c` raised none.

### Findings
None.

### False positives
None.

## Checkpoint
**Status**: complete
**When**: 2026-12-02 13:43 -05:00
**By**: Claude Code Agent (claude-fable-5-2)
**Decided-by**: owner
**After**: merge
**Decision**: merge

"Merge (Recommended)"

Asked at the merge checkpoint for pull request 650 after the Integrated Review at 86e49308 with no open findings. The host's full pass on the merged head failed, the second failing pass in a row before the merge question, so the question went to him with the failure quoted:

Full pass: failed on 1ed1bc1c890b48df59b1b0bd6b2fd7c67c44fb7a, contains main 382994aac2ce9ef684c245003161b49160128e12

```text
FAIL: test_unsearchable_notes_folder_exits_1_one_line (test_review_viewer.CliTest.test_unsearchable_notes_folder_exits_1_one_line)
run_script_tests: 2 of 64 suites failed in 250s: test_review_viewer.sh, test_worktree_enter_stderr.sh
```

The dialog gave: what the change does; the reviews (three pre-push rounds, the Codex cold read with one must-fix fixed and re-reviewed, the re-review of the merge with main after pull request 647); that no finding is open or deferred; F1, the `test_review_viewer.sh` failure, the no-display failure on this machine tracked in issue 637, which he had published past; F2, that `test_worktree_enter_stderr.sh` failed only because the host ran the pass from a scratch checkout outside the workspace (`worktree_enter.sh` refuses there), and that it passed, 35 passed and 0 failed, when rerun in the issue's worktree on the same head; F3, CI on the pushed head with the adapter contract and documentation checks passed and lint and the two manifest-tool test jobs still running, the workspace's `ci_wait` being `never`; F4, that no real colcon test run was made by anyone. The option he chose read: "Merges into main now, past F1, without waiting for the three CI jobs. Closes issue 643." The other choices offered were wait for CI then merge, hold, and stop.

Outside reviewers: Gemini and Codex ran in pre-push rounds 1 and 2 and found things of substance in both; the cold read's agent, Codex, ran and found one must-fix. Copilot was not requested.
