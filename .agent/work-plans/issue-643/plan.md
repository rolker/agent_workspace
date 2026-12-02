# Plan: adapter test can hang forever: no time limit on a Python test or on a layer's colcon test run

## Issue

https://github.com/rolker/agent_workspace/issues/643

## Context

`adapter_test` in `.agent/project_types/ros2_colcon/adapter.sh` (line ~2065) runs
`colcon test` once per layer inside a `(cd "$layer_dir" && _rc_colcon test ...) || rc=$?`
subshell. Nothing bounds it, and a pure-Python package under colcon runs a bare
`python3 -m pytest`, which has no time limit and no CTest in the path. A hung test held a
run for 8 h 43 min. A failing layer already does not stop later layers.

Correction to the issue text: the adapter has no `timeout -k` today (the only hit is a
comment near line 1996). The precedent is `.agent/scripts/check_branch_updates.sh`
(`fetch_limit` and `bounded_git`: `timeout -k 5 "$(fetch_limit)" git ...`, guarded by
`command -v timeout`, value checked against `^[1-9][0-9]*$`), plus the review helpers.
`.agent/scripts/validate_workspace.py` also bounds `adapter validate` with a
process-group kill (`kill_process_group`), a second precedent for killing a group.

Two bounds, each catching what the other misses: the per-test limit turns a hung Python
test into a failure that names the test, in minutes; the layer limit is the backstop for
everything else (a CMake package that disabled CTest's timeout, a teardown hang, colcon).

## Approach

1. **Settings keys.** Add two keys to `_PROJECT_FILE_KEYS` in
   `.agent/scripts/_project_registry.sh`, with their value check in
   `_project_file_value_error` (the `ci_wait` case is the model) and a header entry for
   each:
   - `test_timeout`: seconds one test may run. Positive integer, or `none`.
   - `test_layer_timeout`: seconds one layer's `colcon test` may run. Positive integer,
     or `none`.
   `none` is a recorded "no limit", the word the command keys use for "this project has
   none". Absent means the default. The dispatcher `.agent/scripts/adapter` (the
   `ACTIVE_PROJECT_*` block, lines ~298-340) reads them into `ACTIVE_PROJECT_TEST_TIMEOUT`
   and `ACTIVE_PROJECT_TEST_LAYER_TIMEOUT`, as it does `install`. The defaults are two
   named constants in the ros2_colcon adapter, one place to change them. Both keys go in
   `.agent/project_types/single_project/unused_settings` with a reason (that type runs
   the project's own `test=` command, which the workspace does not bound; see the
   progress entry's decisions). `ros2_colcon/unused_settings` is unchanged.
2. **Default numbers.** `test_layer_timeout` = 14400 s (4 h); `test_timeout` = 1200 s
   (20 min). Basis: in the observed run every other package in the layer finished within
   13 s; ament_cmake's default CTest timeout is 60 s per test and launch tests are
   commonly 1 to 3 minutes, so 1200 s is a margin of 7x to 20x over an honest test; 4 h
   for a layer is longer than any layer I know of and still ends a stuck run in under half
   the time the observed hang took. Both err long on purpose (a default that kills an
   honest run is worse than a slow failure); a project that knows better sets a tighter
   number. These are estimates: no ROS install here to measure the slowest honest test.
3. **Layer bound (first; needs no dependency).** In `adapter_test`, wrap the
   `_rc_colcon test` call: when `timeout` exists and the limit is not `none`, run
   `timeout -k <grace> "$limit"` in front of it (grace 30 s, overridable by an
   environment variable so the test is not slow). GNU `timeout` runs the command in its
   own process group and signals the group on expiry and with SIGKILL after the grace,
   which is what reaches a hung test's children; a test pins this (a child that outlives
   its parent must be gone), it is not assumed. If `timeout` is missing, run unbounded
   and print one visible warning (the precedent falls back silently; a safeguard that
   fails silently is this issue's subject). `_rc_colcon` goes through `_rc_nofd`, so the
   bound wraps the `_rc_colcon` call inside the subshell; the test checks the fake
   `colcon` is still what runs.
4. **Distinct report.** Exit 124 (`timeout`'s) or 137 (killed by the grace SIGKILL) maps to
   `ERROR: timed out after <N> s in layer <X>` on stderr, and the layer joins a
   `timed_out` list, not `failed`. Remaining layers still run. The end summary names the
   two lists separately (`Tests failed in layers:` unchanged, plus `Tests timed out in
   layers: X (after N s)`), and the verb returns 1 if either is non-empty, so the
   exit-code contract (ADR-0011) is unchanged and only the message is new. A colcon that
   exits 124 or 137 by itself within the limit is an ordinary failure: the report counts
   a timeout only when the elapsed time reached the limit; a test covers both sides.
5. **Per-test bound.** Option precedence checked by downloading the pytest-timeout 2.3.1
   wheel into the session scratchpad (`pip download --no-deps`, nothing installed, wheel
   removed afterwards) and reading `pytest_timeout.py`: `get_env_settings` takes the
   `--timeout` option, then `PYTEST_TIMEOUT`, then the ini `timeout`; a
   `@pytest.mark.timeout` marker beats all three. So the command line, `-o timeout=` and
   the environment variable each replace a package's own ini limit, and the issue's
   `--pytest-args` / `PYTEST_ADDOPTS` routes would silently override it. To keep a
   package's own limit, the adapter ships a small pytest plugin,
   `.agent/project_types/ros2_colcon/pytest_default_timeout.py` (about 15 lines):
   `pytest_configure(config)` with `trylast=True` (after pytest-timeout's own configure)
   sets `config._env_timeout` to the adapter's number only when it is still empty. The
   adapter enables it for the colcon call only, in the `(cd ... && ...)` subshell's
   environment: `PYTEST_PLUGINS=pytest_default_timeout`, `PYTHONPATH` with the plugin's
   directory prefixed, and the number in a variable the plugin reads. Markers and ini
   limits a package sets stay in force; a test with none gets the default.
   `_env_timeout` is a private attribute of 2.3.1: the plugin uses `getattr` and does
   nothing (no error) when it is absent, a test pins that, and the risk is in the
   decisions list. Fallback with no new file: `PYTEST_TIMEOUT=<N>` alone (a package's ini
   limit is then replaced by the default; markers still win).
6. **Missing plugin.** After the underlay is sourced, detect with the python colcon will
   use: `python3 -c 'import pytest_timeout'`. Missing: `adapter test` prints a visible
   warning on stderr naming `python3-pytest-timeout` (the distribution package, never bare
   pip, ADR-0009), does not set `PYTEST_PLUGINS` (pytest never meets an option it does not
   know), runs without the per-test bound (the layer bound still applies), and does not
   fail for it. `adapter_validate` runs the same check and reports it as a finding
   (non-zero like its other findings, on both routes), so `make validate` shows it
   (`validate_workspace.py` delegates to `adapter validate`). With `test_timeout=none`
   neither warning nor finding applies.
7. **Documentation in the same change.** `docs/design.md#registry-and-adapters` (settings
   list at lines ~476-495: the two keys and defaults; the unused-settings sentence names
   them for `single_project`) and a change-log row (the table near line 1217 is the
   pattern), ADR-0017. `.agent/knowledge/build_and_test.md`: ros2_colcon test limits and
   the `python3-pytest-timeout` requirement. `project_setting.sh` usage comment and the
   `_project_registry.sh` header list the keys. `script_reference.md` only if a script's
   own description changes.
8. **Tests** (no ROS, no network), in `.agent/scripts/tests/test_ros2_colcon.sh` (it
   already puts a stub `colcon` on PATH via `make_toolchain_stubs`) and
   `test_project_file.sh` (keys):
   - keys: integer and `none` accepted; `0`, negative, `1.5`, `abc`, empty refused with
     the message; `single_project` refuses both; the known-keys text updated.
   - layer bound: a fake `colcon` that sleeps and spawns a background child writing its
     pid; with `test_layer_timeout=2` and a 1 s grace the run ends in seconds, prints
     `timed out after 2 s in layer <X>`, exits non-zero, and the child pid is gone.
   - two layers, one hangs and one fails: both reported separately, both ran, exit 1.
   - an honest fast run is unchanged (exit 0, same final line).
   - `timeout` missing from PATH: the run proceeds, one warning, no failure.
   - plugin present/absent via a scratch `pytest_timeout.py` on `PYTHONPATH`: absent gives
     the warning and no `PYTEST_PLUGINS` in the environment the fake colcon records;
     present sets it; `test_timeout=none` gives neither.
   - plugin file against a stub config, three ways: no limit (default applied), a limit
     already set (kept), attribute absent (no error). If a real `pytest-timeout` is
     importable, one extra case runs real pytest on a temp test with a sleep and an ini
     limit; otherwise that case prints a skipped line (reported as skipped).
   - `validate` finding when the plugin is missing, none when present or `none`.
   Run the two files singly with `bash`; the full pre-commit suite pass is left to CI.
9. **Plan sync.** Edit this file to match landed code (the skill's "During
   implementation" rule).

## Files to Change

| File | Change |
|------|--------|
| `.agent/project_types/ros2_colcon/adapter.sh` | `adapter_test`: layer bound, timeout report, timed-out list, plugin detection and env; `adapter_validate`: plugin finding; default constants |
| `.agent/project_types/ros2_colcon/pytest_default_timeout.py` | New: default per-test limit only when none is set |
| `.agent/scripts/_project_registry.sh` | Two keys in `_PROJECT_FILE_KEYS`, value check, header text |
| `.agent/scripts/adapter` | Read the two keys into `ACTIVE_PROJECT_*` |
| `.agent/project_types/single_project/unused_settings` | List both keys with a reason |
| `.agent/scripts/project_setting.sh` | Usage comment names the keys |
| `docs/design.md` | `#registry-and-adapters` settings list, unused-settings sentence, change-log row |
| `.agent/knowledge/build_and_test.md` | ros2_colcon test limits and the plugin requirement |
| `.agent/scripts/tests/test_ros2_colcon.sh`, `test_project_file.sh` | Step 8 cases |

## Prior Art

- `check_branch_updates.sh` `fetch_limit` / `bounded_git`: `timeout -k`, value check,
  `command -v timeout` guard. Taken; its silent unbounded fallback not taken.
- `validate_workspace.py` `kill_process_group`: confirms the group is the right unit; not
  reused (Python, other caller).
- `ci_wait` key: how a per-project setting is declared, validated, read. Taken.
- pytest-timeout 2.3.1 source: precedence (step 5). Its `thread` method ends with
  `os._exit(1)` and would leave children, so the layer bound's group kill stays the
  backstop; the method is left at pytest-timeout's default.
- Rejected: `--pytest-args`, `PYTEST_ADDOPTS`, `-o timeout=` (override a package's own
  limit); bounding `single_project` (its `test=` is the owner's own command).

## Serves

Workspace goal "A safeguard has to earn its cost" and the project-adapter goal (a run
that can end by itself); design section `docs/design.md#registry-and-adapters`.

## Design Picture

Changes `docs/design.md#registry-and-adapters` (two settings keys, their defaults, the
`single_project` unused-settings sentence) in this PR (ADR-0017). It does not change how
the parts fit: no new verb, no change to the exit-code contract.

## Principles Self-Check

| Principle | Consideration |
|---|---|
| A safeguard has to earn its cost | Concrete evidence (8 h 43 min); each bound justified by what the other misses; two keys, no per-type machinery |
| Only what's needed | Other types not bounded; no new verb; one small plugin file with a no-file fallback named |
| Keep one current design | design.md updated in the same change |
| Verify before claiming | The issue's `timeout -k` claim corrected; precedence read from 2.3.1 source; group kill pinned by a test |
| Test what you build | Step 8 |
| Ask about what matters | Owner-visible choices listed for veto in the progress entry |

## ADR Compliance

| ADR | Triggered | How addressed |
|---|---|---|
| 0011 adapter contract | Yes | Timeout stays a non-zero exit with a stable message; `validate_adapter.sh` checks the unused-settings entries |
| 0003 project-agnostic | Yes | No project named in scripts, tests, docs or the plugin |
| 0009 python packages | Yes | Plugin comes from `python3-pytest-timeout`; the wheel was only downloaded to the scratchpad to read, never installed; tests use a stub module |
| 0017 design is current | Yes | Step 7 |
| 0004/0005 enforcement | Yes | Missing plugin is a `validate` finding, not a doc line alone |

## Consequences

| If we change... | Also update... | Included in plan? |
|---|---|---|
| `_PROJECT_FILE_KEYS` | known-keys text in `test_project_file.sh`, `project_setting.sh` usage, header | Yes |
| a type's `unused_settings` | `validate_adapter.sh` check (pre-commit) | Yes |
| `adapter_test` output | tests asserting `All layer tests passed.` and `Tests failed in layers:` (kept as is) | Yes |
| `docs/design.md` | change-log table | Yes |
| Other project types' test verbs | none now | No, decision recorded |

## Open Questions

- None blocking. Default numbers and the plugin route are listed for veto in the
  progress entry.

## Estimated Scope

Single PR.
