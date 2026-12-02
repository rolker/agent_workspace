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
